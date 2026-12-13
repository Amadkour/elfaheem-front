// Grade Cam: the worker-isolate vision gives the same result as the inline one (same registration, same crops), and
// is kept for the session. Prints the per-cover milliseconds both ways.
import 'dart:io';

import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_frames.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_vision_isolate.dart';
import 'package:flutter_education_app/features/exams/grade_cam/vision/capture_gate.dart';
import 'package:flutter_education_app/features/exams/grade_cam/vision/cover_register.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  late GrayImage photo;
  setUpAll(() {
    photo = GrayImage.fromImage(img.decodeImage(File('test/fixtures/grade_cam/blank_cover.jpg').readAsBytesSync())!);
  });

  test('the isolate path returns the same registration and crops as the inline path', () async {
    const inline = GcRealVision();
    final worker = GcIsolateVision();
    addTearDown(worker.close);

    final a = await inline.process(photo);
    final b = await worker.process(photo);
    expect(worker.running, isTrue, reason: 'the worker was spawned');
    expect(a.crops, isNotNull);
    expect(b.failure, a.failure);
    expect(b.crops!.keys.toSet(), a.crops!.keys.toSet());
    for (final k in a.crops!.keys) {
      final x = a.crops![k]!, y = b.crops![k]!;
      expect((y.image.width, y.image.height), (x.image.width, x.image.height), reason: k.key);
      expect(y.image.data, x.image.data, reason: k.key);
      for (var i = 0; i < 4; i++) {
        expect(y.quad[i].x, x.quad[i].x);
        expect(y.quad[i].y, x.quad[i].y);
      }
    }
    // the registration itself, from the same image
    final reg = gcRegister(photo);
    expect(reg, isNotNull);

    // timing: inline vs the warm worker, per cover
    const n = 5;
    var sw = Stopwatch()..start();
    for (var i = 0; i < n; i++) {
      await inline.process(photo);
    }
    final inlineMs = sw.elapsedMilliseconds / n;
    sw = Stopwatch()..start();
    for (var i = 0; i < n; i++) {
      await worker.process(photo);
    }
    final isoMs = sw.elapsedMilliseconds / n;
    final gate = GcCaptureGate();
    final small = await _small(photo);
    sw = Stopwatch()..start();
    for (var i = 0; i < n; i++) {
      gate.push(small);
    }
    final gateMs = sw.elapsedMilliseconds / n;
    // ignore: avoid_print
    print('GRADECAM_MS inline=${inlineMs.toStringAsFixed(1)} isolate=${isoMs.toStringAsFixed(1)} gate_push(${small.width}x${small.height})=${gateMs.toStringAsFixed(1)} photo=${photo.width}x${photo.height}');
  });

  test('close() ends the worker and the next cover starts it again', () async {
    final worker = GcIsolateVision();
    await worker.process(photo);
    expect(worker.running, isTrue);
    worker.close();
    expect(worker.running, isFalse);
    final r = await worker.process(photo);
    expect(worker.running, isTrue);
    expect(r.crops, isNotNull);
    worker.close();
  });
}

Future<GrayImage> _small(GrayImage g) async => g.boxDown((g.longSide / 640).round().clamp(1, 64));
