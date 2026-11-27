import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/astro/constants.dart';
import 'package:grahavani/astro/dosha.dart';
import 'package:grahavani/astro/ephemeris/ephemeris.dart';
import 'package:grahavani/astro/kundli.dart';
import 'package:grahavani/astro/milan.dart';
import 'package:grahavani/astro/time/julian.dart';

import '../support/synthetic_kundli.dart';

// Sign indexes, for readability.
const aries = 0, taurus = 1, gemini = 2, cancer = 3, leo = 4, virgo = 5;
const libra = 6, scorpio = 7, sagittarius = 8, capricorn = 9, aquarius = 10, pisces = 11;

void main() {
  late Ephemeris eph;
  late Map<String, dynamic> ref;

  setUpAll(() {
    eph = Ephemeris.fromBytes(File('assets/data/ephemeris.bin').readAsBytesSync());
    ref = jsonDecode(File('test/fixtures/reference.json').readAsStringSync()) as Map<String, dynamic>;
  });

  // =================================================================
  group('Manglik', () {
    ManglikAnalysis analyse({
      required int lagna,
      required int mars,
      int moon = taurus,
      int venus = taurus,
      int jupiter = taurus,
    }) =>
        ManglikAnalysis.of(syntheticKundli(lagnaSign: lagna, longitudes: {
          Graha.mars: at(mars),
          Graha.moon: at(moon),
          Graha.venus: at(venus),
          Graha.jupiter: at(jupiter),
        }));

    test('the house set matches the one used by Kundli Milan', () {
      expect(ManglikAnalysis.houses, ManglikStatus.houses);
      expect(ManglikAnalysis.houses, {1, 2, 4, 7, 8, 12});
    });

    test('Mars in a bad house from Lagna, Moon and Venus is the strongest case', () {
      // Lagna Aries, Mars in Libra = 7th. Moon and Venus in Aries: Mars 7th from each.
      final m = analyse(lagna: aries, mars: libra, moon: aries, venus: aries, jupiter: taurus);
      expect(m.references.map((r) => (r.from, r.house, r.manglik)),
          [('Lagna', 7, true), ('Moon', 7, true), ('Venus', 7, true)]);
      expect(m.count, 3);
      expect(m.present, isTrue);
      expect(m.level, ManglikLevel.high);
      expect(m.reliefs, isEmpty);
      expect(m.effectiveLevel, ManglikLevel.high);
      expect(m.reduced, isFalse);
    });

    test('one reference agreeing is low, two is medium', () {
      // Lagna Aries, Mars in Cancer = 4th. Moon in Cancer: Mars 1st (bad). Venus in Taurus: Mars 3rd (fine).
      final two = analyse(lagna: aries, mars: cancer, moon: cancer, venus: taurus);
      expect(two.count, 2);
      expect(two.level, ManglikLevel.medium);
      // Exactly one: Lagna Taurus puts Mars in Cancer in the 3rd (fine); the Moon in Gemini
      // makes it the 2nd (bad); Venus in Virgo makes it the 11th (fine).
      final one = analyse(lagna: taurus, mars: cancer, moon: gemini, venus: virgo);
      expect(one.references.map((r) => r.house), [3, 2, 11]);
      expect(one.count, 1);
      expect(one.level, ManglikLevel.low);
    });

    test('no Manglik dosha: Mars in good houses from all three', () {
      final m = analyse(lagna: aries, mars: gemini, moon: taurus, venus: aries); // houses 3, 2?, ...
      // Lagna Aries: Gemini = 3rd. Moon Taurus: Gemini = 2nd -> Manglik, so choose Moon Aries too.
      final none = analyse(lagna: aries, mars: gemini, moon: aries, venus: aries);
      expect(none.references.map((r) => r.house), [3, 3, 3]);
      expect(none.present, isFalse);
      expect(none.level, ManglikLevel.none);
      expect(none.reliefs, isEmpty, reason: 'nothing to relieve');
      expect(m.references[1].house, 2);
    });

    test('Mars in its own sign, exalted, or with/aspected by Jupiter or the Moon reduces it', () {
      // Own sign: Mars in Aries in the 1st.
      var m = analyse(lagna: aries, mars: aries, moon: aries, venus: aries);
      expect(m.reliefs, contains('Mars is in its own sign, Aries'));
      expect(m.reliefs, contains('Mars in the 1st house in Aries is a classical exception'));
      expect(m.level, ManglikLevel.high);
      expect(m.effectiveLevel, ManglikLevel.medium);
      expect(m.reduced, isTrue);

      // Exalted: Mars in Capricorn, Lagna Aries -> 10th (not Manglik); use Lagna Libra -> 4th.
      m = analyse(lagna: libra, mars: capricorn, moon: libra, venus: libra);
      expect(m.reliefs, contains('Mars is exalted in Capricorn'));

      // With Jupiter and with the Moon.
      m = analyse(lagna: aries, mars: libra, moon: libra, venus: aries, jupiter: libra);
      expect(m.reliefs, containsAll(['Mars is with Jupiter', 'Mars is with the Moon']));

      // Jupiter's aspect: 5th, 7th and 9th signs from Jupiter. Jupiter in Aries sees Leo, Libra, Sagittarius.
      m = analyse(lagna: aries, mars: libra, moon: aries, venus: aries, jupiter: aries);
      expect(m.reliefs, ['Jupiter looks at Mars']);
      // Jupiter in the 6th sign from Mars does not aspect it.
      m = analyse(lagna: aries, mars: libra, moon: aries, venus: aries, jupiter: pisces);
      expect(m.reliefs, isEmpty);
    });

    test('classical sign exceptions by house', () {
      // (house from Lagna, Mars sign) pairs that are exceptions; Lagna Aries so house = sign + 1.
      for (final (house, sign) in [
        (2, gemini), (2, virgo), (4, cancer == 3 ? aries : aries), (4, scorpio),
        (7, cancer), (7, capricorn), (8, sagittarius), (8, pisces), (12, taurus), (12, libra),
      ]) {
        // For a Lagna such that Mars in [sign] is in [house].
        final lagna = (sign - house + 1 + 12) % 12;
        final m = analyse(lagna: lagna, mars: sign, moon: lagna, venus: lagna, jupiter: virgo);
        final hasException = m.reliefs.any((r) => r.contains('classical exception'));
        // Mars in Aries/Scorpio/Capricorn also gets the own-sign/exalted relief; only check the exception text.
        expect(hasException, isTrue, reason: 'house $house, ${Rashi.names[sign]}');
      }
      // Not an exception: Mars in Aquarius in the 7th.
      final m = analyse(lagna: leo, mars: aquarius, moon: leo, venus: leo, jupiter: virgo);
      expect(m.references.first.house, 8 - 1 + 0 == 7 ? 7 : m.references.first.house);
      expect(m.reliefs.where((r) => r.contains('classical exception')), isEmpty);
    });

    test('birth time unknown: only Moon and Venus are used; exceptions read from the Moon', () {
      final k = syntheticKundli(lagnaSign: null, longitudes: {
        Graha.mars: at(libra), Graha.moon: at(aries), Graha.venus: at(taurus), Graha.jupiter: at(virgo),
      });
      final m = ManglikAnalysis.of(k);
      expect(m.references.map((r) => r.from), ['Moon', 'Venus']);
      expect(m.references.map((r) => r.house), [7, 6]);
      expect(m.count, 1);
      expect(m.level, ManglikLevel.low);
    });

    test('Kolkata 12 May 1990: Manglik from Moon and Venus, softened by Jupiter', () {
      final k = KundliBuilder(eph)
          .build(birthUtc: DateTime.utc(1990, 5, 12, 9), latitude: 22.5726, longitudeEast: 88.3639);
      final m = ManglikAnalysis.of(k);
      expect(m.references.map((r) => (r.from, r.house, r.manglik)),
          [('Lagna', 6, false), ('Moon', 4, true), ('Venus', 12, true)]);
      expect(m.level, ManglikLevel.medium);
      expect(m.reliefs, ['Jupiter looks at Mars']);
      expect(m.effectiveLevel, ManglikLevel.low);
    });
  });

  // =================================================================
  group('Kaal Sarp', () {
    KaalSarpAnalysis analyse(Map<Graha, double> lon, {int? lagna = aries}) =>
        KaalSarpAnalysis.of(syntheticKundli(lagnaSign: lagna, longitudes: lon));

    // Rahu at 5 Aries, Ketu at 5 Libra. "Forward" half: 5 Aries -> 5 Libra.
    final forward = {
      Graha.rahu: at(aries, 5),
      Graha.sun: at(taurus), Graha.moon: at(gemini), Graha.mars: at(cancer),
      Graha.mercury: at(leo), Graha.jupiter: at(virgo), Graha.venus: at(taurus, 20),
      Graha.saturn: at(gemini, 20),
    };

    test('all seven planets between Rahu and Ketu is a full dosha', () {
      final a = analyse(forward);
      expect(a.kind, KaalSarpKind.full);
      expect(a.present, isTrue);
      expect(a.forwardFromRahu, isTrue);
      expect(a.outside, isEmpty);
    });

    test('all seven between Ketu and Rahu is also full, in the other direction', () {
      final a = analyse({
        Graha.rahu: at(aries, 5),
        Graha.sun: at(scorpio), Graha.moon: at(sagittarius), Graha.mars: at(capricorn),
        Graha.mercury: at(aquarius), Graha.jupiter: at(pisces), Graha.venus: at(scorpio, 20),
        Graha.saturn: at(libra, 20),
      });
      expect(a.kind, KaalSarpKind.full);
      expect(a.forwardFromRahu, isFalse);
    });

    test('exactly one planet outside makes it partial and names it', () {
      final a = analyse({...forward, Graha.saturn: at(scorpio)});
      expect(a.kind, KaalSarpKind.partial);
      expect(a.outside, [Graha.saturn]);
      expect(a.forwardFromRahu, isTrue);
    });

    test('planets on both sides: no Kaal Sarp', () {
      final a = analyse({...forward, Graha.saturn: at(scorpio), Graha.mars: at(capricorn)});
      expect(a.kind, KaalSarpKind.none);
      expect(a.present, isFalse);
      expect(a.typeName, isNull);
      expect(a.nearAxis, isEmpty);
    });

    test('the node axis is exact: a planet 1 degree before Rahu is on the other side, and flagged', () {
      final a = analyse({...forward, Graha.sun: at(aries, 4)});
      expect(a.kind, KaalSarpKind.partial);
      expect(a.outside, [Graha.sun]);
      expect(a.nearAxis, contains(Graha.sun));
    });

    test('type is named after the house Rahu is in (12 types)', () {
      const expected = [
        'Anant', 'Kulik', 'Vasuki', 'Shankhpal', 'Padma', 'Mahapadma',
        'Takshak', 'Karkotak', 'Shankhchud', 'Ghatak', 'Vishdhar', 'Sheshnag',
      ];
      expect(KaalSarpAnalysis.typeNames, expected);
      for (var house = 1; house <= 12; house++) {
        // Lagna Aries, so Rahu's house = its sign + 1. Build a chart with all planets forward of Rahu.
        final rahuSign = house - 1;
        final lon = <Graha, double>{
          Graha.rahu: at(rahuSign, 2),
          for (final (i, g) in [Graha.sun, Graha.moon, Graha.mars, Graha.mercury, Graha.jupiter, Graha.venus, Graha.saturn].indexed)
            g: at(rahuSign, 2) + 10.0 + i * 20,
        };
        final a = analyse(lon);
        expect(a.kind, KaalSarpKind.full, reason: 'house $house');
        expect(a.rahuHouse, house);
        expect(a.typeName, '${expected[house - 1]} Kaal Sarp');
      }
    });

    test('without a birth time the dosha is found but not its type', () {
      final a = analyse(forward, lagna: null);
      expect(a.kind, KaalSarpKind.full);
      expect(a.rahuHouse, isNull);
      expect(a.typeName, isNull);
    });

    test('Kolkata 12 May 1990: planets on both sides of the axis, so none', () {
      final k = KundliBuilder(eph)
          .build(birthUtc: DateTime.utc(1990, 5, 12, 9), latitude: 22.5726, longitudeEast: 88.3639);
      expect(KaalSarpAnalysis.of(k).kind, KaalSarpKind.none);
    });
  });

  // =================================================================
  group('Sade Sati phases', () {
    test('phase from Saturn counted from the Moon sign', () {
      expect(SadeSati.phaseOf(11), SadeSatiPhase.rising);
      expect(SadeSati.phaseOf(0), SadeSatiPhase.peak);
      expect(SadeSati.phaseOf(1), SadeSatiPhase.setting);
      for (final rel in [2, 3, 4, 5, 6, 7, 8, 9, 10]) {
        expect(SadeSati.phaseOf(rel), isNull, reason: 'relative sign $rel');
      }
    });

    test('Dhaiya is Saturn in the 4th or 8th sign from the Moon', () {
      expect(SadeSati.dhaiyaOf(3), DhaiyaKind.fourth);
      expect(SadeSati.dhaiyaOf(7), DhaiyaKind.eighth);
      for (final rel in [0, 1, 2, 4, 5, 6, 8, 9, 10, 11]) {
        expect(SadeSati.dhaiyaOf(rel), DhaiyaKind.none, reason: 'relative sign $rel');
      }
    });
  });

  // =================================================================
  group('Sade Sati cycles (Saturn ingresses)', () {
    DateTime fromJd(num jd) => Julian.toUtc(jd.toDouble());

    List<SadeSatiCycle> cyclesFor(int moonSign) => SadeSati.cycles(
          ephemeris: eph,
          moonSign: moonSign,
          from: DateTime.utc(1900),
          to: DateTime.utc(2060),
        );

    test('all 12 Moon signs match Swiss Ephemeris to within 2 hours (62 cycles)', () {
      var total = 0;
      for (var moon = 0; moon < 12; moon++) {
        final expected = (ref['sadeSati'][moon.toString()] as List).cast<Map<String, dynamic>>();
        final got = cyclesFor(moon);
        expect(got.length, expected.length, reason: 'Moon sign $moon: number of cycles');
        for (var i = 0; i < got.length; i++) {
          final e = expected[i];
          for (final (name, mine, theirs) in [
            ('start', got[i].start, e['start']),
            ('peak', got[i].peakStart, e['peakStart']),
            ('setting', got[i].settingStart, e['settingStart']),
            ('end', got[i].end, e['end']),
          ]) {
            expect(mine.difference(fromJd(theirs as num)).abs(), lessThan(const Duration(hours: 2)),
                reason: 'Moon sign $moon cycle $i $name');
          }
          total++;
        }
      }
      expect(total, 62);
    });

    test('Capricorn Moon: 26 Jan 2017 to 29 Mar 2025, the published dates', () {
      final c = cyclesFor(capricorn).firstWhere((c) => c.start.year == 2017);
      bool near(DateTime a, DateTime b) => a.difference(b).abs() < const Duration(days: 1);
      expect(near(c.start, DateTime.utc(2017, 1, 26)), isTrue, reason: '${c.start}');
      expect(near(c.peakStart, DateTime.utc(2020, 1, 24)), isTrue, reason: '${c.peakStart}');
      // Saturn first touches Aquarius in April 2022, steps back in July and returns in January 2023.
      expect(near(c.settingStart, DateTime.utc(2022, 4, 29)), isTrue, reason: '${c.settingStart}');
      expect(near(c.end, DateTime.utc(2025, 3, 29)), isTrue, reason: '${c.end}');
    });

    test('Aquarius Moon: January 2020 to February 2028', () {
      final c = cyclesFor(aquarius).firstWhere((c) => c.start.year == 2020);
      expect(c.start.difference(DateTime.utc(2020, 1, 24)).abs() < const Duration(days: 1), isTrue);
      expect(c.end.year, 2028);
      expect(c.end.month, 2);
    });

    test('cycles are about 29.5 years apart, last 7-9 years, and are in order', () {
      for (var moon = 0; moon < 12; moon++) {
        final cs = cyclesFor(moon);
        for (final c in cs) {
          final years = c.end.difference(c.start).inDays / 365.25;
          expect(years, inInclusiveRange(6.0, 9.5), reason: 'Moon $moon $years years');
          expect(c.start.isBefore(c.peakStart), isTrue);
          expect(c.peakStart.isBefore(c.settingStart), isTrue);
          expect(c.settingStart.isBefore(c.end), isTrue);
        }
        for (var i = 1; i < cs.length; i++) {
          final gap = cs[i].start.difference(cs[i - 1].start).inDays / 365.25;
          expect(gap, inInclusiveRange(28.5, 30.5), reason: 'Moon $moon gap $gap');
        }
      }
    });

    test('a cycle cut off by the range is left out', () {
      // 2017-2025 range starts inside the Capricorn-Moon cycle: that cycle must not appear.
      final cs = SadeSati.cycles(
        ephemeris: eph, moonSign: capricorn, from: DateTime.utc(2019), to: DateTime.utc(2030));
      expect(cs, isEmpty);
      // A range that ends before the cycle finishes also drops it.
      final cut = SadeSati.cycles(
        ephemeris: eph, moonSign: capricorn, from: DateTime.utc(2010), to: DateTime.utc(2023));
      expect(cut, isEmpty);
      // But a range covering it whole keeps it.
      final whole = SadeSati.cycles(
        ephemeris: eph, moonSign: capricorn, from: DateTime.utc(2010), to: DateTime.utc(2026));
      expect(whole.single.start.year, 2017);
    });

    test('an empty or reversed range gives nothing', () {
      expect(SadeSati.cycles(ephemeris: eph, moonSign: 0, from: DateTime.utc(2030), to: DateTime.utc(2020)),
          isEmpty);
    });
  });

  // =================================================================
  group('Sade Sati report', () {
    SadeSatiReport report(int moonSign, DateTime now, {DateTime? birth}) {
      final k = syntheticKundli(
        longitudes: {Graha.moon: at(moonSign)},
        birthUtc: birth ?? DateTime.utc(1990, 5, 12, 9),
      );
      return DoshaReport.build(kundli: k, ephemeris: eph, now: now).sadeSati;
    }

    test('Capricorn Moon in June 2023: Saturn in Aquarius is the setting phase', () {
      final r = report(capricorn, DateTime.utc(2023, 6, 1));
      expect(r.saturnSign, aquarius);
      expect(r.relativeSign, 1);
      expect(r.phase, SadeSatiPhase.setting);
      expect(r.active, isTrue);
      expect(r.dhaiya, DhaiyaKind.none);
      expect(r.current?.start.year, 2017);
      expect(r.pausedInCycle, isFalse);
    });

    test('Scorpio Moon in November 2026: Saturn in Pisces, not active, next cycle ahead', () {
      final now = DateTime.utc(2026, 11, 27);
      final r = report(scorpio, now);
      expect(r.saturnSign, pisces);
      expect(r.relativeSign, 4);
      expect(r.phase, isNull);
      expect(r.active, isFalse);
      expect(r.current, isNull);
      expect(r.next, isNotNull);
      expect(r.next!.start.isAfter(now), isTrue);
      // Swiss Ephemeris: Saturn first enters Libra, the 12th from Scorpio, on 27 Jan 2041.
      expect(r.next!.start.difference(DateTime.utc(2041, 1, 27)).abs() < const Duration(days: 1), isTrue,
          reason: '${r.next!.start}');
      // The cycle before it (around 1990-2005 for this birth) is in the past list.
      expect(r.past, isNotEmpty);
      expect(r.past.every((c) => c.end.isBefore(now)), isTrue);
    });

    test('Dhaiya: Saturn in the 8th from the Moon', () {
      // Saturn is in Pisces (sign 11) in Nov 2026. Moon in Libra (6): 11-6 = 5 -> not it.
      // Moon in Virgo (5): relative 6. Moon in Cancer (3): relative 8 -> eighth.
      final r = report(cancer, DateTime.utc(2026, 11, 27));
      expect(r.relativeSign, 8);
      // Moon in Aquarius (10): 11-10 = 1 -> Sade Sati setting. Moon in Aries (0): relative 11 -> rising.
      expect(report(aries, DateTime.utc(2026, 11, 27)).phase, SadeSatiPhase.rising);
      // Moon in Pisces: peak.
      expect(report(pisces, DateTime.utc(2026, 11, 27)).phase, SadeSatiPhase.peak);
      // Moon in Taurus: Saturn 10 signs on -> relative 10; Moon in Leo (4): relative 7 -> Dhaiya eighth;
      // Moon in Sagittarius (8): relative 3 -> Dhaiya fourth.
      expect(report(leo, DateTime.utc(2026, 11, 27)).dhaiya, DhaiyaKind.eighth);
      expect(report(sagittarius, DateTime.utc(2026, 11, 27)).dhaiya, DhaiyaKind.fourth);
    });

    test('only cycles that end after the birth are listed', () {
      final r = report(capricorn, DateTime.utc(2026, 11, 27), birth: DateTime.utc(2000, 1, 1, 12));
      // The 1987-1996 cycle ended before this birth.
      expect(r.cycles.every((c) => c.end.isAfter(DateTime.utc(2000, 1, 1))), isTrue);
      expect(r.cycles.first.start.year, 2017);
    });

    test('someone born during a cycle sees that cycle even though it began before birth', () {
      final r = report(capricorn, DateTime.utc(2026, 11, 27), birth: DateTime.utc(1990, 5, 12, 9));
      // Capricorn Moon: cycle 1987-12-16 to 1996-02-16 includes the 1990 birth.
      expect(r.cycles.first.start.year, 1987);
      expect(r.cycles.first.contains(DateTime.utc(1990, 5, 12)), isTrue);
    });
  });

  // =================================================================
  group('DoshaReport on a real chart', () {
    test('combines the three analyses', () {
      final k = KundliBuilder(eph)
          .build(birthUtc: DateTime.utc(1990, 5, 12, 9), latitude: 22.5726, longitudeEast: 88.3639);
      final d = DoshaReport.build(kundli: k, ephemeris: eph, now: DateTime.utc(2026, 11, 27));
      expect(d.manglik.present, isTrue);
      expect(d.kaalSarp.present, isFalse);
      expect(d.sadeSati.active, isFalse);
      // Swiss Ephemeris: on 27 Nov 2026 Saturn is retrograde (turning direct about 12 Dec).
      expect(d.sadeSati.saturnRetrograde, isTrue);
      final earlier = DoshaReport.build(kundli: k, ephemeris: eph, now: DateTime.utc(2026, 3, 1));
      expect(earlier.sadeSati.saturnRetrograde, isFalse);
    });
  });
}
