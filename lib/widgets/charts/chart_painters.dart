import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../astro/chart_layout.dart';

/// Colours used by both chart painters.
class ChartColors {
  const ChartColors({
    required this.line,
    required this.text,
    required this.muted,
    required this.ascendant,
    required this.ascendantFill,
    this.fontFamily,
  });

  final Color line;
  final Color text;
  final Color muted;
  final Color ascendant;
  final Color ascendantFill;

  /// Font of the app theme, so the charts match the rest of the UI.
  final String? fontFamily;

  factory ChartColors.of(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return ChartColors(
      line: s.outline,
      text: s.onSurface,
      muted: s.onSurfaceVariant,
      ascendant: s.secondary,
      ascendantFill: s.secondary.withValues(alpha: 0.14),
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
              height: 1.15)),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: box.width);
    if ((tp.height <= box.height && tp.width <= box.width + 0.5) || size <= minFontSize) break;
    size -= 0.5;
  }
  tp.paint(canvas, box.center - Offset(tp.width / 2, tp.height / 2));
}

String _joinItems(List<ChartItem> items) => items.map((i) => i.text).join(' ');

/// North Indian (diamond) chart. House 1 is the top diamond; houses run
/// anti-clockwise. Signs move; the house positions are fixed.
class NorthIndianChartPainter extends CustomPainter {
  NorthIndianChartPainter({required this.contents, required this.colors});

  final ChartContents contents;
  final ChartColors colors;

  // Centre of each house as fractions of the side, index 0 = house 1.
  static const _centres = [
    Offset(0.50, 0.25), Offset(0.25, 0.085), Offset(0.095, 0.25), Offset(0.25, 0.50),
    Offset(0.095, 0.75), Offset(0.25, 0.915), Offset(0.50, 0.75), Offset(0.75, 0.915),
    Offset(0.905, 0.75), Offset(0.75, 0.50), Offset(0.905, 0.25), Offset(0.75, 0.085),
  ];

  /// Text box (width, height as fractions of the side) for house index [i].
  /// The side triangles (houses 3, 5, 9, 11) are narrow, so their labels wrap.
  static Size _boxSize(int i) {
    if (i % 3 == 0) return const Size(0.34, 0.17); // diamonds: houses 1, 4, 7, 10
    if (i == 2 || i == 4 || i == 8 || i == 10) return const Size(0.15, 0.15);
    return const Size(0.24, 0.10); // top and bottom triangles
  }

  // Where each house's sign number sits (towards the middle of the chart).
  static const _numbers = [
    Offset(0.50, 0.435), Offset(0.25, 0.185), Offset(0.185, 0.25), Offset(0.435, 0.50),
    Offset(0.185, 0.75), Offset(0.25, 0.815), Offset(0.50, 0.565), Offset(0.75, 0.815),
    Offset(0.815, 0.75), Offset(0.565, 0.50), Offset(0.815, 0.25), Offset(0.75, 0.185),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final stroke = Paint()
      ..color = colors.line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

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

    canvas.drawRect(Rect.fromLTWH(0, 0, s, s), stroke);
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
        Rect.fromCenter(center: _numbers[i] * s, width: s * 0.09, height: s * 0.07),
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
      _drawFitted(
        canvas,
        _joinItems(items),
        Rect.fromCenter(center: _centres[i] * s, width: w, height: h),
        fontSize: s * 0.052,
        color: items.any((x) => x.isAscendant) ? colors.ascendant : colors.text,
        fontFamily: colors.fontFamily,
      );
    }
  }

  @override
  bool shouldRepaint(NorthIndianChartPainter old) =>
      old.contents != contents || old.colors.line != colors.line || old.colors.text != colors.text;
}

/// South Indian (square) chart. Signs are fixed - Pisces top-left, then
/// clockwise - and the ascendant sign is highlighted.
class SouthIndianChartPainter extends CustomPainter {
  SouthIndianChartPainter({required this.contents, required this.colors});

  final ChartContents contents;
  final ChartColors colors;

  /// (row, column) of each sign 0..11 in the 4x4 grid.
  static const cells = [
    (0, 1), (0, 2), (0, 3), (1, 3), (2, 3), (3, 3),
    (3, 2), (3, 1), (3, 0), (2, 0), (1, 0), (0, 0),
  ];

  static const _signAbbr = [
    'Ar', 'Ta', 'Ge', 'Cn', 'Le', 'Vi', 'Li', 'Sc', 'Sg', 'Cp', 'Aq', 'Pi',
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final c = s / 4;
    final stroke = Paint()
      ..color = colors.line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    for (var sign = 0; sign < 12; sign++) {
      final (row, col) = cells[sign];
      final rect = Rect.fromLTWH(col * c, row * c, c, c);
      if (sign == contents.ascendantSign) {
        canvas.drawRect(rect, Paint()..color = colors.ascendantFill);
      }
      canvas.drawRect(rect, stroke);
      if (sign == contents.ascendantSign) {
        // Corner slash marks the ascendant sign.
        canvas.drawLine(rect.topLeft, rect.topLeft + Offset(c * 0.3, c * 0.3),
            Paint()
              ..color = colors.ascendant
              ..strokeWidth = 2);
      }

      _drawFitted(
        canvas,
        _signAbbr[sign],
        Rect.fromLTWH(rect.right - c * 0.34, rect.top + c * 0.03, c * 0.32, c * 0.2),
        fontSize: c * 0.17,
        color: colors.muted,
        weight: FontWeight.w500,
        minFontSize: 5,
        fontFamily: colors.fontFamily,
      );

      final items = contents.signs[sign];
      if (items.isNotEmpty) {
        _drawFitted(
          canvas,
          _joinItems(items),
          Rect.fromLTWH(rect.left + c * 0.06, rect.top + c * 0.24, c * 0.88, c * 0.68),
          fontSize: c * 0.21,
          color: items.any((x) => x.isAscendant) ? colors.ascendant : colors.text,
          fontFamily: colors.fontFamily,
        );
      }
    }

    // Title in the middle 2x2 block.
    _drawFitted(
      canvas,
      contents.kind.label,
      Rect.fromLTWH(c * 1.1, c * 1.55, c * 1.8, c * 0.9),
      fontSize: c * 0.24,
      color: colors.muted,
      fontFamily: colors.fontFamily,
    );
  }

  @override
  bool shouldRepaint(SouthIndianChartPainter old) =>
      old.contents != contents || old.colors.line != colors.line || old.colors.text != colors.text;
}
