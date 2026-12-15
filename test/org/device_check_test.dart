// The device check's pure rules (PROCTOR_PLAN B6): which steps an exam needs, exemptions, the microphone hold, "start"
// and the missing list, the problems mapped from the platform's refusals, the PCM level maths.
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/proctor/companion/companion_camera.dart';
import 'package:flutter_education_app/features/exams/proctor/companion/exam_companion.dart' show deviceCheckVia;
import 'package:flutter_education_app/features/exams/proctor/companion/exam_companion_link.dart' show PhoneLinkHealth;
import 'package:flutter_education_app/features/exams/proctor/proctor_api.dart' show deviceCheckBody;
import 'package:flutter_education_app/features/exams/proctor/device_check.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_camera.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_mic.dart';
import 'package:flutter_test/flutter_test.dart';

const _brief = ProctorBrief(deviceCheck: true, camera: true, mic: true, fullscreen: true);
const _phoneBrief = ProctorBrief(deviceCheck: true, camera: true, mic: true, companion: true, companionKnown: true);

class _Feed extends ChangeNotifier implements CompanionFeed {
  @override
  CompanionFeedState get state => CompanionFeedState.live;
  @override
  CompanionMedia? get video => null;
  @override
  CompanionMedia? get audio => null;
  @override
  double get audioLevel => 0;
}

void main() {
  setUp(() => AppConfig.lang = 'ar');

  group('needs', () {
    test('a browser asks for all three, a phone never for full screen', () {
      expect(DeviceNeeds.of(_brief, web: true).steps, [DeviceStep.permissions, DeviceStep.camera, DeviceStep.mic, DeviceStep.fullscreen]);
      expect(DeviceNeeds.of(_brief).steps, [DeviceStep.permissions, DeviceStep.camera, DeviceStep.mic]);
    });

    test('an exemption removes its step; none left means nothing to pass', () {
      final n = DeviceNeeds.of(_brief, exempt: {'camera'}, web: true);
      expect(n.camera, isFalse);
      expect(n.steps, [DeviceStep.permissions, DeviceStep.mic, DeviceStep.fullscreen]);
      final none = DeviceNeeds.of(_brief, exempt: {'camera', 'mic', 'fullscreen'}, web: true);
      expect(none.any, isFalse);
      expect(DeviceCheckState(needs: none).canStart, isTrue);
    });

    test('an older engine (no brief) needs nothing', () {
      expect(DeviceNeeds.of(ProctorBrief.none).any, isFalse);
    });
  });

  group('state', () {
    final needs = DeviceNeeds.of(_brief, web: true);

    test('start waits for every required step', () {
      var s = DeviceCheckState(needs: needs);
      expect(s.canStart, isFalse);
      expect(s.missing, ['camera', 'mic']);
      s = s.copyWith(camera: StepStatus.ok, mic: StepStatus.ok);
      expect(s.allPassed, isFalse, reason: 'full screen still missing');
      expect(s.current, DeviceStep.fullscreen);
      s = s.copyWith(fullscreen: StepStatus.ok);
      expect(s.canStart, isTrue);
      expect(s.current, isNull);
      expect(s.copyWith(sending: true).canStart, isFalse);
    });

    test('the face part (C4): one face and the pose, or honestly not available here', () {
      expect(DeviceNeeds.of(_brief, face: true).face, isTrue);
      expect(DeviceNeeds.of(_brief, face: true, exempt: {'camera'}).face, isFalse, reason: 'no camera, no face');
      expect(DeviceNeeds.of(_brief).face, isFalse);
      expect(DeviceNeeds.of(_brief, face: true).steps, [DeviceStep.permissions, DeviceStep.camera, DeviceStep.mic], reason: 'not a step of its own');
      final s = DeviceCheckState(needs: DeviceNeeds.of(_brief, face: true)).copyWith(camera: StepStatus.ok, mic: StepStatus.ok);
      expect(s.face, FaceCheck.loading);
      expect(s.canStart, isFalse);
      expect(s.missing, ['face']);
      expect(s.current, DeviceStep.camera);
      for (final f in [FaceCheck.noFace, FaceCheck.manyFaces, FaceCheck.look]) {
        expect(s.copyWith(face: f).canStart, isFalse, reason: f.name);
      }
      expect(s.copyWith(face: FaceCheck.ready).canStart, isTrue);
      expect(s.copyWith(face: FaceCheck.unavailable).canStart, isTrue, reason: 'never blocks a device that cannot check');
      expect(s.copyWith(face: FaceCheck.ready).current, isNull);
      expect([faceCheckOf(0), faceCheckOf(1), faceCheckOf(3)], [FaceCheck.noFace, FaceCheck.look, FaceCheck.manyFaces]);
      final pass = DeviceCheckPass('tok', expiresIn: 600, faceUnavailable: true);
      expect(pass.validAt(DateTime.now()), isTrue);
      expect((pass.calibration, pass.startPhoto), (null, null));
    });

    test('a step the exam does not need reads as skipped', () {
      final s = DeviceCheckState(needs: DeviceNeeds.of(_brief, exempt: {'mic'}));
      expect(s.statusOf(DeviceStep.mic), StepStatus.skipped);
      expect(s.statusOf(DeviceStep.fullscreen), StepStatus.skipped);
      expect(s.missing, ['camera']);
    });

    test('permissions: waiting, working, ok, failed', () {
      final base = DeviceCheckState(needs: DeviceNeeds.of(_brief));
      expect(base.permissions, StepStatus.waiting);
      expect(base.copyWith(camera: StepStatus.working).permissions, StepStatus.working);
      expect(base.copyWith(camera: StepStatus.ok, mic: StepStatus.working).permissions, StepStatus.working);
      expect(base.copyWith(camera: StepStatus.ok, mic: StepStatus.ok).permissions, StepStatus.ok);
      expect(base.copyWith(camera: StepStatus.failed, cameraProblem: DeviceProblem.cameraBlocked).permissions, StepStatus.failed);
      // a camera that is merely busy is not a permission problem
      expect(base.copyWith(camera: StepStatus.failed, cameraProblem: DeviceProblem.cameraInUse, mic: StepStatus.ok).permissions, StepStatus.ok);
    });

    test('copyWith can clear a problem', () {
      final s = DeviceCheckState(needs: needs).copyWith(cameraProblem: DeviceProblem.cameraNone);
      expect(s.cameraProblem, DeviceProblem.cameraNone);
      expect(s.copyWith(cameraProblem: null).cameraProblem, isNull);
      expect(s.copyWith(level: 0.5).cameraProblem, DeviceProblem.cameraNone);
    });
  });

  group('MicHold', () {
    test('passes after one second above the floor, in total', () {
      final h = MicHold();
      var t = DateTime(2026, 1, 1);
      h.add(-30, t);
      for (var i = 0; i < 9; i++) {
        t = t.add(const Duration(milliseconds: 100));
        expect(h.add(-30, t), isFalse);
      }
      t = t.add(const Duration(milliseconds: 100));
      expect(h.add(-30, t), isTrue);
      expect(h.passed, isTrue);
      expect(h.progress, 1);
    });

    test('a quiet room never passes; a pause does not undo what was heard', () {
      final quiet = MicHold();
      var t = DateTime(2026, 1, 1);
      for (var i = 0; i < 100; i++) {
        t = t.add(const Duration(milliseconds: 50));
        quiet.add(-70, t);
      }
      expect(quiet.passed, isFalse);
      expect(quiet.progress, 0);

      final h = MicHold();
      t = DateTime(2026, 1, 1);
      h.add(-30, t);
      for (var i = 0; i < 6; i++) {
        t = t.add(const Duration(milliseconds: 100));
        h.add(-30, t);
      }
      t = t.add(const Duration(milliseconds: 100));
      h.add(-80, t);
      expect(h.progress, closeTo(0.6, 0.01));
      for (var i = 0; i < 5; i++) {
        t = t.add(const Duration(milliseconds: 100));
        h.add(-30, t);
      }
      expect(h.passed, isTrue);
    });

    test('a long gap between samples counts at most 250 ms', () {
      final h = MicHold();
      final t = DateTime(2026, 1, 1);
      h.add(-30, t);
      h.add(-30, t.add(const Duration(seconds: 30)));
      expect(h.passed, isFalse);
    });

    test('peak level is kept for the server', () {
      final h = MicHold();
      final t = DateTime(2026, 1, 1);
      h.add(-50, t);
      h.add(-22, t.add(const Duration(milliseconds: 50)));
      h.add(-40, t.add(const Duration(milliseconds: 100)));
      expect(h.peakDb, -22);
    });
  });

  group('problems', () {
    test('platform refusals map to a plain problem with a fix', () {
      expect(cameraProblemOf(ProctorCameraIssue.noCamera), DeviceProblem.cameraNone);
      expect(cameraProblemOf(ProctorCameraIssue.unsupported), DeviceProblem.cameraInsecure);
      expect(cameraProblemOf(ProctorCameraIssue.inUse), DeviceProblem.cameraInUse);
      expect(micProblemOf(ProctorMicIssue.blocked), DeviceProblem.micBlocked);
      expect(problemNeedsSettings(DeviceProblem.cameraBlocked), isTrue);
      expect(problemNeedsSettings(DeviceProblem.cameraDenied), isFalse);
      expect(problemIsFinal(DeviceProblem.cameraNone), isTrue);
      expect(problemIsFinal(DeviceProblem.cameraInUse), isFalse);
    });

    test('every problem has words in both languages, and a blocked one differs by web / app', () {
      for (final lang in ['ar', 'en']) {
        AppConfig.lang = lang;
        for (final p in DeviceProblem.values) {
          final (title, fix) = deviceProblemText(p, web: false);
          expect(title, isNotEmpty);
          expect(fix, isNotEmpty);
          expect(title.startsWith('dc_'), isFalse, reason: '$p has no text');
        }
        expect(deviceProblemText(DeviceProblem.cameraBlocked, web: true).$2, isNot(deviceProblemText(DeviceProblem.cameraBlocked, web: false).$2));
      }
    });

    test('every word has both languages', () {
      for (final e in kDeviceCheckWords.entries) {
        expect(e.value.$1.trim(), isNotEmpty, reason: e.key);
        expect(e.value.$2.trim(), isNotEmpty, reason: e.key);
      }
    });
  });

  group('pcm and frames', () {
    test('silence is -90 dB, a full-scale wave about 0 dB, half scale about -6 dB', () {
      expect(pcm16Db(Uint8List(0)), -90);
      expect(pcm16Db(Uint8List(64)), -90);
      Uint8List wave(int v) {
        final d = ByteData(200);
        for (var i = 0; i < 100; i++) {
          d.setInt16(i * 2, i.isEven ? v : -v, Endian.little);
        }
        return d.buffer.asUint8List();
      }

      expect(pcm16Db(wave(32767)), closeTo(0, 0.1));
      expect(pcm16Db(wave(16384)), closeTo(-6, 0.1));
    });

    test('the level maps -60..0 dB onto 0..1', () {
      expect(dbToLevel(-90), 0);
      expect(dbToLevel(-60), 0);
      expect(dbToLevel(-30), 0.5);
      expect(dbToLevel(0), 1);
      expect(dbToLevel(6), 1);
    });

    test('a frame is scaled to the long side and never up', () {
      expect(proctorFrameSize(640, 480, 480), (480, 360));
      expect(proctorFrameSize(480, 640, 480), (360, 480));
      expect(proctorFrameSize(320, 240, 480), (320, 240));
    });
  });

  // COMPANION K10: the phone instead of this computer's camera / microphone
  group('the phone instead', () {
    final needs = DeviceNeeds.of(_phoneBrief);
    final base = DeviceCheckState(needs: needs);

    test('offered only on a computer, by an engine and an exam that allow it, with the switch on', () {
      expect(phoneOfferedFor(_phoneBrief, onPhone: false), isTrue);
      expect(phoneOfferedFor(_phoneBrief, onPhone: true), isFalse, reason: 'a phone is never offered its own phone');
      expect(phoneOfferedFor(_phoneBrief, onPhone: false, disabled: const [kExamCompanionFeatureKey]), isFalse);
      expect(phoneOfferedFor(const ProctorBrief(camera: true, companionKnown: true), onPhone: false), isFalse, reason: 'the exam does not allow it');
      expect(phoneOfferedFor(const ProctorBrief(camera: true, companion: true), onPhone: false), isFalse, reason: 'an older engine');
    });

    test('the choice shows for the final problems at once', () {
      for (final p in [DeviceProblem.cameraNone, DeviceProblem.cameraInsecure]) {
        expect(phoneChoiceFor(base.copyWith(camera: StepStatus.failed, cameraProblem: p, cameraTries: 1)), (true, false), reason: p.name);
      }
      expect(phoneChoiceFor(base.copyWith(mic: StepStatus.failed, micProblem: DeviceProblem.micNone, micTries: 1)), (false, true));
      expect(
          phoneChoiceFor(base.copyWith(
              camera: StepStatus.failed, cameraProblem: DeviceProblem.cameraNone, mic: StepStatus.failed, micProblem: DeviceProblem.micNone)),
          (true, true));
    });

    test('in use / blocked: only after the second try; a refusal never', () {
      for (final p in [DeviceProblem.cameraInUse, DeviceProblem.cameraBlocked]) {
        final s = base.copyWith(camera: StepStatus.failed, cameraProblem: p, cameraTries: 1);
        expect(phoneChoiceFor(s), (false, false), reason: '${p.name} once');
        expect(phoneChoiceFor(s.copyWith(cameraTries: 2)), (true, false), reason: '${p.name} twice');
      }
      expect(phoneChoiceFor(base.copyWith(camera: StepStatus.failed, cameraProblem: DeviceProblem.cameraDenied, cameraTries: 5)), (false, false));
      expect(phoneChoiceFor(base.copyWith(mic: StepStatus.failed, micProblem: DeviceProblem.micFailed, micTries: 2)), (false, true));
      expect(phoneChoiceFor(base.copyWith(camera: StepStatus.ok, mic: StepStatus.working)), (false, false));
    });

    test('a microphone refused or blocked offers the phone at once, with the camera too when both fail', () {
      for (final p in [DeviceProblem.micDenied, DeviceProblem.micBlocked, DeviceProblem.micNone]) {
        final s = base.copyWith(camera: StepStatus.ok, mic: StepStatus.failed, micProblem: p, micTries: 1);
        expect(phoneChoiceFor(s), (false, true), reason: p.name);
        expect(phoneSourcesFor(s), (false, true), reason: '${p.name}: the working camera stays here');
      }
      // the camera is refused (never offered on its own) and the microphone too: one tap takes both from the phone
      final both = base.copyWith(
          camera: StepStatus.failed, cameraProblem: DeviceProblem.cameraDenied, mic: StepStatus.failed, micProblem: DeviceProblem.micDenied);
      expect(phoneChoiceFor(both), (false, true));
      expect(phoneSourcesFor(both), (true, true));
      // no camera and a blocked microphone: both
      expect(
          phoneSourcesFor(base.copyWith(
              camera: StepStatus.failed, cameraProblem: DeviceProblem.cameraNone, mic: StepStatus.failed, micProblem: DeviceProblem.micBlocked)),
          (true, true));
      // a microphone still being checked is not taken from the phone
      expect(phoneSourcesFor(base.copyWith(camera: StepStatus.failed, cameraProblem: DeviceProblem.cameraNone, mic: StepStatus.working)), (true, false));
      expect(phoneSourcesFor(base.copyWith(camera: StepStatus.ok, mic: StepStatus.ok)), (false, false));
    });

    test('both from the phone: the start opens once the phone link is good', () {
      final s = base.copyWith(camera: StepStatus.ok, mic: StepStatus.ok, cameraViaPhone: true, micViaPhone: true, phoneRttMs: 90);
      expect(s.copyWith(phoneLink: PhoneLinkHealth.waiting).canStart, isFalse);
      expect(s.copyWith(phoneLink: PhoneLinkHealth.good).canStart, isTrue);
      final via = deviceCheckVia(deviceCheckBody(platform: 'web', deviceId: 'web-1', cameraOk: false, micOk: false), linkId: 5, camera: true, mic: true);
      expect(via['camera'], {'ok': true, 'via': 'companion', 'link_id': 5});
      expect(via['mic'], {'ok': true, 'via': 'companion', 'link_id': 5});
    });

    test('a phone that ended brings the choice back', () {
      final s = base.copyWith(cameraViaPhone: true, camera: StepStatus.failed, cameraProblem: DeviceProblem.cameraEnded);
      expect(phoneChoiceFor(s), (true, false));
      expect(phoneChoiceFor(base.copyWith(micViaPhone: true, mic: StepStatus.failed, micProblem: DeviceProblem.micFailed)), (false, true));
    });

    test('start with the phone also waits for a good link', () {
      final ok = base.copyWith(camera: StepStatus.ok, mic: StepStatus.ok);
      expect(ok.canStart, isTrue, reason: 'no phone, nothing to wait for');
      final phone = ok.copyWith(cameraViaPhone: true, phoneRttMs: 120);
      expect(phone.usesPhone, isTrue);
      for (final h in PhoneLinkHealth.values) {
        expect(phone.copyWith(phoneLink: h).canStart, h == PhoneLinkHealth.good, reason: h.name);
      }
      expect(phone.copyWith(phoneLink: PhoneLinkHealth.good).missing, isEmpty);
      expect(phone.copyWith(phoneRttMs: null).phoneRttMs, isNull);
      expect(phone.copyWith(level: 1).phoneRttMs, 120);
    });

    test('the body says the camera / microphone come from the phone', () {
      final b = deviceCheckBody(platform: 'web', deviceId: 'web-1', cameraOk: true, micOk: true, levelDb: -20);
      final via = deviceCheckVia(b, linkId: 901, camera: true);
      expect(via['camera'], {'ok': true, 'via': 'companion', 'link_id': 901});
      expect(via['mic'], {'ok': true, 'level_db': -20.0});
      expect(b['camera'], {'ok': true}, reason: 'a copy');
    });

    test('the pass carries the link to the sitting', () {
      final feed = _Feed();
      final pass = DeviceCheckPass('tok', expiresIn: 600, companion: feed, companionLinkId: 901, cameraViaCompanion: true);
      expect(pass.viaCompanion, isTrue);
      expect(identical(pass.companion, feed), isTrue);
      expect(DeviceCheckPass('tok', expiresIn: 600).viaCompanion, isFalse);
      expect(DeviceCheckPass('tok', expiresIn: 600, companion: feed, companionLinkId: 901).viaCompanion, isFalse, reason: 'no sensor named');
    });
  });
}
