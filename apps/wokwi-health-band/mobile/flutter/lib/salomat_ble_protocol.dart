import 'dart:typed_data';

/// Decoder for Salomat wearable BLE protocol v1.
/// Firmware sends exactly 20 bytes, little-endian.
class SalomatWearablePacket {
  const SalomatWearablePacket({
    required this.version,
    required this.sequence,
    required this.uptimeMs,
    required this.heartRateBpm,
    required this.stepsToday,
    required this.accelXmg,
    required this.accelYmg,
    required this.accelZmg,
    required this.batteryPercent,
    required this.ppgSensorPresent,
    required this.motionSensorPresent,
    required this.syntheticHeartRate,
  });

  final int version;
  final int sequence;
  final int uptimeMs;
  final int heartRateBpm;
  final int stepsToday;
  final int accelXmg;
  final int accelYmg;
  final int accelZmg;
  final int batteryPercent;
  final bool ppgSensorPresent;
  final bool motionSensorPresent;
  final bool syntheticHeartRate;

  static SalomatWearablePacket decode(List<int> bytes) {
    if (bytes.length != 20) {
      throw FormatException('Expected 20-byte Salomat packet, got ${bytes.length}');
    }
    final data = ByteData.sublistView(Uint8List.fromList(bytes));
    final version = data.getUint8(0);
    if (version != 1) throw FormatException('Unsupported protocol version: $version');
    final flags = data.getUint8(19);
    return SalomatWearablePacket(
      version: version,
      sequence: data.getUint16(1, Endian.little),
      uptimeMs: data.getUint32(3, Endian.little),
      heartRateBpm: data.getUint8(7),
      stepsToday: data.getUint32(8, Endian.little),
      accelXmg: data.getInt16(12, Endian.little),
      accelYmg: data.getInt16(14, Endian.little),
      accelZmg: data.getInt16(16, Endian.little),
      batteryPercent: data.getUint8(18),
      ppgSensorPresent: (flags & 0x01) != 0,
      motionSensorPresent: (flags & 0x02) != 0,
      syntheticHeartRate: (flags & 0x04) != 0,
    );
  }
}

/// Command bytes written to the Control characteristic.
abstract final class SalomatBleCommand {
  static const requestSnapshot = 0x01;
  static const requestHistory = 0x02;
  static const ping = 0x03;
}

/// Stable UUIDs shared by firmware and mobile app.
abstract final class SalomatBleUuids {
  static const service = '7b7e0001-8f4a-4c2b-9d31-6a5e7f100001';
  static const live = '7b7e0002-8f4a-4c2b-9d31-6a5e7f100001';
  static const control = '7b7e0003-8f4a-4c2b-9d31-6a5e7f100001';
  static const history = '7b7e0004-8f4a-4c2b-9d31-6a5e7f100001';
  static const battery = '7b7e0005-8f4a-4c2b-9d31-6a5e7f100001';
  static const deviceInfo = '7b7e0006-8f4a-4c2b-9d31-6a5e7f100001';
  static const sos = '7b7e0007-8f4a-4c2b-9d31-6a5e7f100001';
}
