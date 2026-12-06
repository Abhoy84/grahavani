import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/app.dart';
import 'package:grahavani/astro/constants.dart';
import 'package:grahavani/astro/panchang.dart';
import 'package:grahavani/astro/ephemeris/ephemeris.dart';
import 'package:grahavani/data/db/local_store.dart';
import 'package:grahavani/data/geo/timezone_service.dart';
import 'package:grahavani/data/kundli_providers.dart';
import 'package:grahavani/data/models/birth_profile.dart';
import 'package:grahavani/data/providers.dart';
import 'package:grahavani/widgets/charts/chart_view.dart';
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
        // Sade Sati depends on where Saturn is today: pin the date.
        doshaNowProvider.overrideWithValue(() => DateTime.utc(2026, 11, 27)),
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
    expect(find.text('Birth Panchang'), findsOneWidget);
    expect(find.text('Avakhada'), findsOneWidget);
    expect(find.text('Lagna (Ascendant)'), findsOneWidget);
    expect(find.textContaining(Rashi.names[ref['ascSign'] as int]), findsWidgets);
    expect(find.text('${Rashi.names[moon['sign'] as int]} (${Rashi.vedicNames[moon['sign'] as int]})'),
        findsOneWidget);
    // Shown in Basic details and again in the Panchang card.
    expect(find.text('${Nakshatra.names[moon['nakshatra'] as int]}, pada ${moon['pada']}'),
        findsNWidgets(2));

    final panchang = ref['panchang'] as Map<String, dynamic>;
    expect(find.text(Panchang.varaNames[panchang['vara'] as int], findRichText: true), findsNothing,
        reason: 'weekday is shown with its lord, e.g. "Saturday (Shani)"');
    expect(find.textContaining(Panchang.varaNames[panchang['vara'] as int]), findsOneWidget);
    expect(find.text(Panchang.yogaNames[panchang['yoga'] as int]), findsOneWidget);
    expect(find.text('Sunrise'), findsOneWidget);

    await tester.tap(find.text('Planets'));
    await tester.pumpAndSettle();
    expect(find.text('Planet positions'), findsOneWidget);
    for (final g in Graha.values) {
      expect(find.text(g.label), findsWidgets, reason: g.label);
    }

    await tester.tap(find.text('Dasha'));
    await tester.pumpAndSettle();
    expect(find.text('Vimshottari Dasha'), findsOneWidget);
    expect(find.text('Running now'), findsOneWidget);
  });

  testWidgets('charts tab switches chart kind and style', (tester) async {
    await openKundliTab(tester, _profile(birth: const CivilDateTime(1990, 5, 12, 14, 30)));
    await tester.tap(find.text('Charts'));
    await tester.pumpAndSettle();

    // All 16 divisional charts and the Moon chart.
    for (final code in [
      'D1', 'Moon', 'D2', 'D3', 'D4', 'D7', 'D9', 'D10', 'D12', //
      'D16', 'D20', 'D24', 'D27', 'D30', 'D40', 'D45', 'D60',
    ]) {
      expect(find.text(code), findsOneWidget, reason: code);
    }
    expect(find.text('Lagna (D1)'), findsOneWidget);
    expect(find.text('North Indian'), findsOneWidget);
    expect(find.byType(ChartView), findsOneWidget);
    expect(find.textContaining('Needs an exact birth time'), findsNothing);

    await tester.tap(find.text('D9'));
    await tester.pumpAndSettle();
    expect(find.text('Navamsa (D9)'), findsOneWidget);
    expect(find.text('Marriage and dharma'), findsOneWidget);
    expect(find.text('Degrees within each Navamsa sign.'), findsOneWidget);

    await tester.tap(find.text('D60'));
    await tester.pumpAndSettle();
    expect(find.text('Shashtiamsa (D60)'), findsOneWidget);
    expect(find.textContaining('changes about every 2 minutes'), findsOneWidget);

    // Saving the setting writes to disk, which needs the real event loop.
    await tester.runAsync(() => tester.tap(find.text('South Indian')));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    expect(store.getSetting<String>(SettingKeys.chartStyle), 'south');
    expect(tester.takeException(), isNull);
  });

  testWidgets('unknown birth time hides the lagna and explains why', (tester) async {
    await openKundliTab(
        tester, _profile(birth: const CivilDateTime(1990, 5, 12, 12), timeUnknown: true));

    expect(find.textContaining('Birth time is unknown'), findsOneWidget);
    expect(find.text('Lagna (Ascendant)'), findsNothing);
    expect(find.text('Rashi (Moon sign)'), findsOneWidget);

    await tester.tap(find.text('Planets'));
    await tester.pumpAndSettle();
    expect(find.text('House'), findsNothing);

    await tester.tap(find.text('Charts'));
    await tester.pumpAndSettle();
    expect(find.text('Moon chart'), findsOneWidget);
    expect(find.text('Lagna (D1)'), findsNothing);
    expect(find.text('D9'), findsNothing);
  });

  Finder tab(String label) =>
      find.descendant(of: find.byType(TabBar), matching: find.text(label));

  testWidgets('Basic tab shows a live dosha summary that opens the Doshas tab', (tester) async {
    await openKundliTab(tester, _profile(birth: const CivilDateTime(1990, 5, 12, 14, 30)));
    // Kolkata 12 May 1990: Manglik (from Moon and Venus) softened by Jupiter's aspect,
    // planets on both sides of the Rahu-Ketu axis, Saturn in Pisces (5th from a Scorpio Moon).
    expect(find.text('Present, reduced'), findsOneWidget);
    expect(find.text('Kaal Sarp'), findsOneWidget);
    expect(find.text('Not present'), findsOneWidget);
    expect(find.text('Not running'), findsOneWidget);

    await tester.ensureVisible(find.text('Present, reduced'));
    await tester.tap(find.text('Present, reduced'));
    await tester.pumpAndSettle();
    expect(find.text('Manglik dosha'), findsOneWidget);
  });

  testWidgets('Doshas tab shows the real Manglik, Kaal Sarp and Sade Sati of the chart', (tester) async {
    await openKundliTab(tester, _profile(birth: const CivilDateTime(1990, 5, 12, 14, 30)));
    await tester.tap(tab('Doshas'));
    await tester.pumpAndSettle();

    // Manglik
    expect(find.text('Manglik: low, reduced'), findsOneWidget);
    expect(find.text('6th house: not Manglik'), findsOneWidget);
    expect(find.text('4th house: Manglik'), findsOneWidget);
    expect(find.text('12th house: Manglik'), findsOneWidget);
    expect(find.text('Jupiter looks at Mars'), findsOneWidget);
    // Kaal Sarp
    expect(find.text('No Kaal Sarp dosha'), findsOneWidget);
    // Sade Sati: Scorpio Moon, Saturn in Pisces and retrograde on 27 Nov 2026
    expect(find.text('Sade Sati is not running'), findsOneWidget);
    expect(find.text('Pisces (retrograde)'), findsOneWidget);
    expect(find.text('Your next Sade Sati'), findsOneWidget);
    expect(find.text('Rising: Saturn in Libra'), findsOneWidget);
    expect(find.textContaining('Jan 2041'), findsOneWidget);
  });

  testWidgets('unknown birth time: the Doshas tab explains what it cannot do', (tester) async {
    await openKundliTab(
        tester, _profile(birth: const CivilDateTime(1990, 5, 12, 12), timeUnknown: true));
    await tester.tap(tab('Doshas'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Birth time is unknown'), findsOneWidget);
    expect(find.text('Needs the birth time'), findsOneWidget);
  });
}
