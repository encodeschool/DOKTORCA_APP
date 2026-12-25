import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../localization/strings.dart';
import '../../widgets/glass_surface.dart';
import 'salomat_ble_protocol.dart';
import 'salomat_ble_service.dart';

class WearableBandPanel extends StatefulWidget {
  const WearableBandPanel({super.key});

  @override
  State<WearableBandPanel> createState() => _WearableBandPanelState();
}

class _WearableBandPanelState extends State<WearableBandPanel> {
  final _service = SalomatBleService();
  StreamSubscription<SalomatWearablePacket>? _packetSub;
  StreamSubscription<SalomatXrayStatus>? _xraySub;
  StreamSubscription<bool>? _sosSub;
  StreamSubscription<BluetoothConnectionState>? _connectionSub;
  SalomatWearablePacket? _packet;
  SalomatXrayStatus? _xray;
  bool _connected = false;
  bool _scanning = false;
  bool _sosActive = false;
  int? _battery;
  String? _error;

  @override
  void initState() {
    super.initState();
    _packetSub = _service.measurements.listen((packet) {
      if (!mounted) return;
      setState(() => _packet = packet);
    });
    _xraySub = _service.xrayEvents.listen((status) {
      if (!mounted) return;
      setState(() => _xray = status);
    });
    _sosSub = _service.sosEvents.listen((active) {
      if (!mounted) return;
      setState(() => _sosActive = active);
    });
    _connectionSub = _service.connectionStates.listen((state) {
      if (!mounted) return;
      setState(() => _connected = state == BluetoothConnectionState.connected);
    });
  }

  Future<bool> _requestPermissions() async {
    if (Platform.isIOS) {
      return (await Permission.bluetooth.request()).isGranted;
    }
    if (Platform.isAndroid) {
      final statuses = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
      ].request();
      return statuses.values.every((status) => status.isGranted);
    }
    return true;
  }

  Future<void> _connect() async {
    setState(() {
      _scanning = true;
      _error = null;
    });
    try {
      if (!await _requestPermissions()) {
        throw StateError(Strings.t('bandPermissionDenied'));
      }
      final results = await _service.scan();
      if (results.isEmpty) {
        throw StateError(Strings.t('bandNotFound'));
      }
      await _service.connect(results.first.device);
      await _service.requestSnapshot();
      _battery = await _service.readBatteryPercent();
      if (mounted) setState(() => _connected = true);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _disconnect() async {
    await _service.disconnect();
    if (!mounted) return;
    setState(() {
      _connected = false;
      _packet = null;
      _xray = null;
      _battery = null;
      _sosActive = false;
    });
  }

  Future<void> _runCommand(Future<void> Function() command) async {
    try {
      await command();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  @override
  void dispose() {
    _packetSub?.cancel();
    _xraySub?.cancel();
    _sosSub?.cancel();
    _connectionSub?.cancel();
    _service.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final packet = _packet;

    return GlassSurface(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.bluetooth_rounded,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      Strings.t('bandTitle'),
                      style: text.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      _connected
                          ? Strings.t('bandConnected')
                          : Strings.t('bandDisconnected'),
                      style: text.bodySmall?.copyWith(
                        color: _connected
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: _scanning
                    ? null
                    : _connected
                        ? _disconnect
                        : _connect,
                icon: _scanning
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        _connected
                            ? Icons.link_off_rounded
                            : Icons.bluetooth_searching_rounded,
                      ),
                label: Text(
                  _scanning
                      ? Strings.t('bandScanning')
                      : _connected
                          ? Strings.t('bandDisconnect')
                          : Strings.t('bandConnect'),
                ),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: text.bodySmall?.copyWith(color: scheme.error),
            ),
          ],
          if (_connected && packet != null) ...[
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final metrics = [
                  _BandMetric(
                    icon: Icons.directions_walk_rounded,
                    label: Strings.t('bandSteps'),
                    value: '${packet.stepsToday}',
                  ),
                  _BandMetric(
                    icon: Icons.favorite_rounded,
                    label: Strings.t('bandHeartRate'),
                    value: '${packet.heartRateBpm} bpm',
                    note: packet.syntheticHeartRate
                        ? Strings.t('bandDemoOnly')
                        : null,
                  ),
                  _BandMetric(
                    icon: Icons.water_drop_outlined,
                    label: Strings.t('bandSpO2'),
                    value: '${packet.spo2Percent}%',
                  ),
                  _BandMetric(
                    icon: Icons.thermostat_outlined,
                    label: Strings.t('bandTemperature'),
                    value: '${packet.temperatureC.toStringAsFixed(1)} °C',
                  ),
                  _BandMetric(
                    icon: Icons.monitor_heart_outlined,
                    label: Strings.t('bandECG'),
                    value: '${packet.ecgMillivolts} mV',
                    note: Strings.t('bandDemoOnly'),
                  ),
                  _BandMetric(
                    icon: Icons.battery_std_rounded,
                    label: Strings.t('bandBattery'),
                    value: '${_battery ?? packet.batteryPercent}%',
                  ),
                ];
                final columns = constraints.maxWidth >= 500 ? 3 : 2;

                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: metrics.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    mainAxisExtent: 116,
                  ),
                  itemBuilder: (context, index) => metrics[index],
                );
              },
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withAlpha(90),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(
                    _sosActive
                        ? Icons.emergency_rounded
                        : Icons.health_and_safety_outlined,
                    color: _sosActive ? scheme.error : scheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _sosActive
                          ? Strings.t('bandSosActive')
                          : Strings.t('bandSosIdle'),
                      style: text.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '${Strings.t('bandXray')}: ${_xrayLabel(_xray)}',
              style: text.bodySmall,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _runCommand(_service.startXrayDemoScan),
                  icon: const Icon(Icons.document_scanner_outlined),
                  label: Text(Strings.t('bandStartXray')),
                ),
                TextButton.icon(
                  onPressed: () => _runCommand(_service.resetSteps),
                  icon: const Icon(Icons.restart_alt_rounded),
                  label: Text(Strings.t('bandResetSteps')),
                ),
              ],
            ),
          ],
          if (_connected && packet == null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                Strings.t('bandWaiting'),
                style: text.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _xrayLabel(SalomatXrayStatus? status) {
    if (status == null) return Strings.t('bandXrayIdle');
    if (status.isScanning) return Strings.t('bandXrayScanning');
    if (status.isComplete) {
      return '${Strings.t('bandXrayComplete')} ${status.quality}%';
    }
    return Strings.t('bandXrayIdle');
  }
}

class _BandMetric extends StatelessWidget {
  const _BandMetric({
    required this.icon,
    required this.label,
    required this.value,
    this.note,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withAlpha(90),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: scheme.primary),
          const SizedBox(height: 7),
          Text(
            label,
            style: text.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          Text(
            value,
            style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          if (note != null)
            Text(
              note!,
              style: text.labelSmall?.copyWith(color: scheme.secondary),
            ),
        ],
      ),
    );
  }
}
