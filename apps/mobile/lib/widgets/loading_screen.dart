import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../localization/strings.dart';

class SalomatLoadingScreen extends StatefulWidget {
  const SalomatLoadingScreen({super.key});

  @override
  State<SalomatLoadingScreen> createState() => _SalomatLoadingScreenState();
}

class _SalomatLoadingScreenState extends State<SalomatLoadingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Widget _ring(double progress) {
    return Opacity(
      opacity: (1 - progress) * 0.45,
      child: Transform.scale(
        scale: 0.68 + progress * 0.72,
        child: Container(
          width: 92,
          height: 92,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppTheme.teal, width: 1.2),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 144,
                height: 144,
                child: AnimatedBuilder(
                  animation: _pulse,
                  builder: (context, child) {
                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        if (!reduceMotion) ...[
                          _ring(_pulse.value),
                          _ring((_pulse.value + 0.5) % 1),
                        ],
                        child!,
                      ],
                    );
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(21),
                    child: Image.asset(
                      'assets/icon.png',
                      width: 72,
                      height: 72,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Salomat',
                style: text.titleLarge?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                Strings.t('startupLoading'),
                style: text.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
