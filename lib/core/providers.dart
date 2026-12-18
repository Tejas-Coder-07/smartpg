import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'config/app_mode.dart';
import 'services/auth_service.dart';
import 'services/role_service.dart';
import 'session/session_controller.dart';

// Kept apart from the router so screens can read these without importing
// app_router.dart (which itself imports every screen).

/// Live mode only — demo mode never touches Firebase Auth.
final authServiceProvider =
    Provider((ref) => AuthService(FirebaseAuth.instance));

/// Live mode only.
final roleServiceProvider =
    Provider((ref) => RoleService(FirebaseAuth.instance));

final sessionProvider = Provider<SessionController>((ref) {
  final session = kDemoMode
      ? SessionController.demo()
      : SessionController(
          FirebaseAuth.instance,
          ref.watch(roleServiceProvider),
        );
  ref.onDispose(session.dispose);
  return session;
});
