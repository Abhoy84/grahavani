import 'time/julian.dart';

/// Lahiri (Chitrapaksha) ayanamsa, the official Indian standard.
///
/// Anchored to the Indian Calendar Reform Committee value at 1956-09-22
/// (mean ayanamsa 23.245524743 deg) and advanced with the IAU 2006 general
/// precession in longitude. This is the MEAN ayanamsa (no nutation), matching
/// how positions in this engine are referred to the mean equinox of date.
abstract final class Lahiri {
  static const _anchorJd = 2435553.5;
  static const _anchorValue = 23.245524743;

  /// IAU 2006 accumulated precession in longitude, arcseconds.
  static double _precessionArcsec(double t) =>
      5028.796195 * t +
      1.1054348 * t * t +
      0.00007964 * t * t * t -
      0.000023857 * t * t * t * t -
      0.0000000383 * t * t * t * t * t;

  /// Ayanamsa in degrees at [jd] (UT).
  static double at(double jd) {
    final delta = _precessionArcsec(Julian.centuries(jd)) -
        _precessionArcsec(Julian.centuries(_anchorJd));
    return _anchorValue + delta / 3600.0;
  }

  /// Rate of change in degrees per day (about 0.0000386).
  static double ratePerDay(double jd) => at(jd + 0.5) - at(jd - 0.5);
}
