/// The signed-in person. Guests have no [AppUser].
class AppUser {
  const AppUser({required this.uid, this.name, this.email});

  final String uid;
  final String? name;
  final String? email;

  /// A friendly name for headings: the name, else the part of the email
  /// before the @, else "Your account".
  String get displayName {
    final n = name?.trim();
    if (n != null && n.isNotEmpty) return n;
    final e = email?.trim();
    if (e != null && e.contains('@')) return e.split('@').first;
    return 'Your account';
  }

  @override
  bool operator ==(Object other) =>
      other is AppUser && other.uid == uid && other.name == name && other.email == email;

  @override
  int get hashCode => Object.hash(uid, name, email);
}

enum AuthErrorKind { cancelled, network, notConfigured, unknown }

/// A sign-in, sign-out or deletion that did not work.
class AuthException implements Exception {
  const AuthException(this.kind, [this.detail]);

  final AuthErrorKind kind;

  /// Technical detail for logs; never shown to people.
  final String? detail;

  /// True when the person simply closed the Google dialog: not an error.
  bool get isCancellation => kind == AuthErrorKind.cancelled;

  String get userMessage => switch (kind) {
        AuthErrorKind.cancelled => 'Sign-in was cancelled.',
        AuthErrorKind.network =>
          'Could not reach Google. Please check your internet connection and try again.',
        AuthErrorKind.notConfigured =>
          'Sign-in is not available in this version of the app yet.',
        AuthErrorKind.unknown => 'Something went wrong. Please try again.',
      };

  @override
  String toString() => 'AuthException($kind${detail == null ? '' : ': $detail'})';
}

/// Accounts. The app uses Firebase Authentication with Google Sign-In; tests
/// use a fake. Guests never touch this: "guest" simply means signed out.
abstract class AuthService {
  /// False when Firebase is not set up in this build; the app then stays in
  /// guest mode and hides sign-in prompts.
  bool get isAvailable;

  AppUser? get currentUser;

  /// Emits whenever the signed-in person changes (null = signed out).
  Stream<AppUser?> get userChanges;

  /// Throws [AuthException]; [AuthException.isCancellation] when dismissed.
  Future<AppUser> signInWithGoogle();

  Future<void> signOut();

  /// Deletes the account itself. Data on this phone is not touched.
  Future<void> deleteAccount();
}

/// Used when Firebase is not configured.
class UnavailableAuthService implements AuthService {
  const UnavailableAuthService([this.reason]);

  /// Developer-facing reason, e.g. the Firebase start-up error.
  final String? reason;

  @override
  bool get isAvailable => false;

  @override
  AppUser? get currentUser => null;

  @override
  Stream<AppUser?> get userChanges => const Stream.empty();

  @override
  Future<AppUser> signInWithGoogle() =>
      Future.error(AuthException(AuthErrorKind.notConfigured, reason));

  @override
  Future<void> signOut() async {}

  @override
  Future<void> deleteAccount() =>
      Future.error(AuthException(AuthErrorKind.notConfigured, reason));
}
