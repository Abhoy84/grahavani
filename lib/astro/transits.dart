import 'dart:math' as math;

import 'astro_math.dart';
import 'ayanamsa.dart';
import 'constants.dart';
import 'ephemeris/ephemeris.dart';
import 'time/julian.dart';

/// A planet moving from one sidereal sign into the next (or back, when
/// retrograde).
class Ingress {
  const Ingress({required this.graha, required this.at, required this.fromSign, required this.toSign});

  final Graha graha;
  final DateTime at; // UTC
  final int fromSign;
  final int toSign;

  /// True when the planet moved back into the previous sign.
  bool get backwards => (fromSign - toSign + 12) % 12 == 1;
}

enum LunationKind { newMoon, fullMoon }

class Lunation {
  const Lunation(this.kind, this.at);

  final LunationKind kind;
  final DateTime at; // UTC
}

/// Finds when planets change sign, and new and full moons, by stepping
/// through time and narrowing each change down to well under a minute.
abstract final class Transits {
  /// Sidereal (Lahiri) longitude of [g] at [jd].
  static double sidereal(Ephemeris e, Graha g, double jd) =>
      AstroMath.norm360(e.tropical(g, jd).longitude - Lahiri.at(jd));

  static int signAt(Ephemeris e, Graha g, DateTime utc) =>
      (sidereal(e, g, Julian.fromUtc(utc)) / 30).floor() % 12;

  /// Largest step that can never skip a sign change for [g].
  static double _step(Graha g) => switch (g) {
        Graha.moon => 0.25,
        Graha.mercury || Graha.venus || Graha.sun || Graha.mars => 1.0,
        _ => 2.0,
      };

  /// Sign changes of [g] between [from] and [to], in order.
  static List<Ingress> ingresses(Ephemeris e, Graha g, DateTime from, DateTime to) {
    final jd0 = math.max(Julian.fromUtc(from), e.jdStart);
    final jd1 = math.min(Julian.fromUtc(to), e.jdEnd);
    int sign(double jd) => (sidereal(e, g, jd) / 30).floor() % 12;
    final out = <Ingress>[];
    if (jd1 <= jd0) return out;
    final step = _step(g);
    var prevJd = jd0;
    var prev = sign(jd0);
    while (prevJd < jd1) {
      final jd = math.min(prevJd + step, jd1);
      final s = sign(jd);
      if (s != prev) {
        var lo = prevJd, hi = jd;
        for (var i = 0; i < 40; i++) {
          final mid = (lo + hi) / 2;
          if (sign(mid) == prev) {
            lo = mid;
          } else {
            hi = mid;
          }
        }
        out.add(Ingress(graha: g, at: Julian.toUtc(hi), fromSign: prev, toSign: s));
        prev = s;
      }
      prevJd = jd;
    }
    return out;
  }

  /// New and full moons between [from] and [to], in order.
  static List<Lunation> lunations(Ephemeris e, DateTime from, DateTime to) {
    final jd0 = math.max(Julian.fromUtc(from), e.jdStart);
    final jd1 = math.min(Julian.fromUtc(to), e.jdEnd);
    double elong(double jd) =>
        AstroMath.norm360(sidereal(e, Graha.moon, jd) - sidereal(e, Graha.sun, jd));
    // 0 from new moon to full moon, 1 from full moon to new moon.
    int half(double jd) => elong(jd) < 180 ? 0 : 1;
    final out = <Lunation>[];
    if (jd1 <= jd0) return out;
    var prevJd = jd0;
    var prev = half(jd0);
    while (prevJd < jd1) {
      final jd = math.min(prevJd + 0.5, jd1);
      final h = half(jd);
      if (h != prev) {
        var lo = prevJd, hi = jd;
        for (var i = 0; i < 40; i++) {
          final mid = (lo + hi) / 2;
          if (half(mid) == prev) {
            lo = mid;
          } else {
            hi = mid;
          }
        }
        out.add(Lunation(h == 1 ? LunationKind.fullMoon : LunationKind.newMoon, Julian.toUtc(hi)));
        prev = h;
      }
      prevJd = jd;
    }
    return out;
  }
}
