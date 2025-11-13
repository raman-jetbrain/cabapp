import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';

Future<User?> signInWithGoogle(dynamic googleSignIn) async {
  try {
    if (kIsWeb) {
      final provider = GoogleAuthProvider();
      provider.setCustomParameters({'prompt': 'select_account'});
      final cred = await FirebaseAuth.instance.signInWithPopup(provider);
      return cred.user;
    }
    final account = await googleSignIn.signIn();
    if (account == null) return null; // user cancelled

    final auth = await account.authentication;

    if (auth.idToken == null) {
      throw FirebaseAuthException(
        code: 'no-id-token',
        message:
            'Google idToken is null. Usually caused by missing SHA-1/SHA-256 in Firebase or stale google-services.json.',
      );
    }

    final credential = GoogleAuthProvider.credential(
      idToken: auth.idToken,
      accessToken: auth.accessToken, // may be null on some platforms; idToken is the key one
    );

    final userCred = await FirebaseAuth.instance.signInWithCredential(credential);
    return userCred.user;
  } on FirebaseAuthException catch (e, st) {
    debugPrint('FirebaseAuthException [${e.code}] ${e.message}\n$st');
    rethrow;
  } catch (e, st) {
    debugPrint('Google sign-in error: $e\n$st');
    rethrow;
  }
}
