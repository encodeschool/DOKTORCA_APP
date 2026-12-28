import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../../localization/strings.dart';
import '../../widgets/glass_surface.dart';
import 'salomat_ble_protocol.dart';

class PulseMonitorScreen extends StatelessWidget {
  const PulseMonitorScreen({
    super.key,
    required this.initialPacket,
    required this.measurements,
    required this.connectionStates,
  });

  final SalomatWearablePacket initialPacket;
  final Stream<SalomatWearablePacket> measurements;
  final Stream<BluetoothConnectionState> connectionStates;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(Strings.t('pulseMonitorTitle'))),
      body: SafeArea(
        child: StreamBuilder<BluetoothConnectionState>(
          stream: connectionStates,
          initialData: BluetoothConnectionState.connected,
          builder: (context, connectionSnapshot) {
            final connected =
                connectionSnapshot.data == BluetoothConnectionState.connected;
            return StreamBuilder<SalomatWearablePacket>(
              stream: measurements,
              initialData: initialPacket,
              builder: (context, packetSnapshot) {
                final packet = packetSnapshot.data ?? initialPacket;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
                  children: [
                    Row(
                      children: [
                        Icon(
                          connected
                              ? Icons.favorite_rounded
                              : Icons.signal_wifi_off_rounded,
                          color: connected
                              ? scheme.error
                              : scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            Strings.t(
                              connected
                                  ? 'pulseConnected'
                                  : 'pulseDisconnected',
                            ),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (packet.syntheticHeartRate)
                          Chip(
                            avatar:
                                const Icon(Icons.science_outlined, size: 16),
                            label: Text(Strings.t('pulseDemoReading')),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      Strings.t('pulseMonitoringIntro'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 18),
                    GlassSurface(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
                      child: Column(
                        children: [
                          Text(
                            Strings.t('pulseCurrentEstimate'),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 14),
                          if (packet.heartRateBpm > 0)
                            _PulseBeat(
                              beatsPerMinute: packet.heartRateBpm,
                              color: scheme.error,
                            )
                          else
                            _PulseUnavailable(color: scheme.onSurfaceVariant),
                          const SizedBox(height: 8),
                          Text(
                            Strings.t(packet.heartRateBpm > 0
                                ? 'pulseBeatAnimation'
                                : 'pulseWaitingForSignal'),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      Strings.t('pulseReadingsTitle'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final columns = constraints.maxWidth >= 420 ? 3 : 2;
                        final values = [
                          _PulseReading(
                            label: Strings.t('bandHeartRate'),
                            value: packet.heartRateBpm > 0
                                ? '${packet.heartRateBpm} ${Strings.t('bpm')}'
                                : Strings.t('pulseNoReading'),
                            icon: Icons.favorite_outline_rounded,
                          ),
                          _PulseReading(
                            label: Strings.t('bandSpO2'),
                            value: packet.spo2Percent > 0
                                ? '${packet.spo2Percent}%'
                                : Strings.t('pulseNoReading'),
                            icon: Icons.water_drop_outlined,
                          ),
                          _PulseReading(
                            label: Strings.t('pulseSignal'),
                            value: !packet.ppgSensorPresent
                                ? Strings.t('pulseSensorUnavailable')
                                : packet.heartRateBpm > 0
                                    ? Strings.t('pulseSensorAvailable')
                                    : Strings.t('pulseWaitingForSignal'),
                            icon: Icons.sensors_outlined,
                          ),
                        ];
                        return GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: values.length,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: columns,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                            mainAxisExtent: 108,
                          ),
                          itemBuilder: (context, index) => values[index],
                        );
                      },
                    ),
                    const SizedBox(height: 18),
                    GlassSurface(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            Strings.t('pulseWhatItShows'),
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            Strings.t('pulseInfo'),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            Strings.t('pulseSafetyNote'),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.5,
                            ),
                          ),
                          if (!connected) ...[
                            const SizedBox(height: 10),
                            Text(
                              Strings.t('pulseDisconnectedHint'),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.error,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _PulseBeat extends StatefulWidget {
  const _PulseBeat({required this.beatsPerMinute, required this.color});

  final int beatsPerMinute;
  final Color color;

  @override
  State<_PulseBeat> createState() => _PulseBeatState();
}

class _PulseBeatState extends State<_PulseBeat>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _beatDuration(widget.beatsPerMinute),
  )..repeat();

  static Duration _beatDuration(int bpm) {
    final safeBpm = bpm.clamp(30, 220);
    return Duration(milliseconds: (60000 / safeBpm).round());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotionPreference();
  }

  @override
  void didUpdateWidget(covariant _PulseBeat oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.beatsPerMinute != widget.beatsPerMinute) {
      _controller.duration = _beatDuration(widget.beatsPerMinute);
      _syncMotionPreference();
    }
  }

  void _syncMotionPreference() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      label:
          '${Strings.t('pulseCurrentEstimate')}: ${widget.beatsPerMinute} ${Strings.t('bpm')}',
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final beat = math.pow(
            math.max(0, math.sin(_controller.value * math.pi)),
            2,
          );
          final scale = 0.96 + beat * 0.09;
          final ringScale = 0.92 + beat * 0.12;
          final ringOpacity = 0.14 + beat * 0.12;

          return SizedBox(
            width: 210,
            height: 210,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Transform.scale(
                  scale: ringScale,
                  child: Container(
                    width: 188,
                    height: 188,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: widget.color.withValues(alpha: ringOpacity),
                        width: 2,
                      ),
                    ),
                  ),
                ),
                Transform.scale(
                  scale: scale,
                  child: Container(
                    width: 152,
                    height: 152,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color:
                          widget.color.withValues(alpha: 0.08 + beat * 0.035),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.favorite_rounded,
                          color: widget.color,
                          size: 34,
                        ),
                        const SizedBox(height: 7),
                        Text(
                          '${widget.beatsPerMinute}',
                          style: text.displaySmall?.copyWith(
                            color: widget.color,
                            fontWeight: FontWeight.w800,
                            height: 1,
                            fontFeatures: const [],
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          Strings.t('bpm'),
                          style: text.labelLarge?.copyWith(
                            color: widget.color,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PulseUnavailable extends StatelessWidget {
  const _PulseUnavailable({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 210,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.favorite_border_rounded, size: 52, color: color),
          const SizedBox(height: 10),
          Text(
            Strings.t('pulseNoReading'),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}

class _PulseReading extends StatelessWidget {
  const _PulseReading({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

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
          Icon(icon, size: 19, color: scheme.error),
          const Spacer(),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
