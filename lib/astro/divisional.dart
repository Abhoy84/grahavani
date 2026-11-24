/// Divisional (varga) charts. Version 1 ships the Navamsa (D9).
abstract final class Divisional {
  /// Navamsa sign (0..11) for a sidereal longitude.
  ///
  /// Each sign is split into nine parts of 3°20'. Counting through the zodiac
  /// continuously (9 per sign) gives: movable signs start from themselves,
  /// fixed signs from the 9th sign, dual signs from the 5th - the classical rule.
  static int navamsaSign(double siderealLongitude) {
    final n = (siderealLongitude * 9.0 / 30.0).floor();
    return n % 12;
  }
}
