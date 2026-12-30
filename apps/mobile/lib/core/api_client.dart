import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart' as hp;
import 'config.dart';
import 'session.dart';

String normalizePhoneNumber(String phoneNumber) {
  final compact = phoneNumber.trim().replaceAll(RegExp(r'[\s().-]'), '');
  if (compact.startsWith('+')) return compact;
  if (compact.startsWith('00')) return '+${compact.substring(2)}';
  return '+$compact';
}

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, {this.statusCode});
  @override
  String toString() => message;
}

/// Every backend call goes through this class: adds the token, refreshes it once on 401,
/// and turns error bodies into readable ApiException messages.
class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();
  final http.Client _client = http.Client();

  Future<dynamic> get(String path, {Map<String, String>? query}) =>
      _send('GET', path, query: query);
  Future<dynamic> post(String path, {Object? body}) =>
      _send('POST', path, body: body);
  Future<dynamic> put(String path, {Object? body}) =>
      _send('PUT', path, body: body);
  Future<dynamic> delete(String path) => _send('DELETE', path);
  Future<dynamic> pharmacyCatalog(String query,
          {double? latitude, double? longitude, int limit = 50}) =>
      get('/pharmacy-catalog', query: {
        'query': query,
        'limit': '$limit',
        if (latitude != null && longitude != null) ...{
          'latitude': '$latitude',
          'longitude': '$longitude',
        },
      });
  Future<dynamic> geocode(String query) =>
      get('/maps/geocode', query: {'q': query});

  Uri _uri(String path) {
    final base = AppConfig.apiUrl.replaceFirst(RegExp(r'/+$'), '');
    final suffix = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$base$suffix');
  }

  Future<http.StreamedResponse> openEvents() async {
    final request = http.Request(
      'GET',
      _uri('/events'),
    )..headers['Accept'] = 'text/event-stream';
    final token = await Session.accessToken();
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    try {
      return await _client.send(request).timeout(const Duration(seconds: 20));
    } catch (_) {
      throw ApiException('Live updates are temporarily unavailable.');
    }
  }

  Future<dynamic> sendMessageMedia(
    String recipientId,
    String body,
    String filename,
    List<int> bytes,
    String contentType,
  ) async {
    final request = http.MultipartRequest(
      'POST',
      _uri('/messages/media'),
    );
    request.fields['recipientId'] = recipientId;
    if (body.trim().isNotEmpty) request.fields['body'] = body.trim();
    final token = await Session.accessToken();
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    request.files.add(http.MultipartFile.fromBytes(
      'file',
      bytes,
      filename: filename,
      contentType: _mediaType(contentType),
    ));
    final response = await http.Response.fromStream(await request.send());
    if (response.statusCode == 401 && await _refresh()) {
      return sendMessageMedia(recipientId, body, filename, bytes, contentType);
    }
    if (response.statusCode >= 400) {
      throw ApiException(
        _errorMessage(response),
        statusCode: response.statusCode,
      );
    }
    return jsonDecode(utf8.decode(response.bodyBytes));
  }

  Future<List<int>> messageMedia(String messageId) async {
    final request = http.Request(
      'GET',
      _uri('/messages/$messageId/media'),
    );
    final token = await Session.accessToken();
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    final response =
        await http.Response.fromStream(await _client.send(request));
    if (response.statusCode == 401 && await _refresh()) {
      return messageMedia(messageId);
    }
    if (response.statusCode >= 400) {
      throw ApiException(
        _errorMessage(response),
        statusCode: response.statusCode,
      );
    }
    return response.bodyBytes;
  }

  Future<void> registerPushDevice(String token, String platform) async {
    await post('/notifications/devices',
        body: {'token': token, 'platform': platform});
  }

  Future<void> removePushDevice(String token, String platform) async {
    await _send('DELETE', '/notifications/devices',
        body: {'token': token, 'platform': platform});
  }

  // ---- Authentication -------------------------------------------------------
  Future<void> login(String email, String password) async {
    final data = await _send('POST', '/auth/login',
        body: {'email': email, 'password': password}, auth: false);
    await Session.save(data['accessToken'], data['refreshToken']);
  }

  Future<String> requestRegistrationCode(
      String email, String phoneNumber, String purpose) async {
    final result = await _send(
      'POST',
      '/auth/registration/request-code',
      body: {
        'email': email.trim(),
        'phoneNumber': normalizePhoneNumber(phoneNumber),
        'purpose': purpose,
      },
      auth: false,
    );
    return result['challengeId'] as String;
  }

  Future<String> verifyRegistrationCode(String challengeId, String code) async {
    final result = await _send(
      'POST',
      '/auth/registration/verify-code',
      body: {'challengeId': challengeId, 'code': code},
      auth: false,
    );
    return result['verificationToken'] as String;
  }

  Future<void> register(
    String fullName,
    String email,
    String password,
    String phoneNumber,
    String verificationToken,
  ) async {
    final data = await _send('POST', '/auth/register',
        body: {
          'fullName': fullName,
          'email': email.trim(),
          'password': password,
          'phoneNumber': normalizePhoneNumber(phoneNumber),
          'verificationToken': verificationToken,
        },
        auth: false);
    await Session.save(data['accessToken'], data['refreshToken']);
  }

  // ---- Documents (multipart upload) -----------------------------------------
  Future<void> uploadDocument(
      String filename, List<int> bytes, String contentType) async {
    final req = http.MultipartRequest('POST', _uri('/documents'));
    req.headers['Authorization'] = 'Bearer ${await Session.accessToken()}';
    req.files.add(http.MultipartFile.fromBytes('file', bytes,
        filename: filename, contentType: _mediaType(contentType)));
    final res = await http.Response.fromStream(await req.send());
    if (res.statusCode >= 400) {
      throw ApiException(_errorMessage(res), statusCode: res.statusCode);
    }
  }

  // ---- Internals --------------------------------------------------------------
  Future<dynamic> _send(String method, String path,
      {Map<String, String>? query,
      Object? body,
      bool auth = true,
      bool retry = true}) async {
    final uri = _uri(path).replace(queryParameters: query);
    final req = http.Request(method, uri)
      ..headers['Content-Type'] = 'application/json';
    final token = auth ? await Session.accessToken() : null;
    if (token != null) req.headers['Authorization'] = 'Bearer $token';
    if (body != null) req.body = jsonEncode(body);

    http.Response res;
    try {
      res = await http.Response.fromStream(
          await _client.send(req).timeout(const Duration(seconds: 20)));
    } catch (_) {
      throw ApiException('No connection. Check your internet and try again.');
    }
    if (res.statusCode == 401 && auth && retry && await _refresh()) {
      return _send(method, path, query: query, body: body, retry: false);
    }
    if (res.statusCode >= 400) {
      throw ApiException(_errorMessage(res), statusCode: res.statusCode);
    }
    if (res.body.isEmpty) return null;
    return jsonDecode(utf8.decode(res.bodyBytes));
  }

  Future<bool> _refresh() async {
    final refresh = await Session.refreshToken();
    if (refresh == null) return false;
    try {
      final data = await _send('POST', '/auth/refresh',
          body: {'refreshToken': refresh}, auth: false, retry: false);
      await Session.save(data['accessToken'], data['refreshToken']);
      return true;
    } catch (_) {
      await Session.clear();
      return false;
    }
  }

  String _errorMessage(http.Response res) {
    try {
      return (jsonDecode(utf8.decode(res.bodyBytes)) as Map)['message']
          as String;
    } catch (_) {
      return 'Request failed (${res.statusCode})';
    }
  }

  dynamic _mediaType(String type) {
    final parts = type.split('/');
    return hp.MediaType(parts[0], parts[1]);
  }
}
