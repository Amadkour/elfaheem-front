// lib/features/games/templates/jump_runner/jump_runner_art.dart — everything Jump Runner draws (hubs E2). No image
// files: vector shapes in the colours of the game palette and the kit's accents, each drawn ONCE into a sheet or a tile.
//
//   RunLook        the colours, derived once
//   RunSheet       one ui.Image with a source rect per sprite; [RunSheet.build] packs and records it
//   RunCell        what a sheet is built from: a size and a painter around the cell's centre
//   RunOwl         the frames of the hero: the games' owl (learner/games_owl.dart) turned to the side it runs to, with
//                  trainers and a scarf. 12 frames of a stride, take-off, fall, wing beats, slide, stumble, cheer
//   runPropCells   the obstacles (books, pencils, a book tower, a storm cloud, a paper plane), the coin, the shield, …
//   runSignCell    an answer: a paper banner between two poles · runIslandCell   a floating island under it
//   runLayer       a tile of the scenery that repeats without a seam: the far hills, the near hills, the road
//   runRamp        a colour in [kRunRamp] steps of alpha, so a frame mixes no colour
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';

import 'jump_runner_round.dart' show RunThing;

const int kRunRamp = 12;

/// Index 0 = clear, [kRunRamp] = the colour itself.
List<Color> runRamp(Color c) => [for (var i = 0; i <= kRunRamp; i++) c.withValues(alpha: c.a * i / kRunRamp)];

class RunLook {
  const RunLook({
    required this.signs,
    required this.ink,
    required this.paper,
    required this.gold,
    required this.leaf,
    required this.grass,
    required this.grassLight,
    required this.soil,
    required this.soilDark,
    required this.far,
    required this.mid,
    required this.cloud,
    required this.body,
    required this.belly,
    required this.dark,
    required this.cap,
    required this.beak,
    required this.scarf,
    required this.shoe,
    required this.success,
    required this.danger,
    required this.onSky,
    required this.outline,
    this.hat = '',
  });

  /// [signs]: the accents of the kit (the design's balloon colours). They say nothing about right or wrong.
  factory RunLook.from(
    AgeTheme t, {
    required List<Color> signs,
    required Color leaf,
    required Color body,
    required Color belly,
    required Color dark,
    required Color cap,
    required Color beak,
    required Color scarf,
    required Color shoe,
    required Color success,
    required Color danger,
    String hat = '',
  }) {
    final p = t.palette;
    final grass = Color.lerp(p.near, leaf, 0.34)!;
    final soil = Color.lerp(Color.lerp(p.gold, p.hair, 0.58)!, p.near, 0.06)!;
    return RunLook(
      signs: [for (final f in signs) _forWord(f, p)],
      ink: p.ink,
      paper: p.paper,
      gold: p.gold,
      leaf: leaf,
      grass: grass,
      grassLight: Color.lerp(grass, p.paper, 0.32)!,
      soil: soil,
      soilDark: Color.lerp(soil, p.hair, 0.6)!,
      far: Color.lerp(p.far, p.skyMid, 0.45)!,
      mid: Color.lerp(p.mid, p.far, 0.35)!,
      cloud: p.cloud,
      body: body,
      belly: belly,
      dark: dark,
      cap: cap,
      beak: beak,
      scarf: scarf,
      shoe: shoe,
      success: success,
      danger: danger,
      onSky: t.onSky,
      outline: t.outline,
      hat: hat,
    );
  }

  /// A sign carries its word in white, as the design's balloons do: a little deeper where white would not read (3 : 1).
  /// A yellow stays yellow and takes a dark word.
  static Color _forWord(Color c, GamePalette p) {
    if (c.computeLuminance() > 0.5) return c;
    var out = c;
    for (var i = 1; i <= 10 && 1.05 / (out.computeLuminance() + 0.05) < 3.3; i++) {
      out = Color.lerp(c, p.ink, i * 0.04)!;
    }
    return out;
  }

  final List<Color> signs;
  final Color ink, paper, gold, leaf, grass, grassLight, soil, soilDark, far, mid, cloud;
  final Color body, belly, dark, cap, beak, scarf, shoe, success, danger, onSky;
  final double outline;

  /// The hat the learner wears (`equipped.hat`), as on the games' page: a crown, a helmet, else the graduation cap.
  final String hat;

  /// The word's colour on sign [i]: the paper where it reads, else the ink.
  Color inkOn(int i) => 1.05 / (signs[i % signs.length].computeLuminance() + 0.05) >= 3 ? paper : ink;
}

// ─────────────────────────────────────────────────────────────────────────────
//  The sheet
// ─────────────────────────────────────────────────────────────────────────────

class RunCell {
  const RunCell(this.size, this.draw);
  final Size size;

  /// Draws with the cell's centre at the origin.
  final void Function(Canvas canvas) draw;
}

class RunSheet {
  RunSheet._(this.image, this.src, this.sizes);
  final ui.Image image;

  /// The cells' places in [image], in its pixels.
  final List<Rect> src;

  /// The cells' sizes on the screen.
  final List<Size> sizes;

  static RunSheet build(List<RunCell> cells, {required double dpr, double width = 720}) {
    const gap = 4.0;
    var widest = 0.0;
    for (final c in cells) {
      widest = math.max(widest, c.size.width);
    }
    final maxW = math.max(widest + gap, width);
    final at = <Offset>[];
    var x = 0.0, y = 0.0, shelf = 0.0, w = 1.0;
    for (final c in cells) {
      if (x > 0 && x + c.size.width > maxW) {
        x = 0;
        y += shelf + gap;
        shelf = 0;
      }
      at.add(Offset(x, y));
      x += c.size.width + gap;
      shelf = math.max(shelf, c.size.height);
      w = math.max(w, x);
    }
    final h = y + shelf + 1;
    // a texture stays under what every phone takes
    final k = math.min(dpr.clamp(1.0, 3.0), 4000 / math.max(w, h));
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec)..scale(k);
    for (var i = 0; i < cells.length; i++) {
      canvas.save();
      canvas.translate(at[i].dx + cells[i].size.width / 2, at[i].dy + cells[i].size.height / 2);
      cells[i].draw(canvas);
      canvas.restore();
    }
    final pic = rec.endRecording();
    final image = pic.toImageSync((w * k).ceil(), (h * k).ceil());
    pic.dispose();
    return RunSheet._(image, [for (var i = 0; i < cells.length; i++) _scaled(at[i] & cells[i].size, k)], [for (final c in cells) c.size]);
  }

  static Rect _scaled(Rect r, double k) => Rect.fromLTRB(r.left * k, r.top * k, r.right * k, r.bottom * k);

  void dispose() => image.dispose();
}

Paint _fill(Color c) => Paint()..color = c;

Paint _line(Color c, double w) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..strokeWidth = w
  ..color = c;

Path _star(double r, [double inner = 0.5]) {
  final p = Path();
  for (var i = 0; i < 10; i++) {
    final a = -math.pi / 2 + i * math.pi / 5, d = i.isEven ? r : r * inner;
    i == 0 ? p.moveTo(math.cos(a) * d, math.sin(a) * d) : p.lineTo(math.cos(a) * d, math.sin(a) * d);
  }
  return p..close();
}

// ─────────────────────────────────────────────────────────────────────────────
//  The owl
// ─────────────────────────────────────────────────────────────────────────────

enum _Eyes { open, wide, shut, dizzy }

class _Pose {
  const _Pose({this.lean = 0, this.bob = 0, this.foot1, this.foot2, this.near = 0, this.far = 0, this.scarf = 0, this.eyes = _Eyes.open, this.beak = 0, this.flat = 0});

  /// Radians, forward.
  final double lean;
  final double bob;

  /// The near and the far foot: their place and their turn.
  final (double, double, double)? foot1, foot2;

  /// The wings' turn from "down along the body"; minus = forward and up.
  final double near, far;
  final double scarf;
  final _Eyes eyes;
  final double beak;

  /// 1 = down on the belly (the slide).
  final double flat;
}

/// The frames of the owl. Facing right, its feet on the line y = 0 of a 100-high grid; [RunOwl.cells] puts that line at
/// [footY] of the cell.
abstract final class RunOwl {
  static const int stride = 12;
  static const int rise = stride, fall = stride + 1, flap = stride + 2, flaps = 3, slide = flap + flaps, slides = 2;
  static const int stumble = slide + slides, stumbles = 4, cheer = stumble + stumbles, cheers = 2, count = cheer + cheers;

  /// The cell, in grid units, and where the ground line is in it.
  static const double cellW = 164, cellH = 152, footY = 63;

  static (double, double, double) _foot(double p) {
    p %= 1.0;
    if (p < 0.42) {
      // on the ground: it goes back under the body
      final k = p / 0.42;
      return (24 - 48 * k, 0, k > 0.75 ? (k - 0.75) * 2.2 : 0);
    }
    // in the air: it kicks up behind, swings through and reaches out
    final k = (p - 0.42) / 0.58, e = k * k * (3 - 2 * k);
    return (-24 + 50 * e, -math.sin(k * math.pi) * 18 - (1 - k) * (1 - k) * k * 40, 1.1 * (1 - k) * math.cos(k * 1.2) - 0.35 * k);
  }

  static List<_Pose> _poses() => [
        for (var i = 0; i < stride; i++)
          () {
            final p = i / stride, s = math.sin(p * 2 * math.pi);
            return _Pose(
              lean: 0.17 + 0.03 * math.cos(p * 4 * math.pi),
              // two bounces a stride: low when a foot lands, high when both are in the air
              bob: -3.6 * (0.5 - 0.5 * math.cos((p * 2 + 0.12) * 2 * math.pi)),
              foot1: _foot(p),
              foot2: _foot(p + 0.5),
              near: s * 0.85,
              far: -s * 0.85,
              scarf: p,
            );
          }(),
        const _Pose(lean: -0.1, foot1: (15, -20, -0.35), foot2: (-17, -4, 0.8), near: 0.9, far: -1.9, scarf: 0.2, eyes: _Eyes.wide),
        const _Pose(lean: 0.1, foot1: (17, -3, -0.35), foot2: (-9, -12, 0.2), near: 2.0, far: -2.3, scarf: 0.7),
        for (var i = 0; i < flaps; i++)
          _Pose(lean: 0.02, foot1: (8, -20, 0.2), foot2: (-12, -15, 0.6), near: const [2.7, 1.7, 0.5][i], far: const [-2.6, -1.7, -0.5][i], scarf: i / 3, eyes: _Eyes.wide, beak: 0.5),
        for (var i = 0; i < slides; i++) _Pose(flat: 1, scarf: i * 0.5, eyes: _Eyes.shut, near: 2.2, far: 2.0),
        for (var i = 0; i < stumbles; i++)
          () {
            final a = math.sin(i / stumbles * 2 * math.pi);
            return _Pose(lean: 0.34 + 0.16 * a, foot1: (16 - 14 * a, -3.0 - 4 * a.abs(), -0.2), foot2: (-16 + 14 * a, -6 + 5 * a.abs(), 0.6), near: 1.7 + 0.9 * a, far: -1.6 - 0.8 * a, scarf: i / stumbles, eyes: _Eyes.dizzy, beak: 1);
          }(),
        const _Pose(lean: -0.04, foot1: (9, 0, 0), foot2: (-9, 0, 0), near: 2.7, far: -2.6, scarf: 0.1, eyes: _Eyes.shut, beak: 1),
        const _Pose(lean: 0.04, bob: -7, foot1: (8, -6, 0.2), foot2: (-9, -6, 0.2), near: 2.2, far: -2.1, scarf: 0.5, eyes: _Eyes.shut, beak: 1),
      ];

  static List<RunCell> cells(RunLook k, double unit) => [
        for (final p in _poses())
          RunCell(Size(cellW * unit, cellH * unit), (c) {
            c.scale(unit);
            c.translate(0, footY);
            _paint(c, k, p);
          }),
      ];

  static void _paint(Canvas c, RunLook k, _Pose p) {
    if (p.flat > 0) {
      // on the belly: the whole owl lies forward, its feet behind it
      c.translate(-4, -15);
      c.scale(1.08, 0.9);
      c.translate(0, -5);
      _scarf(c, k, p.scarf, const Offset(-12, -8));
      _shoe(c, k, (-50, 6, 1.3), far: true);
      _shoe(c, k, (-44, 14, 1.2));
      c.save();
      c.rotate(1.3);
      c.translate(2, 47);
      _torso(c, k, p, head: false);
      c.restore();
      // the head stays up: it looks where it slides
      c.save();
      c.translate(17, 26);
      c.scale(0.86);
      c.translate(0, -4);
      _skull(c, k);
      _face(c, k, p);
      c.translate(-2, -78);
      c.rotate(-0.5);
      c.translate(-2, 82);
      _hat(c, k, p);
      c.restore();
      _wing(c, k, const Offset(-6, -8), 1.1);
      return;
    }
    const hip1 = Offset(-3, -31), hip2 = Offset(6, -31);
    _leg(c, k, hip2.translate(0, p.bob), p.foot2!, far: true);
    c.save();
    c.translate(0, p.bob);
    c.translate(0, -22);
    c.rotate(p.lean);
    c.translate(0, 22);
    c.translate(0, -_tall);
    _wing(c, k, const Offset(15, -50), p.far, far: true);
    _scarf(c, k, p.scarf, const Offset(-22, -40));
    c.restore();
    _leg(c, k, hip1.translate(0, p.bob), p.foot1!);
    c.save();
    c.translate(0, p.bob);
    c.translate(0, -22);
    c.rotate(p.lean);
    c.translate(0, 22);
    c.translate(0, -_tall);
    _torso(c, k, p);
    c.restore();
  }

  /// How far the body stands over its legs' old place.
  static const double _tall = 10;

  static void _skull(Canvas c, RunLook k) {
    final edge = _line(Color.lerp(k.body, k.dark, 0.72)!, 3);
    final p = Path()
      ..addOval(Rect.fromCenter(center: const Offset(6, -66), width: 58, height: 50))
      ..moveTo(-17, -78)
      ..lineTo(-27, -96)
      ..lineTo(-4, -89)
      ..close();
    c.drawPath(p, edge);
    c.drawPath(p, _fill(k.body));
  }

  static void _leg(Canvas c, RunLook k, Offset hip, (double, double, double) foot, {bool far = false}) {
    final f = Offset(foot.$1 + (far ? 3 : 0), foot.$2 - 8);
    final knee = Offset.lerp(hip, f, 0.52)! + Offset(7, -1);
    final path = Path()
      ..moveTo(hip.dx, hip.dy)
      ..quadraticBezierTo(knee.dx, knee.dy, f.dx, f.dy);
    final col = far ? Color.lerp(k.beak, k.ink, 0.35)! : k.beak;
    c.drawPath(path, _line(Color.lerp(col, k.ink, 0.4)!, 8.6));
    c.drawPath(path, _line(col, 6));
    _shoe(c, k, (f.dx, foot.$2, foot.$3), far: far);
  }

  /// A trainer: its heel under the ankle.
  static void _shoe(Canvas c, RunLook k, (double, double, double) at, {bool far = false}) {
    c.save();
    c.translate(at.$1, at.$2 - 6);
    c.rotate(at.$3);
    final col = far ? Color.lerp(k.shoe, k.ink, 0.35)! : k.shoe;
    final edge = Color.lerp(k.shoe, k.ink, 0.55)!;
    final upper = Path()
      ..moveTo(-8, 3)
      ..lineTo(-8, -5)
      ..quadraticBezierTo(-4, -8, 1, -5)
      ..quadraticBezierTo(5, -2, 11, -1.5)
      ..quadraticBezierTo(15, -0.5, 14.5, 3)
      ..close();
    c.drawPath(upper, _line(edge, 2.4));
    c.drawPath(upper, _fill(col));
    final sole = RRect.fromLTRBR(-9, 2, 15.5, 6, const Radius.circular(2));
    c.drawRRect(sole, _line(edge, 1.6));
    c.drawRRect(sole, _fill(far ? Color.lerp(k.paper, k.ink, 0.25)! : k.paper));
    c.drawLine(const Offset(0, -4), const Offset(4, 0.5), _line(k.paper.withValues(alpha: far ? 0.5 : 0.9), 1.8));
    c.restore();
  }

  static void _scarf(Canvas c, RunLook k, double p, Offset at) {
    for (final (n, len, up) in const [(1, 34.0, 7.0), (0, 42.0, -2.0)]) {
      final a = (p + n * 0.35) * 2 * math.pi, w1 = math.sin(a) * 5, w2 = math.sin(a - 1.4) * 8;
      final tail = Path()
        ..moveTo(at.dx + 4, at.dy - 5)
        ..cubicTo(at.dx - len * 0.35, at.dy - 8 + w1 - up, at.dx - len * 0.7, at.dy - 4 + w2 - up, at.dx - len, at.dy - 6 + w2 - up)
        ..lineTo(at.dx - len + 2, at.dy + 5 + w2 - up)
        ..cubicTo(at.dx - len * 0.7, at.dy + 6 + w2 - up, at.dx - len * 0.35, at.dy + 3 + w1 - up, at.dx + 4, at.dy + 6)
        ..close();
      final col = n == 1 ? Color.lerp(k.scarf, k.ink, 0.3)! : k.scarf;
      c.drawPath(tail, _line(Color.lerp(k.scarf, k.ink, 0.5)!, 2));
      c.drawPath(tail, _fill(col));
    }
  }

  static void _wing(Canvas c, RunLook k, Offset at, double turn, {bool far = false}) {
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(turn);
    final w = Path()
      ..moveTo(-8, -3)
      ..cubicTo(-15, 12, -12, 28, -3, 37)
      ..cubicTo(1, 34, 2, 32, 3, 30)
      ..cubicTo(6, 30, 8, 27, 8, 24)
      ..cubicTo(13, 15, 11, 2, 5, -5)
      ..quadraticBezierTo(-2, -9, -8, -3)
      ..close();
    final col = far ? Color.lerp(k.body, k.dark, 0.5)! : Color.lerp(k.body, k.dark, 0.26)!;
    c.drawPath(w, _line(Color.lerp(k.body, k.dark, 0.72)!, 2.4));
    c.drawPath(w, _fill(col));
    final f = _line(Color.lerp(k.body, k.dark, 0.6)!, 1.6);
    c.drawLine(const Offset(-3, 17), const Offset(-3, 27), f);
    c.drawLine(const Offset(3, 14), const Offset(3.5, 22), f);
    c.restore();
  }

  static void _torso(Canvas c, RunLook k, _Pose p, {bool head = true}) {
    final edge = Color.lerp(k.body, k.dark, 0.72)!;
    final ears = Path()
      ..moveTo(-24, -80)
      ..lineTo(-27, -101)
      ..lineTo(-8, -91)
      ..close()
      ..moveTo(26, -81)
      ..lineTo(32, -100)
      ..lineTo(14, -91)
      ..close();
    final body = Path()
      ..moveTo(2, -94)
      ..cubicTo(-22, -94, -33, -76, -33, -52)
      ..cubicTo(-33, -28, -19, -13, 1, -13)
      ..cubicTo(21, -13, 34, -27, 34, -51)
      ..cubicTo(34, -76, 25, -94, 2, -94)
      ..close();
    final o = _line(edge, 3);
    if (head) c.drawPath(ears, o);
    c.drawPath(body, o);
    if (head) c.drawPath(ears, _fill(k.body));
    c.drawPath(body, _fill(Color.lerp(k.body, k.dark, 0.24)!));
    c.save();
    c.clipPath(body);
    // lit from the front, as everything here
    c.drawPath(body.shift(const Offset(5, -5)), _fill(k.body));
    c.drawCircle(const Offset(14, -80), 24, Paint()..shader = ui.Gradient.radial(const Offset(14, -80), 24, [k.paper.withValues(alpha: 0.3), k.paper.withValues(alpha: 0)]));
    c.drawOval(Rect.fromCenter(center: const Offset(13, -30), width: 42, height: 46), _fill(k.belly));
    final fe = _line(k.scarf.withValues(alpha: 0.45), 1.9);
    for (final (x, y) in const [(4.0, -29.0), (16.0, -29.0), (10.0, -21.0)]) {
      c.drawPath(
          Path()
            ..moveTo(x, y)
            ..quadraticBezierTo(x + 4, y + 3.6, x + 8, y),
          fe);
    }
    c.restore();
    // the scarf around the neck
    final band = Path()
      ..moveTo(-31, -46)
      ..quadraticBezierTo(2, -32, 33, -46)
      ..lineTo(33.5, -37)
      ..quadraticBezierTo(2, -22, -31, -36)
      ..close();
    c.drawPath(band, _line(Color.lerp(k.scarf, k.ink, 0.5)!, 2));
    c.drawPath(band, _fill(k.scarf));
    if (!head) return;
    _face(c, k, p);
    _hat(c, k, p);
    _wing(c, k, const Offset(-14, -45), p.near);
  }

  static void _face(Canvas c, RunLook k, _Pose p) {
    const far = Offset(25, -64), near = Offset(3, -64);
    final edge = Color.lerp(k.body, k.dark, 0.72)!;
    for (final (e, w, h) in const [(far, 9.6, 12.6), (near, 13.6, 14.0)]) {
      final r = Rect.fromCenter(center: e, width: w * 2, height: h * 2);
      c.drawOval(r, _line(edge, 2));
      c.drawOval(r, _fill(k.paper));
      final look = e.translate(w * 0.28, 0.5);
      switch (p.eyes) {
        case _Eyes.open:
        case _Eyes.wide:
          final s = p.eyes == _Eyes.wide ? 0.86 : 1.0;
          c.drawOval(Rect.fromCenter(center: look, width: w * 1.1 * s, height: h * 1.14 * s), _fill(k.dark));
          c.drawCircle(look.translate(w * 0.1, -h * 0.2), 2.5, _fill(k.paper));
          // the lid: it means it
          if (p.eyes == _Eyes.open) {
            c.save();
            c.clipPath(Path()..addOval(r));
            c.drawPath(
                Path()
                  ..moveTo(e.dx - w - 2, e.dy - h - 2)
                  ..lineTo(e.dx + w + 2, e.dy - h - 2)
                  ..lineTo(e.dx + w + 2, e.dy - h * 0.34)
                  ..lineTo(e.dx - w - 2, e.dy - h * 0.66)
                  ..close(),
                _fill(Color.lerp(k.body, k.dark, 0.2)!));
            c.restore();
          }
        case _Eyes.shut:
          c.drawPath(
              Path()
                ..moveTo(e.dx - w * 0.5, e.dy + 2)
                ..quadraticBezierTo(e.dx + 1, e.dy - h * 0.62, e.dx + w * 0.66, e.dy + 2),
              _line(k.dark, 3));
        case _Eyes.dizzy:
          final x = _line(k.dark, 3), d = w * 0.36;
          c.drawLine(look.translate(-d, -d), look.translate(d, d), x);
          c.drawLine(look.translate(d, -d), look.translate(-d, d), x);
      }
    }
    final open = p.beak * 6;
    if (open > 0) {
      c.drawPath(
          Path()
            ..moveTo(13, -52)
            ..quadraticBezierTo(18, -44 + open, 25, -47 + open * 0.7)
            ..lineTo(27, -52)
            ..close(),
          _fill(Color.lerp(k.danger, k.ink, 0.35)!));
    }
    final beak = Path()
      ..moveTo(12, -57)
      ..quadraticBezierTo(21, -62, 33, -51)
      ..quadraticBezierTo(22, -45, 14, -49)
      ..close();
    c.drawPath(beak, _line(Color.lerp(k.beak, k.ink, 0.5)!, 2));
    c.drawPath(beak, _fill(k.beak));
  }

  static void _hat(Canvas c, RunLook k, _Pose p) {
    final hat = k.hat.toLowerCase();
    if (hat.contains('crown')) {
      final crown = Path()
        ..moveTo(-16, -87)
        ..lineTo(-20, -106)
        ..lineTo(-8, -98)
        ..lineTo(2, -111)
        ..lineTo(12, -98)
        ..lineTo(24, -106)
        ..lineTo(20, -87)
        ..close();
      c.drawPath(crown, _line(Color.lerp(k.gold, k.ink, 0.5)!, 2.4));
      c.drawPath(crown, _fill(k.gold));
      c.drawCircle(const Offset(2, -95), 2.8, _fill(k.paper));
      return;
    }
    if (hat.contains('helmet') || hat.contains('racer')) {
      final dome = Path()
        ..moveTo(-29, -78)
        ..cubicTo(-26, -108, 30, -108, 33, -78)
        ..close();
      c.drawPath(dome, _line(Color.lerp(k.shoe, k.ink, 0.5)!, 2.4));
      c.drawPath(dome, _fill(k.shoe));
      c.drawLine(const Offset(-25, -86), const Offset(29, -86), _line(k.paper, 3.4));
      return;
    }
    // the graduation cap, a little back on the head
    final edge = _line(Color.lerp(k.cap, k.paper, 0.22)!, 1.4);
    final under = Path()
      ..moveTo(-19, -90)
      ..lineTo(-19, -80)
      ..cubicTo(-8, -76, 14, -77, 23, -82)
      ..lineTo(23, -92)
      ..close();
    c.drawPath(under, _fill(k.cap));
    c.drawPath(under, edge);
    final board = Path()
      ..moveTo(-33, -93)
      ..lineTo(0, -106)
      ..lineTo(37, -95)
      ..lineTo(4, -82)
      ..close();
    c.drawPath(board, _fill(k.dark));
    c.drawPath(board, edge);
    // the tassel flies behind
    final w = math.sin(p.scarf * 2 * math.pi) * 3;
    final end = Offset(-45, -87 + w);
    c.drawPath(
        Path()
          ..moveTo(2, -94)
          ..lineTo(-29, -94)
          ..quadraticBezierTo(-39, -94, end.dx, end.dy),
        _line(k.gold, 2.6));
    c.drawCircle(end, 4, _fill(k.gold));
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  The things on the road
// ─────────────────────────────────────────────────────────────────────────────

/// The sprites of [runPropCells], in order; the first five are the [RunThing]s.
abstract final class RunProp {
  static const int coin = 5, shield = 6, bubble = 7, glow = 8, check = 9, cross = 10, star = 11, puff = 12;
}

/// The size of a thing, in units of the lane's height: wide, high, and how far over the road it hangs.
(double, double, double) runThingBox(RunThing t) => switch (t) {
      RunThing.books => (0.5, 0.34, 0),
      RunThing.pencils => (0.56, 0.5, 0),
      RunThing.tower => (0.46, 0.72, 0),
      RunThing.cloud => (0.8, 0.46, 0.4),
      RunThing.plane => (0.66, 0.3, 0.42),
    };

void _book(Canvas c, RunLook k, Color col, double x, double y, double w, double h, {bool flip = false}) {
  final edge = Color.lerp(col, k.ink, 0.5)!;
  final r = RRect.fromLTRBR(x - w / 2, y, x + w / 2, y + h, Radius.circular(h * 0.3));
  c.drawRRect(r, _line(edge, h * 0.16));
  c.drawRRect(r, _fill(col));
  // the pages at the open end
  final e = flip ? -1.0 : 1.0;
  final pages = Rect.fromLTRB(math.min(x + e * w * 0.24, x + e * (w / 2 - h * 0.06)), y + h * 0.22, math.max(x + e * w * 0.24, x + e * (w / 2 - h * 0.06)), y + h * 0.8);
  c.drawRect(pages, _fill(k.paper));
  c.drawLine(pages.centerLeft, pages.centerRight, _line(k.ink.withValues(alpha: 0.2), h * 0.06));
  c.drawLine(Offset(x - e * w * 0.32, y + h * 0.12), Offset(x - e * w * 0.32, y + h * 0.88), _line(k.paper.withValues(alpha: 0.65), h * 0.1));
}

List<RunCell> runPropCells(RunLook k, double lane) {
  Size box(RunThing t) {
    final (w, h, _) = runThingBox(t);
    return Size(w * lane + 12, h * lane + 12);
  }

  Color col(int i) => k.signs[i % k.signs.length];

  void stack(Canvas c, RunThing t, int n) {
    final (bw, bh, _) = runThingBox(t);
    final w = bw * lane, h = bh * lane, each = h / n;
    for (var i = 0; i < n; i++) {
      final off = (const [0.0, 0.07, -0.06, 0.05, -0.03][i % 5]) * w;
      _book(c, k, col(i + 1), off, h / 2 - each * (i + 1) + each * 0.06, w * (i == n - 1 ? 0.82 : 0.88), each * 0.86, flip: i.isOdd);
    }
  }

  void pencils(Canvas c) {
    final (bw, bh, _) = runThingBox(RunThing.pencils);
    final w = bw * lane, h = bh * lane, pw = w * 0.25;
    for (final (i, x, tall) in [(2, -w * 0.33, 0.8), (3, w * 0.33, 0.88), (0, 0.0, 1.0)]) {
      final top = h / 2 - h * tall, tip = h * 0.24, cc = col(i);
      final edge = Color.lerp(cc, k.ink, 0.5)!;
      final body = Rect.fromLTRB(x - pw / 2, top + tip, x + pw / 2, h / 2);
      final point = Path()
        ..moveTo(x - pw / 2, top + tip)
        ..lineTo(x, top)
        ..lineTo(x + pw / 2, top + tip)
        ..close();
      c.drawRect(body, _line(edge, 3));
      c.drawPath(point, _line(edge, 3));
      c.drawRect(body, _fill(cc));
      c.drawRect(Rect.fromLTRB(body.left, body.top, body.left + pw * 0.3, body.bottom), _fill(k.paper.withValues(alpha: 0.28)));
      c.drawRect(Rect.fromLTRB(body.right - pw * 0.28, body.top, body.right, body.bottom), _fill(k.ink.withValues(alpha: 0.18)));
      c.drawPath(point, _fill(Color.lerp(k.gold, k.paper, 0.6)!));
      c.save();
      c.clipPath(point);
      c.drawRect(Rect.fromLTRB(x - pw, top - 2, x + pw, top + tip * 0.4), _fill(edge));
      c.restore();
    }
  }

  void cloud(Canvas c) {
    final (bw, bh, _) = runThingBox(RunThing.cloud);
    final w = bw * lane, h = bh * lane;
    final p = Path()
      ..addOval(Rect.fromCenter(center: Offset(-w * 0.26, -h * 0.02), width: w * 0.46, height: h * 0.56))
      ..addOval(Rect.fromCenter(center: Offset(w * 0.02, -h * 0.17), width: w * 0.5, height: h * 0.66))
      ..addOval(Rect.fromCenter(center: Offset(w * 0.28, -h * 0.01), width: w * 0.42, height: h * 0.5))
      ..addRRect(RRect.fromLTRBR(-w * 0.44, -h * 0.02, w * 0.44, h * 0.28, Radius.circular(h * 0.15)));
    final grey = Color.lerp(k.ink, k.paper, 0.4)!;
    c.drawPath(p, _line(Color.lerp(k.ink, k.paper, 0.12)!, 5));
    c.drawPath(p, _fill(grey));
    c.save();
    c.clipPath(p);
    c.drawPath(p.shift(Offset(0, -h * 0.12)), _fill(Color.lerp(grey, k.paper, 0.26)!));
    c.restore();
    // a cross face: this one is not a friend
    final f = _line(k.ink, h * 0.055);
    for (final s in const [-1.0, 1.0]) {
      c.drawLine(Offset(s * w * 0.15, -h * 0.13), Offset(s * w * 0.05, -h * 0.06), f);
      c.drawCircle(Offset(s * w * 0.1, h * 0.02), h * 0.045, _fill(k.ink));
    }
    c.drawArc(Rect.fromCenter(center: Offset(0, h * 0.17), width: w * 0.12, height: h * 0.12), math.pi, math.pi, false, f);
    // its bolt
    final bolt = Path()
      ..moveTo(-w * 0.2, h * 0.27)
      ..lineTo(-w * 0.28, h * 0.42)
      ..lineTo(-w * 0.21, h * 0.42)
      ..lineTo(-w * 0.25, h * 0.52)
      ..lineTo(-w * 0.12, h * 0.37)
      ..lineTo(-w * 0.19, h * 0.37)
      ..lineTo(-w * 0.14, h * 0.27)
      ..close();
    c.drawPath(bolt, _fill(k.gold));
    c.save();
    c.translate(w * 0.36, 0);
    c.drawPath(bolt, _fill(k.gold));
    c.restore();
  }

  // it flies at the owl: its nose is on the left (the owl runs to the right)
  void plane(Canvas c) {
    final (bw, bh, _) = runThingBox(RunThing.plane);
    final w = bw * lane, h = bh * lane, edge = _line(Color.lerp(k.ink, k.paper, 0.3)!, 2.6);
    final low = Path()
      ..moveTo(-w / 2, h * 0.12)
      ..lineTo(w * 0.12, h * 0.1)
      ..lineTo(w * 0.04, h * 0.5)
      ..close();
    final top = Path()
      ..moveTo(-w / 2, h * 0.12)
      ..lineTo(w / 2, -h / 2)
      ..lineTo(w * 0.12, h * 0.16)
      ..close();
    final wing = Path()
      ..moveTo(w / 2, -h / 2)
      ..lineTo(w * 0.36, h * 0.42)
      ..lineTo(w * 0.12, h * 0.16)
      ..close();
    for (final (p, f) in [(low, Color.lerp(k.paper, k.ink, 0.36)!), (wing, Color.lerp(k.paper, col(0), 0.25)!), (top, k.paper)]) {
      c.drawPath(p, edge);
      c.drawPath(p, _fill(f));
    }
  }

  final cr = lane * 0.115;
  void coin(Canvas c) {
    final d = Color.lerp(k.gold, k.ink, 0.34)!;
    c.drawCircle(Offset.zero, cr, _fill(d));
    c.drawCircle(Offset(-cr * 0.05, -cr * 0.06), cr * 0.9, _fill(k.gold));
    c.drawCircle(Offset.zero, cr * 0.66, _line(Color.lerp(k.gold, k.paper, 0.5)!, cr * 0.13));
    c.drawPath(_star(cr * 0.46), _fill(Color.lerp(k.gold, k.paper, 0.72)!));
  }

  final sr = lane * 0.2;
  void shield(Canvas c) {
    final p = Path()
      ..moveTo(0, -sr)
      ..quadraticBezierTo(sr * 0.5, -sr * 0.66, sr * 0.82, -sr * 0.66)
      ..cubicTo(sr * 0.86, sr * 0.2, sr * 0.5, sr * 0.74, 0, sr)
      ..cubicTo(-sr * 0.5, sr * 0.74, -sr * 0.86, sr * 0.2, -sr * 0.82, -sr * 0.66)
      ..quadraticBezierTo(-sr * 0.5, -sr * 0.66, 0, -sr)
      ..close();
    c.drawPath(p, _line(k.paper, sr * 0.3));
    c.drawPath(p, _fill(k.scarf));
    c.save();
    c.clipPath(p);
    c.drawRect(Rect.fromLTRB(0, -sr, sr, sr), _fill(k.ink.withValues(alpha: 0.14)));
    c.restore();
    c.drawPath(_star(sr * 0.42), _fill(k.paper));
  }

  final br = lane * 0.46;
  void bubble(Canvas c) {
    c.drawCircle(Offset.zero, br, Paint()..shader = ui.Gradient.radial(Offset.zero, br, [k.paper.withValues(alpha: 0), k.paper.withValues(alpha: 0.06), k.scarf.withValues(alpha: 0.5)], const [0, 0.72, 1]));
    c.drawCircle(Offset.zero, br, _line(k.paper.withValues(alpha: 0.8), 2));
    c.drawArc(Rect.fromCircle(center: Offset.zero, radius: br * 0.8), 3.7, 0.9, false, _line(k.paper.withValues(alpha: 0.9), br * 0.08));
  }

  void glow(Canvas c) =>
      c.drawCircle(Offset.zero, 64, Paint()..shader = ui.Gradient.radial(Offset.zero, 64, [for (final a in const [0.8, 0.42, 0.0]) Color.lerp(k.gold, k.paper, 0.45)!.withValues(alpha: a)], const [0, 0.5, 1]));

  final mr = lane * 0.11;
  void mark(Canvas c, Color fill, Path p) {
    c.drawCircle(Offset.zero, mr, _fill(k.paper));
    c.drawCircle(Offset.zero, mr * 0.84, _fill(fill));
    c.drawPath(p, _line(k.paper, mr * 0.24));
  }

  final tick = Path()
    ..moveTo(-mr * 0.36, 0)
    ..lineTo(-mr * 0.08, mr * 0.3)
    ..lineTo(mr * 0.4, -mr * 0.28);
  final cross = Path()
    ..moveTo(-mr * 0.28, -mr * 0.28)
    ..lineTo(mr * 0.28, mr * 0.28)
    ..moveTo(mr * 0.28, -mr * 0.28)
    ..lineTo(-mr * 0.28, mr * 0.28);

  Size sq(double r) => Size.square(r * 2 + 8);
  return [
    RunCell(box(RunThing.books), (c) => stack(c, RunThing.books, 2)),
    RunCell(box(RunThing.pencils), pencils),
    RunCell(box(RunThing.tower), (c) => stack(c, RunThing.tower, 4)),
    RunCell(box(RunThing.cloud), cloud),
    RunCell(box(RunThing.plane), plane),
    RunCell(sq(cr), coin),
    RunCell(sq(sr * 1.1), shield),
    RunCell(sq(br), bubble),
    RunCell(sq(64), glow),
    RunCell(sq(mr), (c) => mark(c, k.success, tick)),
    RunCell(sq(mr), (c) => mark(c, k.danger, cross)),
    RunCell(sq(lane * 0.1), (c) => c.drawPath(_star(lane * 0.09), _fill(k.gold))),
    RunCell(sq(lane * 0.14), (c) => c.drawCircle(Offset.zero, lane * 0.14, Paint()..shader = ui.Gradient.radial(Offset.zero, lane * 0.14, [k.paper.withValues(alpha: 0.9), k.paper.withValues(alpha: 0.5), k.paper.withValues(alpha: 0)], const [0, 0.6, 1]))),
  ];
}

// ─────────────────────────────────────────────────────────────────────────────
//  A gate: the sign and the island under it
// ─────────────────────────────────────────────────────────────────────────────

/// The room a sign's sprite keeps around its banner (the poles, their balls, the shadow).
const double kRunSignPad = 12;

/// A paper banner with its word, tied between two poles. [w] × [h] is the banner.
RunCell runSignCell(RunLook k, int color, TextPainter word, double w, double h) => RunCell(
      Size(w + kRunSignPad * 2, h + kRunSignPad * 2),
      (c) {
        final col = k.signs[color % k.signs.length];
        final edge = Color.lerp(col, k.ink, 0.42)!;
        for (final s in const [-1.0, 1.0]) {
          final x = s * (w / 2 + 2);
          c.drawLine(Offset(x, -h / 2 - 3), Offset(x, h / 2 + 6), _line(Color.lerp(k.soil, k.ink, 0.5)!, 7));
          c.drawLine(Offset(x, -h / 2 - 3), Offset(x, h / 2 + 6), _line(Color.lerp(k.soil, k.paper, 0.35)!, 3.6));
          c.drawCircle(Offset(x, -h / 2 - 5), 5.4, _fill(Color.lerp(k.gold, k.ink, 0.35)!));
          c.drawCircle(Offset(x - 0.6, -h / 2 - 5.6), 4.2, _fill(k.gold));
        }
        // the cloth hangs a little
        final p = Path()
          ..moveTo(-w / 2, -h / 2)
          ..quadraticBezierTo(0, -h / 2 + 4, w / 2, -h / 2)
          ..lineTo(w / 2, h / 2)
          ..quadraticBezierTo(0, h / 2 + 4, -w / 2, h / 2)
          ..close();
        c.drawPath(p, _line(edge, 3));
        c.drawPath(p, _fill(col));
        c.save();
        c.clipPath(p);
        final shine = Offset(-w * 0.3, -h * 0.45);
        c.drawCircle(shine, h * 0.8, Paint()..shader = ui.Gradient.radial(shine, h * 0.8, [k.paper.withValues(alpha: 0.34), k.paper.withValues(alpha: 0)]));
        c.drawRect(Rect.fromLTRB(-w / 2, h / 2 - 5, w / 2, h / 2 + 6), _fill(edge.withValues(alpha: 0.5)));
        c.restore();
        word.paint(c, Offset(-word.width / 2, -word.height / 2 + 0.5));
      },
    );

/// The island's height for a lane of [lane]; its top line is at [kRunIslandTop] of it.
double runIslandHeight(double lane) => lane * 0.34;
const double kRunIslandTop = 0.2;

RunCell runIslandCell(RunLook k, double w, double lane, int seed) {
  final h = runIslandHeight(lane);
  return RunCell(Size(w + 12, h + 8), (c) {
    final rng = math.Random(seed);
    final top = -h / 2 + h * kRunIslandTop;
    final rock = Path()..moveTo(-w / 2 + 4, top);
    // a ragged underside
    const n = 7;
    for (var i = 0; i <= n; i++) {
      final t = i / n, x = -w / 2 + 6 + (w - 12) * t;
      final deep = math.sin(t * math.pi) * h * 0.42 + h * 0.22 + (i.isOdd ? h * 0.08 : 0) * rng.nextDouble();
      i == 0 ? rock.lineTo(x, top + deep * 0.7) : rock.quadraticBezierTo(x - (w - 12) / n / 2, top + deep + h * 0.06, x, top + deep * 0.92);
    }
    rock
      ..lineTo(w / 2 - 4, top)
      ..close();
    c.drawPath(rock, _line(k.soilDark, 3));
    c.drawPath(rock, _fill(k.soil));
    c.save();
    c.clipPath(rock);
    c.drawPath(rock.shift(Offset(0, h * 0.2)), _fill(Color.lerp(k.soil, k.soilDark, 0.5)!));
    for (var i = 0; i < w / 26; i++) {
      c.drawOval(Rect.fromCenter(center: Offset(-w / 2 + rng.nextDouble() * w, top + h * (0.22 + 0.2 * rng.nextDouble())), width: 8, height: 5), _fill(k.paper.withValues(alpha: 0.16)));
    }
    c.restore();
    _turf(c, k, -w / 2, w / 2, top, lane, rng);
  });
}

/// The grass along a top line: a rounded strip with blades that hang over the edge.
void _turf(Canvas c, RunLook k, double l, double r, double y, double lane, math.Random rng, {double tile = 0}) {
  final t = lane * 0.075, edge = Color.lerp(k.grass, k.ink, 0.4)!;
  final p = Path()
    ..moveTo(l, y)
    ..quadraticBezierTo(l, y - t * 0.6, l + t, y - t * 0.6)
    ..lineTo(r - t, y - t * 0.6)
    ..quadraticBezierTo(r, y - t * 0.6, r, y);
  // on a tile the blades are the same at both ends, so they meet
  final n = math.max(3, ((tile > 0 ? tile : r - l) / (lane * 0.095)).round()), step = (tile > 0 ? tile : r - l) / n;
  final deep = [for (var i = 0; i < n; i++) 1.4 + rng.nextDouble()];
  for (var i = ((r - l) / step).round() - 1; i >= 0; i--) {
    p.quadraticBezierTo(l + (i + 0.5) * step, y + t * deep[i % n], l + i * step, y + t * 0.2);
  }
  p.close();
  c.drawPath(p, _line(edge, 2.6));
  c.drawPath(p, _fill(k.grass));
  c.drawLine(Offset(l + t, y - t * 0.25), Offset(r - t, y - t * 0.25), _line(k.grassLight, t * 0.5));
}

// ─────────────────────────────────────────────────────────────────────────────
//  The scenery
// ─────────────────────────────────────────────────────────────────────────────

enum RunLayer { clouds, far, near, road }

/// How fast a layer passes, as a share of the road.
double runLayerSpeed(RunLayer l) => switch (l) { RunLayer.clouds => 0.06, RunLayer.far => 0.16, RunLayer.near => 0.42, RunLayer.road => 1 };

/// A tile of [layer], [size] large; its left and right edges meet.
ui.Image runLayer(RunLook k, RunLayer layer, Size size, double lane, {required double dpr}) {
  final s = math.min(dpr.clamp(1.0, 2.0), 3000 / size.width);
  final rec = ui.PictureRecorder();
  final c = Canvas(rec)..scale(s);
  c.clipRect(Offset.zero & size);
  final rng = math.Random(layer.index * 7 + 3);
  final w = size.width, h = size.height;
  // everything that crosses an edge is drawn on both sides
  void wrap(double x, double half, void Function(double x) draw) {
    draw(x);
    if (x - half < 0) draw(x + w);
    if (x + half > w) draw(x - w);
  }

  double wave(double x, List<(int, double, double)> parts) => parts.fold(0.0, (s, p) => s + math.sin(x / w * 2 * math.pi * p.$1 + p.$2) * p.$3);
  Path hills(double Function(double x) y) {
    final p = Path()..moveTo(0, h);
    for (var x = 0.0; x <= w; x += 6) {
      p.lineTo(x, y(x));
    }
    return p
      ..lineTo(w, y(w))
      ..lineTo(w, h)
      ..close();
  }

  switch (layer) {
    case RunLayer.clouds:
      for (var i = 0; i < 5; i++) {
        final cw = lane * (0.7 + 0.6 * rng.nextDouble()), y = h * (0.14 + 0.7 * rng.nextDouble());
        wrap((i + 0.2 + 0.5 * rng.nextDouble()) * w / 5, cw, (x) {
          final f = _fill(k.cloud.withValues(alpha: 0.16));
          final p = Path()
            ..fillType = PathFillType.nonZero
            ..addRRect(RRect.fromLTRBR(x - cw / 2, y, x + cw / 2, y + cw * 0.17, Radius.circular(cw * 0.085)))
            ..addOval(Rect.fromCenter(center: Offset(x - cw * 0.12, y), width: cw * 0.36, height: cw * 0.3))
            ..addOval(Rect.fromCenter(center: Offset(x + cw * 0.14, y + cw * 0.02), width: cw * 0.28, height: cw * 0.22));
          c.drawPath(p, f);
        });
      }
    case RunLayer.far:
      double y(double x) => h - lane * 0.9 + wave(x, [(2, 0.4, lane * 0.24), (3, 2.1, lane * 0.15)]);
      final shade = Color.lerp(k.far, k.mid, 0.4)!;
      // the land of learning: towers of books and giant pencils on the hills
      for (final (at, kind) in const [(0.1, 0), (0.27, 1), (0.44, 2), (0.62, 0), (0.8, 1), (0.93, 2)]) {
        wrap(at * w, lane * 0.5, (x) {
          final base = y(x % w) + lane * 0.12;
          if (kind == 0) {
            for (var b = 0; b < 4; b++) {
              final bw = lane * (0.5 - 0.06 * b), bh = lane * 0.13;
              c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x + (b.isOdd ? 5 : -4), base - bh * (b + 0.5)), width: bw, height: bh - 2), Radius.circular(bh * 0.25)), _fill(shade));
            }
          } else if (kind == 1) {
            final pw = lane * 0.13, ph = lane * 0.8;
            c.drawRect(Rect.fromLTRB(x - pw / 2, base - ph, x + pw / 2, base), _fill(shade));
            c.drawPath(
                Path()
                  ..moveTo(x - pw / 2, base - ph + 1)
                  ..lineTo(x, base - ph - pw * 1.5)
                  ..lineTo(x + pw / 2, base - ph + 1)
                  ..close(),
                _fill(Color.lerp(shade, k.paper, 0.3)!));
          } else {
            for (final (dx, r) in const [(-0.22, 0.2), (0.0, 0.28), (0.22, 0.18)]) {
              c.drawCircle(Offset(x + dx * lane, base - lane * r * 0.9), lane * r, _fill(shade));
            }
          }
        });
      }
      c.drawPath(hills(y), Paint()..shader = ui.Gradient.linear(Offset(0, h - lane * 1.2), Offset(0, h), [k.far, Color.lerp(k.far, k.mid, 0.5)!]));
    case RunLayer.near:
      double y(double x) => h - lane * 0.48 + wave(x, [(1, 1.2, lane * 0.1), (3, 0.3, lane * 0.1), (5, 2.2, lane * 0.03)]);
      final tree = Color.lerp(k.mid, k.grass, 0.45)!, dark = Color.lerp(tree, k.ink, 0.22)!;
      for (var i = 0; i < 7; i++) {
        final tall = lane * (0.34 + 0.26 * rng.nextDouble()), pine = i.isEven;
        wrap((i + 0.15 + 0.6 * rng.nextDouble()) * w / 7, lane * 0.4, (x) {
          final base = y(x % w) + 6;
          c.drawLine(Offset(x, base), Offset(x, base - tall * 0.5), _line(Color.lerp(k.soilDark, k.mid, 0.4)!, lane * 0.05));
          if (pine) {
            for (var t = 0; t < 3; t++) {
              final tw = tall * (0.36 - 0.08 * t), ty = base - tall * (0.3 + 0.28 * t);
              c.drawPath(
                  Path()
                    ..moveTo(x - tw, ty)
                    ..lineTo(x, ty - tall * 0.46)
                    ..lineTo(x + tw, ty)
                    ..close(),
                  _fill(t == 0 ? dark : tree));
            }
          } else {
            c.drawCircle(Offset(x, base - tall * 0.78), tall * 0.36, _fill(dark));
            c.drawCircle(Offset(x + tall * 0.05, base - tall * 0.84), tall * 0.31, _fill(tree));
          }
        });
      }
      c.drawPath(hills(y), Paint()..shader = ui.Gradient.linear(Offset(0, h - lane * 0.62), Offset(0, h), [k.mid, Color.lerp(k.mid, k.grass, 0.4)!]));
    case RunLayer.road:
      final top = lane * 0.1;
      c.drawRect(Rect.fromLTRB(0, top, w, h), Paint()..shader = ui.Gradient.linear(Offset(0, top), Offset(0, h), [k.soil, k.soilDark]));
      for (var i = 0; i < 26; i++) {
        final r = 4 + 8 * rng.nextDouble(), yy = top + lane * 0.2 + rng.nextDouble() * math.max(1, h - top - lane * 0.2);
        wrap(rng.nextDouble() * w, r, (x) => c.drawOval(Rect.fromCenter(center: Offset(x, yy), width: r * 2, height: r * 1.2), _fill(i.isEven ? k.paper.withValues(alpha: 0.1) : k.ink.withValues(alpha: 0.14))));
      }
      _turf(c, k, -w, w * 2, top, lane, math.Random(5), tile: w);
      for (var i = 0; i < 9; i++) {
        final flower = i % 3 == 0;
        wrap((i + 0.5 * rng.nextDouble()) * w / 9 + 12, 10, (x) {
          final g = _line(Color.lerp(k.grass, k.ink, 0.2)!, 2.4);
          for (final d in const [-5.0, 0.0, 5.0]) {
            c.drawLine(Offset(x + d * 0.5, top - 2), Offset(x + d, top - (d == 0 ? 11 : 8)), g);
          }
          if (flower) {
            c.drawCircle(Offset(x, top - 13), 4, _fill(k.signs[i % k.signs.length]));
            c.drawCircle(Offset(x, top - 13), 1.6, _fill(k.paper));
          }
        });
      }
  }
  final pic = rec.endRecording();
  final image = pic.toImageSync((w * s).round(), math.max(1, (h * s).round()));
  pic.dispose();
  return image;
}
