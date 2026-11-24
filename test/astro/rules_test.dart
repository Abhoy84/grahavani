import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/astro/ayanamsa.dart';
import 'package:grahavani/astro/constants.dart';
import 'package:grahavani/astro/dasha.dart';
import 'package:grahavani/astro/dignity.dart';
import 'package:grahavani/astro/divisional.dart';
import 'package:grahavani/astro/time/julian.dart';

void main() {
  group('navamsa', () {
    int nav(double lon) => Divisional.navamsaSign(lon);

    test('movable signs start from themselves', () {
      expect(nav(0.0), 0); // 0 Aries -> Aries
      expect(nav(3.4), 1); // just past 3°20' Aries -> Taurus
      expect(nav(26.7), 8); // last navamsa of Aries -> Sagittarius
      expect(nav(90.0), 3); // 0 Cancer -> Cancer
      expect(nav(180.0), 6); // 0 Libra -> Libra
      expect(nav(270.0), 9); // 0 Capricorn -> Capricorn
    });

    test('fixed signs start from the 9th sign', () {
      expect(nav(30.0), 9); // 0 Taurus -> Capricorn
      expect(nav(120.0), 0); // 0 Leo -> Aries (9th from Leo)
      expect(nav(210.0), 3); // 0 Scorpio -> Cancer (9th from Scorpio)
      expect(nav(300.0), 6); // 0 Aquarius -> Libra (9th from Aquarius)
    });

    test('dual signs start from the 5th sign', () {
      expect(nav(60.0), 6); // 0 Gemini -> Libra
      expect(nav(150.0), 9); // 0 Virgo -> Capricorn
      expect(nav(240.0), 0); // 0 Sagittarius -> Aries
      expect(nav(330.0), 3); // 0 Pisces -> Cancer
    });
  });

  group('vimshottari', () {
    final birth = DateTime.utc(2000, 1, 1, 12);

    test('Moon at the very start of Ashwini gives a full Ketu dasha', () {
      final d = VimshottariDasha(birthUtc: birth, moonLongitude: 0.0);
      expect(d.balanceLord, Graha.ketu);
      expect(d.balanceYearsAtBirth, closeTo(7.0, 1e-9));
      expect(d.mahadashas.first.start, birth);
      expect(d.mahadashas.map((m) => m.lord).toList(), VimshottariOrder.sequence);
    });

    test('Moon halfway through Bharani leaves half of the Venus dasha', () {
      final d = VimshottariDasha(
          birthUtc: birth, moonLongitude: Nakshatra.span * 1.5);
      expect(d.balanceLord, Graha.venus);
      expect(d.balanceYearsAtBirth, closeTo(10.0, 1e-9));
      final venus = d.mahadashas.first;
      expect(venus.end.difference(birth).inHours / 24, closeTo(10 * 365.25, 0.01));
    });

    test('the nine mahadashas span exactly 120 years and are contiguous', () {
      final d = VimshottariDasha(birthUtc: birth, moonLongitude: 200.0);
      for (var i = 1; i < 9; i++) {
        expect(d.mahadashas[i].start, d.mahadashas[i - 1].end);
      }
      final total = d.mahadashas.last.end.difference(d.mahadashas.first.start);
      expect(total.inMicroseconds / (365.25 * 86400e6), closeTo(120.0, 1e-6));
    });

    test('sub-periods tile the parent exactly, starting with its own lord', () {
      final d = VimshottariDasha(birthUtc: birth, moonLongitude: 123.4);
      final maha = d.mahadashas[2];
      final antar = d.antardashas(maha);
      expect(antar.first.lord, maha.lord);
      expect(antar.first.start, maha.start);
      expect(antar.last.end, maha.end);
      final praty = d.pratyantars(antar[3]);
      expect(praty.first.lord, antar[3].lord);
      expect(praty.last.end, antar[3].end);
    });

    test('at() finds the running periods', () {
      final d = VimshottariDasha(birthUtc: birth, moonLongitude: 50.0);
      final t = birth.add(const Duration(days: 4000));
      final run = d.at(t)!;
      expect(run.maha.contains(t) && run.antar.contains(t) && run.pratyantar.contains(t), isTrue);
      expect(d.at(DateTime.utc(2300)), isNull);
    });
  });

  group('dignity', () {
    test('exaltation, debilitation and own sign', () {
      expect(DignityTable.of(Graha.sun, 0), Dignity.exalted);
      expect(DignityTable.of(Graha.sun, 6), Dignity.debilitated);
      expect(DignityTable.of(Graha.moon, 3), Dignity.own);
      expect(DignityTable.of(Graha.saturn, 6), Dignity.exalted);
      expect(DignityTable.of(Graha.mars, 3), Dignity.debilitated);
      expect(DignityTable.of(Graha.jupiter, 8), Dignity.own);
    });

    test('friendly, enemy and neutral signs; nodes have none', () {
      expect(DignityTable.of(Graha.sun, 3), Dignity.friend); // Cancer, lord Moon
      expect(DignityTable.of(Graha.sun, 1), Dignity.enemy); // Taurus, lord Venus
      expect(DignityTable.of(Graha.sun, 2), Dignity.neutral); // Gemini, lord Mercury
      expect(DignityTable.of(Graha.rahu, 4), isNull);
    });
  });

  group('lahiri ayanamsa', () {
    test('about 23.857 degrees at J2000 and increasing ~50 arcsec a year', () {
      expect(Lahiri.at(Julian.j2000), closeTo(23.8571, 0.0005));
      final perYear = (Lahiri.at(Julian.j2000 + 365.25) - Lahiri.at(Julian.j2000)) * 3600;
      expect(perYear, closeTo(50.29, 0.05));
    });
  });

  test('julian day round trip', () {
    expect(Julian.fromUtc(DateTime.utc(2000, 1, 1, 12)), 2451545.0);
    final t = DateTime.utc(1947, 8, 15, 18, 30, 15);
    expect(Julian.toUtc(Julian.fromUtc(t)).difference(t).abs().inMilliseconds, lessThan(2));
  });
}
