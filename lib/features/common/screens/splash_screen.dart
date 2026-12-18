import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ambient_background.dart';
import '../../../core/widgets/brand_mark.dart';

/// Shown while Firebase restores the session and the role claim resolves:
/// the mark floats in over the backdrop with a slim progress line beneath.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final still = MediaQuery.disableAnimationsOf(context);
    Widget mark = const BrandMark(size: 60, floating: true);
    if (!still) {
      mark = mark
          .animate()
          .fadeIn(duration: 500.ms)
          .scaleXY(begin: 0.85, end: 1, duration: 700.ms, curve: Curves.easeOutBack);
    }
    return AmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              mark,
              const SizedBox(height: AppSpacing.xl),
              SizedBox(
                width: 120,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    minHeight: 3,
                    backgroundColor: scheme.primary.withValues(alpha: 0.12),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
