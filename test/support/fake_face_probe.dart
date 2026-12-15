// A scripted face probe for tests (PROCTOR_PLAN C0): push samples by hand, or answer start() with an issue.
import 'dart:async';

import 'package:flutter_education_app/features/exams/proctor/face/face_probe.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_camera.dart';

class FakeFaceProbe implements FaceProbe {
  FakeFaceProbe({this.startIssue});

  final FaceProbeIssue? startIssue;
  final StreamController<FaceSample> _ctrl = StreamController<FaceSample>.broadcast();
  bool started = false;
  bool stopped = false;

  @override
  Future<FaceProbeIssue?> start(ProctorCamera cam, {double perSecond = 2}) async {
    started = startIssue == null;
    return startIssue;
  }

  @override
  Stream<FaceSample> get samples => _ctrl.stream;

  void push(FaceSample s) => _ctrl.add(s);

  @override
  Future<void> stop() async {
    stopped = true;
    await _ctrl.close();
  }
}
