import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api_client.dart';
import '../../localization/strings.dart';
import '../../widgets/glass_surface.dart';
import 'salomat_ble_protocol.dart';
import 'salomat_ble_service.dart';
import 'ecg_monitor_screen.dart';
import 'health_widget_sync.dart';
import 'pulse_monitor_screen.dart';

class WearableBandPanel extends StatefulWidget {
  const WearableBandPanel({super.key});

  @override
  State<WearableBandPanel> createState() => _WearableBandPanelState();
}

class _WearableBandPanelState extends State<WearableBandPanel>
    with AutomaticKeepAliveClientMixin<WearableBandPanel> {
  static const _savedDeviceIdKey = 'salomat_wearable_band_remote_id';

  final _service = SalomatBleService();
  StreamSubscription<SalomatWearablePacket>? _packetSub;
  StreamSubscription<SalomatXrayStatus>? _xraySub;
  StreamSubscription<SalomatSosEvent>? _sosSub;
  StreamSubscription<BluetoothConnectionState>? _connectionSub;
  SalomatWearablePacket? _packet;
  SalomatXrayStatus? _xray;
  bool _connected = false;
  bool _scanning = false;
  bool _restoringConnection = false;
  bool _sosActive = false;
  bool _sendingSos = false;
  bool _physicalSosForwarded = false;
  int? _battery;
  String? _error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _packetSub = _service.measurements.listen((packet) {
      if (!mounted) return;
      setState(() => _packet = packet);
      unawaited(HealthWidgetSync.updateWearablePacket(packet));
    });
    _xraySub = _service.xrayEvents.listen((status) {
      if (!mounted) return;
      setState(() => _xray = status);
    });
    _sosSub = _service.sosEvents.listen((active) {
      if (!mounted) return;
      setState(() => _sosActive = active.active);
      if (!active.active && !active.isTest) {
        _physicalSosForwarded = false;
      } else if (active.active && !active.isTest) {
        unawaited(_forwardPhysicalSos());
      }
    });
    _connectionSub = _service.connectionStates.listen((state) {
      if (!mounted) return;
      setState(() {
        _connected = state == BluetoothConnectionState.connected;
        unawaited(
          HealthWidgetSync.updateWearableConnection(_connected),
        );
        if (_connected) {
          _error = null;
        } else {
          _physicalSosForwarded = false;
          _packet = null;
          _xray = null;
          _battery = null;
          _sosActive = false;
        }
      });
    });
    unawaited(_restoreSavedConnection());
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
      _restoringConnection = false;
      _error = null;
    });
    try {
      if (!await _requestPermissions()) {
        throw StateError(Strings.t('bandPermissionDenied'));
      }
      if (!mounted) return;
      final results = await _service.scan();
      if (results.isEmpty) {
        throw StateError(Strings.t('bandNotFound'));
      }
      if (!mounted) return;
      await _connectDevice(results.first.device);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _restoreSavedConnection() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final remoteId = preferences.getString(_savedDeviceIdKey);
      if (remoteId == null || remoteId.isEmpty || !mounted) return;

      setState(() {
        _scanning = true;
        _restoringConnection = true;
        _error = null;
      });
      if (!await _requestPermissions()) {
        throw StateError(Strings.t('bandPermissionDenied'));
      }
      if (!mounted) return;

      await _connectDevice(BluetoothDevice.fromId(remoteId));
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) {
        setState(() {
          _scanning = false;
          _restoringConnection = false;
        });
      }
    }
  }

  Future<void> _connectDevice(BluetoothDevice device) async {
    await _service.connect(device);
    if (!mounted) {
      await _service.disconnect();
      return;
    }
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_savedDeviceIdKey, device.remoteId.str);
    await _service.requestSnapshot();
    final battery = await _service.readBatteryPercent();
    if (!mounted) return;
    setState(() {
      _connected = true;
      _battery = battery;
      _error = null;
      _restoringConnection = false;
    });
  }

  Future<void> _disconnect() async {
    await _service.disconnect();
    Object? persistenceError;
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.remove(_savedDeviceIdKey);
    } catch (error) {
      persistenceError = error;
    }
    if (!mounted) return;
    setState(() {
      _connected = false;
      _scanning = false;
      _restoringConnection = false;
      _packet = null;
      _xray = null;
      _battery = null;
      _sosActive = false;
      _error = persistenceError?.toString();
    });
  }

  Future<void> _runCommand(Future<void> Function() command) async {
    try {
      await command();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  Future<void> _sendSosTest() async {
    if (_sendingSos || !_connected) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(Strings.t('bandSosTestConfirmTitle')),
        content: Text(Strings.t('bandSosTestConfirmBody')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(Strings.t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(Strings.t('bandSosTestButton')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _sendingSos = true;
      _error = null;
    });
    try {
      await _service.triggerSosTest();
      final recipients = await _postSos(test: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_sosSentMessage(test: true, recipients: recipients)),
        ),
      );
    } catch (error) {
      _showSosError(error);
    } finally {
      if (mounted) setState(() => _sendingSos = false);
    }
  }

  Future<void> _forwardPhysicalSos() async {
    if (_physicalSosForwarded || _sendingSos) return;
    _physicalSosForwarded = true;
    setState(() {
      _sendingSos = true;
      _error = null;
    });
    try {
      final recipients = await _postSos(test: false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_sosSentMessage(test: false, recipients: recipients)),
        ),
      );
    } catch (error) {
      _showSosError(error);
    } finally {
      if (mounted) setState(() => _sendingSos = false);
    }
  }

  Future<List<String>> _postSos({required bool test}) async {
    final location = test ? null : await _currentSosLocation();
    final response = await ApiClient.instance.post(
      test ? '/health-id/sos-test' : '/health-id/sos',
      body: location,
    );
    final result =
        response is Map<String, dynamic> ? response['recipients'] : null;
    if (result is! List || result.isEmpty) {
      throw const FormatException(
        'The server did not confirm any SOS recipients.',
      );
    }
    final recipients = <String>[];
    for (final item in result) {
      if (item is! Map<String, dynamic> ||
          item['name'] is! String ||
          item['role'] is! String) {
        throw const FormatException(
          'The server returned an invalid SOS recipient.',
        );
      }
      final route = switch (item['source']) {
        'NEAREST_DOCTOR' => Strings.t('bandSosNearestDoctor'),
        'LAST_VISITED_DOCTOR' => Strings.t('bandSosLastVisitedDoctor'),
        _ => null,
      };
      recipients.add(
        '${item['name']} (${item['role']}${route == null ? '' : ', $route'})',
      );
    }
    return recipients;
  }

  Future<Map<String, double>?> _currentSosLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return null;
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 5),
      );
      return {
        'latitude': position.latitude,
        'longitude': position.longitude,
      };
    } on TimeoutException {
      return null;
    } on LocationServiceDisabledException {
      return null;
    } on PermissionDeniedException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  String _sosSentMessage({
    required bool test,
    required List<String> recipients,
  }) {
    final key = test ? 'bandSosTestSent' : 'bandSosAlertSent';
    return Strings.t(key).replaceFirst('{recipients}', recipients.join(', '));
  }

  void _showSosError(Object error) {
    if (!mounted) return;
    final message = error is ApiException &&
            error.statusCode == 404 &&
            error.message == 'Not found'
        ? Strings.t('bandSosBackendOutdated')
        : error.toString();
    setState(() => _error = message);
  }

  @override
  void dispose() {
    _packetSub?.cancel();
    _xraySub?.cancel();
    _sosSub?.cancel();
    _connectionSub?.cancel();
    if (_connected) {
      unawaited(HealthWidgetSync.updateWearableConnection(false));
    }
    _service.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final packet = _packet;
    final statusColor = _connected
        ? scheme.primary
        : _restoringConnection
            ? scheme.onSurfaceVariant
            : scheme.error;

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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: statusColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            _connected
                                ? Strings.t('bandConnected')
                                : _restoringConnection
                                    ? Strings.t('bandConnecting')
                                    : Strings.t('bandDisconnected'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(color: statusColor),
                          ),
                        ),
                      ],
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
                      ? Strings.t(
                          _restoringConnection
                              ? 'bandConnecting'
                              : 'bandScanning',
                        )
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
                    value: packet.heartRateBpm > 0
                        ? '${packet.heartRateBpm} bpm'
                        : Strings.t('pulseNoReading'),
                    note: packet.syntheticHeartRate
                        ? Strings.t('bandDemoOnly')
                        : null,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PulseMonitorScreen(
                            initialPacket: packet,
                            measurements: _service.measurements,
                            connectionStates: _service.connectionStates,
                          ),
                        ),
                      );
                    },
                  ),
                  _BandMetric(
                    icon: Icons.water_drop_outlined,
                    label: Strings.t('bandSpO2'),
                    value: packet.spo2Percent > 0
                        ? '${packet.spo2Percent}%'
                        : Strings.t('pulseNoReading'),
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
                    note: packet.ecgDemo ? Strings.t('bandDemoOnly') : null,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => EcgMonitorScreen(
                            initialPacket: packet,
                            measurements: _service.measurements,
                            connectionStates: _service.connectionStates,
                          ),
                        ),
                      );
                    },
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
              Strings.t('bandSosTestHint'),
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Text(
              Strings.t('bandSosRoutingHint'),
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _sendingSos ? null : _sendSosTest,
              icon: _sendingSos
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.emergency_rounded),
              label: Text(Strings.t(
                  _sendingSos ? 'bandSosSending' : 'bandSosTestButton')),
            ),
            const SizedBox(height: 10),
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
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? note;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Material(
      color: scheme.surfaceContainerHighest.withAlpha(90),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 19, color: scheme.primary),
                  const Spacer(),
                  if (onTap != null)
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                label,
                style: text.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              AnimatedSwitcher(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.12),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: Text(
                  value,
                  key: ValueKey(value),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              if (note != null)
                Text(
                  note!,
                  style: text.labelSmall?.copyWith(color: scheme.secondary),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
