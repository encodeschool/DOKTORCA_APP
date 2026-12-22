import 'dart:async';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'salomat_ble_protocol.dart';

/// BLE transport for the Salomat ESP32 prototype.
/// Persist decoded packets in the app's local database before backend sync.
class SalomatBleService {
  BluetoothDevice? _device;
  BluetoothCharacteristic? _live, _control, _history, _battery, _deviceInfo, _sos;
  StreamSubscription<List<int>>? _liveSub, _historySub, _sosSub;
  StreamSubscription<BluetoothConnectionState>? _connectionSub;

  final _measurements = StreamController<SalomatWearablePacket>.broadcast();
  final _historyPackets = StreamController<SalomatWearablePacket>.broadcast();
  final _sosEvents = StreamController<bool>.broadcast();
  final _connectionStates = StreamController<BluetoothConnectionState>.broadcast();

  Stream<SalomatWearablePacket> get measurements => _measurements.stream;
  Stream<SalomatWearablePacket> get history => _historyPackets.stream;
  Stream<bool> get sosEvents => _sosEvents.stream;
  Stream<BluetoothConnectionState> get connectionStates => _connectionStates.stream;
  BluetoothDevice? get connectedDevice => _device;

  Future<List<ScanResult>> scan({Duration timeout = const Duration(seconds: 8)}) async {
    await FlutterBluePlus.startScan(
      withServices: [Guid(SalomatBleUuids.service)],
      timeout: timeout,
    );
    return FlutterBluePlus.scanResults
        .firstWhere((results) => results.isNotEmpty)
        .timeout(timeout + const Duration(seconds: 2), onTimeout: () => <ScanResult>[]);
  }

  Future<void> connect(BluetoothDevice device) async {
    await disconnect();
    _device = device;
    _connectionSub = device.connectionState.listen(_connectionStates.add);
    await device.connect(timeout: const Duration(seconds: 15), autoConnect: false);

    final services = await device.discoverServices();
    final matches = services.where((s) => s.uuid == Guid(SalomatBleUuids.service));
    if (matches.isEmpty) {
      await disconnect();
      throw StateError('Connected device does not expose the Salomat GATT service.');
    }
    for (final c in matches.first.characteristics) {
      if (c.uuid == Guid(SalomatBleUuids.live)) _live = c;
      if (c.uuid == Guid(SalomatBleUuids.control)) _control = c;
      if (c.uuid == Guid(SalomatBleUuids.history)) _history = c;
      if (c.uuid == Guid(SalomatBleUuids.battery)) _battery = c;
      if (c.uuid == Guid(SalomatBleUuids.deviceInfo)) _deviceInfo = c;
      if (c.uuid == Guid(SalomatBleUuids.sos)) _sos = c;
    }
    if (_live == null || _control == null || _history == null) {
      await disconnect();
      throw StateError('Salomat GATT profile is incomplete.');
    }

    // Subscribe before requesting history/snapshot so notifications are not missed.
    await _live!.setNotifyValue(true);
    await _history!.setNotifyValue(true);
    _liveSub = _live!.onValueReceived.listen(_decodeLive);
    _historySub = _history!.onValueReceived.listen(_decodeHistory);
    if (_sos != null) {
      await _sos!.setNotifyValue(true);
      _sosSub = _sos!.onValueReceived.listen((bytes) {
        if (bytes.isNotEmpty) _sosEvents.add(bytes.first == 1);
      });
    }
    _decodeLive(await _live!.read());
  }

  void _decodeLive(List<int> bytes) {
    if (bytes.length != 20) return; // PONG is a separate 4-byte notification.
    try { _measurements.add(SalomatWearablePacket.decode(bytes)); }
    on FormatException catch (e, st) { _measurements.addError(e, st); }
  }

  void _decodeHistory(List<int> bytes) {
    if (bytes.length != 20) return;
    try { _historyPackets.add(SalomatWearablePacket.decode(bytes)); }
    on FormatException catch (e, st) { _historyPackets.addError(e, st); }
  }

  Future<int?> readBatteryPercent() async {
    final c = _battery;
    if (c == null) return null;
    final bytes = await c.read();
    return bytes.isEmpty ? null : bytes.first.clamp(0, 100).toInt();
  }

  Future<String?> readDeviceInfo() async {
    final c = _deviceInfo;
    return c == null ? null : String.fromCharCodes(await c.read());
  }

  Future<void> requestSnapshot() => _send(SalomatBleCommand.requestSnapshot);
  Future<void> requestHistory() => _send(SalomatBleCommand.requestHistory);
  Future<void> ping() => _send(SalomatBleCommand.ping);

  Future<void> _send(int command) async {
    final c = _control;
    if (c == null) throw StateError('Salomat band is not connected.');
    await c.write([command], withoutResponse: false);
  }

  Future<void> disconnect() async {
    await _liveSub?.cancel(); await _historySub?.cancel(); await _sosSub?.cancel();
    await _connectionSub?.cancel();
    _liveSub = null; _historySub = null; _sosSub = null; _connectionSub = null;
    final device = _device;
    _device = null;
    _live = null; _control = null; _history = null; _battery = null; _deviceInfo = null; _sos = null;
    if (device != null) {
      try { await device.disconnect(); } catch (_) { /* already disconnected */ }
    }
  }

  Future<void> dispose() async {
    await disconnect();
    await _measurements.close(); await _historyPackets.close();
    await _sosEvents.close(); await _connectionStates.close();
  }
}
