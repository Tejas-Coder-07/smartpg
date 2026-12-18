import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'safe_backdrop.dart';

/// A pane of frosted glass: blurs whatever floats behind it, lit along the
/// top edge, with a soft two-layer shadow so it reads as lifted off the
/// backdrop. Static — for tappable panes use [GlassCard].
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.radius = AppRadii.lg,
    this.tint,
    this.tintStrength = 0.10,
    this.shadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// Washes the glass with a colour — brand green for "good", turmeric for
  /// "needs attention", error for "problem".
  final Color? tint;
  final double tintStrength;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final glass = GlassStyle.of(context);
    final borderRadius = BorderRadius.circular(radius);
    final tinted = tint;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: glass.shadow,
                  blurRadius: 30,
                  spreadRadius: -6,
                  offset: const Offset(0, 18),
                ),
                BoxShadow(
                  color: glass.shadow.withValues(alpha: glass.shadow.a * 0.6),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: SafeBackdrop.grouped(
          filter: ui.ImageFilter.blur(sigmaX: glass.blur, sigmaY: glass.blur),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: tinted == null
                    ? [glass.fillTop, glass.fillBottom]
                    : [
                        Color.alphaBlend(
                          tinted.withValues(alpha: tintStrength * 1.4),
                          glass.fillTop,
                        ),
                        Color.alphaBlend(
                          tinted.withValues(alpha: tintStrength),
                          glass.fillBottom,
                        ),
                      ],
              ),
              border: Border.all(
                color: tinted == null
                    ? glass.border
                    : Color.alphaBlend(
                        tinted.withValues(alpha: 0.25),
                        glass.border,
                      ),
              ),
            ),
            child: Stack(
              children: [
                // The lit top edge.
                Positioned(
                  left: radius * 0.6,
                  right: radius * 0.6,
                  top: 0,
                  height: 1.2,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          glass.highlight.withValues(alpha: 0),
                          glass.highlight,
                          glass.highlight.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
                // Ink from rows inside the pane paints on the glass, not on
                // the scaffold underneath it.
                Material(
                  type: MaterialType.transparency,
                  child: Padding(padding: padding, child: child),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A tappable glass pane that answers the finger: it tilts toward where
/// you touch (or where the mouse hovers), sinks slightly while pressed, and
/// a soft glare follows the pointer across the surface.
///
/// Keyboard-focusable and announced as a button; tilt is skipped when the
/// system asks for reduced motion.
class GlassCard extends StatefulWidget {
  const GlassCard({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.radius = AppRadii.lg,
    this.tint,
    this.tintStrength = 0.10,
    this.maxTilt = 0.075,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? tint;
  final double tintStrength;

  /// Maximum tilt in radians. Bigger cards look better with less.
  final double maxTilt;
  final String? semanticLabel;

  @override
  State<GlassCard> createState() => _GlassCardState();
}

class _GlassCardState extends State<GlassCard> {
  /// Pointer position, -1..1 on each axis from the card's centre.
  Offset _pointer = Offset.zero;
  bool _pressed = false;
  bool _hovered = false;
  bool _focused = false;

  void _track(Offset local) {
    final size = context.size;
    if (size == null || size.isEmpty) return;
    setState(() {
      _pointer = Offset(
        (local.dx / size.width * 2 - 1).clamp(-1.0, 1.0),
        (local.dy / size.height * 2 - 1).clamp(-1.0, 1.0),
      );
    });
  }

  void _release() => setState(() {
        _pressed = false;
        if (!_hovered) _pointer = Offset.zero;
      });

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    final still = MediaQuery.disableAnimationsOf(context);
    final scheme = Theme.of(context).colorScheme;
    final engaged = enabled && (_pressed || _hovered);
    final tilt = engaged && !still ? _pointer : Offset.zero;
    final glareAt = Alignment(_pointer.dx, _pointer.dy);
    final borderRadius = BorderRadius.circular(widget.radius);

    final surface = GlassPanel(
      padding: EdgeInsets.zero,
      radius: widget.radius,
      tint: widget.tint,
      tintStrength: widget.tintStrength,
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedOpacity(
                duration: AppMotion.medium,
                opacity: engaged ? 1 : 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: glareAt,
                      radius: 1.1,
                      colors: [
                        Colors.white.withValues(alpha: 0.22),
                        Colors.white.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: borderRadius,
              onTap: widget.onTap == null
                  ? null
                  : () {
                      HapticFeedback.selectionClick();
                      widget.onTap!();
                    },
              onLongPress: widget.onLongPress,
              onFocusChange: (f) => setState(() => _focused = f),
              splashColor: scheme.primary.withValues(alpha: 0.08),
              highlightColor: Colors.transparent,
              child: Padding(padding: widget.padding, child: widget.child),
            ),
          ),
        ],
      ),
    );

    return Semantics(
      button: enabled,
      label: widget.semanticLabel,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onHover: enabled
            ? (e) {
                _hovered = true;
                _track(e.localPosition);
              }
            : null,
        onExit: (_) => setState(() {
          _hovered = false;
          _pointer = Offset.zero;
        }),
        child: Listener(
          onPointerDown: enabled
              ? (e) {
                  _pressed = true;
                  _track(e.localPosition);
                }
              : null,
          onPointerMove: enabled && _pressed ? (e) => _track(e.localPosition) : null,
          onPointerUp: enabled ? (_) => _release() : null,
          onPointerCancel: enabled ? (_) => _release() : null,
          child: TweenAnimationBuilder<Offset>(
            tween: Tween(end: tilt),
            duration: _pressed ? AppMotion.fast : AppMotion.slow,
            curve: _pressed ? Curves.easeOut : Curves.elasticOut,
            builder: (context, t, child) => Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0014)
                ..rotateX(-t.dy * widget.maxTilt)
                ..rotateY(t.dx * widget.maxTilt),
              child: child,
            ),
            child: AnimatedScale(
              scale: _pressed && !still ? 0.972 : 1,
              duration: AppMotion.fast,
              curve: Curves.easeOut,
              child: AnimatedContainer(
                duration: AppMotion.fast,
                decoration: BoxDecoration(
                  borderRadius: borderRadius,
                  border: Border.all(
                    color: _focused ? scheme.primary : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: surface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A small round glass icon well, used as the leading mark on tiles.
class GlassIcon extends StatelessWidget {
  const GlassIcon({
    super.key,
    required this.icon,
    this.color,
    this.size = 46,
  });

  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final accent = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.34),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: 0.24),
            accent.withValues(alpha: 0.08),
          ],
        ),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.22),
            blurRadius: 14,
            offset: const Offset(0, 6),
            spreadRadius: -6,
          ),
        ],
      ),
      child: Icon(icon, color: accent, size: size * 0.5),
    );
  }
}
