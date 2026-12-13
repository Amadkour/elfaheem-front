// Grade Cam vision: registration, crops and the capture gate on synthetic photographs of the blank cover
// (test/fixtures/grade_cam/blank_cover.jpg warped, lit, blurred and noised here, so the truth is exact).
// The measurement on the photographed dataset is tool/grade_cam_eval.dart (numbers in docs/grade-cam/VISION.md).
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_education_app/features/exams/grade_cam/vision/capture_gate.dart';
import 'package:flutter_education_app/features/exams/grade_cam/vision/cell_crops.dart';
import 'package:flutter_education_app/features/exams/grade_cam/vision/cover_register.dart';
import 'package:flutter_education_app/features/exams/grade_cam/vision/cover_template.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

// The table's corners on the fixture, in its pixels (tool/grade_cam_measure.dart).
const _blankCorners = [GcPoint(114.3, 603.4), GcPoint(442.3, 606.1), GcPoint(443.5, 1242.4), GcPoint(118.7, 1244.4)];
final _tableOnPage = GcHomography.fromQuad(_blankCorners);

late GrayImage _blank;

GrayImage _copy(GrayImage g) => GrayImage(g.width, g.height, Uint8List.fromList(g.data));

/// A dark filled ellipse on the page at a table point: the "known mark".
void _blob(GrayImage page, double u, double v, {double rx = 9, double ry = 6}) {
  final c = _tableOnPage.map(u, v);
  for (var y = (c.y - ry).floor(); y <= (c.y + ry).ceil(); y++) {
    for (var x = (c.x - rx).floor(); x <= (c.x + rx).ceil(); x++) {
      final dx = (x - c.x) / rx, dy = (y - c.y) / ry;
      if (dx * dx + dy * dy <= 1) page.data[y * page.width + x] = 30;
    }
  }
}

GcPoint _cellCentre(GcCellKey key) {
  final r = GcCoverTemplate.instance.cell(key);
  return GcPoint((r.u0 + r.u1) / 2, (r.v0 + r.v1) / 2);
}

/// A page with marks written in [cells] (and on the seat rule when [seat]).
GrayImage _filled(Iterable<GcCellKey> cells, {bool seat = false, double shift = 0}) {
  final page = _copy(_blank);
  for (final k in cells) {
    final c = _cellCentre(k);
    _blob(page, c.x + shift, c.y);
  }
  if (seat) {
    // three blobs standing on the lower slanted rule, on its upper-left side
    const t = GcCoverTemplate.instance;
    final a = _tableOnPage.map(t.seatP1.x, t.seatP1.y), b = _tableOnPage.map(t.seatP2.x, t.seatP2.y);
    final len = math.sqrt(math.pow(b.x - a.x, 2) + math.pow(b.y - a.y, 2));
    final dx = (b.x - a.x) / len, dy = (b.y - a.y) / len;
    for (final al in [0.25 + shift, 0.4 + shift, 0.55 + shift]) {
      final cx = a.x + dx * len * al + dy * 16, cy = a.y + dy * len * al - dx * 16;
      for (var y = (cy - 9).floor(); y <= cy + 9; y++) {
        for (var x = (cx - 9).floor(); x <= cx + 9; x++) {
          if ((x - cx) * (x - cx) + (y - cy) * (y - cy) <= 81) page.data[y * page.width + x] = 30;
        }
      }
    }
  }
  return page;
}

class _Shot {
  _Shot(this.image, this.pageToPhoto);
  final GrayImage image;
  final GcHomography pageToPhoto;
  List<GcPoint> get tableCorners => [for (final c in _blankCorners) pageToPhoto.map(c.x, c.y)];
}

/// Photographs [page] lying on a desk: rotation, zoom, perspective, uneven light, blur and sensor noise.
_Shot _shoot(
  GrayImage page, {
  int width = 1200,
  int height = 1600,
  double rot = 0,
  double fill = 0.9,
  double persp = 0,
  double dx = 0,
  double dy = 0,
  double shadow = 0,
  int blur = 0,
  double noise = 0,
  double exposure = 1,
  int desk = 70,
  int seed = 1,
}) {
  final s = math.min(width / page.width, height / page.height) * fill;
  final a = rot * math.pi / 180, ca = math.cos(a), sa = math.sin(a);
  // the page's corners in the photo, pushed apart or together for perspective
  const jx = [1.0, -0.6, 0.4, -1.0], jy = [-0.5, 1.0, -1.0, 0.7];
  final src = <double>[], dst = <double>[];
  final corners = [(0.0, 0.0), (page.width - 1.0, 0.0), (page.width - 1.0, page.height - 1.0), (0.0, page.height - 1.0)];
  for (var i = 0; i < 4; i++) {
    final px = (corners[i].$1 - page.width / 2) * s, py = (corners[i].$2 - page.height / 2) * s;
    src
      ..add(corners[i].$1)
      ..add(corners[i].$2);
    dst
      ..add(width / 2 + dx + px * ca - py * sa + jx[i] * persp * width)
      ..add(height / 2 + dy + px * sa + py * ca + jy[i] * persp * height);
  }
  final h = GcHomography.fit(src, dst)!;
  final inv = h.inverse();
  var out = Uint8List(width * height);
  var rnd = seed * 7919 + 13;
  double gauss() {
    var t = 0.0;
    for (var i = 0; i < 4; i++) {
      rnd = (rnd * 1103515245 + 12345) & 0x7fffffff;
      t += rnd / 0x7fffffff;
    }
    return (t - 2) * 1.732;
  }

  for (var y = 0, o = 0; y < height; y++) {
    for (var x = 0; x < width; x++, o++) {
      final p = inv.map(x.toDouble(), y.toDouble());
      var v = desk.toDouble();
      if (p.x >= 0 && p.y >= 0 && p.x <= page.width - 1 && p.y <= page.height - 1) v = page.sample(p.x, p.y) * exposure;
      if (shadow > 0) v *= 1 - shadow * (x / width * 0.7 + y / height * 0.3);
      out[o] = v.round().clamp(0, 255);
    }
  }
  for (var pass = 0; pass < blur; pass++) {
    final b = Uint8List(width * height);
    for (var y = 1; y < height - 1; y++) {
      for (var x = 1; x < width - 1; x++) {
        final p = y * width + x;
        b[p] = (out[p - width - 1] + 2 * out[p - width] + out[p - width + 1] + 2 * out[p - 1] + 4 * out[p] + 2 * out[p + 1] +
                out[p + width - 1] + 2 * out[p + width] + out[p + width + 1] + 8) >>
            4;
      }
    }
    out = b;
  }
  if (noise > 0) {
    for (var o = 0; o < out.length; o++) {
      out[o] = (out[o] + gauss() * noise).round().clamp(0, 255);
    }
  }
  return _Shot(GrayImage(width, height, out), h);
}

/// Mean distance between the registered and the true table corners, in % of the table's width.
double _cornerError(GcRegistration reg, _Shot shot) {
  final truth = shot.tableCorners;
  var e = 0.0;
  for (var i = 0; i < 4; i++) {
    e += math.sqrt(math.pow(reg.corners[i].x - truth[i].x, 2) + math.pow(reg.corners[i].y - truth[i].y, 2));
  }
  return e / 4 / reg.tableWidthPx * 100;
}

/// Share of a crop that is ink-dark.
double _ink(GrayImage crop) => crop.data.where((v) => v < 90).length / crop.data.length;

void main() {
  setUpAll(() {
    _blank = GrayImage.fromImage(img.decodeImage(File('test/fixtures/grade_cam/blank_cover.jpg').readAsBytesSync())!);
  });

  group('registration', () {
    final cases = <String, _Shot Function()>{
      'flat': () => _shoot(_blank),
      'rotated +15': () => _shoot(_blank, rot: 15, fill: 0.8),
      'rotated -15': () => _shoot(_blank, rot: -15, fill: 0.8),
      'perspective': () => _shoot(_blank, persp: 0.035, fill: 0.82),
      'rotated and perspective': () => _shoot(_blank, rot: -9, persp: 0.03, fill: 0.78, dx: 30, dy: -20),
      'small in the frame': () => _shoot(_blank, fill: 0.5, rot: 4),
      'shadow': () => _shoot(_blank, shadow: 0.65, rot: 3, exposure: 0.9),
      'blur': () => _shoot(_blank, blur: 3, rot: -5, fill: 0.85),
      'noise': () => _shoot(_blank, noise: 9, rot: 6, fill: 0.85, exposure: 0.85),
      'everything': () => _shoot(_blank, rot: 11, persp: 0.025, fill: 0.75, shadow: 0.5, blur: 2, noise: 6, exposure: 0.9),
      'a page edge out of the frame': () => _shoot(_blank, fill: 1.0, dx: 150, dy: -260),
      'low resolution (640 px)': () => _shoot(_blank, width: 480, height: 640, rot: -4, noise: 3),
      'filled in, ink across the lines': () {
        final page = _filled(GcCellKey.tableCells, seat: true);
        // strokes that cross row and column lines
        for (final v in [0.1505, 0.397, 0.642]) {
          _blob(page, 0.5, v, rx: 30, ry: 4);
        }
        _blob(page, 0.3401, 0.27, rx: 14, ry: 5);
        return _shoot(page, rot: 7, persp: 0.02, fill: 0.8, noise: 4);
      },
    };
    for (final c in cases.entries) {
      test('${c.key}: corners within 1.5 % of the table width', () {
        final shot = c.value();
        final res = gcLocate(shot.image);
        expect(res.failure, isNull, reason: 'not registered: ${res.failure?.code}');
        final reg = res.registration!;
        final err = _cornerError(reg, shot);
        // ignore: avoid_print
        print('${c.key}: corner error ${err.toStringAsFixed(2)} %, quality ${reg.quality.toStringAsFixed(2)}, '
            'lines ${reg.linesFound}/16, rotation ${reg.rotationDeg.toStringAsFixed(1)}');
        expect(err, lessThan(1.5));
        expect(reg.linesFound, greaterThanOrEqualTo(13));
        expect(reg.rowY, hasLength(16));
      });
    }

    test('a second cover beside it: the one in the middle of the picture is taken', () {
      // two booklets side by side on one "desk page": the filled one on the left, a blank one on the right
      final left = _filled(GcCellKey.tableCells, seat: true);
      final both = GrayImage(left.width * 2, left.height);
      for (var y = 0; y < left.height; y++) {
        both.data.setRange(y * both.width, y * both.width + left.width, left.data, y * left.width);
        both.data.setRange(y * both.width + left.width, (y + 1) * both.width, _blank.data, y * left.width);
      }
      // each booklet 700 px wide: the filled one from x = 200, the blank one from x = 900 with its table still in
      final shot = _shoot(both, fill: 1.167, rot: 2, dx: 300, noise: 3);
      expect(gcTableQuads(shot.image.boxDown(2)).length, greaterThanOrEqualTo(2), reason: 'both tables are in the frame');
      final reg = gcRegister(shot.image)!;
      expect(_cornerError(reg, shot), lessThan(1.5));
    });

    test('a registration made on a preview serves the full photo', () {
      final shot = _shoot(_blank, rot: 5, persp: 0.02, fill: 0.85);
      final small = shot.image.boxDown(2);
      final reg = gcRegister(small)!.scaled(2);
      // the centre of a block of 2×2 sits half a pixel in
      expect(_cornerError(reg, shot), lessThan(1.5));
    });
  });

  group('not this cover', () {
    GrayImage paper({void Function(GrayImage page)? draw}) {
      final page = GrayImage(_blank.width, _blank.height)..data.fillRange(0, _blank.width * _blank.height, 245);
      draw?.call(page);
      return _shoot(page, rot: 4, fill: 0.85, noise: 3).image;
    }

    void rect(GrayImage g, int x0, int y0, int x1, int y1) {
      for (var y = y0; y <= y1; y++) {
        g.data.fillRange(y * g.width + x0, y * g.width + x1 + 1, 25);
      }
    }

    test('blank paper', () {
      expect(gcLocate(paper()).failure, GcRegFailure.noTable);
    });

    test('a page of text', () {
      final res = gcLocate(paper(draw: (g) {
        var rnd = 5;
        for (var line = 0; line < 40; line++) {
          var x = 120;
          final y = 150 + line * 34;
          while (x < 1000) {
            rnd = (rnd * 1103515245 + 12345) & 0x7fffffff;
            final w = 20 + rnd % 60;
            // a "word": a row of short strokes
            for (var k = x; k < x + w && k < 1000; k += 7) {
              rect(g, k, y - 6 - (k % 3) * 3, k + 3, y + 6);
            }
            x += w + 14;
          }
        }
      }));
      expect(res.failure, GcRegFailure.noTable);
    });

    test('another ruled table', () {
      // 8 equal rows and 5 equal columns, the size of the cover's table
      final res = gcLocate(paper(draw: (g) {
        for (var r = 0; r <= 8; r++) {
          final y = 600 + r * 80;
          rect(g, 114, y - 1, 444, y + 1);
        }
        for (var c = 0; c <= 5; c++) {
          final x = 114 + c * 66;
          rect(g, x - 1, 600, x + 1, 1240);
        }
      }));
      expect(res.failure, GcRegFailure.noTable);
    });

    test('the table cut by the edge of the photo', () {
      // the page pushed down and left until the table's lower rows and left column leave the frame
      final shot = _shoot(_blank, fill: 1.3, dx: -90, dy: 520);
      expect(gcLocate(shot.image).failure, GcRegFailure.partial);
    });

    test('too far away', () {
      final res = gcLocate(_shoot(_blank, fill: 0.2).image);
      expect(res.failure, anyOf(GcRegFailure.tooSmall, GcRegFailure.noTable));
    });

    test('turned too far', () {
      final res = gcLocate(_shoot(_blank, rot: 32, fill: 0.7).image);
      expect(res.failure, anyOf(GcRegFailure.tooSkewed, GcRegFailure.noTable));
    });
  });

  group('crops', () {
    test('a mark drawn in a cell lands in that cell\'s crop, upright and centred', () {
      const marked = [GcCellKey.q3, GcCellKey.q10, GcCellKey.written, GcCellKey.practical, GcCellKey.totalTable, GcCellKey.totalBox];
      final page = _filled(marked, seat: true);
      final shot = _shoot(page, rot: -8, persp: 0.025, fill: 0.8, noise: 3, shadow: 0.3);
      final reg = gcRegister(shot.image)!;
      expect(reg.seatRuleFound, isTrue);
      final crops = gcCropCells(shot.image, reg);
      expect(crops.keys, GcCellKey.values);
      for (final k in GcCellKey.values) {
        final crop = crops[k]!;
        final ink = _ink(crop.image);
        if (k == GcCellKey.seat || marked.contains(k)) {
          expect(ink, greaterThan(0.003), reason: '${k.key} should hold its mark');
        } else {
          expect(ink, lessThan(0.001), reason: '${k.key} is empty: no ink, no border line');
        }
        if (k == GcCellKey.seat) continue;
        expect(crop.image.height, 48); // the model contract: every crop is 48 high
        // the crop's place in the photo is the cell: the true cell centre lies in the middle of its quad
        final c = _cellCentre(k);
        final onPage = _tableOnPage.map(c.x, c.y);
        final truth = shot.pageToPhoto.map(onPage.x, onPage.y);
        final mx = crop.quad.map((p) => p.x).reduce((a, b) => a + b) / 4, my = crop.quad.map((p) => p.y).reduce((a, b) => a + b) / 4;
        expect((mx - truth.x).abs(), lessThan(reg.tableWidthPx * 0.015), reason: k.key);
        expect((my - truth.y).abs(), lessThan(reg.tableWidthPx * 0.015), reason: k.key);
        if (marked.contains(k)) {
          // the blob was drawn at the cell's centre: its centre of mass is at the crop's centre
          var sx = 0.0, sy = 0.0, n = 0;
          for (var y = 0; y < crop.image.height; y++) {
            for (var x = 0; x < crop.image.width; x++) {
              if (crop.image.data[y * crop.image.width + x] < 90) {
                sx += x;
                sy += y;
                n++;
              }
            }
          }
          expect(sx / n / crop.image.width, closeTo(0.5, 0.08), reason: k.key);
          expect(sy / n / crop.image.height, closeTo(0.5, 0.12), reason: k.key);
        }
      }
      // the table cells are wider than tall except the tall total row; the seat band is a long strip
      expect(crops[GcCellKey.q1]!.image.width, greaterThan(120));
      expect(crops[GcCellKey.seat]!.image.width, greaterThan(200));
      expect(crops[GcCellKey.seat]!.image.height, 48);
    });

    test('cell keys are the grade logic\'s keys', () {
      expect([for (final k in GcCellKey.values) k.key],
          ['q1', 'q2', 'q3', 'q4', 'q5', 'q6', 'q7', 'q8', 'q9', 'q10', 'written', 'coursework', 'practical', 'totalTable', 'totalBox', 'seat']);
      expect(GcCellKey.fromKey('totalBox'), GcCellKey.totalBox);
      expect(GcCellKey.question(2), GcCellKey.q3);
    });
  });

  group('capture gate', () {
    // preview frames: 480 × 640, a little sensor noise that differs from frame to frame
    GrayImage frame(GrayImage page, int seed, {double dx = 0, double dy = 0, int blur = 0, double rot = 2}) =>
        _shoot(page, width: 480, height: 640, rot: rot, fill: 0.92, noise: 2, exposure: 0.82, dx: dx, dy: dy, blur: blur, seed: seed).image;

    late GrayImage coverA, coverB;
    setUpAll(() {
      coverA = _filled([GcCellKey.q1, GcCellKey.q2, GcCellKey.q4, GcCellKey.written, GcCellKey.totalTable, GcCellKey.totalBox], seat: true);
      coverB = _filled([GcCellKey.q1, GcCellKey.q3, GcCellKey.q5, GcCellKey.written, GcCellKey.totalTable, GcCellKey.totalBox],
          seat: true, shift: 0.05);
    });

    test('measures', () {
      final a = frame(coverA, 1), a2 = frame(coverA, 2), moved = frame(coverA, 3, dx: 9), soft = frame(coverA, 4, blur: 3);
      expect(gcSteadiness([a, a2]), lessThan(2.6));
      expect(gcSteadiness([a, moved]), greaterThan(4));
      final ra = gcRegister(a, workLong: 640)!, rs = gcRegister(soft, workLong: 640);
      final sharp = gcSharpness(a, region: ra.corners), blurred = gcSharpness(soft, region: (rs ?? ra).corners);
      final pa = gcInkFingerprint(a, ra), pa2 = gcInkFingerprint(a2, gcRegister(a2, workLong: 640)!);
      final b = frame(coverB, 5);
      final pb = gcInkFingerprint(b, gcRegister(b, workLong: 640)!);
      // ignore: avoid_print
      print('steady ${gcSteadiness([a, a2]).toStringAsFixed(2)}, moved ${gcSteadiness([a, moved]).toStringAsFixed(2)}; '
          'sharpness ${sharp.toStringAsFixed(1)} / blurred ${blurred.toStringAsFixed(1)}; '
          'fingerprint same ${gcFingerprintDistance(pa, pa2).toStringAsFixed(3)} / other ${gcFingerprintDistance(pa, pb).toStringAsFixed(3)}');
      expect(sharp, greaterThan(blurred * 2));
      expect(gcFingerprintDistance(pa, pa2), lessThan(0.02));
      expect(gcFingerprintDistance(pa, pb), greaterThan(0.06));
      expect(gcGlare(a, ra).onCell, isFalse);
      expect(gcCoverPresent(a).present, isTrue);
      final blankPaper = GrayImage(480, 640)..data.fillRange(0, 480 * 640, 200);
      expect(gcCoverPresent(blankPaper).present, isFalse);
    });

    test('moving, then steady: one capture; the same cover kept: no second; a new cover: again', () {
      final gate = GcCaptureGate();
      final fired = <int>[];
      final hints = <String>[];
      var n = 0;
      void feed(GrayImage f) {
        final d = gate.push(f);
        hints.add(d.hint.code);
        if (d.fire) fired.add(n);
        n++;
      }

      for (var i = 0; i < 6; i++) {
        feed(frame(coverA, i, dx: i * 11.0, dy: i * 7.0));
      }
      expect(fired, isEmpty);
      expect(hints.last, 'moving');
      for (var i = 0; i < 10; i++) {
        feed(frame(coverA, 20 + i, dx: 66, dy: 42));
      }
      expect(fired, hasLength(1), reason: hints.join(' '));
      expect(hints.contains('hold'), isTrue);
      // the same cover stays, even nudged a little
      for (var i = 0; i < 12; i++) {
        feed(frame(coverA, 40 + i, dx: 66 + (i > 5 ? 1.5 : 0), dy: 42));
      }
      expect(fired, hasLength(1), reason: hints.join(' '));
      expect(hints.last, 'same_cover');
      expect(gate.waitingForChange, isTrue);
      // the next cover slides in
      for (var i = 0; i < 4; i++) {
        feed(frame(coverB, 60 + i, dx: -80 + i * 25.0));
      }
      for (var i = 0; i < 10; i++) {
        feed(frame(coverB, 70 + i));
      }
      expect(fired, hasLength(2), reason: hints.join(' '));
      // and it too is captured once
      for (var i = 0; i < 6; i++) {
        feed(frame(coverB, 90 + i));
      }
      expect(fired, hasLength(2));
    });

    test('the cover taken away and put back is captured again', () {
      final gate = GcCaptureGate();
      var fires = 0;
      void feed(GrayImage f) => fires += gate.push(f).fire ? 1 : 0;
      for (var i = 0; i < 8; i++) {
        feed(frame(coverA, i));
      }
      expect(fires, 1);
      final desk = GrayImage(480, 640)..data.fillRange(0, 480 * 640, 70);
      GcGateDecision? last;
      for (var i = 0; i < 8; i++) {
        last = gate.push(desk);
      }
      expect(last!.hint, GcGateHint.noCover);
      expect(gate.waitingForChange, isFalse);
      for (var i = 0; i < 8; i++) {
        feed(frame(coverA, 30 + i));
      }
      expect(fires, 2);
    });

    test('a light patch on a marks cell: no capture', () {
      final gate = GcCaptureGate();
      GcGateDecision? last;
      for (var i = 0; i < 10; i++) {
        final shot = _shoot(coverA, width: 480, height: 640, rot: 2, fill: 0.92, noise: 2, exposure: 0.82, seed: i);
        final c = _cellCentre(GcCellKey.q5);
        final onPage = _tableOnPage.map(c.x, c.y);
        final p = shot.pageToPhoto.map(onPage.x, onPage.y);
        for (var y = p.y.round() - 9; y <= p.y.round() + 9; y++) {
          for (var x = p.x.round() - 16; x <= p.x.round() + 16; x++) {
            shot.image.data[y * 480 + x] = 255;
          }
        }
        last = gate.push(shot.image);
        expect(last.fire, isFalse);
      }
      expect(last!.hint, GcGateHint.glare);
      expect(last.glare!.worstCell, GcCellKey.q5);
    });

    test('out of focus: no capture', () {
      final gate = GcCaptureGate();
      GcGateDecision? last;
      for (var i = 0; i < 10; i++) {
        last = gate.push(frame(coverA, i, blur: 4));
        expect(last.fire, isFalse);
      }
      expect(last!.hint, anyOf(GcGateHint.blurry, GcGateHint.noCover));
    });

    test('pause, resume and the manual shutter', () {
      final gate = GcCaptureGate()..pause();
      for (var i = 0; i < 8; i++) {
        final d = gate.push(frame(coverA, i));
        expect(d.fire, isFalse);
        expect(d.hint, GcGateHint.paused);
      }
      gate.resume();
      // the person presses the shutter before the gate fires: this cover is done
      gate.push(frame(coverA, 10));
      expect(gate.fireNow().fire, isTrue);
      var fires = 0;
      GcGateDecision? last;
      for (var i = 0; i < 10; i++) {
        last = gate.push(frame(coverA, 20 + i));
        if (last.fire) fires++;
      }
      expect(fires, 0);
      expect(last!.hint, GcGateHint.sameCover);
      // the capture was thrown away: arm again on the same cover
      gate.rearm();
      for (var i = 0; i < 8; i++) {
        if (gate.push(frame(coverA, 40 + i)).fire) fires++;
      }
      expect(fires, 1);
    });
  });

  test('time for a 1600 px photo (printed, not asserted)', () {
    final shot = _shoot(_filled(GcCellKey.tableCells, seat: true), rot: 6, persp: 0.02, fill: 0.85, noise: 3);
    for (var i = 0; i < 8; i++) {
      gcCropCells(shot.image, gcRegister(shot.image)!);
    }
    final sw = Stopwatch()..start();
    const runs = 20;
    var regUs = 0;
    for (var i = 0; i < runs; i++) {
      final t0 = sw.elapsedMicroseconds;
      final reg = gcRegister(shot.image)!;
      regUs += sw.elapsedMicroseconds - t0;
      gcCropCells(shot.image, reg);
    }
    final total = sw.elapsedMicroseconds / runs / 1000;
    // ignore: avoid_print
    print('1200x1600 photo: register ${(regUs / runs / 1000).toStringAsFixed(1)} ms + crops '
        '${(total - regUs / runs / 1000).toStringAsFixed(1)} ms = ${total.toStringAsFixed(1)} ms (Dart VM, this machine)');
    expect(total, lessThan(1500));
  });
}
