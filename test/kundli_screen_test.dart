import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/app.dart';
import 'package:grahavani/astro/constants.dart';
import 'package:grahavani/astro/ephemeris/ephemeris.dart';
import 'package:grahavani/data/db/local_store.dart';
import 'package:grahavani/data/geo/timezone_service.dart';
import 'package:grahavani/data/kundli_providers.dart';
import 'package:grahavani/data/models/birth_profile.dart';
import 'package:grahavani/data/providers.dart';
import 'package:hive_ce/hive_ce.dart';

BirthProfile _profile({
  required CivilDateTime birth,
  bool timeUnknown = false,
}) =>
    BirthProfile(
      id: 'p1',
      name: 'Asha Roy',
      gender: Gender.female,
      birth: birth,
      timeUnknown: timeUnknown,
      place: const BirthPlace(
          name: 'Kolkata, West Bengal, India',
          latitude: 22.5726,
          longitude: 88.3639,
          timezoneId: 'Asia/Kolkata'),
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );

void main() {
  late Directory dir;
  late LocalStore store;
  late Ephemeris eph;

  setUp(() async {
    TimezoneService.ensureInitialized();
    eph = Ephemeris.fromBytes(File('assets/data/ephemeris.bin').readAsBytesSync());
    dir = await Directory.systemTemp.createTemp('grahavani_kundli_test');
    store = await LocalStore.openAt(dir.path);
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  Future<void> openKundliTab(WidgetTester tester, BirthProfile p) async {
    await tester.runAsync(() async {
      await store.setSetting(SettingKeys.onboardingDone, true);
      await store.saveProfile(p);
    });
    await tester.binding.setSurfaceSize(const Size(420, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        ephemerisProvider.overrideWith((ref) async => eph),
      ],
      child: const GrahavaniApp(),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kundli').last);
    await tester.pumpAndSettle();
  }

  testWidgets('shows basics, planets and dasha matching the reference chart', (tester) async {
    await openKundliTab(tester, _profile(birth: const CivilDateTime(1990, 5, 12, 14, 30)));

    final ref = (jsonDecode(File('test/fixtures/reference.json').readAsStringSync())
            as Map<String, dynamic>)['charts']
        .firstWhere((c) => c['name'] == 'Kolkata 1990') as Map<String, dynamic>;
    final moon = ref['bodies']['moon'] as Map<String, dynamic>;

    expect(find.text('Basic details'), findsOneWidget);
    expect(find.text('Planet positions'), findsOneWidget);
    expect(find.text('Vimshottari Dasha'), findsOneWidget);
    expect(find.text('Lagna (Ascendant)'), findsOneWidget);
    expect(find.textContaining(Rashi.names[ref['ascSign'] as int]), findsWidgets);
    expect(find.text('${Rashi.names[moon['sign'] as int]} (${Rashi.vedicNames[moon['sign'] as int]})'),
        findsOneWidget);
    expect(find.text('${Nakshatra.names[moon['nakshatra'] as int]}, pada ${moon['pada']}'),
        findsOneWidget);
    for (final g in Graha.values) {
      expect(find.text(g.label), findsWidgets, reason: g.label);
    }
  });

  testWidgets('unknown birth time hides the lagna and explains why', (tester) async {
    await openKundliTab(
        tester, _profile(birth: const CivilDateTime(1990, 5, 12, 12), timeUnknown: true));

    expect(find.textContaining('Birth time is unknown'), findsOneWidget);
    expect(find.text('Lagna (Ascendant)'), findsNothing);
    expect(find.text('House'), findsNothing);
    expect(find.text('Rashi (Moon sign)'), findsOneWidget);
  });
}
