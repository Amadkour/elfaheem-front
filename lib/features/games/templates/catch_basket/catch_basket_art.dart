// lib/features/games/templates/catch_basket/catch_basket_art.dart — everything Catch Basket draws (hubs E1). No image
// files: the fruit, the basket, the stars and the clock are vector shapes in the colours of the game palette and the
// kit's accents, drawn ONCE into a sprite sheet. The sky and the hills are the design's (shell/game_scene.dart).
//
//   CatchLook            the colours, derived once
//   CatchSheet           one ui.Image with a source rect per sprite; [CatchSheet.build] packs and records it
//   CatchCell            what a sheet is built from: a size and a painter around the cell's centre
//   catchFruitCell       a glossy fruit with its word (the design's balloon: a radial shine, a shaded side)
//   catchPropCells       the basket's back and front, the star, the slow clock, the glow and the small caught fruit
//   catchRamp            a colour in [kCatchRamp] steps of alpha, so a frame mixes no colour
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';

const int kCatchRamp = 12;

/// Index 0 = clear, [kCatchRamp] = the colour itself.
List<Color> catchRamp(Color c) => [for (var i = 0; i <= kCatchRamp; i++) c.withValues(alpha: c.a * i / kCatchRamp)];

class CatchLook {
  const CatchLook({
    required this.fruits,
    required this.ink,
    required this.paper,
    required this.gold,
    required this.ribbon,
    required this.wood,
    required this.woodLight,
    required this.woodDark,
    required this.leaf,
    required this.success,
    required this.danger,
    required this.onSky,
    required this.outline,
  });

  /// [fruits]: the accents of the kit (the design's balloon colours). They say nothing about right or wrong.
  factory CatchLook.from(AgeTheme t, {required List<Color> fruits, required Color ribbon, required Color leaf, required Color success, required Color danger}) {
    final p = t.palette;
    final wood = Color.lerp(p.gold, p.hair, 0.42)!;
    return CatchLook(
      fruits: [for (final f in fruits) _forWord(f, p)],
      ink: p.ink,
      paper: p.paper,
      gold: p.gold,
      ribbon: ribbon,
      wood: wood,
      woodLight: Color.lerp(p.gold, p.paper, 0.38)!,
      woodDark: Color.lerp(wood, p.ink, 0.5)!,
      leaf: leaf,
      success: success,
      danger: danger,
      onSky: t.onSky,
      outline: t.outline,
    );
  }

  /// A fruit carries its word in white, as the design's balloons do: a little deeper where white would not read (3 : 1).
  /// A yellow stays yellow and takes a dark word.
  static Color _forWord(Color c, GamePalette p) {
    if (c.computeLuminance() > 0.5) return c;
    var out = c;
    for (var i = 1; i <= 10 && 1.05 / (out.computeLuminance() + 0.05) < 3.1; i++) {
      out = Color.lerp(c, p.ink, i * 0.04)!;
    }
    return out;
  }

  final List<Color> fruits;
  final Color ink, paper, gold, ribbon, wood, woodLight, woodDark, leaf, success, danger, onSky;
  final double outline;

  /// The word's colour on fruit [i]: the paper where it reads, else the ink.
  Color inkOn(int i) => 1.05 / (fruits[i % fruits.length].computeLuminance() + 0.05) >= 3 ? paper : ink;
}

// ─────────────────────────────────────────────────────────────────────────────
//  The sheet
// ─────────────────────────────────────────────────────────────────────────────

class CatchCell {
  const CatchCell(this.size, this.draw);
  final Size size;

  /// Draws with the cell's centre at the origin.
  final void Function(Canvas canvas) draw;
}

class CatchSheet {
  CatchSheet._(this.image, this.src, this.sizes);
  final ui.Image image;

  /// The cells' places in [image], in its pixels.
  final List<Rect> src;

  /// The cells' sizes on the screen.
  final List<Size> sizes;

  static CatchSheet build(List<CatchCell> cells, {required double dpr}) {
    const gap = 4.0;
    var widest = 0.0;
    for (final c in cells) {
      widest = math.max(widest, c.size.width);
    }
    final maxW = math.max(widest + gap, 720.0);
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
    return CatchSheet._(image, [for (var i = 0; i < cells.length; i++) (at[i] & cells[i].size).scale(k)], [for (final c in cells) c.size]);
  }

  void dispose() => image.dispose();
}

extension on Rect {
  Rect scale(double k) => Rect.fromLTRB(left * k, top * k, right * k, bottom * k);
}

// ─────────────────────────────────────────────────────────────────────────────
//  The fruit
// ─────────────────────────────────────────────────────────────────────────────

/// The room a fruit's sprite keeps around its body (the leaf on top, the outline).
const double kCatchFruitPad = 18;

/// The glossy body of a fruit, [w] × [h] around the origin.
void _body(Canvas canvas, CatchLook look, Color base, double w, double h) {
  final rect = Rect.fromCenter(center: Offset.zero, width: w, height: h);
  final shape = RRect.fromRectAndRadius(rect, Radius.elliptical(math.min(w / 2, h * 0.62), h / 2));
  canvas.drawRRect(shape, Paint()..color = Color.lerp(base, look.ink, 0.2)!);
  canvas.save();
  canvas.clipRRect(shape);
  // the lit part: the same shape moved towards the light leaves a shaded side, as on the design's balloons
  canvas.drawRRect(shape.shift(Offset(-h * 0.1, -h * 0.1)), Paint()..color = base);
  final shine = Offset(-w * 0.26, -h * 0.24);
  canvas.drawCircle(
      shine,
      h * 0.5,
      Paint()
        ..shader = ui.Gradient.radial(shine, h * 0.5, [look.paper.withValues(alpha: 0.5), look.paper.withValues(alpha: 0.16), look.paper.withValues(alpha: 0)], const [0, 0.45, 1]));
  canvas.restore();
  if (look.outline > 0.6) {
    canvas.drawRRect(
        shape.deflate(0.75),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Color.lerp(base, look.ink, 0.35)!);
  }
}

void _leaf(Canvas canvas, CatchLook look, double h) {
  final top = -h / 2;
  canvas.drawPath(
      Path()
        ..moveTo(0, top + 3)
        ..quadraticBezierTo(-1, top - 5, 3, top - 10),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3.4
        ..color = look.woodDark);
  final leaf = Path()
    ..moveTo(3, top - 4)
    ..cubicTo(7, top - 17, 20, top - 17, 26, top - 11)
    ..cubicTo(22, top - 1, 11, top + 1, 3, top - 4)
    ..close();
  canvas.drawPath(leaf, Paint()..color = look.leaf);
  canvas.drawPath(
      Path()
        ..moveTo(5, top - 5)
        ..quadraticBezierTo(13, top - 10, 22, top - 11),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = look.paper.withValues(alpha: 0.55));
}

/// A fruit with its word, laid out once.
CatchCell catchFruitCell(CatchLook look, int color, TextPainter word, double w, double h) => CatchCell(
      Size(w + kCatchFruitPad * 2, h + kCatchFruitPad * 2),
      (canvas) {
        _leaf(canvas, look, h);
        _body(canvas, look, look.fruits[color % look.fruits.length], w, h);
        word.paint(canvas, Offset(-word.width / 2, -word.height / 2));
      },
    );

// ─────────────────────────────────────────────────────────────────────────────
//  The basket and the other things
// ─────────────────────────────────────────────────────────────────────────────

/// The sprites of [catchPropCells], in order; the small caught fruits (one per colour) follow from [mini].
abstract final class CatchProp {
  static const int back = 0, front = 1, star = 2, clock = 3, glow = 4, check = 5, cross = 6, mini = 7;
}

/// The basket's height for a mouth of [w].
double catchBasketHeight(double w) => w * 0.58;

/// The rim's height over the basket's centre.
double catchRim(double w) => catchBasketHeight(w) * 0.36;

Path _starPath(double r) {
  final p = Path();
  for (var i = 0; i < 10; i++) {
    final a = -math.pi / 2 + i * math.pi / 5, d = i.isEven ? r : r * 0.5;
    i == 0 ? p.moveTo(math.cos(a) * d, math.sin(a) * d) : p.lineTo(math.cos(a) * d, math.sin(a) * d);
  }
  return p..close();
}

List<CatchCell> catchPropCells(CatchLook look, double w, double u) {
  final h = catchBasketHeight(w), rim = -catchRim(w), ry = h * 0.13;
  final box = Size(w + 20, h + 24);
  final mouth = Rect.fromCenter(center: Offset(0, rim), width: w, height: ry * 2);
  Paint line(Color c, double s) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = s
    ..color = c;

  void back(Canvas c) {
    c.drawOval(mouth, Paint()..shader = ui.Gradient.linear(mouth.topCenter, mouth.bottomCenter, [look.woodDark, Color.lerp(look.woodDark, look.ink, 0.45)!]));
    c.drawArc(mouth, math.pi, math.pi, false, line(look.wood, h * 0.1));
    c.drawArc(mouth, math.pi, math.pi, false, line(look.woodLight, h * 0.035));
  }

  void front(Canvas c) {
    final low = h / 2, half = w / 2, foot = w * 0.37;
    final body = Path()
      ..moveTo(-half, rim)
      ..cubicTo(-half * 0.98, rim + h * 0.4, -foot * 1.08, low - h * 0.16, -foot * 0.94, low - h * 0.07)
      ..quadraticBezierTo(-foot * 0.88, low, -foot * 0.7, low)
      ..lineTo(foot * 0.7, low)
      ..quadraticBezierTo(foot * 0.88, low, foot * 0.94, low - h * 0.07)
      ..cubicTo(foot * 1.08, low - h * 0.16, half * 0.98, rim + h * 0.4, half, rim)
      ..arcTo(mouth, 0, math.pi, false)
      ..close();
    c.drawPath(body, Paint()..color = Color.lerp(look.wood, look.woodDark, 0.6)!);
    c.save();
    c.clipPath(body);
    // the weave: short bars over and under, row by row
    const cols = 11, rows = 7;
    final bw = w / cols, bh = h * 0.94 / rows;
    final bar = Paint();
    for (var r = 0; r < rows; r++) {
      for (var k = -1; k <= cols; k++) {
        final over = (r + k).isEven;
        final cx = -half + (k + 0.5) * bw, cy = rim + h * 0.04 + (r + 0.5) * bh + math.cos((cx / half).clamp(-1.0, 1.0) * math.pi / 2) * ry * 0.9;
        final rr = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy), width: over ? bw * 1.5 : bw * 0.9, height: bh * 0.94), Radius.circular(bh * 0.45));
        // lit from the left, like the fruit
        final shade = ((cx / half) * 0.5 + 0.5).clamp(0.0, 1.0);
        bar.color = Color.lerp(over ? look.woodLight : look.wood, look.woodDark, (over ? 0.04 : 0.1) + shade * 0.3)!;
        c.drawRRect(rr, bar);
      }
    }
    // the ribbon
    final band = Path()
      ..moveTo(-half, rim + h * 0.36)
      ..quadraticBezierTo(0, rim + h * 0.36 + ry * 1.9, half, rim + h * 0.36)
      ..lineTo(half, rim + h * 0.58)
      ..quadraticBezierTo(0, rim + h * 0.58 + ry * 1.9, -half, rim + h * 0.58)
      ..close();
    c.drawPath(band, Paint()..shader = ui.Gradient.linear(Offset(-half, 0), Offset(half, 0), [Color.lerp(look.ribbon, look.paper, 0.22)!, look.ribbon, Color.lerp(look.ribbon, look.ink, 0.25)!], const [0, 0.5, 1]));
    c.restore();
    // the rim: a thick braid along the near half of the mouth
    c.drawArc(mouth, 0, math.pi, false, line(look.woodDark, h * 0.2));
    c.drawArc(mouth, 0, math.pi, false, line(look.wood, h * 0.15));
    final stitch = line(look.woodLight, h * 0.045);
    for (var i = 0; i <= 16; i++) {
      final a = math.pi * i / 16;
      final o = Offset(math.cos(a) * w / 2, rim + math.sin(a) * ry);
      c.drawLine(o.translate(-h * 0.035, h * 0.04), o.translate(h * 0.035, -h * 0.04), stitch);
    }
    // the badge on the ribbon
    final badge = Offset(0, rim + h * 0.47 + ry * 0.95);
    c.drawCircle(badge, h * 0.17, Paint()..color = look.paper);
    c.save();
    c.translate(badge.dx, badge.dy);
    c.drawPath(_starPath(h * 0.125), Paint()..color = look.gold);
    c.restore();
  }

  final sr = 17.0 * u;
  void star(Canvas c) {
    final p = _starPath(sr);
    final d = Color.lerp(look.gold, look.ink, 0.22)!;
    c.drawPath(p, line(d, sr * 0.34));
    c.drawPath(p, Paint()..color = d);
    c.save();
    c.translate(-sr * 0.05, -sr * 0.06);
    c.drawPath(_starPath(sr * 0.96), line(look.gold, sr * 0.16));
    c.drawPath(_starPath(sr * 0.96), Paint()..color = look.gold);
    c.restore();
    c.drawCircle(Offset(-sr * 0.2, -sr * 0.22), sr * 0.2, Paint()..color = look.paper.withValues(alpha: 0.75));
  }

  final cr = 17.0 * u;
  void clock(Canvas c) {
    final blue = look.fruits.last;
    c.drawCircle(Offset.zero, cr, Paint()..color = Color.lerp(blue, look.ink, 0.25)!);
    c.drawCircle(Offset(-cr * 0.05, -cr * 0.06), cr * 0.94, Paint()..color = blue);
    c.drawCircle(Offset.zero, cr * 0.7, Paint()..color = look.paper);
    final hand = line(look.ink, cr * 0.15);
    c.drawLine(Offset.zero, Offset(0, -cr * 0.46), hand);
    c.drawLine(Offset.zero, Offset(cr * 0.32, cr * 0.1), hand);
  }

  void glow(Canvas c) => c.drawCircle(
      Offset.zero, 64, Paint()..shader = ui.Gradient.radial(Offset.zero, 64, [for (final a in const [0.8, 0.42, 0.0]) Color.lerp(look.gold, look.paper, 0.45)!.withValues(alpha: a)], const [0, 0.5, 1]));

  final mr = 13.0 * u;
  void mark(Canvas c, Color fill, Path p) {
    c.drawCircle(Offset.zero, mr, Paint()..color = look.paper);
    c.drawCircle(Offset.zero, mr * 0.84, Paint()..color = fill);
    c.drawPath(p, line(look.paper, mr * 0.24));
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

  Size sq(double r) => Size.square(r * 2 + 6);
  return [
    CatchCell(box, back),
    CatchCell(box, front),
    CatchCell(sq(sr * 1.1), star),
    CatchCell(sq(cr), clock),
    CatchCell(sq(64), glow),
    CatchCell(sq(mr), (c) => mark(c, look.success, tick)),
    CatchCell(sq(mr), (c) => mark(c, look.danger, cross)),
    for (final f in look.fruits)
      CatchCell(Size(34 * u + 8, 30 * u + 8), (c) => _body(c, look, f, 34 * u, 30 * u)),
  ];
}
