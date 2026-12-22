import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../localization/strings.dart';
import '../../widgets/async_view.dart';
import '../../widgets/glass_surface.dart';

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
        builder: (_, items) {
          final text = Theme.of(context).textTheme;
          final scheme = Theme.of(context).colorScheme;
          final medicineCount = items.fold<int>(
            0,
            (total, prescription) =>
                total + (prescription['items'] as List).length,
          );
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(Strings.t('prescriptionsIntro'),
                  style: text.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  )),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _PrescriptionSummary(
                      value: '${items.length}',
                      label: Strings.t('prescriptionRecords'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _PrescriptionSummary(
                      value: '$medicineCount',
                      label: Strings.t('medicineCountLabel'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              for (final prescription in items)
                _PrescriptionRecord(
                  prescription: Map<String, dynamic>.from(
                    prescription as Map,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _PrescriptionSummary extends StatelessWidget {
  const _PrescriptionSummary({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return GlassSurface(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value,
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          Text(label,
              style: text.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              )),
        ],
      ),
    );
  }
}

class _PrescriptionRecord extends StatelessWidget {
  const _PrescriptionRecord({required this.prescription});

  final Map<String, dynamic> prescription;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final issuedAt = (prescription['issuedAt'] as String).substring(0, 10);
    final items = prescription['items'] as List;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassSurface(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: scheme.primaryContainer,
                  foregroundColor: scheme.onPrimaryContainer,
                  child: const Icon(Icons.calendar_today_outlined),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(Strings.t('prescriptionDate'),
                          style: text.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          )),
                      Text(issuedAt,
                          style: text.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                Text('${items.length} ${Strings.t('medicineCountLabel')}',
                    style: text.labelSmall),
              ],
            ),
            const SizedBox(height: 14),
            for (final item in items)
              _PrescriptionMedicine(
                  item: Map<String, dynamic>.from(item as Map)),
          ],
        ),
      ),
    );
  }
}

class _PrescriptionMedicine extends StatelessWidget {
  const _PrescriptionMedicine({required this.item});

  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final dose = item['dose'] as String?;
    final frequency = item['frequency'] as String?;
    final duration = item['duration'] as String?;
    final instructions = item['instructions'] as String?;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withAlpha(90),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.medication_outlined, color: scheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item['name'] as String,
                    style:
                        text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                if (dose != null && dose.isNotEmpty)
                  Text(dose,
                      style: text.labelMedium?.copyWith(
                        color: scheme.primary,
                      )),
                if (frequency != null ||
                    duration != null ||
                    instructions != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      [
                        frequency,
                        duration,
                        instructions,
                      ]
                          .whereType<String>()
                          .where((v) => v.isNotEmpty)
                          .join(' · '),
                      style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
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
