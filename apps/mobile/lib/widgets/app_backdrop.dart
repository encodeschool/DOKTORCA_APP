import 'package:flutter/material.dart';
import '../core/theme.dart';

class AppBackdrop extends StatelessWidget {
  const AppBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    return ColoredBox(
      color: isLight ? AppTheme.mineral : const Color(0xFF101B19),
    );
  }
}
