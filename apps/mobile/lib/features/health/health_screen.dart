import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/api_client.dart';
import '../../localization/strings.dart';
import '../../widgets/async_view.dart';
import '../../widgets/glass_surface.dart';
import 'activity_tracker_panel.dart';
import 'health_widget_sync.dart';
import 'wearable_band_panel.dart';
import 'wellness_home_panel.dart';

class HealthScreen extends StatefulWidget {
  const HealthScreen({super.key, required this.isVisible});

  final bool isVisible;

  @override
  State<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends State<HealthScreen> {
  final ApiClient _api = ApiClient.instance;
  late Future<Map<String, dynamic>> _future = _load();
  String? _memberId;
  String? _selfMemberId;

  Future<Map<String, dynamic>> _load() async {
    final members = (await _api.get('/family') as List)
        .map((member) => Map<String, dynamic>.from(member as Map))
        .toList();
    if (members.isEmpty) {
      _memberId = null;
      _selfMemberId = null;
      return {'members': members, 'growth': null, 'selfMemberId': null};
    }

    final self = members.where((member) => member['relation'] == 'SELF');
    _selfMemberId = self.isEmpty ? null : self.first['id'] as String;
    if (_memberId == null ||
        !members.any((member) => member['id'] == _memberId)) {
      _memberId = _selfMemberId ?? members.first['id'] as String;
    }
    final growth = await _api.get('/family/$_memberId/growth');
    return {
      'members': members,
      'growth': growth,
      'selfMemberId': _selfMemberId,
    };
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _future = _load();
    });
  }

  void _openMonitoring() {
    final memberId = _memberId;
    if (memberId == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HealthMonitoringScreen(
          memberId: memberId,
          stepMemberId: _selfMemberId,
          syncAndroidWidgetData: memberId == _selfMemberId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(Strings.t('health')),
        actions: [
          IconButton(
            tooltip: Strings.t('healthMonitoring'),
            onPressed: _openMonitoring,
            icon: const Icon(Icons.monitor_heart_outlined),
          ),
        ],
      ),
      body: AsyncView<Map<String, dynamic>>(
        future: _future,
        onRetry: _reload,
        builder: (context, data) {
          final members = data['members'] as List<Map<String, dynamic>>;
          if (members.isEmpty) {
            return Center(child: Text(Strings.t('noData')));
          }
          final growth = data['growth'] as Map<String, dynamic>;
          final selfMemberId = data['selfMemberId'] as String?;
          final scheme = Theme.of(context).colorScheme;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Text(
                Strings.t('healthOverview'),
                style: text.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                Strings.t('healthOverviewHint'),
                style: text.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              GlassSurface(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: scheme.primaryContainer,
                      foregroundColor: scheme.onPrimaryContainer,
                      child: const Icon(Icons.person_outline_rounded),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            Strings.t('healthMemberLabel'),
                            style: text.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _memberId,
                              isExpanded: true,
                              isDense: true,
                              items: members
                                  .map((member) => DropdownMenuItem<String>(
                                        value: member['id'] as String,
                                        child: Text(
                                          member['fullName'] as String,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ))
                                  .toList(),
                              onChanged: (value) {
                                if (value == null || value == _memberId) return;
                                _memberId = value;
                                _reload();
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              WellnessHomePanel(
                memberId: _memberId!,
                initialGrowth: Map<String, dynamic>.from(growth),
                onMeasurementsChanged: _reload,
                syncAndroidWidgetData: _memberId == selfMemberId,
              ),
            ],
          );
        },
      ),
    );
  }
}

class HealthMonitoringScreen extends StatelessWidget {
  const HealthMonitoringScreen({
    super.key,
    required this.memberId,
    required this.stepMemberId,
    required this.syncAndroidWidgetData,
  });

  final String memberId;
  final String? stepMemberId;
  final bool syncAndroidWidgetData;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(Strings.t('healthMonitoring'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          ActivityTrackerPanel(
            memberId: stepMemberId,
            heightCm: null,
            weightKg: null,
          ),
          const SizedBox(height: 16),
          const WearableBandPanel(),
          const SizedBox(height: 16),
          _HealthWidgetDataPanel(
            memberId: memberId,
            syncAndroidWidgetData: syncAndroidWidgetData,
          ),
        ],
      ),
    );
  }
}

class _HealthWidgetDataPanel extends StatefulWidget {
  const _HealthWidgetDataPanel({
    required this.memberId,
    required this.syncAndroidWidgetData,
  });

  final String memberId;
  final bool syncAndroidWidgetData;

  @override
  State<_HealthWidgetDataPanel> createState() => _HealthWidgetDataPanelState();
}

class _HealthWidgetDataPanelState extends State<_HealthWidgetDataPanel>
    with WidgetsBindingObserver {
  final ApiClient _api = ApiClient.instance;
  Timer? _timer;
  bool _loading = false;
  DateTime? _lastUpdated;
  List<String> _errors = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refresh());
    _startPolling();
  }

  @override
  void didUpdateWidget(covariant _HealthWidgetDataPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.memberId != widget.memberId ||
        oldWidget.syncAndroidWidgetData != widget.syncAndroidWidgetData) {
      unawaited(_refresh());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refresh());
      _startPolling();
    } else {
      _stopPolling();
    }
  }

  void _startPolling() {
    _timer?.cancel();
    _timer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(_refresh()),
    );
  }

  void _stopPolling() {
    _timer?.cancel();
    _timer = null;
  }

  Future<_WidgetReading> _latest(String type) async {
    try {
      final values = await _api.get(
        '/family/${widget.memberId}/measurements',
        query: {'type': type},
      ) as List;
      final readings = values
          .whereType<Map>()
          .map((point) => Map<String, dynamic>.from(point))
          .where((point) {
        final value = point['value'];
        return value is num &&
            value.isFinite &&
            (type == 'STEP_COUNT' ? value >= 0 : value > 0);
      }).toList();
      return _WidgetReading(
        reading: readings.isEmpty ? null : readings.last,
      );
    } on ApiException catch (error) {
      return _WidgetReading(error: error.message);
    }
  }

  Future<void> _refresh() async {
    if (_loading) return;
    setState(() => _loading = true);
    final memberId = widget.memberId;
    try {
      final readings = await Future.wait([
        _latest('HEART_RATE'),
        _latest('OXYGEN_SATURATION'),
        _latest('TEMPERATURE'),
        _latest('BLOOD_PRESSURE'),
        _latest('GLUCOSE'),
      ]);
      if (!mounted || memberId != widget.memberId) return;
      final pulse = readings[0].reading?['value'] as num?;
      final oxygen = readings[1].reading?['value'] as num?;
      final temperature = readings[2].reading?['value'] as num?;
      final pressure = _formatPressure(readings[3].reading);
      final glucose = readings[4].reading?['value'] as num?;
      if (widget.syncAndroidWidgetData) {
        await HealthWidgetSync.updateSavedVitals(
          pulse: pulse,
          oxygen: oxygen,
          temperature: temperature,
          bloodPressure: pressure,
          glucose: glucose,
        );
      }
      if (!mounted || memberId != widget.memberId) return;
      setState(() {
        _lastUpdated = DateTime.now();
        _errors = readings
            .map((reading) => reading.error)
            .whereType<String>()
            .where((error) => error.isNotEmpty)
            .toList();
      });
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() => _errors = [error.message ?? error.code]);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String? _formatPressure(Map<String, dynamic>? reading) {
    if (reading == null) return null;
    final systolic = reading['value'] as num;
    final diastolic = reading['value2'];
    if (diastolic is! num || diastolic <= 0) {
      return '${systolic.round()} mmHg';
    }
    return '${systolic.round()}/${diastolic.round()} mmHg';
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopPolling();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    return GlassSurface(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.widgets_outlined),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  Strings.t('androidWidgetVitals'),
                  style: text.titleMedium,
                ),
              ),
              IconButton(
                tooltip: Strings.t('activityRefresh'),
                onPressed: _loading ? null : _refresh,
                icon: _loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          Text(
            Strings.t('androidWidgetSetupHint'),
            style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
          if (_lastUpdated != null) ...[
            const SizedBox(height: 6),
            Text(
              '${Strings.t('activitySyncedAt')} '
              '${TimeOfDay.fromDateTime(_lastUpdated!).format(context)}',
              style: text.labelSmall?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
          for (final error in _errors)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                error,
                style: text.bodySmall?.copyWith(color: colors.error),
              ),
            ),
        ],
      ),
    );
  }
}

class _WidgetReading {
  const _WidgetReading({this.reading, this.error});

  final Map<String, dynamic>? reading;
  final String? error;
}
