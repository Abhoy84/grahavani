import 'dart:math' as math;

import 'ascendant.dart';
import 'astro_math.dart';
import 'constants.dart';
import 'ephemeris/ephemeris.dart';
import 'time/julian.dart';

class SunTimes {
  const SunTimes({this.sunrise, this.sunset});

  /// UTC instants; null when the Sun does not rise or set that day (polar).
  final DateTime? sunrise;
  final DateTime? sunset;
}

/// Sunrise and sunset, for the Vedic day boundary (Vara) and Panchang.
///
/// Sun's upper limb on the horizon with standard refraction (altitude
/// -0.8333 degrees), as in most Panchang software.
abstract final class SunRiseSet {
  static const _siderealRate = 360.98564736629; // degrees per day
  static const _horizonAltitude = -0.8333;

  /// Sunrise and sunset of the civil local day that starts at
  /// [localMidnightUtc] (the UTC instant of local midnight).
  static SunTimes forDay({
    required Ephemeris ephemeris,
    required DateTime localMidnightUtc,
    required double latitude,
    required double longitudeEast,
  }) {
    final jdMidnight = Julian.fromUtc(localMidnightUtc);

    // Solar transit nearest to local noon.
    var jdTransit = jdMidnight + 0.5;
    for (var i = 0; i < 4; i++) {
      jdTransit -= _hourAngle(ephemeris, jdTransit, longitudeEast) / _siderealRate;
    }

    final dec = _declination(ephemeris, jdTransit);
    final cosH = (AstroMath.sinD(_horizonAltitude) - AstroMath.sinD(latitude) * AstroMath.sinD(dec)) /
        (AstroMath.cosD(latitude) * AstroMath.cosD(dec));
    if (cosH.abs() > 1.0) return const SunTimes(); // polar day or night

    double solve(double target, double start) {
      var jd = start;
      for (var i = 0; i < 6; i++) {
        final d = _declination(ephemeris, jd);
        final h = math.acos(((AstroMath.sinD(_horizonAltitude) -
                        AstroMath.sinD(latitude) * AstroMath.sinD(d)) /
                    (AstroMath.cosD(latitude) * AstroMath.cosD(d)))
                .clamp(-1.0, 1.0)) *
            AstroMath.radToDeg;
        final want = target < 0 ? -h : h;
        final have = _hourAngle(ephemeris, jd, longitudeEast);
        jd += AstroMath.norm180(want - have) / _siderealRate;
      }
      return jd;
    }

    final h0 = math.acos(cosH) * AstroMath.radToDeg;
    final rise = solve(-1, jdTransit - h0 / _siderealRate);
    final set = solve(1, jdTransit + h0 / _siderealRate);
    return SunTimes(sunrise: Julian.toUtc(rise), sunset: Julian.toUtc(set));
  }

  /// Local hour angle of the Sun in degrees (-180..180, 0 at transit).
  static double _hourAngle(Ephemeris e, double jd, double lonEast) {
    final ra = _rightAscensionDeclination(e, jd).$1;
    final lst = Ascendant.greenwichMeanSiderealDegrees(jd) + lonEast;
    return AstroMath.norm180(lst - ra);
  }

  static double _declination(Ephemeris e, double jd) =>
      _rightAscensionDeclination(e, jd).$2;

  static (double, double) _rightAscensionDeclination(Ephemeris e, double jd) {
    final lam = e.tropical(Graha.sun, jd).longitude * AstroMath.degToRad;
    final eps = Ascendant.meanObliquityDegrees(jd) * AstroMath.degToRad;
    final ra = math.atan2(math.cos(eps) * math.sin(lam), math.cos(lam)) * AstroMath.radToDeg;
    final dec = math.asin(math.sin(eps) * math.sin(lam)) * AstroMath.radToDeg;
    return (AstroMath.norm360(ra), dec);
  }
}
