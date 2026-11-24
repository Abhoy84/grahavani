/// Julian Day helpers. The engine treats UTC as UT (they differ by < 0.9 s).
abstract final class Julian {
  static const j2000 = 2451545.0;
  static const _unixEpochJd = 2440587.5;

  /// Julian Day (UT) for a UTC [DateTime].
  static double fromUtc(DateTime utc) {
    assert(utc.isUtc, 'Julian.fromUtc needs a UTC DateTime');
    return utc.microsecondsSinceEpoch / 86400000000.0 + _unixEpochJd;
  }

  /// UTC [DateTime] for a Julian Day (UT), rounded to the microsecond.
  static DateTime toUtc(double jd) => DateTime.fromMicrosecondsSinceEpoch(
        ((jd - _unixEpochJd) * 86400000000.0).round(),
        isUtc: true,
      );

  /// Julian centuries since J2000.0.
  static double centuries(double jd) => (jd - j2000) / 36525.0;
}
