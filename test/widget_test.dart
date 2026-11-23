import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/app.dart';
import 'package:grahavani/data/db/local_store.dart';
import 'package:grahavani/data/geo/timezone_service.dart';
import 'package:grahavani/data/models/birth_profile.dart';
import 'package:grahavani/data/providers.dart';
import 'package:hive_ce/hive_ce.dart';

void main() {
  late Directory dir;
  late LocalStore store;

  setUp(() async {
    TimezoneService.ensureInitialized();
    dir = await Directory.systemTemp.createTemp('grahavani_test');
    store = await LocalStore.openAt(dir.path);
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  Widget app() => ProviderScope(
        overrides: [localStoreProvider.overrideWithValue(store)],
        child: const GrahavaniApp(),
      );

  testWidgets('first launch shows onboarding, then birth details form', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('Your Vedic Kundli'), findsOneWidget);

    await tester.runAsync(() => tester.tap(find.text('Skip')));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('Birth details'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Create Kundli'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Create Kundli'), findsOneWidget);
  });

  testWidgets('home shows the active saved profile', (tester) async {
    await tester.runAsync(() async {
      await store.setSetting(SettingKeys.onboardingDone, true);
      await store.saveProfile(BirthProfile(
        id: 'p1',
        name: 'Asha Roy',
        gender: Gender.female,
        birth: const CivilDateTime(1990, 5, 12, 14, 30),
        timeUnknown: false,
        place: const BirthPlace(
            name: 'Kolkata, West Bengal, India',
            latitude: 22.5626,
            longitude: 88.363,
            timezoneId: 'Asia/Kolkata'),
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ));
    });

    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('Namaste, Asha'), findsOneWidget);
    expect(find.text('Kolkata, West Bengal, India'), findsOneWidget);
    expect(find.textContaining('UTC+05:30'), findsOneWidget);
    expect(find.text('12 May 1990, 02:30 PM'), findsOneWidget);
  });

  testWidgets('form shows validation errors when empty', (tester) async {
    await tester.runAsync(() => store.setSetting(SettingKeys.onboardingDone, true));
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add birth details'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Create Kundli'));
    await tester.tap(find.text('Create Kundli'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter a name'), findsOneWidget);
    expect(find.text('  Please choose the date of birth'), findsOneWidget);
    expect(find.text('  Please choose the place of birth'), findsOneWidget);
  });
}
