import '../astro_math.dart';
import '../time/julian.dart';

/// Mean lunar node (Rahu), tropical longitude of date.
/// Meeus, Astronomical Algorithms, eq. 47.7. Ketu is Rahu + 180 degrees.
abstract final class MeanNode {
  static ({double longitude, double speed}) rahu(double jd) {
    final t = Julian.centuries(jd);
    final lon = 125.0445479 -
        1934.1362891 * t +
        0.0020754 * t * t +
        t * t * t / 467441.0 -
        t * t * t * t / 60616000.0;
    final rate = (-1934.1362891 + 2 * 0.0020754 * t + 3 * t * t / 467441.0) / 36525.0;
    return (longitude: AstroMath.norm360(lon), speed: rate);
  }
}
