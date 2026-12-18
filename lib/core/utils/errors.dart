import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

/// Turns Firestore / Cloud Function failures into a sentence that says what
/// happened and what to do next.
String friendlyError(Object error) {
  if (error is FirebaseFunctionsException) {
    // Our own functions throw HttpsError with a message written for people.
    final message = error.message;
    if (error.code != 'internal' && message != null && message.isNotEmpty) {
      return message;
    }
    return _byCode(error.code);
  }
  if (error is FirebaseException) return _byCode(error.code);
  if (error is StateError) return error.message;
  return 'Something went wrong. Try again.';
}

String _byCode(String code) => switch (code) {
      'permission-denied' =>
        'You don\'t have access to do that. Try "Refresh my access" from the account menu.',
      'unavailable' || 'deadline-exceeded' =>
        'Couldn\'t reach the server. Check your connection and try again.',
      'not-found' => 'That item no longer exists.',
      'already-exists' => 'That already exists.',
      'failed-precondition' =>
        'This needs setting up first. If it keeps happening, the Firestore index may still be building.',
      'unauthenticated' => 'Your session ended. Sign in again.',
      'resource-exhausted' => 'Too many requests. Wait a minute and try again.',
      _ => 'Something went wrong. Try again.',
    };
