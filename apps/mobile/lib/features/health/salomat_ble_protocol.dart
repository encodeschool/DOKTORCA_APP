import 'dart:typed_data';

/// Salomat wearable GATT protocol v2.
class SalomatWearablePacket {
  const SalomatWearablePacket({
    required this.version,
    required this.sequence,
    required this.uptimeMs,
    required this.heartRateBpm,
    required this.spo2Percent,
    required this.temperatureC,
    required this.stepsToday,
    required this.accelXmg,
    required this.accelYmg,
    required this.accelZmg,
    required this.batteryPercent,
    required this.ecgMillivolts,
    required this.xrayStatus,
    required this.xrayQuality,
    required this.ppgSensorPresent,
    required this.motionSensorPresent,
    required this.syntheticHeartRate,
    required this.ecgDemo,
    required this.xrayDemo,
  });

  final int version;
  final int sequence;
  final int uptimeMs;
  final int heartRateBpm;
  final int spo2Percent;
  final double temperatureC;
  final int stepsToday;
  final int accelXmg;
  final int accelYmg;
  final int accelZmg;
  final int batteryPercent;
  final int ecgMillivolts;
  final int xrayStatus;
  final int xrayQuality;
  final bool ppgSensorPresent;
  final bool motionSensorPresent;
  final bool syntheticHeartRate;
  final bool ecgDemo;
  final bool xrayDemo;

  static SalomatWearablePacket decode(List<int> bytes) {
    if (bytes.length != 32) {
      throw FormatException(
        'Expected 32-byte Salomat packet, got ${bytes.length}',
      );
    }
    final data = ByteData.sublistView(Uint8List.fromList(bytes));
    final version = data.getUint8(0);
    if (version != 2) {
      throw FormatException('Unsupported protocol version: $version');
    }
    final flags = data.getUint8(26);
    return SalomatWearablePacket(
      version: version,
      sequence: data.getUint16(1, Endian.little),
      uptimeMs: data.getUint32(3, Endian.little),
      heartRateBpm: data.getUint8(7),
      spo2Percent: data.getUint8(8),
      temperatureC: data.getInt16(9, Endian.little) / 10,
      stepsToday: data.getUint32(11, Endian.little),
      accelXmg: data.getInt16(15, Endian.little),
      accelYmg: data.getInt16(17, Endian.little),
      accelZmg: data.getInt16(19, Endian.little),
      batteryPercent: data.getUint8(21),
      ecgMillivolts: data.getInt16(22, Endian.little),
      xrayStatus: data.getUint8(24),
      xrayQuality: data.getUint8(25),
      ppgSensorPresent: (flags & 0x01) != 0,
      motionSensorPresent: (flags & 0x02) != 0,
      syntheticHeartRate: (flags & 0x04) != 0,
      ecgDemo: (flags & 0x08) != 0,
      xrayDemo: (flags & 0x10) != 0,
    );
  }
}

class SalomatXrayStatus {
  const SalomatXrayStatus({
    required this.status,
    required this.quality,
    required this.demoOnly,
  });

  final int status;
  final int quality;
  final bool demoOnly;

  bool get isScanning => status == 1;
  bool get isComplete => status == 2;

  static SalomatXrayStatus decode(List<int> bytes) {
    if (bytes.length != 4) {
      throw FormatException(
        'Expected 4-byte X-ray status packet, got ${bytes.length}',
      );
    }
    return SalomatXrayStatus(
      status: bytes[0],
      quality: bytes[1],
      demoOnly: bytes[3] == 1,
    );
  }
}

class SalomatSosEvent {
  const SalomatSosEvent({required this.active, required this.isTest});

  final bool active;
  final bool isTest;

  static SalomatSosEvent decode(List<int> bytes) {
    if (bytes.isEmpty) {
      throw const FormatException('Expected a non-empty SOS event.');
    }
    return SalomatSosEvent(
      active: bytes.first == 1,
      isTest: bytes.length > 1 && bytes[1] == 1,
    );
  }
}

abstract final class SalomatBleCommand {
  static const requestSnapshot = 0x01;
  static const requestHistory = 0x02;
  static const ping = 0x03;
  static const startXrayDemoScan = 0x04;
  static const resetSteps = 0x05;
  static const triggerSosTest = 0x06;
}

abstract final class SalomatBleUuids {
  static const service = '7b7e0001-8f4a-4c2b-9d31-6a5e7f100001';
  static const live = '7b7e0002-8f4a-4c2b-9d31-6a5e7f100001';
  static const control = '7b7e0003-8f4a-4c2b-9d31-6a5e7f100001';
  static const history = '7b7e0004-8f4a-4c2b-9d31-6a5e7f100001';
  static const battery = '7b7e0005-8f4a-4c2b-9d31-6a5e7f100001';
  static const deviceInfo = '7b7e0006-8f4a-4c2b-9d31-6a5e7f100001';
  static const sos = '7b7e0007-8f4a-4c2b-9d31-6a5e7f100001';
  static const xray = '7b7e0008-8f4a-4c2b-9d31-6a5e7f100001';
}
