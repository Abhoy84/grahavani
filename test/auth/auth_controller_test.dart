import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/data/auth_providers.dart';
import 'package:grahavani/data/db/local_store.dart';
import 'package:grahavani/data/providers.dart';
import 'package:grahavani/services/auth/auth_service.dart';
import 'package:hive_ce/hive_ce.dart';

import '../support/fake_auth.dart';

void main() {
  late Directory dir;
  late LocalStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('grahavani_auth');
    store = await LocalStore.openAt(dir.path);
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  ProviderContainer container(AuthService auth) {
    final c = ProviderContainer(overrides: [
      localStoreProvider.overrideWithValue(store),
      authServiceProvider.overrideWithValue(auth),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  group('signing in', () {
    test('Google sign-in succeeds and the user appears', () async {
      final auth = FakeAuthService();
      final c = container(auth);
      final users = <AppUser?>[];
      c.listen(authUserProvider, (_, v) => users.add(v.value), fireImmediately: true);
      await Future<void>.delayed(Duration.zero);

      final ok = await c.read(authControllerProvider.notifier).signInWithGoogle();
      await Future<void>.delayed(Duration.zero);

      expect(ok, isTrue);
      expect(c.read(authControllerProvider).busy, isFalse);
      expect(c.read(authControllerProvider).error, isNull);
      expect(users.last?.email, 'asha@example.com');
    });

    test('closing the Google dialog is not an error', () async {
      final auth = FakeAuthService()..failNext = const AuthException(AuthErrorKind.cancelled);
      final c = container(auth);
      final ok = await c.read(authControllerProvider.notifier).signInWithGoogle();
      expect(ok, isFalse);
      expect(c.read(authControllerProvider).error, isNull);
      expect(c.read(authControllerProvider).busy, isFalse);
    });

    test('a network failure shows a friendly message', () async {
      final auth = FakeAuthService()..failNext = const AuthException(AuthErrorKind.network, 'socket');
      final c = container(auth);
      expect(await c.read(authControllerProvider.notifier).signInWithGoogle(), isFalse);
      expect(c.read(authControllerProvider).error, contains('internet connection'));
      // Technical detail is never shown.
      expect(c.read(authControllerProvider).error, isNot(contains('socket')));
    });

    test('an unexpected exception becomes the general message', () async {
      final auth = FakeAuthService()..failNext = StateError('boom');
      final c = container(auth);
      expect(await c.read(authControllerProvider.notifier).signInWithGoogle(), isFalse);
      expect(c.read(authControllerProvider).error, 'Something went wrong. Please try again.');
    });

    test('a second tap while busy is ignored', () async {
      final auth = FakeAuthService()..gate = Completer<void>();
      final c = container(auth);
      final n = c.read(authControllerProvider.notifier);
      final first = n.signInWithGoogle();
      expect(c.read(authControllerProvider).busy, isTrue);
      expect(await n.signInWithGoogle(), isFalse);
      auth.gate!.complete();
      expect(await first, isTrue);
      expect(auth.signIns, 1);
    });

    test('an unavailable service explains that sign-in is not available', () async {
      final c = container(const UnavailableAuthService('no firebase'));
      expect(await c.read(authControllerProvider.notifier).signInWithGoogle(), isFalse);
      expect(c.read(authControllerProvider).error, contains('not available'));
      c.read(authControllerProvider.notifier).clearError();
      expect(c.read(authControllerProvider).error, isNull);
    });
  });

  group('signing out and deleting', () {
    test('sign out clears the user', () async {
      final auth = FakeAuthService(user: const AppUser(uid: 'u1', name: 'Asha'));
      final c = container(auth);
      expect(await c.read(authControllerProvider.notifier).signOut(), isTrue);
      expect(auth.currentUser, isNull);
      expect(auth.signOuts, 1);
    });

    test('delete account succeeds', () async {
      final auth = FakeAuthService(user: const AppUser(uid: 'u1', name: 'Asha'));
      final c = container(auth);
      expect(await c.read(authControllerProvider.notifier).deleteAccount(), isTrue);
      expect(auth.currentUser, isNull);
      expect(auth.deletes, 1);
    });

    test('a failed delete keeps the account and shows an error', () async {
      final auth = FakeAuthService(user: const AppUser(uid: 'u1', name: 'Asha'))
        ..failNext = const AuthException(AuthErrorKind.network);
      final c = container(auth);
      expect(await c.read(authControllerProvider.notifier).deleteAccount(), isFalse);
      expect(auth.currentUser, isNotNull);
      expect(c.read(authControllerProvider).error, contains('internet connection'));
    });
  });

  group('the user model', () {
    test('displayName falls back from name to email to a generic label', () {
      expect(const AppUser(uid: 'a', name: ' Asha Roy ', email: 'x@y.z').displayName, 'Asha Roy');
      expect(const AppUser(uid: 'a', email: 'asha.roy@example.com').displayName, 'asha.roy');
      expect(const AppUser(uid: 'a', name: '  ').displayName, 'Your account');
    });

    test('users with the same fields are equal', () {
      expect(const AppUser(uid: 'a', name: 'n', email: 'e'), const AppUser(uid: 'a', name: 'n', email: 'e'));
      expect(const AppUser(uid: 'a'), isNot(const AppUser(uid: 'b')));
    });

    test('every error kind has a plain-language message', () {
      for (final k in AuthErrorKind.values) {
        expect(AuthException(k).userMessage, isNotEmpty);
      }
    });
  });

  test('the Home prompt stays dismissed after a restart', () async {
    final c1 = container(FakeAuthService());
    expect(c1.read(signInPromptDismissedProvider), isFalse);
    await c1.read(signInPromptDismissedProvider.notifier).dismiss();
    expect(c1.read(signInPromptDismissedProvider), isTrue);

    final c2 = container(FakeAuthService());
    expect(c2.read(signInPromptDismissedProvider), isTrue);
  });
}
