import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../theme/app_theme.dart';

/// The app's one entrance: content rises out of the backdrop — tipped back
/// in 3D, slightly small and transparent — and settles flat in front of
/// you, one item after another. Used once per screen load, never on
/// scroll, so it reads as the page arriving rather than decoration.
class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.index, required this.child});

  /// Position in the stagger. Items past the first dozen share a delay so
  /// long lists don't keep animating in.
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final step = index.clamp(0, 12);
    return child
        .animate(delay: AppMotion.stagger * step)
        .fadeIn(duration: 380.ms, curve: Curves.easeOut)
        .custom(
          duration: 640.ms,
          curve: Curves.easeOutCubic,
          builder: (context, v, child) => Transform.translate(
            offset: Offset(0, (1 - v) * 26),
            child: Transform(
              alignment: Alignment.topCenter,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0012)
                ..rotateX((1 - v) * 0.32),
              child: Transform.scale(scale: 0.95 + 0.05 * v, child: child),
            ),
          ),
        );
  }
}

extension RevealX on Widget {
  Widget reveal(int index) => Reveal(index: index, child: this);
}

/// A number that counts up to its value the first time it appears and
/// glides to new values after — rupee totals, bed counts, headcounts.
class CountUp extends StatelessWidget {
  const CountUp({
    super.key,
    required this.value,
    required this.format,
    this.style,
  });

  final double value;
  final String Function(double) format;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final tabular = (style ?? DefaultTextStyle.of(context).style).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    if (still) return Text(format(value), style: tabular);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text(format(v), style: tabular),
    );
  }
}

/// Skeleton block that shimmers while data loads.
class Skeleton extends StatelessWidget {
  const Skeleton({super.key, this.width, this.height = 16, this.radius = 8});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final block = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return block;
    return block
        .animate(onPlay: (c) => c.repeat())
        .shimmer(
          duration: 1400.ms,
          color: scheme.onSurface.withValues(alpha: 0.08),
        );
  }
}
