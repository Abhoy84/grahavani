import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../astro/constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/astro_visuals.dart';

/// Night-sky gradient with a fixed starfield (light theme: parchment with
/// faint gold dust).
class CosmicBackground extends StatelessWidget {
  const CosmicBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: c.background,
          stops: const [0, 0.55, 1],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(child: CustomPaint(painter: _StarfieldPainter(c))),
          child,
        ],
      ),
    );
  }
}

class _StarfieldPainter extends CustomPainter {
  _StarfieldPainter(this.c);

  final Celestial c;

  @override
  void paint(Canvas canvas, Size size) {
    // Soft nebula glows.
    void glow(Offset at, double r, Color color) => canvas.drawCircle(
      at,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: at, radius: r)),
    );
    if (c.isDark) {
      glow(
        Offset(size.width * 0.85, size.height * 0.12),
        size.width * 0.7,
        const Color(0x335B3FA8),
      );
      glow(
        Offset(size.width * 0.05, size.height * 0.65),
        size.width * 0.8,
        const Color(0x26B4407A),
      );
      glow(
        Offset(size.width * 0.6, size.height * 1.0),
        size.width * 0.6,
        const Color(0x22E8B754),
      );
    } else {
      glow(
        Offset(size.width * 0.9, size.height * 0.05),
        size.width * 0.8,
        const Color(0x33E8B754),
      );
    }

    final rnd = math.Random(108);
    final count = (size.width * size.height / 2600).clamp(60, 320).round();
    final paint = Paint();
    for (var i = 0; i < count; i++) {
      final p = Offset(
        rnd.nextDouble() * size.width,
        rnd.nextDouble() * size.height,
      );
      final big = rnd.nextDouble() > 0.93;
      final r = big
          ? 1.1 + rnd.nextDouble() * 0.9
          : 0.35 + rnd.nextDouble() * 0.7;
      final a = c.isDark
          ? 0.25 + rnd.nextDouble() * 0.65
          : 0.10 + rnd.nextDouble() * 0.22;
      paint.color = c.star.withValues(alpha: a);
      canvas.drawCircle(p, r, paint);
      if (big && c.isDark) {
        // Four-point sparkle.
        final sp = Paint()
          ..color = c.star.withValues(alpha: a * 0.5)
          ..strokeWidth = 0.6;
        canvas.drawLine(p - Offset(r * 3.5, 0), p + Offset(r * 3.5, 0), sp);
        canvas.drawLine(p - Offset(0, r * 3.5), p + Offset(0, r * 3.5), sp);
      }
    }
  }

  @override
  bool shouldRepaint(_StarfieldPainter old) => old.c != c;
}

/// A [Scaffold] drawn over the [CosmicBackground].
class CosmicScaffold extends StatelessWidget {
  const CosmicScaffold({
    super.key,
    this.appBar,
    required this.body,
    this.floatingActionButton,
  });

  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    return CosmicBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: appBar,
        body: body,
        floatingActionButton: floatingActionButton,
      ),
    );
  }
}

/// Frosted card with a gold hairline border.
class CelestialCard extends StatelessWidget {
  const CelestialCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.borderColor,
    this.glow = false,
    this.radius = 20,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? borderColor;
  final bool glow;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final shape = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.cardTop, c.cardBottom],
        ),
        border: Border.all(
          color: borderColor ?? c.cardBorder,
          width: glow ? 1.3 : 1,
        ),
        boxShadow: [
          if (glow) BoxShadow(color: c.glow, blurRadius: 24, spreadRadius: -6),
          if (!c.isDark)
            const BoxShadow(
              color: Color(0x14000000),
              blurRadius: 14,
              offset: Offset(0, 4),
            ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: shape,
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Small gold "✦ TITLE" caption used above groups of cards.
class GoldCaption extends StatelessWidget {
  const GoldCaption(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10, top: 4),
      child: Row(
        children: [
          Text('✦', style: TextStyle(color: c.gold, fontSize: 12)),
          const SizedBox(width: 8),
          Flexible(
            flex: 4,
            child: Text(
              text.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: c.gold,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 2.2,
              ),
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(child: GoldRule(fade: true)),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}

/// Thin gold line, optionally fading out to the right.
class GoldRule extends StatelessWidget {
  const GoldRule({super.key, this.fade = false});

  final bool fade;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return Container(
      height: 1,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            c.gold.withValues(alpha: 0.6),
            c.gold.withValues(alpha: fade ? 0 : 0.6),
          ],
        ),
      ),
    );
  }
}

/// Round glyph badge for a graha in its traditional colour.
class PlanetBadge extends StatelessWidget {
  const PlanetBadge(this.graha, {super.key, this.size = 40});

  final Graha graha;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = AstroVisuals.planetColorOf(context, graha);
    return _GlyphBadge(
      glyph: AstroVisuals.planetGlyph(graha),
      color: color,
      size: size,
    );
  }
}

/// Round glyph badge for a rashi, tinted by its element.
class SignBadge extends StatelessWidget {
  const SignBadge(this.sign, {super.key, this.size = 40});

  final int sign;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = AstroVisuals.elementColor(
      sign,
      dark: Theme.of(context).brightness == Brightness.dark,
    );
    return _GlyphBadge(
      glyph: AstroVisuals.signGlyph(sign),
      color: color,
      size: size,
    );
  }
}

class _GlyphBadge extends StatelessWidget {
  const _GlyphBadge({
    required this.glyph,
    required this.color,
    required this.size,
  });

  final String glyph;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color.withValues(alpha: 0.30),
              color.withValues(alpha: 0.06),
            ],
          ),
          border: Border.all(color: color.withValues(alpha: 0.75), width: 1.2),
        ),
        child: Text(
          glyph,
          style: TextStyle(
            color: color,
            fontSize: size * 0.5,
            height: 1.1,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// A planet placed on the [ZodiacWheel].
class WheelPlanet {
  const WheelPlanet(this.graha, this.longitude, {this.retrograde = false});

  final Graha graha;
  final double longitude;
  final bool retrograde;
}

/// Circular sidereal zodiac with sign glyphs, nakshatra ticks and the grahas
/// at their real longitudes. With an ascendant, the Lagna sits at 9 o'clock.
///
/// Turns into place once when first shown (no endless animation).
class ZodiacWheel extends StatelessWidget {
  const ZodiacWheel({
    super.key,
    this.planets = const [],
    this.ascendant,
    this.highlightSign,
    this.centre,
    this.animate = true,
  });

  final List<WheelPlanet> planets;
  final double? ascendant;
  final int? highlightSign;
  final Widget? centre;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final dark = c.isDark;
    Widget wheel(double t) => CustomPaint(
      painter: _WheelPainter(
        c: c,
        dark: dark,
        planets: planets,
        ascendant: ascendant,
        highlightSign: highlightSign,
        spin: (1 - t) * -40,
        planetOpacity: t,
      ),
      child: centre == null ? null : Center(child: centre),
    );

    return AspectRatio(
      aspectRatio: 1,
      child: ExcludeSemantics(
        child: animate
            ? TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1400),
                curve: Curves.easeOutCubic,
                builder: (_, t, _) => wheel(t),
              )
            : wheel(1),
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  _WheelPainter({
    required this.c,
    required this.dark,
    required this.planets,
    required this.ascendant,
    required this.highlightSign,
    required this.spin,
    required this.planetOpacity,
  });

  final Celestial c;
  final bool dark;
  final List<WheelPlanet> planets;
  final double? ascendant;
  final int? highlightSign;
  final double spin;
  final double planetOpacity;

  /// Screen angle (radians, y down) of sidereal longitude [lon]. Longitudes
  /// increase anti-clockwise from the reference at 9 o'clock.
  double _angle(double lon) {
    final ref = ascendant ?? 0;
    return -(math.pi + (lon - ref + spin) * math.pi / 180);
  }

  Offset _at(Offset centre, double r, double lon) {
    final a = _angle(lon);
    return centre + Offset(math.cos(a) * r, math.sin(a) * r);
  }

  void _text(
    Canvas canvas,
    String s,
    Offset at,
    double size,
    Color color, {
    FontWeight weight = FontWeight.w600,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          fontSize: size,
          color: color,
          fontWeight: weight,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final o = Offset(size.width / 2, size.height / 2);
    final rOuter = s * 0.49;
    final rSignIn = s * 0.385;
    final rNak = s * 0.355;
    final rPlanet = s * 0.285;
    final rCore = s * 0.17;

    final gold = c.gold;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = gold.withValues(alpha: 0.55)
      ..strokeWidth = 1;

    // Outer halo and disc.
    canvas.drawCircle(
      o,
      rOuter,
      Paint()
        ..shader = RadialGradient(
          colors: [
            (dark ? const Color(0xFF231C55) : const Color(0xFFFFF6E0))
                .withValues(alpha: 0.85),
            (dark ? const Color(0xFF0B0A24) : const Color(0xFFF4E6C6))
                .withValues(alpha: 0.9),
          ],
        ).createShader(Rect.fromCircle(center: o, radius: rOuter)),
    );

    // Sign band, tinted by element; highlighted sign glows.
    for (var i = 0; i < 12; i++) {
      final start = _angle(i * 30.0);
      final sweep = -math.pi / 6;
      final elem = AstroVisuals.elementColor(i, dark: dark);
      final band = Path()
        ..addArc(Rect.fromCircle(center: o, radius: rOuter), start, sweep)
        ..arcTo(
          Rect.fromCircle(center: o, radius: rSignIn),
          start + sweep,
          -sweep,
          false,
        )
        ..close();
      canvas.drawPath(
        band,
        Paint()
          ..color = elem.withValues(
            alpha: i == highlightSign ? 0.38 : (dark ? 0.10 : 0.12),
          ),
      );
      canvas.drawLine(
        _at(o, rSignIn, i * 30.0),
        _at(o, rOuter, i * 30.0),
        line,
      );
      _text(
        canvas,
        AstroVisuals.signGlyph(i),
        _at(o, (rOuter + rSignIn) / 2, i * 30 + 15),
        s * 0.052,
        i == highlightSign ? gold : elem.withValues(alpha: 0.95),
      );
    }
    canvas.drawCircle(o, rOuter, line..strokeWidth = 1.6);
    canvas.drawCircle(o, rSignIn, line..strokeWidth = 1);

    // 27 nakshatra ticks with degree ticks every 5 degrees.
    final tick = Paint()
      ..color = gold.withValues(alpha: 0.35)
      ..strokeWidth = 0.8;
    for (var d = 0; d < 360; d += 5) {
      canvas.drawLine(
        _at(o, rSignIn, d.toDouble()),
        _at(o, rSignIn - s * 0.012, d.toDouble()),
        tick,
      );
    }
    for (var n = 0; n < 27; n++) {
      final lon = n * Nakshatra.span;
      canvas.drawLine(
        _at(o, rSignIn, lon),
        _at(o, rNak - s * 0.01, lon),
        Paint()
          ..color = gold.withValues(alpha: 0.6)
          ..strokeWidth = 1,
      );
    }
    canvas.drawCircle(
      o,
      rNak - s * 0.01,
      line..color = gold.withValues(alpha: 0.3),
    );

    // Core mandala.
    final core = Paint()
      ..style = PaintingStyle.stroke
      ..color = gold.withValues(alpha: 0.28)
      ..strokeWidth = 0.9;
    canvas.drawCircle(o, rCore, core);
    for (var k = 0; k < 12; k++) {
      final a = k * math.pi / 6 + spin * math.pi / 180;
      canvas.drawCircle(
        o + Offset(math.cos(a), math.sin(a)) * rCore * 0.5,
        rCore * 0.5,
        core,
      );
    }

    // Ascendant axis.
    if (ascendant != null) {
      final asc = ascendant!;
      final p = Paint()
        ..color = gold
        ..strokeWidth = 1.6;
      canvas.drawLine(_at(o, rNak, asc), _at(o, rCore, asc), p);
      canvas.drawLine(
        _at(o, rNak, asc + 180),
        _at(o, rCore, asc + 180),
        p..color = gold.withValues(alpha: 0.4),
      );
      _text(
        canvas,
        'ASC',
        _at(o, rCore + s * 0.05, asc) + Offset(0, -s * 0.022),
        s * 0.026,
        gold,
        weight: FontWeight.w800,
      );
    }

    // Planets: spread out ones that would overlap.
    final sorted = [...planets]
      ..sort((a, b) => a.longitude.compareTo(b.longitude));
    final levels = <double>[];
    for (var i = 0; i < sorted.length; i++) {
      var level = 0.0;
      if (i > 0) {
        final gap = (sorted[i].longitude - sorted[i - 1].longitude).abs();
        if (gap < 11)
          level = levels[i - 1] == 0 ? 1 : (levels[i - 1] == 1 ? 2 : 0);
      }
      levels.add(level);
    }
    for (var i = 0; i < sorted.length; i++) {
      final p = sorted[i];
      final r = rPlanet - levels[i] * s * 0.062;
      final color = AstroVisuals.planetColor(
        p.graha,
        dark: dark,
      ).withValues(alpha: planetOpacity.clamp(0, 1));
      final at = _at(o, r, p.longitude);
      // Pointer to the exact degree.
      canvas.drawLine(
        _at(o, rNak - s * 0.012, p.longitude),
        _at(o, r + s * 0.03, p.longitude),
        Paint()
          ..color = color.withValues(alpha: 0.5 * planetOpacity)
          ..strokeWidth = 0.8,
      );
      canvas.drawCircle(
        at,
        s * 0.03,
        Paint()
          ..color = (dark ? const Color(0xFF0D0B26) : Colors.white).withValues(
            alpha: 0.85 * planetOpacity,
          ),
      );
      canvas.drawCircle(
        at,
        s * 0.03,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = color
          ..strokeWidth = 1,
      );
      _text(canvas, AstroVisuals.planetGlyph(p.graha), at, s * 0.036, color);
      if (p.retrograde) {
        _text(
          canvas,
          'R',
          at + Offset(s * 0.03, -s * 0.026),
          s * 0.02,
          color,
          weight: FontWeight.w800,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_WheelPainter old) =>
      old.spin != spin ||
      old.planetOpacity != planetOpacity ||
      old.dark != dark ||
      old.planets != planets ||
      old.ascendant != ascendant ||
      old.highlightSign != highlightSign;
}
