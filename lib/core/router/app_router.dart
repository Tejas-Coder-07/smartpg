import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../models/app_role.dart';
import '../providers.dart';
import '../session/session_controller.dart';
import '../theme/app_theme.dart';
import 'routes.dart';
import '../../features/auth/screens/phone_entry_screen.dart';
import '../../features/auth/screens/otp_verify_screen.dart';
import '../../features/common/screens/not_found_screen.dart';
import '../../features/common/screens/notice_board_screen.dart';
import '../../features/common/screens/splash_screen.dart';
import '../../features/super_admin/screens/dashboard_screen.dart';
import '../../features/super_admin/screens/metrics_screen.dart';
import '../../features/super_admin/screens/pg_detail_screen.dart';
import '../../features/super_admin/screens/provision_screen.dart';
import '../../features/super_admin/screens/subscriptions_screen.dart';
import '../../features/pg_admin/screens/amenities_screen.dart';
import '../../features/pg_admin/screens/dashboard_screen.dart';
import '../../features/pg_admin/screens/entry_exit_screen.dart';
import '../../features/pg_admin/screens/ledger_screen.dart';
import '../../features/pg_admin/screens/meals_screen.dart';
import '../../features/pg_admin/screens/notices_screen.dart';
import '../../features/pg_admin/screens/onboarding_screen.dart';
import '../../features/pg_admin/screens/profit_screen.dart';
import '../../features/pg_admin/screens/requests_screen.dart';
import '../../features/pg_admin/screens/residents_screen.dart';
import '../../features/pg_admin/screens/rooms_screen.dart';
import '../../features/pg_admin/screens/staff_screen.dart';
import '../../features/pg_admin/screens/tickets_screen.dart';
import '../../features/resident/screens/amenities_screen.dart';
import '../../features/resident/screens/entry_exit_screen.dart';
import '../../features/resident/screens/home_screen.dart';
import '../../features/resident/screens/lunch_box_screen.dart';
import '../../features/resident/screens/meals_screen.dart';
import '../../features/resident/screens/rent_screen.dart';
import '../../features/resident/screens/search_pg_screen.dart';
import '../../features/resident/screens/tickets_screen.dart';
import '../../features/staff/screens/home_screen.dart';
import '../../features/staff/screens/tasks_screen.dart';

// Re-exported so existing `import 'app_router.dart'` call sites that used
// these providers keep compiling.
export '../providers.dart' show authServiceProvider, roleServiceProvider;

/// Every page enters with the same depth move: it swings in from the
/// right like a door turning toward you, while the page behind it recedes.
Page<void> _page(GoRouterState state, Widget child) => CustomTransitionPage(
      key: state.pageKey,
      child: child,
      transitionDuration: AppMotion.page,
      reverseTransitionDuration: const Duration(milliseconds: 340),
      transitionsBuilder: _depthTransition,
    );

Widget _depthTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondary,
  Widget child,
) {
  if (MediaQuery.disableAnimationsOf(context)) {
    return FadeTransition(opacity: animation, child: child);
  }
  final enter = CurvedAnimation(
    parent: animation,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  final leave = CurvedAnimation(parent: secondary, curve: Curves.easeOutCubic);
  return AnimatedBuilder(
    animation: Listenable.merge([enter, leave]),
    child: child,
    builder: (context, child) {
      final e = enter.value;
      final l = leave.value;
      return Opacity(
        opacity: e.clamp(0.0, 1.0),
        child: Transform(
          alignment: Alignment.centerLeft,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0009)
            ..rotateY((1 - e) * -0.28),
          child: Transform.translate(
            offset: Offset((1 - e) * 56, 0),
            child: Transform.scale(
              scale: 1 - 0.06 * l,
              child: child,
            ),
          ),
        ),
      );
    },
  );
}

GoRoute _r(String path, Widget Function(GoRouterState s) build,
        {List<RouteBase> routes = const []}) =>
    GoRoute(
      path: path,
      pageBuilder: (context, state) => _page(state, build(state)),
      routes: routes,
    );

final appRouterProvider = Provider<GoRouter>((ref) {
  final session = ref.watch(sessionProvider);

  final router = GoRouter(
    initialLocation: Routes.root,
    // Re-runs `redirect` whenever the user, their role, or their PG
    // membership changes — that's what moves people between dashboards.
    refreshListenable: session,
    redirect: (context, state) => _redirect(session, state),
    errorPageBuilder: (context, state) =>
        _page(state, NotFoundScreen(path: state.uri.path)),
    routes: [
      // `/` and `/home` are aliases that `redirect` always forwards to the
      // signed-in user's own dashboard; the splash is only a fallback frame.
      _r(Routes.root, (s) => const SplashScreen()),
      _r(Routes.home, (s) => const SplashScreen()),
      _r(Routes.splash, (s) => const SplashScreen()),
      _r(Routes.phone, (s) => const PhoneEntryScreen()),
      GoRoute(
        path: Routes.otp,
        // Landing here without a verification id (reload, stale link) used
        // to show a form that could never succeed. Send them back instead.
        redirect: (c, s) =>
            (s.uri.queryParameters['vid'] ?? '').isEmpty ? Routes.phone : null,
        pageBuilder: (c, s) => _page(
          s,
          OtpVerifyScreen(
            phoneNumber: s.uri.queryParameters['phone'] ?? '',
            verificationId: s.uri.queryParameters['vid'] ?? '',
          ),
        ),
      ),

      // ---- Super Admin ------------------------------------------------
      _r(Routes.superAdmin, (s) => const SuperAdminDashboardScreen(), routes: [
        _r('provision', (s) => const ProvisionPgScreen()),
        _r('subscriptions', (s) => const SubscriptionsScreen()),
        _r('metrics', (s) => const PlatformMetricsScreen()),
        _r('pgs/:pgId',
            (s) => SaPgDetailScreen(pgId: s.pathParameters['pgId'] ?? '')),
      ]),

      // ---- PG Admin ---------------------------------------------------
      _r(Routes.pgAdmin, (s) => const PgAdminDashboardScreen(), routes: [
        _r('onboarding', (s) => const PgOnboardingScreen()),
        _r('rooms', (s) => const RoomsScreen()),
        _r('ledger', (s) => const LedgerScreen()),
        _r('profit', (s) => const ProfitScreen()),
        _r('requests', (s) => const JoinRequestsScreen()),
        _r('residents', (s) => const ResidentsScreen()),
        _r('tickets', (s) => const AdminTicketsScreen()),
        _r('meals', (s) => const MealCountsScreen()),
        _r('staff', (s) => const StaffScreen()),
        _r('notices', (s) => const AdminNoticesScreen()),
        _r('amenities', (s) => const AdminAmenitiesScreen()),
        _r('entry-exit', (s) => const EntryExitLogScreen()),
      ]),

      // ---- Resident ---------------------------------------------------
      _r(Routes.resident, (s) => const ResidentHomeScreen(), routes: [
        _r('rent', (s) => const RentScreen()),
        _r('meals', (s) => const ResidentMealsScreen()),
        _r('lunch-box', (s) => const LunchBoxScreen()),
        _r('tickets', (s) => const ResidentTicketsScreen()),
        _r('amenities', (s) => const ResidentAmenitiesScreen()),
        _r('entry-exit', (s) => const ResidentEntryExitScreen()),
        _r('notices', (s) => const NoticeBoardScreen()),
      ]),
      // Top-level, not nested under /resident: for a brand-new user this IS
      // home, and nesting would stack the resident screen underneath it.
      // Residents reach it with push(), so their back button still works.
      _r(Routes.searchPg, (s) => const SearchPgScreen()),

      // ---- Staff ------------------------------------------------------
      _r(Routes.staff, (s) => const StaffHomeScreen(), routes: [
        _r('tasks', (s) => const StaffTasksScreen()),
      ]),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});

/// Synchronous on purpose — it only reads the cached [SessionController].
String? _redirect(SessionController session, GoRouterState state) {
  final path = state.uri.path;
  final onAuth = path.startsWith('/auth');
  final isLanding =
      path == Routes.root || path == Routes.home || path == Routes.splash;

  switch (session.status) {
    case SessionStatus.loading:
      if (path == Routes.splash) return null;
      if (isLanding || onAuth) return Routes.splash;
      // Remember the deep link and come back to it once the role is known.
      return Uri(
        path: Routes.splash,
        queryParameters: {'from': state.uri.toString()},
      ).toString();

    case SessionStatus.signedOut:
      return onAuth ? null : Routes.phone;

    case SessionStatus.signedIn:
      final home = Routes.homeFor(session.role);
      if (path == Routes.splash) {
        final from = state.uri.queryParameters['from'];
        final fromPath = from == null ? null : Uri.tryParse(from)?.path;
        if (fromPath != null && _canVisit(fromPath, session.role)) return from;
        return home;
      }
      if (onAuth || isLanding) return home;

      // Role guard: a resident typing /super-admin lands on their own home,
      // not on another role's screen.
      final allowed = Routes.rolesFor(path);
      if (allowed != null && !allowed.contains(session.role)) return home;
      return null;
  }
}

bool _canVisit(String path, AppRole role) =>
    Routes.rolesFor(path)?.contains(role) ?? false;
