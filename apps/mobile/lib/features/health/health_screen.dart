import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../localization/strings.dart';
import '../../widgets/async_view.dart';
import '../../widgets/glass_surface.dart';
import '../../widgets/line_chart.dart';

const _vitalTypes = [
  'HEIGHT',
  'WEIGHT',
  'HEAD_CIRCUMFERENCE',
  'BLOOD_PRESSURE',
  'HEART_RATE',
  'TEMPERATURE',
  'GLUCOSE',
  'OXYGEN_SATURATION'
];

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
    if (members.isEmpty) {
      _memberId = null;
      return {
        'members': members,
        'growth': {'series': <String, dynamic>{}},
        'vaccines': <dynamic>[],
        'journey': <dynamic>[],
      };
    }
    if (_memberId == null ||
        !members.any((member) => member['id'] == _memberId)) {
      _memberId = members.first['id'] as String;
    }
    final memberId = _memberId!;
    final growth = await _api.get('/family/$memberId/growth');
    final vaccines = await _api.get('/family/$memberId/vaccinations');
    final journey = await _api.get('/journey');
    return {
      'members': members,
      'growth': growth,
      'vaccines': vaccines,
      'journey': journey
    };
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _addMeasurement({String initialType = 'WEIGHT'}) async {
    final memberId = _memberId;
    if (memberId == null) return;

    var type = initialType;
    final v1 = TextEditingController();
    final v2 = TextEditingController();
    final formKey = GlobalKey<FormState>();
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (_) => StatefulBuilder(
          builder: (context, setLocal) => AlertDialog(
            title: Text(Strings.t('addMeasurement')),
            scrollable: true,
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: type,
                    isExpanded: true,
                    items: _vitalTypes
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (value) {
                      if (value != null) setLocal(() => type = value);
                    },
                  ),
                  TextFormField(
                    controller: v1,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: Strings.t(
                        type == 'WEIGHT' ? 'weight' : 'value',
                      ),
                      suffixText: type == 'WEIGHT' ? 'kg' : null,
                    ),
                    validator: _validatePositiveNumber,
                  ),
                  if (type == 'BLOOD_PRESSURE')
                    TextFormField(
                      controller: v2,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(labelText: 'Diastolic'),
                      validator: _validatePositiveNumber,
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(Strings.t('cancel')),
              ),
              FilledButton(
                onPressed: () {
                  if (formKey.currentState?.validate() ?? false) {
                    Navigator.pop(context, true);
                  }
                },
                child: Text(Strings.t('save')),
              ),
            ],
          ),
        ),
      );
      if (ok != true || !mounted) return;

      await _api.post('/family/$memberId/measurements', body: {
        'type': type,
        'value': double.parse(v1.text),
        'value2': v2.text.isEmpty ? null : double.parse(v2.text),
      });
      if (mounted) _reload();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      v1.dispose();
      v2.dispose();
    }
  }

  String? _validatePositiveNumber(String? value) {
    final number = double.tryParse(value?.trim() ?? '');
    if (number == null || !number.isFinite || number <= 0) {
      return Strings.t('positiveNumberRequired');
    }
    return null;
  }

  Future<void> _addVaccine() async {
    final name = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(Strings.t('addVaccine')),
        content: TextField(
            controller: name,
            decoration: InputDecoration(labelText: Strings.t('vaccine'))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(Strings.t('cancel'))),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(Strings.t('save'))),
        ],
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    await _api.post('/family/$_memberId/vaccinations', body: {
      'vaccine': name.text.trim(),
      'givenOn': DateTime.now().toIso8601String().substring(0, 10)
    });
    _reload();
  }

  List<double> _values(Map growth, String type) =>
      ((growth['series'][type] ?? []) as List)
          .map((p) => (p['value'] as num).toDouble())
          .toList();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(Strings.t('health'))),
      body: AsyncView<Map<String, dynamic>>(
        future: _future,
        onRetry: _reload,
        builder: (context, data) {
          final members = data['members'] as List;
          if (members.isEmpty) {
            return Center(child: Text(Strings.t('noData')));
          }
          final growth = data['growth'] as Map;
          return ListView(padding: const EdgeInsets.all(16), children: [
            GlassSurface(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: DropdownButton<String>(
                value: _memberId,
                isExpanded: true,
                items: members
                    .map((m) => DropdownMenuItem<String>(
                        value: m['id'], child: Text(m['fullName'])))
                    .toList(),
                onChanged: (v) {
                  _memberId = v;
                  _reload();
                },
              ),
            ),
            const SizedBox(height: 12),
            GlassSurface(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(Strings.t('journey'), style: text.titleLarge),
                  for (final s in data['journey'] as List)
                    ListTile(
                      leading: Icon(
                        s['state'] == 'DONE'
                            ? Icons.check_circle
                            : s['state'] == 'CURRENT'
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked,
                        color: s['state'] == 'DONE' ? Colors.green : null,
                      ),
                      title: Text(s['title']),
                      subtitle: Text(s['subtitle']),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            GlassSurface(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(Strings.t('growth'), style: text.titleLarge),
                            if (growth['latestBmi'] != null)
                              Text('BMI ${growth['latestBmi']}'),
                          ],
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _addMeasurement(),
                        icon: const Icon(Icons.add, size: 18),
                        label: Text(Strings.t('addWeight')),
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(Strings.t('height')),
                  LineChart(values: _values(growth, 'HEIGHT')),
                  const SizedBox(height: 8),
                  Text(Strings.t('weight')),
                  LineChart(
                    values: _values(growth, 'WEIGHT'),
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            GlassSurface(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(children: [
                    Expanded(
                        child: Text(Strings.t('vaccinations'),
                            style: text.titleLarge)),
                    IconButton(
                        onPressed: _addVaccine,
                        icon: const Icon(Icons.add_circle_outline)),
                  ]),
                  for (final v in data['vaccines'] as List)
                    ListTile(
                      leading:
                          const Icon(Icons.check_circle, color: Colors.green),
                      title: Text(v['vaccine']),
                      subtitle: Text('${v['givenOn']}'),
                    ),
                ],
              ),
            ),
          ]);
        },
      ),
    );
  }
}
