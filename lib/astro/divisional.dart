/// The 16 divisional (varga) charts of Parashara, the Shodashvarga.
///
/// A sign is split into [parts]; each part maps to a sign of the varga chart.
/// Signs are 0 (Aries) to 11 (Pisces). "Odd" signs are Aries, Gemini, Leo...
/// (index 0, 2, 4...); movable signs are Aries, Cancer, Libra, Capricorn,
/// fixed the next ones, dual the ones after.
enum Varga {
  d1(1, 'Rashi', 'Birth chart: body and life as a whole'),
  d2(2, 'Hora', 'Wealth and resources'),
  d3(3, 'Drekkana', 'Siblings, courage and effort'),
  d4(4, 'Chaturthamsa', 'Home, property and fortune'),
  d7(7, 'Saptamsa', 'Children'),
  d9(9, 'Navamsa', 'Marriage and dharma'),
  d10(10, 'Dasamsa', 'Career and status'),
  d12(12, 'Dwadasamsa', 'Parents and ancestry'),
  d16(16, 'Shodasamsa', 'Vehicles, comforts and happiness'),
  d20(20, 'Vimsamsa', 'Spiritual practice and devotion'),
  d24(24, 'Chaturvimsamsa', 'Learning and education'),
  d27(27, 'Saptavimsamsa', 'Strengths and weaknesses'),
  d30(30, 'Trimsamsa', 'Difficulties and health'),
  d40(40, 'Khavedamsa', "Mother's lineage, auspicious effects"),
  d45(45, 'Akshavedamsa', "Father's lineage, character"),
  d60(60, 'Shashtiamsa', 'Past karma; the finest chart');

  const Varga(this.parts, this.name, this.meaning);

  final int parts;
  final String name;
  final String meaning;

  String get code => 'D$parts';

  /// Varga sign (0..11) for a sidereal longitude in degrees.
  int signOf(double siderealLongitude) {
    final lon = siderealLongitude % 360;
    final s = (lon / 30).floor() % 12;
    final d = lon - s * 30;
    final p = ((d * parts) / 30).floor().clamp(0, parts - 1);
    final odd = s.isEven;
    final quality = s % 3; // 0 movable, 1 fixed, 2 dual
    final element = s % 4; // 0 fire, 1 earth, 2 air, 3 water
    final int sign = switch (this) {
      d1 => s,
      // Odd signs: Sun's hora (Leo) then Moon's (Cancer); even: the reverse.
      d2 => (d < 15) == odd ? 4 : 3,
      // The sign itself, the 5th, the 9th.
      d3 => s + 4 * p,
      // The sign itself, the 4th, 7th, 10th.
      d4 => s + 3 * p,
      // Odd: from the sign; even: from the 7th.
      d7 => odd ? s + p : s + 6 + p,
      // Movable from itself, fixed from the 9th, dual from the 5th; the same
      // as counting navamsas through the zodiac.
      d9 => (lon * 9 / 30).floor(),
      // Odd: from the sign; even: from the 9th.
      d10 => odd ? s + p : s + 8 + p,
      d12 => s + p,
      // Movable from Aries, fixed from Leo, dual from Sagittarius.
      d16 => [0, 4, 8][quality] + p,
      // Movable from Aries, fixed from Sagittarius, dual from Leo.
      d20 => [0, 8, 4][quality] + p,
      // Odd from Leo, even from Cancer.
      d24 => (odd ? 4 : 3) + p,
      // Fire from Aries, earth from Cancer, air from Libra, water from Capricorn.
      d27 => [0, 3, 6, 9][element] + p,
      d30 => _trimsamsa(d, odd),
      // Odd from Aries, even from Libra.
      d40 => (odd ? 0 : 6) + p,
      // Movable from Aries, fixed from Leo, dual from Sagittarius.
      d45 => [0, 4, 8][quality] + p,
      d60 => s + p,
    };
    return sign % 12;
  }

  /// Degree (0..30) within the varga sign: the position inside the part,
  /// stretched over a whole sign.
  double degreeOf(double siderealLongitude) => (siderealLongitude % 30) * parts % 30;

  /// Five unequal parts ruled by Mars, Saturn, Jupiter, Mercury and Venus,
  /// shown in their odd signs for odd signs and the reverse for even signs.
  static int _trimsamsa(double d, bool odd) {
    if (odd) {
      if (d < 5) return 0; // Mars: Aries
      if (d < 10) return 10; // Saturn: Aquarius
      if (d < 18) return 8; // Jupiter: Sagittarius
      if (d < 25) return 2; // Mercury: Gemini
      return 6; // Venus: Libra
    }
    if (d < 5) return 1; // Venus: Taurus
    if (d < 12) return 5; // Mercury: Virgo
    if (d < 20) return 11; // Jupiter: Pisces
    if (d < 25) return 9; // Saturn: Capricorn
    return 7; // Mars: Scorpio
  }

  /// About how many minutes of birth time move the Lagna into the next part
  /// of this chart (the Lagna moves roughly a degree every four minutes).
  int get lagnaMinutes => switch (this) {
    d2 => 60,
    d30 => 20,
    _ => (120 / parts).round(),
  };
}

abstract final class Divisional {
  /// Navamsa sign (0..11) for a sidereal longitude.
  static int navamsaSign(double siderealLongitude) => Varga.d9.signOf(siderealLongitude);
}
