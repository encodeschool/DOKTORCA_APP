import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../localization/strings.dart';
import '../../widgets/async_view.dart';

class PrescriptionsScreen extends StatefulWidget {
  const PrescriptionsScreen({super.key});
  @override
  State<PrescriptionsScreen> createState() => _PrescriptionsScreenState();
}

class _PrescriptionsScreenState extends State<PrescriptionsScreen> {
  late Future<List<dynamic>> _future = _load();
  Future<List<dynamic>> _load() async =>
      await ApiClient.instance.get('/prescriptions/mine') as List;

  void _reload() {
    if (!mounted) return;
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(Strings.t('prescriptions'))),
      body: AsyncView<List<dynamic>>(
        future: _future,
        onRetry: _reload,
        isEmpty: (l) => l.isEmpty,
        builder: (_, items) =>
            ListView(padding: const EdgeInsets.all(12), children: [
          for (final p in items)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text((p['issuedAt'] as String).substring(0, 10),
                          style: Theme.of(context).textTheme.labelLarge),
                      for (final i in p['items'] as List)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                              '${i['name']} ${i['dose'] ?? ''}\n${i['frequency'] ?? ''} · ${i['duration'] ?? ''}\n${i['instructions'] ?? ''}'
                                  .trim()),
                        ),
                    ]),
              ),
            ),
        ]),
      ),
    );
  }
}
