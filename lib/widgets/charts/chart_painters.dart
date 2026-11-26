import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../astro/chart_layout.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/astro_visuals.dart';

/// Colours used by both chart painters.
class ChartColors {
  const ChartColors({
    required this.line,
    required this.text,
    required this.muted,
    required this.ascendant,
    required this.ascendantFill,
    this.background,
    this.dark = true,
    this.fontFamily,
  });

  final Color line;
  final Color text;
  final Color muted;
  final Color ascendant;
  final Color ascendantFill;

  /// Fill behind the whole chart, if any.
  final Color? background;

  /// Picks the planet palette (bright on dark, deeper on light).
  final bool dark;

  /// Font of the app theme, so the charts match the rest of the UI.
  final String? fontFamily;

  /// Colour of one chart label ("Su", "Me(R)", "Asc").
  Color itemColor(ChartItem item) {
    if (item.isAscendant) return ascendant;
    final g = item.graha ?? AstroVisuals.grahaFromLabel(item.text);
    return g == null ? text : AstroVisuals.planetColor(g, dark: dark);
  }

  /// Colour of a status mark, shared with the legend under the chart.
  Color markColor(PlanetMark m) => markColorFor(m, dark: dark);

  static Color markColorFor(PlanetMark m, {required bool dark}) => switch (m) {
    PlanetMark.retrograde =>
      dark ? const Color(0xFF82B1FF) : const Color(0xFF1E56C8),
    PlanetMark.combust =>
      dark ? const Color(0xFFFFB74D) : const Color(0xFFB25E00),
    PlanetMark.vargottama =>
      dark ? const Color(0xFFF48FB1) : const Color(0xFFC2185B),
    PlanetMark.exalted =>
      dark ? const Color(0xFF81C784) : const Color(0xFF2E7D32),
    PlanetMark.debilitated =>
      dark ? const Color(0xFFFF8A80) : const Color(0xFFC62828),
  };

  factory ChartColors.of(BuildContext context) {
    final c = Celestial.of(context);
    return ChartColors(
      line: c.gold.withValues(alpha: 0.75),
      text: c.text,
      muted: c.muted,
      ascendant: c.gold,
      ascendantFill: c.gold.withValues(alpha: 0.16),
      background: c.isDark ? const Color(0x66090722) : const Color(0x99FFFFFF),
      dark: c.isDark,
      fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
    );
  }
}

/// Draws [text] centred in [box], shrinking the font until it fits.
void _drawFitted(
  Canvas canvas,
  String text,
  Rect box, {
  required double fontSize,
  required Color color,
  FontWeight weight = FontWeight.w600,
  double minFontSize = 6,
  String? fontFamily,
}) {
  var size = fontSize;
  late TextPainter tp;
  while (true) {
    tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: fontFamily,
          fontSize: size,
          color: color,
          fontWeight: weight,
          height: 1.15,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: box.width);
    if ((tp.height <= box.height && tp.width <= box.width + 0.5) ||
        size <= minFontSize)
      break;
    size -= 0.5;
  }
  tp.paint(canvas, box.center - Offset(tp.width / 2, tp.height / 2));
}

/// "Su" in the planet's colour, then small status marks and the degree:
/// Su *^ 4°. No spaces inside, so an item never breaks across lines.
List<TextSpan> _itemSpans(ChartItem item, double size, ChartColors colors) {
  final color = colors.itemColor(item);
  final small = size * 0.62;
  return [
    TextSpan(
      text: item.short,
      style: TextStyle(color: color),
    ),
    for (final m in item.marks)
      TextSpan(
        text: m.symbol,
        style: TextStyle(
          color: colors.markColor(m),
          fontSize: small * 1.1,
          fontWeight: FontWeight.w800,
        ),
      ),
    if (item.degree != null)
      TextSpan(
        text: '${item.degree!.floor()}°',
        style: TextStyle(
          color: color.withValues(alpha: 0.85),
          fontSize: small,
          fontWeight: FontWeight.w600,
        ),
      ),
  ];
}

/// Draws the [items] of one box, each in its own colour, centred in [box] and
/// shrunk until they fit.
void _drawItems(
  Canvas canvas,
  List<ChartItem> items,
  Rect box, {
  required double fontSize,
  required ChartColors colors,
  double minFontSize = 6,
}) {
  var size = fontSize;
  late TextPainter tp;
  while (true) {
    tp = TextPainter(
      text: TextSpan(
        style: TextStyle(
          fontFamily: colors.fontFamily,
          fontSize: size,
          fontWeight: FontWeight.w700,
          height: 1.15,
        ),
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const TextSpan(text: '  '),
            ..._itemSpans(items[i], size, colors),
          ],
        ],
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: box.width);
    if ((tp.height <= box.height && tp.width <= box.width + 0.5) ||
        size <= minFontSize)
      break;
    size -= 0.5;
  }
  tp.paint(canvas, box.center - Offset(tp.width / 2, tp.height / 2));
}

/// North Indian (diamond) chart. House 1 is the top diamond; houses run
/// anti-clockwise. Signs move; the house positions are fixed.
class NorthIndianChartPainter extends CustomPainter {
  NorthIndianChartPainter({required this.contents, required this.colors});

  final ChartContents contents;
  final ChartColors colors;

  // Centre of each house as fractions of the side, index 0 = house 1.
  static const _centres = [
    Offset(0.50, 0.25),
    Offset(0.25, 0.085),
    Offset(0.095, 0.25),
    Offset(0.25, 0.50),
    Offset(0.095, 0.75),
    Offset(0.25, 0.915),
    Offset(0.50, 0.75),
    Offset(0.75, 0.915),
    Offset(0.905, 0.75),
    Offset(0.75, 0.50),
    Offset(0.905, 0.25),
    Offset(0.75, 0.085),
  ];

  /// Text box (width, height as fractions of the side) for house index [i].
  /// The side triangles (houses 3, 5, 9, 11) are narrow, so their labels wrap.
  static Size _boxSize(int i) {
    if (i % 3 == 0)
      return const Size(0.34, 0.17); // diamonds: houses 1, 4, 7, 10
    if (i == 2 || i == 4 || i == 8 || i == 10) return const Size(0.15, 0.15);
    return const Size(0.24, 0.10); // top and bottom triangles
  }

  // Where each house's sign number sits (towards the middle of the chart).
  static const _numbers = [
    Offset(0.50, 0.435),
    Offset(0.25, 0.185),
    Offset(0.185, 0.25),
    Offset(0.435, 0.50),
    Offset(0.185, 0.75),
    Offset(0.25, 0.815),
    Offset(0.50, 0.565),
    Offset(0.75, 0.815),
    Offset(0.815, 0.75),
    Offset(0.565, 0.50),
    Offset(0.815, 0.25),
    Offset(0.75, 0.185),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final stroke = Paint()
      ..color = colors.line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    if (colors.background != null) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, s, s),
        Paint()..color = colors.background!,
      );
    }

    // Highlight house 1.
    final top = Offset(s / 2, 0), centre = Offset(s / 2, s / 2);
    canvas.drawPath(
      Path()
        ..moveTo(top.dx, top.dy)
        ..lineTo(s * 0.75, s * 0.25)
        ..lineTo(centre.dx, centre.dy)
        ..lineTo(s * 0.25, s * 0.25)
        ..close(),
      Paint()..color = colors.ascendantFill,
    );

    canvas.drawRect(Rect.fromLTWH(0, 0, s, s), stroke..strokeWidth = 2.2);
    stroke.strokeWidth = 1.2;
    canvas.drawLine(const Offset(0, 0), Offset(s, s), stroke);
    canvas.drawLine(Offset(s, 0), Offset(0, s), stroke);
    canvas.drawPath(
      Path()
        ..moveTo(s / 2, 0)
        ..lineTo(s, s / 2)
        ..lineTo(s / 2, s)
        ..lineTo(0, s / 2)
        ..close(),
      stroke,
    );

    for (var house = 1; house <= 12; house++) {
      final i = house - 1;
      final sign = contents.signOfHouse(house);

      _drawFitted(
        canvas,
        '${sign + 1}',
        Rect.fromCenter(
          center: _numbers[i] * s,
          width: s * 0.09,
          height: s * 0.07,
        ),
        fontSize: s * 0.05,
        color: colors.muted,
        weight: FontWeight.w500,
        fontFamily: colors.fontFamily,
      );

      final items = contents.signs[sign];
      if (items.isEmpty) continue;
      final box = _boxSize(i);
      final w = box.width * s;
      final h = box.height * s;
      _drawItems(
        canvas,
        items,
        Rect.fromCenter(center: _centres[i] * s, width: w, height: h),
        fontSize: s * 0.052,
        colors: colors,
      );
    }
  }

  @override
  bool shouldRepaint(NorthIndianChartPainter old) =>
      old.contents != contents ||
      old.colors.line != colors.line ||
      old.colors.text != colors.text ||
      old.colors.dark != colors.dark;
}

/// South Indian (square) chart. Signs are fixed - Pisces top-left, then
/// clockwise - and the ascendant sign is highlighted.
class SouthIndianChartPainter extends CustomPainter {
  SouthIndianChartPainter({required this.contents, required this.colors});

  final ChartContents contents;
  final ChartColors colors;

  /// (row, column) of each sign 0..11 in the 4x4 grid.
  static const cells = [
    (0, 1),
    (0, 2),
    (0, 3),
    (1, 3),
    (2, 3),
    (3, 3),
    (3, 2),
    (3, 1),
    (3, 0),
    (2, 0),
    (1, 0),
    (0, 0),
  ];

  static const _signAbbr = [
    'Ar',
    'Ta',
    'Ge',
    'Cn',
    'Le',
    'Vi',
    'Li',
    'Sc',
    'Sg',
    'Cp',
    'Aq',
    'Pi',
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final c = s / 4;
    final stroke = Paint()
      ..color = colors.line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    if (colors.background != null) {
      final bg = Paint()..color = colors.background!;
      for (final (row, col) in cells) {
        canvas.drawRect(Rect.fromLTWH(col * c, row * c, c, c), bg);
      }
    }
    for (var sign = 0; sign < 12; sign++) {
      final (row, col) = cells[sign];
      final rect = Rect.fromLTWH(col * c, row * c, c, c);
      if (sign == contents.ascendantSign) {
        canvas.drawRect(rect, Paint()..color = colors.ascendantFill);
      }
      canvas.drawRect(rect, stroke);
      if (sign == contents.ascendantSign) {
        // Corner slash marks the ascendant sign.
        canvas.drawLine(
          rect.topLeft,
          rect.topLeft + Offset(c * 0.3, c * 0.3),
          Paint()
            ..color = colors.ascendant
            ..strokeWidth = 2,
        );
      }

      _drawFitted(
        canvas,
        '${AstroVisuals.signGlyph(sign)} ${_signAbbr[sign]}',
        Rect.fromLTWH(
          rect.right - c * 0.52,
          rect.top + c * 0.03,
          c * 0.5,
          c * 0.2,
        ),
        fontSize: c * 0.17,
        color: colors.muted,
        weight: FontWeight.w500,
        minFontSize: 5,
        fontFamily: colors.fontFamily,
      );

      final items = contents.signs[sign];
      if (items.isNotEmpty) {
        _drawItems(
          canvas,
          items,
          Rect.fromLTWH(
            rect.left + c * 0.06,
            rect.top + c * 0.24,
            c * 0.88,
            c * 0.68,
          ),
          fontSize: c * 0.21,
          colors: colors,
        );
      }
    }

    // Ornament and title in the middle 2x2 block.
    final mid = Offset(s / 2, s / 2);
    final orn = Paint()
      ..style = PaintingStyle.stroke
      ..color = colors.line.withValues(alpha: 0.35)
      ..strokeWidth = 1;
    canvas.drawCircle(mid, c * 0.8, orn);
    canvas.drawCircle(mid, c * 0.62, orn);
    canvas.drawRect(Rect.fromLTWH(0, 0, s, s), stroke..strokeWidth = 2.2);
    // Title in the middle 2x2 block.
    _drawFitted(
      canvas,
      contents.kind.label,
      Rect.fromLTWH(c * 1.1, c * 1.55, c * 1.8, c * 0.9),
      fontSize: c * 0.24,
      color: colors.ascendant,
      fontFamily: colors.fontFamily,
    );
  }

  @override
  bool shouldRepaint(SouthIndianChartPainter old) =>
      old.contents != contents ||
      old.colors.line != colors.line ||
      old.colors.text != colors.text ||
      old.colors.dark != colors.dark;
}
