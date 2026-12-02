import 'package:firebase_auth/firebase_auth.dart';

String authErrorMessage(Object error) {
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'email-already-in-use' => 'An account already exists for that email.',
      'invalid-email' => 'Enter a valid email address.',
      'weak-password' => 'Choose a stronger password.',
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' => 'The email or password is incorrect.',
      'too-many-requests' => 'Too many attempts. Please wait and try again.',
      'network-request-failed' =>
        'Check your internet connection and try again.',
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
