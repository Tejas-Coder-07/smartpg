/// Mirrors the `role` custom claim set on the Firebase Auth ID token by
/// Cloud Functions (see functions/src/index.ts). Keep this enum's string
/// values in sync with the claim values and with firestore.rules — all
/// three must agree, since the claim is the single source of truth for
/// access control in this app.
enum AppRole { superAdmin, pgAdmin, resident, staff, unknown }

extension AppRoleClaim on AppRole {
  static AppRole fromClaim(String? claim) {
    switch (claim) {
      case 'superAdmin':
        return AppRole.superAdmin;
      case 'pgAdmin':
        return AppRole.pgAdmin;
      case 'resident':
        return AppRole.resident;
      case 'staff':
        return AppRole.staff;
      default:
        return AppRole.unknown;
    }
  }

  /// Human-readable label for the account menu and headers.
  String get label {
    switch (this) {
      case AppRole.superAdmin:
        return 'Super Admin';
      case AppRole.pgAdmin:
        return 'PG Admin';
      case AppRole.resident:
        return 'Resident';
      case AppRole.staff:
        return 'Staff';
      case AppRole.unknown:
        return 'New member';
    }
  }
}
