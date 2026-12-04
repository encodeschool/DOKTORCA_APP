import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';

import '../../core/config.dart';
import '../../localization/strings.dart';
import '../../widgets/glass_surface.dart';

class SmsGatewayScreen extends StatefulWidget {
  const SmsGatewayScreen({super.key});

  @override
  State<SmsGatewayScreen> createState() => _SmsGatewayScreenState();
}

class _SmsGatewayScreenState extends State<SmsGatewayScreen> {
  static const _channel = MethodChannel('uz.encode.doktorca/sms');
  static const _storage = FlutterSecureStorage();
  static const _urlKey = 'sms_gateway_api_url';
  static const _tokenKey = 'sms_gateway_token';

  final _apiUrl = TextEditingController(text: AppConfig.apiUrl);
  final _token = TextEditingController();
  final _client = http.Client();
  Timer? _timer;
  bool _running = false;
  bool _polling = false;
  String? _status;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSavedConfiguration();
  }

  Future<void> _loadSavedConfiguration() async {
    final savedUrl = await _storage.read(key: _urlKey);
    final savedToken = await _storage.read(key: _tokenKey);
    if (!mounted) return;
    setState(() {
      if (savedUrl != null) _apiUrl.text = savedUrl;
      if (savedToken != null) _token.text = savedToken;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (Platform.isAndroid) {
      unawaited(
          _channel.invokeMethod<void>('setKeepScreenOn', {'enabled': false}));
    }
    _client.close();
    _apiUrl.dispose();
    _token.dispose();
    super.dispose();
  }

  String _normalizedApiUrl() {
    final uri = Uri.tryParse(_apiUrl.text.trim());
    if (uri == null || !uri.hasAuthority || uri.host.isEmpty) {
      throw FormatException(Strings.t('smsGatewayInvalidUrl'));
    }
    final address = InternetAddress.tryParse(uri.host);
    final bytes = address?.rawAddress;
    final privateHost = uri.host == 'localhost' ||
        (bytes != null &&
            (address!.isLoopback ||
                (bytes.length == 4 &&
                    (bytes[0] == 10 ||
                        (bytes[0] == 192 && bytes[1] == 168) ||
                        (bytes[0] == 172 &&
                            bytes[1] >= 16 &&
                            bytes[1] <= 31)))));
    if (uri.scheme != 'https' && !(uri.scheme == 'http' && privateHost)) {
      throw FormatException(Strings.t('smsGatewayHttpsRequired'));
    }
    final path = uri.path.replaceFirst(RegExp(r'/+$'), '');
    if (path.isNotEmpty && path != '/api/v1') {
      throw FormatException(Strings.t('smsGatewayInvalidPath'));
    }
    final origin = uri.replace(path: '', query: null, fragment: null);
    return '${origin.toString().replaceFirst(RegExp(r'/+$'), '')}/api/v1';
  }

  Future<void> _start() async {
    if (!Platform.isAndroid) {
      setState(() => _error = Strings.t('smsGatewayAndroidOnly'));
      return;
    }
    try {
      final apiUrl = _normalizedApiUrl();
      final token = _token.text.trim();
      if (token.isEmpty) {
        throw FormatException(Strings.t('smsGatewayEnterToken'));
      }
      await _storage.write(key: _urlKey, value: apiUrl);
      await _storage.write(key: _tokenKey, value: token);
      await _channel.invokeMethod<void>('setKeepScreenOn', {'enabled': true});
      if (!mounted) return;
      setState(() {
        _running = true;
        _error = null;
        _status = Strings.t('smsGatewayRunning');
      });
      await _pollOnce();
      if (!mounted || !_running) return;
      _timer = Timer.periodic(const Duration(seconds: 5), (_) => _pollOnce());
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  void _stop() {
    _timer?.cancel();
    if (Platform.isAndroid) {
      unawaited(
          _channel.invokeMethod<void>('setKeepScreenOn', {'enabled': false}));
    }
    setState(() {
      _running = false;
      _status = Strings.t('smsGatewayStopped');
    });
  }

  Future<void> _pollOnce() async {
    if (!_running || _polling || !mounted) return;
    _polling = true;
    try {
      final baseUrl = _normalizedApiUrl();
      final headers = {
        'X-SMS-Gateway-Token': _token.text.trim(),
        'Content-Type': 'application/json',
      };
      final response = await _client
          .post(Uri.parse('$baseUrl/sms-gateway/jobs/claim'), headers: headers)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 204) {
        if (mounted) {
          setState(() {
            _status = Strings.t('smsGatewayWaiting');
            _error = null;
          });
        }
        return;
      }
      if (response.statusCode != 200) {
        throw HttpException('Gateway request failed (${response.statusCode}).');
      }

      final job = jsonDecode(response.body) as Map<String, dynamic>;
      var accepted = false;
      String? deliveryError;
      try {
        final permission = await Permission.sms.request();
        if (!permission.isGranted) {
          throw PlatformException(
            code: 'SMS_PERMISSION_REQUIRED',
            message: Strings.t('smsGatewayPermissionRequired'),
          );
        }
        await _channel.invokeMethod<bool>('sendSms', {
          'phoneNumber': job['phoneNumber'],
          'message': job['message'],
        });
        accepted = true;
      } on PlatformException catch (error) {
        deliveryError = error.message ?? error.code;
      }

      final result = await _client
          .post(
            Uri.parse('$baseUrl/sms-gateway/jobs/${job['id']}/result'),
            headers: headers,
            body: jsonEncode({'accepted': accepted}),
          )
          .timeout(const Duration(seconds: 15));
      if (result.statusCode != 204) {
        throw HttpException(
            'Could not confirm SMS delivery (${result.statusCode}).');
      }
      if (mounted) {
        setState(() {
          _status = accepted
              ? Strings.t('smsGatewaySent')
              : Strings.t('smsGatewayWaiting');
          _error = deliveryError;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      _polling = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(Strings.t('smsGatewayTitle'))),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          GlassSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(Strings.t('smsGatewayNotice'),
                    style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 18),
                TextField(
                  controller: _apiUrl,
                  enabled: !_running,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: Strings.t('smsGatewayApiUrl'),
                    hintText: 'https://your-server/api/v1',
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _token,
                  enabled: !_running,
                  obscureText: true,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: Strings.t('smsGatewayToken'),
                  ),
                ),
                const SizedBox(height: 18),
                if (_status != null)
                  Text(_status!, style: TextStyle(color: scheme.primary)),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!, style: TextStyle(color: scheme.error)),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _running ? _stop : _start,
                    icon: Icon(_running ? Icons.stop : Icons.play_arrow),
                    label: Text(Strings.t(
                        _running ? 'smsGatewayStop' : 'smsGatewayStart')),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
