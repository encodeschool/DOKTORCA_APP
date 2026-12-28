import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salomat/core/theme.dart';
import 'package:salomat/features/health/pulse_monitor_screen.dart';
import 'package:salomat/features/health/salomat_ble_protocol.dart';
import 'package:salomat/localization/strings.dart';

void main() {
  testWidgets('pulse monitor presents the live estimate and demo notice',
      (tester) async {
    Strings.language.value = 'en';
    addTearDown(() => Strings.language.value = 'uz');
    final measurements = StreamController<SalomatWearablePacket>.broadcast();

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
      syntheticHeartRate: true,
      ecgDemo: true,
      xrayDemo: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: PulseMonitorScreen(
          initialPacket: packet,
          measurements: measurements.stream,
          connectionStates: const Stream.empty(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Pulse monitor'), findsOneWidget);
    expect(find.text('72'), findsOneWidget);
    expect(find.text('Demo estimate'), findsOneWidget);
    expect(find.text('Pulse sensor'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('not a diagnosis'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('not a diagnosis'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, 1200));
    await tester.pump();

    measurements.add(
      SalomatWearablePacket(
        version: packet.version,
        sequence: 2,
        uptimeMs: 2000,
        heartRateBpm: 84,
        spo2Percent: packet.spo2Percent,
        temperatureC: packet.temperatureC,
        stepsToday: packet.stepsToday,
        accelXmg: packet.accelXmg,
        accelYmg: packet.accelYmg,
        accelZmg: packet.accelZmg,
        batteryPercent: packet.batteryPercent,
        ecgMillivolts: packet.ecgMillivolts,
        xrayStatus: packet.xrayStatus,
        xrayQuality: packet.xrayQuality,
        ppgSensorPresent: packet.ppgSensorPresent,
        motionSensorPresent: packet.motionSensorPresent,
        syntheticHeartRate: false,
        ecgDemo: packet.ecgDemo,
        xrayDemo: packet.xrayDemo,
      ),
    );
    await tester.pump();

    expect(find.text('84'), findsOneWidget);
    expect(find.text('Demo estimate'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(ListView), const Offset(0, 1200));
    await tester.pump();
    measurements.add(
      SalomatWearablePacket(
        version: packet.version,
        sequence: 3,
        uptimeMs: 3000,
        heartRateBpm: 0,
        spo2Percent: 0,
        temperatureC: packet.temperatureC,
        stepsToday: packet.stepsToday,
        accelXmg: packet.accelXmg,
        accelYmg: packet.accelYmg,
        accelZmg: packet.accelZmg,
        batteryPercent: packet.batteryPercent,
        ecgMillivolts: packet.ecgMillivolts,
        xrayStatus: packet.xrayStatus,
        xrayQuality: packet.xrayQuality,
        ppgSensorPresent: packet.ppgSensorPresent,
        motionSensorPresent: packet.motionSensorPresent,
        syntheticHeartRate: false,
        ecgDemo: packet.ecgDemo,
        xrayDemo: packet.xrayDemo,
      ),
    );
    await tester.pump();

    expect(find.text('No reading'), findsWidgets);
    expect(find.text('84 bpm'), findsNothing);
    expect(find.text('0 bpm'), findsNothing);
    expect(find.text('0%'), findsNothing);
    expect(tester.takeException(), isNull);
    await measurements.close();
  });
}
