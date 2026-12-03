import 'package:flutter/material.dart';
import '../core/theme.dart';

class AppBackdrop extends StatelessWidget {
  const AppBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    return ColoredBox(
      color: isLight ? AppTheme.mineral : const Color(0xFF101B19),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            top: -150,
            left: -140,
            child: _Glow(
              color: AppTheme.teal.withAlpha(isLight ? 32 : 22),
              size: 390,
            ),
          ),
          Positioned(
            right: -170,
            bottom: 60,
            child: _Glow(
              color: AppTheme.citron.withAlpha(isLight ? 28 : 14),
              size: 420,
            ),
          ),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withAlpha(0)],
          ),
        ),
      ),
    );
  }
}
