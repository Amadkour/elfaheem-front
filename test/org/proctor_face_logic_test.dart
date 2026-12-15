// PROCTOR_PLAN C3: the pure face rules over scripted sample streams (2 samples a second, like the real probe).
import 'package:flutter_education_app/features/exams/proctor/face/face_logic.dart';
import 'package:flutter_education_app/features/exams/proctor/face/face_probe.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';
import 'package:flutter_test/flutter_test.dart';

final _t0 = DateTime.utc(2026, 12, 15, 9);

/// A scripted stream: [seconds] of samples at 2 a second, each made by [make] from its index.
class _Script {
  final List<FaceSample> samples = [];
  int _i = 0;

  void run(double seconds, FaceSample Function(DateTime at) make) {
    final n = (seconds * 2).round();
    for (var k = 0; k < n; k++) {
      samples.add(make(_t0.add(Duration(milliseconds: 500 * _i++))));
    }
  }

  void face(double seconds, {double yaw = 0, double pitch = 0, double? eyeX, double? eyeY}) =>
      run(seconds, (at) => FaceSample(faces: 1, at: at, yaw: yaw, pitch: pitch, eyeX: eyeX, eyeY: eyeY));

  void faces(double seconds, int n) => run(seconds, (at) => FaceSample(faces: n, at: at, yaw: n == 0 ? null : 0, pitch: n == 0 ? null : 0));
}

List<FaceEvent> _feed(FaceWatch w, _Script s) => [for (final x in s.samples) ...w.add(x)];

FaceWatch _watch({String sensitivity = 'normal', FaceCalibration calibration = FaceCalibration.none, int noFace = 5}) =>
    FaceWatch(
      look: ProctorLook(enabled: true, seconds: 2.0, noFaceSeconds: noFace, sensitivity: sensitivity),
      calibration: calibration,
    );

void main() {
  test('thresholds by sensitivity', () {
    expect(FaceThresholds.of('low').yaw, 35);
    expect(FaceThresholds.of('normal').pitch, 20);
    expect(FaceThresholds.of('high').eyes, 0.5);
    expect(FaceThresholds.of('???').yaw, 25);
  });

  test('a 1 s glance sends nothing', () {
    final s = _Script()
      ..face(3)
      ..face(1, yaw: 40)
      ..face(4);
    expect(_feed(_watch(), s), isEmpty);
  });

  test('2.5 s away sends exactly one look, by head, with the pose', () {
    final s = _Script()
      ..face(3)
      ..face(2.5, yaw: 40, pitch: 5)
      ..face(3);
    final events = _feed(_watch(), s);
    expect(events, hasLength(1));
    final e = events.single;
    expect(e.kind, FaceEvent.lookingAway);
    expect(e.meta['via'], 'head');
    expect(e.meta['yaw'], 40.0);
    expect(e.meta['pitch'], 5.0);
    expect(e.meta['seconds'] as double, inInclusiveRange(1.0, 2.5));
  });

  test('a long look counts once, not once per window', () {
    final s = _Script()
      ..face(3)
      ..face(10, yaw: -45);
    expect(_feed(_watch(), s), hasLength(1));
  });

  test('away, back, away sends two looks', () {
    final s = _Script()
      ..face(3)
      ..face(3, yaw: 40)
      ..face(2)
      ..face(3, yaw: 40)
      ..face(2);
    expect(_feed(_watch(), s).where((e) => e.kind == FaceEvent.lookingAway), hasLength(2));
  });

  test('back for less than 1 s does not re-arm the look', () {
    final s = _Script()
      ..face(3)
      ..face(3, yaw: 40)
      ..face(0.5)
      ..face(3, yaw: 40);
    expect(_feed(_watch(), s), hasLength(1));
  });

  test('a tilted neutral pose is calibrated out', () {
    // the camera sits low and to the side: the student looks at the screen with yaw 30, pitch 22
    FaceSample tilted(DateTime at) => FaceSample(faces: 1, at: at, yaw: 30, pitch: 22);
    final uncal = _Script()..run(6, tilted);
    expect(_feed(_watch(), uncal), hasLength(1), reason: 'without the calibration it reads as looking away');

    final cal = FaceCalibration.fromSamples([for (var i = 0; i < 4; i++) tilted(_t0)])!;
    expect(cal.yaw, 30);
    final s = _Script()..run(6, tilted);
    expect(_feed(_watch(calibration: cal), s), isEmpty);

    // and a real turn away from that neutral still counts
    final turned = _Script()
      ..run(2, tilted)
      ..run(3, (at) => FaceSample(faces: 1, at: at, yaw: 60, pitch: 22));
    expect(_feed(_watch(calibration: cal), turned), hasLength(1));
  });

  test('calibration needs exactly one face in every sample', () {
    expect(FaceCalibration.fromSamples([FaceSample(faces: 1, at: _t0, yaw: 0, pitch: 0)]), isNull);
    expect(
      FaceCalibration.fromSamples([
        for (var i = 0; i < 3; i++) FaceSample(faces: 1, at: _t0, yaw: 0, pitch: 0),
        FaceSample(faces: 2, at: _t0, yaw: 0, pitch: 0),
      ]),
      isNull,
    );
  });

  test('no face for 6 s sends one no_face', () {
    final s = _Script()
      ..face(2)
      ..faces(6, 0)
      ..face(2);
    final events = _feed(_watch(), s);
    expect(events.map((e) => e.kind), [FaceEvent.noFace]);
    expect(events.single.meta['seconds'] as double, greaterThanOrEqualTo(5));
  });

  test('one missed detection is not a missing face', () {
    final s = _Script();
    for (var i = 0; i < 12; i++) {
      s
        ..face(1)
        ..faces(0.5, 0);
    }
    expect(_feed(_watch(noFace: 2), s), isEmpty);
  });

  test('two faces send multiple_faces after 1 s, once', () {
    final brief = _Script()
      ..face(2)
      ..faces(0.5, 2)
      ..face(2);
    expect(_feed(_watch(), brief), isEmpty, reason: 'a second face for half a second');

    final s2 = _Script()
      ..face(2)
      ..faces(4, 2)
      ..face(2);
    final events = _feed(_watch(), s2);
    expect(events.map((e) => e.kind), [FaceEvent.multipleFaces]);
    expect(events.single.meta['count'], 2);
  });

  test('jitter around the threshold sends no burst', () {
    final s = _Script();
    for (var i = 0; i < 20; i++) {
      s
        ..face(0.5, yaw: 27)
        ..face(0.5, yaw: 20);
    }
    // the mean of 3 sits near 24-25: under the line, so nothing; and never more than one in any case
    expect(_feed(_watch(), s).length, lessThanOrEqualTo(1));

    final s2 = _Script();
    for (var i = 0; i < 20; i++) {
      s2
        ..face(1, yaw: 40)
        ..face(1);
    }
    expect(_feed(_watch(), s2), isEmpty, reason: 'half the time away is under 80 %');
  });

  test('eyes-only look on the web counts with via eyes; phones (no eyes) stay head only', () {
    final web = _Script()
      ..face(2, eyeX: 0, eyeY: 0)
      ..face(3, eyeX: 0.9, eyeY: 0)
      ..face(2, eyeX: 0, eyeY: 0);
    final events = _feed(_watch(), web);
    expect(events, hasLength(1));
    expect(events.single.meta['via'], 'eyes');
    expect(events.single.meta['yaw'], 0.0);

    final phone = _Script()
      ..face(2)
      ..face(3, yaw: 10)
      ..face(2);
    expect(_feed(_watch(), phone), isEmpty);
  });

  test('looking away is not watched when the look rule is off', () {
    final w = FaceWatch(look: const ProctorLook(enabled: false), watchLook: false);
    final s = _Script()
      ..face(2)
      ..face(4, yaw: 60)
      ..faces(3, 2);
    expect(_feed(w, s).map((e) => e.kind), [FaceEvent.multipleFaces]);
  });
}

