import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'api_client.dart';

class RealtimeEvent {
  const RealtimeEvent(this.type, this.data);
  final String type;
  final dynamic data;
}

class RealtimeEvents {
  RealtimeEvents._();
  static final RealtimeEvents instance = RealtimeEvents._();

  final StreamController<RealtimeEvent> _events =
      StreamController<RealtimeEvent>.broadcast();
  Stream<RealtimeEvent> get stream => _events.stream;
  StreamSubscription<String>? _connection;
  bool _running = false;

  void start() {
    if (_running) return;
    _running = true;
    unawaited(_connect());
  }

  Future<void> stop() async {
    _running = false;
    await _connection?.cancel();
    _connection = null;
  }

  Future<void> _connect() async {
    while (_running) {
      try {
        final response = await ApiClient.instance.openEvents();
        if (response.statusCode == 401) {
          await ApiClient.instance.get('/users/me');
          continue;
        }
        if (response.statusCode < 200 || response.statusCode >= 300) {
          final detail = await response.stream.bytesToString();
          throw ApiException('Live updates failed (${response.statusCode}): $detail');
        }

        var type = 'message';
        final data = <String>[];
        final completed = Completer<void>();
        void dispatch() {
          if (data.isNotEmpty) {
            final raw = data.join('\n');
            dynamic decoded;
            try {
              decoded = jsonDecode(raw);
            } on FormatException {
              decoded = raw;
            }
            _events.add(RealtimeEvent(type, decoded));
          }
          type = 'message';
          data.clear();
        }

        _connection = response.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .listen(
          (line) {
            if (line.isEmpty) {
              dispatch();
            } else if (line.startsWith('event:')) {
              type = line.substring(6).trim();
            } else if (line.startsWith('data:')) {
              data.add(line.substring(5).trimLeft());
            }
          },
          onError: completed.completeError,
          onDone: completed.complete,
          cancelOnError: true,
        );
        await completed.future;
      } catch (error, stackTrace) {
        if (_running) {
          debugPrint('Live updates disconnected: $error\n$stackTrace');
        }
      } finally {
        await _connection?.cancel();
        _connection = null;
      }
      if (_running) await Future<void>.delayed(const Duration(seconds: 2));
    }
  }
}
