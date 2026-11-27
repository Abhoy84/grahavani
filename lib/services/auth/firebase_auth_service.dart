import 'dart:async';
import 'dart:io' show SocketException;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../firebase_bootstrap.dart';
import 'auth_service.dart';

/// Firebase Authentication with Google Sign-In.
///
/// On Android the Google client ID comes from google-services.json (it must
/// contain a web client, which Firebase adds once the Google provider is
/// enabled). Delete-account re-signs in with Google if Firebase asks for a
/// recent login.
class FirebaseAuthService implements AuthService {
  FirebaseAuthService._(this._auth);

  final FirebaseAuth _auth;

  /// Returns an [UnavailableAuthService] if Firebase or Google Sign-In cannot
  /// start, so the app simply stays in guest mode.
  static Future<AuthService> initialize() async {
    final problem = await FirebaseBootstrap.ensureInitialized();
    if (problem != null) return UnavailableAuthService(problem);
    try {
      await GoogleSignIn.instance.initialize();
      return FirebaseAuthService._(FirebaseAuth.instance);
    } catch (e) {
      debugPrint('Google Sign-In could not start: $e');
      return UnavailableAuthService('Google Sign-In could not start: $e');
    }
  }

  static AppUser? _map(User? u) =>
      u == null ? null : AppUser(uid: u.uid, name: u.displayName, email: u.email);

  @override
  bool get isAvailable => true;

  @override
  AppUser? get currentUser => _map(_auth.currentUser);

  @override
  Stream<AppUser?> get userChanges => _auth.userChanges().map(_map);

  Future<OAuthCredential> _googleCredential() async {
    final account = await GoogleSignIn.instance.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw const AuthException(AuthErrorKind.unknown, 'Google returned no ID token');
    }
    return GoogleAuthProvider.credential(idToken: idToken);
  }

  @override
  Future<AppUser> signInWithGoogle() => _guard(() async {
        final result = await _auth.signInWithCredential(await _googleCredential());
        return _map(result.user)!;
      });

  @override
  Future<void> signOut() => _guard(() async {
        await _auth.signOut();
        await GoogleSignIn.instance.signOut();
      });

  @override
  Future<void> deleteAccount() => _guard(() async {
        final user = _auth.currentUser;
        if (user == null) return;
        try {
          await user.delete();
        } on FirebaseAuthException catch (e) {
          if (e.code != 'requires-recent-login') rethrow;
          // Firebase wants a fresh sign-in before such a sensitive action.
          await user.reauthenticateWithCredential(await _googleCredential());
          await user.delete();
        }
        await GoogleSignIn.instance.signOut();
      });

  /// Turns every plugin error into an [AuthException].
  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AuthException {
      rethrow;
    } on GoogleSignInException catch (e) {
      throw AuthException(switch (e.code) {
        GoogleSignInExceptionCode.canceled ||
        GoogleSignInExceptionCode.interrupted =>
          AuthErrorKind.cancelled,
        GoogleSignInExceptionCode.clientConfigurationError ||
        GoogleSignInExceptionCode.providerConfigurationError =>
          AuthErrorKind.notConfigured,
        _ => AuthErrorKind.unknown,
      }, e.description);
    } on FirebaseAuthException catch (e) {
      throw AuthException(
        e.code == 'network-request-failed' ? AuthErrorKind.network : AuthErrorKind.unknown,
        '${e.code}: ${e.message}',
      );
    } on SocketException catch (e) {
      throw AuthException(AuthErrorKind.network, e.message);
    } on TimeoutException catch (e) {
      throw AuthException(AuthErrorKind.network, e.message);
    } catch (e) {
      throw AuthException(AuthErrorKind.unknown, '$e');
    }
  }
}
