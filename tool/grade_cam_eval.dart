// Measures the Grade Cam vision front end on the synthetic photographed covers (truth JSON beside each photo):
//   dart run tool/grade_cam_eval.dart <dataset>/heldout [count=100] [debugDir]
// Prints registration success, corner error against the truth, where the crops land, and milliseconds a photo.
// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_education_app/features/exams/grade_cam/vision/cell_crops.dart';
import 'package:flutter_education_app/features/exams/grade_cam/vision/cover_register.dart';
import 'package:flutter_education_app/features/exams/grade_cam/vision/cover_template.dart';
import 'package:image/image.dart' as img;

// the dataset's cell boxes on the blank page (x, y, w, h as page fractions; bench/gradecam/make_dataset.py)
const _boxes = <String, List<double>>{
  'q1': [0.20421, 0.40437, 0.08501, 0.01875],
  'q2': [0.20421, 0.42938, 0.08501, 0.01812],
  'q3': [0.20421, 0.45375, 0.08501, 0.01812],
  'q4': [0.20421, 0.47813, 0.08501, 0.01812],
  'q5': [0.20421, 0.5025, 0.08501, 0.01875],
  'q6': [0.20421, 0.5275, 0.08501, 0.01812],
  'q7': [0.20421, 0.55188, 0.08501, 0.01812],
  'q8': [0.20421, 0.57625, 0.08501, 0.01812],
  'q9': [0.20421, 0.60062, 0.08501, 0.01812],
  'q10': [0.20421, 0.625, 0.08501, 0.01875],
  'written': [0.20421, 0.6495, 0.08501, 0.0290],
  'coursework': [0.20421, 0.68125, 0.08501, 0.01875],
  'practical': [0.20421, 0.70625, 0.08501, 0.01875],
  'totalTable': [0.20421, 0.73125, 0.08501, 0.0425],
  'totalBox': [0.5215, 0.5690, 0.2086, 0.1156],
};
// the table's corners on the blank page in its pixels (1141 x 1600), from tool/grade_cam_measure.dart
const _blankCorners = [GcPoint(114.3, 603.4), GcPoint(442.3, 606.1), GcPoint(443.5, 1242.4), GcPoint(118.7, 1244.4)];

bool _inside(List<GcPoint> q, double x, double y) {
  var sign = 0;
  for (var i = 0; i < 4; i++) {
    final a = q[i], b = q[(i + 1) % 4];
    final c = (b.x - a.x) * (y - a.y) - (b.y - a.y) * (x - a.x);
    if (c == 0) continue;
    final s = c > 0 ? 1 : -1;
    if (sign == 0) sign = s;
    if (s != sign) return false;
  }
  return true;
}

void main(List<String> args) {
  final dir = args[0];
  final count = args.length > 1 ? int.parse(args[1]) : 100;
  final debug = args.length > 2 ? args[2] : null;
  final files = Directory('$dir/truth').listSync().whereType<File>().map((f) => f.path).toList()..sort();
  var ok = 0, n = 0, cellsIn = 0, cells = 0, seatFound = 0, seatNear = 0;
  final fails = <String, int>{};
  final errs = <double>[], msReg = <double>[], msCrop = <double>[], seatErr = <double>[];
  final sw = Stopwatch();
  for (final path in files.take(count)) {
    final t = jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
    final im = img.decodeImage(File('$dir/${t['image']}').readAsBytesSync())!;
    final g = GrayImage.fromImage(im);
    n++;
    // warm the JIT on the first photo so the timings are steady
    if (n == 1) {
      for (var i = 0; i < 5; i++) {
        final r = gcRegister(g);
        if (r != null) gcCropCells(g, r);
      }
    }
    sw
      ..reset()
      ..start();
    final res = gcLocate(g);
    msReg.add(sw.elapsedMicroseconds / 1000);
    final reg = res.registration;
    if (reg == null) {
      fails[res.failure!.code] = (fails[res.failure!.code] ?? 0) + 1;
      print('${t['id']}: ${res.failure!.code}');
      continue;
    }
    sw
      ..reset()
      ..start();
    final crops = gcCropCells(g, reg);
    msCrop.add(sw.elapsedMicroseconds / 1000);

    // truth: the homography blank page → photo from the truth's cell boxes
    final src = <double>[], dst = <double>[];
    final fields = <String, Map<String, dynamic>>{
      for (final q in (t['questions'] as List)) 'q${q['n']}': q as Map<String, dynamic>,
      'written': t['written'], 'coursework': t['coursework'], 'practical': t['practical'], //
      'totalTable': t['total_table'], 'totalBox': t['total_box'],
    };
    for (final e in fields.entries) {
      final b = _boxes[e.key]!;
      final cell = (e.value['cell'] ?? e.value['quad']) as List;
      final px = [b[0], b[1], b[0] + b[2], b[1], b[0] + b[2], b[1] + b[3], b[0], b[1] + b[3]];
      for (var k = 0; k < 4; k++) {
        src
          ..add(px[2 * k] * 1141)
          ..add(px[2 * k + 1] * 1600);
        dst
          ..add((cell[k][0] as num).toDouble())
          ..add((cell[k][1] as num).toDouble());
      }
    }
    final th = GcHomography.fit(src, dst)!;
    var e = 0.0;
    for (var k = 0; k < 4; k++) {
      final p = th.map(_blankCorners[k].x, _blankCorners[k].y);
      e += math.sqrt(math.pow(p.x - reg.corners[k].x, 2) + math.pow(p.y - reg.corners[k].y, 2));
    }
    final err = e / 4 / reg.tableWidthPx * 100;
    errs.add(err);
    if (err < 1.5) ok++;
    // does every written number sit inside the crop of its own cell?
    for (final f in fields.entries) {
      if (f.value['value'] == null) continue;
      final q = f.value['quad'] as List;
      var cx = 0.0, cy = 0.0;
      for (final p in q) {
        cx += (p[0] as num) / 4;
        cy += (p[1] as num) / 4;
      }
      cells++;
      if (_inside(crops[GcCellKey.fromKey(f.key)!]!.quad, cx, cy)) cellsIn++;
    }
    // the seat rule: the truth strip's rule row is 0.8 of the way from its top edge to its bottom edge
    final sq = (t['seat'] as Map<String, dynamic>)['quad'] as List;
    double lerp(int a, int b, int k) => (sq[a][k] as num) * 0.2 + (sq[b][k] as num) * 0.8;
    final r1 = GcPoint(lerp(0, 3, 0), lerp(0, 3, 1)), r2 = GcPoint(lerp(1, 2, 0), lerp(1, 2, 1));
    final rl = math.sqrt(math.pow(r2.x - r1.x, 2) + math.pow(r2.y - r1.y, 2));
    double off(GcPoint p) => (((r2.x - r1.x) * (p.y - r1.y) - (r2.y - r1.y) * (p.x - r1.x)) / rl).abs();
    // measured on the upper half of the rule: the dataset moves the flap as a polygon that cuts the rule's first third
    final mid = GcPoint((reg.seatP1.x + reg.seatP2.x) / 2, (reg.seatP1.y + reg.seatP2.y) / 2);
    final se = math.max(off(mid), off(reg.seatP2)) / reg.tableWidthPx * 100;
    if (reg.seatRuleFound) {
      seatFound++;
      seatErr.add(se);
      if (se < 2.0) seatNear++;
    }
    if (err >= 1.5) print('${t['id']}: corner error ${err.toStringAsFixed(2)} % (quality ${reg.quality.toStringAsFixed(2)})');
    if (se >= 2 && debug != null) print('${t['id']}: seat rule off by ${se.toStringAsFixed(1)} % (seen ${reg.seatRuleFound})');
    if (debug != null && (err >= 1.5 || n <= 6 || se >= 2)) {
      final out = im.convert(numChannels: 3);
      for (final c in crops.values) {
        for (var k = 0; k < 4; k++) {
          final a = c.quad[k], b = c.quad[(k + 1) % 4];
          img.drawLine(out, x1: a.x.round(), y1: a.y.round(), x2: b.x.round(), y2: b.y.round(), color: img.ColorRgb8(255, 0, 0), thickness: 2);
        }
      }
      File('$debug/${t['id']}.jpg').writeAsBytesSync(img.encodeJpg(img.copyResize(out, width: 1100), quality: 80));
      if (n <= 3) {
        for (final c in crops.values) {
          File('$debug/${t['id']}_${c.key.key}.png').writeAsBytesSync(img.encodePng(c.image.toImage()));
        }
      }
    }
  }
  double mean(List<double> x) => x.isEmpty ? double.nan : x.reduce((a, b) => a + b) / x.length;
  double pct(List<double> x, double p) => x.isEmpty ? double.nan : (List.of(x)..sort())[((x.length - 1) * p).round()];
  String f(double x) => x.toStringAsFixed(2);
  print('photos $n | registered ${errs.length} (${f(errs.length * 100 / n)} %) | corner error < 1.5 %: $ok (${f(ok * 100 / n)} %) | failures $fails');
  print('corner error, % of table width: mean ${f(mean(errs))}, median ${f(pct(errs, 0.5))}, p95 ${f(pct(errs, 0.95))}, max ${f(pct(errs, 1))}');
  print('written numbers inside their own crop: $cellsIn / $cells (${f(cellsIn * 100 / math.max(1, cells))} %)');
  print('seat rule seen $seatFound / ${errs.length}; within 2 % of the truth rule $seatNear; offset mean ${f(mean(seatErr))} %, p95 ${f(pct(seatErr, 0.95))} %');
  print('ms a photo: register mean ${f(mean(msReg))}, p95 ${f(pct(msReg, 0.95))}; crops mean ${f(mean(msCrop))}, p95 ${f(pct(msCrop, 0.95))}');
}
