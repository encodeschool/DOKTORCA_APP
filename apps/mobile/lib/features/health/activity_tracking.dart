import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:pedometer/pedometer.dart';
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
  static const _stepsConnectedKey = 'native_steps_connected';
  static const _baselineKey = 'native_steps_boot_baseline';
  static const _todayKey = 'native_steps_today';
  static const _todayDateKey = 'native_steps_today_date';
  static const _historyKey = 'native_steps_history';

  final _snapshots = StreamController<ActivitySnapshot>.broadcast();
  StreamSubscription<StepCount>? _stepSubscription;
  Map<String, int> _history = {};
  int? _bootBaseline;
  int _todaySteps = 0;
  DateTime _todayDate = _dateOnly(DateTime.now());
  bool _started = false;

  Stream<ActivitySnapshot> get snapshots => _snapshots.stream;

  Future<ActivityConnectResult> connect() async {
    if (Platform.isAndroid) {
      final status = await Permission.activityRecognition.request();
      if (!status.isGranted) return ActivityConnectResult.permissionDenied;
    }
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_stepsConnectedKey, true);
    await _start();
    return ActivityConnectResult.connected;
  }

  Future<ActivitySnapshot?> load() async {
    final preferences = await SharedPreferences.getInstance();
    if (!(preferences.getBool(_stepsConnectedKey) ?? false)) return null;
    await _start();
    return _buildSnapshot();
  }

  Future<void> _start() async {
    if (_started) return;
    _started = true;
    final preferences = await SharedPreferences.getInstance();
    _bootBaseline = preferences.getInt(_baselineKey);
    _todaySteps = preferences.getInt(_todayKey) ?? 0;
    final savedDate = preferences.getString(_todayDateKey);
    _todayDate = savedDate == null
        ? _dateOnly(DateTime.now())
        : DateTime.parse(savedDate);
    final historyJson = preferences.getString(_historyKey);
    if (historyJson != null && historyJson.isNotEmpty) {
      final decoded = jsonDecode(historyJson) as Map<String, dynamic>;
      _history = decoded.map(
        (key, value) => MapEntry(key, (value as num).toInt()),
      );
    }
    _stepSubscription = Pedometer.stepCountStream.listen(
      _onStepCount,
      onError: (Object error, StackTrace stackTrace) {
        _snapshots.addError(error, stackTrace);
      },
    );
  }

  void _onStepCount(StepCount event) {
    final now = DateTime.now();
    final currentDate = _dateOnly(now);
    if (currentDate != _todayDate) {
      _history[_dateKey(_todayDate)] = _todaySteps;
      _todayDate = currentDate;
      _todaySteps = 0;
      _bootBaseline = event.steps;
    }
    if (_bootBaseline == null || event.steps < _bootBaseline!) {
      _bootBaseline = event.steps;
      _todaySteps = 0;
    } else {
      _todaySteps = event.steps - _bootBaseline!;
    }
    unawaited(_persist());
    unawaited(_emitSnapshot());
  }

  Future<void> _persist() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setInt(_baselineKey, _bootBaseline ?? 0);
    await preferences.setInt(_todayKey, _todaySteps);
    await preferences.setString(_todayDateKey, _todayDate.toIso8601String());
    await preferences.setString(_historyKey, jsonEncode(_history));
  }

  Future<void> _emitSnapshot() async {
    final snapshot = _buildSnapshot();
    _snapshots.add(snapshot);
    await _updateWidget(snapshot);
  }

  ActivitySnapshot _buildSnapshot() {
    final now = DateTime.now();
    final today = _dateOnly(now);
    final days = <ActivityDay>[];
    for (var offset = 7; offset >= 0; offset--) {
      final date = today.subtract(Duration(days: offset));
      final steps = date == today ? _todaySteps : _history[_dateKey(date)] ?? 0;
      days.add(ActivityDay(date: date, steps: steps));
    }
    return ActivitySnapshot(days: days, syncedAt: now);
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
    await HomeWidget.saveWidgetData<String>(
      'dailyWidgetTitle',
      Strings.t('androidWidgetDaily'),
    );
    await HomeWidget.saveWidgetData<String>(
      'waterWidgetLabel',
      Strings.t('androidWidgetWater'),
    );
    await HomeWidget.saveWidgetData<String>(
      'waterWidgetUnit',
      Strings.t('waterMlUnit'),
    );
    await HomeWidget.updateWidget(
      name: activityAndroidWidget,
      iOSName: activityIosWidget,
    );
  }

  Future<void> dispose() async {
    await _stepSubscription?.cancel();
    _stepSubscription = null;
    await _snapshots.close();
  }

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static String _dateKey(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
}
