import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/astro/ephemeris/ephemeris.dart';
import 'package:grahavani/astro/kundli.dart';
import 'package:grahavani/astro/milan.dart';

void main() {
  late List<Kundli> charts;
  late Kundli kolkata1990;

  setUpAll(() {
    final eph = Ephemeris.fromBytes(File('assets/data/ephemeris.bin').readAsBytesSync());
    final ref = (jsonDecode(File('test/fixtures/reference.json').readAsStringSync())
        as Map<String, dynamic>)['charts'] as List;
    charts = [
      for (final c in ref.cast<Map<String, dynamic>>())
        KundliBuilder(eph).build(
          birthUtc: DateTime.parse('${c['utc']}Z'),
          latitude: (c['lat'] as num).toDouble(),
          longitudeEast: (c['lon'] as num).toDouble(),
        ),
    ];
    kolkata1990 = charts.first;
  });

  test('two identical charts score 28: everything but Nadi, which is the same', () {
    final r = MilanResult.of(boy: kolkata1990, girl: kolkata1990);
    expect({for (final k in r.kootas) k.name: k.score}, {
      'Varna': 1, 'Vashya': 2, 'Tara': 3, 'Yoni': 4,
      'Graha Maitri': 5, 'Gana': 6, 'Bhakoot': 7, 'Nadi': 0,
    });
    expect(r.total, 28);
    expect(r.nadiDosha, isTrue);
    // Same rashi, nakshatra and pada: no classical exception applies.
    expect(r.nadiCancelled, isFalse);
    expect(r.verdict, MilanVerdict.good);
    expect(r.manglikMatched, isTrue);
  });

  test('maximum points add up to 36', () {
    final r = MilanResult.of(boy: kolkata1990, girl: charts[1]);
    expect(r.kootas.map((k) => k.max).reduce((a, b) => a + b), MilanResult.maxTotal);
    expect(r.kootas.map((k) => k.name).toList(), [
      'Varna', 'Vashya', 'Tara', 'Yoni', 'Graha Maitri', 'Gana', 'Bhakoot', 'Nadi',
    ]);
  });

  test('every ordered pair of 12 charts stays within each koota maximum', () {
    for (final boy in charts) {
      for (final girl in charts) {
        final r = MilanResult.of(boy: boy, girl: girl);
        for (final k in r.kootas) {
          expect(k.score, inInclusiveRange(0, k.max), reason: k.name);
        }
        expect(r.total, inInclusiveRange(0, 36));
      }
    }
  });

  test('Tara, Bhakoot and Nadi do not depend on who is boy and who is girl', () {
    double score(MilanResult r, String name) => r.kootas.firstWhere((k) => k.name == name).score;
    for (final a in charts) {
      for (final b in charts) {
        final ab = MilanResult.of(boy: a, girl: b);
        final ba = MilanResult.of(boy: b, girl: a);
        for (final n in ['Tara', 'Bhakoot', 'Nadi']) {
          expect(score(ab, n), score(ba, n), reason: n);
        }
      }
    }
  });

  test('verdict bands: below 18, 18-24, 25-32, above 32', () {
    // Walk every chart pair and check the verdict matches the total.
    for (final boy in charts) {
      for (final girl in charts) {
        final r = MilanResult.of(boy: boy, girl: girl);
        final expected = r.total < 18
            ? MilanVerdict.notRecommended
            : r.total <= 24
                ? MilanVerdict.average
                : r.total <= 32
                    ? MilanVerdict.good
                    : MilanVerdict.excellent;
        expect(r.verdict, expected);
      }
    }
  });

  test('yoni table: same animal 4, sworn enemies 0, symmetric', () {
    final t = MilanResult.yoniScores;
    expect(t.length, 14);
    for (var i = 0; i < 14; i++) {
      expect(t[i].length, 14);
      expect(t[i][i], 4, reason: 'diagonal $i');
      for (var j = 0; j < 14; j++) {
        expect(t[i][j], t[j][i], reason: 'symmetry $i,$j');
      }
    }
    // Horse-Buffalo, Elephant-Lion, Sheep-Monkey, Serpent-Mongoose,
    // Dog-Deer, Cat-Rat, Cow-Tiger.
    for (final (a, b) in [(0, 8), (1, 13), (2, 11), (3, 12), (4, 10), (5, 6), (7, 9)]) {
      expect(t[a][b], 0, reason: 'sworn enemies $a-$b');
    }
  });

  test('Manglik: Mars in 1, 2, 4, 7, 8 or 12 from Lagna (Moon when no birth time)', () {
    // Kolkata 12 May 1990: Mars is in the 6th from Lagna but the 4th from the Moon.
    final m = ManglikStatus.of(kolkata1990);
    expect(m.marsHouseLagna, 6);
    expect(m.marsHouseMoon, 4);
    expect(m.fromLagna, isFalse);
    expect(m.fromMoon, isTrue);
    expect(m.isManglik, isFalse, reason: 'Lagna decides when the birth time is known');
    expect(m.mild, isTrue);
    expect(ManglikStatus.houses, {1, 2, 4, 7, 8, 12});
  });
}
