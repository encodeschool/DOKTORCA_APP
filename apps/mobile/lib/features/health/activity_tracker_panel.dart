import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../localization/strings.dart';
import '../../widgets/glass_surface.dart';
import '../../widgets/line_chart.dart';
import 'activity_tracking.dart';

class ActivityTrackerPanel extends StatefulWidget {
  const ActivityTrackerPanel({
    super.key,
    required this.heightCm,
    required this.weightKg,
    this.memberId,
  });

  final double? heightCm;
  final double? weightKg;
  final String? memberId;

  @override
  State<ActivityTrackerPanel> createState() => _ActivityTrackerPanelState();
}

class _ActivityTrackerPanelState extends State<ActivityTrackerPanel>
    with WidgetsBindingObserver {
  final _tracker = ActivityTrackingService();
  StreamSubscription<ActivitySnapshot>? _snapshotSub;
  ActivitySnapshot? _snapshot;
  bool _loading = true;
  bool _connecting = false;
  bool _syncing = false;
  String? _error;
  int? _lastSyncedSteps;
  int? _lastAttemptedSteps;
  DateTime? _lastStepSyncAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _snapshotSub = _tracker.snapshots.listen(
      (snapshot) {
        if (!mounted) return;
        setState(() {
          _snapshot = snapshot;
          _loading = false;
          _error = null;
        });
        unawaited(_syncSteps(snapshot));
      },
      onError: (Object error) {
        if (!mounted) return;
        setState(() {
          _error = error.toString();
          _loading = false;
        });
      },
    );
    unawaited(_refresh());
  }

  @override
  void didUpdateWidget(covariant ActivityTrackerPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.heightCm != widget.heightCm ||
        oldWidget.weightKg != widget.weightKg) {
      setState(() {});
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _snapshotSub?.cancel();
    _tracker.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_loading && _snapshot != null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final snapshot = await _tracker.load();
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _loading = false;
      });
      if (snapshot != null) await _syncSteps(snapshot);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _syncSteps(ActivitySnapshot snapshot) async {
    if (widget.memberId == null || _syncing) return;
    final lastSync = _lastStepSyncAt;
    final lastAttemptedSteps = _lastAttemptedSteps;
    if (_lastSyncedSteps == snapshot.todaySteps ||
        (lastSync != null &&
            lastAttemptedSteps != null &&
            snapshot.syncedAt.difference(lastSync) <
                const Duration(minutes: 5) &&
            (snapshot.todaySteps - lastAttemptedSteps).abs() < 100)) {
      return;
    }
    _syncing = true;
    _lastStepSyncAt = snapshot.syncedAt;
    _lastAttemptedSteps = snapshot.todaySteps;
    try {
      await ApiClient.instance.put(
        '/family/${widget.memberId}/steps/today',
        body: {'steps': snapshot.todaySteps},
      );
      _lastSyncedSteps = snapshot.todaySteps;
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      _syncing = false;
    }
  }

  Future<void> _connect() async {
    setState(() {
      _connecting = true;
      _error = null;
    });
    try {
      final result = await _tracker.connect();
      if (!mounted) return;
      if (result == ActivityConnectResult.permissionDenied) {
        setState(() {
          _connecting = false;
          _error = Strings.t('activityPermissionDenied');
        });
        return;
      }
      setState(() => _connecting = false);
      await _refresh();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _connecting = false;
        _error = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final snapshot = _snapshot;
    if (_loading && snapshot == null) {
      return GlassSurface(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(Strings.t('activityLoading'))),
            ],
          ),
        ),
      );
    }

    if (snapshot == null) {
      return GlassSurface(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(Strings.t('movementTitle'),
                  style: theme.textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(
                Strings.t('activityConnectIntro'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              ],
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _connecting ? null : _connect,
                icon: _connecting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.directions_walk_rounded),
                label: Text(Strings.t('activityConnect')),
              ),
            ],
          ),
        ),
      );
    }

    final goal = StepGoalPlanner.goalFromDailyAverage(snapshot.averageSteps);
    final progress = goal == 0 ? 0.0 : snapshot.todaySteps / goal;
    final roadmap = StepGoalPlanner.fourWeekTargets(snapshot.averageSteps);
    final bmi = StepGoalPlanner.bodyMassIndex(widget.heightCm, widget.weightKg);
    final height = widget.heightCm;
    final stepDistance = StepGoalPlanner.estimatedDistanceKm(goal, height);
    final visibleDays = snapshot.days.skip(
      math.max(0, snapshot.days.length - 7),
    );
    final pulseValues = snapshot.days
        .where((day) => day.averagePulse != null)
        .map((day) => day.averagePulse!)
        .toList();
    final colors = theme.colorScheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF123C35),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: const Color(0xFF2E6659)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      Strings.t('movementTitle'),
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: Strings.t('activityRefresh'),
                    onPressed: _loading ? null : _refresh,
                    color: Colors.white,
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
              Text(
                Strings.t('activityDeviceOnly'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          Strings.t('stepsToday'),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.white70,
                          ),
                        ),
                        const SizedBox(height: 4),
                        AnimatedSwitcher(
                          duration: reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 220),
                          transitionBuilder: (child, animation) =>
                              FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0, 0.12),
                                end: Offset.zero,
                              ).animate(animation),
                              child: child,
                            ),
                          ),
                          child: Text(
                            _formatSteps(snapshot.todaySteps),
                            key: ValueKey(snapshot.todaySteps),
                            style: theme.textTheme.displaySmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1.5,
                            ),
                          ),
                        ),
                        Text(
                          '${Strings.t('stepGoal')}: ${_formatSteps(goal)}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: const Color(0xFFD8E991),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(
                      begin: 0,
                      end: math.min(1, progress),
                    ),
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 650),
                    curve: Curves.easeOutCubic,
                    builder: (context, animatedProgress, _) => SizedBox(
                      width: 82,
                      height: 82,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox.expand(
                            child: CircularProgressIndicator(
                              value: animatedProgress,
                              strokeWidth: 8,
                              backgroundColor: Colors.white24,
                              color: const Color(0xFFD8E991),
                              strokeCap: StrokeCap.round,
                            ),
                          ),
                          Text(
                            '${(animatedProgress * 100).round()}%',
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                snapshot.todaySteps >= goal
                    ? Strings.t('activityGoalReached')
                    : Strings.t('activityStepsRemaining').replaceAll(
                        '{count}',
                        _formatSteps(goal - snapshot.todaySteps),
                      ),
                style:
                    theme.textTheme.bodySmall?.copyWith(color: Colors.white70),
              ),
            ],
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: TextStyle(color: colors.error)),
        ],
        const SizedBox(height: 12),
        GlassSurface(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        Strings.t('activityLastSevenDays'),
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    Text(
                      '${snapshot.averageSteps.round()} ${Strings.t('stepsUnit')}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 82,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final day in visibleDays)
                        Expanded(
                          child: _DayStepBar(
                            day: day,
                            reduceMotion: reduceMotion,
                            maximum: math.max(
                              goal.toDouble(),
                              snapshot.days
                                  .map((item) => item.steps.toDouble())
                                  .fold<double>(
                                    1,
                                    (maxSteps, steps) =>
                                        math.max(maxSteps, steps).toDouble(),
                                  ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${Strings.t('activitySyncedAt')} ${_time(snapshot.syncedAt)}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _loading ? null : _refresh,
                      child: Text(Strings.t('activityRefresh')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        GlassSurface(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: colors.errorContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.favorite_rounded, color: colors.error),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(Strings.t('latestPulse'),
                          style: theme.textTheme.titleSmall),
                      const SizedBox(height: 3),
                      Text(
                        snapshot.latestPulse == null
                            ? Strings.t('pulseNoData')
                            : '${snapshot.latestPulse!.round()} ${Strings.t('bpm')} · ${_time(snapshot.latestPulseAt ?? snapshot.syncedAt)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (pulseValues.length > 1)
                  SizedBox(
                    width: 88,
                    height: 40,
                    child: LineChart(
                      values: pulseValues,
                      height: 40,
                      color: colors.error,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        GlassSurface(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(Strings.t('activityRoadmap'),
                    style: theme.textTheme.titleMedium),
                const SizedBox(height: 5),
                Text(
                  Strings.t('activityRoadmapIntro'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                for (var index = 0; index < roadmap.length; index++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 13,
                          backgroundColor: index == 0
                              ? colors.primary
                              : colors.surfaceContainerHighest,
                          foregroundColor: index == 0
                              ? colors.onPrimary
                              : colors.onSurfaceVariant,
                          child: Text('${index + 1}',
                              style: theme.textTheme.labelSmall),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${Strings.t('week')} ${index + 1}',
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                        Text(
                          '${_formatSteps(roadmap[index])} ${Strings.t('stepsUnit')}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (stepDistance != null) ...[
                  const Divider(height: 18),
                  Text(
                    '${Strings.t('estimatedDistance')}: ~${stepDistance.toStringAsFixed(1)} km',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                if (bmi != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    '${Strings.t('bmiContext')}: ${bmi.toStringAsFixed(1)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  Strings.t('activityGoalDisclaimer'),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _formatSteps(int steps) => steps.toString().replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'),
        (match) => ',',
      );

  String _time(DateTime dateTime) {
    final local = dateTime.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}

class _DayStepBar extends StatelessWidget {
  const _DayStepBar({
    required this.day,
    required this.maximum,
    required this.reduceMotion,
  });

  final ActivityDay day;
  final double maximum;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weekdayKeys = [
      'dayMon',
      'dayTue',
      'dayWed',
      'dayThu',
      'dayFri',
      'daySat',
      'daySun',
    ];
    final fraction = maximum <= 0 ? 0.0 : day.steps / maximum;
    final barHeight = math.max(4.0, fraction * 52);
    return Tooltip(
      message: '${day.steps} ${Strings.t('stepsUnit')}',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: barHeight),
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 450),
              curve: Curves.easeOutCubic,
              builder: (context, animatedHeight, _) => Container(
                height: animatedHeight,
                width: 16,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(
                    alpha: _isToday(day.date) ? 1 : 0.48,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              Strings.t(weekdayKeys[day.date.weekday - 1]),
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }
}
