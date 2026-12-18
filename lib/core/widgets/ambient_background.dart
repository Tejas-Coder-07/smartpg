import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The backdrop every screen floats over: slow-drifting pools of light and,
/// further back, the silhouettes of two buildings with a few windows lit —
/// a PG at dusk. Layers move at different speeds as the page scrolls, which
/// is what gives the glass in front of them depth.
///
/// Respects the system "reduce motion" setting: the light stops drifting
/// and the scroll parallax is kept (it answers the user's own gesture).
class AmbientBackground extends StatefulWidget {
  const AmbientBackground({super.key, this.scrollOffset, required this.child});

  /// Current scroll offset of the page in front, for parallax. Optional.
  final ValueListenable<double>? scrollOffset;
  final Widget child;

  @override
  State<AmbientBackground> createState() => _AmbientBackgroundState();
}

class _AmbientBackgroundState extends State<AmbientBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 48),
  );

  /// The drift is so slow that repainting it every frame only costs
  /// battery: every glass pane re-blurs whenever the backdrop changes. So
  /// the backdrop advances on every fourth tick (~15 fps), while scroll
  /// parallax still repaints at full rate.
  late final ValueNotifier<double> _phase = ValueNotifier(0);
  int _ticks = 0;

  static final _zero = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _drift.addListener(() {
      if (++_ticks % 4 == 0) _phase.value = _drift.value;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = !AppMotion.loops || MediaQuery.disableAnimationsOf(context);
    if (still && _drift.isAnimating) {
      _drift.stop();
    } else if (!still && !_drift.isAnimating) {
      _drift.repeat();
    }
  }

  @override
  void dispose() {
    _drift.dispose();
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scroll = widget.scrollOffset ?? _zero;
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            painter: _BackdropPainter(
              drift: _phase,
              scroll: scroll,
              dark: dark,
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _Orb {
  const _Orb(this.color, this.radius, this.cx, this.cy, this.ax, this.ay,
      this.speed, this.phase, this.depth);

  final Color color;

  /// Radius as a fraction of the shortest screen side.
  final double radius;
  final double cx, cy; // resting centre, fraction of the screen
  final double ax, ay; // drift amplitude, fraction of the screen
  final double speed; // whole cycles per drift period
  final double phase;

  /// Parallax factor: how much of the scroll offset this layer follows.
  final double depth;
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter({
    required this.drift,
    required this.scroll,
    required this.dark,
  }) : super(repaint: Listenable.merge([drift, scroll]));

  final ValueListenable<double> drift;
  final ValueListenable<double> scroll;
  final bool dark;

  static const _orbs = [
    _Orb(AppColors.brand, 0.95, 0.12, 0.08, 0.10, 0.06, 1, 0.0, 0.10),
    _Orb(AppColors.teal, 0.75, 0.95, 0.30, 0.08, 0.09, 1, 1.7, 0.18),
    _Orb(AppColors.turmeric, 0.45, 0.80, 0.78, 0.10, 0.05, 2, 3.1, 0.26),
    _Orb(AppColors.brandBright, 0.60, 0.05, 0.70, 0.07, 0.08, 1, 4.4, 0.14),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [Color(0xFF0D1C15), Color(0xFF070F0B)]
              : const [Color(0xFFEAF2EC), Color(0xFFD9E8DF)],
        ).createShader(rect),
    );

    final t = drift.value * 2 * math.pi;
    final offset = scroll.value;
    final side = size.shortestSide;

    // Pools of light.
    for (final orb in _orbs) {
      final center = Offset(
        size.width * (orb.cx + orb.ax * math.sin(t * orb.speed + orb.phase)),
        size.height * (orb.cy + orb.ay * math.cos(t * orb.speed + orb.phase)) -
            offset * orb.depth,
      );
      final radius = side * orb.radius;
      final alpha = dark ? 0.38 : 0.30;
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              orb.color.withValues(alpha: alpha),
              orb.color.withValues(alpha: alpha * 0.35),
              orb.color.withValues(alpha: 0),
            ],
            stops: const [0, 0.45, 1],
          ).createShader(Rect.fromCircle(center: center, radius: radius)),
      );
    }

    // Two buildings, the far one moving slower than the near one.
    _building(canvas, size,
        left: size.width * 0.58,
        width: size.width * 0.34,
        height: size.height * 0.46,
        lift: offset * 0.22,
        seed: 7,
        t: t,
        alpha: dark ? 0.05 : 0.045);
    _building(canvas, size,
        left: size.width * 0.04,
        width: size.width * 0.26,
        height: size.height * 0.30,
        lift: offset * 0.34,
        seed: 3,
        t: t,
        alpha: dark ? 0.07 : 0.06);
  }

  void _building(
    Canvas canvas,
    Size size, {
    required double left,
    required double width,
    required double height,
    required double lift,
    required int seed,
    required double t,
    required double alpha,
  }) {
    final top = size.height - height - lift;
    final body = RRect.fromRectAndCorners(
      Rect.fromLTWH(left, top, width, height + lift + 40),
      topLeft: const Radius.circular(18),
      topRight: const Radius.circular(18),
    );
    final ink = dark ? Colors.white : AppColors.brandDeep;
    canvas.drawRRect(body, Paint()..color = ink.withValues(alpha: alpha));

    const cols = 4;
    final cell = width / (cols + 1);
    final win = cell * 0.46;
    final rows = (height / cell).floor() - 1;
    final random = math.Random(seed);
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final lit = random.nextDouble() < 0.34;
        final x = left + cell * (c + 0.75);
        final y = top + cell * (r + 0.85);
        final windowRect = RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, win, win * 1.25),
          const Radius.circular(3),
        );
        if (lit) {
          // Lit windows breathe very slowly, each at its own pace.
          final glow = 0.5 + 0.5 * math.sin(t * 3 + r * 1.3 + c * 2.1 + seed);
          final warm = Color.lerp(
            AppColors.turmericSoft,
            AppColors.mint,
            (r + c + seed) % 3 == 0 ? 0.8 : 0.1,
          )!;
          canvas.drawRRect(
            windowRect,
            Paint()
              ..color = warm.withValues(
                alpha: (dark ? 0.30 : 0.38) * (0.6 + 0.4 * glow),
              ),
          );
        } else {
          canvas.drawRRect(
            windowRect,
            Paint()..color = ink.withValues(alpha: alpha * 0.9),
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_BackdropPainter old) =>
      old.dark != dark || old.drift != drift || old.scroll != scroll;
}
