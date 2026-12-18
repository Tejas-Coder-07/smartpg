import 'package:firebase_auth/firebase_auth.dart';

/// Wraps FirebaseAuth's phone-OTP flow so the UI stays dumb: screens call
/// these methods and react to the callbacks, they never touch FirebaseAuth
/// directly. This is also the seam where you'd add rate-limit-aware retry
/// UI later without touching any screen code.
class AuthService {
  AuthService(this._auth);

  final FirebaseAuth _auth;

  User? get currentUser => _auth.currentUser;
  Stream<User?> authStateChanges() => _auth.authStateChanges();

  /// Starts phone verification.
  /// - [onCodeSent] fires once the SMS is on its way; carries the
  ///   verificationId the OTP screen needs to pass into [verifyOtp].
  /// - [onAutoVerified] fires on Android devices that can auto-read the
  ///   SMS — sign-in completes without the user typing anything.
  /// - Firebase Phone Auth already handles rate limiting, abuse
  ///   protection and SMS retry on its own (PRD Section 6) — this wrapper
  ///   doesn't need to reimplement any of that.
  Future<void> sendOtp({
    required String phoneNumber,
    required void Function(String verificationId) onCodeSent,
    required void Function(UserCredential credential) onAutoVerified,
    required void Function(FirebaseAuthException error) onError,
  }) {
    return _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (credential) async {
        final result = await _auth.signInWithCredential(credential);
        onAutoVerified(result);
      },
      verificationFailed: onError,
      codeSent: (verificationId, _) => onCodeSent(verificationId),
      codeAutoRetrievalTimeout: (_) {},
    );
  }

  Future<UserCredential> verifyOtp({
    required String verificationId,
    required String smsCode,
  }) {
    final credential = PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode,
    );
    return _auth.signInWithCredential(credential);
  }

  Future<void> signOut() => _auth.signOut();
}
