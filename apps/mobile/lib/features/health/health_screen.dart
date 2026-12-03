import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../localization/strings.dart';
import '../../widgets/async_view.dart';
import '../../widgets/line_chart.dart';

const _vitalTypes = ['HEIGHT', 'WEIGHT', 'HEAD_CIRCUMFERENCE', 'BLOOD_PRESSURE', 'HEART_RATE', 'TEMPERATURE', 'GLUCOSE', 'OXYGEN_SATURATION'];

/// Health tab: Health Journey, growth charts, measurements and vaccination passport per family member.
class HealthScreen extends StatefulWidget {
  const HealthScreen({super.key});
  @override
  State<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends State<HealthScreen> {
  final _api = ApiClient.instance;
  late Future<Map<String, dynamic>> _future = _load();
  String? _memberId;

  Future<Map<String, dynamic>> _load() async {
    final members = await _api.get('/family') as List;
    _memberId ??= members.first['id'];
    final growth = await _api.get('/family/$_memberId/growth');
    final vaccines = await _api.get('/family/$_memberId/vaccinations');
    final journey = await _api.get('/journey');
    return {'members': members, 'growth': growth, 'vaccines': vaccines, 'journey': journey};
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _addMeasurement() async {
    var type = 'WEIGHT';
    final v1 = TextEditingController();
    final v2 = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(Strings.t('addMeasurement')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButton<String>(
              value: type, isExpanded: true,
              items: _vitalTypes.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
              onChanged: (v) => setLocal(() => type = v!),
            ),
            TextField(controller: v1, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: Strings.t('value'))),
            if (type == 'BLOOD_PRESSURE')
              TextField(controller: v2, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Diastolic')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(Strings.t('cancel'))),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(Strings.t('save'))),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await _api.post('/family/$_memberId/measurements', body: {
        'type': type, 'value': double.parse(v1.text), 'value2': v2.text.isEmpty ? null : double.parse(v2.text),
      });
      _reload();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _addVaccine() async {
    final name = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(Strings.t('addVaccine')),
        content: TextField(controller: name, decoration: InputDecoration(labelText: Strings.t('vaccine'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(Strings.t('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(Strings.t('save'))),
        ],
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    await _api.post('/family/$_memberId/vaccinations',
        body: {'vaccine': name.text.trim(), 'givenOn': DateTime.now().toIso8601String().substring(0, 10)});
    _reload();
  }

  List<double> _values(Map growth, String type) =>
      ((growth['series'][type] ?? []) as List).map((p) => (p['value'] as num).toDouble()).toList();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(Strings.t('health'))),
      floatingActionButton: FloatingActionButton(onPressed: _addMeasurement, child: const Icon(Icons.monitor_heart)),
      body: AsyncView<Map<String, dynamic>>(
        future: _future,
        onRetry: _reload,
        builder: (context, data) {
          final members = data['members'] as List;
          final growth = data['growth'] as Map;
          return ListView(padding: const EdgeInsets.all(16), children: [
            DropdownButton<String>(
              value: _memberId, isExpanded: true,
              items: members.map((m) => DropdownMenuItem<String>(value: m['id'], child: Text(m['fullName']))).toList(),
              onChanged: (v) { _memberId = v; _reload(); },
            ),
            const SizedBox(height: 12),
            Text(Strings.t('journey'), style: text.titleLarge),
            for (final s in data['journey'] as List)
              ListTile(
                leading: Icon(s['state'] == 'DONE' ? Icons.check_circle : s['state'] == 'CURRENT' ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                    color: s['state'] == 'DONE' ? Colors.green : null),
                title: Text(s['title']), subtitle: Text(s['subtitle']),
              ),
            const Divider(),
            Text(Strings.t('growth'), style: text.titleLarge),
            if (growth['latestBmi'] != null) Text('BMI ${growth['latestBmi']}'),
            Text(Strings.t('height')),
            LineChart(values: _values(growth, 'HEIGHT')),
            Text(Strings.t('weight')),
            LineChart(values: _values(growth, 'WEIGHT'), color: Theme.of(context).colorScheme.primary),
            const Divider(),
            Row(children: [
              Expanded(child: Text(Strings.t('vaccinations'), style: text.titleLarge)),
              IconButton(onPressed: _addVaccine, icon: const Icon(Icons.add_circle_outline)),
            ]),
            for (final v in data['vaccines'] as List)
              ListTile(leading: const Icon(Icons.check_circle, color: Colors.green), title: Text(v['vaccine']), subtitle: Text('${v['givenOn']}')),
          ]);
        },
      ),
    );
  }
}
