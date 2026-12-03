import 'package:flutter/material.dart';

/// Minimal line chart for growth and vitals. Pass values in time order.
class LineChart extends StatelessWidget {
  const LineChart(
      {super.key, required this.values, this.color, this.height = 160});
  final List<double> values;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
          painter: _Painter(
              values, color ?? Theme.of(context).colorScheme.secondary)),
    );
  }
}

class _Painter extends CustomPainter {
  _Painter(this.values, this.color);
  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final min = values.reduce((a, b) => a < b ? a : b);
    final max = values.reduce((a, b) => a > b ? a : b);
    final range = (max - min).abs() < 0.0001 ? 1.0 : max - min;
    Offset point(int i) => Offset(
          values.length == 1
              ? size.width / 2
              : i * size.width / (values.length - 1),
          size.height - 12 - (values[i] - min) / range * (size.height - 24),
        );
    final line = Paint()
      ..color = color
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final path = Path()..moveTo(point(0).dx, point(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(point(i).dx, point(i).dy);
    }
    canvas.drawPath(path, line);
    for (var i = 0; i < values.length; i++) {
      canvas.drawCircle(point(i), 6, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _Painter old) => old.values != values;
}
