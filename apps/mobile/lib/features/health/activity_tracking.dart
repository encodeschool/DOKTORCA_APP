import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:home_widget/home_widget.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../localization/strings.dart';

const activityWidgetGroup = 'group.uz.encode.doktorca';
const activityAndroidWidget = 'StepCountWidgetProvider';
const activityIosWidget = 'StepCountWidget';

@immutable
class ActivityDay {
  const ActivityDay({
    required this.date,
    required this.steps,
    this.averagePulse,
  });

  final DateTime date;
  final int steps;
  final double? averagePulse;
}

@immutable
class ActivitySnapshot {
  const ActivitySnapshot({
    required this.days,
    required this.syncedAt,
    this.latestPulse,
    this.latestPulseAt,
  });

  final List<ActivityDay> days;
  final DateTime syncedAt;
  final double? latestPulse;
  final DateTime? latestPulseAt;

  int get todaySteps => days.isEmpty ? 0 : days.last.steps;

  double get averageSteps {
    final completeDays = days.take(math.max(0, days.length - 1));
    if (completeDays.isEmpty) return 0;
    return completeDays.fold<int>(0, (total, day) => total + day.steps) /
        completeDays.length;
  }

  double? get todayAveragePulse => days.isEmpty ? null : days.last.averagePulse;
}

enum ActivityConnectResult {
  connected,
  permissionDenied,
  healthConnectUnavailable,
}

class StepGoalPlanner {
  const StepGoalPlanner._();

  static int goalFromDailyAverage(double averageSteps) {
    if (!averageSteps.isFinite || averageSteps <= 0) return 4000;
    final gradualIncrease = math.max(250, (averageSteps * 0.1).ceilToDouble());
    final roundedGoal = ((averageSteps + gradualIncrease) / 250).ceil() * 250;
    if (averageSteps >= 10000) {
      return ((averageSteps / 500).ceil() * 500).toInt();
    }
    return math.min(10000, roundedGoal).toInt();
  }

  static List<int> fourWeekTargets(double averageSteps) {
    final firstWeek = goalFromDailyAverage(averageSteps);
    final ceiling = math.max(10000, firstWeek);
    return List<int>.generate(
      4,
      (index) => math.min(ceiling, firstWeek + index * 500).toInt(),
    );
  }

  static double? bodyMassIndex(double? heightCm, double? weightKg) {
    if (heightCm == null ||
        weightKg == null ||
        !heightCm.isFinite ||
        !weightKg.isFinite ||
        heightCm < 100 ||
        heightCm > 250 ||
        weightKg <= 0) {
      return null;
    }
    final heightM = heightCm / 100;
    return weightKg / (heightM * heightM);
  }

  static double? estimatedDistanceKm(int steps, double? heightCm) {
    if (heightCm == null ||
        !heightCm.isFinite ||
        heightCm < 100 ||
        heightCm > 250) {
      return null;
    }
    return steps * heightCm * 0.415 / 100000;
  }
}

class ActivityTrackingService {
  ActivityTrackingService({Health? health}) : _health = health ?? Health();

  static const _stepsConnectedKey = 'activity_steps_connected';
  static const _pulseConnectedKey = 'activity_pulse_connected';

  final Health _health;
  bool _configured = false;

  Future<void> _configure() async {
    if (_configured) return;
    await _health.configure();
    _configured = true;
  }

  Future<bool> isHealthConnectAvailable() => _health.isHealthConnectAvailable();

  Future<void> installHealthConnect() => _health.installHealthConnect();

  Future<ActivityConnectResult> connect() async {
    if (!await isHealthConnectAvailable()) {
      return ActivityConnectResult.healthConnectUnavailable;
    }
    await _configure();
    if (Platform.isAndroid) {
      final activityStatus = await Permission.activityRecognition.request();
      if (!activityStatus.isGranted) {
        return ActivityConnectResult.permissionDenied;
      }
    }

    final stepsGranted = await _health.requestAuthorization(
      [HealthDataType.STEPS],
      permissions: [HealthDataAccess.READ],
    );
    if (!stepsGranted) return ActivityConnectResult.permissionDenied;

    final pulseGranted = await _health.requestAuthorization(
      [HealthDataType.HEART_RATE],
      permissions: [HealthDataAccess.READ],
    );
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_stepsConnectedKey, true);
    await preferences.setBool(_pulseConnectedKey, pulseGranted);
    if (Platform.isIOS) {
      await HomeWidget.setAppGroupId(activityWidgetGroup);
    }
    return ActivityConnectResult.connected;
  }

  Future<ActivitySnapshot?> load() async {
    final preferences = await SharedPreferences.getInstance();
    if (!(preferences.getBool(_stepsConnectedKey) ?? false)) return null;
    await _configure();

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final startOfRange = today.subtract(const Duration(days: 7));
    final heartRateEnabled = preferences.getBool(_pulseConnectedKey) ?? false;
    final pulseByDay = <DateTime, List<double>>{};
    var latestPulseValue = 0.0;
    DateTime? latestPulseAt;

    if (heartRateEnabled) {
      final pulseReadings = await _health.getHealthDataFromTypes(
        startTime: startOfRange,
        endTime: now,
        types: [HealthDataType.HEART_RATE],
      );
      for (final reading in pulseReadings) {
        final value = reading.value;
        if (value is! NumericHealthValue) continue;
        final pulse = value.numericValue.toDouble();
        if (!pulse.isFinite || pulse <= 0) continue;
        final date = DateTime(
          reading.dateTo.year,
          reading.dateTo.month,
          reading.dateTo.day,
        );
        pulseByDay.putIfAbsent(date, () => []).add(pulse);
        if (latestPulseAt == null || reading.dateTo.isAfter(latestPulseAt)) {
          latestPulseAt = reading.dateTo;
          latestPulseValue = pulse;
        }
      }
    }

    final days = <ActivityDay>[];
    for (var offset = 0; offset <= 7; offset++) {
      final date = startOfRange.add(Duration(days: offset));
      final end = date.isAtSameMomentAs(today)
          ? now
          : date.add(const Duration(days: 1));
      final steps = await _health.getTotalStepsInInterval(date, end) ?? 0;
      final pulseReadings = pulseByDay[date];
      final averagePulse = pulseReadings == null || pulseReadings.isEmpty
          ? null
          : pulseReadings.reduce((a, b) => a + b) / pulseReadings.length;
      days.add(ActivityDay(
        date: date,
        steps: steps,
        averagePulse: averagePulse,
      ));
    }

    final snapshot = ActivitySnapshot(
      days: days,
      syncedAt: now,
      latestPulse: latestPulseAt == null ? null : latestPulseValue,
      latestPulseAt: latestPulseAt,
    );
    await _updateWidget(snapshot);
    return snapshot;
  }

  Future<void> _updateWidget(ActivitySnapshot snapshot) async {
    if (Platform.isIOS) {
      await HomeWidget.setAppGroupId(activityWidgetGroup);
    }
    await HomeWidget.saveWidgetData<int>('stepsToday', snapshot.todaySteps);
    await HomeWidget.saveWidgetData<int>(
      'stepGoal',
      StepGoalPlanner.goalFromDailyAverage(snapshot.averageSteps),
    );
    await HomeWidget.saveWidgetData<int>(
      'stepsUpdatedAt',
      snapshot.syncedAt.millisecondsSinceEpoch,
    );
    await HomeWidget.saveWidgetData<String>(
      'stepsLabel',
      Strings.t('stepsToday'),
    );
    await HomeWidget.saveWidgetData<String>(
      'goalLabel',
      Strings.t('stepGoal'),
    );
    await HomeWidget.saveWidgetData<String>(
      'stepsUnitLabel',
      Strings.t('stepsUnit'),
    );
    await HomeWidget.updateWidget(
      name: activityAndroidWidget,
      iOSName: activityIosWidget,
    );
  }
}
