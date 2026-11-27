import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/astro/constants.dart';
import 'package:grahavani/astro/dosha.dart';
import 'package:grahavani/astro/kundli.dart';
import 'package:grahavani/data/kundli_providers.dart';
import 'package:grahavani/features/kundli/dosha_tab.dart';

import '../support/synthetic_kundli.dart';

const aries = 0, taurus = 1, gemini = 2, cancer = 3, leo = 4, virgo = 5;
const libra = 6, scorpio = 7, capricorn = 9, aquarius = 10, pisces = 11;

SadeSatiCycle cycle(int startYear) => SadeSatiCycle(
      start: DateTime.utc(startYear, 3, 10),
      peakStart: DateTime.utc(startYear + 2, 6, 5),
      settingStart: DateTime.utc(startYear + 5, 1, 20),
      end: DateTime.utc(startYear + 7, 9, 2),
    );

String ord(int n) => switch (n) { 1 => '1st', 2 => '2nd', 3 => '3rd', _ => '${n}th' };

void main() {
  final now = DateTime.utc(2026, 11, 27);

  Future<void> show(
    WidgetTester tester,
    Kundli k, {
    SadeSatiReport? sade,
  }) async {
    final report = DoshaReport(
      manglik: ManglikAnalysis.of(k),
      kaalSarp: KaalSarpAnalysis.of(k),
      sadeSati: sade ??
          SadeSatiReport(
            now: now,
            saturnSign: pisces,
            saturnRetrograde: false,
            relativeSign: (pisces - k.moon.sign + 12) % 12,
            cycles: const [],
          ),
    );
    await tester.binding.setSurfaceSize(const Size(420, 3200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(), // a fresh scope, so a second chart in one test is not cached
      overrides: [doshaProvider.overrideWith((ref) async => report)],
      child: MaterialApp(
        home: Scaffold(
          body: DoshaTab(kundli: k, offset: const Duration(hours: 5, minutes: 30)),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Kundli chart({int? lagna = aries, required Map<Graha, double> lon}) =>
      syntheticKundli(lagnaSign: lagna, longitudes: lon);

  group('Manglik card', () {
    testWidgets('strong case with no exceptions', (tester) async {
      // Lagna Aries, Mars in Libra (7th); Moon and Venus in Aries -> 7th from each.
      await show(tester, chart(lon: {
        Graha.mars: at(libra), Graha.moon: at(aries), Graha.venus: at(aries), Graha.jupiter: at(taurus),
      }));
      expect(find.text('Manglik dosha'), findsOneWidget);
      expect(find.text('Manglik: high'), findsOneWidget);
      expect(find.text('7th house: Manglik'), findsNWidgets(3));
      expect(find.text('Softening factors in this chart'), findsNothing);
      expect(find.textContaining('both partners are Manglik'), findsOneWidget);
    });

    testWidgets('reduced by an exception lists the reason', (tester) async {
      await show(tester, chart(lon: {
        Graha.mars: at(aries), Graha.moon: at(aries), Graha.venus: at(aries), Graha.jupiter: at(taurus),
      }));
      expect(find.text('Manglik: medium, reduced'), findsOneWidget);
      expect(find.text('Reduced'), findsOneWidget);
      expect(find.text('Softening factors in this chart'), findsOneWidget);
      expect(find.text('Mars is in its own sign, Aries'), findsOneWidget);
    });

    testWidgets('not Manglik says so and offers no customs', (tester) async {
      await show(tester, chart(lon: {
        Graha.mars: at(gemini), Graha.moon: at(aries), Graha.venus: at(aries), Graha.jupiter: at(taurus),
      }));
      expect(find.text('Not Manglik'), findsOneWidget);
      expect(find.textContaining('Hanuman Chalisa'), findsNothing);
    });

    testWidgets('unknown birth time: only Moon and Venus, and says why', (tester) async {
      await show(tester, chart(lagna: null, lon: {
        Graha.mars: at(libra), Graha.moon: at(aries), Graha.venus: at(taurus), Graha.jupiter: at(virgo),
      }));
      expect(find.text('Needs the birth time'), findsOneWidget);
      expect(find.textContaining('Birth time is unknown'), findsOneWidget);
      expect(find.text('From the Moon'), findsOneWidget);
      expect(find.text('From Venus'), findsOneWidget);
    });
  });

  group('Kaal Sarp card', () {
    final inside = {
      Graha.rahu: at(aries, 5),
      Graha.sun: at(taurus), Graha.moon: at(gemini), Graha.mars: at(cancer),
      Graha.mercury: at(leo), Graha.jupiter: at(virgo), Graha.venus: at(taurus, 20),
      Graha.saturn: at(gemini, 20),
    };

    testWidgets('full: named by the house Rahu is in, with Ketu opposite', (tester) async {
      await show(tester, chart(lon: inside));
      expect(find.text('Anant Kaal Sarp'), findsOneWidget);
      expect(find.text('1st house'), findsOneWidget); // Rahu
      expect(find.text('7th house'), findsOneWidget); // Ketu
      expect(find.text('From Rahu forward to Ketu'), findsOneWidget);
      expect(find.textContaining('Om Namah Shivaya'), findsOneWidget);
    });

    testWidgets('Ketu is shown in the house opposite Rahu', (tester) async {
      for (final (rahu, ketu) in [(3, 9), (7, 1), (12, 6), (6, 12)]) {
        final rahuSign = rahu - 1;
        await show(tester, chart(lon: {
          Graha.rahu: at(rahuSign, 2),
          for (final (i, g) in [
            Graha.sun, Graha.moon, Graha.mars, Graha.mercury,
            Graha.jupiter, Graha.venus, Graha.saturn,
          ].indexed)
            g: at(rahuSign, 2) + 10.0 + i * 20,
        }));
        expect(find.text('${ord(rahu)} house'), findsOneWidget, reason: 'Rahu $rahu');
        expect(find.text('${ord(ketu)} house'), findsOneWidget, reason: 'Ketu $ketu');
      }
    });

    testWidgets('partial: names the planet outside and calls it weak', (tester) async {
      await show(tester, chart(lon: {...inside, Graha.saturn: at(scorpio)}));
      expect(find.text('Partial Kaal Sarp'), findsOneWidget);
      expect(find.text('Saturn'), findsOneWidget);
      expect(find.textContaining('weak form'), findsOneWidget);
    });

    testWidgets('absent: planets on both sides', (tester) async {
      await show(tester, chart(lon: {...inside, Graha.saturn: at(scorpio), Graha.mars: at(capricorn)}));
      expect(find.text('No Kaal Sarp dosha'), findsOneWidget);
      expect(find.textContaining('not all on one side'), findsOneWidget);
    });

    testWidgets('a planet close to the node is flagged as borderline', (tester) async {
      await show(tester, chart(lon: {...inside, Graha.sun: at(aries, 4)}));
      expect(find.textContaining('within 3 degrees of Rahu or Ketu'), findsOneWidget);
    });

    testWidgets('without a birth time the type is not named', (tester) async {
      await show(tester, chart(lagna: null, lon: inside));
      expect(find.textContaining('Anant'), findsNothing);
      expect(find.textContaining('needs the birth time'), findsOneWidget);
    });
  });

  group('Sade Sati card', () {
    Kundli capricornMoon() => chart(lon: {Graha.moon: at(capricorn), Graha.mars: at(gemini)});

    testWidgets('running: phase, Saturn now, and the dated cycle', (tester) async {
      await show(tester, capricornMoon(),
          sade: SadeSatiReport(
            now: now, saturnSign: aquarius, saturnRetrograde: true,
            relativeSign: 1, cycles: [cycle(2022)],
          ));
      expect(find.text('Sade Sati is running: setting phase'), findsOneWidget);
      expect(find.text('Running'), findsOneWidget);
      expect(find.text('Aquarius (retrograde)'), findsOneWidget);
      expect(find.textContaining('Setting phase: Saturn in the 2nd sign'), findsOneWidget);
      expect(find.text('This Sade Sati'), findsOneWidget);
      expect(find.text('Rising: Saturn in Sagittarius'), findsOneWidget);
      expect(find.text('Peak: Saturn in Capricorn'), findsOneWidget);
      expect(find.text('Setting: Saturn in Aquarius'), findsOneWidget);
      expect(find.text('from 10 Mar 2022'), findsOneWidget);
      expect(find.text('2 Sep 2029'), findsOneWidget);
      expect(find.textContaining('lighting a lamp on'), findsOneWidget);
    });

    testWidgets('not running: shows the next cycle and earlier ones', (tester) async {
      await show(tester, capricornMoon(),
          sade: SadeSatiReport(
            now: now, saturnSign: pisces, saturnRetrograde: false,
            relativeSign: 2, cycles: [cycle(1987), cycle(2046)],
          ));
      expect(find.text('Sade Sati is not running'), findsOneWidget);
      expect(find.text('Not running'), findsOneWidget);
      expect(find.text('Your next Sade Sati'), findsOneWidget);
      expect(find.text('from 10 Mar 2046'), findsOneWidget);
      expect(find.text('Earlier in your life'), findsOneWidget);
      expect(find.text('10 Mar 1987 to 2 Sep 1994'), findsOneWidget);
      expect(find.textContaining('lighting a lamp on'), findsNothing);
    });

    testWidgets('running with another cycle ahead shows both', (tester) async {
      await show(tester, capricornMoon(),
          sade: SadeSatiReport(
            now: now, saturnSign: capricorn, saturnRetrograde: false,
            relativeSign: 0, cycles: [cycle(2022), cycle(2051)],
          ));
      expect(find.text('Sade Sati is running: peak phase'), findsOneWidget);
      expect(find.text('This Sade Sati'), findsOneWidget);
      expect(find.text('The one after'), findsOneWidget);
    });

    testWidgets('paused while Saturn steps back over a boundary', (tester) async {
      await show(tester, capricornMoon(),
          sade: SadeSatiReport(
            now: now, saturnSign: scorpio, saturnRetrograde: true,
            relativeSign: 10, cycles: [cycle(2024)],
          ));
      expect(find.text('Sade Sati: Saturn has stepped back for now'), findsOneWidget);
      expect(find.textContaining('moving backwards over a sign boundary'), findsOneWidget);
    });

    testWidgets('Dhaiya is shown when Saturn is in the 4th from the Moon', (tester) async {
      await show(tester, capricornMoon(),
          sade: SadeSatiReport(
            now: now, saturnSign: aries, saturnRetrograde: false,
            relativeSign: 3, cycles: const [],
          ));
      expect(find.text('Also running'), findsOneWidget);
      expect(find.textContaining('Kantaka Shani'), findsOneWidget);
      expect(find.text('Sade Sati is not running'), findsOneWidget);
    });
  });

  testWidgets('calm wording: no alarming language anywhere', (tester) async {
    await show(
      tester,
      chart(lon: {
        Graha.mars: at(libra), Graha.moon: at(aries), Graha.venus: at(aries), Graha.jupiter: at(taurus),
        Graha.rahu: at(aries, 5), Graha.sun: at(taurus), Graha.mercury: at(leo),
        Graha.saturn: at(gemini, 20),
      }),
      sade: SadeSatiReport(
        now: now, saturnSign: aries, saturnRetrograde: false,
        relativeSign: 0, cycles: [cycle(2025)],
      ),
    );
    final text = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .join(' ')
        .toLowerCase();
    for (final bad in ['doom', 'curse', 'danger', 'death', 'disaster', 'ruin', 'unlucky']) {
      expect(text.contains(bad), isFalse, reason: 'found "$bad"');
    }
    expect(text, contains('not fixed outcomes'));
    expect(text, contains('not guarantees'));
  });
}
