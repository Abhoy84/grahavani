import 'package:grahavani/astro/astro_math.dart';
import 'package:grahavani/astro/constants.dart';
import 'package:grahavani/astro/dasha.dart';
import 'package:grahavani/astro/kundli.dart';

/// Builds a [Kundli] with chosen planet positions, for testing rules that
/// depend only on where the planets are.
///
/// [longitudes] are sidereal degrees; grahas left out get a neutral default.
/// Ketu defaults to Rahu + 180. A null [lagnaSign] means the birth time is
/// unknown (no Lagna, no houses).
Kundli syntheticKundli({
  Map<Graha, double> longitudes = const {},
  int? lagnaSign = 0,
  DateTime? birthUtc,
}) {
  final lon = <Graha, double>{
    for (final g in Graha.values) g: 100.0 + g.index * 10.0,
    ...longitudes,
  };
  if (!longitudes.containsKey(Graha.ketu)) {
    lon[Graha.ketu] = AstroMath.norm360(lon[Graha.rahu]! + 180);
  }
  final birth = birthUtc ?? DateTime.utc(2000, 1, 1, 12);

  final planets = [
    for (final g in Graha.values)
      () {
        final l = AstroMath.norm360(lon[g]!);
        final sign = (l / 30).floor();
        return PlanetPosition(
          graha: g,
          longitude: l,
          speed: g.isNode ? -0.05 : 1.0,
          sign: sign,
          degreeInSign: l % 30,
          nakshatra: (l / Nakshatra.span).floor(),
          pada: 1,
          house: lagnaSign == null ? null : (sign - lagnaSign + 12) % 12 + 1,
          dignity: null,
          combust: false,
          navamsaSign: 0,
        );
      }(),
  ];

  return Kundli(
    birthUtc: birth,
    julianDay: 2451545.0,
    ayanamsa: 24.0,
    lagnaLongitude: lagnaSign == null ? null : lagnaSign * 30 + 10.0,
    planets: planets,
    dasha: VimshottariDasha(birthUtc: birth, moonLongitude: lon[Graha.moon]!),
    hasBirthTime: lagnaSign != null,
  );
}

/// Longitude for sign index [sign] (0 = Aries) at [degree] within it.
double at(int sign, [double degree = 15]) => sign * 30.0 + degree;
