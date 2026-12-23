import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_mode.dart';
import '../models/app_role.dart';
import '../providers.dart';
import '../router/routes.dart';
import '../theme/app_theme.dart';
import 'brand_mark.dart';
import 'glass.dart';
import 'safe_backdrop.dart';
import '../utils/phone_format.dart';
import 'ambient_background.dart';
import 'feedback.dart';
import 'motion.dart';

/// Shared frame for every signed-in screen: the floating backdrop, a glass
/// app bar that frosts over as content scrolls under it, the account menu,
/// and a width-capped body whose items rise into place one after another.
class RoleScaffold extends ConsumerStatefulWidget {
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
    this.topSearch,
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
  final Widget? topSearch;

  @override
  ConsumerState<RoleScaffold> createState() => _RoleScaffoldState();
}

class _RoleScaffoldState extends ConsumerState<RoleScaffold> {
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
    final desktop = width >= 980;
    final role = ref.watch(sessionProvider).role;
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

    final scrollView = BackdropGroup(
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
            bottom: widget.topSearch == null
                ? null
                : PreferredSize(
                    preferredSize: const Size.fromHeight(56),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        side,
                        4,
                        side,
                        AppSpacing.sm,
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: widget.topSearch!,
                        ),
                      ),
                    ),
                  ),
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
              if (!desktop)
                Builder(
                  builder: (context) => IconButton(
                    tooltip: 'Open navigation',
                    onPressed: Scaffold.of(context).openDrawer,
                    icon: const Icon(Icons.menu_rounded),
                  ),
                ),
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
    );

    return AmbientBackground(
      scrollOffset: _offset,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: widget.floatingActionButton,
        drawer: desktop ? null : _RoleDrawer(role: role),
        body: desktop
            ? Row(
                children: [
                  _DesktopNavigation(role: role),
                  Expanded(child: scrollView),
                ],
              )
            : scrollView,
      ),
    );
  }
}

class _DesktopNavigation extends StatelessWidget {
  const _DesktopNavigation({required this.role});

  final AppRole role;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: SizedBox(
          width: 248,
          child: GlassPanel(
            padding: EdgeInsets.zero,
            radius: AppRadii.xl,
            child: Column(
              children: [
                _BrandHome(role: role),
                const Divider(height: 1),
                Expanded(child: _RoleNavList(role: role)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleDrawer extends StatelessWidget {
  const _RoleDrawer({required this.role});

  final AppRole role;

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: Colors.transparent,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: GlassPanel(
            padding: EdgeInsets.zero,
            radius: AppRadii.xl,
            child: Column(
              children: [
                _BrandHome(role: role),
                const Divider(height: 1),
                Expanded(child: _RoleNavList(role: role, closeOnTap: true)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BrandHome extends StatelessWidget {
  const _BrandHome({required this.role});

  final AppRole role;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.go(Routes.homeFor(role)),
      borderRadius: BorderRadius.circular(AppRadii.lg),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.sm,
        ),
        child: Row(
          children: [
            const BrandMark(size: 36, showWordmark: false),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'SmartPG',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
            const Icon(Icons.home_rounded, size: 18),
          ],
        ),
      ),
    );
  }
}

class _RoleNavList extends StatelessWidget {
  const _RoleNavList({required this.role, this.closeOnTap = false});

  final AppRole role;
  final bool closeOnTap;

  @override
  Widget build(BuildContext context) {
    final path = GoRouterState.of(context).uri.path;
    final groups = _navGroups(role);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.lg,
      ),
      children: [
        for (final group in groups)
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              initiallyExpanded: true,
              maintainState: true,
              tilePadding: const EdgeInsets.symmetric(horizontal: 10),
              childrenPadding: const EdgeInsets.only(bottom: AppSpacing.sm),
              leading: Icon(group.icon, size: 20),
              title: Text(
                group.label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: Theme.of(context).colorScheme.tertiary,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              children: [
                for (final item in group.items)
                  _NavItem(
                    item: item,
                    selected: _isSelected(path, item.route),
                    closeOnTap: closeOnTap,
                  ),
              ],
            ),
          ),
      ],
    );
  }

  bool _isSelected(String path, String route) =>
      path == route || (route != Routes.homeFor(role) && path.startsWith('$route/'));
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.item,
    required this.selected,
    required this.closeOnTap,
  });

  final _NavItemSpec item;
  final bool selected;
  final bool closeOnTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: item.label,
      child: ListTile(
        dense: true,
        selected: selected,
        selectedTileColor: scheme.primary.withValues(alpha: 0.12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
        leading: Icon(item.icon, size: 19),
        title: Text(
          item.label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
        ),
        onTap: () {
          if (closeOnTap) Navigator.of(context).pop();
          context.go(item.route);
        },
      ),
    );
  }
}

class _NavGroupSpec {
  const _NavGroupSpec({
    required this.label,
    required this.icon,
    required this.items,
  });

  final String label;
  final IconData icon;
  final List<_NavItemSpec> items;
}

class _NavItemSpec {
  const _NavItemSpec({
    required this.label,
    required this.icon,
    required this.route,
  });

  final String label;
  final IconData icon;
  final String route;
}

List<_NavGroupSpec> _navGroups(AppRole role) {
  switch (role) {
    case AppRole.superAdmin:
      return const [
        _NavGroupSpec(
          label: 'Platform',
          icon: Icons.dashboard_rounded,
          items: [
            _NavItemSpec(
              label: 'Overview',
              icon: Icons.grid_view_rounded,
              route: Routes.superAdmin,
            ),
            _NavItemSpec(
              label: 'Provision',
              icon: Icons.add_business_outlined,
              route: Routes.saProvision,
            ),
            _NavItemSpec(
              label: 'Subscriptions',
              icon: Icons.receipt_long_outlined,
              route: Routes.saSubscriptions,
            ),
            _NavItemSpec(
              label: 'Metrics',
              icon: Icons.query_stats_rounded,
              route: Routes.saMetrics,
            ),
          ],
        ),
      ];
    case AppRole.pgAdmin:
      return const [
        _NavGroupSpec(
          label: 'Overview',
          icon: Icons.dashboard_rounded,
          items: [
            _NavItemSpec(
              label: 'Home',
              icon: Icons.home_rounded,
              route: Routes.pgAdmin,
            ),
          ],
        ),
        _NavGroupSpec(
          label: 'Property',
          icon: Icons.apartment_rounded,
          items: [
            _NavItemSpec(
              label: 'Setup',
              icon: Icons.tune_rounded,
              route: Routes.pgOnboarding,
            ),
            _NavItemSpec(
              label: 'Rooms',
              icon: Icons.bed_outlined,
              route: Routes.pgRooms,
            ),
          ],
        ),
        _NavGroupSpec(
          label: 'Money',
          icon: Icons.account_balance_wallet_outlined,
          items: [
            _NavItemSpec(
              label: 'Ledger',
              icon: Icons.receipt_long_outlined,
              route: Routes.pgLedger,
            ),
            _NavItemSpec(
              label: 'Profit',
              icon: Icons.insights_outlined,
              route: Routes.pgProfit,
            ),
          ],
        ),
        _NavGroupSpec(
          label: 'People',
          icon: Icons.groups_2_outlined,
          items: [
            _NavItemSpec(
              label: 'Requests',
              icon: Icons.how_to_reg_outlined,
              route: Routes.pgRequests,
            ),
            _NavItemSpec(
              label: 'Residents',
              icon: Icons.people_outline_rounded,
              route: Routes.pgResidents,
            ),
            _NavItemSpec(
              label: 'Staff',
              icon: Icons.badge_outlined,
              route: Routes.pgStaff,
            ),
          ],
        ),
        _NavGroupSpec(
          label: 'Operations',
          icon: Icons.construction_rounded,
          items: [
            _NavItemSpec(
              label: 'Tickets',
              icon: Icons.build_circle_outlined,
              route: Routes.pgTickets,
            ),
            _NavItemSpec(
              label: 'Meals',
              icon: Icons.restaurant_outlined,
              route: Routes.pgMeals,
            ),
            _NavItemSpec(
              label: 'Notices',
              icon: Icons.campaign_outlined,
              route: Routes.pgNotices,
            ),
            _NavItemSpec(
              label: 'Amenities',
              icon: Icons.local_laundry_service_outlined,
              route: Routes.pgAmenities,
            ),
            _NavItemSpec(
              label: 'Entry & exit',
              icon: Icons.door_front_door_outlined,
              route: Routes.pgEntryExit,
            ),
          ],
        ),
      ];
    case AppRole.resident:
      return const [
        _NavGroupSpec(
          label: 'Everyday',
          icon: Icons.wb_sunny_outlined,
          items: [
            _NavItemSpec(
              label: 'Home',
              icon: Icons.home_rounded,
              route: Routes.resident,
            ),
            _NavItemSpec(
              label: 'Rent',
              icon: Icons.payments_outlined,
              route: Routes.resRent,
            ),
            _NavItemSpec(
              label: 'Meals',
              icon: Icons.restaurant_menu_rounded,
              route: Routes.resMeals,
            ),
            _NavItemSpec(
              label: 'Lunch box',
              icon: Icons.takeout_dining_outlined,
              route: Routes.resLunchBox,
            ),
          ],
        ),
        _NavGroupSpec(
          label: 'Around the PG',
          icon: Icons.apartment_outlined,
          items: [
            _NavItemSpec(
              label: 'Tickets',
              icon: Icons.handyman_outlined,
              route: Routes.resTickets,
            ),
            _NavItemSpec(
              label: 'Amenities',
              icon: Icons.local_laundry_service_outlined,
              route: Routes.resAmenities,
            ),
            _NavItemSpec(
              label: 'Entry & exit',
              icon: Icons.door_front_door_outlined,
              route: Routes.resEntryExit,
            ),
            _NavItemSpec(
              label: 'Notices',
              icon: Icons.campaign_outlined,
              route: Routes.resNotices,
            ),
          ],
        ),
        _NavGroupSpec(
          label: 'More',
          icon: Icons.more_horiz_rounded,
          items: [
            _NavItemSpec(
              label: 'Join another PG',
              icon: Icons.travel_explore_rounded,
              route: Routes.searchPg,
            ),
          ],
        ),
      ];
    case AppRole.staff:
      return const [
        _NavGroupSpec(
          label: 'Shift',
          icon: Icons.work_outline_rounded,
          items: [
            _NavItemSpec(
              label: 'Home',
              icon: Icons.home_rounded,
              route: Routes.staff,
            ),
            _NavItemSpec(
              label: 'Tasks',
              icon: Icons.task_alt_rounded,
              route: Routes.staffTasks,
            ),
          ],
        ),
      ];
    case AppRole.unknown:
      return const [
        _NavGroupSpec(
          label: 'Welcome',
          icon: Icons.travel_explore_rounded,
          items: [
            _NavItemSpec(
              label: 'Find your PG',
              icon: Icons.search_rounded,
              route: Routes.searchPg,
            ),
          ],
        ),
      ];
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

enum _AccountAction { phone, email, refresh, signOut }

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

  Future<void> _openExternal(
    BuildContext context,
    Uri uri,
    String failure,
  ) async {
    await runAction(context, () async {
      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!opened) throw StateError(failure);
    });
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
          case _AccountAction.phone:
            if (phone != null) {
              _openExternal(
                context,
                Uri(scheme: 'tel', path: phone),
                'Could not open the phone app.',
              );
            }
          case _AccountAction.email:
            _openExternal(
              context,
              Uri(
                scheme: 'mailto',
                path: 'tejus.sgowda07@gmail.com',
              ),
              'Could not open the email app.',
            );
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
        if (phone != null)
          PopupMenuItem(
            value: _AccountAction.phone,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.phone_outlined),
              title: Text('Call ${PhoneFormat.pretty(phone)}'),
            ),
          ),
        const PopupMenuItem(
          value: _AccountAction.email,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.mail_outline_rounded),
            title: Text('Email support'),
          ),
        ),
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
