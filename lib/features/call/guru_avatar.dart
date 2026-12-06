import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'call_controller.dart';

/// The animated Vaani: an original illustration of a woman Vedic sage, drawn
/// in code.
///
/// It breathes and blinks; while [phase] is speaking its lips move, jumping
/// open each time [words] changes (a word starts), or following the loudness
/// of her natural voice ([voiceLevel]). The ring around it shows
/// the call state: listening follows the microphone [level], thinking turns,
/// speaking sends out soft waves.
class GuruAvatar extends StatefulWidget {
  const GuruAvatar({
    super.key,
    required this.phase,
    this.words = 0,
    this.level = 0,
    this.voiceLevel,
    this.animate = true,
    this.portrait,
  });

  final CallPhase phase;
  final int words;
  final double level;

  /// Loudness of the natural voice playing now (0 to 1); null for the basic
  /// voice, which moves the lips with [words].
  final double? voiceLevel;

  /// False draws a still picture (tests, reduced motion).
  final bool animate;

  /// Builds a realistic Vaani for the circle instead of the drawing, each
  /// frame from the current pose; the halo and the call-state ring stay.
  final Widget Function(GuruPose pose)? portrait;

  @override
  State<GuruAvatar> createState() => _GuruAvatarState();
}

class _GuruAvatarState extends State<GuruAvatar> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _pose = GuruPose();
  final _rand = math.Random();
  Duration _last = Duration.zero;
  double _t = 0;
  double _nextBlink = 2;
  double _wordPulse = 0;
  double _sinceWord = 99;
  double _level = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    if (widget.animate) _ticker.start();
  }

  @override
  void didUpdateWidget(GuruAvatar old) {
    super.didUpdateWidget(old);
    if (widget.words != old.words) {
      _wordPulse = 1;
      _sinceWord = 0;
    }
    if (widget.animate && !_ticker.isActive) _ticker.start();
    if (!widget.animate && _ticker.isActive) _ticker.stop();
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _last = elapsed;
    _t += dt;
    final p = _pose;
    p.time = _t;
    p.phase = widget.phase;

    // Breathing: about 15 breaths a minute.
    p.breath = math.sin(_t * 2 * math.pi / 4);

    // Blinking at random moments.
    if (_t >= _nextBlink) {
      p.blinkStart = _t;
      _nextBlink = _t + 2.2 + _rand.nextDouble() * 3.5;
    }
    final b = (_t - p.blinkStart) / 0.16;
    p.eyeOpen = b >= 0 && b <= 1 ? (1 - math.sin(b * math.pi)).clamp(0.05, 1.0) : 1;

    // Lips: each word opens the mouth, then it closes; when the voice engine
    // gives no word events, a gentle syllable rhythm takes over.
    _sinceWord += dt;
    _wordPulse = math.max(0, _wordPulse - dt * 5.5);
    double target = 0;
    final voice = p.voice = widget.voiceLevel;
    if (widget.phase == CallPhase.speaking && voice != null) {
      // Natural voice: the lips follow the real loudness, with a little
      // syllable flutter so long vowels do not look frozen.
      final flutter = 0.85 + 0.15 * math.sin(_t * 2 * math.pi * 5.3);
      target = (voice * 5.5).clamp(0.0, 1.0) * flutter;
    } else if (widget.phase == CallPhase.speaking) {
      final rhythm = 0.5 + 0.5 * math.sin(_t * 2 * math.pi * 3.1) * math.sin(_t * 2 * math.pi * 0.9 + 1);
      final hasWords = _sinceWord < 0.7;
      target = math.max(_wordPulse * 0.9, rhythm * (hasWords ? 0.35 : 0.7));
    }
    p.mouth += (target - p.mouth) * math.min(1, dt * 18);

    // Thinking: the eyes look up a little.
    final look = widget.phase == CallPhase.thinking ? 1.0 : 0.0;
    p.lookUp += (look - p.lookUp) * math.min(1, dt * 4);

    _level += (widget.level - _level) * math.min(1, dt * 10);
    p.level = _level;
    setState(() {});
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _pose.phase = widget.phase;
    final portrait = widget.portrait;
    final paint = CustomPaint(
      painter: GuruPainter(_pose, figure: portrait == null),
      child: const SizedBox.expand(),
    );
    if (portrait == null) return RepaintBoundary(child: paint);
    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, box) {
          final s = math.min(box.maxWidth, box.maxHeight);
          final r = s * GuruPainter.portraitRadius;
          final centre = Offset(
            (box.maxWidth - s) / 2 + s * GuruPainter.centre.dx,
            (box.maxHeight - s) / 2 + s * GuruPainter.centre.dy,
          );
          return Stack(
            children: [
              Positioned.fill(child: paint),
              Positioned(
                left: centre.dx - r,
                top: centre.dy - r,
                width: r * 2,
                height: r * 2,
                child: Transform.scale(
                  scale: 1 + _pose.breath * 0.006,
                  child: DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: GuruPainter.gold.withValues(alpha: 0.85), width: s * 0.006),
                    ),
                    child: ClipOval(child: portrait(_pose)),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Everything that moves in the drawing.
class GuruPose {
  double time = 0;
  CallPhase phase = CallPhase.connecting;
  double breath = 0;
  double blinkStart = -1;
  double eyeOpen = 1;
  double mouth = 0;

  /// Loudness of the natural voice playing now; null for the basic voice.
  double? voice;
  double lookUp = 0;
  double level = 0;
}

class GuruPainter extends CustomPainter {
  GuruPainter(this.pose, {this.figure = true});

  final GuruPose pose;

  /// False paints only the halo and the ring, around a portrait.
  final bool figure;

  static const gold = _gold;
  static const centre = Offset(0.5, 0.42);
  static const portraitRadius = 0.36;

  static const _gold = Color(0xFFE8B754);
  static const _skin = Color(0xFFC98A5E);
  static const _skinShade = Color(0xFFA86E47);
  static const _hair = Color(0xFF2A1D1A);
  static const _silver = Color(0xFFCFC8C0);
  static const _robe = Color(0xFFE0782A);
  static const _robeDark = Color(0xFFB85A1C);

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    canvas.save();
    canvas.translate((size.width - s) / 2, (size.height - s) / 2);
    canvas.scale(s);
    _halo(canvas);
    _ring(canvas);
    if (!figure) {
      canvas.restore();
      return;
    }
    canvas.save();
    canvas.translate(0, pose.breath * 0.004);
    _robeAndMala(canvas);
    _head(canvas);
    canvas.restore();
    canvas.restore();
  }

  Paint _fill(Color c) => Paint()
    ..color = c
    ..isAntiAlias = true;

  void _halo(Canvas canvas) {
    const c = Offset(0.5, 0.42);
    canvas.drawCircle(
      c,
      0.40,
      Paint()
        ..shader = RadialGradient(
          colors: [_gold.withValues(alpha: 0.38), _gold.withValues(alpha: 0.10), _gold.withValues(alpha: 0)],
          stops: const [0, 0.65, 1],
        ).createShader(Rect.fromCircle(center: c, radius: 0.40)),
    );
    // Slowly turning mandala of 12 petals (faster while thinking).
    final speed = pose.phase == CallPhase.thinking ? 0.6 : 0.08;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(pose.time * speed);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.0035
      ..color = _gold.withValues(alpha: 0.45);
    for (var i = 0; i < 12; i++) {
      canvas.save();
      canvas.rotate(i * math.pi / 6);
      final petal = Path()
        ..moveTo(0, -0.27)
        ..quadraticBezierTo(0.045, -0.32, 0, -0.37)
        ..quadraticBezierTo(-0.045, -0.32, 0, -0.27);
      canvas.drawPath(petal, line);
      canvas.restore();
    }
    canvas.drawCircle(Offset.zero, 0.265, line);
    canvas.drawCircle(Offset.zero, 0.375, line..color = _gold.withValues(alpha: 0.25));
    canvas.restore();
  }

  void _ring(Canvas canvas) {
    const c = Offset(0.5, 0.42);
    final t = pose.time;
    switch (pose.phase) {
      case CallPhase.listening:
        final r = 0.415 + pose.level * 0.045 + 0.006 * math.sin(t * 4);
        canvas.drawCircle(
          c,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.010
            ..color = _gold.withValues(alpha: 0.55 + 0.35 * pose.level),
        );
      case CallPhase.thinking:
        final p = Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 0.010
          ..color = _gold.withValues(alpha: 0.8);
        final rect = Rect.fromCircle(center: c, radius: 0.42);
        for (var i = 0; i < 3; i++) {
          canvas.drawArc(rect, t * 2.2 + i * 2 * math.pi / 3, 0.9, false, p);
        }
      case CallPhase.speaking:
        for (var i = 0; i < 2; i++) {
          final k = ((t / 1.4) + i / 2) % 1;
          canvas.drawCircle(
            c,
            0.40 + k * 0.08,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 0.008
              ..color = _gold.withValues(alpha: 0.6 * (1 - k)),
          );
        }
      case CallPhase.connecting || CallPhase.paused || CallPhase.ended:
        canvas.drawCircle(
          c,
          0.415,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.006
            ..color = _gold.withValues(alpha: 0.3),
        );
    }
  }

  void _robeAndMala(Canvas canvas) {
    // Long hair falling behind the shoulders.
    final back = Path()
      ..moveTo(0.5, 0.19)
      ..cubicTo(0.30, 0.19, 0.285, 0.40, 0.30, 0.60)
      ..cubicTo(0.31, 0.68, 0.35, 0.72, 0.40, 0.73)
      ..lineTo(0.60, 0.73)
      ..cubicTo(0.65, 0.72, 0.69, 0.68, 0.70, 0.60)
      ..cubicTo(0.715, 0.40, 0.70, 0.19, 0.5, 0.19)
      ..close();
    canvas.drawPath(back, _fill(_hair));
    // Silver locks flowing down the sides.
    final silver = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = _silver;
    for (final dx in [-1.0, 1.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(0.5 + dx * 0.10, 0.22)
          ..cubicTo(0.5 + dx * 0.19, 0.30, 0.5 + dx * 0.185, 0.48, 0.5 + dx * 0.175, 0.64),
        silver..strokeWidth = 0.007,
      );
      canvas.drawPath(
        Path()
          ..moveTo(0.5 + dx * 0.13, 0.25)
          ..cubicTo(0.5 + dx * 0.20, 0.34, 0.5 + dx * 0.195, 0.50, 0.5 + dx * 0.188, 0.60),
        silver..strokeWidth = 0.0035,
      );
    }
    // Neck, shaded under the chin.
    const neck = Rect.fromLTRB(0.463, 0.55, 0.537, 0.73);
    canvas.drawRect(
      neck,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF8E5A39), _skinShade],
          stops: [0.25, 0.6],
        ).createShader(neck),
    );
    // Saree.
    final robe = Path()
      ..moveTo(0.06, 1.02)
      ..cubicTo(0.08, 0.84, 0.20, 0.745, 0.37, 0.71)
      ..quadraticBezierTo(0.50, 0.765, 0.63, 0.71)
      ..cubicTo(0.80, 0.745, 0.92, 0.84, 0.94, 1.02)
      ..close();
    canvas.drawPath(
      robe,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_robe, _robeDark],
        ).createShader(const Rect.fromLTRB(0, 0.71, 1, 1)),
    );
    // Pallu over the left shoulder, with a gold border.
    final pallu = Path()
      ..moveTo(0.26, 0.735)
      ..cubicTo(0.40, 0.795, 0.60, 0.90, 0.80, 1.02)
      ..lineTo(0.62, 1.02)
      ..cubicTo(0.48, 0.91, 0.33, 0.825, 0.18, 0.775)
      ..close();
    canvas.drawPath(pallu, _fill(const Color(0xFFC2531A)));
    final border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.008
      ..color = _gold;
    canvas.drawPath(
      Path()
        ..moveTo(0.26, 0.735)
        ..cubicTo(0.40, 0.795, 0.60, 0.90, 0.80, 1.02),
      border,
    );
    canvas.drawPath(
      Path()
        ..moveTo(0.18, 0.775)
        ..cubicTo(0.33, 0.825, 0.48, 0.91, 0.62, 1.02),
      border..strokeWidth = 0.005,
    );
    // Rudraksha mala.
    const beads = 17;
    for (var i = 0; i < beads; i++) {
      final a = math.pi * i / (beads - 1);
      final x = 0.5 - 0.125 * math.cos(a);
      final y = 0.725 + 0.15 * math.sin(a);
      canvas.drawCircle(Offset(x, y), 0.0115, _fill(const Color(0xFF6B3A1E)));
      canvas.drawCircle(Offset(x - 0.004, y - 0.004), 0.0037, _fill(const Color(0x55FFFFFF)));
    }
    canvas.drawPath(
      Path()
        ..moveTo(0.5, 0.88)
        ..lineTo(0.489, 0.92)
        ..lineTo(0.511, 0.92)
        ..close(),
      _fill(const Color(0xFFB3261E)),
    );
  }

  void _head(Canvas canvas) {
    // Bun with a jasmine gajra.
    canvas.drawCircle(const Offset(0.5, 0.168), 0.064, _fill(_hair));
    for (var i = 0; i < 9; i++) {
      final a = math.pi * (0.1 + 0.8 * i / 8);
      canvas.drawCircle(
        Offset(0.5 - 0.066 * math.cos(a), 0.168 + 0.05 * math.sin(a)),
        0.011,
        _fill(const Color(0xFFFBF8EF)),
      );
    }
    // Ears.
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0.352, 0.405), width: 0.045, height: 0.075),
      _fill(_skinShade),
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0.648, 0.405), width: 0.045, height: 0.075),
      _fill(_skinShade),
    );
    // Face: a softer oval with a gentle chin.
    final face = Path()
      ..moveTo(0.5, 0.215)
      ..cubicTo(0.405, 0.215, 0.355, 0.29, 0.358, 0.39)
      ..cubicTo(0.36, 0.49, 0.42, 0.575, 0.5, 0.585)
      ..cubicTo(0.58, 0.575, 0.64, 0.49, 0.642, 0.39)
      ..cubicTo(0.645, 0.29, 0.595, 0.215, 0.5, 0.215)
      ..close();
    const faceRect = Rect.fromLTRB(0.355, 0.215, 0.645, 0.585);
    canvas.drawPath(
      face,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.2, -0.3),
          radius: 0.9,
          colors: [Color(0xFFDDA67C), _skin, _skinShade],
          stops: [0, 0.62, 1],
        ).createShader(faceRect),
    );
    // Cheeks.
    for (final x in [0.42, 0.58]) {
      canvas.drawCircle(
        Offset(x, 0.46),
        0.034,
        Paint()
          ..shader = RadialGradient(
            colors: [const Color(0xFFE07A72).withValues(alpha: 0.38), const Color(0x00E07A72)],
          ).createShader(Rect.fromCircle(center: Offset(x, 0.46), radius: 0.034)),
      );
    }
    // Hair framing the face, parted in the middle, with silver streaks.
    final left = Path()
      ..moveTo(0.5, 0.212)
      ..cubicTo(0.41, 0.205, 0.345, 0.26, 0.345, 0.37)
      ..cubicTo(0.35, 0.41, 0.355, 0.43, 0.36, 0.44)
      ..cubicTo(0.37, 0.33, 0.42, 0.265, 0.5, 0.245)
      ..close();
    final right = Path()
      ..moveTo(0.5, 0.212)
      ..cubicTo(0.59, 0.205, 0.655, 0.26, 0.655, 0.37)
      ..cubicTo(0.65, 0.41, 0.645, 0.43, 0.64, 0.44)
      ..cubicTo(0.63, 0.33, 0.58, 0.265, 0.5, 0.245)
      ..close();
    canvas.drawPath(left, _fill(_hair));
    canvas.drawPath(right, _fill(_hair));
    // Bindi.
    canvas.drawCircle(const Offset(0.5, 0.322), 0.0105, _fill(const Color(0xFFC81E2B)));
    // Eyebrows.
    final brow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.0075
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF3A2620);
    canvas.drawPath(
      Path()
        ..moveTo(0.408, 0.36)
        ..quadraticBezierTo(0.44, 0.342, 0.474, 0.352),
      brow,
    );
    canvas.drawPath(
      Path()
        ..moveTo(0.592, 0.36)
        ..quadraticBezierTo(0.56, 0.342, 0.526, 0.352),
      brow,
    );
    _eyes(canvas);
    // Nose and a small gold nose stud.
    canvas.drawPath(
      Path()
        ..moveTo(0.498, 0.39)
        ..quadraticBezierTo(0.488, 0.435, 0.484, 0.448)
        ..quadraticBezierTo(0.50, 0.462, 0.516, 0.448),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.005
        ..strokeCap = StrokeCap.round
        ..color = _skinShade,
    );
    canvas.drawCircle(const Offset(0.481, 0.447), 0.0055, _fill(_gold));
    _lips(canvas);
    _earrings(canvas);
  }

  void _eyes(Canvas canvas) {
    final open = pose.eyeOpen;
    for (final x in [0.442, 0.558]) {
      final eye = Rect.fromCenter(center: Offset(x, 0.392), width: 0.056, height: 0.027 * open);
      canvas.drawOval(eye, _fill(const Color(0xFFF7F1E8)));
      if (open > 0.3) {
        canvas.save();
        canvas.clipPath(Path()..addOval(eye));
        canvas.drawCircle(Offset(x, 0.393 - 0.007 * pose.lookUp), 0.0115, _fill(const Color(0xFF2E1C14)));
        canvas.drawCircle(Offset(x + 0.004, 0.389 - 0.007 * pose.lookUp), 0.0035, _fill(const Color(0xCCFFFFFF)));
        canvas.restore();
      }
      // Kajal along the upper lid, with a small wing.
      final kajal = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.0055
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF1E1410);
      canvas.drawArc(eye.inflate(0.002), math.pi * 1.02, math.pi * 0.96, false, kajal);
      final outer = x < 0.5 ? -1.0 : 1.0;
      canvas.drawLine(Offset(x + outer * 0.03, 0.391), Offset(x + outer * 0.04, 0.384), kajal..strokeWidth = 0.004);
    }
  }

  void _lips(Canvas canvas) {
    final open = pose.mouth.clamp(0.0, 1.0);
    const y = 0.508;
    final w = 0.064 - open * 0.008;
    final gap = 0.002 + open * 0.03;
    const lip = Color(0xFFB5485A);
    // Mouth opening.
    if (open > 0.04) {
      final inner = Rect.fromCenter(center: Offset(0.5, y + gap / 2), width: w * 0.78, height: gap);
      canvas.drawOval(inner, _fill(const Color(0xFF4E1C22)));
      if (open > 0.35) {
        canvas.save();
        canvas.clipPath(Path()..addOval(inner));
        canvas.drawRect(
          Rect.fromLTWH(inner.left, inner.top, inner.width, inner.height * 0.3),
          _fill(const Color(0xFFF3EDE2)),
        );
        canvas.restore();
      }
    }
    // Upper lip (cupid's bow).
    final upper = Path()
      ..moveTo(0.5 - w / 2, y)
      ..cubicTo(0.5 - w * 0.32, y - 0.012, 0.5 - w * 0.12, y - 0.014, 0.5, y - 0.007)
      ..cubicTo(0.5 + w * 0.12, y - 0.014, 0.5 + w * 0.32, y - 0.012, 0.5 + w / 2, y)
      ..cubicTo(0.5 + w * 0.2, y + 0.002, 0.5 - w * 0.2, y + 0.002, 0.5 - w / 2, y)
      ..close();
    canvas.drawPath(upper, _fill(lip));
    // Lower lip, moving down as the mouth opens.
    final ly = y + gap;
    final lower = Path()
      ..moveTo(0.5 - w / 2 + 0.004, ly - 0.001)
      ..cubicTo(0.5 - w * 0.2, ly + 0.002, 0.5 + w * 0.2, ly + 0.002, 0.5 + w / 2 - 0.004, ly - 0.001)
      ..cubicTo(0.5 + w * 0.3, ly + 0.017, 0.5 - w * 0.3, ly + 0.017, 0.5 - w / 2 + 0.004, ly - 0.001)
      ..close();
    canvas.drawPath(lower, _fill(const Color(0xFFC25A6A)));
    canvas.drawCircle(Offset(0.5 + w * 0.12, ly + 0.006), 0.003, _fill(const Color(0x40FFFFFF)));
  }

  void _earrings(Canvas canvas) {
    for (final x in [0.352, 0.648]) {
      canvas.drawCircle(Offset(x, 0.437), 0.0075, _fill(_gold));
      final dome = Path()
        ..moveTo(x - 0.017, 0.468)
        ..quadraticBezierTo(x, 0.43, x + 0.017, 0.468)
        ..close();
      canvas.drawPath(dome, _fill(_gold));
      for (var i = -2; i <= 2; i++) {
        canvas.drawCircle(Offset(x + i * 0.0075, 0.473), 0.0028, _fill(const Color(0xFFF2D38A)));
      }
    }
  }

  @override
  bool shouldRepaint(GuruPainter oldDelegate) => true;
}
