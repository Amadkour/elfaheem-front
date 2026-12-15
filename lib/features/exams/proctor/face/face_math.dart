// Pure maths of the web face probe (PROCTOR_PLAN C1): MediaPipe's facial transformation matrix -> head angles, the
// eye blendshapes -> gaze, and one nb_face.js detection -> FaceSample. No web imports, so plain unit tests run it.
//
// Conventions (the same as FaceSample's doc). MediaPipe's metric space is right-handed: the camera at the origin
// looking down -z, x to the right of the (unmirrored) camera picture, y up; a face looking into the camera points
// its nose along +z. The matrix is R = Rz(roll) * Ry(yaw) * Rx(pitch) and:
//   - yaw > 0: the head turned to the person's LEFT (the nose moves to the picture's right, +x);
//   - pitch > 0: the head tilted DOWN (the nose moves to -y);
//   - roll > 0: the head leaning toward the person's RIGHT shoulder (the crown moves to the picture's left, -x).
// Blendshape names are the person's own eyes (eyeLookOutLeft = the left eye looks out, toward the person's left):
//   - eyeX > 0: the eyes look to the person's LEFT, the same side as a positive yaw;
//   - eyeY > 0: the eyes look UP.
library;

import 'dart:math' as math;

import 'package:flutter_education_app/features/exams/proctor/face/face_probe.dart';

/// Head angles in degrees.
typedef HeadAngles = ({double yaw, double pitch, double roll});

double _deg(double r) => r * 180 / math.pi;

/// Yaw / pitch / roll in degrees from a 4 x 4 COLUMN-major matrix ([m] has at least 16 numbers: m[col * 4 + row]).
/// Null when [m] is too short or not finite.
HeadAngles? headAnglesFromMatrix(List<double> m) {
  if (m.length < 16) return null;
  double r(int row, int col) => m[col * 4 + row];
  final r00 = r(0, 0), r10 = r(1, 0), r20 = r(2, 0), r21 = r(2, 1), r22 = r(2, 2);
  final values = [r00, r10, r20, r21, r22];
  if (values.any((v) => !v.isFinite)) return null;
  return (
    yaw: _deg(math.atan2(-r20, math.sqrt(r21 * r21 + r22 * r22))),
    pitch: _deg(math.atan2(r21, r22)),
    roll: _deg(math.atan2(r10, r00)),
  );
}

/// Gaze from MediaPipe's eye blendshape scores (0...1 each): eyeX / eyeY in -1...1, see the conventions above. A
/// missing score counts as 0; null when none of the eight is there.
({double eyeX, double eyeY})? eyeDirection(Map<String, double> s) {
  const keys = [
    'eyeLookOutLeft', 'eyeLookInLeft', 'eyeLookUpLeft', 'eyeLookDownLeft',
    'eyeLookOutRight', 'eyeLookInRight', 'eyeLookUpRight', 'eyeLookDownRight',
  ];
  if (!keys.any(s.containsKey)) return null;
  double v(String k) {
    final x = s[k] ?? 0;
    return x.isFinite ? x.clamp(0.0, 1.0) : 0;
  }

  final toLeft = (v('eyeLookOutLeft') + v('eyeLookInRight')) / 2;
  final toRight = (v('eyeLookInLeft') + v('eyeLookOutRight')) / 2;
  final up = (v('eyeLookUpLeft') + v('eyeLookUpRight')) / 2;
  final down = (v('eyeLookDownLeft') + v('eyeLookDownRight')) / 2;
  return (eyeX: (toLeft - toRight).clamp(-1.0, 1.0), eyeY: (up - down).clamp(-1.0, 1.0));
}

/// One nb_face.js detection (`{faces, matrix, eyes}` or `{noFrame: true}`) as a sample; null for no picture or a
/// payload that is not a detection. Angles and gaze describe the first face and are null when no face is seen.
FaceSample? faceSampleFromDetection(Object? json, DateTime at) {
  if (json is! Map || json['noFrame'] == true) return null;
  final faces = json['faces'];
  if (faces is! num) return null;
  final n = faces.toInt();
  HeadAngles? head;
  ({double eyeX, double eyeY})? eyes;
  if (n > 0) {
    final m = json['matrix'];
    if (m is List && m.every((e) => e is num)) head = headAnglesFromMatrix([for (final e in m) (e as num).toDouble()]);
    final b = json['eyes'];
    if (b is Map) {
      eyes = eyeDirection({
        for (final e in b.entries)
          if (e.key is String && e.value is num) e.key as String: (e.value as num).toDouble(),
      });
    }
  }
  return FaceSample(
    faces: n,
    at: at,
    yaw: head?.yaw,
    pitch: head?.pitch,
    roll: head?.roll,
    eyeX: eyes?.eyeX,
    eyeY: eyes?.eyeY,
  );
}
