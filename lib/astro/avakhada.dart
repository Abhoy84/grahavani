import 'constants.dart';

/// Avakhada Chakra: the traditional birth attributes derived from the Moon's
/// rashi and nakshatra. These also feed Kundli Milan (Phase 5).
class Avakhada {
  const Avakhada({
    required this.varna,
    required this.vashya,
    required this.yoni,
    required this.gana,
    required this.nadi,
    required this.tatva,
    required this.rashiLord,
    required this.nakshatraLord,
  });

  final String varna;
  final String vashya;
  final String yoni;
  final String gana;
  final String nadi;
  final String tatva;
  final Graha rashiLord;
  final Graha nakshatraLord;

  /// [moonSign] 0..11, [moonDegreeInSign] 0..30, [nakshatra] 0..26.
  factory Avakhada.of({
    required int moonSign,
    required double moonDegreeInSign,
    required int nakshatra,
  }) =>
      Avakhada(
        varna: _varnaOf(moonSign),
        vashya: _vashyaOf(moonSign, moonDegreeInSign),
        yoni: _yoni[nakshatra],
        gana: _ganaOf(nakshatra),
        nadi: _nadi[nakshatra % 6],
        tatva: _tatva[moonSign % 4],
        rashiLord: Rashi.lords[moonSign],
        nakshatraLord: Nakshatra.lord(nakshatra),
      );

  /// Water signs Brahmin, fire Kshatriya, earth Vaishya, air Shudra.
  static String _varnaOf(int sign) => switch (sign % 4) {
        0 => 'Kshatriya', // Aries, Leo, Sagittarius (fire)
        1 => 'Vaishya', // Taurus, Virgo, Capricorn (earth)
        2 => 'Shudra', // Gemini, Libra, Aquarius (air)
        _ => 'Brahmin', // Cancer, Scorpio, Pisces (water)
      };

  static const _tatva = ['Fire', 'Earth', 'Air', 'Water'];

  /// Sagittarius and Capricorn change vashya halfway through the sign.
  static String _vashyaOf(int sign, double degree) => switch (sign) {
        0 || 1 => 'Chatushpada',
        2 || 5 || 6 || 10 => 'Manav',
        3 || 11 => 'Jalchar',
        4 => 'Vanchar',
        7 => 'Keeta',
        8 => degree < 15 ? 'Manav' : 'Chatushpada',
        9 => degree < 15 ? 'Chatushpada' : 'Jalchar',
        _ => '',
      };

  static const _yoni = [
    'Horse', 'Elephant', 'Sheep', 'Serpent', 'Serpent', 'Dog', 'Cat', 'Sheep', 'Cat',
    'Rat', 'Rat', 'Cow', 'Buffalo', 'Tiger', 'Buffalo', 'Tiger', 'Deer', 'Deer',
    'Dog', 'Monkey', 'Mongoose', 'Monkey', 'Lion', 'Horse', 'Lion', 'Cow', 'Elephant',
  ];

  static const _deva = {0, 4, 6, 7, 12, 14, 16, 21, 26};
  static const _manushya = {1, 3, 5, 10, 11, 19, 20, 24, 25};

  static String _ganaOf(int nakshatra) => _deva.contains(nakshatra)
      ? 'Deva'
      : _manushya.contains(nakshatra)
          ? 'Manushya'
          : 'Rakshasa';

  /// Nadi repeats Adi, Madhya, Antya, Antya, Madhya, Adi through the nakshatras.
  static const _nadi = ['Adi', 'Madhya', 'Antya', 'Antya', 'Madhya', 'Adi'];
}
