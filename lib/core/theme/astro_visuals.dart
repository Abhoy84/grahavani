import 'package:flutter/material.dart';

import '../../astro/constants.dart';

/// Glyphs and colours for grahas and rashis.
///
/// Every glyph ends with U+FE0E so platforms draw the monochrome text symbol
/// instead of a colour emoji.
abstract final class AstroVisuals {
  static const _vs = '︎';

  static const _planetGlyphs = {
    Graha.sun: '☉',
    Graha.moon: '☽',
    Graha.mars: '♂',
    Graha.mercury: '☿',
    Graha.jupiter: '♃',
    Graha.venus: '♀',
    Graha.saturn: '♄',
    Graha.rahu: '☊',
    Graha.ketu: '☋',
  };

  static String planetGlyph(Graha g) => '${_planetGlyphs[g]}$_vs';

  /// Rashi glyph for sign index 0..11 (Aries..Pisces).
  static String signGlyph(int sign) =>
      '${String.fromCharCode(0x2648 + sign)}$_vs';

  /// Traditional graha colours, tuned for the dark sky.
  static const _planetColors = {
    Graha.sun: Color(0xFFFFA94D),
    Graha.moon: Color(0xFFDDE6F3),
    Graha.mars: Color(0xFFFF6B6B),
    Graha.mercury: Color(0xFF6FD08C),
    Graha.jupiter: Color(0xFFFFD54F),
    Graha.venus: Color(0xFFF7A1C4),
    Graha.saturn: Color(0xFF8C9EFF),
    Graha.rahu: Color(0xFFA0AEC0),
    Graha.ketu: Color(0xFFC8A27C),
  };

  static const _planetColorsLight = {
    Graha.sun: Color(0xFFD9730D),
    Graha.moon: Color(0xFF5F7389),
    Graha.mars: Color(0xFFC62828),
    Graha.mercury: Color(0xFF2E7D32),
    Graha.jupiter: Color(0xFFB98900),
    Graha.venus: Color(0xFFC2185B),
    Graha.saturn: Color(0xFF3949AB),
    Graha.rahu: Color(0xFF546E7A),
    Graha.ketu: Color(0xFF795548),
  };

  static Color planetColor(Graha g, {bool dark = true}) =>
      (dark ? _planetColors : _planetColorsLight)[g]!;

  static Color planetColorOf(BuildContext context, Graha g) =>
      planetColor(g, dark: Theme.of(context).brightness == Brightness.dark);

  /// Graha whose chart abbreviation starts [label] ("Su", "Me(R)"), if any.
  static Graha? grahaFromLabel(String label) {
    for (final g in Graha.values) {
      if (label.startsWith(g.abbr)) return g;
    }
    return null;
  }

  static const elements = ['Fire', 'Earth', 'Air', 'Water'];

  static String element(int sign) => elements[sign % 4];

  static Color elementColor(int sign, {bool dark = true}) => switch (sign % 4) {
    0 => dark ? const Color(0xFFFF8A65) : const Color(0xFFD84315),
    1 => dark ? const Color(0xFF9CCC65) : const Color(0xFF558B2F),
    2 => dark ? const Color(0xFF81D4FA) : const Color(0xFF0277BD),
    _ => dark ? const Color(0xFF80CBC4) : const Color(0xFF00796B),
  };

  static const modalities = ['Movable', 'Fixed', 'Dual'];

  static String modality(int sign) => modalities[sign % 3];
}
