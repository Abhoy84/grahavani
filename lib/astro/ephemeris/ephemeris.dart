import 'dart:typed_data';

import '../astro_math.dart';
import '../constants.dart';
import '../time/julian.dart';
import 'lunar_node.dart';

/// Thrown when a date is outside the range covered by the ephemeris file.
class EphemerisRangeException implements Exception {
  EphemerisRangeException(this.jd, this.jdStart, this.jdEnd);

  final double jd;
  final double jdStart;
  final double jdEnd;

  @override
  String toString() => 'Date is outside the supported range '
      '${Julian.toUtc(jdStart).year}-${Julian.toUtc(jdEnd).year}.';
}

/// Geocentric tropical longitude (mean equinox of date) and daily speed.
typedef LongitudeSpeed = ({double longitude, double speed});

/// Reads the compact Chebyshev ephemeris produced by tools/gen_ephemeris.py
/// (JPL DE440s, public domain) and evaluates Sun, Moon and planet longitudes.
///
/// Values are apparent geocentric ecliptic longitudes referred to the MEAN
/// equinox of date (no nutation), in degrees - the convention for Vedic
/// sidereal positions. Rahu/Ketu come from the mean lunar node formula.
class Ephemeris {
  Ephemeris._(this._data, this.jdStart, this.jdEnd, this._tracks);

  final ByteData _data;

  /// First and last Julian Day (UT) covered.
  final double jdStart;
  final double jdEnd;
  final Map<int, _Track> _tracks;

  /// Parses the binary ephemeris file.
  factory Ephemeris.fromBytes(Uint8List bytes) {
    final d = ByteData.sublistView(bytes);
    if (bytes.length < 28 ||
        String.fromCharCodes(bytes.sublist(0, 4)) != 'GVEP' ||
        d.getUint32(4, Endian.little) != 1) {
      throw const FormatException('Not a valid ephemeris file');
    }
    final jdStart = d.getFloat64(8, Endian.little);
    final jdEnd = d.getFloat64(16, Endian.little);
    final n = d.getUint32(24, Endian.little);
    final tracks = <int, _Track>{};
    var p = 28;
    for (var i = 0; i < n; i++) {
      final id = d.getUint32(p, Endian.little);
      tracks[id] = _Track(
        segDays: d.getFloat64(p + 4, Endian.little),
        nCoef: d.getUint32(p + 12, Endian.little),
        nSeg: d.getUint32(p + 16, Endian.little),
        dataOffset: d.getUint32(p + 20, Endian.little),
      );
      p += 24;
    }
    return Ephemeris._(d, jdStart, jdEnd, tracks);
  }

  bool covers(double jd) => jd >= jdStart && jd <= jdEnd;

  /// Tropical longitude (0..360) and speed (deg/day) of [g] at [jd] (UT).
  LongitudeSpeed tropical(Graha g, double jd) {
    if (!covers(jd)) throw EphemerisRangeException(jd, jdStart, jdEnd);
    switch (g) {
      case Graha.rahu:
        return MeanNode.rahu(jd);
      case Graha.ketu:
        final r = MeanNode.rahu(jd);
        return (longitude: AstroMath.norm360(r.longitude + 180.0), speed: r.speed);
      default:
        return _evaluate(_trackId(g), jd);
    }
  }

  static int _trackId(Graha g) => switch (g) {
        Graha.sun => 0,
        Graha.moon => 1,
        Graha.mercury => 2,
        Graha.venus => 3,
        Graha.mars => 4,
        Graha.jupiter => 5,
        Graha.saturn => 6,
        _ => throw ArgumentError('No ephemeris track for $g'),
      };

  LongitudeSpeed _evaluate(int id, double jd) {
    final t = _tracks[id]!;
    final rel = jd - jdStart;
    var seg = (rel / t.segDays).floor();
    if (seg >= t.nSeg) seg = t.nSeg - 1;
    final half = t.segDays / 2.0;
    final x = (rel - (seg + 0.5) * t.segDays) / half;

    final n = t.nCoef;
    final base = t.dataOffset + seg * t.recordSize;
    // Chebyshev polynomials T_k(x) and U_k(x) by recurrence.
    var tPrev = 1.0, tCur = x; // T0, T1
    var uPrev = 1.0, uCur = 2.0 * x; // U0, U1
    var value = _data.getFloat64(base, Endian.little); // c0 * T0
    var deriv = 0.0;
    for (var k = 1; k < n; k++) {
      final c = _data.getFloat32(base + 8 + (k - 1) * 4, Endian.little);
      value += c * tCur;
      deriv += c * k * uPrev; // d/dx T_k = k * U_{k-1}
      final tNext = 2.0 * x * tCur - tPrev;
      tPrev = tCur;
      tCur = tNext;
      final uNext = 2.0 * x * uCur - uPrev;
      uPrev = uCur;
      uCur = uNext;
    }
    return (longitude: AstroMath.norm360(value), speed: deriv / half);
  }
}

class _Track {
  const _Track({
    required this.segDays,
    required this.nCoef,
    required this.nSeg,
    required this.dataOffset,
  });

  final double segDays;
  final int nCoef;
  final int nSeg;
  final int dataOffset;

  /// One f64 plus (nCoef - 1) f32 values.
  int get recordSize => 8 + 4 * (nCoef - 1);
}
