// lib/features/games/templates/rocket_shooter/rocket_shooter_art.dart — the painted art of Rocket Shooter (v5 G3).
//
//   ShooterLook            every colour of the scene, made from the age's GamePalette and two theme tokens (danger,
//                          success). The scene is always deep space: the palette's ink, darkened, with its accents
//   paintShooterBackdrop   the sky: a gradient, a nebula, a far planet and star dust, recorded ONCE per size
//   paintShooterRocket     the rocket, nose up, centred on the origin, recorded once per size and per gun: gun 2
//                          carries a cannon on each wing, gun 3 a third one on the nose and gold trim (Hubs U1)
//   paintShooterBubble     a power-up bubble: a shield or an hourglass inside a glass ball (Hubs U1)
//   paintShooterCapsule    an answer capsule with its text (one picture per target per wave)
//   paintShooterBoss       the boss ship
//   shooterFlamePath       the unit flame (drawn scaled, so a flicker allocates nothing)
//   shooterRamp            a colour at 12 alphas (a fading particle picks one, no Color is made per frame)
//
// No raw colour: a shade is the palette's colour with its lightness / saturation turned.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';

import 'rocket_shooter_round.dart' show ShooterPower;

/// [c] with its lightness and saturation multiplied.
Color shooterShade(Color c, {double light = 1, double sat = 1}) {
  final h = HSLColor.fromColor(c);
  return h.withLightness((h.lightness * light).clamp(0.0, 1.0)).withSaturation((h.saturation * sat).clamp(0.0, 1.0)).toColor();
}

/// How many alpha steps a ramp has.
const int kShooterRamp = 12;

/// [c] from clear to solid in [kShooterRamp] steps.
List<Color> shooterRamp(Color c) => [for (var i = 0; i < kShooterRamp; i++) c.withValues(alpha: i / (kShooterRamp - 1))];

class ShooterLook {
  const ShooterLook({
    required this.deep,
    required this.dusk,
    required this.nebulaA,
    required this.nebulaB,
    required this.star,
    required this.hull,
    required this.hullShade,
    required this.trim,
    required this.glass,
    required this.flame,
    required this.bolt,
    required this.text,
    required this.gold,
    required this.danger,
    required this.success,
    required this.boss,
    required this.bossGlow,
    required this.tints,
  });

  /// The sky, top and bottom.
  final Color deep, dusk;
  final Color nebulaA, nebulaB, star;
  final Color hull, hullShade, trim, glass, flame, bolt;

  /// Text and icons on the scene.
  final Color text;
  final Color gold, danger, success;
  final Color boss, bossGlow;

  /// The glow of the capsules, by column (never by right / wrong).
  final List<Color> tints;

  factory ShooterLook.from(GamePalette p, {required Color danger, required Color success}) {
    final deep = shooterShade(p.ink, light: 0.4, sat: 1.1);
    Color bright(Color c) {
      final h = HSLColor.fromColor(c);
      return h.withLightness(h.lightness.clamp(0.56, 0.74)).withSaturation(math.max(h.saturation, 0.6)).toColor();
    }

    final a = bright(p.accent), b = bright(p.accent2), g = bright(p.gold), sky = bright(p.skyTop);
    return ShooterLook(
      deep: deep,
      dusk: shooterShade(Color.lerp(p.ink, p.accent, 0.34)!, light: 0.6),
      nebulaA: Color.lerp(sky, b, 0.35)!,
      nebulaB: a,
      star: p.paper,
      hull: p.paper,
      hullShade: Color.lerp(p.paper, p.ink, 0.34)!,
      trim: b,
      glass: a,
      flame: g,
      bolt: Color.lerp(a, p.paper, 0.35)!,
      text: p.paper,
      gold: g,
      danger: bright(danger),
      success: bright(success),
      boss: Color.lerp(deep, b, 0.36)!,
      bossGlow: b,
      tints: [a, b, g, Color.lerp(a, b, 0.5)!],
    );
  }
}

/// The sky of the round at [size]: recorded once, drawn every frame.
ui.Picture paintShooterBackdrop(Size size, ShooterLook k, {int seed = 7}) {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  final r = Offset.zero & size;
  c.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [k.deep, Color.lerp(k.deep, k.dusk, 0.55)!, k.dusk],
          stops: const [0, 0.62, 1],
        ).createShader(r));
  final rng = math.Random(seed);
  final d = size.longestSide;
  void blob(Offset at, double radius, Color col, double alpha) {
    c.drawCircle(
        at,
        radius,
        Paint()
          ..shader = RadialGradient(colors: [col.withValues(alpha: alpha), col.withValues(alpha: alpha * 0.38), col.withValues(alpha: 0)], stops: const [0, 0.45, 1])
              .createShader(Rect.fromCircle(center: at, radius: radius)));
  }

  // the nebula: three soft clouds on a diagonal, two more as its haze
  blob(Offset(size.width * 0.16, size.height * 0.28), d * 0.44, k.nebulaA, 0.22);
  blob(Offset(size.width * 0.88, size.height * 0.58), d * 0.46, k.nebulaB, 0.17);
  blob(Offset(size.width * 0.5, size.height * 0.86), d * 0.36, k.nebulaA, 0.12);
  blob(Offset(size.width * 0.68, size.height * 0.14), d * 0.2, k.trim, 0.07);
  blob(Offset(size.width * 0.3, size.height * 0.62), d * 0.2, k.nebulaB, 0.09);
  // star dust
  final dust = Paint()..color = k.star.withValues(alpha: 0.34);
  final n = (size.width * size.height / 5200).clamp(60, 420).toInt();
  for (var i = 0; i < n; i++) {
    c.drawCircle(Offset(rng.nextDouble() * size.width, rng.nextDouble() * size.height), 0.4 + rng.nextDouble() * 0.7, dust);
  }
  // a few bright stars with a cross
  final glint = Paint()
    ..color = k.star.withValues(alpha: 0.5)
    ..strokeWidth = 1
    ..strokeCap = StrokeCap.round;
  for (var i = 0; i < 7; i++) {
    final o = Offset(rng.nextDouble() * size.width, rng.nextDouble() * size.height * 0.8);
    final l = 3.0 + rng.nextDouble() * 3;
    c.drawLine(o.translate(-l, 0), o.translate(l, 0), glint);
    c.drawLine(o.translate(0, -l), o.translate(0, l), glint);
    c.drawCircle(o, 1.2, Paint()..color = k.star.withValues(alpha: 0.9));
  }
  // a far planet with a ring, faint: the answers pass in front of it
  final pr = (size.shortestSide * 0.1).clamp(22.0, 70.0);
  final pc = Offset(size.width * 0.86, size.height * 0.3);
  final body = Rect.fromCircle(center: pc, radius: pr);
  c.drawCircle(pc, pr * 1.6, Paint()..shader = RadialGradient(colors: [k.nebulaB.withValues(alpha: 0.14), k.nebulaB.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: pc, radius: pr * 1.6)));
  c.drawCircle(
      pc,
      pr,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.45, -0.5),
          radius: 1.1,
          colors: [Color.lerp(k.nebulaB, k.star, 0.25)!.withValues(alpha: 0.4), Color.lerp(k.deep, k.nebulaB, 0.4)!.withValues(alpha: 0.5), k.deep.withValues(alpha: 0.6)],
          stops: const [0, 0.58, 1],
        ).createShader(body));
  c.save();
  c.translate(pc.dx, pc.dy);
  c.rotate(-0.38);
  c.drawOval(
      Rect.fromCenter(center: Offset.zero, width: pr * 3.1, height: pr * 0.62),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, pr * 0.045)
        ..color = k.gold.withValues(alpha: 0.2));
  c.restore();
  return rec.endRecording();
}

/// The width of a rocket [h] tall.
double shooterRocketWidth(double h) => h * 0.66;

/// How far from the middle the wing cannons of a rocket [h] tall sit (their bolts start there).
double shooterGunOffset(double h) => shooterRocketWidth(h) * 0.37;

/// The rocket, nose up, centred on the origin. [gun] 2 adds the wing cannons, 3 the nose cannon and gold trim.
ui.Picture paintShooterRocket(double h, ShooterLook k, {int gun = 1}) {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  final w = shooterRocketWidth(h);
  if (gun >= 3) {
    // the nose cannon, behind the body: a barrel with a gold muzzle
    final barrel = Rect.fromCenter(center: Offset(0, -h * 0.5), width: w * 0.1, height: h * 0.2);
    c.drawRRect(RRect.fromRectAndRadius(barrel, Radius.circular(w * 0.03)), Paint()..color = k.hullShade);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(barrel.left - w * 0.015, barrel.top, barrel.right + w * 0.015, barrel.top + h * 0.035), Radius.circular(w * 0.02)),
        Paint()..color = k.gold);
  }
  final top = -h / 2, bw = w * 0.31;
  final body = Path()
    ..moveTo(0, top)
    ..cubicTo(bw * 0.95, top + h * 0.2, bw * 1.12, top + h * 0.42, bw, h * 0.34)
    ..lineTo(bw * 0.62, h * 0.43)
    ..lineTo(-bw * 0.62, h * 0.43)
    ..lineTo(-bw, h * 0.34)
    ..cubicTo(-bw * 1.12, top + h * 0.42, -bw * 0.95, top + h * 0.2, 0, top)
    ..close();
  Path fin(double s) => Path()
    ..moveTo(s * bw * 0.86, h * 0.06)
    ..cubicTo(s * w * 0.46, h * 0.16, s * w * 0.52, h * 0.36, s * w * 0.5, h * 0.5)
    ..lineTo(s * bw * 0.7, h * 0.36)
    ..close();
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(1.0, h * 0.022)
    ..strokeJoin = StrokeJoin.round
    ..color = k.deep.withValues(alpha: 0.75);
  final finPaint = Paint()..color = k.trim;
  for (final s in const [-1.0, 1.0]) {
    c.drawPath(fin(s), finPaint);
    c.drawPath(fin(s), line);
  }
  if (gun >= 2) {
    // a cannon on each wing: a strut to the body, a barrel, a bright muzzle
    final off = shooterGunOffset(h);
    final metal = Paint()..color = Color.lerp(k.hullShade, k.deep, 0.25)!;
    final tip = Paint()..color = gun >= 3 ? k.gold : Color.lerp(k.trim, k.star, 0.45)!;
    for (final s in const [-1.0, 1.0]) {
      c.drawRect(Rect.fromLTRB(math.min(s * bw * 0.8, s * off), h * 0.1, math.max(s * bw * 0.8, s * off), h * 0.15), metal);
      final barrel = RRect.fromRectAndRadius(Rect.fromLTRB(s * off - w * 0.055, -h * 0.14, s * off + w * 0.055, h * 0.24), Radius.circular(w * 0.04));
      c.drawRRect(barrel, Paint()..color = k.hull);
      c.drawRRect(barrel, line);
      c.drawRect(Rect.fromLTRB(s * off - w * 0.055, h * 0.02, s * off + w * 0.055, h * 0.06), Paint()..color = k.trim);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(s * off - w * 0.07, -h * 0.17, s * off + w * 0.07, -h * 0.125), Radius.circular(w * 0.02)), tip);
    }
  }
  // the middle fin
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(0, h * 0.31), width: w * 0.07, height: h * 0.3), Radius.circular(w * 0.04)), Paint()..color = shooterShade(k.trim, light: 0.8));
  // the nozzle
  final nozzle = Path()
    ..moveTo(-bw * 0.56, h * 0.42)
    ..lineTo(bw * 0.56, h * 0.42)
    ..lineTo(bw * 0.74, h * 0.5)
    ..lineTo(-bw * 0.74, h * 0.5)
    ..close();
  c.drawPath(nozzle, Paint()..color = Color.lerp(k.hullShade, k.deep, 0.5)!);
  c.drawPath(body, Paint()..shader = LinearGradient(colors: [k.hull, k.hull, k.hullShade], stops: const [0, 0.5, 1]).createShader(Rect.fromLTRB(-bw, top, bw, h * 0.43)));
  c.save();
  c.clipPath(body);
  // the nose cone and a band
  c.drawRect(Rect.fromLTRB(-w, top, w, top + h * 0.24), Paint()..color = k.trim);
  c.drawRect(Rect.fromLTRB(-w, h * 0.22, w, h * 0.27), Paint()..color = gun >= 3 ? k.gold : k.trim);
  // a gloss down the lit side
  c.drawRect(Rect.fromLTRB(-bw * 0.62, top, -bw * 0.34, h * 0.4), Paint()..color = k.star.withValues(alpha: 0.5));
  c.restore();
  c.drawPath(body, line);
  // the window
  final wc = Offset(0, -h * 0.07), wr = w * 0.165;
  c.drawCircle(wc, wr * 1.34, Paint()..color = k.hullShade);
  c.drawCircle(wc, wr, Paint()..shader = RadialGradient(center: const Alignment(-0.4, -0.5), colors: [Color.lerp(k.glass, k.star, 0.6)!, k.glass, shooterShade(k.glass, light: 0.55)]).createShader(Rect.fromCircle(center: wc, radius: wr)));
  c.drawCircle(wc.translate(-wr * 0.34, -wr * 0.36), wr * 0.24, Paint()..color = k.star.withValues(alpha: 0.85));
  return rec.endRecording();
}

/// The flame at unit size: from the nozzle at the origin down to (0, 1), 0.5 wide.
Path shooterFlamePath() => Path()
  ..moveTo(-0.24, 0)
  ..cubicTo(-0.34, 0.3, -0.16, 0.66, 0, 1)
  ..cubicTo(0.16, 0.66, 0.34, 0.3, 0.24, 0)
  ..close();

/// An answer capsule [size] big around the origin, with [text] in the middle and a glow of [tint].
ui.Picture paintShooterCapsule(Size size, TextPainter text, ShooterLook k, Color tint, {bool pod = false}) {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  final r = Rect.fromCenter(center: Offset.zero, width: size.width, height: size.height);
  final rad = Radius.circular(math.min(size.height / 2, pod ? 14 : 20));
  final rr = RRect.fromRectAndRadius(r, rad);
  // the glow: wider and fainter rings instead of a blur (cheap on every renderer)
  for (var i = 4; i >= 1; i--) {
    c.drawRRect(
        rr.inflate(i * 2.6),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = tint.withValues(alpha: 0.2 / i));
  }
  c.drawRRect(rr, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(k.deep, tint, 0.4)!, Color.lerp(k.deep, tint, 0.14)!]).createShader(r));
  // rock flecks, so a capsule reads as a thing in space and not as a button
  c.save();
  c.clipRRect(rr);
  final rng = math.Random(text.plainText.hashCode ^ size.width.toInt());
  final fleck = Paint()..color = tint.withValues(alpha: 0.13);
  for (var i = 0; i < 5; i++) {
    c.drawCircle(Offset(r.left + rng.nextDouble() * r.width, r.top + rng.nextDouble() * r.height), 3 + rng.nextDouble() * 7, fleck);
  }
  c.drawRect(Rect.fromLTRB(r.left, r.top, r.right, r.top + r.height * 0.42), Paint()..color = k.star.withValues(alpha: 0.07));
  c.restore();
  c.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = Color.lerp(tint, k.star, 0.25)!);
  // the two lights at its ends
  final light = Paint()..color = Color.lerp(tint, k.star, 0.55)!;
  c.drawCircle(Offset(r.left + 7, 0), 2.2, light);
  c.drawCircle(Offset(r.right - 7, 0), 2.2, light);
  text.paint(c, Offset(-text.width / 2, -text.height / 2));
  return rec.endRecording();
}

/// The boss ship [size] big around the origin: a bridge on swept wings, a keel its weak points hang from.
ui.Picture paintShooterBoss(Size size, ShooterLook k) {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  final w = size.width, h = size.height;
  final hull = Path()
    ..moveTo(-w * 0.5, h * 0.04)
    ..lineTo(-w * 0.36, -h * 0.14)
    ..lineTo(-w * 0.16, -h * 0.24)
    ..lineTo(-w * 0.11, -h * 0.5)
    ..lineTo(w * 0.11, -h * 0.5)
    ..lineTo(w * 0.16, -h * 0.24)
    ..lineTo(w * 0.36, -h * 0.14)
    ..lineTo(w * 0.5, h * 0.04)
    ..lineTo(w * 0.4, h * 0.2)
    ..lineTo(w * 0.2, h * 0.28)
    ..lineTo(w * 0.1, h * 0.5)
    ..lineTo(-w * 0.1, h * 0.5)
    ..lineTo(-w * 0.2, h * 0.28)
    ..lineTo(-w * 0.4, h * 0.2)
    ..close();
  for (var i = 3; i >= 1; i--) {
    c.drawPath(
        hull,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 + i * 4
          ..strokeJoin = StrokeJoin.round
          ..color = k.bossGlow.withValues(alpha: 0.12 / i));
  }
  final r = Rect.fromCenter(center: Offset.zero, width: w, height: h);
  c.drawPath(hull, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(k.boss, k.star, 0.3)!, k.boss, Color.lerp(k.boss, k.deep, 0.7)!], stops: const [0, 0.42, 1]).createShader(r));
  c.save();
  c.clipPath(hull);
  final plate = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2
    ..color = k.deep.withValues(alpha: 0.5);
  for (final s in const [-1.0, 1.0]) {
    c.drawLine(Offset(s * w * 0.16, -h * 0.24), Offset(s * w * 0.2, h * 0.28), plate);
    c.drawLine(Offset(s * w * 0.36, -h * 0.14), Offset(s * w * 0.3, h * 0.24), plate);
    c.drawLine(Offset(s * w * 0.11, -h * 0.5), Offset(s * w * 0.16, -h * 0.24), plate);
  }
  // a lit band along the wings and the shade of the belly
  c.drawRect(Rect.fromLTRB(-w * 0.5, h * 0.02, w * 0.5, h * 0.09), Paint()..color = k.bossGlow.withValues(alpha: 0.34));
  c.drawRect(Rect.fromLTRB(-w * 0.5, h * 0.09, w * 0.5, h * 0.5), Paint()..color = k.deep.withValues(alpha: 0.28));
  c.restore();
  c.drawPath(
      hull,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round
        ..color = Color.lerp(k.bossGlow, k.star, 0.25)!);
  final eye = Paint()..color = Color.lerp(k.gold, k.star, 0.3)!;
  final lamp = Paint()..color = Color.lerp(k.glass, k.star, 0.4)!;
  for (final s in const [-1.0, 1.0]) {
    // the visor: two slanted eyes
    final e = Path()
      ..moveTo(s * w * 0.03, -h * 0.1)
      ..lineTo(s * w * 0.14, -h * 0.2)
      ..lineTo(s * w * 0.125, -h * 0.02)
      ..lineTo(s * w * 0.03, h * 0.0)
      ..close();
    c.drawPath(
        e,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeJoin = StrokeJoin.round
          ..color = k.gold.withValues(alpha: 0.24));
    c.drawPath(e, eye);
    // the running lights of the wings
    for (final x in const [0.26, 0.33, 0.4]) {
      c.drawCircle(Offset(s * w * x, h * 0.055), math.max(1.4, h * 0.022), lamp);
    }
    // the engines at the wing roots
    final at = Offset(s * w * 0.3, h * 0.25);
    c.drawCircle(at, h * 0.11, Paint()..color = k.gold.withValues(alpha: 0.16));
    c.drawCircle(at, h * 0.055, Paint()..color = Color.lerp(k.gold, k.star, 0.4)!);
  }
  return rec.endRecording();
}

/// A power-up bubble of radius [r] around the origin: a glass ball with a shield or an hourglass inside. Recorded
/// once per size; no text, so it reads the same in every language.
ui.Picture paintShooterBubble(double r, ShooterLook k, ShooterPower kind) {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  final tint = kind == ShooterPower.shield ? k.tints[0] : k.tints[1];
  final ball = Rect.fromCircle(center: Offset.zero, radius: r);
  for (var i = 3; i >= 1; i--) {
    c.drawCircle(
        Offset.zero,
        r + i * 2.6,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = tint.withValues(alpha: 0.22 / i));
  }
  c.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.45),
          radius: 1.05,
          colors: [Color.lerp(tint, k.star, 0.5)!.withValues(alpha: 0.55), Color.lerp(k.deep, tint, 0.5)!.withValues(alpha: 0.9), Color.lerp(k.deep, tint, 0.2)!],
          stops: const [0, 0.6, 1],
        ).createShader(ball));
  c.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.6, r * 0.1)
        ..color = Color.lerp(tint, k.star, 0.45)!);
  final ink = Paint()..color = k.star;
  final cut = Paint()..color = Color.lerp(k.deep, tint, 0.45)!;
  final s = r * 0.5;
  if (kind == ShooterPower.shield) {
    Path shield(double q) => Path()
      ..moveTo(0, -q)
      ..lineTo(q * 0.86, -q * 0.62)
      ..cubicTo(q * 0.86, q * 0.2, q * 0.5, q * 0.78, 0, q * 1.08)
      ..cubicTo(-q * 0.5, q * 0.78, -q * 0.86, q * 0.2, -q * 0.86, -q * 0.62)
      ..close();
    c.drawPath(shield(s), ink);
    c.drawPath(shield(s * 0.6), cut);
  } else {
    // an hourglass: two bulbs between two bars
    final glass = Path()
      ..moveTo(-s * 0.72, -s * 0.84)
      ..lineTo(s * 0.72, -s * 0.84)
      ..lineTo(s * 0.12, 0)
      ..lineTo(s * 0.72, s * 0.84)
      ..lineTo(-s * 0.72, s * 0.84)
      ..lineTo(-s * 0.12, 0)
      ..close();
    c.drawPath(glass, ink);
    c.drawPath(
        Path()
          ..moveTo(-s * 0.4, s * 0.66)
          ..lineTo(s * 0.4, s * 0.66)
          ..lineTo(0, s * 0.18)
          ..close(),
        cut);
    final bar = Paint()
      ..color = k.star
      ..strokeWidth = math.max(1.6, s * 0.24)
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset(-s * 0.86, -s), Offset(s * 0.86, -s), bar);
    c.drawLine(Offset(-s * 0.86, s), Offset(s * 0.86, s), bar);
  }
  // the gloss
  c.drawCircle(Offset(-r * 0.42, -r * 0.46), r * 0.14, Paint()..color = k.star.withValues(alpha: 0.8));
  return rec.endRecording();
}
