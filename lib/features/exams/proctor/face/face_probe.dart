// The exam hall's face probe (PROCTOR_PLAN C0): one interface over the per-platform face detectors.
//   - Web: MediaPipe Face Landmarker, self-hosted under /app/proctor/mp/ (face_probe_web.dart, C1).
//   - Android / iOS: not built yet (ML Kit, C2) -> the stub answers [FaceProbeIssue.unsupported] and the session
//     sends `proctoring_unavailable` once (never counted, the attempt is flagged for the reviewer).
// The trackers (face_logic.dart) read only [FaceSample]s, so tests drive them with FakeFaceProbe.
library;

import 'package:flutter_education_app/features/exams/proctor/proctor_camera.dart';

import 'package:flutter_education_app/features/exams/proctor/face/face_probe_stub.dart'
    if (dart.library.js_interop) 'package:flutter_education_app/features/exams/proctor/face/face_probe_web.dart'
    as impl;

/// One detection. Angles in degrees (null when there is no face); [eyeX] / [eyeY] run -1...1 (null where the
/// detector gives no eye direction, e.g. phones). Positive yaw = the head turned to the person's left.
class FaceSample {
  const FaceSample({
    required this.faces,
    required this.at,
    this.yaw,
    this.pitch,
    this.roll,
    this.eyeX,
    this.eyeY,
  });

  final int faces;
  final double? yaw;
  final double? pitch;
  final double? roll;
  final double? eyeX;
  final double? eyeY;
  final DateTime at;

  @override
  String toString() => 'FaceSample(faces: $faces, yaw: $yaw, pitch: $pitch, eyeX: $eyeX, eyeY: $eyeY)';
}

enum FaceProbeIssue {
  /// No detector on this platform / browser.
  unsupported,

  /// The model files did not load (network, wrong type, timeout).
  modelLoadFailed,

  /// The camera has no picture to read.
  cameraLost,
}

abstract class FaceProbe {
  /// Starts reading [cam]'s picture at about [perSecond] detections a second; null when it runs.
  Future<FaceProbeIssue?> start(ProctorCamera cam, {double perSecond = 2});

  /// The detections, in time order.
  Stream<FaceSample> get samples;

  Future<void> stop();
}

FaceProbe createFaceProbe() => impl.createFaceProbe();
