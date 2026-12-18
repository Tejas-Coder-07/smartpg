import 'package:firebase_auth/firebase_auth.dart';

/// Turns Firebase Auth error codes into sentences a resident can act on.
String friendlyAuthError(Object error) {
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'invalid-phone-number':
        return 'That phone number isn\'t valid. Check it and try again.';
      case 'too-many-requests':
        return 'Too many attempts from this device. Wait a few minutes and try again.';
      case 'quota-exceeded':
        return 'We\'ve hit today\'s SMS limit. Please try again later.';
      case 'network-request-failed':
        return 'No internet connection. Check your network and try again.';
      case 'invalid-verification-code':
        return 'That code isn\'t right. Check the SMS and try again.';
      case 'session-expired':
      case 'code-expired':
        return 'This code has expired. Tap "Resend code" for a new one.';
      case 'invalid-verification-id':
        return 'This sign-in attempt expired. Go back and request a new code.';
    }
    if (error.message != null && error.message!.isNotEmpty) {
      return error.message!;
    }
  }
  return 'Something went wrong. Please try again.';
}
