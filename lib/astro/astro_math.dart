import 'dart:math' as math;

/// Angle helpers. All angles are degrees unless the name says otherwise.
abstract final class AstroMath {
  static const degToRad = math.pi / 180.0;
  static const radToDeg = 180.0 / math.pi;

  /// Normalises to [0, 360).
  static double norm360(double d) {
    final r = d % 360.0;
    return r < 0 ? r + 360.0 : r;
  }

  /// Normalises to [-180, 180).
  static double norm180(double d) {
    final r = norm360(d);
    return r >= 180.0 ? r - 360.0 : r;
  }

  /// Smallest absolute separation between two longitudes, 0..180.
  static double separation(double a, double b) => norm180(a - b).abs();

  static double sinD(double d) => math.sin(d * degToRad);
  static double cosD(double d) => math.cos(d * degToRad);
  static double tanD(double d) => math.tan(d * degToRad);
}
