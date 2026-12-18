import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';

/// The SmartPG mark: a glossy green tile with a building glyph, optionally
/// followed by the wordmark. With [floating] the tile sways gently in 3D —
/// used on the splash and sign-in screens only.
class BrandMark extends StatelessWidget {
  const BrandMark({
    super.key,
    this.size = 44,
    this.showWordmark = true,
    this.inverted = false,
    this.floating = false,
  });

  final double size;
  final bool showWordmark;

  /// For use on a brand-green background: white tile, white wordmark.
  final bool inverted;
  final bool floating;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget tile = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.3),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: inverted
              ? const [Colors.white, Color(0xFFDDEFE4)]
              : const [Color(0xFF2E8A61), AppColors.brandDeep],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: inverted ? 0.9 : 0.25),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.brandDeep.withValues(alpha: 0.35),
            blurRadius: size * 0.4,
            offset: Offset(0, size * 0.16),
            spreadRadius: -size * 0.08,
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Gloss across the upper half.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: size * 0.5,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(size * 0.3),
                ),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: inverted ? 0.6 : 0.28),
                    Colors.white.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          Icon(
            Icons.apartment_rounded,
            color: inverted ? AppColors.brand : Colors.white,
            size: size * 0.56,
          ),
        ],
      ),
    );

    if (floating && AppMotion.loops && !MediaQuery.disableAnimationsOf(context)) {
      tile = tile
          .animate(onPlay: (c) => c.repeat(reverse: true))
          .custom(
            duration: 3200.ms,
            curve: Curves.easeInOut,
            builder: (context, v, child) => Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.002)
                ..rotateY((v - 0.5) * 0.5)
                ..rotateX((0.5 - v) * 0.18),
              child: child,
            ),
          );
    }

    if (!showWordmark) return tile;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        tile,
        SizedBox(width: size * 0.28),
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'Smart'),
              TextSpan(
                text: 'PG',
                style: TextStyle(
                  color: inverted ? AppColors.turmericSoft : scheme.primary,
                ),
              ),
            ],
          ),
          style: GoogleFonts.bricolageGrotesque(
            color: inverted ? Colors.white : scheme.onSurface,
            fontSize: size * 0.52,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
          ),
        ),
      ],
    );
  }
}
