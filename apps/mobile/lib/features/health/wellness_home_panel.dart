import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/api_client.dart';
import '../../localization/strings.dart';
import '../../widgets/glass_surface.dart';
import 'activity_tracking.dart';
import 'health_widget_sync.dart';

class WellnessHomePanel extends StatefulWidget {
  const WellnessHomePanel({
    super.key,
    required this.memberId,
    this.initialGrowth,
    this.showStepProgress = true,
    this.onMeasurementsChanged,
    this.syncAndroidWidgetData = false,
  });

  final String memberId;
  final Map<String, dynamic>? initialGrowth;
  final bool showStepProgress;
  final VoidCallback? onMeasurementsChanged;
  final bool syncAndroidWidgetData;

  @override
  State<WellnessHomePanel> createState() => _WellnessHomePanelState();
}

class _WellnessHomePanelState extends State<WellnessHomePanel> {
  static const _waterGoalMl = 2000;

  final _api = ApiClient.instance;
  late Future<Map<String, dynamic>> _future = _load(useInitialGrowth: true);

  String _bodyShapeForBmi(double? bmi) {
    if (bmi == null) return 'average';
    if (bmi < 18.5) return 'slim';
    if (bmi < 21.5) return 'lean';
    if (bmi < 25) return 'athletic';
    if (bmi < 30) return 'average';
    return 'broad';
  }

  Future<Map<String, dynamic>> _load({bool useInitialGrowth = false}) async {
    final today = DateTime.now();
    final todayStart =
        DateTime(today.year, today.month, today.day).toUtc().toIso8601String();
    final growth = useInitialGrowth && widget.initialGrowth != null
        ? widget.initialGrowth!
        : await _api.get('/family/${widget.memberId}/growth');
    final water = await _api.get(
      '/family/${widget.memberId}/measurements',
      query: {'type': 'WATER_ML', 'since': todayStart},
    ) as List;
    final steps = widget.showStepProgress
        ? await _api.get(
            '/family/${widget.memberId}/measurements',
            query: {'type': 'STEP_COUNT', 'since': todayStart},
          ) as List
        : const <dynamic>[];
    final todayWater = water.where((point) {
      final date = DateTime.parse(point['at'] as String).toLocal();
      return date.year == today.year &&
          date.month == today.month &&
          date.day == today.day;
    }).fold<double>(
      0,
      (total, point) => total + (point['value'] as num).toDouble(),
    );
    if (widget.syncAndroidWidgetData) {
      await HealthWidgetSync.updateWater(todayWater.round());
    }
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

  @override
  void didUpdateWidget(covariant WellnessHomePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.memberId != widget.memberId ||
        oldWidget.initialGrowth != widget.initialGrowth) {
      _future = _load(useInitialGrowth: true);
    }
  }

  void _reload() {
    if (!mounted) return;
    setState(() => _future = _load());
  }

  Future<void> _addWater({int? quickAmount}) async {
    if (quickAmount != null) {
      await _saveWater(quickAmount.toDouble());
      return;
    }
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
      await _saveWater(double.parse(amount.text));
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      amount.dispose();
    }
  }

  Future<void> _saveWater(double amount) async {
    try {
      await _api.post('/family/${widget.memberId}/measurements', body: {
        'type': 'WATER_ML',
        'value': amount,
      });
      _reload();
      widget.onMeasurementsChanged?.call();
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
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
      widget.onMeasurementsChanged?.call();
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
          width: widget.showStepProgress ? 150 : 96,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.showStepProgress)
                _StepsProgressArc(steps: steps, goal: 10000),
              SizedBox(
                width: widget.showStepProgress ? 106 : 96,
                height: 170,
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
                    height: 170,
                    semanticsLabel: Strings.t('bodyShape'),
                  ),
                ),
              ),
            ],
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
            end: math.min(1.0, water / _waterGoalMl).toDouble(),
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
              Strings.t('waterProgress')
                  .replaceAll('{consumed}', water.round().toString())
                  .replaceAll('{goal}', _waterGoalMl.toString()),
              style: text.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(
                begin: 0,
                end: math.min(1.0, water / _waterGoalMl).toDouble(),
              ),
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 550),
              curve: Curves.easeOutCubic,
              builder: (context, progress, _) => ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: colors.primary.withAlpha(28),
                  color: colors.primary,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '${water.round()} ml',
              style: text.headlineSmall?.copyWith(
                color: const Color(0xFF1B5979),
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: () => _addWater(quickAmount: 250),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(Strings.t('addWater')),
                ),
                OutlinedButton(
                  onPressed: _addWater,
                  child: Text(Strings.t('customWaterAmount')),
                ),
              ],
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
                            Center(child: silhouette),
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

class _StepsProgressArc extends StatelessWidget {
  const _StepsProgressArc({required this.steps, required this.goal});

  final int? steps;
  final int goal;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final stepLabel = Strings.t('stepsToday');
    final goalLabel = Strings.t('stepGoal');
    final unit = Strings.t('stepsUnit');

    return Semantics(
      label: steps == null
          ? '$stepLabel: —. $goalLabel: $goal $unit'
          : '$stepLabel: $steps $unit. $goalLabel: $goal $unit',
      child: ExcludeSemantics(
        child: AspectRatio(
          aspectRatio: 200 / 112,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: (steps ?? 0).toDouble()),
            duration: reducedMotion
                ? Duration.zero
                : const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, animatedSteps, _) {
              final progress = (animatedSteps / goal).clamp(0, 1).toDouble();
              return Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(
                    painter: _StepArcPainter(
                      progress: progress,
                      trackColor: colors.outlineVariant.withAlpha(170),
                      progressColor: colors.primary,
                    ),
                  ),
                  Align(
                    alignment: const Alignment(0, 0.35),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          steps == null
                              ? '—'
                              : animatedSteps.round().toString(),
                          style: text.titleMedium?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w800,
                            height: 1,
                          ),
                        ),
                        Text(
                          stepLabel,
                          style: text.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontSize: 9,
                            height: 1.1,
                          ),
                        ),
                        Text(
                          '$goalLabel: $goal',
                          style: text.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontSize: 8,
                            height: 1.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _StepArcPainter extends CustomPainter {
  const _StepArcPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
  });

  final double progress;
  final Color trackColor;
  final Color progressColor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 6.0;
    final radius = math.min(
      size.width / 2 - strokeWidth,
      size.height - strokeWidth,
    );
    if (radius <= 0) return;

    final bounds = Rect.fromCircle(
      center: Offset(size.width / 2, size.height - strokeWidth / 2),
      radius: radius,
    );
    final track = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(bounds, math.pi, math.pi, false, track);

    final active = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(bounds, math.pi, math.pi * progress, false, active);
  }

  @override
  bool shouldRepaint(_StepArcPainter oldDelegate) =>
      progress != oldDelegate.progress ||
      trackColor != oldDelegate.trackColor ||
      progressColor != oldDelegate.progressColor;
}
