/// Centralized Firestore path builders.
///
/// Keeping every collection/document path in one place means the client
/// code, firestore.rules, and the Cloud Functions all agree on the exact
/// same shape. A mismatch between "where the client writes" and "where the
/// rule checks" is the single most common source of "works for the admin,
/// breaks for the resident" bugs in a multi-tenant app — so nothing outside
/// this file should ever hand-build a path string.
class FirestorePaths {
  FirestorePaths._();

  // Global, not scoped to any PG — a resident's identity follows them
  // across PGs (Section 3 of the PRD).
  static const users = 'users';
  static String user(String uid) => 'users/$uid';

  static const pgs = 'pgs';
  static String pg(String pgId) => 'pgs/$pgId';

  /// Public, read-only PG cards for search. Written only by Cloud Functions.
  static const pgDirectory = 'pgDirectory';

  // Everything below is scoped under a single pg_id, which is exactly what
  // makes tenant isolation a one-line security rule per collection instead
  // of a `where pgId ==` filter that a client could forget to apply.
  static String rooms(String pgId) => 'pgs/$pgId/rooms';
  static String room(String pgId, String roomId) => 'pgs/$pgId/rooms/$roomId';

  static String residents(String pgId) => 'pgs/$pgId/residents';
  static String resident(String pgId, String uid) =>
      'pgs/$pgId/residents/$uid';

  static String staff(String pgId) => 'pgs/$pgId/staff';
  static String staffMember(String pgId, String staffId) =>
      'pgs/$pgId/staff/$staffId';

  static String ledger(String pgId) => 'pgs/$pgId/ledger';
  static String ledgerEntry(String pgId, String entryId) =>
      'pgs/$pgId/ledger/$entryId';

  static String tickets(String pgId) => 'pgs/$pgId/tickets';
  static String ticket(String pgId, String ticketId) =>
      'pgs/$pgId/tickets/$ticketId';

  static String notices(String pgId) => 'pgs/$pgId/notices';
  static String notice(String pgId, String id) => 'pgs/$pgId/notices/$id';

  static String amenities(String pgId) => 'pgs/$pgId/amenities';
  static String amenity(String pgId, String id) => 'pgs/$pgId/amenities/$id';

  static String mealAttendanceDay(String pgId, String yyyyMmDd) =>
      'pgs/$pgId/mealAttendance/$yyyyMmDd/entries';
  static String mealEntry(String pgId, String yyyyMmDd, String uid) =>
      'pgs/$pgId/mealAttendance/$yyyyMmDd/entries/$uid';

  static String entryExitLogs(String pgId) => 'pgs/$pgId/entryExitLogs';
}
