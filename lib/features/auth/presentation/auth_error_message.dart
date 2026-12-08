import 'package:firebase_auth/firebase_auth.dart';

String authErrorMessage(Object error) {
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'email-already-in-use' => 'An account already exists for that email.',
      'invalid-email' => 'A valid email address is required.',
      'weak-password' => 'The password does not meet security requirements.',
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' => 'The email or password is incorrect.',
      'too-many-requests' => 'Authentication rate limit reached. Retry later.',
      'network-request-failed' => 'Network connection unavailable.',
      'operation-not-allowed' =>
        'Email/password sign-in is not enabled for this Firebase project.',
      _ => error.message ?? 'Authentication failed (${error.code}).',
    };
  }
  if (error is FirebaseException) {
    return error.message ?? 'Firebase request failed (${error.code}).';
  }
  if (error is StateError) {
    return error.message;
  }
  return 'An unexpected error occurred: $error';
}
