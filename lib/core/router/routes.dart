import '../models/app_role.dart';

/// Every route path in one place — screens navigate with these constants,
/// never hand-typed strings, so a renamed route can't leave a dead link.
abstract final class Routes {
  static const root = '/';
  static const home = '/home';
  static const splash = '/splash';

  static const phone = '/auth/phone';
  static const otp = '/auth/otp';

  // Super Admin
  static const superAdmin = '/super-admin';
  static const saProvision = '/super-admin/provision';
  static const saSubscriptions = '/super-admin/subscriptions';
  static const saMetrics = '/super-admin/metrics';
  static String saPg(String pgId) => '/super-admin/pgs/$pgId';

  // PG Admin
  static const pgAdmin = '/pg-admin';
  static const pgOnboarding = '/pg-admin/onboarding';
  static const pgRooms = '/pg-admin/rooms';
  static const pgLedger = '/pg-admin/ledger';
  static const pgProfit = '/pg-admin/profit';
  static const pgRequests = '/pg-admin/requests';
  static const pgResidents = '/pg-admin/residents';
  static const pgTickets = '/pg-admin/tickets';
  static const pgMeals = '/pg-admin/meals';
  static const pgStaff = '/pg-admin/staff';
  static const pgNotices = '/pg-admin/notices';
  static const pgAmenities = '/pg-admin/amenities';
  static const pgEntryExit = '/pg-admin/entry-exit';

  // Resident
  static const resident = '/resident';
  static const searchPg = '/resident/search';
  static const resRent = '/resident/rent';
  static const resMeals = '/resident/meals';
  static const resLunchBox = '/resident/lunch-box';
  static const resTickets = '/resident/tickets';
  static const resAmenities = '/resident/amenities';
  static const resEntryExit = '/resident/entry-exit';
  static const resNotices = '/resident/notices';

  // Staff
  static const staff = '/staff';
  static const staffTasks = '/staff/tasks';

  /// Query params are URI-encoded here. Passing a raw "+91..." in a query
  /// string decodes the "+" as a space, which is what broke the OTP screen.
  static String otpFor({
    required String phoneNumber,
    required String verificationId,
  }) =>
      Uri(
        path: otp,
        queryParameters: {'phone': phoneNumber, 'vid': verificationId},
      ).toString();

  /// Where a signed-in user with [role] lands.
  static String homeFor(AppRole role) {
    switch (role) {
      case AppRole.superAdmin:
        return superAdmin;
      case AppRole.pgAdmin:
        return pgAdmin;
      case AppRole.resident:
        return resident;
      case AppRole.staff:
        return staff;
      case AppRole.unknown:
        // Signed in but no role claim yet — a brand-new resident.
        return searchPg;
    }
  }

  // Most specific prefix first: /resident/search must be checked before
  // /resident.
  static const _access = <String, Set<AppRole>>{
    superAdmin: {AppRole.superAdmin},
    pgAdmin: {AppRole.pgAdmin},
    searchPg: {AppRole.unknown, AppRole.resident},
    resident: {AppRole.resident},
    staff: {AppRole.staff},
  };

  /// Roles allowed on [path], or null if the path isn't role-scoped.
  static Set<AppRole>? rolesFor(String path) {
    for (final entry in _access.entries) {
      if (path == entry.key || path.startsWith('${entry.key}/')) {
        return entry.value;
      }
    }
    return null;
  }
}
