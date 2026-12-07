import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../localization/strings.dart';
import '../../widgets/async_view.dart';

/// Family members. Each person has an independent health profile; parents manage their children.
class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});
  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  final _api = ApiClient.instance;
  late Future<List<dynamic>> _future = _load();
  Future<List<dynamic>> _load() async => await _api.get('/family') as List;
  void _reload() {
    if (!mounted) return;
    setState(() {
      _future = _load();
    });
  }

  Future<void> _add() async {
    final name = TextEditingController();
    var relation = 'CHILD';
    DateTime? birth;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(Strings.t('add')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: name,
                decoration: InputDecoration(labelText: Strings.t('name'))),
            DropdownButton<String>(
              value: relation,
              isExpanded: true,
              items: ['SPOUSE', 'CHILD', 'PARENT', 'OTHER']
                  .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                  .toList(),
              onChanged: (v) => setLocal(() => relation = v!),
            ),
            TextButton(
              onPressed: () async {
                final d = await showDatePicker(
                    context: context,
                    firstDate: DateTime(1920),
                    lastDate: DateTime.now(),
                    initialDate: DateTime(2018));
                if (d != null) setLocal(() => birth = d);
              },
              child: Text(birth == null
                  ? 'Date of birth'
                  : birth!.toIso8601String().substring(0, 10)),
            ),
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
    if (ok != true || name.text.trim().isEmpty) return;
    await _api.post('/family', body: {
      'fullName': name.text.trim(),
      'relation': relation,
      'birthDate': birth?.toIso8601String().substring(0, 10),
    });
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(Strings.t('family'))),
      floatingActionButton: FloatingActionButton(
          onPressed: _add, child: const Icon(Icons.person_add)),
      body: AsyncView<List<dynamic>>(
        future: _future,
        onRetry: _reload,
        builder: (_, members) =>
            ListView(padding: const EdgeInsets.all(12), children: [
          for (final m in members)
            Card(
              child: ListTile(
                leading:
                    CircleAvatar(child: Text((m['fullName'] as String)[0])),
                title: Text(m['fullName']),
                subtitle: Text(
                    '${m['relation']}${m['birthDate'] != null ? ' · ${m['birthDate']}' : ''}'),
                trailing: m['relation'] == 'SELF'
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          await _api.delete('/family/${m['id']}');
                          _reload();
                        },
                      ),
              ),
            ),
        ]),
      ),
    );
  }
}
