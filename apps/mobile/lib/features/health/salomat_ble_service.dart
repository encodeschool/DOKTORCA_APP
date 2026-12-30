import 'dart:async';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'salomat_ble_protocol.dart';

class SalomatBleService {
  BluetoothDevice? _device;
  BluetoothCharacteristic? _live;
  BluetoothCharacteristic? _control;
  BluetoothCharacteristic? _history;
  BluetoothCharacteristic? _battery;
  BluetoothCharacteristic? _deviceInfo;
  BluetoothCharacteristic? _sos;
  BluetoothCharacteristic? _xray;
  StreamSubscription<List<int>>? _liveSub;
  StreamSubscription<List<int>>? _historySub;
  StreamSubscription<List<int>>? _sosSub;
  StreamSubscription<List<int>>? _xraySub;
  StreamSubscription<BluetoothConnectionState>? _connectionSub;

  final _measurements = StreamController<SalomatWearablePacket>.broadcast();
  final _historyPackets = StreamController<SalomatWearablePacket>.broadcast();
  final _sosEvents = StreamController<SalomatSosEvent>.broadcast();
  final _xrayEvents = StreamController<SalomatXrayStatus>.broadcast();
  final _connectionStates =
      StreamController<BluetoothConnectionState>.broadcast();

  Stream<SalomatWearablePacket> get measurements => _measurements.stream;
  Stream<SalomatWearablePacket> get history => _historyPackets.stream;
  Stream<SalomatSosEvent> get sosEvents => _sosEvents.stream;
  Stream<SalomatXrayStatus> get xrayEvents => _xrayEvents.stream;
  Stream<BluetoothConnectionState> get connectionStates =>
      _connectionStates.stream;
  BluetoothDevice? get connectedDevice => _device;

  Future<List<ScanResult>> scan({
    Duration timeout = const Duration(seconds: 8),
  }) async {
    await FlutterBluePlus.startScan(
      withServices: [Guid(SalomatBleUuids.service)],
      timeout: timeout,
    );
    return FlutterBluePlus.scanResults
        .firstWhere((results) => results.isNotEmpty)
        .timeout(
          timeout + const Duration(seconds: 2),
          onTimeout: () => <ScanResult>[],
        );
  }

  Future<void> connect(BluetoothDevice device) async {
    await disconnect();
    _device = device;
    _connectionSub = device.connectionState.listen(_connectionStates.add);
    await device.connect(
      timeout: const Duration(seconds: 15),
      autoConnect: false,
    );

    final services = await device.discoverServices();
    final matches = services
        .where((service) => service.uuid == Guid(SalomatBleUuids.service));
    if (matches.isEmpty) {
      await disconnect();
      throw StateError(
        'Connected device does not expose the Salomat GATT service.',
      );
    }
    for (final characteristic in matches.first.characteristics) {
      if (characteristic.uuid == Guid(SalomatBleUuids.live)) {
        _live = characteristic;
      } else if (characteristic.uuid == Guid(SalomatBleUuids.control)) {
        _control = characteristic;
      } else if (characteristic.uuid == Guid(SalomatBleUuids.history)) {
        _history = characteristic;
      } else if (characteristic.uuid == Guid(SalomatBleUuids.battery)) {
        _battery = characteristic;
      } else if (characteristic.uuid == Guid(SalomatBleUuids.deviceInfo)) {
        _deviceInfo = characteristic;
      } else if (characteristic.uuid == Guid(SalomatBleUuids.sos)) {
        _sos = characteristic;
      } else if (characteristic.uuid == Guid(SalomatBleUuids.xray)) {
        _xray = characteristic;
      }
    }
    if (_live == null || _control == null || _history == null) {
      await disconnect();
      throw StateError('Salomat GATT profile is incomplete.');
    }

    await _live!.setNotifyValue(true);
    await _history!.setNotifyValue(true);
    _liveSub = _live!.onValueReceived.listen(_decodeLive);
    _historySub = _history!.onValueReceived.listen(_decodeHistory);
    if (_sos != null) {
      await _sos!.setNotifyValue(true);
      _sosSub = _sos!.onValueReceived.listen((bytes) {
        if (bytes.isNotEmpty) {
          _sosEvents.add(SalomatSosEvent.decode(bytes));
        }
      });
    }
    if (_xray != null) {
      await _xray!.setNotifyValue(true);
      _xraySub = _xray!.onValueReceived.listen(_decodeXray);
    }
    _decodeLive(await _live!.read());
  }

  void _decodeLive(List<int> bytes) {
    try {
      _measurements.add(SalomatWearablePacket.decode(bytes));
    } on FormatException catch (error, stackTrace) {
      _measurements.addError(error, stackTrace);
    }
  }

  void _decodeHistory(List<int> bytes) {
    try {
      _historyPackets.add(SalomatWearablePacket.decode(bytes));
    } on FormatException catch (error, stackTrace) {
      _historyPackets.addError(error, stackTrace);
    }
  }

  void _decodeXray(List<int> bytes) {
    try {
      _xrayEvents.add(SalomatXrayStatus.decode(bytes));
    } on FormatException catch (error, stackTrace) {
      _xrayEvents.addError(error, stackTrace);
    }
  }

  Future<int?> readBatteryPercent() async {
    final bytes = await _battery?.read();
    if (bytes == null || bytes.isEmpty) return null;
    return bytes.first.clamp(0, 100).toInt();
  }

  Future<String?> readDeviceInfo() async {
    final bytes = await _deviceInfo?.read();
    return bytes == null ? null : String.fromCharCodes(bytes);
  }

  Future<void> requestSnapshot() => _send(SalomatBleCommand.requestSnapshot);
  Future<void> requestHistory() => _send(SalomatBleCommand.requestHistory);
  Future<void> ping() => _send(SalomatBleCommand.ping);
  Future<void> startXrayDemoScan() =>
      _send(SalomatBleCommand.startXrayDemoScan);
  Future<void> resetSteps() => _send(SalomatBleCommand.resetSteps);

  Future<void> triggerSosTest({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final eventReceived = Completer<void>();
    final subscription = sosEvents.listen((event) {
      if (event.active && event.isTest && !eventReceived.isCompleted) {
        eventReceived.complete();
      }
    });
    try {
      await _send(SalomatBleCommand.triggerSosTest);
      await eventReceived.future.timeout(timeout);
    } finally {
      await subscription.cancel();
    }
  }

  Future<void> _send(int command) async {
    final control = _control;
    if (control == null) {
      throw StateError('Salomat band is not connected.');
    }
    await control.write([command], withoutResponse: false);
  }

  Future<void> disconnect() async {
    await _liveSub?.cancel();
    await _historySub?.cancel();
    await _sosSub?.cancel();
    await _xraySub?.cancel();
    await _connectionSub?.cancel();
    _liveSub = null;
    _historySub = null;
    _sosSub = null;
    _xraySub = null;
    _connectionSub = null;
    final device = _device;
    _device = null;
    _live = null;
    _control = null;
    _history = null;
    _battery = null;
    _deviceInfo = null;
    _sos = null;
    _xray = null;
    if (device != null) {
      try {
        await device.disconnect();
      } catch (_) {
        // Already disconnected.
      }
    }
  }

  Future<void> dispose() async {
    await disconnect();
    await _measurements.close();
    await _historyPackets.close();
    await _sosEvents.close();
    await _xrayEvents.close();
    await _connectionStates.close();
  }
}
