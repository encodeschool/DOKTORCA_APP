import 'dart:async';

import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../localization/strings.dart';
import '../../widgets/async_view.dart';
import '../../widgets/glass_surface.dart';
import '../../widgets/line_chart.dart';
import 'activity_tracker_panel.dart';
import 'wearable_band_panel.dart';

const _vitalTypes = [
  'HEIGHT',
  'WEIGHT',
  'HEAD_CIRCUMFERENCE',
  'BLOOD_PRESSURE',
  'HEART_RATE',
  'STEP_COUNT',
  'TEMPERATURE',
  'GLUCOSE',
  'OXYGEN_SATURATION'
];

class _WearableSeriesResult {
  const _WearableSeriesResult({required this.readings, this.error});

  final List<Map<String, dynamic>> readings;
  final String? error;
}

/// Health tab: Health Journey, growth charts, measurements and vaccination passport per family member.
class HealthScreen extends StatefulWidget {
  const HealthScreen({super.key, required this.isVisible});

  final bool isVisible;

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
        'selfGrowth': null,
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
    Map<String, dynamic>? selfMember;
    for (final member in members) {
      if (member['relation'] == 'SELF') {
        selfMember = Map<String, dynamic>.from(member as Map);
        break;
      }
    }
    final selfGrowth = selfMember == null
        ? null
        : selfMember['id'] == memberId
            ? growth
            : await _api.get('/family/${selfMember['id']}/growth');
    final vaccines = await _api.get('/family/$memberId/vaccinations');
    final journey = await _api.get('/journey');
    return {
      'members': members,
      'growth': growth,
      'selfGrowth': selfGrowth,
      'selfMemberId': selfMember?['id'],
      'vaccines': vaccines,
      'journey': journey,
    };
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _future = _load();
    });
  }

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

  double? _latestMetric(Map? growth, String type) {
    if (growth == null) return null;
    final series = growth['series'] as Map?;
    final points = series?[type] as List?;
    if (points == null || points.isEmpty) return null;
    final value = points.last['value'];
    return value is num ? value.toDouble() : null;
  }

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
          final selfGrowth = data['selfGrowth'] as Map?;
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
            ActivityTrackerPanel(
              memberId: data['selfMemberId'] as String?,
              heightCm: _latestMetric(selfGrowth, 'HEIGHT'),
              weightKg: _latestMetric(selfGrowth, 'WEIGHT'),
            ),
            const SizedBox(height: 12),
            const WearableBandPanel(),
            const SizedBox(height: 12),
            _WearableReadings(
              memberId: _memberId!,
              isVisible: widget.isVisible,
            ),
            const SizedBox(height: 12),
            GlassSurface(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(Strings.t('journey'), style: text.titleLarge),
                  const SizedBox(height: 4),
                  Text(
                    Strings.t('journeyIntro'),
                    style: text.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _JourneyTimeline(steps: data['journey'] as List),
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

String _journeyTitle(String title) {
  switch (title) {
    case 'Consultation':
      return Strings.t('journeyConsultation');
    case 'Treatment':
      return Strings.t('journeyTreatment');
    case 'Follow-up appointment':
      return Strings.t('journeyFollowup');
    case 'Preventive checkup':
      return Strings.t('journeyPreventive');
    default:
      return title;
  }
}

String _journeyStateLabel(String state) {
  switch (state) {
    case 'DONE':
      return Strings.t('journeyCompleted');
    case 'CURRENT':
      return Strings.t('journeyCurrent');
    default:
      return Strings.t('journeyUpcoming');
  }
}

class _JourneyTimeline extends StatelessWidget {
  const _JourneyTimeline({required this.steps});

  final List steps;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var index = 0; index < steps.length; index++)
          _JourneyTimelineStep(
            step: Map<String, dynamic>.from(steps[index] as Map),
            isLast: index == steps.length - 1,
          ),
      ],
    );
  }
}

class _JourneyTimelineStep extends StatelessWidget {
  const _JourneyTimelineStep({
    required this.step,
    required this.isLast,
  });

  final Map<String, dynamic> step;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final state = step['state'] as String;
    final isDone = state == 'DONE';
    final isCurrent = state == 'CURRENT';
    final markerColor = isDone
        ? scheme.primary
        : isCurrent
            ? scheme.secondary
            : scheme.surfaceContainerHighest;
    final markerIconColor = isDone
        ? scheme.onPrimary
        : isCurrent
            ? scheme.onSecondary
            : scheme.onSurfaceVariant;
    final icon = isDone
        ? Icons.check_rounded
        : isCurrent
            ? Icons.radio_button_checked_rounded
            : Icons.radio_button_unchecked_rounded;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 36,
            child: Column(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: markerColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color:
                          isCurrent ? scheme.secondary : scheme.outlineVariant,
                      width: 2,
                    ),
                  ),
                  child: Icon(icon, size: 17, color: markerIconColor),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: scheme.outlineVariant,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isCurrent
                    ? scheme.primaryContainer.withAlpha(72)
                    : scheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isCurrent ? scheme.primary : scheme.outlineVariant,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _journeyStateLabel(state),
                    style: text.labelSmall?.copyWith(
                      color: isDone
                          ? scheme.primary
                          : isCurrent
                              ? scheme.secondary
                              : scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _journeyTitle(step['title'] as String),
                    style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    step['subtitle'] as String,
                    style: text.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WearableReadings extends StatefulWidget {
  const _WearableReadings({
    required this.memberId,
    required this.isVisible,
  });

  final String memberId;
  final bool isVisible;

  @override
  State<_WearableReadings> createState() => _WearableReadingsState();
}

class _WearableReadingsState extends State<_WearableReadings>
    with WidgetsBindingObserver {
  final ApiClient _api = ApiClient.instance;
  List<Map<String, dynamic>> _heartRate = const [];
  List<Map<String, dynamic>> _steps = const [];
  String? _heartRateError;
  String? _stepsError;
  Timer? _pollTimer;
  bool _loading = false;
  bool _appResumed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.isVisible) {
      unawaited(_refresh());
      _startPolling();
    }
  }

  @override
  void didUpdateWidget(covariant _WearableReadings oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isVisible != widget.isVisible) {
      if (widget.isVisible && _appResumed) {
        unawaited(_refresh());
        _startPolling();
      } else {
        _stopPolling();
      }
    }
    if (oldWidget.memberId != widget.memberId) {
      setState(() {
        _heartRate = const [];
        _steps = const [];
        _heartRateError = null;
        _stepsError = null;
      });
      if (widget.isVisible && _appResumed) unawaited(_refresh());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appResumed = state == AppLifecycleState.resumed;
    if (_appResumed && widget.isVisible) {
      unawaited(_refresh());
      _startPolling();
    } else {
      _stopPolling();
    }
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => unawaited(_refresh()),
    );
  }

  Future<void> _refresh() async {
    if (_loading) return;
    _loading = true;
    final memberId = widget.memberId;
    try {
      final readings = await Future.wait([
        _loadSeries(memberId, 'HEART_RATE'),
        _loadSeries(memberId, 'STEP_COUNT'),
      ]);
      if (!mounted || memberId != widget.memberId) return;
      setState(() {
        _heartRate = readings[0].readings;
        _steps = readings[1].readings;
        _heartRateError = readings[0].error;
        _stepsError = readings[1].error;
      });
    } finally {
      _loading = false;
      if (mounted && memberId != widget.memberId) unawaited(_refresh());
    }
  }

  Future<_WearableSeriesResult> _loadSeries(
      String memberId, String type) async {
    try {
      final readings = await _api.get(
        '/family/$memberId/measurements',
        query: {'type': type},
      );
      final simulatorReadings = (readings as List)
          .whereType<Map>()
          .where((point) => point['source'] == 'WOKWI_SIMULATION')
          .map((point) => Map<String, dynamic>.from(point))
          .toList();
      return _WearableSeriesResult(readings: simulatorReadings);
    } on ApiException catch (error) {
      return _WearableSeriesResult(
        readings: const [],
        error: error.message,
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final latestHeartRate = _heartRate.isEmpty ? null : _heartRate.last;
    final latestSteps = _steps.isEmpty ? null : _steps.last;
    final errors = {_heartRateError, _stepsError}
        .whereType<String>()
        .where((error) => error.isNotEmpty);

    return GlassSurface(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(Strings.t('wearableReadings'),
                    style: text.titleMedium),
              ),
              IconButton(
                tooltip: Strings.t('activityRefresh'),
                onPressed: _loading ? null : _refresh,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            Strings.t('wearableReadingsHint'),
            style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
          if (errors.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final error in errors)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  error,
                  style: text.bodySmall?.copyWith(color: colors.error),
                ),
              ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _WearableMetric(
                  label: Strings.t('latestPulse'),
                  value: latestHeartRate == null
                      ? Strings.t('wearableNoData')
                      : '${(latestHeartRate['value'] as num).round()} ${Strings.t('bpm')}',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _WearableMetric(
                  label: Strings.t('wearableSteps'),
                  value: latestSteps == null
                      ? Strings.t('wearableNoData')
                      : '${(latestSteps['value'] as num).round()} ${Strings.t('stepsUnit')}',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WearableMetric extends StatelessWidget {
  const _WearableMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: text.bodySmall),
        const SizedBox(height: 4),
        Text(value, style: text.titleSmall),
      ],
    );
  }
}
