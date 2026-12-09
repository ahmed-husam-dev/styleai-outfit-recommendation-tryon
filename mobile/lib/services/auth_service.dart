/// StyleAI — Firebase Authentication Service
///
/// Handles sign-up, sign-in, sign-out, and auth state streaming.
library;

import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Stream of auth state changes — use this in main.dart to decide
  /// whether to show login or home screen.
  static Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Currently signed-in Firebase user (null if not logged in).
  static User? get currentUser => _auth.currentUser;

  /// Currently signed-in user's UID (null if not logged in).
  static String? get currentUserId => _auth.currentUser?.uid;

  // ─────────────────────────────────────────────
  // SIGN UP
  // ─────────────────────────────────────────────

  /// Create a new account with email and password.
  /// Returns the Firebase [User] on success.
  /// Throws [AuthException] with a human-readable message on failure.
  static Future<User> signUp({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return credential.user!;
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapFirebaseError(e.code));
    }
  }

  // ─────────────────────────────────────────────
  // SIGN IN
  // ─────────────────────────────────────────────

  /// Sign in with email and password.
  /// Returns the Firebase [User] on success.
  /// Throws [AuthException] with a human-readable message on failure.
  static Future<User> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return credential.user!;
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapFirebaseError(e.code));
    } catch (e) {
      // Firebase SDK v5+ can wrap some auth errors in non-FirebaseAuthException
      // types (e.g. FirebaseException, PlatformException). Treat them all as
      // auth failures rather than letting them surface as generic crashes.
      final msg = e.toString().toLowerCase();
      if (msg.contains('invalid') || msg.contains('password') ||
          msg.contains('credential') || msg.contains('user')) {
        throw AuthException('Incorrect email or password.');
      }
      if (msg.contains('network') || msg.contains('timeout')) {
        throw AuthException('No internet connection. Please check your network.');
      }
      throw AuthException('Sign in failed. Please try again.');
    }
  }

  // ─────────────────────────────────────────────
  // SIGN OUT
  // ─────────────────────────────────────────────

  /// Sign out the current user from Firebase.
  static Future<void> signOut() async {
    await _auth.signOut();
  }

  // ─────────────────────────────────────────────
  // PASSWORD RESET
  // ─────────────────────────────────────────────

  /// Send a password reset email.
  ///
  /// Firebase Auth (mobile SDK) throws [FirebaseAuthException] with code
  /// 'user-not-found' when the email is not registered, and
  /// 'invalid-email' for a malformed address.  Both are mapped to
  /// human-readable messages by [_mapFirebaseError].
  ///
  /// Note: fetchSignInMethodsForEmail was deprecated in Firebase Auth v5
  /// and always returns [] on newer builds, so we rely on the error thrown
  /// by sendPasswordResetEmail itself for validation.
  static Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapFirebaseError(e.code));
    } catch (e) {
      throw AuthException('Could not send reset email. Please try again.');
    }
  }

  // ─────────────────────────────────────────────
  // HELPERS
  // ─────────────────────────────────────────────

  /// Maps Firebase error codes to user-friendly messages.
  static String _mapFirebaseError(String code) {
    switch (code) {
      case 'email-already-in-use':
        return 'This email is already registered. Please sign in.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'weak-password':
        return 'Password must be at least 6 characters.';
      case 'user-not-found':
      case 'email-not-found':
        return 'No account found with this email address.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'network-request-failed':
        return 'No internet connection. Please check your network.';
      default:
        return 'Authentication failed. Please try again.';
    }
  }
}

// ─────────────────────────────────────────────
// EXCEPTION
// ─────────────────────────────────────────────

class AuthException implements Exception {
  final String message;
  AuthException(this.message);

  @override
  String toString() => message;
}
