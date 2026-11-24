import 'dart:math' as math;

import 'astro_math.dart';
import 'ayanamsa.dart';
import 'nutation.dart';
import 'time/julian.dart';

/// Sidereal time, obliquity and the ascendant (Lagna).
abstract final class Ascendant {
  /// Greenwich mean sidereal time in degrees (Meeus eq. 12.4), [jd] in UT.
  static double greenwichMeanSiderealDegrees(double jd) {
    final t = Julian.centuries(jd);
    return AstroMath.norm360(280.46061837 +
        360.98564736629 * (jd - Julian.j2000) +
        0.000387933 * t * t -
        t * t * t / 38710000.0);
  }

  /// Mean obliquity of the ecliptic in degrees (IAU 2006).
  static double meanObliquityDegrees(double jd) {
    final t = Julian.centuries(jd);
    final arcsec =
        84381.406 - 46.836769 * t - 0.0001831 * t * t + 0.00200340 * t * t * t;
    return arcsec / 3600.0;
  }

  /// Ascendant on the TRUE equator and ecliptic of date (apparent sidereal
  /// time and true obliquity), in degrees. Longitude east positive.
  static double tropicalTrue(double jd, double latitude, double longitudeEast) {
    final nut = Nutation.at(jd);
    final eps = meanObliquityDegrees(jd) + nut.dEpsilon;
    final gast = greenwichMeanSiderealDegrees(jd) +
        nut.dPsi * math.cos(eps * AstroMath.degToRad);
    final ramc = AstroMath.norm360(gast + longitudeEast) * AstroMath.degToRad;
    final phi = latitude * AstroMath.degToRad;
    final epsRad = eps * AstroMath.degToRad;
    final y = math.cos(ramc);
    final x = -(math.sin(ramc) * math.cos(epsRad) + math.tan(phi) * math.sin(epsRad));
    return AstroMath.norm360(math.atan2(y, x) * AstroMath.radToDeg);
  }

  /// Sidereal (Lahiri) ascendant in degrees.
  ///
  /// Positions in this engine are referred to the mean equinox of date, so the
  /// nutation in longitude is removed along with the mean ayanamsa - the same
  /// convention used for the planets.
  static double sidereal(double jd, double latitude, double longitudeEast) {
    final dPsi = Nutation.at(jd).dPsi;
    return AstroMath.norm360(
        tropicalTrue(jd, latitude, longitudeEast) - dPsi - Lahiri.at(jd));
  }
}
