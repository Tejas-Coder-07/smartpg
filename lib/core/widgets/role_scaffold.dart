import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../config/app_mode.dart';
import '../models/app_role.dart';
import '../providers.dart';
import '../theme/app_theme.dart';
import 'safe_backdrop.dart';
import '../utils/phone_format.dart';
import 'ambient_background.dart';
import 'feedback.dart';
import 'motion.dart';

/// Shared frame for every signed-in screen: the floating backdrop, a glass
/// app bar that frosts over as content scrolls under it, the account menu,
/// and a width-capped body whose items rise into place one after another.
class RoleScaffold extends StatefulWidget {
  const RoleScaffold({
    super.key,
    required this.title,
    this.eyebrow,
    required this.children,
    this.showAccountMenu = true,
    this.backFallback,
    this.actions = const [],
    this.floatingActionButton,
    this.maxWidth = 760,
  });

  final String title;

  /// Small line above the title — the role, or the section a screen is in.
  final String? eyebrow;
  final List<Widget> children;
  final bool showAccountMenu;

  /// Where the back arrow goes when there's nothing to pop (the screen was
  /// opened from a deep link). Null means no back arrow in that case.
  final String? backFallback;
  final List<Widget> actions;
  final Widget? floatingActionButton;
  final double maxWidth;

  @override
  State<RoleScaffold> createState() => _RoleScaffoldState();
}

class _RoleScaffoldState extends State<RoleScaffold> {
  final _scroll = ScrollController();
  final _offset = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() => _offset.value = _scroll.offset);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _offset.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final side = math.max(AppSpacing.page, (width - widget.maxWidth) / 2);
    final canPop = context.canPop();
    final fallback = widget.backFallback;
    final eyebrow = widget.eyebrow;

    Widget? leading;
    if (canPop || fallback != null) {
      leading = Padding(
        padding: const EdgeInsets.only(left: AppSpacing.sm),
        child: _GlassIconButton(
          tooltip: 'Back',
          icon: Icons.arrow_back_rounded,
          onPressed: () => canPop ? context.pop() : context.go(fallback!),
        ),
      );
    }

    return AmbientBackground(
      scrollOffset: _offset,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: widget.floatingActionButton,
        body: BackdropGroup(
          child: CustomScrollView(
            controller: _scroll,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              SliverAppBar(
                pinned: true,
                automaticallyImplyLeading: false,
                leading: leading,
                leadingWidth: leading == null ? 0 : 64,
                titleSpacing: leading == null ? side : AppSpacing.sm,
                toolbarHeight: eyebrow == null ? 64 : 74,
                backgroundColor: Colors.transparent,
                flexibleSpace: _FrostingBar(offset: _offset),
                title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (eyebrow != null)
                      Text(
                        eyebrow,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    Text(
                      widget.title,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.headlineSmall,
                    ),
                  ],
                ),
                actions: [
                  ...widget.actions,
                  if (widget.showAccountMenu) const AccountMenu(),
                  SizedBox(width: math.max(AppSpacing.sm, side - 12)),
                ],
              ),
              SliverSafeArea(
                top: false,
                sliver: SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    side,
                    AppSpacing.sm,
                    side,
                    widget.floatingActionButton == null ? AppSpacing.xl : 112,
                  ),
                  sliver: SliverList.list(
                    children: [
                      for (var i = 0; i < widget.children.length; i++)
                        widget.children[i].reveal(i),
                    ],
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

/// The app bar's glass: invisible at the top of the page, frosting in as
/// soon as content slides underneath.
class _FrostingBar extends StatelessWidget {
  const _FrostingBar({required this.offset});

  final ValueListenable<double> offset;

  @override
  Widget build(BuildContext context) {
    final glass = GlassStyle.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ValueListenableBuilder<double>(
      valueListenable: offset,
      builder: (context, value, _) {
        final t = (value / 28).clamp(0.0, 1.0);
        if (t == 0) return const SizedBox.expand();
        return ClipRect(
          child: SafeBackdrop(
            filter: ui.ImageFilter.blur(sigmaX: 24 * t, sigmaY: 24 * t),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: (dark ? const Color(0xFF0B1611) : const Color(0xFFF1F6F2))
                    .withValues(alpha: 0.72 * t),
                border: Border(
                  bottom: BorderSide(
                    color: glass.border.withValues(alpha: glass.border.a * t),
                  ),
                ),
              ),
              child: const SizedBox.expand(),
            ),
          ),
        );
      },
    );
  }
}

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final glass = GlassStyle.of(context);
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: glass.fillTop,
        side: BorderSide(color: glass.border),
        fixedSize: const Size(44, 44),
      ),
      icon: Icon(icon),
    );
  }
}

enum _AccountAction { refresh, signOut }

/// Avatar button with the signed-in phone number, role, a way to pick up
/// new access, and sign-out.
class AccountMenu extends ConsumerWidget {
  const AccountMenu({super.key});

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmAction(
      context,
      title: 'Sign out?',
      message: kDemoMode
          ? 'You can sign back in with your number.'
          : 'You\'ll need a new OTP to sign back in on this device.',
      confirmLabel: 'Sign out',
    );
    if (confirmed) {
      // The router listens to the session and sends us to the phone screen.
      await ref.read(sessionProvider).signOut();
    }
  }

  Future<void> _refreshAccess(BuildContext context, WidgetRef ref) async {
    final session = ref.read(sessionProvider);
    final before = session.role;
    var after = before;
    final ok = await runAction(context, () async {
      after = await session.refreshClaims();
    });
    // If the role changed, the router has already moved us.
    if (ok && after == before && context.mounted) {
      showToast(context, 'Your access is up to date.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final glass = GlassStyle.of(context);
    final phone = session.phoneNumber;

    return PopupMenuButton<_AccountAction>(
      tooltip: 'Account',
      offset: const Offset(0, 56),
      onSelected: (action) {
        switch (action) {
          case _AccountAction.refresh:
            _refreshAccess(context, ref);
          case _AccountAction.signOut:
            _confirmSignOut(context, ref);
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<_AccountAction>(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                phone == null ? 'Signed in' : PhoneFormat.pretty(phone),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: scheme.onSurface,
                ),
              ),
              Text(
                session.role.label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: _AccountAction.refresh,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.sync_rounded),
            title: Text('Refresh my access'),
          ),
        ),
        const PopupMenuItem(
          value: _AccountAction.signOut,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.logout_rounded),
            title: Text('Sign out'),
          ),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [glass.fillTop, glass.fillBottom],
            ),
            border: Border.all(color: glass.border),
          ),
          child: Icon(Icons.person_rounded, size: 22, color: scheme.primary),
        ),
      ),
    );
  }
}

/// "Good morning" etc., for dashboard titles.
String greetingFor(DateTime now) {
  final hour = now.hour;
  if (hour < 12) return 'Good morning';
  if (hour < 17) return 'Good afternoon';
  return 'Good evening';
}
