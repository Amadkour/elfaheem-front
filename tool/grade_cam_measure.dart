// Measures the numbers of lib/features/exams/grade_cam/vision/cover_template.dart on a blank cover:
//   dart run tool/grade_cam_measure.dart <blank_cover.jpg> [debug.png]
// It finds the table's border (centre lines), then reads every ruled line, the big total box and the seat rule in
// the table's frame and prints them. Copy the printed values into the template when the printed cover changes.
// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_education_app/features/exams/grade_cam/vision/cover_register.dart';
import 'package:image/image.dart' as img;

late GrayImage g;

double tap(GcHomography h, double u, double v) {
  final p = h.map(u, v);
  return g.sample(p.x, p.y);
}

/// Centres of the dark lines met while walking from (u0,v0) to (u1,v1), as the walk's parameter 0..1.
List<double> dips(GcHomography h, double u0, double v0, double u1, double v1, {double minDepth = 45}) {
  final a = h.map(u0, v0), b = h.map(u1, v1);
  final n = (math.sqrt(math.pow(a.x - b.x, 2) + math.pow(a.y - b.y, 2)) * 4).round();
  final p = [for (var i = 0; i <= n; i++) tap(h, u0 + (u1 - u0) * i / n, v0 + (v1 - v0) * i / n)];
  final sorted = [...p]..sort();
  final bg = sorted[(n * 0.8).floor()];
  final out = <double>[];
  var i = 0;
  while (i <= n) {
    if (bg - p[i] < minDepth) {
      i++;
      continue;
    }
    var sw = 0.0, sk = 0.0;
    while (i <= n && bg - p[i] >= minDepth * 0.5) {
      sw += bg - p[i];
      sk += (bg - p[i]) * i;
      i++;
    }
    out.add(sk / sw / n);
  }
  return out;
}

double nearest(List<double> xs, double x) => xs.isEmpty ? double.nan : xs.reduce((a, b) => (a - x).abs() < (b - x).abs() ? a : b);

double median(List<double> xs) {
  final s = [...xs.where((x) => !x.isNaN)]..sort();
  return s[s.length ~/ 2];
}

void main(List<String> args) {
  final im = img.decodeImage(File(args[0]).readAsBytesSync())!;
  g = GrayImage.fromImage(im);
  final quads = gcTableQuads(g);
  if (quads.isEmpty) {
    print('no table found');
    exit(1);
  }
  var q = quads.first;
  print('rough corners: $q');
  var h = GcHomography.fromQuad(q);
  // the border's centre lines: walk across each side at many places, fit, intersect; repeat
  for (var round = 0; round < 4; round++) {
    final pts = <List<GcPoint>>[[], [], [], []]; // left, right, top, bottom
    for (var i = 1; i < 30; i++) {
      final s = i / 30;
      const e = 0.03;
      var d = dips(h, -e, s, e, s);
      if (d.isNotEmpty) pts[0].add(h.map(-e + 2 * e * nearest(d, 0.5), s));
      d = dips(h, 1 - e, s, 1 + e, s);
      if (d.isNotEmpty) pts[1].add(h.map(1 - e + 2 * e * nearest(d, 0.5), s));
      const ev = 0.015;
      d = dips(h, s, -ev, s, ev);
      if (d.isNotEmpty) pts[2].add(h.map(s, -ev + 2 * ev * nearest(d, 0.5)));
      d = dips(h, s, 1 - ev, s, 1 + ev);
      if (d.isNotEmpty) pts[3].add(h.map(s, 1 - ev + 2 * ev * nearest(d, 0.5)));
    }
    // total least squares line through points: returns (point, direction)
    (GcPoint, GcPoint) line(List<GcPoint> ps) {
      var mx = 0.0, my = 0.0;
      for (final p in ps) {
        mx += p.x;
        my += p.y;
      }
      mx /= ps.length;
      my /= ps.length;
      var sxx = 0.0, sxy = 0.0, syy = 0.0;
      for (final p in ps) {
        sxx += (p.x - mx) * (p.x - mx);
        sxy += (p.x - mx) * (p.y - my);
        syy += (p.y - my) * (p.y - my);
      }
      final th = 0.5 * math.atan2(2 * sxy, sxx - syy);
      return (GcPoint(mx, my), GcPoint(math.cos(th), math.sin(th)));
    }

    GcPoint meet((GcPoint, GcPoint) a, (GcPoint, GcPoint) b) {
      final den = a.$2.x * b.$2.y - a.$2.y * b.$2.x;
      final t = ((b.$1.x - a.$1.x) * b.$2.y - (b.$1.y - a.$1.y) * b.$2.x) / den;
      return GcPoint(a.$1.x + a.$2.x * t, a.$1.y + a.$2.y * t);
    }

    final l = line(pts[0]), r = line(pts[1]), t = line(pts[2]), b = line(pts[3]);
    q = [meet(l, t), meet(r, t), meet(r, b), meet(l, b)];
    h = GcHomography.fromQuad(q);
  }
  print('border corners (centre lines): $q');
  final wPx = (q[1].x - q[0].x + q[2].x - q[3].x) / 2, hPx = (q[3].y - q[0].y + q[2].y - q[1].y) / 2;
  print('aspect h/w = ${(hPx / wPx).toStringAsFixed(4)}  (w $wPx, h $hPx)');

  // row lines: walk down the corrector's and the marks column
  final rowSets = <List<double>>[];
  for (final u in [0.05, 0.1, 0.17, 0.24, 0.3, 0.4, 0.45, 0.5, 0.55, 0.6]) {
    rowSets.add([for (final d in dips(h, u, -0.02, u, 1.02)) -0.02 + 1.04 * d]);
  }
  print('lines per walk: ${rowSets.map((e) => e.length).toList()}');
  final ref = rowSets.firstWhere((e) => e.length == 16);
  final rows = [for (final v in ref) median([for (final s in rowSets) if ((nearest(s, v) - v).abs() < 0.01) nearest(s, v)])];
  print('rowLines: ${rows.map((e) => e.toStringAsFixed(4)).join(', ')}');
  // column lines: walk across the middle of each row
  final colSets = <List<double>>[];
  for (var i = 0; i + 1 < rows.length; i++) {
    for (final k in [0.3, 0.5, 0.7]) {
      final v = rows[i] + (rows[i + 1] - rows[i]) * k;
      colSets.add([for (final d in dips(h, -0.03, v, 1.03, v)) -0.03 + 1.06 * d]);
    }
  }
  final cols = [for (final u in [0.0, 0.345, 0.673, 1.0]) median([for (final s in colSets) if ((nearest(s, u) - u).abs() < 0.03) nearest(s, u)])];
  print('colLines: ${cols.map((e) => e.toStringAsFixed(4)).join(', ')}');

  // the big total box: walk across each side from the backend's page fractions
  final inv = h.inverse();
  GcPoint toTable(double fx, double fy) => inv.map(fx * im.width, fy * im.height);
  final b0 = toTable(0.5215, 0.5690), b1 = toTable(0.5215 + 0.2086, 0.5690 + 0.1156);
  print('box guess: $b0 .. $b1');
  final bu0 = <double>[], bu1 = <double>[], bv0 = <double>[], bv1 = <double>[];
  for (var i = 2; i < 9; i++) {
    final s = i / 10;
    final v = b0.y + (b1.y - b0.y) * s, u = b0.x + (b1.x - b0.x) * s;
    const e = 0.06;
    var d = dips(h, b0.x - e, v, b0.x + e, v);
    if (d.isNotEmpty) bu0.add(b0.x - e + 2 * e * nearest(d, 0.5));
    d = dips(h, b1.x - e, v, b1.x + e, v);
    if (d.isNotEmpty) bu1.add(b1.x - e + 2 * e * nearest(d, 0.5));
    d = dips(h, u, b0.y - e / 2, u, b0.y + e / 2);
    if (d.isNotEmpty) bv0.add(b0.y - e / 2 + e * nearest(d, 0.5));
    d = dips(h, u, b1.y - e / 2, u, b1.y + e / 2);
    if (d.isNotEmpty) bv1.add(b1.y - e / 2 + e * nearest(d, 0.5));
  }
  String f4(double x) => x.toStringAsFixed(4);
  print('totalBox u0 ${bu0.map(f4).toList()}\n         u1 ${bu1.map(f4).toList()}\n         v0 ${bv0.map(f4).toList()}\n         v1 ${bv1.map(f4).toList()}');
  print('totalBox: ${f4(median(bu0))}, ${f4(median(bv0))}, ${f4(median(bu1))}, ${f4(median(bv1))}');

  // the seat rule: walk across the backend's strip line at many places; the rule ends where the walks stop meeting it
  final p1 = GcPoint(0.23541 * im.width, 0.30712 * im.height), p2 = GcPoint(0.48011 * im.width, 0.13694 * im.height);
  final len = math.sqrt(math.pow(p2.x - p1.x, 2) + math.pow(p2.y - p1.y, 2));
  final ux = (p2.x - p1.x) / len, uy = (p2.y - p1.y) / len;
  final ident = GcHomography.fromQuad(const [GcPoint(0, 0), GcPoint(1, 0), GcPoint(1, 1), GcPoint(0, 1)]);
  final onRule = <(double, GcPoint)>[];
  for (var i = -10; i <= 110; i += 2) {
    final cx = p1.x + ux * len * i / 100, cy = p1.y + uy * len * i / 100;
    const reach = 25.0;
    final d = dips(ident, cx - uy * reach, cy + ux * reach, cx + uy * reach, cy - ux * reach, minDepth: 60);
    // walking from below-right of the rule to above-left: the FIRST line met is the lower rule
    if (d.isEmpty) continue;
    final t = d.first;
    final p = GcPoint(cx - uy * reach + 2 * uy * reach * t, cy + ux * reach - 2 * ux * reach * t);
    onRule.add((i / 100, p));
    final tp = inv.map(p.x, p.y);
    print('  seat walk ${i.toString().padLeft(4)}%: off ${(reach - 2 * reach * t).toStringAsFixed(1)} px, lines ${d.length}, page $p table (${f4(tp.x)}, ${f4(tp.y)})');
  }
  if (args.length > 1) {
    final out = g.toImage().convert(numChannels: 3);
    for (final v in rows) {
      final a = h.map(cols[1], v), b = h.map(cols[2], v);
      img.drawLine(out, x1: a.x.round(), y1: a.y.round(), x2: b.x.round(), y2: b.y.round(), color: img.ColorRgb8(255, 0, 0));
    }
    for (final (_, p) in onRule) {
      img.drawCircle(out, x: p.x.round(), y: p.y.round(), radius: 2, color: img.ColorRgb8(0, 0, 255));
    }
    File(args[1]).writeAsBytesSync(img.encodePng(out));
  }
}
