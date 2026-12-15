// lib/features/games/learner/games_owl.dart — the games' owl on the hero of "العب وتعلّم" (Stu2Games `.gm-owl`):
// drawn in code on the design's 120 x 132 grid, in the kit's accents (no hex here). It wears the learner's hat
// (`equipped.hat`): a crown key draws the crown, a helmet / racer key the helmet, anything else (or none) the
// graduation cap of the design; an outfit draws the scarf. It bobs on ONE decorative loop (syncMotionLoop, parked
// under Reduce motion).
//
//   GamesOwl(equipped: profile.equipped, width: 120)
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/kit_palette.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_display.dart' show syncMotionLoop;

/// The owl's colours (resolved once per build from the kit).
class _OwlInk {
  const _OwlInk({
    required this.body,
    required this.belly,
    required this.feather,
    required this.dark,
    required this.cap,
    required this.beak,
    required this.gold,
    required this.scarf,
    required this.helmet,
    required this.shadow,
    required this.eye,
  });

  final Color body, belly, feather, dark, cap, beak, gold, scarf, helmet, shadow, eye;

  @override
  bool operator ==(Object o) =>
      o is _OwlInk && o.body == body && o.belly == belly && o.dark == dark && o.beak == beak && o.scarf == scarf;

  @override
  int get hashCode => Object.hash(body, belly, dark, beak, scarf);
}

enum _Hat { cap, crown, helmet }

class GamesOwl extends StatefulWidget {
  const GamesOwl({super.key, this.equipped = const {}, this.width = 120, this.accent = AppAccent.grape});

  /// The body's colour (pink on the winner's sheet).
  final AppAccent accent;

  final Map<String, String?> equipped;

  /// The drawn width; the height follows the design's 120 : 132.
  final double width;

  @override
  State<GamesOwl> createState() => _GamesOwlState();
}

class _GamesOwlState extends State<GamesOwl> with SingleTickerProviderStateMixin {
  late final AnimationController _bob = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncMotionLoop(context, _bob, rest: 0.0);
  }

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final sky = kit.accent(AppAccent.sky), sun = kit.accent(AppAccent.sun);
    final ink = _OwlInk(
      body: kit.accent(widget.accent).color,
      belly: sky.tint,
      feather: sky.color.withValues(alpha: 0.35),
      dark: kit.deep,
      cap: kit.ink,
      beak: kit.warmTone.color,
      gold: sun.color,
      scarf: sky.color,
      helmet: kit.accent(AppAccent.pink).color,
      shadow: kit.deep.withValues(alpha: 0.18),
      eye: c.onHero,
    );
    final hatKey = (widget.equipped['hat'] ?? '').toLowerCase();
    final hat = hatKey.contains('crown')
        ? _Hat.crown
        : hatKey.contains('helmet') || hatKey.contains('racer')
            ? _Hat.helmet
            : _Hat.cap;
    final scarf = (widget.equipped['outfit'] ?? '').isNotEmpty;
    final w = widget.width;
    return ExcludeSemantics(
      child: SizedBox(
        width: w,
        height: w * 132 / 120,
        child: AnimatedBuilder(
          animation: _bob,
          builder: (context, child) => Transform.translate(
            offset: Offset(0, -math.sin(_bob.value * 2 * math.pi).abs() * w * 0.05),
            child: child,
          ),
          child: RepaintBoundary(child: CustomPaint(painter: _OwlPainter(ink, hat, scarf))),
        ),
      ),
    );
  }
}

class _OwlPainter extends CustomPainter {
  _OwlPainter(this.ink, this.hat, this.scarf);

  final _OwlInk ink;
  final _Hat hat;
  final bool scarf;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 120, size.height / 132);
    Paint fill(Color c) => Paint()..color = c;
    Paint stroke(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;

    // the floor shadow
    canvas.drawOval(Rect.fromCenter(center: const Offset(60, 124), width: 68, height: 12), fill(ink.shadow));
    // the ears
    canvas.drawPath(
        Path()
          ..moveTo(26, 36)
          ..lineTo(20, 12)
          ..lineTo(42, 25)
          ..close()
          ..moveTo(94, 36)
          ..lineTo(100, 12)
          ..lineTo(78, 25)
          ..close(),
        fill(ink.body));
    // the body
    canvas.drawPath(
        Path()
          ..moveTo(60, 20)
          ..cubicTo(32, 20, 18, 42, 18, 70)
          ..cubicTo(18, 100, 36, 118, 60, 118)
          ..cubicTo(84, 118, 102, 100, 102, 70)
          ..cubicTo(102, 42, 88, 20, 60, 20)
          ..close(),
        fill(ink.body));
    // the belly and its feathers
    canvas.drawOval(Rect.fromCenter(center: const Offset(60, 86), width: 50, height: 54), fill(ink.belly));
    final feathers = stroke(ink.feather, 2);
    for (final (x, y) in [(48.0, 80.0), (64.0, 80.0), (52.0, 92.0), (60.0, 92.0)]) {
      canvas.drawPath(
          Path()
            ..moveTo(x, y)
            ..quadraticBezierTo(x + 4, y + 3, x + 8, y),
          feathers);
    }
    // the wings
    final wing = fill(ink.dark.withValues(alpha: 0.35));
    canvas.drawPath(
        Path()
          ..moveTo(18, 70)
          ..cubicTo(11, 80, 13, 96, 25, 102)
          ..cubicTo(27, 90, 27, 79, 18, 70)
          ..close()
          ..moveTo(102, 70)
          ..cubicTo(109, 80, 107, 96, 95, 102)
          ..cubicTo(93, 90, 93, 79, 102, 70)
          ..close(),
        wing);
    // the eyes
    final white = fill(ink.eye);
    canvas.drawCircle(const Offset(44, 54), 15, white);
    canvas.drawCircle(const Offset(76, 54), 15, white);
    canvas.drawCircle(const Offset(46, 56), 7.5, fill(ink.dark));
    canvas.drawCircle(const Offset(74, 56), 7.5, fill(ink.dark));
    canvas.drawCircle(const Offset(48.5, 53), 2.5, white);
    canvas.drawCircle(const Offset(76.5, 53), 2.5, white);
    // the beak and the feet
    canvas.drawPath(
        Path()
          ..moveTo(54, 66)
          ..lineTo(60, 75)
          ..lineTo(66, 66)
          ..close(),
        fill(ink.beak));
    final feet = stroke(ink.beak, 3);
    canvas.drawLine(const Offset(48, 116), const Offset(44, 122), feet);
    canvas.drawLine(const Offset(52, 116), const Offset(52, 123), feet);
    canvas.drawLine(const Offset(68, 116), const Offset(68, 123), feet);
    canvas.drawLine(const Offset(72, 116), const Offset(76, 122), feet);
    if (scarf) {
      canvas.drawPath(
          Path()
            ..moveTo(28, 100)
            ..cubicTo(40, 108, 80, 108, 92, 100)
            ..lineTo(94, 109)
            ..cubicTo(80, 118, 40, 118, 26, 109)
            ..close(),
          fill(ink.scarf));
    }
    switch (hat) {
      case _Hat.cap:
        canvas.drawPath(
            Path()
              ..moveTo(26, 22)
              ..lineTo(60, 9)
              ..lineTo(94, 22)
              ..lineTo(60, 35)
              ..close(),
            fill(ink.dark));
        canvas.drawPath(
            Path()
              ..moveTo(40, 27)
              ..lineTo(40, 36)
              ..cubicTo(50, 42, 70, 42, 80, 36)
              ..lineTo(80, 27)
              ..close(),
            fill(ink.cap));
        canvas.drawLine(const Offset(88, 24), const Offset(88, 38), stroke(ink.gold, 2.5)..strokeCap = StrokeCap.butt);
        canvas.drawCircle(const Offset(88, 40), 3, fill(ink.gold));
      case _Hat.crown:
        canvas.drawPath(
            Path()
              ..moveTo(36, 28)
              ..lineTo(42, 8)
              ..lineTo(51, 19)
              ..lineTo(60, 4)
              ..lineTo(69, 19)
              ..lineTo(78, 8)
              ..lineTo(84, 28)
              ..close(),
            fill(ink.gold));
        canvas.drawCircle(const Offset(60, 18), 3, white);
      case _Hat.helmet:
        canvas.drawPath(
            Path()
              ..moveTo(22, 34)
              ..cubicTo(26, 12, 94, 12, 98, 34)
              ..close(),
            fill(ink.helmet));
        canvas.drawLine(const Offset(30, 26), const Offset(90, 26), stroke(ink.eye, 3)..strokeCap = StrokeCap.butt);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OwlPainter o) => o.ink != ink || o.hat != hat || o.scarf != scarf;
}
