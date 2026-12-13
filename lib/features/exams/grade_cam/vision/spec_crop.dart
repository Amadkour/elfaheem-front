// Grade Cam vision: the crop and the model input, exactly as the trained model's contract says
// (back/mlops/gradecam/spec.py, sections 1, 2 and 5; the Dart port must match that file, test/exams/grade_cam_reader_parity_test.dart
// checks it against crops cut by the Python code).
//
//   crop      quad TL, TR, BR, BL in photo pixels (pixel centres at integer coordinates). W = clamp(4 * round(48 * wq / hq / 4),
//             32, maxW), S = clamp(round(hq * (1 - 2 * inset) / 48), 1, 4). A (48 S) x (W S) grid at
//             u = inset + (1 - 2 inset) * (j + 0.5) / (W S) (v likewise) through the unit-square -> quad homography, BILINEAR
//             samples (edge pixels replicated), S x S block average, rounded to a byte.
//   input     m = median, lo = 2nd percentile of the crop, x = clamp((m - g) / max(m - lo, 32), 0, 1): ink 1, paper 0.
//   seat band 0.15 L above the lower slanted rule, 0.05 L below, no inset, at most 320 wide.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'gray_image.dart';

const int kGcCropHeight = 48;
const int kGcCellMaxW = 192;
const int kGcSeatMaxW = 320;
const double kGcCellInset = 0.06;
const double kGcSeatUp = 0.15, kGcSeatDown = 0.05;

/// (width, supersampling) of the crop of [q]: spec `crop_size`.
(int, int) gcSpecCropSize(List<GcPoint> q, int maxW, double inset) {
  final wq = (_dist(q[0], q[1]) + _dist(q[3], q[2])) / 2;
  final hq = (_dist(q[0], q[3]) + _dist(q[1], q[2])) / 2;
  final w = math.min(maxW, math.max(32, 4 * (kGcCropHeight * wq / math.max(hq, 1e-6) / 4 + 0.5).floor()));
  final s = math.min(4, math.max(1, (hq * (1 - 2 * inset) / kGcCropHeight + 0.5).floor()));
  return (w, s);
}

double _dist(GcPoint a, GcPoint b) => math.sqrt((b.x - a.x) * (b.x - a.x) + (b.y - a.y) * (b.y - a.y));

/// The seat band around the rule [p1] -> [p2] (TL, TR, BR, BL): the writing is on the left-hand normal's side
/// (or on [up]'s side when given).
List<GcPoint> gcSeatQuad(GcPoint p1, GcPoint p2, {GcPoint? up}) {
  final len = _dist(p1, p2);
  final l = math.max(len, 1e-6);
  final ux = (p2.x - p1.x) / l, uy = (p2.y - p1.y) / l;
  var nx = uy, ny = -ux;
  if (up != null && nx * up.x + ny * up.y < 0) {
    nx = -nx;
    ny = -ny;
  }
  final a = kGcSeatUp * len, b = kGcSeatDown * len;
  return [
    GcPoint(p1.x + nx * a, p1.y + ny * a),
    GcPoint(p2.x + nx * a, p2.y + ny * a),
    GcPoint(p2.x - nx * b, p2.y - ny * b),
    GcPoint(p1.x - nx * b, p1.y - ny * b),
  ];
}

/// Cuts the 48 x W crop of the photo inside [quad] (spec `crop_quad`).
GrayImage gcSpecCrop(GrayImage photo, List<GcPoint> quad, {int maxW = kGcCellMaxW, double inset = kGcCellInset}) {
  final (w, s) = gcSpecCropSize(quad, maxW, inset);
  const h = kGcCropHeight;
  final out = Uint8List(w * h);
  final pw = photo.width, ph = photo.height;
  if (pw < 2 || ph < 2) {
    out.fillRange(0, out.length, 255);
    return GrayImage(w, h, out);
  }
  // the unit square -> quad homography (Heckbert), X = (a u + b v + c) / (g u + h v + 1)
  final x0 = quad[0].x, y0 = quad[0].y, x1 = quad[1].x, y1 = quad[1].y, x2 = quad[2].x, y2 = quad[2].y, x3 = quad[3].x, y3 = quad[3].y;
  final sx = x0 - x1 + x2 - x3, sy = y0 - y1 + y2 - y3;
  final dx1 = x1 - x2, dx2 = x3 - x2, dy1 = y1 - y2, dy2 = y3 - y2;
  final det = dx1 * dy2 - dx2 * dy1;
  final g = det.abs() < 1e-12 ? 0.0 : (sx * dy2 - dx2 * sy) / det;
  final hh = det.abs() < 1e-12 ? 0.0 : (dx1 * sy - sx * dy1) / det;
  final a = x1 - x0 + g * x1, b = x3 - x0 + hh * x3, c = x0;
  final d = y1 - y0 + g * y1, e = y3 - y0 + hh * y3, f = y0;

  final k = 1 - 2 * inset;
  final data = photo.data;
  final mx = (pw - 1).toDouble(), my = (ph - 1).toDouble();
  final acc = Float64List(w);
  final area = (s * s).toDouble();
  for (var i = 0; i < h; i++) {
    acc.fillRange(0, w, 0);
    for (var bi = 0; bi < s; bi++) {
      final v = inset + k * (i * s + bi + 0.5) / (h * s);
      final nu0 = b * v + c, nv0 = e * v + f, dn0 = hh * v + 1;
      for (var j = 0; j < w; j++) {
        var sum = 0.0;
        for (var bj = 0; bj < s; bj++) {
          final u = inset + k * (j * s + bj + 0.5) / (w * s);
          final den = g * u + dn0;
          var x = (a * u + nu0) / den, y = (d * u + nv0) / den;
          if (x < 0) x = 0;
          if (y < 0) y = 0;
          if (x > mx) x = mx;
          if (y > my) y = my;
          var ix = x.toInt(), iy = y.toInt();
          if (ix > pw - 2) ix = pw - 2;
          if (iy > ph - 2) iy = ph - 2;
          final fx = x - ix, fy = y - iy;
          final p = iy * pw + ix;
          final va = data[p], vb = data[p + 1], vc = data[p + pw], vd = data[p + pw + 1];
          final top = va + (vb - va) * fx, bot = vc + (vd - vc) * fx;
          sum += top + (bot - top) * fy;
        }
        acc[j] += sum;
      }
    }
    for (var j = 0; j < w; j++) {
      final v = (acc[j] / area + 0.5).floor();
      out[i * w + j] = v < 0 ? 0 : (v > 255 ? 255 : v);
    }
  }
  return GrayImage(w, h, out);
}

/// The paper level (median) and the ink / border level (2nd percentile) of a crop's pixels.
(int, int) gcCropLevels(Uint8List pixels) {
  final hist = Int32List(256);
  for (final p in pixels) {
    hist[p]++;
  }
  int at(int rank) {
    var cum = 0;
    for (var v = 0; v < 256; v++) {
      cum += hist[v];
      if (cum > rank) return v;
    }
    return 255;
  }

  final n = pixels.length;
  return (at(n ~/ 2), at(n ~/ 50));
}

/// The model input [1, 1, 48, W] (row-major) of a crop: ink 1, paper 0 (spec `normalise`).
Float32List gcNormalise(GrayImage crop) {
  final px = crop.data;
  final n = crop.width * crop.height;
  final (m, lo) = gcCropLevels(px.length == n ? px : Uint8List.sublistView(px, 0, n));
  final s = math.max((m - lo).toDouble(), 32.0);
  final out = Float32List(n);
  for (var i = 0; i < n; i++) {
    final x = (m - px[i]) / s;
    out[i] = x < 0 ? 0 : (x > 1 ? 1 : x);
  }
  return out;
}
