import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/app.dart';
import 'package:grahavani/astro/ephemeris/ephemeris.dart';
import 'package:grahavani/core/router/app_router.dart';
import 'package:grahavani/data/auth_providers.dart';
import 'package:grahavani/data/db/local_store.dart';
import 'package:grahavani/data/geo/timezone_service.dart';
import 'package:grahavani/data/kundli_providers.dart';
import 'package:grahavani/data/providers.dart';
import 'package:grahavani/features/account/sign_in_prompt.dart';
import 'package:grahavani/services/auth/auth_service.dart';
import 'package:hive_ce/hive_ce.dart';

import '../support/fake_auth.dart';
import '../support/test_profile.dart';

void main() {
  late Directory dir;
  late LocalStore store;
  late Ephemeris eph;
  late FakeAuthService auth;

  setUpAll(() {
    TimezoneService.ensureInitialized();
    eph = Ephemeris.fromBytes(File('assets/data/ephemeris.bin').readAsBytesSync());
  });

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('grahavani_auth_ui');
    store = await LocalStore.openAt(dir.path);
    await store.setSetting(SettingKeys.onboardingDone, true);
    auth = FakeAuthService();
  });

  tearDown(() async {
    auth.dispose();
    await Hive.close();
    await dir.delete(recursive: true);
  });

  Future<void> openApp(WidgetTester tester, {bool withProfile = false, List<Override> extra = const []}) async {
    if (withProfile) {
      await tester.runAsync(() => store.saveProfile(testProfile()));
    }
    await tester.binding.setSurfaceSize(const Size(420, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        authServiceProvider.overrideWithValue(auth),
        ephemerisProvider.overrideWith((ref) async => eph),
        ...extra,
      ],
      child: const GrahavaniApp(),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> openMore(WidgetTester tester) async {
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
  }

  /// Pushes a route without a visible link to it (e.g. sign-in when the More
  /// tile does not offer it).
  Future<void> pushRoute(WidgetTester tester, String route) async {
    final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    container.read(routerProvider).push(route);
    await tester.pumpAndSettle();
  }

  group('More tab account tile', () {
    testWidgets('guest with sign-in available: "Sign in" tile', (tester) async {
      await openApp(tester);
      await openMore(tester);
      expect(find.text('Sign in'), findsOneWidget);
      expect(find.textContaining('Cloud backup is coming soon'), findsOneWidget);
    });

    testWidgets('sign-in unavailable: tile says guest and does not link anywhere', (tester) async {
      auth.dispose();
      auth = FakeAuthService(available: false);
      await openApp(tester);
      await openMore(tester);
      expect(find.text('Guest'), findsOneWidget);
      expect(find.textContaining('not available in this version yet'), findsOneWidget);
      expect(find.text('Sign in'), findsNothing);
    });

    testWidgets('signed in: tile shows name and email', (tester) async {
      auth.dispose();
      auth = FakeAuthService(user: const AppUser(uid: 'u9', name: 'Ravi Das', email: 'ravi@example.com'));
      await openApp(tester);
      await openMore(tester);
      expect(find.text('Ravi Das'), findsOneWidget);
      expect(find.text('ravi@example.com'), findsOneWidget);
      expect(find.text('Sign in'), findsNothing);
    });
  });

  group('sign-in screen', () {
    testWidgets('explains that no account is needed and offers guest', (tester) async {
      await openApp(tester);
      await openMore(tester);
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();

      expect(find.text('Create your Grahavani account'), findsOneWidget);
      expect(find.textContaining('No account is needed'), findsOneWidget);
      expect(find.textContaining('does not upload your Kundlis'), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);

      await tester.tap(find.text('Continue as guest'));
      await tester.pumpAndSettle();
      expect(find.text('Create your Grahavani account'), findsNothing);
      expect(find.text('Sign in'), findsOneWidget); // back on More, still a guest
      expect(auth.signIns, 0);
    });

    testWidgets('Google sign-in returns to More showing the account', (tester) async {
      await openApp(tester);
      await openMore(tester);
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();

      expect(auth.signIns, 1);
      expect(find.text('Create your Grahavani account'), findsNothing);
      expect(find.text('Asha Roy'), findsOneWidget);
      expect(find.text('asha@example.com'), findsOneWidget);
    });

    testWidgets('closing the Google dialog stays here without an error', (tester) async {
      auth.failNext = const AuthException(AuthErrorKind.cancelled);
      await openApp(tester);
      await openMore(tester);
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();

      expect(find.text('Create your Grahavani account'), findsOneWidget);
      expect(find.textContaining('went wrong'), findsNothing);
      expect(find.textContaining('internet connection'), findsNothing);
    });

    testWidgets('a network error is shown and the screen stays open', (tester) async {
      auth.failNext = const AuthException(AuthErrorKind.network);
      await openApp(tester);
      await openMore(tester);
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();

      expect(find.text('Create your Grahavani account'), findsOneWidget);
      expect(find.textContaining('internet connection'), findsOneWidget);
    });

    testWidgets('when sign-in is unavailable the button is disabled and says why', (tester) async {
      auth.dispose();
      auth = FakeAuthService(available: false);
      await openApp(tester);
      await pushRoute(tester, Routes.signIn);

      expect(find.textContaining('not available in this version of the app yet'), findsOneWidget);
      final button = tester.widget<FilledButton>(find.ancestor(
        of: find.text('Continue with Google'),
        matching: find.byType(FilledButton),
      ));
      expect(button.onPressed, isNull);
      expect(find.text('Continue as guest'), findsOneWidget);
    });
  });

  group('account screen', () {
    Future<void> openAccount(WidgetTester tester) async {
      auth.dispose();
      auth = FakeAuthService(user: const AppUser(uid: 'u1', name: 'Asha Roy', email: 'asha@example.com'));
      await openApp(tester);
      await openMore(tester);
      await tester.tap(find.text('Asha Roy'));
      await tester.pumpAndSettle();
    }

    testWidgets('shows the account and what is stored where', (tester) async {
      await openAccount(tester);
      expect(find.text('Account'), findsWidgets);
      expect(find.text('Asha Roy'), findsOneWidget);
      expect(find.text('asha@example.com'), findsOneWidget);
      expect(find.text('Signed in with Google'), findsOneWidget);
      expect(find.textContaining('stored on this phone'), findsOneWidget);
    });

    testWidgets('sign out returns to More as a guest', (tester) async {
      await openAccount(tester);
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();
      expect(auth.signOuts, 1);
      expect(find.text('Sign in'), findsOneWidget);
      expect(find.text('Asha Roy'), findsNothing);
    });

    testWidgets('delete account asks first; Cancel changes nothing', (tester) async {
      await openAccount(tester);
      await tester.tap(find.text('Delete account'));
      await tester.pumpAndSettle();
      expect(find.text('Delete your account?'), findsOneWidget);
      expect(find.textContaining('stay here'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(auth.deletes, 0);
      expect(find.text('Signed in with Google'), findsOneWidget);
    });

    testWidgets('confirming deletes the account and says so', (tester) async {
      await openAccount(tester);
      await tester.tap(find.text('Delete account'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Delete account').last);
      await tester.pumpAndSettle();

      expect(auth.deletes, 1);
      expect(find.text('Your account was deleted.'), findsOneWidget);
      expect(find.text('Sign in'), findsOneWidget);
    });

    testWidgets('a failed deletion shows an error and keeps the account', (tester) async {
      await openAccount(tester);
      auth.failNext = const AuthException(AuthErrorKind.network);
      await tester.tap(find.text('Delete account'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Delete account').last);
      await tester.pumpAndSettle();

      expect(find.textContaining('internet connection'), findsOneWidget);
      expect(find.text('Signed in with Google'), findsOneWidget);
    });
  });

  group('Home sign-in card', () {
    testWidgets('shown to guests, opens sign-in, and can be dismissed for good', (tester) async {
      await openApp(tester, withProfile: true);
      expect(find.byType(SignInPromptCard), findsOneWidget);
      expect(find.text('Create your account'), findsOneWidget);

      await tester.tap(find.text('Create your account'));
      await tester.pumpAndSettle();
      expect(find.text('Create your Grahavani account'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      // Disk writes only finish on the real event loop.
      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('Not now'));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
      expect(find.text('Create your account'), findsNothing);
      expect(store.getSetting<bool>(SettingKeys.signInPromptDismissed), isTrue);
    });

    testWidgets('hidden for signed-in users', (tester) async {
      auth.dispose();
      auth = FakeAuthService(user: const AppUser(uid: 'u1', name: 'Asha Roy'));
      await openApp(tester, withProfile: true);
      expect(find.text('Create your account'), findsNothing);
    });

    testWidgets('hidden when sign-in is unavailable', (tester) async {
      auth.dispose();
      auth = FakeAuthService(available: false);
      await openApp(tester, withProfile: true);
      expect(find.text('Create your account'), findsNothing);
    });
  });
}
