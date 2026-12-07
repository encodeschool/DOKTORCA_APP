import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/api_client.dart';
import '../../core/config.dart';
import '../../localization/strings.dart';
import '../../widgets/async_view.dart';
import '../../widgets/glass_surface.dart';

/// Emergency button (with a confirmation step) and the editable Health ID / medical ID.
class EmergencyScreen extends StatefulWidget {
  const EmergencyScreen({super.key});
  @override
  State<EmergencyScreen> createState() => _EmergencyScreenState();
}

class _EmergencyScreenState extends State<EmergencyScreen> {
  final _api = ApiClient.instance;
  late Future<Map<String, dynamic>> _future = _load();
  final _fields = <String, TextEditingController>{
    for (final k in [
      'bloodGroup',
      'allergies',
      'medications',
      'conditions',
      'contacts'
    ])
      k: TextEditingController(),
  };
  bool _filled = false;

  Future<Map<String, dynamic>> _load() async =>
      await _api.get('/health-id') as Map<String, dynamic>;

  /// Confirmation avoids accidental calls. Location is never shared automatically.
  Future<void> _call() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(Strings.t('emergencyConfirm')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(Strings.t('cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(context, true),
            child: Text(Strings.t('callEmergency')),
          ),
        ],
      ),
    );
    if (ok == true)
      await launchUrl(Uri.parse('tel:${AppConfig.emergencyNumber}'));
  }

  Future<void> _save() async {
    await _api.put('/health-id',
        body: {for (final e in _fields.entries) e.key: e.value.text});
    if (mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(Strings.t('save'))));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(Strings.t('emergency'))),
      body: AsyncView<Map<String, dynamic>>(
        future: _future,
        onRetry: () {
          if (!mounted) return;
          setState(() {
            _future = _load();
          });
        },
        builder: (context, id) {
          if (!_filled) {
            for (final e in _fields.entries) {
              e.value.text = (id[e.key] ?? '') as String;
            }
            _filled = true;
          }
          return ListView(padding: const EdgeInsets.all(16), children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                  minimumSize: const Size.fromHeight(72)),
              onPressed: _call,
              icon: const Icon(Icons.emergency),
              label: Text(Strings.t('callEmergency')),
            ),
            const SizedBox(height: 24),
            GlassSurface(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${Strings.t('healthId')} · ${id['fullName']}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  for (final k in _fields.keys)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: TextField(
                        controller: _fields[k],
                        decoration: InputDecoration(labelText: Strings.t(k)),
                      ),
                    ),
                  const SizedBox(height: 16),
                  FilledButton(
                      onPressed: _save, child: Text(Strings.t('save'))),
                  const SizedBox(height: 16),
                  SelectableText(
                    'QR: ${id['qrToken']}',
                    style: Theme.of(context).textTheme.bodySmall,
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
