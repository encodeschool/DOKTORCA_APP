import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../../localization/strings.dart';
import '../../widgets/glass_surface.dart';
import 'salomat_ble_protocol.dart';

class EcgMonitorScreen extends StatefulWidget {
  const EcgMonitorScreen({
    super.key,
    required this.initialPacket,
    required this.measurements,
    required this.connectionStates,
  });

  final SalomatWearablePacket initialPacket;
  final Stream<SalomatWearablePacket> measurements;
  final Stream<BluetoothConnectionState> connectionStates;

  @override
  State<EcgMonitorScreen> createState() => _EcgMonitorScreenState();
}

class _EcgMonitorScreenState extends State<EcgMonitorScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _traceController = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _traceController.stop();
    } else {
      _traceController.repeat();
    }
  }

  @override
  void dispose() {
    _traceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(Strings.t('ecgMonitorTitle'))),
      body: SafeArea(
        child: StreamBuilder<BluetoothConnectionState>(
          stream: widget.connectionStates,
          initialData: BluetoothConnectionState.connected,
          builder: (context, connectionSnapshot) {
            final connected =
                connectionSnapshot.data == BluetoothConnectionState.connected;
            return StreamBuilder<SalomatWearablePacket>(
              stream: widget.measurements,
              initialData: widget.initialPacket,
              builder: (context, packetSnapshot) {
                final packet = packetSnapshot.data ?? widget.initialPacket;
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
                              connected ? 'ecgConnected' : 'ecgDisconnected',
                            ),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (packet.ecgDemo)
                          Chip(
                            avatar:
                                const Icon(Icons.science_outlined, size: 16),
                            label: Text(Strings.t('ecgDemoReading')),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      Strings.t('ecgMonitoringIntro'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 18),
                    GlassSurface(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  Strings.t('ecgWaveformLabel'),
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text(
                                packet.heartRateBpm > 0
                                    ? '${packet.heartRateBpm} ${Strings.t('bpm')}'
                                    : Strings.t('pulseNoReading'),
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: scheme.error,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: SizedBox(
                              height: 190,
                              width: double.infinity,
                              child: AnimatedBuilder(
                                animation: _traceController,
                                builder: (context, child) => CustomPaint(
                                  painter: _EcgGridPainter(),
                                  foregroundPainter: _EcgTracePainter(
                                    phase: _traceController.value,
                                    heartRate: packet.heartRateBpm,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            Strings.t('ecgWaveformNotice'),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      Strings.t('ecgReadingsTitle'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final columns = constraints.maxWidth >= 420 ? 4 : 2;
                        final values = [
                          _EcgReading(
                            label: Strings.t('bandHeartRate'),
                            value: packet.heartRateBpm > 0
                                ? '${packet.heartRateBpm} ${Strings.t('bpm')}'
                                : Strings.t('pulseNoReading'),
                            icon: Icons.favorite_outline_rounded,
                          ),
                          _EcgReading(
                            label: Strings.t('bandSpO2'),
                            value: packet.spo2Percent > 0
                                ? '${packet.spo2Percent}%'
                                : Strings.t('pulseNoReading'),
                            icon: Icons.water_drop_outlined,
                          ),
                          _EcgReading(
                            label: Strings.t('bandTemperature'),
                            value:
                                '${packet.temperatureC.toStringAsFixed(1)} °C',
                            icon: Icons.thermostat_outlined,
                          ),
                          _EcgReading(
                            label: Strings.t('ecgVoltageLabel'),
                            value: '${packet.ecgMillivolts} mV',
                            icon: Icons.monitor_heart_outlined,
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
                            Strings.t('ecgWhatItShows'),
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            Strings.t('ecgInfo'),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.5,
                            ),
                          ),
                          if (!connected) ...[
                            const SizedBox(height: 10),
                            Text(
                              Strings.t('ecgDisconnectedHint'),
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

class _EcgReading extends StatelessWidget {
  const _EcgReading({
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

class _EcgGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(const Color(0xFFFFF9F8), BlendMode.src);
    const minorSpacing = 10.0;
    const majorSpacing = minorSpacing * 5;
    final minor = Paint()
      ..color = const Color(0xFFF4DCDD)
      ..strokeWidth = 0.6;
    final major = Paint()
      ..color = const Color(0xFFE9BFC2)
      ..strokeWidth = 1;

    for (var x = 0.0; x <= size.width; x += minorSpacing) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        x % majorSpacing == 0 ? major : minor,
      );
    }
    for (var y = 0.0; y <= size.height; y += minorSpacing) {
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        y % majorSpacing == 0 ? major : minor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _EcgGridPainter oldDelegate) => false;
}

class _EcgTracePainter extends CustomPainter {
  const _EcgTracePainter({required this.phase, required this.heartRate});

  final double phase;
  final int heartRate;

  @override
  void paint(Canvas canvas, Size size) {
    final beatsAcross = heartRate.clamp(40, 180) / 15;
    final center = size.height / 2;
    final amplitude = size.height * 0.34;
    final path = Path();

    for (var x = 0.0; x <= size.width; x += 1.5) {
      final beatPhase =
          ((x / size.width * beatsAcross + phase * beatsAcross) % 1).toDouble();
      final y = center - _heartbeat(beatPhase) * amplitude;
      if (x == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFFC62828)
        ..strokeWidth = 2.2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  double _heartbeat(double phase) {
    double peak(double center, double width, double height) {
      final distance = (phase - center) / width;
      return height * math.exp(-distance * distance);
    }

    return peak(0.18, 0.045, 0.12) -
        peak(0.385, 0.018, 0.16) +
        peak(0.405, 0.012, 0.95) -
        peak(0.435, 0.022, 0.25) +
        peak(0.69, 0.09, 0.28);
  }

  @override
  bool shouldRepaint(covariant _EcgTracePainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.heartRate != heartRate;
}
