// Web face probe placeholder: C1 replaces this file with the MediaPipe probe.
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
