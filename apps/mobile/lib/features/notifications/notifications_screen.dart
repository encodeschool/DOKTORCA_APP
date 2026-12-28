import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/mobile_push_notifications.dart';
import '../../core/realtime_events.dart';
import '../../localization/strings.dart';
import '../../widgets/async_view.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late Future<List<dynamic>> _future = _load();
  StreamSubscription<RealtimeEvent>? _events;
  bool _pushConfigured = false;
  bool _pushEnabled = false;
  bool _checkingPush = true;

  @override
  void initState() {
    super.initState();
    _events = RealtimeEvents.instance.stream.listen((event) {
      if (event.type == 'notification') _reload();
    });
    _checkPushStatus();
  }

  @override
  void dispose() {
    final events = _events;
    if (events != null) unawaited(events.cancel());
    super.dispose();
  }

  Future<List<dynamic>> _load() async =>
      await ApiClient.instance.get('/notifications') as List;

  Future<void> _checkPushStatus() async {
    try {
      final status =
          await ApiClient.instance.get('/notifications/push-status') as Map;
      if (mounted) {
        setState(() {
          _pushConfigured = MobilePushNotifications.instance.configured &&
              status['configured'] == true;
          _checkingPush = false;
        });
      }
    } on ApiException catch (error) {
      debugPrint('Could not load push configuration: ${error.message}');
      if (mounted) setState(() => _checkingPush = false);
    }
  }

  Future<void> _enablePush() async {
    try {
      await MobilePushNotifications.instance
          .enable(remoteConfigured: _pushConfigured);
      if (mounted) setState(() => _pushEnabled = true);
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(Strings.t('notifications'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: Card(
              child: ListTile(
                leading: const Icon(Icons.notifications_active_outlined),
                title: Text(Strings.t('enableNotifications')),
                subtitle: Text(_pushEnabled
                    ? _pushConfigured
                        ? Strings.t('pushNotificationsEnabled')
                        : Strings.t('foregroundNotificationsEnabled')
                    : _checkingPush
                        ? Strings.t('loading')
                        : _pushConfigured
                            ? Strings.t('pushNotificationsIntro')
                            : Strings.t('pushNotificationsUnavailable')),
                trailing: _pushEnabled
                    ? const Icon(Icons.check_circle)
                    : IconButton(
                        onPressed: _checkingPush ? null : _enablePush,
                        icon: const Icon(Icons.notifications_active),
                        tooltip: Strings.t('enableNotifications'),
                      ),
              ),
            ),
          ),
          Expanded(
            child: AsyncView<List<dynamic>>(
              future: _future,
              onRetry: _reload,
              isEmpty: (l) => l.isEmpty,
              builder: (_, items) => ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  for (final n in items)
                    Card(
                      child: ListTile(
                        leading: Icon(
                          n['read'] == true
                              ? Icons.notifications_none
                              : Icons.notifications_active,
                        ),
                        title: Text(n['title']),
                        subtitle: n['body'] == null ? null : Text(n['body']),
                        onTap: () async {
                          await ApiClient.instance
                              .post('/notifications/${n['id']}/read');
                          _reload();
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
