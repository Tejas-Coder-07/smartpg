import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../demo/demo_backend.dart';
import '../models/app_role.dart';
import '../services/role_service.dart';

enum SessionStatus {
  /// Waiting on Firebase Auth's first event, or on a fresh sign-in's claims.
  loading,
  signedOut,
  signedIn,
}

/// Single source of truth for "who is signed in and what may they see".
///
/// The router's `redirect` must be synchronous, but role lives in custom
/// claims that take an async token read. This controller does that read
/// once per token change and caches the result, so `redirect` can guard
/// every route without awaiting anything. It listens to [FirebaseAuth.
/// idTokenChanges] rather than authStateChanges, so a forced token refresh
/// (after a resident is approved, say) re-resolves the role and the router
/// moves the user to their new home on its own.
///
/// In demo mode ([SessionController.demo]) there is no Firebase at all:
/// sign-in takes a phone number and a persona, and roles come from
/// [DemoBackend], which plays the part of the Cloud Functions.
class SessionController extends ChangeNotifier {
  SessionController(FirebaseAuth auth, RoleService roles)
      : _auth = auth,
        _roles = roles {
    _subscription = auth.idTokenChanges().listen(_onUser);
  }

  /// No Firebase: starts signed out and signs in with [signInDemo].
  SessionController.demo()
      : _auth = null,
        _roles = null {
    _status = SessionStatus.signedOut;
  }

  final FirebaseAuth? _auth;
  final RoleService? _roles;
  StreamSubscription<User?>? _subscription;

  bool get isDemo => _auth == null;

  SessionStatus _status = SessionStatus.loading;
  RoleClaims _claims = RoleClaims.none;
  String? _phoneNumber;
  String? _uid;

  // Bumped on every resolve so a slow, stale token read can't overwrite a
  // newer one (e.g. sign-out landing while the sign-in read is in flight).
  int _generation = 0;

  SessionStatus get status => _status;
  AppRole get role => _claims.role;
  List<String> get pgIds => _claims.pgIds;
  String? get primaryPgId => _claims.pgIds.isEmpty ? null : _claims.pgIds.first;
  String? get phoneNumber => _phoneNumber;

  /// The signed-in user's uid, or null when signed out.
  String? get uid => _uid;

  // ---- demo mode -------------------------------------------------------

  /// Signs in with just a phone number — no SMS code. [persona] picks
  /// whose account to open; [DemoPersona.newUser] opens the account that
  /// belongs to [phoneNumber] itself.
  void signInDemo({required String phoneNumber, required DemoPersona persona}) {
    final account = DemoBackend.instance.signIn(phoneNumber, persona);
    ++_generation;
    _uid = account.uid;
    _phoneNumber = phoneNumber;
    _claims = account.claims;
    _status = SessionStatus.signedIn;
    notifyListeners();
  }

  // ---- both modes -------------------------------------------------------

  Future<void> signOut() async {
    final auth = _auth;
    if (auth != null) {
      // The token listener sees the sign-out and updates everything.
      await auth.signOut();
      return;
    }
    ++_generation;
    _status = SessionStatus.signedOut;
    _claims = RoleClaims.none;
    _phoneNumber = null;
    _uid = null;
    notifyListeners();
  }

  /// Forces a token refresh to pick up claims a Cloud Function just set.
  /// Returns the (possibly new) role; listeners are notified if it changed.
  Future<AppRole> refreshClaims() async {
    final roles = _roles;
    if (roles == null) {
      final uid = _uid;
      if (uid != null) {
        _claims = DemoBackend.instance.claimsFor(uid);
        notifyListeners();
      }
      return _claims.role;
    }
    final generation = ++_generation;
    final claims = await roles.readClaims(forceRefresh: true);
    if (generation == _generation) {
      _claims = claims;
      notifyListeners();
    }
    return claims.role;
  }

  // ---- live mode ----------------------------------------------------------

  Future<void> _onUser(User? user) async {
    final generation = ++_generation;

    if (user == null) {
      _status = SessionStatus.signedOut;
      _claims = RoleClaims.none;
      _phoneNumber = null;
      _uid = null;
      notifyListeners();
      return;
    }

    // A brand-new sign-in shows the splash while claims resolve. A routine
    // hourly token refresh for an already-signed-in user must not.
    if (_status != SessionStatus.signedIn) {
      _status = SessionStatus.loading;
      notifyListeners();
    }

    RoleClaims claims;
    try {
      claims = await _roles!.readClaims();
    } catch (_) {
      // Offline or token error: fall back to the no-role experience rather
      // than spinning forever. The next token change retries.
      claims = RoleClaims.none;
    }
    if (generation != _generation) return;

    _claims = claims;
    _phoneNumber = user.phoneNumber;
    _uid = user.uid;
    _status = SessionStatus.signedIn;
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
