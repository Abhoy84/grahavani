import 'constants.dart';

enum Dignity {
  exalted('Exalted'),
  debilitated('Debilitated'),
  own('Own sign'),
  friend("Friend's sign"),
  enemy("Enemy's sign"),
  neutral('Neutral sign');

  const Dignity(this.label);
  final String label;
}

/// Planetary dignity by sign (sign-level only; no mooltrikona degrees).
abstract final class DignityTable {
  static const _exaltation = {
    Graha.sun: 0, // Aries
    Graha.moon: 1, // Taurus
    Graha.mars: 9, // Capricorn
    Graha.mercury: 5, // Virgo
    Graha.jupiter: 3, // Cancer
    Graha.venus: 11, // Pisces
    Graha.saturn: 6, // Libra
  };

  static const _friends = {
    Graha.sun: [Graha.moon, Graha.mars, Graha.jupiter],
    Graha.moon: [Graha.sun, Graha.mercury],
    Graha.mars: [Graha.sun, Graha.moon, Graha.jupiter],
    Graha.mercury: [Graha.sun, Graha.venus],
    Graha.jupiter: [Graha.sun, Graha.moon, Graha.mars],
    Graha.venus: [Graha.mercury, Graha.saturn],
    Graha.saturn: [Graha.mercury, Graha.venus],
  };

  static const _enemies = {
    Graha.sun: [Graha.venus, Graha.saturn],
    Graha.moon: <Graha>[],
    Graha.mars: [Graha.mercury],
    Graha.mercury: [Graha.moon],
    Graha.jupiter: [Graha.mercury, Graha.venus],
    Graha.venus: [Graha.sun, Graha.moon],
    Graha.saturn: [Graha.sun, Graha.moon, Graha.mars],
  };

  /// Dignity of [g] in sign [sign] (0..11), or null for Rahu/Ketu.
  static Dignity? of(Graha g, int sign) {
    if (g.isNode) return null;
    final exalt = _exaltation[g]!;
    if (sign == exalt) return Dignity.exalted;
    if (sign == (exalt + 6) % 12) return Dignity.debilitated;
    final lord = Rashi.lords[sign];
    if (lord == g) return Dignity.own;
    if (_friends[g]!.contains(lord)) return Dignity.friend;
    if (_enemies[g]!.contains(lord)) return Dignity.enemy;
    return Dignity.neutral;
  }

  /// Classical combustion orbs in degrees from the Sun (Mercury and Venus use a
  /// smaller orb when retrograde). Null for the Sun and the nodes.
  static double? combustionOrb(Graha g, {required bool retrograde}) => switch (g) {
        Graha.moon => 12.0,
        Graha.mars => 17.0,
        Graha.mercury => retrograde ? 12.0 : 14.0,
        Graha.jupiter => 11.0,
        Graha.venus => retrograde ? 8.0 : 10.0,
        Graha.saturn => 15.0,
        _ => null,
      };
}
