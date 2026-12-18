import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/pg_repository.dart';
import '../models/pg.dart';
import '../theme/app_theme.dart';
import 'safe_backdrop.dart';

/// The hero of every dashboard: a slab of dark green glass with the PG the
/// user belongs to — name, address and subscription status, live from
/// Firestore — and a building that floats in 3D behind the text.
class PgSummaryCard extends ConsumerWidget {
  const PgSummaryCard({
    super.key,
    required this.pgId,
    this.eyebrow = 'Your PG',
    this.footer,
    this.onTap,
  });

  /// Null when the user's token carries no PG yet.
  final String? pgId;
  final String eyebrow;

  /// Optional row under the name — quick facts like occupancy or rent.
  final Widget? footer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = pgId;
    if (id == null) {
      return _HeroShell(
        eyebrow: 'No PG linked',
        title: 'You\'re not attached to a PG yet',
        subtitle:
            'Use "Refresh my access" in the account menu once you\'ve been added.',
        onTap: onTap,
      );
    }
    final pg = ref.watch(pgProvider(id));
    return pg.when(
      skipLoadingOnReload: true,
      error: (_, _) => _HeroShell(
        eyebrow: 'Offline',
        title: 'Couldn\'t load your PG',
        subtitle: 'Check your connection. This updates on its own.',
        onTap: onTap,
      ),
      loading: () => _HeroShell(eyebrow: eyebrow, title: null, subtitle: null),
      data: (pg) => pg == null
          ? _HeroShell(
              eyebrow: 'Not found',
              title: 'This PG no longer exists',
              subtitle: 'Contact SmartPG support if you think this is a mistake.',
              onTap: onTap,
            )
          : _HeroShell(
              eyebrow: eyebrow,
              title: pg.name,
              subtitle: pg.address.isEmpty ? null : pg.address,
              status: pg.status,
              footer: footer,
              onTap: onTap,
            ),
    );
  }
}

class _HeroShell extends StatefulWidget {
  const _HeroShell({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    this.status,
    this.footer,
    this.onTap,
  });

  final String eyebrow;

  /// Null renders loading placeholders.
  final String? title;
  final String? subtitle;
  final SubscriptionStatus? status;
  final Widget? footer;
  final VoidCallback? onTap;

  @override
  State<_HeroShell> createState() => _HeroShellState();
}

class _HeroShellState extends State<_HeroShell> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loading = widget.title == null;
    final still = MediaQuery.disableAnimationsOf(context);
    final radius = BorderRadius.circular(AppRadii.xl);
    final footer = widget.footer;

    final content = Padding(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.eyebrow,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.75),
                  ),
                ),
              ),
              if (widget.status != null) _StatusPill(status: widget.status!),
            ],
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          if (loading) ...[
            const _Bar(width: 200, height: 28),
            const SizedBox(height: AppSpacing.sm + 2),
            const _Bar(width: 150, height: 14),
          ] else ...[
            Padding(
              padding: const EdgeInsets.only(right: 72),
              child: Text(
                widget.title!,
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: Colors.white,
                ),
              ),
            ),
            if (widget.subtitle != null) ...[
              const SizedBox(height: AppSpacing.xs + 2),
              Padding(
                padding: const EdgeInsets.only(right: 72),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.place_outlined,
                        size: 16,
                        color: Colors.white.withValues(alpha: 0.75),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        widget.subtitle!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (footer != null) ...[
              const SizedBox(height: AppSpacing.md),
              DefaultTextStyle.merge(
                style: const TextStyle(color: Colors.white),
                child: IconTheme.merge(
                  data: const IconThemeData(color: Colors.white),
                  child: footer,
                ),
              ),
            ],
          ],
        ],
      ),
    );

    Widget building = Icon(
      Icons.apartment_rounded,
      size: 120,
      color: Colors.white.withValues(alpha: 0.10),
    );
    if (!still && AppMotion.loops) {
      building = Floating(child: building);
    }

    final slab = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: AppColors.brandDeep.withValues(alpha: 0.45),
            blurRadius: 40,
            spreadRadius: -10,
            offset: const Offset(0, 24),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: SafeBackdrop(
          filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFF2B8560).withValues(alpha: 0.92),
                  AppColors.brandDeep.withValues(alpha: 0.96),
                ],
              ),
              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
            ),
            child: Stack(
              children: [
                Positioned(right: -14, bottom: -18, child: building),
                // A warm glow in the corner, like a lamp in a window.
                Positioned(
                  right: -40,
                  top: -40,
                  child: Container(
                    width: 140,
                    height: 140,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          AppColors.turmericSoft.withValues(alpha: 0.30),
                          AppColors.turmericSoft.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
                content,
              ],
            ),
          ),
        ),
      ),
    );

    final onTap = widget.onTap;
    if (onTap == null) return slab;
    return Semantics(
      button: true,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: AnimatedScale(
            scale: _pressed && !still ? 0.98 : 1,
            duration: AppMotion.fast,
            child: slab,
          ),
        ),
      ),
    );
  }
}

/// Slowly bobs and turns its child in 3D — the floating layer inside the
/// hero card.
class Floating extends StatefulWidget {
  const Floating({super.key, required this.child});

  final Widget child;

  @override
  State<Floating> createState() => _FloatingState();
}

class _FloatingState extends State<Floating>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final v = Curves.easeInOut.transform(_c.value);
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.002)
            ..rotateY(-0.35 + v * 0.3)
            ..rotateX(0.1 - v * 0.08),
          child: Transform.translate(offset: Offset(0, -6 * v), child: child),
        );
      },
      child: widget.child,
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final SubscriptionStatus status;

  @override
  Widget build(BuildContext context) {
    final (String label, Color dot) = switch (status) {
      SubscriptionStatus.trial => ('Trial', AppColors.turmericSoft),
      SubscriptionStatus.active => ('Active', const Color(0xFF8BE3B4)),
      SubscriptionStatus.pastDue => ('Payment due', const Color(0xFFFF9C8A)),
      SubscriptionStatus.cancelled => ('Cancelled', const Color(0xFFC9CFCB)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: dot,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: dot, blurRadius: 6)],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(6),
      ),
    );
  }
}

/// A fact in the hero card footer: an icon and a short line.
class HeroFact extends StatelessWidget {
  const HeroFact({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: Colors.white.withValues(alpha: 0.8)),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: Colors.white,
                ),
          ),
        ),
      ],
    );
  }
}
