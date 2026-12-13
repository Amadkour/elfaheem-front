// Grade Cam vision: one upright grey crop per handwritten cell of a registered cover, cut from the full photo.
//
// A table cell is cut inside its ruled borders (a small inset keeps the printed lines out), at a fixed height and
// the width its shape on paper gives. The seat number is a band lying along the flap's lower slanted rule, turned
// horizontal. Every crop also says where it came from in the photo, so the screen can show the box it read.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'cover_register.dart';
import 'cover_template.dart';

/// One cell cut out of the photo.
class GcCrop {
  GcCrop(this.key, this.image, this.quad);
  final GcCellKey key;

  /// Upright, the cell's content only.
  final GrayImage image;

  /// The crop's corners in the photo: top-left, top-right, bottom-right, bottom-left (of the upright crop).
  final List<GcPoint> quad;

  double get left => quad.map((p) => p.x).reduce(math.min);
  double get top => quad.map((p) => p.y).reduce(math.min);
  double get right => quad.map((p) => p.x).reduce(math.max);
  double get bottom => quad.map((p) => p.y).reduce(math.max);
}

class GcCropOptions {
  const GcCropOptions({
    this.cellHeight = 48,
    this.boxHeight = 96,
    this.seatHeight = 64,
    this.insetU = 0.014,
    this.insetV = 0.0065,
    this.boxInsetU = 0.02,
    this.boxInsetV = 0.011,
    this.seatMargin = 0.04,
  });

  /// Output heights in pixels: a table cell, the big total box, the seat band.
  final int cellHeight, boxHeight, seatHeight;

  /// How far inside a table cell's border centre lines the crop starts (table units).
  final double insetU, insetV;
  final double boxInsetU, boxInsetV;

  /// How far the seat band runs past each end of the rule, as a share of the rule.
  final double seatMargin;
}

/// Every cell of the cover: the 14 of the marks column, the big total box and the seat band.
///
/// [photo] may be larger than the image the cover was registered on (a registration made on a preview): the
/// registration is scaled to it.
Map<GcCellKey, GcCrop> gcCropCells(GrayImage photo, GcRegistration reg, {GcCropOptions options = const GcCropOptions()}) {
  final r = _fit(photo, reg);
  return {for (final k in GcCellKey.values) k: _crop(photo, r, k, options)};
}

GcCrop gcCropCell(GrayImage photo, GcRegistration reg, GcCellKey key, {GcCropOptions options = const GcCropOptions()}) =>
    _crop(photo, _fit(photo, reg), key, options);

/// The corners in the photo of a cell's crop (TL, TR, BR, BL) without cutting it.
List<GcPoint> gcCellQuad(GcRegistration reg, GcCellKey key, {GcCropOptions options = const GcCropOptions()}) {
  if (key == GcCellKey.seat) return _seatFrame(reg, options).$1;
  final (u0, v0, u1, v1) = _rect(reg, key, options);
  final h = reg.tableToImage;
  return [h.map(u0, v0), h.map(u1, v0), h.map(u1, v1), h.map(u0, v1)];
}

GcRegistration _fit(GrayImage photo, GcRegistration reg) =>
    photo.width == reg.imageWidth ? reg : reg.scaled(photo.width / reg.imageWidth);

(double, double, double, double) _rect(GcRegistration reg, GcCellKey key, GcCropOptions o) {
  const t = GcCoverTemplate.instance;
  final c = t.cell(key, reg.rowV);
  final box = key == GcCellKey.totalBox;
  final du = box ? o.boxInsetU : o.insetU, dv = box ? o.boxInsetV : o.insetV;
  return (c.u0 + du, c.v0 + dv, c.u1 - du, c.v1 - dv);
}

/// The seat band's corners in the photo and its size on paper as (along, across) in photo pixels.
(List<GcPoint>, double, double) _seatFrame(GcRegistration reg, GcCropOptions o) {
  const t = GcCoverTemplate.instance;
  final a = reg.seatP1, b = reg.seatP2;
  final len = math.sqrt((b.x - a.x) * (b.x - a.x) + (b.y - a.y) * (b.y - a.y));
  final dx = (b.x - a.x) / len, dy = (b.y - a.y) / len;
  // "up" for the writing: the rule climbs to the right, the digits stand on its upper-left side
  final nx = dy, ny = -dx;
  final m = o.seatMargin * len, up = t.seatAbove * len, down = t.seatBelow * len;
  GcPoint at(double along, double above) => GcPoint(a.x + dx * along + nx * above, a.y + dy * along + ny * above);
  return ([at(-m, up), at(len + m, up), at(len + m, -down), at(-m, -down)], len + 2 * m, up + down);
}

GcCrop _crop(GrayImage photo, GcRegistration reg, GcCellKey key, GcCropOptions o) {
  if (key == GcCellKey.seat) {
    final (q, along, across) = _seatFrame(reg, o);
    final outH = o.seatHeight, outW = math.max(8, (outH * along / across).round());
    final out = Uint8List(outW * outH);
    final ss = _taps(across / outH);
    for (var j = 0, p = 0; j < outH; j++) {
      for (var i = 0; i < outW; i++) {
        var s = 0.0;
        for (var b = 0; b < ss; b++) {
          final fy = (j + (b + 0.5) / ss) / outH;
          for (var a = 0; a < ss; a++) {
            final fx = (i + (a + 0.5) / ss) / outW;
            s += photo.sample(
              q[0].x + (q[1].x - q[0].x) * fx + (q[3].x - q[0].x) * fy,
              q[0].y + (q[1].y - q[0].y) * fx + (q[3].y - q[0].y) * fy,
            );
          }
        }
        out[p++] = (s / (ss * ss) + 0.5).toInt();
      }
    }
    return GcCrop(key, GrayImage(outW, outH, out), q);
  }
  final (u0, v0, u1, v1) = _rect(reg, key, o);
  final h = reg.tableToImage, m = h.m;
  final quad = [h.map(u0, v0), h.map(u1, v0), h.map(u1, v1), h.map(u0, v1)];
  final outH = key == GcCellKey.totalBox ? o.boxHeight : o.cellHeight;
  final outW = math.max(8, (outH * (u1 - u0) / ((v1 - v0) * GcCoverTemplate.aspect)).round());
  final srcH = math.sqrt(math.pow(quad[3].x - quad[0].x, 2) + math.pow(quad[3].y - quad[0].y, 2));
  final ss = _taps(srcH / outH);
  final out = Uint8List(outW * outH);
  final du = (u1 - u0) / (outW * ss), dv = (v1 - v0) / (outH * ss);
  final acc = Float64List(outW);
  for (var j = 0, p = 0; j < outH; j++) {
    acc.fillRange(0, outW, 0);
    for (var b = 0; b < ss; b++) {
      final v = v0 + (j * ss + b + 0.5) * dv;
      // the homography along one row of the crop: numerators and denominator move linearly with u
      var xn = m[0] * (u0 + 0.5 * du) + m[1] * v + m[2], yn = m[3] * (u0 + 0.5 * du) + m[4] * v + m[5];
      var wn = m[6] * (u0 + 0.5 * du) + m[7] * v + m[8];
      final xs = m[0] * du, ys = m[3] * du, ws = m[6] * du;
      for (var i = 0; i < outW; i++) {
        var s = 0.0;
        for (var a = 0; a < ss; a++) {
          s += photo.sample(xn / wn, yn / wn);
          xn += xs;
          yn += ys;
          wn += ws;
        }
        acc[i] += s;
      }
    }
    final k = 1.0 / (ss * ss);
    for (var i = 0; i < outW; i++) {
      out[p++] = (acc[i] * k + 0.5).toInt();
    }
  }
  return GcCrop(key, GrayImage(outW, outH, out), quad);
}

/// Samples per output pixel and axis: more when the photo is much finer than the crop, so thin strokes survive.
int _taps(double srcPerOut) => srcPerOut <= 1.3 ? 1 : (srcPerOut <= 2.6 ? 2 : (srcPerOut <= 3.9 ? 3 : 4));
