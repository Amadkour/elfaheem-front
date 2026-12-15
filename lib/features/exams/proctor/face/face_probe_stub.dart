// No face detector on this platform yet (phones wait for ML Kit, PROCTOR_PLAN C2).
library;

import 'package:flutter_education_app/features/exams/proctor/face/face_probe.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_camera.dart';

FaceProbe createFaceProbe() => _UnsupportedProbe();

class _UnsupportedProbe implements FaceProbe {
  @override
  Future<FaceProbeIssue?> start(ProctorCamera cam, {double perSecond = 2}) async => FaceProbeIssue.unsupported;

  @override
  Stream<FaceSample> get samples => const Stream<FaceSample>.empty();

  @override
  Future<void> stop() async {}
}
