import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../localization/strings.dart';
import '../../widgets/async_view.dart';
import '../chat/chat_screen.dart';

/// My appointments: cancel, message the doctor, and review completed visits.
class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});
  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  final _api = ApiClient.instance;
  late Future<List<dynamic>> _future = _load();

  Future<List<dynamic>> _load() async =>
      await _api.get('/appointments/mine') as List;
  void _reload() {
    if (!mounted) return;
    setState(() {
      _future = _load();
    });
  }

  Future<void> _cancel(String id) async {
    await _api.delete('/appointments/$id');
    _reload();
  }

  Future<void> _review(String appointmentId) async {
    var rating = 5.0;
    final comment = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(Strings.t('review')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${Strings.t('rating')}: ${rating.toInt()} ★'),
            Slider(
                value: rating,
                min: 1,
                max: 5,
                divisions: 4,
                onChanged: (v) => setLocal(() => rating = v)),
            TextField(
                controller: comment,
                decoration: InputDecoration(labelText: Strings.t('comment'))),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(Strings.t('cancel'))),
            FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(Strings.t('save'))),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await _api.post('/reviews', body: {
        'appointmentId': appointmentId,
        'rating': rating.toInt(),
        'comment': comment.text
      });
    } on ApiException catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(Strings.t('appointments'))),
      body: AsyncView<List<dynamic>>(
        future: _future,
        onRetry: _reload,
        isEmpty: (l) => l.isEmpty,
        builder: (_, items) => RefreshIndicator(
          onRefresh: () async {
            _reload();
          },
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: items.length,
            itemBuilder: (_, i) {
              final a = items[i] as Map<String, dynamic>;
              final when = DateTime.parse(a['startsAt']).toLocal();
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(a['doctorName'],
                            style: Theme.of(context).textTheme.titleMedium),
                        Text(
                            '${a['clinicName']} · ${a['type']} · ${a['status']}'),
                        if (a['memberName'] != null)
                          Text(
                            '${Strings.t('appointmentFor')}: ${a['memberName']}',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        Text(
                            '${when.day}.${when.month}.${when.year} ${when.hour}:${when.minute.toString().padLeft(2, '0')}'),
                        Wrap(spacing: 8, children: [
                          if (a['status'] == 'CONFIRMED')
                            TextButton(
                                onPressed: () => _cancel(a['id']),
                                child: Text(Strings.t('cancel'))),
                          if (a['status'] == 'COMPLETED')
                            TextButton(
                                onPressed: () => _review(a['id']),
                                child: Text(Strings.t('review'))),
                          if (a['doctorUserId'] != null)
                            TextButton(
                              onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => ChatScreen(
                                          peerId: a['doctorUserId'],
                                          peerName: a['doctorName']))),
                              child: Text(Strings.t('message')),
                            ),
                        ]),
                      ]),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
