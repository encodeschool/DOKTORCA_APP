import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salomat/core/theme.dart';
import 'package:salomat/features/health/ecg_monitor_screen.dart';
import 'package:salomat/features/health/salomat_ble_protocol.dart';
import 'package:salomat/localization/strings.dart';

void main() {
  testWidgets('ECG monitor shows live readings and waveform disclaimer',
      (tester) async {
    Strings.language.value = 'en';
    addTearDown(() => Strings.language.value = 'uz');

    const packet = SalomatWearablePacket(
      version: 2,
      sequence: 1,
      uptimeMs: 1000,
      heartRateBpm: 72,
      spo2Percent: 97,
      temperatureC: 36.5,
      stepsToday: 100,
      accelXmg: 0,
      accelYmg: 0,
      accelZmg: 1000,
      batteryPercent: 80,
      ecgMillivolts: 42,
      xrayStatus: 0,
      xrayQuality: 0,
      ppgSensorPresent: true,
      motionSensorPresent: true,
      syntheticHeartRate: false,
      ecgDemo: true,
      xrayDemo: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const EcgMonitorScreen(
          initialPacket: packet,
          measurements: Stream.empty(),
          connectionStates: Stream.empty(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('ECG monitor'), findsOneWidget);
    expect(find.text('Illustrative waveform'), findsOneWidget);
    expect(find.text('Demo reading'), findsOneWidget);
    expect(find.textContaining('not a recorded ECG'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
