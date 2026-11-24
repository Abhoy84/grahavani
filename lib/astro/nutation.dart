import 'dart:math' as math;

import 'astro_math.dart';
import 'time/julian.dart';

/// Nutation in longitude and obliquity, in degrees.
typedef NutationAngles = ({double dPsi, double dEpsilon});

/// Low-accuracy nutation (Meeus, Astronomical Algorithms ch. 22): about 0.5
/// arcsecond in longitude, 0.1 in obliquity - plenty for the ascendant.
abstract final class Nutation {
  static NutationAngles at(double jd) {
    final t = Julian.centuries(jd);
    final omega = (125.04452 - 1934.136261 * t) * AstroMath.degToRad;
    final sunL = (280.4665 + 36000.7698 * t) * AstroMath.degToRad;
    final moonL = (218.3165 + 481267.8813 * t) * AstroMath.degToRad;

    final dPsi = -17.20 * math.sin(omega) -
        1.32 * math.sin(2 * sunL) -
        0.23 * math.sin(2 * moonL) +
        0.21 * math.sin(2 * omega);
    final dEps = 9.20 * math.cos(omega) +
        0.57 * math.cos(2 * sunL) +
        0.10 * math.cos(2 * moonL) -
        0.09 * math.cos(2 * omega);
    return (dPsi: dPsi / 3600.0, dEpsilon: dEps / 3600.0);
  }
}
