import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/astro/constants.dart';
import 'package:grahavani/astro/ephemeris/ephemeris.dart';
import 'package:grahavani/astro/time/julian.dart';
import 'package:grahavani/astro/transits.dart';

void main() {
  late Ephemeris eph;
  late Map<String, dynamic> ref;

  setUpAll(() {
    eph = Ephemeris.fromBytes(File('assets/data/ephemeris.bin').readAsBytesSync());
    ref = (jsonDecode(File('test/fixtures/reference.json').readAsStringSync())
        as Map<String, dynamic>)['transits'] as Map<String, dynamic>;
  });

  DateTime fromJd(num jd) => Julian.toUtc(jd.toDouble());

  test('sign changes of all nine grahas match Swiss Ephemeris', () {
    final ingresses = (ref['ingresses'] as Map).cast<String, dynamic>();
    var worst = Duration.zero;
    var count = 0;
    for (final e in ingresses.entries) {
      final g = Graha.values.firstWhere((x) => x.name == e.key);
      final moon = g == Graha.moon;
      final mine = Transits.ingresses(
        eph,
        g,
        moon ? DateTime.utc(2026, 11, 1) : DateTime.utc(2026, 1, 1),
        moon ? DateTime.utc(2027, 1, 1) : DateTime.utc(2028, 1, 1),
      );
      final theirs = (e.value as List).cast<List>();
      expect(mine.length, theirs.length, reason: '${e.key}: number of sign changes');
      for (var i = 0; i < mine.length; i++) {
        expect(mine[i].fromSign, theirs[i][1], reason: '${e.key} #$i from');
        expect(mine[i].toSign, theirs[i][2], reason: '${e.key} #$i to');
        final d = mine[i].at.difference(fromJd(theirs[i][0] as num)).abs();
        if (d > worst) worst = d;
        // Slow planets crawl near a boundary, so a few arcseconds of
        // ephemeris difference move the moment more for them.
        final tol = switch (g) {
          Graha.moon => const Duration(minutes: 1),
          Graha.jupiter || Graha.saturn || Graha.rahu => const Duration(hours: 3),
          _ => const Duration(minutes: 20),
        };
        expect(d, lessThan(tol), reason: '${e.key} #$i at ${mine[i].at}');
        count++;
      }
    }
    // ignore: avoid_print
    print('$count sign changes checked; worst difference $worst');
    expect(count, 131); // 24 Sun, 27 Moon, 30 Mercury, 27 Venus, 15 Mars, 5 Jupiter, 2 Saturn, 1 Rahu
  });

  test('new and full moons match Swiss Ephemeris to the minute', () {
    final theirs = (ref['lunations'] as List).cast<List>();
    final mine = Transits.lunations(eph, DateTime.utc(2026, 1, 1), DateTime.utc(2028, 1, 1));
    expect(mine.length, theirs.length);
    for (var i = 0; i < mine.length; i++) {
      expect(mine[i].kind, theirs[i][1] == 'full' ? LunationKind.fullMoon : LunationKind.newMoon);
      expect(mine[i].at.difference(fromJd(theirs[i][0] as num)).abs(), lessThan(const Duration(minutes: 2)),
          reason: 'lunation #$i');
    }
    // About 25 of each in two years.
    expect(mine.where((l) => l.kind == LunationKind.fullMoon).length, inInclusiveRange(24, 26));
  });

  test('known events: Jupiter into Cancer in June 2026, Saturn into Aries in June 2027', () {
    final jup = Transits.ingresses(eph, Graha.jupiter, DateTime.utc(2026), DateTime.utc(2027));
    expect(jup.first.toSign, 3);
    expect(jup.first.at.year, 2026);
    expect(jup.first.at.month, 6);
    final sat = Transits.ingresses(eph, Graha.saturn, DateTime.utc(2027), DateTime.utc(2028));
    expect(sat.first.toSign, 0);
    expect(sat.first.at.month, 6);
    // Saturn steps back into Pisces later that year.
    expect(sat[1].backwards, isTrue);
  });

  test('signAt agrees with the scan', () {
    final i = Transits.ingresses(eph, Graha.sun, DateTime.utc(2026, 4, 1), DateTime.utc(2026, 5, 1)).single;
    expect(Transits.signAt(eph, Graha.sun, i.at.subtract(const Duration(minutes: 5))), i.fromSign);
    expect(Transits.signAt(eph, Graha.sun, i.at.add(const Duration(minutes: 5))), i.toSign);
    // Sidereal Sun enters Aries in mid-April (Mesha Sankranti).
    expect(i.toSign, 0);
    expect(i.at.day, inInclusiveRange(13, 15));
  });

  test('an empty range finds nothing', () {
    expect(Transits.ingresses(eph, Graha.mars, DateTime.utc(2026, 5), DateTime.utc(2026, 4)), isEmpty);
    expect(Transits.lunations(eph, DateTime.utc(2026, 5), DateTime.utc(2026, 5)), isEmpty);
  });
}
