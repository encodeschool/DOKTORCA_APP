import 'dart:io';

import 'package:home_widget/home_widget.dart';

import '../../localization/strings.dart';
import 'salomat_ble_protocol.dart';

class HealthWidgetSync {
  const HealthWidgetSync._();

  static const dailyProvider = 'StepCountWidgetProvider';
  static const vitalsProvider = 'HealthVitalsWidgetProvider';
  static const waterQuickAddProvider = 'WaterQuickAddWidgetProvider';
  static const _waterGoalMl = 2000;

  static DateTime? _lastWearableUpdate;

  static Future<void> updateWater(
    int waterMl, {
    bool saveLabels = true,
  }) async {
    if (!Platform.isAndroid) return;
    await HomeWidget.saveWidgetData<int>(
      'waterTodayMl',
      waterMl.clamp(0, 1000000).toInt(),
    );
    await HomeWidget.saveWidgetData<int>('waterGoalMl', _waterGoalMl);
    if (saveLabels) {
      await _saveDailyLabels();
      await _saveWaterQuickAddLabels();
    }
    await HomeWidget.updateWidget(name: dailyProvider);
    await HomeWidget.updateWidget(name: waterQuickAddProvider);
  }

  static Future<void> setWaterQuickAddStatus(String labelKey) async {
    if (!Platform.isAndroid) return;
    final status = await HomeWidget.getWidgetData<String>(
      labelKey,
      defaultValue: Strings.t(labelKey),
    );
    await HomeWidget.saveWidgetData<String>(
      'waterQuickAddStatus',
      status ?? Strings.t(labelKey),
    );
    await HomeWidget.updateWidget(name: waterQuickAddProvider);
  }

  static Future<void> updateSavedVitals({
    num? pulse,
    num? oxygen,
    num? temperature,
    String? bloodPressure,
    num? glucose,
  }) async {
    if (!Platform.isAndroid) return;
    await HomeWidget.saveWidgetData<String>(
      'dbPulse',
      pulse != null && pulse.isFinite && pulse > 0
          ? '${pulse.round()} ${Strings.t('bpm')}'
          : Strings.t('androidWidgetNoReading'),
    );
    await HomeWidget.saveWidgetData<String>(
      'dbOxygen',
      oxygen != null && oxygen.isFinite && oxygen > 0
          ? '${oxygen.round()}%'
          : Strings.t('androidWidgetNoReading'),
    );
    await HomeWidget.saveWidgetData<String>(
      'dbTemperature',
      temperature != null && temperature.isFinite && temperature > 0
          ? '${temperature.toStringAsFixed(1)} °C'
          : Strings.t('androidWidgetNoReading'),
    );
    await HomeWidget.saveWidgetData<String>(
      'dbPressure',
      bloodPressure ?? Strings.t('androidWidgetNoReading'),
    );
    await HomeWidget.saveWidgetData<String>(
      'dbGlucose',
      glucose != null && glucose.isFinite && glucose > 0
          ? glucose.toStringAsFixed(1)
          : Strings.t('androidWidgetNoReading'),
    );
    await _saveVitalsLabels();
    await HomeWidget.updateWidget(name: vitalsProvider);
  }

  static Future<void> updateWearablePacket(
    SalomatWearablePacket packet,
  ) async {
    if (!Platform.isAndroid) return;
    final now = DateTime.now();
    final previous = _lastWearableUpdate;
    if (previous != null &&
        now.difference(previous) < const Duration(seconds: 20)) {
      return;
    }
    _lastWearableUpdate = now;
    await HomeWidget.saveWidgetData<bool>('wearableConnected', true);
    await HomeWidget.saveWidgetData<int>(
      'wearableUpdatedAt',
      now.millisecondsSinceEpoch,
    );
    await HomeWidget.saveWidgetData<String>(
      'livePulse',
      packet.heartRateBpm > 0 && !packet.syntheticHeartRate
          ? '${packet.heartRateBpm} ${Strings.t('bpm')}'
          : '',
    );
    await HomeWidget.saveWidgetData<String>(
      'liveOxygen',
      packet.spo2Percent > 0 ? '${packet.spo2Percent}%' : '',
    );
    await HomeWidget.saveWidgetData<String>(
      'liveTemperature',
      packet.temperatureC > 0
          ? '${packet.temperatureC.toStringAsFixed(1)} °C'
          : '',
    );
    await HomeWidget.saveWidgetData<String>(
      'liveEcg',
      packet.ecgDemo
          ? Strings.t('androidWidgetEcgDemo')
          : '${packet.ecgMillivolts} mV',
    );
    await _saveVitalsLabels();
    await HomeWidget.updateWidget(name: vitalsProvider);
  }

  static Future<void> updateWearableConnection(bool connected) async {
    if (!Platform.isAndroid) return;
    _lastWearableUpdate = null;
    await HomeWidget.saveWidgetData<bool>('wearableConnected', connected);
    if (connected) {
      await HomeWidget.saveWidgetData<int>('wearableUpdatedAt', 0);
    }
    await _saveVitalsLabels();
    await HomeWidget.updateWidget(name: vitalsProvider);
  }

  static Future<void> _saveDailyLabels() async {
    await HomeWidget.saveWidgetData<String>(
      'dailyWidgetTitle',
      Strings.t('androidWidgetDaily'),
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
      'waterWidgetLabel',
      Strings.t('androidWidgetWater'),
    );
    await HomeWidget.saveWidgetData<String>(
      'waterWidgetUnit',
      Strings.t('waterMlUnit'),
    );
  }

  static Future<void> _saveVitalsLabels() async {
    await HomeWidget.saveWidgetData<String>(
      'vitalsWidgetTitle',
      Strings.t('androidWidgetVitals'),
    );
    await HomeWidget.saveWidgetData<String>(
      'vitalsWidgetLive',
      Strings.t('androidWidgetLive'),
    );
    await HomeWidget.saveWidgetData<String>(
      'vitalsWidgetSaved',
      Strings.t('androidWidgetSaved'),
    );
    await HomeWidget.saveWidgetData<String>(
      'vitalsWidgetNoReading',
      Strings.t('androidWidgetNoReading'),
    );
    await HomeWidget.saveWidgetData<String>(
      'vitalsWidgetPulse',
      Strings.t('androidWidgetPulse'),
    );
    await HomeWidget.saveWidgetData<String>(
      'vitalsWidgetOxygen',
      Strings.t('androidWidgetOxygen'),
    );
    await HomeWidget.saveWidgetData<String>(
      'vitalsWidgetTemperature',
      Strings.t('androidWidgetTemperature'),
    );
    await HomeWidget.saveWidgetData<String>(
      'vitalsWidgetPressure',
      Strings.t('androidWidgetPressure'),
    );
    await HomeWidget.saveWidgetData<String>(
      'vitalsWidgetGlucose',
      Strings.t('androidWidgetGlucose'),
    );
    await HomeWidget.saveWidgetData<String>(
      'vitalsWidgetEcg',
      Strings.t('androidWidgetEcg'),
    );
    await HomeWidget.saveWidgetData<String>(
      'vitalsWidgetEcgHint',
      Strings.t('androidWidgetEcgHint'),
    );
  }

  static Future<void> _saveWaterQuickAddLabels() async {
    await HomeWidget.saveWidgetData<String>(
      'waterQuickAddTitle',
      Strings.t('androidWidgetWaterQuickTitle'),
    );
    await HomeWidget.saveWidgetData<String>(
      'waterQuickAddButton',
      Strings.t('androidWidgetWaterQuickButton'),
    );
    await HomeWidget.saveWidgetData<String>(
      'waterQuickAddReady',
      Strings.t('androidWidgetWaterQuickReady'),
    );
    await HomeWidget.saveWidgetData<String>(
      'waterQuickAddSaved',
      Strings.t('androidWidgetWaterQuickSaved'),
    );
    await HomeWidget.saveWidgetData<String>(
      'waterQuickAddFailed',
      Strings.t('androidWidgetWaterQuickFailed'),
    );
    await HomeWidget.saveWidgetData<String>(
      'waterQuickAddSignIn',
      Strings.t('androidWidgetWaterQuickSignIn'),
    );
    await HomeWidget.saveWidgetData<String>(
      'waterQuickAddSavedRefresh',
      Strings.t('androidWidgetWaterQuickSavedRefresh'),
    );
  }
}
