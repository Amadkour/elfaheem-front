// Grade Cam reader: the Dart crop, normalisation and decoding against the Python reference (back/mlops/gradecam/spec.py).
// test/fixtures/grade_cam/reader_parity.json holds, for cells and seat bands of held-out covers: the source pixels, the
// quad, the crop Python cut, its median / 2nd percentile, the logits of the INT8 model on that crop and the candidates
// Python decoded from them. Inference itself needs the native runtime, so it is not run here: the pre- and post-processing
// around it is.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_decode.dart';
import 'package:flutter_education_app/features/exams/grade_cam/vision/gray_image.dart';
import 'package:flutter_education_app/features/exams/grade_cam/vision/spec_crop.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _bytes(String b64) => Uint8List.fromList(ZLibCodec().decode(base64.decode(b64)));
Float32List _floats(String b64) {
  final b = _bytes(b64);
  return Float32List.view(b.buffer, b.offsetInBytes, b.lengthInBytes ~/ 4);
}

void main() {
  final doc = jsonDecode(File('test/fixtures/grade_cam/reader_parity.json').readAsStringSync()) as Map<String, dynamic>;
  final items = (doc['items'] as List).cast<Map<String, dynamic>>();

  test('the fixture is small and from the bundled model version', () {
    expect(doc['version'], 'v1-a9d52d55');
    expect(File('test/fixtures/grade_cam/reader_parity.json').lengthSync(), lessThan(200 * 1024));
    expect(items.length, greaterThanOrEqualTo(8));
  });

  group('crop', () {
    test('matches the Python crop (cv2 warp) to within one grey level (1/255)', () {
      var worstMean = 0.0, worstPixel = 0;
      for (final it in items) {
        final seat = it['kind'] == 'seat';
        final roi = GrayImage(it['roiW'] as int, it['roiH'] as int, _bytes(it['roi'] as String));
        final quad = [for (final p in it['quad'] as List) GcPoint((p[0] as num).toDouble(), (p[1] as num).toDouble())];
        final crop = gcSpecCrop(roi, quad, maxW: seat ? kGcSeatMaxW : kGcCellMaxW, inset: seat ? 0.0 : kGcCellInset);
        final want = _bytes(it['crop'] as String);
        expect((crop.width, crop.height), (it['w'], 48), reason: it['name'] as String);
        expect(gcSpecCropSize(quad, seat ? kGcSeatMaxW : kGcCellMaxW, seat ? 0.0 : kGcCellInset), (it['w'], it['s']), reason: it['name'] as String);
        var sum = 0, worst = 0;
        for (var i = 0; i < want.length; i++) {
          final d = (crop.data[i] - want[i]).abs();
          sum += d;
          if (d > worst) worst = d;
        }
        final mean = sum / want.length;
        worstMean = math.max(worstMean, mean);
        worstPixel = math.max(worstPixel, worst);
        // cv2 interpolates with 1/32 sub-pixel weights; the Dart port is exact, so a pixel on a sharp stroke can differ by one grey level
        expect(mean, lessThan(0.01), reason: '${it['name']} mean diff $mean');
        expect(worst, lessThanOrEqualTo(1), reason: '${it['name']} worst $worst');
      }
      // ignore: avoid_print
      print('crop: worst per-cover mean abs diff $worstMean grey levels, worst single pixel $worstPixel');
    });
  });

  group('normalise', () {
    test('median, 2nd percentile and the model input equal the Python values on the same crop', () {
      for (final it in items) {
        final crop = GrayImage(it['w'] as int, 48, _bytes(it['crop'] as String));
        final (m, lo) = gcCropLevels(crop.data);
        expect(m, (it['median'] as num).toInt(), reason: it['name'] as String);
        expect(lo, (it['low'] as num).toInt(), reason: it['name'] as String);
        final x = gcNormalise(crop);
        expect(x.length, 48 * crop.width);
        var sum = 0.0;
        for (final v in x) {
          expect(v, inInclusiveRange(0.0, 1.0));
          sum += v;
        }
        expect(sum, closeTo((it['normSum'] as num).toDouble(), 1e-2), reason: it['name'] as String);
        final head = (it['normHead'] as List).cast<num>();
        for (var i = 0; i < head.length; i++) {
          expect(x[24 * crop.width + i], closeTo(head[i].toDouble(), 1 / 255), reason: '${it['name']}[$i]');
        }
      }
    });
  });

  group('decode', () {
    test('candidates and probabilities match the Python decoder on the same logits', () {
      for (final it in items) {
        final lg = _floats(it['logits'] as String);
        final steps = it['T'] as int;
        expect(lg.length, steps * 23);
        final want = (it['cands'] as List).cast<List>();
        if (it['kind'] == 'seat') {
          final got = gcSeatCandidates(lg, steps);
          expect(got.length, want.length, reason: it['name'] as String);
          for (var i = 0; i < want.length; i++) {
            expect(got[i].$1, want[i][0], reason: '${it['name']}[$i]');
            expect(got[i].$2, closeTo((want[i][1] as num).toDouble(), 1e-4), reason: '${it['name']}[$i]');
          }
        } else {
          final got = gcCellCandidates(lg, steps);
          expect(got.length, want.length, reason: it['name'] as String);
          for (var i = 0; i < want.length; i++) {
            final w = want[i][0] as num?;
            if (w == null) {
              expect(got[i].$1, isNull, reason: '${it['name']}[$i]');
            } else {
              expect(got[i].$1, isNotNull, reason: '${it['name']}[$i]');
              expect(got[i].$1!.toDouble(), w.toDouble(), reason: '${it['name']}[$i]');
            }
            expect(got[i].$2, closeTo((want[i][1] as num).toDouble(), 1e-4), reason: '${it['name']}[$i]');
          }
        }
      }
    });

    test('folds label strings to values the way the spec does', () {
      List<int> w(String s) => [for (final c in s.split('')) c == '.' ? kGcDot : (c == 'h' ? kGcHalf : 1 + int.parse(c))];
      List<int> a(String s) => [for (final c in s.split('')) 11 + int.parse(c)];
      expect(gcFoldValue(const []), isNull);
      expect(gcFoldValue(w('7')), 7.0);
      expect(gcFoldValue(w('7.')), 7.0);
      expect(gcFoldValue(w('7h')), 7.5);
      expect(gcFoldValue(w('h')), 0.5);
      expect(gcFoldValue(w('7.5')), 7.5);
      expect(gcFoldValue(w('.5')), 0.5);
      expect(gcFoldValue(a('42')), 42.0);
      expect(gcFoldValue(w('1234')), gcInvalid);
      expect(gcFoldValue(w('7..')), gcInvalid);
      expect(gcFoldSeat(a('907')), '907');
      expect(gcFoldSeat(w('9.')), gcInvalid);
      expect(gcFoldSeat(const []), isNull);
    });

    test('the seat candidates become one list per digit', () {
      final r = gcSeatRead([('837439', 0.6), ('137439', 0.3), ('83743', 0.05)])!;
      expect(r.text, '837439');
      expect(r.digits.length, 6);
      expect(r.digits[0].map((c) => c.value), [8, 1]);
      expect(r.digits[0].first.p, closeTo(0.6, 1e-12));
      expect(r.digits[5].single.p, closeTo(0.9, 1e-12));
      expect(gcSeatRead([(null, 0.9)]), isNull);
      expect(gcSeatRead(const []), isNull);
    });
  });

  test('the seat band lies 0.15 L above the rule and 0.05 L below', () {
    final q = gcSeatQuad(const GcPoint(0, 100), const GcPoint(200, 100));
    // the rule runs right; the left-hand normal (uy, -ux) points up the page (y down)
    expect([for (final p in q) (p.x, p.y)], [(0.0, 70.0), (200.0, 70.0), (200.0, 110.0), (0.0, 110.0)]);
  });

  test('timing of the Dart side per cell (crop + normalise + decode)', () {
    final cells = items.where((i) => i['kind'] == 'cell').toList();
    final rois = [
      for (final it in cells)
        (
          GrayImage(it['roiW'] as int, it['roiH'] as int, _bytes(it['roi'] as String)),
          [for (final p in it['quad'] as List) GcPoint((p[0] as num).toDouble(), (p[1] as num).toDouble())],
          _floats(it['logits'] as String),
          it['T'] as int,
        ),
    ];
    var crop = 0, norm = 0, dec = 0;
    const rounds = 5;
    final sw = Stopwatch();
    for (var r = 0; r < rounds; r++) {
      for (final (roi, quad, lg, steps) in rois) {
        sw
          ..reset()
          ..start();
        final c = gcSpecCrop(roi, quad);
        crop += sw.elapsedMicroseconds;
        sw
          ..reset()
          ..start();
        gcNormalise(c);
        norm += sw.elapsedMicroseconds;
        sw
          ..reset()
          ..start();
        gcCellCandidates(lg, steps);
        dec += sw.elapsedMicroseconds;
      }
    }
    final n = rounds * rois.length;
    // ignore: avoid_print
    print('per cell (JIT test run): crop ${(crop / n / 1000).toStringAsFixed(2)} ms, normalise ${(norm / n / 1000).toStringAsFixed(2)} ms, '
        'decode ${(dec / n / 1000).toStringAsFixed(2)} ms');
    expect((crop + norm + dec) / n / 1000, lessThan(100));
  });
}
