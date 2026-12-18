import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_role.dart';

/// Role is read from Firebase Auth custom claims, not from a Firestore
/// document. Claims travel on the signed ID token, so firestore.rules can
/// check `request.auth.token.role` / `request.auth.token.pgIds` directly —
/// no extra read on every rule evaluation, and no risk of a resident
/// editing a "role" field in their own document to promote themselves.
/// That's what "tenant isolation enforced as security rules at the
/// platform level" (PRD Section 6) means in practice.
///
/// Claims are only ever set server-side, by a Cloud Function, at the
/// moments they should change:
///   - Super Admin provisions a PG          -> pgAdmin claim + pgIds
///   - PG Admin approves a resident's join  -> resident claim + pgIds
///   - PG Admin adds a staff member          -> staff claim + pgIds
/// See functions/src/index.ts.
class RoleService {
  RoleService(this._auth);

  final FirebaseAuth _auth;

  /// Role and PG ids from a single token read. Pass [forceRefresh] after a
  /// Cloud Function has changed this user's claims — otherwise the cached
  /// ID token (valid for up to an hour) still carries the old ones.
  Future<RoleClaims> readClaims({bool forceRefresh = false}) async {
    final user = _auth.currentUser;
    if (user == null) return RoleClaims.none;
    final token = await user.getIdTokenResult(forceRefresh);
    final ids = token.claims?['pgIds'] as List<dynamic>?;
    return RoleClaims(
      role: AppRoleClaim.fromClaim(token.claims?['role'] as String?),
      pgIds: List.unmodifiable(ids?.cast<String>() ?? const <String>[]),
    );
  }

  Future<AppRole> currentRole({bool forceRefresh = false}) async {
    final user = _auth.currentUser;
    if (user == null) return AppRole.unknown;
    final token = await user.getIdTokenResult(forceRefresh);
    return AppRoleClaim.fromClaim(token.claims?['role'] as String?);
  }

  /// PG ids this user has a role in. Also carried as a claim so rules can
  /// check membership without a Firestore read.
  Future<List<String>> currentPgIds({bool forceRefresh = false}) async {
    final user = _auth.currentUser;
    if (user == null) return [];
    final token = await user.getIdTokenResult(forceRefresh);
    final ids = token.claims?['pgIds'] as List<dynamic>?;
    return ids?.cast<String>() ?? [];
  }
}

class RoleClaims {
  const RoleClaims({required this.role, required this.pgIds});

  static const none = RoleClaims(role: AppRole.unknown, pgIds: []);

  final AppRole role;
  final List<String> pgIds;
}
