import 'astro_math.dart';
import 'ascendant.dart';
import 'ayanamsa.dart';
import 'constants.dart';
import 'dasha.dart';
import 'dignity.dart';
import 'divisional.dart';
import 'ephemeris/ephemeris.dart';
import 'time/julian.dart';

/// A graha placed in the sidereal zodiac.
class PlanetPosition {
  const PlanetPosition({
    required this.graha,
    required this.longitude,
    required this.speed,
    required this.sign,
    required this.degreeInSign,
    required this.nakshatra,
    required this.pada,
    required this.house,
    required this.dignity,
    required this.combust,
    required this.navamsaSign,
  });

  final Graha graha;

  /// Sidereal (Lahiri) longitude, 0..360.
  final double longitude;

  /// Degrees per day; negative means retrograde.
  final double speed;

  /// Rashi index 0..11 (0 = Aries).
  final int sign;
  final double degreeInSign;

  /// Nakshatra index 0..26 and pada 1..4.
  final int nakshatra;
  final int pada;

  /// Whole-sign house 1..12 from the Lagna, or null when birth time is unknown.
  final int? house;
  final Dignity? dignity;
  final bool combust;
  final int navamsaSign;

  bool get retrograde => speed < 0;

  String get signName => Rashi.names[sign];
  String get nakshatraName => Nakshatra.names[nakshatra];
  Graha get signLord => Rashi.lords[sign];
  Graha get nakshatraLord => Nakshatra.lord(nakshatra);
}

/// Everything calculated for one birth.
class Kundli {
  Kundli({
    required this.birthUtc,
    required this.julianDay,
    required this.ayanamsa,
    required this.lagnaLongitude,
    required this.planets,
    required this.dasha,
    required this.hasBirthTime,
  });

  final DateTime birthUtc;
  final double julianDay;

  /// Lahiri ayanamsa in degrees at birth.
  final double ayanamsa;

  /// Sidereal ascendant longitude, or null if the birth time is unknown.
  final double? lagnaLongitude;

  /// All nine grahas in [Graha] order.
  final List<PlanetPosition> planets;
  final VimshottariDasha dasha;
  final bool hasBirthTime;

  PlanetPosition planet(Graha g) => planets[g.index];

  PlanetPosition get moon => planet(Graha.moon);
  PlanetPosition get sun => planet(Graha.sun);

  /// Lagna rashi index 0..11, or null.
  int? get lagnaSign => lagnaLongitude == null ? null : (lagnaLongitude! / 30).floor();
  double? get lagnaDegreeInSign =>
      lagnaLongitude == null ? null : lagnaLongitude! % 30.0;
  int? get lagnaNakshatra =>
      lagnaLongitude == null ? null : (lagnaLongitude! / Nakshatra.span).floor();
  int? get lagnaNavamsaSign =>
      lagnaLongitude == null ? null : Divisional.navamsaSign(lagnaLongitude!);

  /// Sign (0..11) of whole-sign house [house] (1..12), or null without Lagna.
  int? signOfHouse(int house) => lagnaSign == null ? null : (lagnaSign! + house - 1) % 12;

  /// Grahas in the whole-sign house [house] (1..12) from the Lagna.
  List<PlanetPosition> planetsInHouse(int house) =>
      planets.where((p) => p.house == house).toList();

  /// House (1..12) counted from the Moon sign, for the Chandra Lagna chart.
  int houseFromMoon(PlanetPosition p) => (p.sign - moon.sign + 12) % 12 + 1;
}

/// Builds a [Kundli] from the birth instant and place.
class KundliBuilder {
  const KundliBuilder(this.ephemeris);

  final Ephemeris ephemeris;

  /// [birthUtc] must be a UTC [DateTime]. [longitudeEast] is positive east.
  /// When [hasBirthTime] is false the Lagna and houses are omitted.
  Kundli build({
    required DateTime birthUtc,
    required double latitude,
    required double longitudeEast,
    bool hasBirthTime = true,
  }) {
    final jd = Julian.fromUtc(birthUtc);
    final ayanamsa = Lahiri.at(jd);
    final ayanamsaRate = Lahiri.ratePerDay(jd);

    double? lagna;
    if (hasBirthTime) {
      lagna = Ascendant.sidereal(jd, latitude, longitudeEast);
    }
    final lagnaSign = lagna == null ? null : (lagna / 30).floor();

    final sunSid = AstroMath.norm360(ephemeris.tropical(Graha.sun, jd).longitude - ayanamsa);

    final planets = <PlanetPosition>[];
    for (final g in Graha.values) {
      final t = ephemeris.tropical(g, jd);
      final lon = AstroMath.norm360(t.longitude - ayanamsa);
      final speed = t.speed - ayanamsaRate;
      final sign = (lon / 30).floor();
      final nak = (lon / Nakshatra.span).floor();
      final pada = ((lon % Nakshatra.span) / Nakshatra.padaSpan).floor() + 1;

      final orb = DignityTable.combustionOrb(g, retrograde: speed < 0);
      planets.add(PlanetPosition(
        graha: g,
        longitude: lon,
        speed: speed,
        sign: sign,
        degreeInSign: lon % 30.0,
        nakshatra: nak,
        pada: pada.clamp(1, 4),
        house: lagnaSign == null ? null : (sign - lagnaSign + 12) % 12 + 1,
        dignity: DignityTable.of(g, sign),
        combust: orb != null && AstroMath.separation(lon, sunSid) < orb,
        navamsaSign: Divisional.navamsaSign(lon),
      ));
    }

    final moonLon = planets[Graha.moon.index].longitude;
    return Kundli(
      birthUtc: birthUtc,
      julianDay: jd,
      ayanamsa: ayanamsa,
      lagnaLongitude: lagna,
      planets: List.unmodifiable(planets),
      dasha: VimshottariDasha(birthUtc: birthUtc, moonLongitude: moonLon),
      hasBirthTime: hasBirthTime,
    );
  }
}
