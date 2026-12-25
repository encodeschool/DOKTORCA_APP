import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/api_client.dart';
import '../../localization/strings.dart';
import '../../widgets/glass_surface.dart';
import 'activity_tracking.dart';

class WellnessHomePanel extends StatefulWidget {
  const WellnessHomePanel({super.key, required this.memberId});

  final String memberId;

  @override
  State<WellnessHomePanel> createState() => _WellnessHomePanelState();
}

class _WellnessHomePanelState extends State<WellnessHomePanel> {
  final _api = ApiClient.instance;
  late Future<Map<String, dynamic>> _future = _load();

  String _bodyShapeForBmi(double? bmi) {
    if (bmi == null) return 'average';
    if (bmi < 18.5) return 'slim';
    if (bmi < 21.5) return 'lean';
    if (bmi < 25) return 'athletic';
    if (bmi < 30) return 'average';
    return 'broad';
  }

  Future<Map<String, dynamic>> _load() async {
    final today = DateTime.now();
    final todayStart =
        DateTime(today.year, today.month, today.day).toUtc().toIso8601String();
    final growth = await _api.get('/family/${widget.memberId}/growth');
    final water = await _api.get(
      '/family/${widget.memberId}/measurements',
      query: {'type': 'WATER_ML', 'since': todayStart},
    ) as List;
    final steps = await _api.get(
      '/family/${widget.memberId}/measurements',
      query: {'type': 'STEP_COUNT', 'since': todayStart},
    ) as List;
    final todayWater = water.where((point) {
      final date = DateTime.parse(point['at'] as String).toLocal();
      return date.year == today.year &&
          date.month == today.month &&
          date.day == today.day;
    }).fold<double>(
      0,
      (total, point) => total + (point['value'] as num).toDouble(),
    );
    final series = growth['series'] as Map<String, dynamic>;
    final heights = series['HEIGHT'] as List? ?? const [];
    final weights = series['WEIGHT'] as List? ?? const [];
    return {
      'height':
          heights.isEmpty ? null : (heights.last['value'] as num).toDouble(),
      'weight':
          weights.isEmpty ? null : (weights.last['value'] as num).toDouble(),
      'bmi': growth['latestBmi'],
      'water': todayWater,
      'steps': steps.isEmpty ? null : (steps.last['value'] as num).round(),
    };
  }

  void _reload() {
    if (!mounted) return;
    setState(() => _future = _load());
  }

  Future<void> _addWater() async {
    final amount = TextEditingController(text: '250');
    final formKey = GlobalKey<FormState>();
    try {
      final shouldSave = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(Strings.t('hydration')),
          content: Form(
            key: formKey,
            child: TextFormField(
              controller: amount,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: Strings.t('waterAmountMl'),
              ),
              validator: (text) {
                final number = double.tryParse(text?.trim() ?? '');
                return number == null || !number.isFinite || number <= 0
                    ? Strings.t('positiveNumberRequired')
                    : null;
              },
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
              child: Text(Strings.t('logWater')),
            ),
          ],
        ),
      );
      if (shouldSave != true || !mounted) return;
      await _api.post('/family/${widget.memberId}/measurements', body: {
        'type': 'WATER_ML',
        'value': double.parse(amount.text),
      });
      _reload();
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      amount.dispose();
    }
  }

  Future<void> _addBodyMeasurement() async {
    var type = 'WEIGHT';
    final value = TextEditingController();
    final formKey = GlobalKey<FormState>();
    try {
      final shouldSave = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setLocal) => AlertDialog(
            title: Text(Strings.t('recordMeasurement')),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: type,
                    items: [
                      DropdownMenuItem(
                          value: 'WEIGHT', child: Text(Strings.t('weight'))),
                      DropdownMenuItem(
                          value: 'HEIGHT', child: Text(Strings.t('height'))),
                    ],
                    onChanged: (next) {
                      if (next != null) setLocal(() => type = next);
                    },
                  ),
                  TextFormField(
                    controller: value,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText:
                          Strings.t(type == 'WEIGHT' ? 'weightKg' : 'heightCm'),
                    ),
                    validator: (text) {
                      final number = double.tryParse(text?.trim() ?? '');
                      if (number == null || !number.isFinite || number <= 0) {
                        return Strings.t('positiveNumberRequired');
                      }
                      if (type == 'HEIGHT' && (number < 100 || number > 250)) {
                        return Strings.t('heightRangeInvalid');
                      }
                      return null;
                    },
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
      if (shouldSave != true || !mounted) return;
      await _api.post('/family/${widget.memberId}/measurements', body: {
        'type': type,
        'value': double.parse(value.text),
      });
      _reload();
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      value.dispose();
    }
  }

  String _waterSvg(double amount) {
    final fill = amount.clamp(0, 1);
    final y = 132 - fill * 112;
    return '''
      <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 150">
        <defs><clipPath id="glass"><path d="M24 13h52l-7 119c-12 6-26 6-38 0L24 13Z"/></clipPath></defs>
        <g clip-path="url(#glass)">
          <path d="M20 20 Q37 15 50 20 T80 20 V145 H20Z" fill="#35bce9" transform="translate(0 ${y - 20})"/>
        </g>
        <path d="M24 13h52l-7 119c-12 6-26 6-38 0L24 13Z" fill="none" stroke="#4aa5ce" stroke-width="4" stroke-linejoin="round"/>
        <path d="M31 22 36 113" fill="none" stroke="#fff" stroke-opacity=".8" stroke-width="4" stroke-linecap="round"/>
      </svg>
    ''';
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return GlassSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${Strings.t('wellnessLoadFailed')}: ${snapshot.error}'),
                TextButton(onPressed: _reload, child: Text(Strings.t('retry'))),
              ],
            ),
          );
        }
        final data = snapshot.data;
        final height = (data?['height'] as double?);
        final weight = (data?['weight'] as double?);
        final bmi = (data?['bmi'] as num?)?.toDouble() ??
            StepGoalPlanner.bodyMassIndex(height, weight);
        final water = (data?['water'] as double?) ?? 0;
        final steps = data?['steps'] as int?;
        final bodyShape = _bodyShapeForBmi(bmi);
        final colors = Theme.of(context).colorScheme;
        final text = Theme.of(context).textTheme;
        final reduceMotion = MediaQuery.disableAnimationsOf(context);
        final silhouette = SizedBox(
          width: 106,
          height: 194,
          child: AnimatedSwitcher(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 350),
            transitionBuilder: (child, animation) =>
                FadeTransition(opacity: animation, child: child),
            child: SvgPicture.asset(
              'assets/body_$bodyShape.svg',
              key: ValueKey(bodyShape),
              fit: BoxFit.contain,
              width: 106,
              height: 194,
              semanticsLabel: Strings.t('bodyShape'),
            ),
          ),
        );
        final bodyDetails = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(Strings.t('bodyShape'), style: text.titleMedium),
            const SizedBox(height: 8),
            _WellnessValue(
              label: Strings.t('height'),
              value: height == null ? '—' : '${height.toStringAsFixed(0)} cm',
            ),
            _WellnessValue(
              label: Strings.t('weight'),
              value: weight == null ? '—' : '${weight.toStringAsFixed(1)} kg',
            ),
            _WellnessValue(
              label: Strings.t('bmiLabel'),
              value: bmi == null ? '—' : bmi.toStringAsFixed(1),
            ),
            _WellnessValue(
              label: Strings.t('stepsToday'),
              value: steps == null ? '—' : steps.toString(),
            ),
            const SizedBox(height: 8),
            Text(
              Strings.t('bmiDisclaimer'),
              style: text.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _addBodyMeasurement,
              icon: const Icon(Icons.add, size: 18),
              label: Text(Strings.t('recordMeasurement')),
            ),
          ],
        );
        final waterVisual = TweenAnimationBuilder<double>(
          tween: Tween<double>(
            begin: 0,
            end: math.min(1.0, water / 2000).toDouble(),
          ),
          duration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 650),
          curve: Curves.easeOutCubic,
          builder: (context, amount, _) => SvgPicture.string(
            _waterSvg(amount),
            width: 66,
            height: 100,
            semanticsLabel: Strings.t('hydration'),
          ),
        );
        final waterDetails = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(Strings.t('hydration'), style: text.titleMedium),
            const SizedBox(height: 4),
            Text(
              Strings.t('waterToday'),
              style: text.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${water.round()} ml',
              style: text.headlineSmall?.copyWith(
                color: const Color(0xFF1B5979),
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _addWater,
              icon: const Icon(Icons.water_drop_outlined),
              label: Text(Strings.t('logWater')),
            ),
          ],
        );

        return Column(
          children: [
            GlassSurface(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(Strings.t('wellnessTitle'), style: text.titleLarge),
                  const SizedBox(height: 4),
                  Text(
                    Strings.t('wellnessIntro'),
                    style: text.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth < 380) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: SizedBox(
                                width: 120,
                                height: 240,
                                child: SvgPicture.asset(
                                  'assets/body_$bodyShape.svg',
                                  key: ValueKey(bodyShape),
                                  fit: BoxFit.contain,
                                  semanticsLabel: Strings.t('bodyShape'),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            bodyDetails,
                          ],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          silhouette,
                          const SizedBox(width: 12),
                          Expanded(child: bodyDetails),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF8FD),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        if (constraints.maxWidth < 280) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Center(child: waterVisual),
                              const SizedBox(height: 10),
                              waterDetails,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            waterVisual,
                            const SizedBox(width: 14),
                            Expanded(child: waterDetails),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _WellnessValue extends StatelessWidget {
  const _WellnessValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style:
                    text.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
          ),
          Text(value,
              style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
