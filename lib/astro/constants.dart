/// The nine Vedic grahas, in the traditional order.
enum Graha {
  sun('Sun', 'Surya', 'Su'),
  moon('Moon', 'Chandra', 'Mo'),
  mars('Mars', 'Mangal', 'Ma'),
  mercury('Mercury', 'Budha', 'Me'),
  jupiter('Jupiter', 'Guru', 'Ju'),
  venus('Venus', 'Shukra', 'Ve'),
  saturn('Saturn', 'Shani', 'Sa'),
  rahu('Rahu', 'Rahu', 'Ra'),
  ketu('Ketu', 'Ketu', 'Ke');

  const Graha(this.label, this.vedicName, this.abbr);

  final String label;
  final String vedicName;
  final String abbr;

  bool get isNode => this == rahu || this == ketu;
}

/// The twelve rashis (signs), index 0 = Mesha (Aries).
abstract final class Rashi {
  static const names = [
    'Aries', 'Taurus', 'Gemini', 'Cancer', 'Leo', 'Virgo',
    'Libra', 'Scorpio', 'Sagittarius', 'Capricorn', 'Aquarius', 'Pisces',
  ];

  static const vedicNames = [
    'Mesha', 'Vrishabha', 'Mithuna', 'Karka', 'Simha', 'Kanya',
    'Tula', 'Vrishchika', 'Dhanu', 'Makara', 'Kumbha', 'Meena',
  ];

  /// Ruling graha of each sign.
  static const lords = [
    Graha.mars, Graha.venus, Graha.mercury, Graha.moon, Graha.sun, Graha.mercury,
    Graha.venus, Graha.mars, Graha.jupiter, Graha.saturn, Graha.saturn, Graha.jupiter,
  ];
}

/// The 27 nakshatras, each 13°20' wide, index 0 = Ashwini.
abstract final class Nakshatra {
  static const names = [
    'Ashwini', 'Bharani', 'Krittika', 'Rohini', 'Mrigashira', 'Ardra',
    'Punarvasu', 'Pushya', 'Ashlesha', 'Magha', 'Purva Phalguni', 'Uttara Phalguni',
    'Hasta', 'Chitra', 'Swati', 'Vishakha', 'Anuradha', 'Jyeshtha',
    'Mula', 'Purva Ashadha', 'Uttara Ashadha', 'Shravana', 'Dhanishta', 'Shatabhisha',
    'Purva Bhadrapada', 'Uttara Bhadrapada', 'Revati',
  ];

  /// Width of one nakshatra in degrees (13°20').
  static const span = 360.0 / 27.0;

  /// Width of one pada in degrees (3°20').
  static const padaSpan = span / 4.0;

  /// Vimshottari lord of nakshatra [index] (0..26).
  static Graha lord(int index) => VimshottariOrder.sequence[index % 9];
}

/// Vimshottari dasha order and lengths in years (total 120).
abstract final class VimshottariOrder {
  static const sequence = [
    Graha.ketu, Graha.venus, Graha.sun, Graha.moon, Graha.mars,
    Graha.rahu, Graha.jupiter, Graha.saturn, Graha.mercury,
  ];

  static const years = {
    Graha.ketu: 7.0,
    Graha.venus: 20.0,
    Graha.sun: 6.0,
    Graha.moon: 10.0,
    Graha.mars: 7.0,
    Graha.rahu: 18.0,
    Graha.jupiter: 16.0,
    Graha.saturn: 19.0,
    Graha.mercury: 17.0,
  };

  static const totalYears = 120.0;
}
