import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/astro/divisional.dart';

void main() {
  // Signs: 0 Aries, 1 Taurus, 2 Gemini, 3 Cancer, 4 Leo, 5 Virgo, 6 Libra,
  // 7 Scorpio, 8 Sagittarius, 9 Capricorn, 10 Aquarius, 11 Pisces.
  double at(int sign, double degree) => sign * 30 + degree;

  // Cases worked out by hand from the rules in Brihat Parashara Hora Shastra.
  final cases = <Varga, List<(int, double, int)>>{
    Varga.d1: [(0, 10, 0), (11, 29.9, 11)],
    Varga.d2: [(0, 10, 4), (0, 20, 3), (1, 10, 3), (1, 20, 4)],
    Varga.d3: [(0, 5, 0), (0, 15, 4), (0, 25, 8), (1, 5, 1), (11, 25, 7)],
    Varga.d4: [(3, 10, 6), (0, 29, 9)],
    Varga.d7: [(0, 0, 0), (0, 29, 6), (1, 0, 7), (1, 29, 1)],
    Varga.d9: [(0, 0, 0), (1, 0, 9), (2, 0, 6), (3, 29.9, 11)],
    Varga.d10: [(0, 0, 0), (0, 29.9, 9), (1, 0, 9), (1, 29.9, 6)],
    Varga.d12: [(2, 29, 1), (0, 2.4, 0), (0, 2.6, 1)],
    Varga.d16: [(0, 29.9, 3), (1, 0, 4), (2, 0, 8)],
    Varga.d20: [(0, 0, 0), (1, 0, 8), (2, 0, 4)],
    Varga.d24: [(0, 0, 4), (1, 0, 3), (0, 29.9, 3)],
    Varga.d27: [(0, 0, 0), (1, 0, 3), (2, 0, 6), (3, 0, 9), (4, 0, 0)],
    Varga.d30: [
      (0, 3, 0), (0, 7, 10), (0, 12, 8), (0, 20, 2), (0, 27, 6), //
      (1, 3, 1), (1, 8, 5), (1, 15, 11), (1, 22, 9), (1, 28, 7),
    ],
    Varga.d40: [(0, 0, 0), (1, 0, 6), (0, 29.9, 3)],
    Varga.d45: [(4, 0, 4), (5, 0, 8), (0, 0, 0), (0, 29.9, 8)],
    Varga.d60: [(0, 0.25, 0), (0, 0.75, 1), (1, 29.9, 0)],
  };

  for (final v in Varga.values) {
    test('${v.code} ${v.name}', () {
      for (final (sign, degree, want) in cases[v]!) {
        expect(v.signOf(at(sign, degree)), want, reason: '${v.code} of sign $sign at $degree°');
      }
    });
  }

  test('the 16 charts of the Shodashvarga', () {
    expect(Varga.values.map((v) => v.parts), [1, 2, 3, 4, 7, 9, 10, 12, 16, 20, 24, 27, 30, 40, 45, 60]);
  });

  test('D9 is the same as counting navamsas through the zodiac', () {
    final r = Random(9);
    for (var i = 0; i < 5000; i++) {
      final lon = r.nextDouble() * 360;
      expect(Varga.d9.signOf(lon), (lon * 9 / 30).floor() % 12);
      expect(Divisional.navamsaSign(lon), Varga.d9.signOf(lon));
    }
  });

  test('equal parts move one sign at a time through each sign', () {
    const step = {Varga.d3: 4, Varga.d4: 3};
    for (final v in Varga.values) {
      if (v == Varga.d1 || v == Varga.d2 || v == Varga.d30) continue;
      for (var s = 0; s < 12; s++) {
        for (var p = 1; p < v.parts; p++) {
          final before = v.signOf(at(s, (p - 0.5) * 30 / v.parts));
          final after = v.signOf(at(s, (p + 0.5) * 30 / v.parts));
          expect((after - before) % 12, step[v] ?? 1, reason: '${v.code} sign $s part $p');
        }
      }
    }
  });

  test('Hora uses only Cancer and Leo; Trimsamsa never does', () {
    final r = Random(2);
    for (var i = 0; i < 3000; i++) {
      final lon = r.nextDouble() * 360;
      expect(Varga.d2.signOf(lon), anyOf(3, 4));
      expect(Varga.d30.signOf(lon), isNot(anyOf(3, 4)));
    }
  });

  test('degree within the varga sign', () {
    expect(Varga.d1.degreeOf(at(4, 12.5)), closeTo(12.5, 1e-9));
    expect(Varga.d9.degreeOf(at(0, 3.5)), closeTo(1.5, 1e-9)); // 3.5 * 9 = 31.5
    expect(Varga.d60.degreeOf(at(2, 0.75)), closeTo(15, 1e-9));
  });

  test('wraps negative and large longitudes', () {
    expect(Varga.d9.signOf(-1), Varga.d9.signOf(359));
    expect(Varga.d10.signOf(725), Varga.d10.signOf(5));
  });

  test('how exact the birth time must be', () {
    expect(Varga.d60.lagnaMinutes, 2);
    expect(Varga.d9.lagnaMinutes, 13);
    expect(Varga.d30.lagnaMinutes, 20);
  });
}
