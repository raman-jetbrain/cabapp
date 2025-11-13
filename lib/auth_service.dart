import 'package:flutter/foundation.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Get current user
  User? get currentUser => _auth.currentUser;

  // Stream of authentication state changes
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Sign up (email/password)
  Future<User?> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      return userCredential.user;
    } on FirebaseAuthException catch (e) {
      print('Signup error: ${e.code} — ${e.message}');
      rethrow;
    }
  }

  // Sign in (email/password)
  Future<User?> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return userCredential.user;
    } on FirebaseAuthException catch (e) {
      print('Login error: ${e.code} — ${e.message}');
      rethrow;
    }
  }

  // Google sign-in
  Future<User?> signInWithGoogle() async {
    try {
      if (kIsWeb) {
        final provider = GoogleAuthProvider();
        final userCred = await _auth.signInWithPopup(provider);
        return userCred.user;
      } 
    } on FirebaseAuthException catch (e) {
      print('Google sign-in error: ${e.code} — ${e.message}');
      rethrow;
    }
    return null;
  }

  // Facebook sign-in
  Future<User?> signInWithFacebook() async {
    try {
      final result = await FacebookAuth.instance.login(); // request default permissions
      if (result.status == LoginStatus.success) {
        final credential = FacebookAuthProvider.credential(
          result.accessToken!.tokenString,
        );
        final userCred = await _auth.signInWithCredential(credential);
        return userCred.user;
      }
      if (result.status == LoginStatus.cancelled) return null;
      throw FirebaseAuthException(
        code: 'facebook-login-failed',
        message: result.message,
      );
    } on FirebaseAuthException catch (e) {
      print('Facebook sign-in error: ${e.code} — ${e.message}');
      rethrow;
    }
  }

  // Sign out (also sign out providers if any)
  Future<void> signOut() async {
    try {
      await _auth.signOut();
      try {
        await FacebookAuth.instance.logOut();
      } catch (_) {}
    } catch (e) {
      print('Signout error: $e');
    }
  }

  // Reset password
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } catch (e) {
      print('Password reset error: $e');
    }
  }

  // Delete current user
  Future<void> deleteAccount() async {
    try {
      await _auth.currentUser?.delete();
    } catch (e) {
      print('Delete account error: $e');
    }
  }
}