// PROCTOR_PLAN C3: the sitting's face watch over a FakeFaceProbe, a fake camera and a fake uploader.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_education_app/features/exams/proctor/companion/companion_camera.dart';
import 'package:flutter_education_app/features/exams/proctor/face/face_logic.dart';
import 'package:flutter_education_app/features/exams/proctor/face/face_probe.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_camera.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_evidence.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_session.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_face_probe.dart';

class _FakeCamera implements ProctorCamera {
  _FakeCamera({this.openIssue});
  final ProctorCameraIssue? openIssue;
  bool opened = false;
  bool disposed = false;

  @override
  Object? get webVideo => null;
  int grabs = 0;

  @override
  void Function()? onEnded;

  @override
  Future<void> open() async {
    if (openIssue != null) throw ProctorCameraException(openIssue!);
    opened = true;
  }

  @override
  Widget preview() => const SizedBox.shrink();

  @override
  Future<Uint8List?> grabJpeg({int maxSide = 480}) async {
    grabs++;
    return Uint8List.fromList(const [0xFF, 0xD8, 0xFF, 0xD9]);
  }

  @override
  Future<void> dispose() async => disposed = true;

  void end() => onEnded?.call();
}

/// The phone's link as the camera sees it (companion K11).
class _FakeFeed extends ChangeNotifier implements CompanionFeed {
  CompanionFeedState _state = CompanionFeedState.live;
  final Object _track = Object();

  @override
  CompanionFeedState get state => _state;
  set state(CompanionFeedState v) {
    _state = v;
    notifyListeners();
  }

  @override
  CompanionMedia? get video => _state == CompanionFeedState.live ? CompanionMedia(track: _track) : null;

  @override
  CompanionMedia? get audio => null;

  @override
  double get audioLevel => 0;
}

final _t0 = DateTime.utc(2026, 12, 15, 9);

// a clock that moves 3 s on every read: the photo spacing never gets in the way unless a test means it to
var _clock = _t0;
DateTime _tick() => _clock = _clock.add(const Duration(seconds: 3));

ProctorConfig _config({bool look = true, bool photos = true, int maxPhotos = 20}) => ProctorConfig(
      preset: 'custom',
      cameraRequired: true,
      look: ProctorLook(enabled: look, seconds: 2.0, noFaceSeconds: 2),
      evidence: ProctorEvidence(photos: photos, maxPhotos: maxPhotos),
    );

class _Rig {
  _Rig({ProctorConfig? config, FaceProbeIssue? issue, this.uploadFails = false, DateTime Function()? now}) {
    final cfg = config ?? _config();
    probe = FakeFaceProbe(startIssue: issue);
    session = ProctorSession(
      config: cfg,
      camera: camera,
      probe: probe,
      sink: events.add,
      evidence: EvidenceQueue.of(cfg, (kind, jpeg) async {
        uploads.add(kind);
        return uploadFails ? null : 'attempts/7/ev${uploads.length}.jpg';
      }, now: now ?? _tick),
    );
  }

  final _FakeCamera camera = _FakeCamera();
  late final FakeFaceProbe probe;
  late final ProctorSession session;
  final List<ProctorSessionEvent> events = [];
  final List<String> uploads = [];
  final bool uploadFails;
  int _i = 0;

  /// [seconds] of samples at 2 a second.
  Future<void> push(double seconds, {int faces = 1, double yaw = 0}) async {
    for (var k = 0; k < (seconds * 2).round(); k++) {
      probe.push(FaceSample(
          faces: faces, at: _t0.add(Duration(milliseconds: 500 * _i++)), yaw: faces == 0 ? null : yaw, pitch: faces == 0 ? null : 0));
    }
    await pumpEventQueue();
  }

  /// One look away and back.
  Future<void> look() async {
    await push(3, yaw: 50);
    await push(2);
  }
}

void main() {
  test('a counted look carries its evidence photo', () async {
    final r = _Rig();
    await r.session.start();
    expect(r.session.state.value.status, ProctorFaceStatus.running);
    expect(r.camera.opened, isTrue);
    await r.push(2);
    expect(r.session.state.value.faces, 1);
    await r.look();
    expect(r.events, hasLength(1));
    final e = r.events.single;
    expect(e.kind, FaceEvent.lookingAway);
    expect(e.evidenceKey, 'attempts/7/ev1.jpg');
    expect(e.toJson()['evidence_key'], 'attempts/7/ev1.jpg');
    expect(r.uploads, ['looking_away']);
  });

  test('a failed upload still sends the event, without a photo', () async {
    final r = _Rig(uploadFails: true);
    await r.session.start();
    await r.push(2);
    await r.look();
    expect(r.events.single.kind, FaceEvent.lookingAway);
    expect(r.events.single.evidenceKey, isNull);
    expect(r.events.single.toJson().containsKey('evidence_key'), isFalse);
  });

  test('photos stop at max_photos; the events go on', () async {
    final r = _Rig(config: _config(maxPhotos: 2));
    await r.session.start();
    await r.push(2);
    for (var i = 0; i < 4; i++) {
      await r.look();
    }
    expect(r.events, hasLength(4));
    expect(r.uploads, hasLength(2));
    expect(r.events.where((e) => e.evidenceKey != null), hasLength(2));
  });

  test('photos keep the engine spacing of 2 s', () async {
    var now = _t0;
    final cfg = _config();
    final ev = EvidenceQueue.of(cfg, (kind, jpeg) async => 'k', now: () => now);
    final cam = _FakeCamera();
    expect(await ev.capture('no_face', cam), 'k');
    now = now.add(const Duration(seconds: 1));
    expect(await ev.capture('looking_away', cam), isNull);
    now = now.add(const Duration(seconds: 1));
    expect(await ev.capture('looking_away', cam), 'k');
    expect(await ev.capture('camera_off', cam), isNull, reason: 'only counted face events get a photo');
  });

  test('photos off in the frozen options: no grab, no upload', () async {
    final r = _Rig(config: _config(photos: false));
    await r.session.start();
    await r.push(2);
    await r.look();
    expect(r.events.single.evidenceKey, isNull);
    expect(r.camera.grabs, 0);
    expect(r.uploads, isEmpty);
  });

  test('an unsupported probe sends one proctoring_unavailable', () async {
    final r = _Rig(issue: FaceProbeIssue.unsupported);
    await r.session.start();
    await r.session.start();
    expect(r.events.map((e) => e.kind), [FaceEvent.unavailable]);
    expect(r.events.single.meta, {'reason': 'unsupported'});
    expect(r.session.state.value.status, ProctorFaceStatus.unavailable);
  });

  test('a camera that does not open is unavailable, once', () async {
    final cam = _FakeCamera(openIssue: ProctorCameraIssue.denied);
    final events = <ProctorSessionEvent>[];
    final s = ProctorSession(config: _config(), camera: cam, probe: FakeFaceProbe(), sink: events.add);
    await s.start();
    expect(events.map((e) => e.meta['reason']), ['camera_denied']);
  });

  test('the camera ending sends camera_off once, and the face rules stop', () async {
    final r = _Rig();
    await r.session.start();
    await r.push(2);
    r.camera.end();
    r.camera.end();
    await r.push(6, faces: 0);
    expect(r.events.map((e) => e.kind), [FaceEvent.cameraOff]);
    expect(r.session.state.value.status, ProctorFaceStatus.cameraLost);
  });

  test('no camera in the options: the session does nothing', () async {
    final r = _Rig(config: const ProctorConfig(preset: 'standard'));
    await r.session.start();
    expect(r.camera.opened, isFalse);
    expect(r.probe.started, isFalse);
    expect(r.session.state.value.status, ProctorFaceStatus.off);
  });

  test('stop releases the probe and the camera', () async {
    final r = _Rig();
    await r.session.start();
    await r.session.stop();
    expect(r.probe.stopped, isTrue);
    expect(r.camera.disposed, isTrue);
  });

  test('calibrate: exactly one face in each sample, else null', () async {
    final ok = StreamController<FaceSample>();
    final f1 = calibrateFrom(ok.stream, count: 3);
    for (var i = 0; i < 3; i++) {
      ok.add(FaceSample(faces: 1, at: _t0, yaw: 12, pitch: -6));
    }
    final cal = await f1;
    expect(cal!.yaw, 12);
    expect(cal.pitch, -6);
    await ok.close();

    final two = StreamController<FaceSample>();
    final f2 = calibrateFrom(two.stream, count: 3);
    two
      ..add(FaceSample(faces: 1, at: _t0, yaw: 0, pitch: 0))
      ..add(FaceSample(faces: 2, at: _t0, yaw: 0, pitch: 0));
    expect(await f2, isNull);
    await two.close();
  });
  // ── companion K11: the phone as the camera ──

  group('the phone as the camera', () {
    late _FakeFeed feed;
    late FakeFaceProbe probe;
    late ProctorSession session;
    late List<ProctorSessionEvent> events;
    var i = 0;

    Future<void> push(double seconds, {int faces = 1}) async {
      for (var k = 0; k < (seconds * 2).round(); k++) {
        probe.push(FaceSample(faces: faces, at: _t0.add(Duration(milliseconds: 500 * i++)), yaw: faces == 0 ? null : 0, pitch: faces == 0 ? null : 0));
      }
      await pumpEventQueue();
    }

    setUp(() async {
      feed = _FakeFeed();
      probe = FakeFaceProbe();
      events = [];
      final cfg = _config(photos: false);
      session = ProctorSession(
        config: cfg,
        camera: CompanionProctorCamera(feed, backend: FakeCompanionFrameBackend()),
        probe: probe,
        sink: events.add,
      );
      await session.start();
    });

    tearDown(() async {
      await session.stop();
      session.dispose();
    });

    test('a soft loss pauses the face rules: no no_face, however long, and the state says reconnecting', () async {
      expect(session.viaCompanion, isTrue);
      expect(session.state.value.status, ProctorFaceStatus.running);
      await push(1);
      feed.state = CompanionFeedState.lost;
      await pumpEventQueue();
      expect(session.state.value.status, ProctorFaceStatus.reconnecting);
      // a frozen or black picture while the phone is away
      await push(10, faces: 0);
      expect(events, isEmpty);
      feed.state = CompanionFeedState.live;
      await pumpEventQueue();
      expect(session.state.value.status, ProctorFaceStatus.running);
      // back: the rules start over (the pause never adds up), and still count a real absence afterwards
      await push(1, faces: 0);
      expect(events, isEmpty);
      await push(4, faces: 0);
      expect(events.map((e) => e.kind), contains(FaceEvent.noFace));
    });

    test('the link ending stops the rules with no camera_off: the server counts the phone itself', () async {
      feed.state = CompanionFeedState.ended;
      await pumpEventQueue();
      await push(6, faces: 0);
      expect(events, isEmpty);
      expect(session.state.value.status, ProctorFaceStatus.cameraLost);
    });
  });

  test('softLoss pauses the rules on a built-in camera too, and nothing is sent meanwhile', () async {
    final r = _Rig();
    await r.session.start();
    expect(r.session.viaCompanion, isFalse);
    r.session.softLoss(true);
    await r.push(6, faces: 0);
    expect(r.events, isEmpty);
    r.session.softLoss(false);
    expect(r.session.state.value.status, ProctorFaceStatus.running);
  });
}
