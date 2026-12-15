// Grade Cam vision: find the printed cover's marks table in a photo (pure Dart, no OpenCV; ~10–20 ms on a PC).
//
// How: shrink to about 800 px, mark the pixels darker than their surroundings (so a shadow changes nothing), and
// label the connected dark shapes. The ruled table is ONE shape crossed by 16 horizontal lines; its four sides are
// fitted on the shape's outline by RANSAC (ink that leaves the table and the rotated corners are outliers). The
// square → photo homography of those corners is then checked and refined against the template: each of the 16 row
// lines and 4 column lines is searched for next to where the template puts it, and the homography is refitted on
// every point found. A page whose lines are not where this cover's are fails that check: that is how a different
// page, a text page or blank paper answers `no_table`.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'cover_template.dart';
import 'gray_image.dart';

export 'gray_image.dart';

/// Why no cover was registered. [code] is the stable string the screen maps to a hint.
enum GcRegFailure {
  noTable('no_table'),
  partial('partial'),
  tooSmall('too_small'),
  tooSkewed('too_skewed');

  const GcRegFailure(this.code);
  final String code;
}

/// The cover found in one image. Every coordinate is in pixels of the image given to [gcRegister].
class GcRegistration {
  GcRegistration({
    required this.tableToImage,
    required this.corners,
    required this.rowV,
    required this.rowY,
    required this.quality,
    required this.linesFound,
    required this.rmsPx,
    required this.rotationDeg,
    required this.seatP1,
    required this.seatP2,
    required this.seatRuleFound,
    required this.imageWidth,
    required this.imageHeight,
  });

  /// Table frame (unit square, see [GcCoverTemplate]) → image.
  final GcHomography tableToImage;

  /// The table's outer corners: top-left, top-right, bottom-right, bottom-left.
  final List<GcPoint> corners;

  /// The 16 row lines as detected, in table v (the template's value where a line was not seen).
  final List<double> rowV;

  /// The same lines as image y at the centre of the marks column.
  final List<double> rowY;

  /// 0..1: share of the expected line points that were found where the template puts them.
  final double quality;

  /// How many of the 16 row lines were seen.
  final int linesFound;

  /// RMS distance (pixels of the working image) between the found line points and the fitted table.
  final double rmsPx;
  final double rotationDeg;

  /// The lower slanted rule of the flap (where the seat number is written), start → end along the writing.
  final GcPoint seatP1, seatP2;

  /// False when no rule was seen there (the flap is folded away or hidden): the seat crop is then a guess.
  final bool seatRuleFound;
  final int imageWidth, imageHeight;

  double get tableWidthPx => (_dist(corners[0], corners[1]) + _dist(corners[3], corners[2])) / 2;
  double get tableHeightPx => (_dist(corners[0], corners[3]) + _dist(corners[1], corners[2])) / 2;

  /// The same registration for an image [s] times larger (found on a preview, used on the full photo).
  GcRegistration scaled(double s) => GcRegistration(
        tableToImage: tableToImage.scaled(s),
        corners: [for (final c in corners) GcPoint(c.x * s, c.y * s)],
        rowV: rowV,
        rowY: [for (final y in rowY) y * s],
        quality: quality,
        linesFound: linesFound,
        rmsPx: rmsPx,
        rotationDeg: rotationDeg,
        seatP1: GcPoint(seatP1.x * s, seatP1.y * s),
        seatP2: GcPoint(seatP2.x * s, seatP2.y * s),
        seatRuleFound: seatRuleFound,
        imageWidth: (imageWidth * s).round(),
        imageHeight: (imageHeight * s).round(),
      );
}

class GcRegisterResult {
  const GcRegisterResult.ok(GcRegistration this.registration) : failure = null;
  const GcRegisterResult.failed(GcRegFailure this.failure) : registration = null;
  final GcRegistration? registration;
  final GcRegFailure? failure;
  bool get ok => registration != null;
}

/// The cover in [image], or null (use [gcLocate] to know why).
GcRegistration? gcRegister(GrayImage image, {int workLong = 800}) => gcLocate(image, workLong: workLong).registration;

/// The cover in [image], or the reason there is none. [workLong] is the long side the search runs at.
GcRegisterResult gcLocate(GrayImage image, {int workLong = 800}) {
  final f = (image.longSide / workLong).round().clamp(1, 64);
  final g = image.boxDown(f);
  final w = g.width, h = g.height;
  if (w < 48 || h < 48) return const GcRegisterResult.failed(GcRegFailure.noTable);
  final mask = gcDarkMask(g);
  final shapes = _tableShapes(mask, w, h);

  // Two covers can lie in the frame (the next booklet beside this one): the one being graded is the larger and
  // the nearer to the middle of the picture.
  _Fit? best;
  var bestScore = 0.0;
  GcRegFailure? why;
  final diag = math.sqrt(w * w + h * h);
  for (final s in shapes.candidates) {
    final quad = _outlineQuad(s);
    if (quad == null) continue;
    final fit = _refine(g, quad);
    if (fit == null) continue;
    if (fit.heightPx < _minTablePx) {
      why ??= GcRegFailure.tooSmall;
      continue;
    }
    if (!fit.accepted) continue;
    final c = fit.h.map(0.5, 0.5);
    final off = math.sqrt((c.x - w / 2) * (c.x - w / 2) + (c.y - h / 2) * (c.y - h / 2)) / diag;
    final score = fit.quality + 0.5 * fit.heightPx / h - 0.4 * off;
    if (best == null || score > bestScore) {
      best = fit;
      bestScore = score;
    }
  }
  if (best == null) {
    if (shapes.cutByEdge) return const GcRegisterResult.failed(GcRegFailure.partial);
    return GcRegisterResult.failed(why ?? (shapes.small ? GcRegFailure.tooSmall : GcRegFailure.noTable));
  }
  final c = [for (final p in const [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]) best.h.map(p.$1, p.$2)];
  for (final p in c) {
    if (p.x < 0 || p.y < 0 || p.x > w - 1 || p.y > h - 1) return const GcRegisterResult.failed(GcRegFailure.partial);
  }
  final rot = math.atan2(c[1].y - c[0].y, c[1].x - c[0].x) * 180 / math.pi;
  final top = _dist(c[0], c[1]), bottom = _dist(c[3], c[2]), left = _dist(c[0], c[3]), right = _dist(c[1], c[2]);
  final persp = math.max(math.max(top / bottom, bottom / top), math.max(left / right, right / left));
  final aspect = (left + right) / (top + bottom);
  if (rot.abs() > 22 || persp > 1.45 || aspect < GcCoverTemplate.aspect * 0.62) {
    return const GcRegisterResult.failed(GcRegFailure.tooSkewed);
  }
  final seat = _seatRule(mask, w, h, best.h);

  // working pixels → pixels of the image given: the centre of a block of f×f
  final off = (f - 1) / 2.0;
  GcPoint up(GcPoint p) => GcPoint(p.x * f + off, p.y * f + off);
  final m = best.h.m;
  final hi = GcHomography(Float64List.fromList([
    m[0] * f + off * m[6], m[1] * f + off * m[7], m[2] * f + off * m[8], //
    m[3] * f + off * m[6], m[4] * f + off * m[7], m[5] * f + off * m[8], //
    m[6], m[7], m[8],
  ]));
  const t = GcCoverTemplate.instance;
  final uc = (t.colLines[1] + t.colLines[2]) / 2;
  return GcRegisterResult.ok(GcRegistration(
    tableToImage: hi,
    corners: [for (final p in c) up(p)],
    rowV: best.rowV,
    rowY: [for (final v in best.rowV) hi.map(uc, v).y],
    quality: best.quality,
    linesFound: best.linesFound,
    rmsPx: best.rms,
    rotationDeg: rot,
    seatP1: up(seat.$1),
    seatP2: up(seat.$2),
    seatRuleFound: seat.$3,
    imageWidth: image.width,
    imageHeight: image.height,
  ));
}

const _minTablePx = 96.0;

double _dist(GcPoint a, GcPoint b) => math.sqrt((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y));

/// 1 where a pixel is clearly darker than the mean of its neighbourhood (ruled lines, ink, text; not a shadow).
Uint8List gcDarkMask(GrayImage g) {
  final w = g.width, h = g.height, src = g.data;
  final iw = w + 1;
  final integ = Int32List(iw * (h + 1));
  for (var y = 0; y < h; y++) {
    var rs = 0;
    var p = y * w;
    var o = (y + 1) * iw + 1;
    for (var x = 0; x < w; x++, o++) {
      rs += src[p++];
      integ[o] = integ[o - iw] + rs;
    }
  }
  final r = math.max(5, g.longSide ~/ 64);
  final mask = Uint8List(w * h);
  if (w <= 2 * r + 2 || h <= 2 * r + 2) return mask;
  final side = 2 * r + 1;
  for (var y = 0; y < h; y++) {
    final y0 = y - r < 0 ? 0 : y - r, y1 = y + r + 1 > h ? h : y + r + 1;
    final a = y0 * iw, b = y1 * iw;
    final rows = y1 - y0;
    var p = y * w;
    // pixel < 0.87 * mean - 3, in whole numbers; near the left and right edges the window is clipped
    for (var x = 0; x < w; x++) {
      if (x == r) x = w - r;
      final x0 = x - r < 0 ? 0 : x - r, x1 = x + r + 1 > w ? w : x + r + 1;
      final sum = integ[b + x1] - integ[b + x0] - integ[a + x1] + integ[a + x0];
      final cnt = rows * (x1 - x0);
      if (src[p + x] * cnt * 128 < sum * 111 - 384 * cnt) mask[p + x] = 1;
    }
    // the inside of the row: the window never leaves the image, its size is constant
    final cnt = rows * side;
    final k = cnt * 128, c = 384 * cnt;
    var ia = a, ib = b;
    p += r;
    for (var x = r; x < w - r; x++, p++, ia++, ib++) {
      final sum = integ[ib + side] - integ[ib] - integ[ia + side] + integ[ia];
      if (src[p] * k < sum * 111 - c) mask[p] = 1;
    }
  }
  return mask;
}

// ------------------------------------------------------------------------------------------------ shapes
class _Shape {
  _Shape(this.x0, this.y0, this.x1, this.y1);
  final int x0, y0, x1, y1;
  int crossings = 0;
  late final Int32List left = Int32List(y1 - y0 + 1)..fillRange(0, y1 - y0 + 1, 1 << 30);
  late final Int32List right = Int32List(y1 - y0 + 1)..fillRange(0, y1 - y0 + 1, -1);
  late final Int32List top = Int32List(x1 - x0 + 1)..fillRange(0, x1 - x0 + 1, 1 << 30);
  late final Int32List bottom = Int32List(x1 - x0 + 1)..fillRange(0, x1 - x0 + 1, -1);
  late final List<Uint8List> hit = [for (var i = 0; i < 3; i++) Uint8List(y1 - y0 + 1)];
  int get w => x1 - x0 + 1;
  int get h => y1 - y0 + 1;
}

class _Shapes {
  final candidates = <_Shape>[];
  bool cutByEdge = false, small = false;
}

/// Connected dark shapes (8-neighbour, on runs) that look like a ruled table: large, mostly empty, crossed by many
/// horizontal lines.
_Shapes _tableShapes(Uint8List mask, int w, int h) {
  var cap = 1 << 14;
  var rx0 = Int32List(cap), rx1 = Int32List(cap), ry = Int32List(cap), parent = Int32List(cap);
  var n = 0;
  int find(int i) {
    while (parent[i] != i) {
      parent[i] = parent[parent[i]];
      i = parent[i];
    }
    return i;
  }

  var prevStart = 0, prevEnd = 0;
  for (var y = 0; y < h; y++) {
    final rowStart = n;
    final base = y * w;
    var x = 0;
    var pi = prevStart;
    while (x < w) {
      if (mask[base + x] == 0) {
        x++;
        continue;
      }
      final s = x;
      while (x < w && mask[base + x] != 0) {
        x++;
      }
      if (n == cap) {
        cap *= 2;
        rx0 = Int32List(cap)..setRange(0, n, rx0);
        rx1 = Int32List(cap)..setRange(0, n, rx1);
        ry = Int32List(cap)..setRange(0, n, ry);
        parent = Int32List(cap)..setRange(0, n, parent);
      }
      final e = x - 1;
      rx0[n] = s;
      rx1[n] = e;
      ry[n] = y;
      parent[n] = n;
      while (pi < prevEnd && rx1[pi] < s - 1) {
        pi++;
      }
      for (var q = pi; q < prevEnd && rx0[q] <= e + 1; q++) {
        final a = find(q), b = find(n);
        if (a != b) parent[b] = a;
      }
      n++;
    }
    prevStart = rowStart;
    prevEnd = n;
  }

  final bx0 = Int32List(n)..fillRange(0, n, 1 << 30), by0 = Int32List(n)..fillRange(0, n, 1 << 30);
  final bx1 = Int32List(n), by1 = Int32List(n), cnt = Int32List(n), root = Int32List(n);
  for (var i = 0; i < n; i++) {
    final r = find(i);
    root[i] = r;
    if (rx0[i] < bx0[r]) bx0[r] = rx0[i];
    if (rx1[i] > bx1[r]) bx1[r] = rx1[i];
    if (ry[i] < by0[r]) by0[r] = ry[i];
    by1[r] = ry[i];
    cnt[r] += rx1[i] - rx0[i] + 1;
  }
  final slot = <int, _Shape>{};
  for (var r = 0; r < n; r++) {
    if (root[r] != r) continue;
    final bw = bx1[r] - bx0[r] + 1, bh = by1[r] - by0[r] + 1;
    if (bh < 36 || bw < 20 || cnt[r] * 10 > bw * bh * 4) continue;
    slot[r] = _Shape(bx0[r], by0[r], bx1[r], by1[r]);
  }
  if (slot.isEmpty) return _Shapes();
  final scan = <int, List<int>>{
    for (final e in slot.entries) e.key: [e.value.x0 + e.value.w ~/ 2, e.value.x0 + e.value.w ~/ 3, e.value.x0 + 2 * e.value.w ~/ 3],
  };
  for (var i = 0; i < n; i++) {
    final s = slot[root[i]];
    if (s == null) continue;
    final a = rx0[i], b = rx1[i], y = ry[i] - s.y0;
    if (a < s.left[y]) s.left[y] = a;
    if (b > s.right[y]) s.right[y] = b;
    final yy = ry[i];
    for (var x = a - s.x0; x <= b - s.x0; x++) {
      if (yy < s.top[x]) s.top[x] = yy;
      if (yy > s.bottom[x]) s.bottom[x] = yy;
    }
    final sc = scan[root[i]]!;
    for (var k = 0; k < 3; k++) {
      if (a <= sc[k] && sc[k] <= b) s.hit[k][y] = 1;
    }
  }
  final out = _Shapes();
  for (final s in slot.values) {
    var bestCross = 0;
    for (final col in s.hit) {
      var c = 0;
      for (var y = 0; y < col.length; y++) {
        if (col[y] == 1 && (y == 0 || col[y - 1] == 0)) c++;
      }
      if (c > bestCross) bestCross = c;
    }
    s.crossings = bestCross;
    final touches = s.x0 <= 1 || s.y0 <= 1 || s.x1 >= w - 2 || s.y1 >= h - 2;
    if (bestCross >= 5 && bestCross <= 40 && touches) out.cutByEdge = true;
    if (bestCross < 9 || bestCross > 40) continue;
    if (s.h < 80 || s.w < 40) {
      out.small = true;
      continue;
    }
    out.candidates.add(s);
  }
  out.candidates.sort((a, b) => (b.crossings - 16).abs() != (a.crossings - 16).abs()
      ? (a.crossings - 16).abs().compareTo((b.crossings - 16).abs())
      : (b.w * b.h).compareTo(a.w * a.h));
  if (out.candidates.length > 6) out.candidates.removeRange(6, out.candidates.length);
  return out;
}

/// A line through outline points by RANSAC, as `q = a * p + b`; null when too few agree.
(double, double)? _ransacLine(List<double> ps, List<double> qs, int seed) {
  final n = ps.length;
  if (n < 12) return null;
  var rnd = seed;
  int next(int m) {
    rnd = (rnd * 1103515245 + 12345) & 0x7fffffff;
    return (rnd >> 8) % m;
  }

  var bestIn = 0;
  var ba = 0.0, bb = 0.0;
  final minGap = (ps[n - 1] - ps[0]).abs() * 0.2;
  for (var it = 0; it < 60; it++) {
    final i = next(n), j = next(n);
    final dp = ps[j] - ps[i];
    if (dp.abs() < minGap) continue;
    final a = (qs[j] - qs[i]) / dp;
    if (a.abs() > 0.75) continue;
    final b = qs[i] - a * ps[i];
    var c = 0;
    for (var k = 0; k < n; k++) {
      final d = qs[k] - a * ps[k] - b;
      if (d < 1.6 && d > -1.6) c++;
    }
    if (c > bestIn) {
      bestIn = c;
      ba = a;
      bb = b;
    }
  }
  if (bestIn < 10 || bestIn < n * 0.3) return null;
  for (var round = 0; round < 2; round++) {
    var sp = 0.0, sq = 0.0, spp = 0.0, spq = 0.0;
    var c = 0;
    for (var k = 0; k < n; k++) {
      final d = qs[k] - ba * ps[k] - bb;
      if (d > 1.6 || d < -1.6) continue;
      sp += ps[k];
      sq += qs[k];
      spp += ps[k] * ps[k];
      spq += ps[k] * qs[k];
      c++;
    }
    final den = c * spp - sp * sp;
    if (c < 8 || den.abs() < 1e-9) break;
    ba = (c * spq - sp * sq) / den;
    bb = (sq - ba * sp) / c;
  }
  return (ba, bb);
}

/// The four corners (TL, TR, BR, BL) of a shape from lines fitted to its outline.
List<GcPoint>? _outlineQuad(_Shape s) {
  final ys = <double>[], ls = <double>[], rs = <double>[];
  for (var y = 0; y < s.h; y++) {
    if (s.right[y] < 0) continue;
    ys.add((s.y0 + y).toDouble());
    ls.add(s.left[y].toDouble());
    rs.add(s.right[y].toDouble());
  }
  final xs = <double>[], ts = <double>[], bs = <double>[];
  for (var x = 0; x < s.w; x++) {
    if (s.bottom[x] < 0) continue;
    xs.add((s.x0 + x).toDouble());
    ts.add(s.top[x].toDouble());
    bs.add(s.bottom[x].toDouble());
  }
  final l = _ransacLine(ys, ls, 11), r = _ransacLine(ys, rs, 23);
  final t = _ransacLine(xs, ts, 37), b = _ransacLine(xs, bs, 51);
  if (l == null || r == null || t == null || b == null) return null;
  // side: x = a*y + b ; cap: y = c*x + d  →  y = (c*b + d) / (1 - c*a)
  GcPoint meet((double, double) side, (double, double) cap) {
    final y = (cap.$1 * side.$2 + cap.$2) / (1 - cap.$1 * side.$1);
    return GcPoint(side.$1 * y + side.$2, y);
  }

  final q = [meet(l, t), meet(r, t), meet(r, b), meet(l, b)];
  final wTop = _dist(q[0], q[1]), wBot = _dist(q[3], q[2]), hL = _dist(q[0], q[3]), hR = _dist(q[1], q[2]);
  if (wTop < 24 || wBot < 24 || hL < 40 || hR < 40) return null;
  final asp = (hL + hR) / (wTop + wBot);
  if (asp < 1.0 || asp > 3.2) return null;
  if (wTop / wBot > 1.8 || wBot / wTop > 1.8 || hL / hR > 1.8 || hR / hL > 1.8) return null;
  return q;
}

// ------------------------------------------------------------------------------------------------ template fit
class _Fit {
  _Fit(this.h, this.rowV, this.quality, this.linesFound, this.rms, this.heightPx, this.accepted);
  final GcHomography h;
  final List<double> rowV;
  final double quality, rms, heightPx;
  final int linesFound;
  final bool accepted;
}

/// The grey level at a table point, averaged over three points one pixel apart along (du, dv).
double _tap(GrayImage g, GcHomography h, double u, double v, double du, double dv) {
  final m = h.m;
  var s = 0.0;
  for (var k = -1; k <= 1; k++) {
    final uu = u + du * k, vv = v + dv * k;
    final ww = m[6] * uu + m[7] * vv + m[8];
    s += g.sample((m[0] * uu + m[1] * vv + m[2]) / ww, (m[3] * uu + m[4] * vv + m[5]) / ww);
  }
  return s / 3;
}

final Float64List _profile = Float64List(256), _sorted = Float64List(256);

/// Looks for a dark line across the path `(u, v) + t * (su, sv)`, `t` in ±[half] (table units), stepping [step].
/// Returns (offset t of the line's centre, its contrast); contrast 0 when nothing is there.
(double, double) _findLine(GrayImage g, GcHomography h, double u, double v, bool alongV, double half, double step, double px) {
  var c = (half / step).round();
  if (c > 120) c = 120;
  final n = 2 * c + 1;
  for (var k = 0; k < n; k++) {
    final t = (k - c) * step;
    _profile[k] = alongV ? _tap(g, h, u, v + t, px, 0) : _tap(g, h, u + t, v, 0, px);
    _sorted[k] = _profile[k];
  }
  final view = Float64List.sublistView(_sorted, 0, n)..sort();
  final bg = view[(n * 0.6).floor()];
  var bestK = -1;
  var bestScore = 0.0;
  for (var k = 1; k < n - 1; k++) {
    final d = bg - _profile[k];
    if (d <= 0 || _profile[k] > _profile[k - 1] || _profile[k] > _profile[k + 1]) continue;
    final sc = d * (1 - 0.5 * (k - c).abs() / c);
    if (sc > bestScore) {
      bestScore = sc;
      bestK = k;
    }
  }
  if (bestK < 0) return (0, 0);
  final depth = bg - _profile[bestK];
  var a = bestK, b = bestK;
  while (a > 0 && bg - _profile[a - 1] >= depth * 0.5) {
    a--;
  }
  while (b < n - 1 && bg - _profile[b + 1] >= depth * 0.5) {
    b++;
  }
  var sw = 0.0, sk = 0.0;
  for (var k = a; k <= b; k++) {
    final d = bg - _profile[k];
    sw += d;
    sk += d * k;
  }
  return ((sk / sw - c) * step, depth);
}

/// Refines a rough table quad against the template's lines and scores how well the cover's signature is there.
_Fit? _refine(GrayImage g, List<GcPoint> quad) {
  const t = GcCoverTemplate.instance;
  var h = GcHomography.fromQuad(quad);
  final rows = t.rowLines, cols = t.colLines;
  // where the lines are looked at: the corrector's and the marks column for row lines (the question column is full
  // of print), the middle of every row for column lines
  final us = <double>[
    for (final k in const [0.14, 0.38, 0.62, 0.86]) cols[0] + (cols[1] - cols[0]) * k,
    for (final k in const [0.14, 0.38, 0.62, 0.86]) cols[1] + (cols[2] - cols[1]) * k,
  ];
  final vs = <double>[for (var i = 0; i + 1 < rows.length; i++) (rows[i] + rows[i + 1]) / 2];
  final nH = rows.length * us.length, nV = cols.length * vs.length, n = nH + nV;
  final src = List<double>.filled(2 * n, 0), dst = List<double>.filled(2 * n, 0);
  final contrast = Float64List(n), found = Float64List(n);
  final use = List<bool>.filled(n, false);
  var hPx = 0.0, wPx = 0.0, rms = 0.0, cmin = 0.0, cminV = 0.0;

  for (var round = 0; round < 3; round++) {
    final c0 = h.map(0, 0), c1 = h.map(1, 0), c2 = h.map(1, 1), c3 = h.map(0, 1);
    wPx = (_dist(c0, c1) + _dist(c3, c2)) / 2;
    hPx = (_dist(c0, c3) + _dist(c1, c2)) / 2;
    if (wPx < 20 || hPx < 40 || wPx > 4 * g.width || hPx > 4 * g.height) return null;
    if (hPx < _minTablePx) return _Fit(h, rows, 0, 0, 0, hPx, false);
    final halfV = (round == 0 ? 0.021 : 0.013), halfU = (round == 0 ? 0.036 : 0.022);
    final stepV = 0.5 / hPx, stepU = 0.5 / wPx;
    var i = 0;
    for (var r = 0; r < rows.length; r++) {
      for (final u in us) {
        final (off, c) = _findLine(g, h, u, rows[r], true, halfV, stepV, 1 / wPx);
        final p = h.map(u, rows[r] + off);
        src[2 * i] = u;
        src[2 * i + 1] = rows[r];
        dst[2 * i] = p.x;
        dst[2 * i + 1] = p.y;
        found[i] = rows[r] + off;
        contrast[i++] = c;
      }
    }
    for (var cI = 0; cI < cols.length; cI++) {
      for (final v in vs) {
        final (off, c) = _findLine(g, h, cols[cI], v, false, halfU, stepU, 1 / hPx);
        final p = h.map(cols[cI] + off, v);
        src[2 * i] = cols[cI];
        src[2 * i + 1] = v;
        dst[2 * i] = p.x;
        dst[2 * i + 1] = p.y;
        found[i] = cols[cI] + off;
        contrast[i++] = c;
      }
    }
    // "a line is there" is judged against the lines of the same direction: motion blur along one axis leaves the
    // lines across it much fainter than the others
    final sortedH = Float64List.sublistView(Float64List.fromList(contrast), 0, nH)..sort();
    final sortedV = Float64List.sublistView(Float64List.fromList(contrast), nH, n)..sort();
    cmin = math.max(7.0, sortedH[(nH * 0.7).floor()] * 0.3);
    cminV = math.max(7.0, sortedV[(nV * 0.7).floor()] * 0.3);
    var k = 0;
    for (var j = 0; j < n; j++) {
      use[j] = contrast[j] >= (j < nH ? cmin : cminV);
      if (use[j]) k++;
    }
    if (k < n * 0.35) return _Fit(h, rows, k / n, 0, 9, hPx, false);
    // fit, drop the points that disagree (ink beside a line, print), fit again
    var hh = GcHomography.fit(src, dst, use);
    if (hh == null) return null;
    for (var pass = 0; pass < 2; pass++) {
      final tol = pass == 0 ? 2.0 : 1.3;
      var kept = 0;
      for (var j = 0; j < n; j++) {
        if (contrast[j] < (j < nH ? cmin : cminV)) continue;
        final p = hh!.map(src[2 * j], src[2 * j + 1]);
        final dx = p.x - dst[2 * j], dy = p.y - dst[2 * j + 1];
        use[j] = dx * dx + dy * dy <= tol * tol;
        if (use[j]) kept++;
      }
      if (kept < n * 0.3) return _Fit(h, rows, kept / n, 0, 9, hPx, false);
      hh = GcHomography.fit(src, dst, use);
      if (hh == null) return null;
    }
    var se = 0.0, kept = 0;
    for (var j = 0; j < n; j++) {
      if (!use[j]) continue;
      final p = hh!.map(src[2 * j], src[2 * j + 1]);
      se += (p.x - dst[2 * j]) * (p.x - dst[2 * j]) + (p.y - dst[2 * j + 1]) * (p.y - dst[2 * j + 1]);
      kept++;
    }
    rms = math.sqrt(se / kept);
    h = hh!;
  }

  // the signature: each line seen where the template puts it
  var linesFound = 0, hits = 0, colsFound = 0;
  final rowV = List<double>.of(rows);
  for (var r = 0; r < rows.length; r++) {
    var c = 0;
    var sum = 0.0;
    for (var k = 0; k < us.length; k++) {
      final j = r * us.length + k;
      if (use[j]) {
        c++;
        sum += found[j];
      }
    }
    hits += c;
    if (c >= us.length ~/ 2) {
      linesFound++;
      rowV[r] = sum / c;
    }
  }
  for (var cI = 0; cI < cols.length; cI++) {
    var c = 0;
    for (var k = 0; k < vs.length; k++) {
      if (use[nH + cI * vs.length + k]) c++;
    }
    hits += c;
    if (c >= vs.length * 0.4) colsFound++;
  }
  // a line this cover does not have, right across the corrector's column in the middle of a row: another table
  var extra = 0;
  for (var r = 1; r + 1 < rows.length; r++) {
    final rh = rows[r + 1] - rows[r];
    var dark = 0;
    for (var k = 0; k < 4; k++) {
      final u = us[k];
      final mid = _tap(g, h, u, rows[r] + rh * 0.5, 1 / wPx, 0);
      final a = _tap(g, h, u, rows[r] + rh * 0.3, 1 / wPx, 0), b = _tap(g, h, u, rows[r] + rh * 0.7, 1 / wPx, 0);
      if (math.max(a, b) - mid > math.max(cmin, 10)) dark++;
    }
    if (dark >= 3) extra++;
  }
  final quality = (hits / n) * (1 - extra / rows.length) / (1 + rms * rms / 4);
  final ok = linesFound >= rows.length - 3 && colsFound >= cols.length - 1 && extra <= 2 && rms <= 1.25 && hits >= n * 0.55;
  // the detected row places come back in the frame of the final fit
  return _Fit(h, rowV, quality.clamp(0.0, 1.0), linesFound, rms, hPx, ok);
}

// ------------------------------------------------------------------------------------------------ seat rule
/// The lower slanted rule of the flap near where the table says it is (the flap is folded by hand: it shifts and
/// turns a little). Returns the rule's two ends in working pixels and whether a rule was really seen.
(GcPoint, GcPoint, bool) _seatRule(Uint8List mask, int w, int h, GcHomography hm) {
  const t = GcCoverTemplate.instance;
  final a = hm.map(t.seatP1.x, t.seatP1.y), b = hm.map(t.seatP2.x, t.seatP2.y);
  final len = _dist(a, b);
  if (len < 16) return (a, b, false);
  final mx = (a.x + b.x) / 2, my = (a.y + b.y) / 2;
  final ang0 = math.atan2(b.y - a.y, b.x - a.x);
  final reach = (len * t.seatSearch).ceil();
  final steps = len.floor();
  // for every offset across the rule (positive = below it), the best share of a straight line that is dark
  final raw = Float64List(2 * reach + 1), angle = Float64List(2 * reach + 1);
  var top = 0.0;
  for (var ai = -6; ai <= 6; ai++) {
    final ang = ang0 + ai * 0.5 * math.pi / 180;
    final ux = math.cos(ang), uy = math.sin(ang);
    for (var d = -reach; d <= reach; d++) {
      final cx = mx - uy * d, cy = my + ux * d;
      var c = 0;
      for (var s = 0; s <= steps; s++) {
        final tt = s - steps / 2;
        final x = (cx + ux * tt).round(), y = (cy + uy * tt).round();
        if (x < 0 || y < 1 || x >= w || y >= h - 1) continue;
        final p = y * w + x;
        c += mask[p] | mask[p - w] | mask[p + w];
      }
      final r = c / (steps + 1);
      if (r > raw[d + reach]) {
        raw[d + reach] = r;
        angle[d + reach] = ang;
      }
      if (r > top) top = r;
    }
  }
  if (top < 0.55) return (a, b, false);
  // two rules run side by side (name above, seat number below): the seat rule is the LOWEST strong line
  final thr = math.max(0.5, top * 0.6);
  var hi = 2 * reach;
  while (raw[hi] < thr) {
    hi--;
  }
  // climb to the crest of that line (the digits standing on the rule must not pull the place up)
  while (hi > 0 && raw[hi - 1] > raw[hi]) {
    hi--;
  }
  final bestAng = angle[hi];
  var sw = 0.0, sd = 0.0;
  for (var k = math.max(0, hi - 1); k <= math.min(2 * reach, hi + 1); k++) {
    sw += raw[k];
    sd += raw[k] * (k - reach);
  }
  final bestD = sd / sw;
  final ux = math.cos(bestAng), uy = math.sin(bestAng);
  final cx = mx - uy * bestD, cy = my + ux * bestD;
  return (GcPoint(cx - ux * len / 2, cy - uy * len / 2), GcPoint(cx + ux * len / 2, cy + uy * len / 2), true);
}

/// The rough table corners of every table-like shape (TL, TR, BR, BL), before the template check. For the tool
/// that measures the template and for tests.
List<List<GcPoint>> gcTableQuads(GrayImage g) {
  final shapes = _tableShapes(gcDarkMask(g), g.width, g.height);
  return [
    for (final s in shapes.candidates) ?_outlineQuad(s),
  ];
}
