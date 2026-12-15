// The web face probe's pure maths (PROCTOR_PLAN C1): matrix -> head angles, blendshapes -> gaze, detection -> sample.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_education_app/features/exams/proctor/face/face_math.dart';

/// A 3 x 3 rotation (rows) as a 4 x 4 column-major list, translated like a face half a metre away.
List<double> colMajor(List<List<double>> r) => [
      for (var col = 0; col < 4; col++)
        for (var row = 0; row < 4; row++)
          if (row < 3 && col < 3)
            r[row][col]
          else if (row == 3 && col == 3)
            1
          else if (row == 2 && col == 3)
            -50
          else
            0,
    ];

double rad(double d) => d * math.pi / 180;

List<List<double>> rotY(double d) {
  final c = math.cos(rad(d)), s = math.sin(rad(d));
  return [
    [c, 0, s],
    [0, 1, 0],
    [-s, 0, c],
  ];
}

List<List<double>> rotX(double d) {
  final c = math.cos(rad(d)), s = math.sin(rad(d));
  return [
    [1, 0, 0],
    [0, c, -s],
    [0, s, c],
  ];
}

List<List<double>> rotZ(double d) {
  final c = math.cos(rad(d)), s = math.sin(rad(d));
  return [
    [c, -s, 0],
    [s, c, 0],
    [0, 0, 1],
  ];
}

void main() {
  test('identity -> 0 / 0 / 0', () {
    final a = headAnglesFromMatrix(colMajor(rotY(0)))!;
    expect(a.yaw, closeTo(0, 1e-9));
    expect(a.pitch, closeTo(0, 1e-9));
    expect(a.roll, closeTo(0, 1e-9));
  });

  test('a turn about Y is a signed yaw (positive = the nose to +x = the person\'s left)', () {
    for (final d in [30.0, -30.0, 60.0, -10.0]) {
      final a = headAnglesFromMatrix(colMajor(rotY(d)))!;
      expect(a.yaw, closeTo(d, 1e-6), reason: 'yaw $d');
      expect(a.pitch, closeTo(0, 1e-6));
      expect(a.roll, closeTo(0, 1e-6));
    }
    // The nose (+z) of a positive yaw points to +x.
    final r = rotY(30);
    expect(r[0][2], greaterThan(0));
  });

  test('a turn about X is a signed pitch (positive = looking down)', () {
    for (final d in [20.0, -20.0, 45.0]) {
      final a = headAnglesFromMatrix(colMajor(rotX(d)))!;
      expect(a.pitch, closeTo(d, 1e-6), reason: 'pitch $d');
      expect(a.yaw, closeTo(0, 1e-6));
      expect(a.roll, closeTo(0, 1e-6));
    }
    // The nose (+z) of a positive pitch points to -y.
    expect(rotX(20)[1][2], lessThan(0));
  });

  test('a turn about Z is a signed roll', () {
    final a = headAnglesFromMatrix(colMajor(rotZ(15)))!;
    expect(a.roll, closeTo(15, 1e-6));
    expect(a.yaw, closeTo(0, 1e-6));
  });

  test('a combined Rz * Ry * Rx gives back each angle', () {
    List<List<double>> mul(List<List<double>> a, List<List<double>> b) => [
          for (var i = 0; i < 3; i++) [for (var j = 0; j < 3; j++) a[i][0] * b[0][j] + a[i][1] * b[1][j] + a[i][2] * b[2][j]],
        ];
    final a = headAnglesFromMatrix(colMajor(mul(rotZ(5), mul(rotY(25), rotX(-12)))))!;
    expect(a.yaw, closeTo(25, 1e-6));
    expect(a.pitch, closeTo(-12, 1e-6));
    expect(a.roll, closeTo(5, 1e-6));
  });

  test('a short or broken matrix gives no angles', () {
    expect(headAnglesFromMatrix(const [1, 0, 0]), isNull);
    expect(headAnglesFromMatrix([double.nan, ...List.filled(15, 0.0)]), isNull);
  });

  test('blendshapes -> eyeX / eyeY', () {
    final left = eyeDirection({'eyeLookOutLeft': 0.8, 'eyeLookInRight': 0.8})!;
    expect(left.eyeX, closeTo(0.8, 1e-9));
    expect(left.eyeY, closeTo(0, 1e-9));

    final right = eyeDirection({'eyeLookInLeft': 0.6, 'eyeLookOutRight': 0.6})!;
    expect(right.eyeX, closeTo(-0.6, 1e-9));

    final up = eyeDirection({'eyeLookUpLeft': 0.5, 'eyeLookUpRight': 0.5, 'eyeLookDownLeft': 0.1, 'eyeLookDownRight': 0.1})!;
    expect(up.eyeY, closeTo(0.4, 1e-9));

    final down = eyeDirection({'eyeLookDownLeft': 1, 'eyeLookDownRight': 1})!;
    expect(down.eyeY, closeTo(-1, 1e-9));

    final ahead = eyeDirection({for (final k in ['eyeLookOutLeft', 'eyeLookInLeft', 'eyeLookOutRight', 'eyeLookInRight']) k: 0.2})!;
    expect(ahead.eyeX, closeTo(0, 1e-9));

    expect(eyeDirection(const {'jawOpen': 0.4}), isNull);
    expect(eyeDirection({'eyeLookOutLeft': 7, 'eyeLookInRight': 7})!.eyeX, closeTo(1, 1e-9));
  });

  test('a detection becomes a sample; no picture becomes none', () {
    final at = DateTime(2026, 12, 15);
    final s = faceSampleFromDetection({
      'faces': 1,
      'matrix': colMajor(rotY(20)),
      'eyes': {'eyeLookOutLeft': 0.4, 'eyeLookInRight': 0.4},
    }, at)!;
    expect(s.faces, 1);
    expect(s.yaw, closeTo(20, 1e-6));
    expect(s.pitch, closeTo(0, 1e-6));
    expect(s.eyeX, closeTo(0.4, 1e-9));
    expect(s.at, at);

    final none = faceSampleFromDetection({'faces': 0, 'matrix': null, 'eyes': null}, at)!;
    expect(none.faces, 0);
    expect(none.yaw, isNull);
    expect(none.eyeX, isNull);

    final two = faceSampleFromDetection({'faces': 2, 'matrix': null, 'eyes': null}, at)!;
    expect(two.faces, 2);
    expect(two.yaw, isNull);

    expect(faceSampleFromDetection({'noFrame': true}, at), isNull);
    expect(faceSampleFromDetection('x', at), isNull);
    expect(faceSampleFromDetection({'faces': 'one'}, at), isNull);
  });
}
