import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/auth/auth_service.dart';
import 'db/local_store.dart';
import 'providers.dart';

/// Overridden in main() with the Firebase service, or the unavailable one
/// when Firebase is not configured (guest mode only).
final authServiceProvider = Provider<AuthService>((ref) => const UnavailableAuthService());

/// The signed-in person, or null for a guest.
final authUserProvider = StreamProvider<AppUser?>((ref) async* {
  final auth = ref.watch(authServiceProvider);
  yield auth.currentUser;
  yield* auth.userChanges;
});

/// What the sign-in and account screens show while something is happening.
class AuthUiState {
  const AuthUiState({this.busy = false, this.error});

  final bool busy;

  /// A friendly message for the last failure; null when none (a dismissed
  /// Google dialog is not a failure).
  final String? error;
}

class AuthController extends Notifier<AuthUiState> {
  AuthService get _auth => ref.read(authServiceProvider);

  @override
  AuthUiState build() => const AuthUiState();

  /// True when the person is now signed in.
  Future<bool> signInWithGoogle() async {
    if (state.busy) return false;
    state = const AuthUiState(busy: true);
    try {
      await _auth.signInWithGoogle();
      state = const AuthUiState();
      return true;
    } on AuthException catch (e) {
      state = AuthUiState(error: e.isCancellation ? null : e.userMessage);
    } catch (_) {
      state = AuthUiState(
          error: const AuthException(AuthErrorKind.unknown).userMessage);
    }
    return false;
  }

  /// True when the person is now signed out.
  Future<bool> signOut() => _run(_auth.signOut);

  /// Deletes the account; data on this phone stays. True on success.
  Future<bool> deleteAccount() => _run(_auth.deleteAccount);

  Future<bool> _run(Future<void> Function() action) async {
    if (state.busy) return false;
    state = const AuthUiState(busy: true);
    try {
      await action();
      state = const AuthUiState();
      return true;
    } on AuthException catch (e) {
      state = AuthUiState(error: e.isCancellation ? null : e.userMessage);
    } catch (_) {
      state = AuthUiState(
          error: const AuthException(AuthErrorKind.unknown).userMessage);
    }
    return false;
  }

  void clearError() => state = const AuthUiState();
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthUiState>(AuthController.new);

/// Whether the guest dismissed the "Sign in" card on Home (kept on the phone).
class SignInPromptDismissed extends Notifier<bool> {
  @override
  bool build() =>
      ref.watch(localStoreProvider).getSetting<bool>(SettingKeys.signInPromptDismissed) ?? false;

  Future<void> dismiss() async {
    state = true;
    await ref.read(localStoreProvider).setSetting(SettingKeys.signInPromptDismissed, true);
  }
}

final signInPromptDismissedProvider =
    NotifierProvider<SignInPromptDismissed, bool>(SignInPromptDismissed.new);
