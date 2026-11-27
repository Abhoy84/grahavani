import 'dart:async';

import 'package:grahavani/services/auth/auth_service.dart';

/// Test double for [AuthService]: no Firebase, no Google.
class FakeAuthService implements AuthService {
  FakeAuthService({this.available = true, AppUser? user}) : _user = user;

  final bool available;
  AppUser? _user;
  final _changes = StreamController<AppUser?>.broadcast();

  /// Who signs in when [signInWithGoogle] succeeds.
  AppUser signInResult = const AppUser(uid: 'u1', name: 'Asha Roy', email: 'asha@example.com');

  /// If set, the next sign-in / sign-out / delete throws it (then it clears).
  Object? failNext;

  /// If set, calls wait for it to complete (to observe the busy state).
  Completer<void>? gate;

  int signIns = 0, signOuts = 0, deletes = 0;

  @override
  bool get isAvailable => available;

  @override
  AppUser? get currentUser => _user;

  @override
  Stream<AppUser?> get userChanges => _changes.stream;

  Future<void> _enter() async {
    if (gate != null) await gate!.future;
    final f = failNext;
    if (f != null) {
      failNext = null;
      throw f;
    }
  }

  @override
  Future<AppUser> signInWithGoogle() async {
    signIns++;
    await _enter();
    _user = signInResult;
    _changes.add(_user);
    return _user!;
  }

  @override
  Future<void> signOut() async {
    signOuts++;
    await _enter();
    _user = null;
    _changes.add(null);
  }

  @override
  Future<void> deleteAccount() async {
    deletes++;
    await _enter();
    _user = null;
    _changes.add(null);
  }

  void dispose() => _changes.close();
}
