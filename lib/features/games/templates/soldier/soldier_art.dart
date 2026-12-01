// lib/features/games/templates/soldier/soldier_art.dart — everything Soldier draws (v5 G4). No image assets: the
// yard, the things that stand in it, the cadet with a paint blaster, the word boards, the drones and the boss are
// vector shapes in the colours of the game palette (GamePalette) and the app theme.
//
//   SoldierLook          the colours, derived once from a GamePalette
//   SoldierPose          how the cadet stands this frame (the game keeps ONE and changes it)
//   paintSoldier         the cadet from one of four sides: a walk cycle (legs and arm swing, the body bobs), an idle
//                        breath, the blaster turned to the aim, a kick-back and a splash of paint when it fires,
//                        a cheer at the end
//   paintSoldierGround   the yard: grass outside, a fenced field of tiles (drawn once into a picture)
//   paintSoldierFence    the fence at the near side (drawn over the cadet: it stands in front)
//   paintSoldierObstacle a crate, a paint bucket, a rock or a bush
//   paintSoldierBoard    a word board on a post, or flying as a drone; its state mark (right, wrong, "this one")
//   paintSoldierBoss     the boss drone with its lights
//
// The per-frame painters allocate no Paint and no Path: they reuse the ones below.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';

import 'soldier_round.dart';

class SoldierLook {
  const SoldierLook({
    required this.outer,
    required this.outerDark,
    required this.tileA,
    required this.tileB,
    required this.tuft,
    required this.sand,
    required this.wood,
    required this.woodDark,
    required this.woodLight,
    required this.rock,
    required this.rockLight,
    required this.bush,
    required this.bushLight,
    required this.ink,
    required this.paper,
    required this.shadow,
    required this.uniform,
    required this.uniformDark,
    required this.helmet,
    required this.helmetRim,
    required this.band,
    required this.pack,
    required this.skin,
    required this.hair,
    required this.blush,
    required this.boot,
    required this.blaster,
    required this.blasterDark,
    required this.paints,
    required this.gold,
    required this.danger,
    required this.success,
    required this.boss,
    required this.bossLight,
    required this.visor,
    required this.glow,
    required this.outline,
  });

  final Color outer, outerDark, tileA, tileB, tuft, sand;
  final Color wood, woodDark, woodLight, rock, rockLight, bush, bushLight;
  final Color ink, paper, shadow;
  final Color uniform, uniformDark, helmet, helmetRim, band, pack, skin, hair, blush, boot;
  final Color blaster, blasterDark;

  /// The colours of the paint the blaster shoots, in turn.
  final List<Color> paints;
  final Color gold, danger, success;
  final Color boss, bossLight, visor, glow;

  /// The weight of the cartoon outline (1 = kids, less for older looks).
  final double outline;

  factory SoldierLook.from(GamePalette p, {required Color primary, required Color danger, required Color success, double outline = 1}) {
    Color mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;
    final wood = mix(p.hair, p.gold, 0.46);
    final rock = mix(p.ink, p.paper, 0.6);
    final boss = mix(p.ink, primary, 0.5);
    return SoldierLook(
      outer: mix(p.near, p.mid, 0.3),
      outerDark: mix(p.near, p.ink, 0.28),
      tileA: mix(p.mid, p.far, 0.62),
      tileB: mix(p.mid, p.far, 0.4),
      tuft: mix(p.near, p.mid, 0.45),
      sand: mix(p.paper, p.gold, 0.34),
      wood: wood,
      woodDark: mix(p.hair, p.ink, 0.15),
      woodLight: mix(wood, p.paper, 0.4),
      rock: rock,
      rockLight: mix(rock, p.paper, 0.5),
      bush: mix(p.near, p.ink, 0.12),
      bushLight: mix(p.near, p.mid, 0.7),
      ink: p.ink,
      paper: p.paper,
      shadow: p.ink.withValues(alpha: 0.22),
      uniform: mix(primary, p.paper, 0.06),
      uniformDark: mix(primary, p.ink, 0.42),
      helmet: mix(primary, p.paper, 0.24),
      helmetRim: mix(primary, p.ink, 0.22),
      band: p.gold,
      pack: mix(wood, p.paper, 0.22),
      skin: p.skin,
      hair: p.hair,
      blush: p.accent.withValues(alpha: 0.38),
      boot: mix(p.hair, p.ink, 0.55),
      blaster: mix(p.accent2, p.paper, 0.08),
      blasterDark: mix(p.ink, p.accent2, 0.18),
      paints: [p.accent, mix(p.skyTop, p.paper, 0.18), p.gold],
      gold: p.gold,
      danger: danger,
      success: success,
      boss: boss,
      bossLight: mix(boss, p.paper, 0.34),
      visor: mix(p.ink, boss, 0.2),
      glow: p.glow,
      outline: outline,
    );
  }
}

/// How the cadet stands this frame.
class SoldierPose {
  SoldierFacing facing = SoldierFacing.down;

  /// The walk cycle, 0..1 (two steps).
  double walk = 0;

  /// 0 standing .. 1 walking (blends the cycle in and out).
  double moving = 0;

  /// Where the blaster points, radians in screen axes (0 = right, pi / 2 = down).
  double aim = math.pi / 2;

  /// 1 right after a shot, falling to 0: the kick-back and the splash at the nozzle.
  double recoil = 0, flash = 0;

  /// Seconds, for the idle breath and the blink.
  double time = 0;

  /// 0..1: arms up, hopping (the round is won).
  double cheer = 0;

  /// 1 right after a miss, falling to 0.
  double hurt = 0;

  /// Which paint is in the tank.
  int paint = 0;
}

final Paint _f = Paint();
final Paint _s = Paint()
  ..style = PaintingStyle.stroke
  ..strokeJoin = StrokeJoin.round;
final Paint _l = Paint()
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round;
final Path _path = Path();
const double _pi = math.pi;

void _rr(Canvas c, double l, double t, double r, double b, double rad, Color fill, [Color? ink, double ow = 0]) {
  final rr = RRect.fromLTRBR(l, t, r, b, Radius.circular(rad));
  c.drawRRect(rr, _f..color = fill);
  if (ink != null && ow > 0) {
    c.drawRRect(
        rr,
        _s
          ..color = ink
          ..strokeWidth = ow);
  }
}

void _ov(Canvas c, double cx, double cy, double rx, double ry, Color fill, [Color? ink, double ow = 0]) {
  final r = Rect.fromLTRB(cx - rx, cy - ry, cx + rx, cy + ry);
  c.drawOval(r, _f..color = fill);
  if (ink != null && ow > 0) {
    c.drawOval(
        r,
        _s
          ..color = ink
          ..strokeWidth = ow);
  }
}

void _ci(Canvas c, double cx, double cy, double r, Color fill, [Color? ink, double ow = 0]) => _ov(c, cx, cy, r, r, fill, ink, ow);

void _line(Canvas c, double x1, double y1, double x2, double y2, double w, Color color) {
  c.drawLine(
      Offset(x1, y1),
      Offset(x2, y2),
      _l
        ..color = color
        ..strokeWidth = w);
}

/// A rounded limb with its outline.
void _limb(Canvas c, double x1, double y1, double x2, double y2, double w, Color fill, Color ink, double ow) {
  if (ow > 0) _line(c, x1, y1, x2, y2, w + ow * 2, ink);
  _line(c, x1, y1, x2, y2, w, fill);
}

// ─────────────────────────────────────────────────────────────────────────────
//  The cadet
// ─────────────────────────────────────────────────────────────────────────────

/// Draws the cadet [h] tall with the feet at the origin.
void paintSoldier(Canvas c, SoldierLook k, SoldierPose p, double h) {
  final u = h / 20;
  final hop = p.cheer * math.sin(p.time * 7).abs() * 2.4;
  c.save();
  c.scale(u, u);
  // the shadow stays on the ground and shrinks while the cadet is in the air
  _ov(c, 0, 0.1, 4.7 - hop * 0.4, 1.5 - hop * 0.12, k.shadow);
  c.translate(0, -hop);
  if (p.hurt > 0) c.rotate(math.sin(p.time * 38) * 0.07 * p.hurt);
  final ow = 0.42 * k.outline;
  final facing = p.cheer > 0.5 ? SoldierFacing.down : p.facing;
  switch (facing) {
    case SoldierFacing.down:
      _front(c, k, p, ow);
    case SoldierFacing.up:
      _back(c, k, p, ow);
    case SoldierFacing.right:
      _side(c, k, p, ow, p.aim);
    case SoldierFacing.left:
      c.scale(-1, 1);
      _side(c, k, p, ow, _pi - p.aim);
  }
  c.restore();
}

double _bob(SoldierPose p) =>
    -math.sin(p.walk * 2 * _pi).abs() * 0.75 * p.moving + math.sin(p.time * 2.6) * 0.22 * (1 - p.moving);

void _frontLeg(Canvas c, SoldierLook k, double side, double lift, double bob, double ow) {
  _limb(c, side * 2.1, -5.2 + bob, side * 2.1, -1.7 - lift, 2.7, k.uniformDark, k.ink, ow);
  _ov(c, side * 2.25, -0.95 - lift, 2.05, 1.25, k.boot, k.ink, ow);
}

void _body(Canvas c, SoldierLook k, double half, double bob, double ow) {
  _rr(c, -half, -12 + bob, half, -4.9 + bob, 2.6, k.uniform, k.ink, ow);
  c.drawRect(Rect.fromLTRB(-half + ow / 2, -7.1 + bob, half - ow / 2, -6.0 + bob), _f..color = k.uniformDark);
}

void _front(Canvas c, SoldierLook k, SoldierPose p, double ow) {
  final s = math.sin(p.walk * 2 * _pi), m = p.moving, bob = _bob(p), up = p.cheer;
  _frontLeg(c, k, -1, math.max(0.0, -s) * 1.9 * m, bob, ow);
  _frontLeg(c, k, 1, math.max(0.0, s) * 1.9 * m, bob, ow);
  // the free arm swings against the legs; in a cheer it goes up
  final hx = -5.6 + (-6.6 + 5.6) * up, hy = (-6.9 + bob - s * 1.1 * m) * (1 - up) + (-17.6 + bob) * up;
  _limb(c, -4.0, -10.7 + bob, hx, hy, 2.3, k.uniform, k.ink, ow);
  _ci(c, hx, hy, 1.15, k.skin, k.ink, ow);
  _body(c, k, 4.3, bob, ow);
  _rr(c, -0.85, -7.3 + bob, 0.85, -5.8 + bob, 0.3, k.band);
  _ci(c, -2.3, -9.9 + bob, 0.85, k.band, k.ink, ow * 0.6);
  _head(c, k, p, 0, -15.4 + bob * 1.15, 0, ow);
  final px = 2.4 + (7.2 - 2.4) * up, py = (-7.3 + bob) * (1 - up) + (-15.2 + bob) * up;
  _limb(c, 4.0, -10.7 + bob, px, py, 2.3, k.uniform, k.ink, ow);
  _gun(c, k, p, px, py, p.aim * (1 - up) + (-_pi / 2) * up, ow);
}

void _back(Canvas c, SoldierLook k, SoldierPose p, double ow) {
  final s = math.sin(p.walk * 2 * _pi), m = p.moving, bob = _bob(p);
  // the blaster is on the far side of the body
  _gun(c, k, p, 2.6, -9.4 + bob, p.aim, ow);
  _frontLeg(c, k, -1, math.max(0.0, s) * 1.9 * m, bob, ow);
  _frontLeg(c, k, 1, math.max(0.0, -s) * 1.9 * m, bob, ow);
  final hy = -6.9 + bob + s * 1.1 * m;
  _limb(c, -4.0, -10.7 + bob, -5.5, hy, 2.3, k.uniform, k.ink, ow);
  _ci(c, -5.5, hy, 1.15, k.skin, k.ink, ow);
  _limb(c, 4.0, -10.7 + bob, 4.3, -8.4 + bob, 2.3, k.uniform, k.ink, ow);
  _body(c, k, 4.3, bob, ow);
  _rr(c, -2.9, -11.2 + bob, 2.9, -6.3 + bob, 1.2, k.pack, k.ink, ow);
  _line(c, -2.2, -9.4 + bob, 2.2, -9.4 + bob, 0.45, k.woodDark);
  _rr(c, -3.4, -12.5 + bob, 3.4, -10.9 + bob, 0.8, k.sand, k.ink, ow);
  _head(c, k, p, 0, -15.4 + bob * 1.15, 1, ow);
}

void _sideLeg(Canvas c, SoldierLook k, double hx, double hy, double a, Color fill, double ow) {
  var fx = hx + math.sin(a) * 4.0, fy = hy + math.cos(a) * 4.0 - math.max(0.0, math.sin(a)) * 0.9;
  if (fy > -1.3) fy = -1.3;
  _limb(c, hx, hy, fx, fy, 2.7, fill, k.ink, ow);
  fx += 0.75;
  _ov(c, fx, math.min(fy + 0.4, -0.95), 2.15, 1.2, k.boot, k.ink, ow);
}

/// The cadet from the side, looking right ([aim] in this mirrored-or-not frame).
void _side(Canvas c, SoldierLook k, SoldierPose p, double ow, double aim) {
  final s = math.sin(p.walk * 2 * _pi), m = p.moving, bob = _bob(p);
  final a = s * 0.62 * m;
  _sideLeg(c, k, -0.4, -5.3 + bob, -a, Color.lerp(k.uniformDark, k.ink, 0.25)!, ow);
  _rr(c, -5.2, -11.3 + bob, -2.6, -6.5 + bob, 1.0, k.pack, k.ink, ow);
  _body(c, k, 3.3, bob, ow);
  _sideLeg(c, k, 0.4, -5.3 + bob, a, k.uniformDark, ow);
  _head(c, k, p, 0.5, -15.4 + bob * 1.15, 2, ow);
  final px = 2.3, py = -7.1 + bob;
  _limb(c, 0.1, -10.5 + bob, px, py, 2.3, k.uniform, k.ink, ow);
  _gun(c, k, p, px, py, aim, ow);
}

/// The head. [view]: 0 front, 1 back, 2 side (looking right).
void _head(Canvas c, SoldierLook k, SoldierPose p, double cx, double cy, int view, double ow) {
  const r = 4.7;
  if (view == 2) _ov(c, cx - 3.2, cy + 1.3, 1.7, 2.2, k.hair, k.ink, ow);
  _ci(c, cx, cy, r, k.skin, k.ink, ow);
  if (view == 1) {
    // the back of the head: hair under the helmet
    _path
      ..reset()
      ..addArc(Rect.fromCircle(center: Offset(cx, cy), radius: r), 0, _pi)
      ..close();
    c.drawPath(_path, _f..color = k.hair);
    c.drawPath(
        _path,
        _s
          ..color = k.ink
          ..strokeWidth = ow);
  }
  // the helmet: a dome, a rim, a gold band
  final dome = view == 1 ? 0.9 : -0.4;
  _path
    ..reset()
    ..addArc(Rect.fromCircle(center: Offset(cx, cy + dome), radius: r + 0.45), _pi, _pi)
    ..close();
  c.drawPath(_path, _f..color = k.helmet);
  c.drawPath(
      _path,
      _s
        ..color = k.ink
        ..strokeWidth = ow);
  _line(c, cx - 4.3, cy + dome - 1.75, cx + 4.3, cy + dome - 1.75, 0.75, k.band);
  final front = view == 2 ? 6.7 : 5.6;
  _rr(c, cx - 5.6 + (view == 2 ? 0.5 : 0), cy + dome - 1.0, cx + front, cy + dome + 0.5, 0.75, k.helmetRim, k.ink, ow);
  if (view == 1) return;
  if (view == 0) _ci(c, cx, cy + dome - 3.6, 0.95, k.band, k.ink, ow * 0.6);
  // the face
  final blink = (p.time % 3.6) < 0.12 || p.hurt > 0.4;
  final ey = cy + 1.75;
  void eye(double x) {
    _ov(c, x, ey, 0.74, blink ? 0.14 : 0.9, k.ink);
    if (!blink) _ci(c, x + 0.24, ey - 0.32, 0.27, k.paper);
  }

  if (view == 0) {
    eye(cx - 1.85);
    eye(cx + 1.85);
    _ci(c, cx - 3.2, cy + 2.9, 0.9, k.blush);
    _ci(c, cx + 3.2, cy + 2.9, 0.9, k.blush);
  } else {
    eye(cx + 2.5);
    _ci(c, cx + 1.1, cy + 2.95, 0.9, k.blush);
  }
  final mx = view == 0 ? cx : cx + 3.0, my = cy + 2.95;
  if (p.cheer > 0.5) {
    c.drawArc(Rect.fromLTRB(mx - 1.15, my - 1.15, mx + 1.15, my + 1.15), 0, _pi, true, _f..color = k.ink);
  } else if (p.hurt > 0.4) {
    _ci(c, mx, my + 0.3, 0.55, k.ink);
  } else {
    final w = view == 0 ? 1.05 : 0.75;
    c.drawArc(
        Rect.fromLTRB(mx - w, my - 0.8, mx + w, my + 0.6),
        0.12 * _pi,
        0.76 * _pi,
        false,
        _l
          ..color = k.ink
          ..strokeWidth = 0.42);
  }
}

/// How far the nozzle is from the hand, in the cadet's units (a twentieth of the height).
const double kSoldierMuzzle = 8.1;

/// The paint blaster, held at ([px], [py]) and turned to [angle].
void _gun(Canvas c, SoldierLook k, SoldierPose p, double px, double py, double angle, double ow) {
  final paint = k.paints[p.paint % k.paints.length];
  c.save();
  c.translate(px, py);
  c.rotate(angle);
  // never upside down
  if (math.cos(angle) < 0) c.scale(1, -1);
  c.translate(-p.recoil * 1.4, 0);
  _rr(c, -1.6, 0.2, 0.7, 3.1, 0.6, k.blasterDark, k.ink, ow);
  _rr(c, -2.5, -1.5, 5.2, 1.3, 1.2, k.blaster, k.ink, ow);
  _ci(c, 0.6, -2.35, 1.7, paint, k.ink, ow);
  _ci(c, 0.1, -2.9, 0.45, k.paper.withValues(alpha: 0.85));
  _rr(c, 5.2, -1.0, 7.0, 0.8, 0.4, k.blasterDark, k.ink, ow);
  _rr(c, 6.8, -1.5, 7.8, 1.3, 0.45, k.blaster, k.ink, ow);
  _ci(c, -0.2, 1.6, 1.15, k.skin, k.ink, ow);
  final fl = p.flash;
  if (fl > 0) {
    // a splash of paint at the nozzle
    final grow = 1.25 - fl * 0.5;
    _ci(c, 9.2, -0.1, 2.7 * grow, paint.withValues(alpha: fl));
    _ci(c, 9.0, -0.1, 1.35 * grow, k.paper.withValues(alpha: fl));
    final d = (1 - fl) * 3.4;
    _ci(c, 11.2 + d, -1.9 - d * 0.5, 0.75, paint.withValues(alpha: fl));
    _ci(c, 11.8 + d, 0.4, 0.6, paint.withValues(alpha: fl));
    _ci(c, 10.9 + d, 2.0 + d * 0.5, 0.7, paint.withValues(alpha: fl));
  }
  c.restore();
}

// ─────────────────────────────────────────────────────────────────────────────
//  The yard
// ─────────────────────────────────────────────────────────────────────────────

/// The whole yard on a canvas of [size]: grass, then the fenced [field] of [cols] x [rows] tiles of [cell].
void paintSoldierGround(Canvas c, Size size, Rect field, double cell, int cols, int rows, SoldierLook k, int seed) {
  final r = math.Random(seed * 7919 + 17);
  final all = Offset.zero & size;
  final f = Paint();
  c.drawRect(all, f..color = k.outer);
  // the grass outside: soft darker patches, tufts, a few flowers
  final patches = (size.width * size.height / (cell * cell * 5)).ceil().clamp(6, 90);
  for (var i = 0; i < patches; i++) {
    final at = Offset(r.nextDouble() * size.width, r.nextDouble() * size.height);
    c.drawOval(Rect.fromCenter(center: at, width: cell * (0.9 + r.nextDouble() * 1.6), height: cell * (0.5 + r.nextDouble() * 0.7)),
        f..color = k.outerDark.withValues(alpha: 0.16));
  }
  final blade = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = math.max(1.2, cell * 0.035);
  void tuft(Offset at, Color color, double s) {
    blade.color = color;
    c.drawLine(at, at + Offset(-s * 0.5, -s), blade);
    c.drawLine(at, at + Offset(0, -s * 1.25), blade);
    c.drawLine(at, at + Offset(s * 0.5, -s), blade);
  }

  void flower(Offset at, Color color, double s) {
    for (var j = 0; j < 5; j++) {
      final a = j * 2 * _pi / 5;
      c.drawCircle(at + Offset(math.cos(a), math.sin(a)) * s, s * 0.62, f..color = color);
    }
    c.drawCircle(at, s * 0.6, f..color = k.gold);
  }

  final outside = field.inflate(cell * 0.5);
  for (var i = 0; i < patches * 2; i++) {
    final at = Offset(r.nextDouble() * size.width, r.nextDouble() * size.height);
    if (outside.contains(at)) continue;
    if (i % 5 == 0) {
      flower(at, i % 2 == 0 ? k.paper : k.paints[0], cell * 0.055);
    } else {
      tuft(at, k.outerDark.withValues(alpha: 0.55), cell * 0.11);
    }
  }
  // the field: a soft shadow, a wooden kerb, the tiles
  final kerb = cell * 0.13;
  final radius = Radius.circular(cell * 0.3);
  final outerR = RRect.fromRectAndRadius(field.inflate(kerb), radius);
  c.drawRRect(outerR.shift(Offset(0, cell * 0.16)), f..color = k.ink.withValues(alpha: 0.22));
  c.drawRRect(outerR, f..color = k.woodDark);
  c.drawRRect(RRect.fromRectAndRadius(field.inflate(kerb * 0.45), radius), f..color = k.wood);
  final inner = RRect.fromRectAndRadius(field, Radius.circular(cell * 0.2));
  c.save();
  c.clipRRect(inner);
  c.drawRect(field, f..color = k.tileA);
  for (var y = 0; y < rows; y++) {
    for (var x = 0; x < cols; x++) {
      if ((x + y).isOdd) {
        c.drawRect(Rect.fromLTWH(field.left + x * cell, field.top + y * cell, cell + 0.5, cell + 0.5), f..color = k.tileB);
      }
    }
  }
  // the far fence throws a little shade on the first row
  c.drawRect(
      Rect.fromLTWH(field.left, field.top, field.width, cell * 0.3),
      f
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [k.ink.withValues(alpha: 0.2), k.ink.withValues(alpha: 0)],
        ).createShader(Rect.fromLTWH(field.left, field.top, field.width, cell * 0.3)));
  f.shader = null;
  for (var i = 0; i < cols * rows ~/ 2; i++) {
    final at = Offset(field.left + r.nextDouble() * field.width, field.top + cell * 0.3 + r.nextDouble() * (field.height - cell * 0.4));
    if (i % 7 == 0) {
      flower(at, i % 2 == 0 ? k.paper : k.paints[0], cell * 0.045);
    } else if (i % 7 == 3) {
      c.drawOval(Rect.fromCenter(center: at, width: cell * 0.14, height: cell * 0.09), f..color = k.rockLight.withValues(alpha: 0.8));
    } else {
      tuft(at, k.tuft.withValues(alpha: 0.6), cell * 0.09);
    }
  }
  // where the cadet starts: a painted ring on the grass
  final home = Offset(field.center.dx, field.bottom - cell * 0.9);
  c.drawOval(Rect.fromCenter(center: home, width: cell * 1.5, height: cell * 0.82), f..color = k.sand.withValues(alpha: 0.5));
  c.drawOval(
      Rect.fromCenter(center: home, width: cell * 1.5, height: cell * 0.82),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell * 0.05
        ..color = k.paper.withValues(alpha: 0.75));
  c.restore();
  _fence(c, k, field.left, field.right, field.top + cell * 0.02, cell, tall: true);
}

/// The fence at the near side of the [field]; drawn after the cadet, who stands behind it.
void paintSoldierFence(Canvas c, Rect field, double cell, SoldierLook k) =>
    _fence(c, k, field.left, field.right, field.bottom + cell * 0.1, cell, tall: false);

void _fence(Canvas c, SoldierLook k, double left, double right, double base, double cell, {required bool tall}) {
  final h = cell * (tall ? 0.56 : 0.34);
  final f = Paint();
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(1.0, cell * 0.03 * k.outline)
    ..color = k.ink.withValues(alpha: 0.75);
  final n = math.max(2, ((right - left) / cell).round());
  final gap = (right - left) / n;
  final rail = cell * 0.11;
  for (final y in tall ? [base - h * 0.78, base - h * 0.36] : [base - h * 0.62]) {
    final rr = RRect.fromLTRBR(left - cell * 0.04, y - rail / 2, right + cell * 0.04, y + rail / 2, Radius.circular(rail / 2));
    c.drawRRect(rr, f..color = k.woodLight);
    c.drawRRect(rr, line);
  }
  for (var i = 0; i <= n; i++) {
    final x = left + i * gap;
    final post = RRect.fromLTRBR(x - cell * 0.075, base - h, x + cell * 0.075, base, Radius.circular(cell * 0.05));
    c.drawRRect(post, f..color = k.wood);
    c.drawRRect(post, line);
    c.drawRRect(
        RRect.fromLTRBR(x - cell * 0.075, base - h, x + cell * 0.075, base - h + cell * 0.09, Radius.circular(cell * 0.05)), f..color = k.woodLight);
  }
}

/// What stands on a tile.
enum SoldierObstacle {
  crate,
  bucket,
  rock,
  bush;

  /// A paint ball stops at it (a bush is low: the ball flies over).
  bool get stopsPaint => this != bush;
}

/// One obstacle with the middle of its foot at the origin, on a tile of [cell].
void paintSoldierObstacle(Canvas c, SoldierObstacle kind, double cell, SoldierLook k) {
  final ow = math.max(1.0, cell * 0.035) * k.outline;
  _ov(c, cell * 0.04, cell * 0.02, cell * 0.46, cell * 0.14, k.shadow);
  switch (kind) {
    case SoldierObstacle.crate:
      final w = cell * 0.4, fh = cell * 0.46, th = cell * 0.28;
      _rr(c, -w, -fh - th, w, -fh + 2, cell * 0.05, k.woodLight, k.ink, ow);
      _rr(c, -w, -fh, w, 0, cell * 0.05, k.wood, k.ink, ow);
      _line(c, -w * 0.72, -fh * 0.86, w * 0.72, -fh * 0.14, cell * 0.035, k.woodDark);
      _line(c, -w * 0.72, -fh * 0.14, w * 0.72, -fh * 0.86, cell * 0.035, k.woodDark);
      _line(c, -w * 0.7, -fh - th * 0.5, w * 0.7, -fh - th * 0.5, cell * 0.03, k.wood);
      // somebody practised on it
      _ci(c, w * 0.42, -fh * 0.6, cell * 0.075, k.paints[0]);
      _ci(c, w * 0.62, -fh * 0.36, cell * 0.035, k.paints[0]);
    case SoldierObstacle.bucket:
      final w = cell * 0.27, h = cell * 0.5;
      _rr(c, -w, -h, w, 0, cell * 0.08, k.rockLight, k.ink, ow);
      c.drawRect(Rect.fromLTRB(-w + ow / 2, -h * 0.56, w - ow / 2, -h * 0.4), _f..color = k.rock);
      _ov(c, 0, -h, w * 1.08, cell * 0.1, k.paints[1], k.ink, ow);
      _rr(c, w * 0.3, -h * 0.98, w * 0.62, -h * 0.5, cell * 0.04, k.paints[1]);
      _ci(c, w * 0.46, -h * 0.46, cell * 0.045, k.paints[1]);
    case SoldierObstacle.rock:
      _ov(c, cell * 0.24, -cell * 0.12, cell * 0.17, cell * 0.13, k.rock, k.ink, ow);
      _ov(c, -cell * 0.04, -cell * 0.24, cell * 0.36, cell * 0.26, k.rock, k.ink, ow);
      _ov(c, -cell * 0.12, -cell * 0.33, cell * 0.2, cell * 0.11, k.rockLight);
    case SoldierObstacle.bush:
      _ci(c, -cell * 0.19, -cell * 0.19, cell * 0.21, k.bush, k.ink, ow);
      _ci(c, cell * 0.2, -cell * 0.18, cell * 0.2, k.bush, k.ink, ow);
      _ci(c, 0, -cell * 0.33, cell * 0.25, k.bush, k.ink, ow);
      _ci(c, 0, -cell * 0.2, cell * 0.2, k.bush);
      _ci(c, -cell * 0.06, -cell * 0.4, cell * 0.12, k.bushLight);
      _ci(c, -cell * 0.22, -cell * 0.23, cell * 0.08, k.bushLight);
      _ci(c, cell * 0.15, -cell * 0.3, cell * 0.04, k.paints[0]);
      _ci(c, cell * 0.25, -cell * 0.14, cell * 0.04, k.paints[0]);
      _ci(c, -cell * 0.05, -cell * 0.13, cell * 0.04, k.paints[0]);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  The word boards
// ─────────────────────────────────────────────────────────────────────────────

/// What a board shows about itself.
enum SoldierMark { none, right, wrong, reveal }

/// A word board [w] x [h] whose bottom middle is at (0, -[lift]): on a post [lift] long, or [flying] with rotors
/// (then [lift] is its height over the ground and the post is not drawn). [life] 0..1 is the bar of the time it
/// stays (under 0 = no bar). The caller paints the word over it.
void paintSoldierBoard(
  Canvas c,
  SoldierLook k,
  double w,
  double h,
  double lift, {
  required Color stripe,
  required double cell,
  bool flying = false,
  double life = -1,
  SoldierMark mark = SoldierMark.none,
  double pulse = 0,
  double spin = 0,
}) {
  final ow = math.max(1.2, cell * 0.036) * k.outline;
  final l = -w / 2, t = -lift - h, r = w / 2, b = -lift;
  if (flying) {
    // two rotors on stalks
    final blade = cell * (0.1 + 0.2 * math.cos(spin).abs());
    for (var i = 0; i < 2; i++) {
      final x = i == 0 ? l + w * 0.2 : r - w * 0.2;
      _line(c, x, t, x, t - cell * 0.15, cell * 0.05, k.ink);
      _ov(c, x, t - cell * 0.17, blade, cell * 0.035, k.ink.withValues(alpha: 0.7));
      _ci(c, x, t - cell * 0.17, cell * 0.04, k.band);
    }
  } else {
    _ov(c, 0, 0, cell * 0.2, cell * 0.07, k.shadow);
    _rr(c, -cell * 0.06, b - 2, cell * 0.06, 0, cell * 0.03, k.wood, k.ink, ow);
  }
  final rad = math.min(h * 0.32, cell * 0.2);
  if (mark == SoldierMark.reveal) {
    final g = 3 + pulse * 5;
    c.drawRRect(RRect.fromLTRBR(l - g, t - g, r + g, b + g, Radius.circular(rad + g)), _f..color = k.gold.withValues(alpha: 0.55 - pulse * 0.25));
  }
  final fill = switch (mark) {
    SoldierMark.right => Color.lerp(k.paper, k.success, 0.3)!,
    SoldierMark.wrong => Color.lerp(k.paper, k.danger, 0.26)!,
    _ => k.paper,
  };
  final edge = switch (mark) {
    SoldierMark.right => k.success,
    SoldierMark.wrong => k.danger,
    SoldierMark.reveal => k.gold,
    _ => flying ? k.boss : k.wood,
  };
  _rr(c, l, t, r, b, rad, edge, k.ink, ow);
  final e = math.max(2.5, cell * 0.07);
  _rr(c, l + e, t + e, r - e, b - e, math.max(2, rad - e), fill);
  // a dab of colour so the boards are not all alike
  _ci(c, l + e + cell * 0.1, t + e + cell * 0.1, cell * 0.055, stripe);
  if (life >= 0 && mark == SoldierMark.none) {
    final x0 = l + e + cell * 0.12, x1 = r - e - cell * 0.12, y = b - e - cell * 0.085;
    _line(c, x0, y, x1, y, cell * 0.05, k.ink.withValues(alpha: 0.12));
    if (life > 0.02) _line(c, x0, y, x0 + (x1 - x0) * life.clamp(0.0, 1.0), y, cell * 0.05, life < 0.3 ? k.danger : k.gold);
  }
}

/// The boss drone, [w] wide, centred on the origin. [hp] of [maxHp] lights are on; [hurt] 1..0 after a hit;
/// [down] = beaten (eyes closed).
void paintSoldierBoss(Canvas c, SoldierLook k, double w, {required double time, required int hp, required int maxHp, double hurt = 0, bool down = false, bool still = false}) {
  final h = w * 0.5, ow = math.max(1.4, w * 0.018) * k.outline;
  final spin = still ? 0.6 : time * 26;
  // rotors
  for (final sx in const [-1.0, 1.0]) {
    final x = sx * w * 0.56;
    _line(c, sx * w * 0.44, -h * 0.1, x, -h * 0.42, w * 0.03, k.ink);
    _ov(c, x, -h * 0.46, w * (0.05 + 0.11 * math.cos(spin + sx).abs()), w * 0.014, k.ink.withValues(alpha: 0.7));
    _ci(c, x, -h * 0.46, w * 0.02, k.band);
  }
  // antenna
  _line(c, 0, -h * 0.5, 0, -h * 0.82, w * 0.022, k.ink);
  _ci(c, 0, -h * 0.86, w * 0.06, k.gold.withValues(alpha: 0.35));
  _ci(c, 0, -h * 0.86, w * 0.034, k.gold, k.ink, ow * 0.7);
  // the body
  _rr(c, -w * 0.46, -h * 0.5, w * 0.46, h * 0.5, h * 0.46, k.boss, k.ink, ow);
  _rr(c, -w * 0.38, -h * 0.43, w * 0.38, -h * 0.18, h * 0.2, k.bossLight.withValues(alpha: 0.55));
  _rr(c, -w * 0.31, -h * 0.26, w * 0.31, h * 0.2, h * 0.2, k.visor, k.ink, ow * 0.8);
  final eye = hurt > 0.2 ? k.danger : k.glow;
  final ex = w * 0.13, ey = -h * 0.04;
  if (down || hurt > 0.2) {
    // squeezed shut
    for (final sx in const [-1.0, 1.0]) {
      _line(c, sx * ex - sx * w * 0.035, ey - h * 0.07, sx * ex + sx * w * 0.035, ey, w * 0.02, eye);
      _line(c, sx * ex + sx * w * 0.035, ey, sx * ex - sx * w * 0.035, ey + h * 0.07, w * 0.02, eye);
    }
  } else {
    final blink = (time % 4.2) < 0.14 ? 0.12 : 1.0;
    _ov(c, -ex, ey, w * 0.04, h * 0.1 * blink, eye);
    _ov(c, ex, ey, w * 0.04, h * 0.1 * blink, eye);
  }
  // the lights: one per right word still to find
  final n = maxHp.clamp(1, 8);
  final gap = math.min(w * 0.1, w * 0.56 / n);
  for (var i = 0; i < n; i++) {
    final x = (i - (n - 1) / 2) * gap;
    _ci(c, x, h * 0.35, gap * 0.3, i < hp ? k.gold : k.visor, k.ink, ow * 0.6);
  }
}
