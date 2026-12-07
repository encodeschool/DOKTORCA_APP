import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../localization/strings.dart';
import '../../widgets/async_view.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late Future<List<dynamic>> _future = _load();
  Future<List<dynamic>> _load() async =>
      await ApiClient.instance.get('/notifications') as List;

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
      body: AsyncView<List<dynamic>>(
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
    );
  }
}
