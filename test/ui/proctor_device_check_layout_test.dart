// The device check screen's body in every state (PROCTOR_PLAN B6): no overflow at 320 and 1400 wide, Arabic and
// English, text at 130 %, with fake camera / microphone values (a coloured box stands for the live picture).
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/proctor/device_check.dart';
import 'package:flutter_education_app/features/exams/proctor/device_check_parts.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _all = ProctorBrief(deviceCheck: true, camera: true, mic: true, fullscreen: true);
const _fake = ColoredBox(color: Color(0xFF14565F), child: SizedBox.expand());

DeviceCheckState _state({
  ProctorBrief brief = _all,
  bool web = true,
  StepStatus camera = StepStatus.waiting,
  StepStatus mic = StepStatus.waiting,
  StepStatus fullscreen = StepStatus.waiting,
  DeviceProblem? cameraProblem,
  DeviceProblem? micProblem,
  DeviceProblem? fullscreenProblem,
  double level = 0,
  double heard = 0,
  bool sending = false,
  bool face = false,
  FaceCheck faceCheck = FaceCheck.loading,
}) =>
    DeviceCheckState(
      needs: DeviceNeeds.of(brief, web: web, face: face),
      face: faceCheck,
      camera: camera,
      mic: mic,
      fullscreen: fullscreen,
      cameraProblem: cameraProblem,
      micProblem: micProblem,
      fullscreenProblem: fullscreenProblem,
      level: level,
      heardProgress: heard,
      sending: sending,
    );

Widget _body(DeviceCheckState s, {bool web = true, bool preview = true, bool photos = true}) => DeviceCheckBody(
      state: s,
      cameraPreview: preview ? _fake : null,
      web: web,
      photos: photos,
      onRetryCamera: () {},
      onRetryMic: () {},
      onSettings: web ? null : () {},
      onEnterFullscreen: () {},
      onStart: () {},
      onBack: () {},
    );

void main() {
  final cases = <String, DeviceCheckState Function()>{
    'starting': () => _state(camera: StepStatus.working, mic: StepStatus.waiting),
    'camera live, mic listening quietly': () => _state(camera: StepStatus.ok, mic: StepStatus.working, level: 0.08),
    'mic being heard': () => _state(camera: StepStatus.ok, mic: StepStatus.working, level: 0.7, heard: 0.5),
    'all passed, web': () => _state(camera: StepStatus.ok, mic: StepStatus.ok, fullscreen: StepStatus.ok, level: 0.5, heard: 1),
    'sending': () => _state(camera: StepStatus.ok, mic: StepStatus.ok, fullscreen: StepStatus.ok, heard: 1, sending: true),
    'camera blocked': () => _state(camera: StepStatus.failed, cameraProblem: DeviceProblem.cameraBlocked, mic: StepStatus.working),
    'camera none': () => _state(camera: StepStatus.failed, cameraProblem: DeviceProblem.cameraNone),
    'camera in use': () => _state(camera: StepStatus.failed, cameraProblem: DeviceProblem.cameraInUse, mic: StepStatus.ok),
    'insecure context': () => _state(camera: StepStatus.failed, cameraProblem: DeviceProblem.cameraInsecure),
    'camera ended': () => _state(camera: StepStatus.failed, cameraProblem: DeviceProblem.cameraEnded, mic: StepStatus.ok),
    'mic denied': () => _state(camera: StepStatus.ok, mic: StepStatus.failed, micProblem: DeviceProblem.micDenied),
    'mic blocked': () => _state(camera: StepStatus.ok, mic: StepStatus.failed, micProblem: DeviceProblem.micBlocked),
    'full screen refused': () => _state(camera: StepStatus.ok, mic: StepStatus.ok, fullscreen: StepStatus.failed, fullscreenProblem: DeviceProblem.fullscreenRefused),
  };

  for (final e in cases.entries) {
    testWidgets('web: ${e.key}', (tester) async {
      await expectNoLayoutErrors(tester, () => _body(e.value()));
    });
  }

  testWidgets('phone: blocked sensors offer the settings', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => _body(
        _state(web: false, camera: StepStatus.failed, cameraProblem: DeviceProblem.cameraBlocked, mic: StepStatus.failed, micProblem: DeviceProblem.micBlocked),
        web: false,
        preview: false,
      ),
    );
  });

  testWidgets('phone: camera only, exempt from the microphone', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => _body(_state(brief: const ProctorBrief(deviceCheck: true, camera: true), web: false, camera: StepStatus.ok), web: false, photos: false),
    );
  });

  testWidgets('a device check with no sensor at all', (tester) async {
    await expectNoLayoutErrors(tester, () => _body(_state(brief: const ProctorBrief(deviceCheck: true), web: false), web: false, photos: false));
  });

  testWidgets('the level bar at its extremes', (tester) async {
    for (final l in [0.0, 0.25, 1.0, 1.7, -1.0]) {
      await expectNoLayoutErrors(tester, () => Padding(padding: const EdgeInsets.all(16), child: MicLevelBar(level: l, listening: l < 0.25)));
    }
  });

  testWidgets('start turns on only when everything passed', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 1600);
    addTearDown(tester.view.resetPhysicalSize);
    Future<bool> enabled(DeviceCheckState s) async {
      await tester.pumpWidget(layoutHost(_body(s)));
      await tester.pump(const Duration(milliseconds: 200));
      final b = tester.widget<AppButton>(find.byKey(const ValueKey('dc.start')));
      return b.onPressed != null;
    }

    expect(await enabled(_state(camera: StepStatus.ok, mic: StepStatus.working)), isFalse);
    expect(await enabled(_state(camera: StepStatus.ok, mic: StepStatus.ok)), isFalse, reason: 'full screen missing');
    expect(await enabled(_state(camera: StepStatus.ok, mic: StepStatus.ok, fullscreen: StepStatus.ok, heard: 1)), isTrue);
    expect(await enabled(_state(camera: StepStatus.ok, mic: StepStatus.ok, fullscreen: StepStatus.ok, sending: true)), isFalse);
  });

  // C4: the face part of the camera step, on the web and on a phone
  for (final f in FaceCheck.values) {
    testWidgets('face: ${f.name}', (tester) async {
      await expectNoLayoutErrors(tester, () => _body(_state(camera: StepStatus.ok, mic: StepStatus.ok, fullscreen: StepStatus.ok, heard: 1, face: true, faceCheck: f)));
      await expectNoLayoutErrors(
        tester,
        () => _body(_state(brief: const ProctorBrief(deviceCheck: true, camera: true), web: false, camera: StepStatus.ok, face: true, faceCheck: f),
            web: false),
      );
    });
  }

  testWidgets('face: start waits for one face, never for a device that cannot check', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 1600);
    addTearDown(tester.view.resetPhysicalSize);
    Future<bool> enabled(FaceCheck f) async {
      await tester.pumpWidget(layoutHost(_body(_state(camera: StepStatus.ok, mic: StepStatus.ok, fullscreen: StepStatus.ok, heard: 1, face: true, faceCheck: f))));
      await tester.pump(const Duration(milliseconds: 200));
      return tester.widget<AppButton>(find.byKey(const ValueKey('dc.start'))).onPressed != null;
    }

    expect(await enabled(FaceCheck.loading), isFalse);
    expect(await enabled(FaceCheck.noFace), isFalse);
    expect(await enabled(FaceCheck.manyFaces), isFalse);
    expect(await enabled(FaceCheck.look), isFalse);
    expect(await enabled(FaceCheck.ready), isTrue);
    expect(await enabled(FaceCheck.unavailable), isTrue);
    expect(find.byKey(const ValueKey('dc.face.unavailable')), findsOneWidget);
  });
}
