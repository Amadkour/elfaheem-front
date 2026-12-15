// The phone as the exam's camera and microphone (COMPANION K10, plan §4.5): a fake feed and a fake backend stand for
// the viewer room and the platform. A phone that drops is a soft loss (no camera-ended, no frames, the picture comes
// back on the new track); only an ended link ends the camera / fails the microphone.
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:flutter_education_app/features/exams/proctor/companion/companion_camera.dart';
import 'package:flutter_education_app/features/exams/proctor/companion/companion_mic.dart';
import 'package:flutter_education_app/features/exams/proctor/companion/exam_companion_link.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_camera.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_mic.dart';
import 'package:flutter_education_app/features/live/companion/companion_core.dart' show CompanionStatus;
import 'package:flutter_education_app/features/live/companion/companion_health.dart' show CompanionLinkLevel;
import 'package:flutter_test/flutter_test.dart';

class _Feed extends ChangeNotifier implements CompanionFeed {
  CompanionFeedState _state = CompanionFeedState.waiting;
  CompanionMedia? _video;
  CompanionMedia? _audio;
  double level = 0;

  void set(CompanionFeedState s, {Object? video, Object? audio}) {
    _state = s;
    if (video != null) _video = CompanionMedia(track: video);
    if (audio != null) _audio = CompanionMedia(track: audio);
    notifyListeners();
  }

  @override
  CompanionFeedState get state => _state;
  @override
  CompanionMedia? get video => _video;
  @override
  CompanionMedia? get audio => _audio;
  @override
  double get audioLevel => level;
}

class _Meter implements CompanionLevelMeter {
  double db = -90;
  final List<Object> attached = [];
  bool disposed = false;

  @override
  Future<void> attach(CompanionMedia media) async => attached.add(media.track);
  @override
  double? readDb() => db;
  @override
  Future<void> dispose() async => disposed = true;
}

void main() {
  group('camera', () {
    test('opens once the phone picture arrives', () async {
      final feed = _Feed();
      final backend = FakeCompanionFrameBackend(frame: Uint8List.fromList([1, 2, 3]));
      final cam = CompanionProctorCamera(feed, backend: backend);
      final opening = cam.open();
      await Future<void>.delayed(Duration.zero);
      feed.set(CompanionFeedState.live, video: 'track-1');
      await opening;
      expect(backend.attached, ['track-1']);
      expect(await cam.grabJpeg(), [1, 2, 3]);
      expect(cam.webVideo, isNull);
    });

    test('soft loss vs ended: a drop pauses, only the end ends', () async {
      final feed = _Feed()..set(CompanionFeedState.live, video: 'track-1');
      final backend = FakeCompanionFrameBackend(frame: Uint8List.fromList([9]));
      final cam = CompanionProctorCamera(feed, backend: backend);
      var ended = 0;
      final soft = <bool>[];
      cam.onEnded = () => ended++;
      cam.onSoftLoss = soft.add;
      await cam.open();

      feed.set(CompanionFeedState.lost);
      expect(cam.reconnecting, isTrue);
      expect(soft, [true]);
      expect(ended, 0, reason: 'a lost phone is not a camera that ended');
      expect(await cam.grabJpeg(), isNull, reason: 'no frame while the picture is frozen (no no_face)');
      feed.set(CompanionFeedState.lost);
      expect(soft, [true], reason: 'told once per loss');

      feed.set(CompanionFeedState.live, video: 'track-2');
      await Future<void>.delayed(Duration.zero);
      expect(cam.reconnecting, isFalse);
      expect(soft, [true, false]);
      expect(backend.attached, ['track-1', 'track-2'], reason: 'the phone republished after the resume');
      expect(await cam.grabJpeg(), [9]);

      feed.set(CompanionFeedState.ended);
      feed.set(CompanionFeedState.ended);
      expect(ended, 1);
      expect(await cam.grabJpeg(), isNull);
      await cam.dispose();
      expect(backend.disposed, isTrue);
    });

    test('a phone that never comes, or a link already ended, is a camera problem', () async {
      final waiting = CompanionProctorCamera(_Feed(), backend: FakeCompanionFrameBackend(), waitFor: const Duration(milliseconds: 20));
      await expectLater(waiting.open(),
          throwsA(isA<ProctorCameraException>().having((e) => e.detail, 'detail', 'companion_not_connected')));
      final ended = _Feed()..set(CompanionFeedState.ended);
      await expectLater(CompanionProctorCamera(ended, backend: FakeCompanionFrameBackend()).open(), throwsA(isA<ProctorCameraException>()));
      final late = _Feed();
      final opening = CompanionProctorCamera(late, backend: FakeCompanionFrameBackend()).open();
      late.set(CompanionFeedState.ended);
      await expectLater(opening, throwsA(isA<ProctorCameraException>().having((e) => e.detail, 'detail', 'companion_ended')));
    });
  });

  group('microphone', () {
    test('samples while live, none while lost, an error once ended', () async {
      final feed = _Feed()..set(CompanionFeedState.live, audio: 'a-1');
      final meter = _Meter();
      final mic = CompanionProctorMic(feed, meter: meter, every: const Duration(hours: 1));
      final got = <MicSample>[];
      final errors = <Object>[];
      final sub = (await mic.start()).listen(got.add, onError: errors.add);
      expect(meter.attached, ['a-1']);
      meter.db = -20;
      mic.tick();
      feed.set(CompanionFeedState.lost);
      mic.tick();
      feed.set(CompanionFeedState.live, audio: 'a-2');
      mic.tick();
      await Future<void>.delayed(Duration.zero);
      expect(got.map((s) => s.db), [-20, -20]);
      expect(got.first.level, closeTo(dbToLevel(-20), 1e-9));
      expect(meter.attached, ['a-1', 'a-2']);
      feed.set(CompanionFeedState.ended);
      mic.tick();
      await Future<void>.delayed(Duration.zero);
      expect(got, hasLength(2));
      expect(errors.single, isA<ProctorMicException>());
      await sub.cancel();
      await mic.stop();
      expect(meter.disposed, isTrue);
    });

    test('a phone without sound is a microphone that failed', () async {
      final mic = CompanionProctorMic(_Feed(), meter: _Meter(), waitFor: const Duration(milliseconds: 20));
      await expectLater(mic.start(), throwsA(isA<ProctorMicException>().having((e) => e.issue, 'issue', ProctorMicIssue.failed)));
    });

    test('levels: float samples and LiveKit levels in dBFS', () {
      expect(floatSamplesDb(const []), -90);
      expect(floatSamplesDb(List.filled(64, 0.0)), -90);
      expect(floatSamplesDb(List.filled(64, 1.0)), closeTo(0, 1e-9));
      expect(floatSamplesDb(List.filled(64, 0.5)), closeTo(-6.02, 0.01));
      expect(audioLevelDb(0), -90);
      expect(audioLevelDb(1), closeTo(0, 1e-9));
      expect(audioLevelDb(0.1), closeTo(-20, 1e-9));
    });
  });

  group('the link', () {
    CompanionFeedState st({CompanionStatus? status, bool closed = false, bool phone = true, bool v = true, bool a = true, bool wasLive = false}) =>
        companionFeedStateOf(
            status: status, closed: closed, phoneInRoom: phone, hasVideo: v, hasAudio: a, wantCamera: true, wantMic: true, wasLive: wasLive);

    test('feed state from the row and the room', () {
      expect(st(status: CompanionStatus.active), CompanionFeedState.live);
      expect(st(status: CompanionStatus.active, a: false), CompanionFeedState.waiting, reason: 'every asked track must arrive');
      expect(st(status: CompanionStatus.pending, phone: false), CompanionFeedState.waiting);
      expect(st(status: CompanionStatus.lost, phone: false), CompanionFeedState.lost);
      expect(st(status: CompanionStatus.active, phone: false, wasLive: true), CompanionFeedState.lost, reason: 'the room saw it go first');
      for (final s in [CompanionStatus.ended, CompanionStatus.expired, CompanionStatus.declined]) {
        expect(st(status: s), CompanionFeedState.ended, reason: s.name);
      }
      expect(st(status: CompanionStatus.active, closed: true), CompanionFeedState.ended);
      expect(
          companionFeedStateOf(
              status: CompanionStatus.active,
              closed: false,
              phoneInRoom: true,
              hasVideo: true,
              hasAudio: false,
              wantCamera: true,
              wantMic: false,
              wasLive: false),
          CompanionFeedState.live,
          reason: 'camera only');
    });

    test('health: the round trip must stay under 800 ms', () {
      PhoneLinkHealth h(CompanionFeedState s, {int? rtt, CompanionLinkLevel l = CompanionLinkLevel.good}) =>
          phoneLinkHealthOf(state: s, rttMs: rtt, level: l);
      expect(h(CompanionFeedState.live, rtt: 120), PhoneLinkHealth.good);
      expect(h(CompanionFeedState.live, rtt: kPhoneRttLimitMs), PhoneLinkHealth.slow);
      expect(h(CompanionFeedState.live), PhoneLinkHealth.waiting, reason: 'no pong yet');
      expect(h(CompanionFeedState.live, rtt: 100, l: CompanionLinkLevel.weak), PhoneLinkHealth.slow);
      expect(h(CompanionFeedState.live, rtt: 100, l: CompanionLinkLevel.lost), PhoneLinkHealth.lost);
      expect(h(CompanionFeedState.live, rtt: 100, l: CompanionLinkLevel.reconnecting), PhoneLinkHealth.lost);
      expect(h(CompanionFeedState.lost, rtt: 100), PhoneLinkHealth.lost);
      expect(h(CompanionFeedState.ended, rtt: 100), PhoneLinkHealth.ended);
      expect(h(CompanionFeedState.waiting), PhoneLinkHealth.waiting);
    });
  });
}
