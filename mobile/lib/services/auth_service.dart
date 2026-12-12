import 'package:firebase_auth/firebase_auth.dart';

import '../core/errors/app_exception.dart';

class AuthService {
  AuthService(this._auth);
  final FirebaseAuth _auth;

  Stream<User?> authStateChanges() => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  Future<String?> idToken() async => _auth.currentUser?.getIdToken();

  Future<User> signIn(String email, String password) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
      return cred.user!;
    } on FirebaseAuthException catch (e) {
      throw AppException(_message(e), code: e.code, cause: e);
    }
  }

  Future<User> register(String email, String password) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
      return cred.user!;
    } on FirebaseAuthException catch (e) {
      throw AppException(_message(e), code: e.code, cause: e);
    }
  }

  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw AppException(_message(e), code: e.code, cause: e);
    }
  }

  Future<void> signOut() => _auth.signOut();

  /// Requires a recent login. Firestore data must be deleted first (see FirebaseService).
  Future<void> deleteAccount() async {
    try {
      await _auth.currentUser?.delete();
    } on FirebaseAuthException catch (e) {
      throw AppException(_message(e), code: e.code, cause: e);
    }
  }

  static String _message(FirebaseAuthException e) => switch (e.code) {
        'invalid-email' => 'That email address does not look right.',
        'user-disabled' => 'This account has been disabled.',
        'user-not-found' || 'wrong-password' || 'invalid-credential' => 'Email or password is incorrect.',
        'email-already-in-use' => 'An account already exists for this email. Try signing in.',
        'weak-password' => 'Please choose a stronger password (at least 6 characters).',
        'network-request-failed' => 'No internet connection. Please try again.',
        'too-many-requests' => 'Too many attempts. Please wait a moment and try again.',
        'requires-recent-login' => 'For your security, please sign out, sign in again, then retry.',
        _ => e.message ?? 'Something went wrong. Please try again.',
      };
}
