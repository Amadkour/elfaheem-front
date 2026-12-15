// lib/features/exams/proctor/companion/companion_camera.dart
//
// The phone's camera as the exam hall's camera (plan §4.5, choice B): the remote LiveKit video track of the phone,
// seen through the laptop's viewer room (exam_companion_link.dart), dressed as a [ProctorCamera] so the device check,
// the face probe and the evidence photos run unchanged.
//   - Web: its own <video playsinline muted> fed by `MediaStream([jsTrack])`; [webVideo] returns it, so the MediaPipe
//     face pipeline reads it like a built-in camera; a frame is the same canvas code.
//   - Desktop app: an RTCVideoRenderer on the remote stream and `captureFrame()` on the remote track (the plugin finds
//     a remote track through its peer connections). The desktop face probe is the stub, as with a built-in camera.
//
// A phone that DROPS is not a camera that ended: [onEnded] fires only when the link ends; a loss is a soft state
// ([reconnecting], [onSoftLoss]) during which no frame is taken, so the face rules pause instead of reporting no face.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'package:flutter_education_app/features/exams/proctor/proctor_camera.dart';

import 'package:flutter_education_app/features/exams/proctor/companion/companion_camera_native.dart'
    if (dart.library.js_interop) 'package:flutter_education_app/features/exams/proctor/companion/companion_camera_web.dart' as impl;

/// Where the phone's media stands, as the camera and the microphone see it.
enum CompanionFeedState {
  /// Not paired yet, or paired and the tracks are not here yet.
  waiting,

  /// The phone is in the room and its tracks arrive.
  live,

  /// The phone dropped and may come back (soft: no `no_face`, no camera-ended).
  lost,

  /// The link ended for good: only a new link brings the phone back.
  ended,
}

/// One remote track of the phone: the flutter_webrtc track, its stream (for a renderer) and LiveKit's cid.
class CompanionMedia {
  const CompanionMedia({required this.track, this.stream, this.cid = ''});

  /// A flutter_webrtc `MediaStreamTrack`.
  final Object track;

  /// A flutter_webrtc `MediaStream` holding [track] (null when the SDK gave none).
  final Object? stream;
  final String cid;
}

/// What the camera and the microphone read from the phone's link. [ExamCompanionSession] is the real one; tests hand
/// a fake.
abstract class CompanionFeed implements Listenable {
  CompanionFeedState get state;
  CompanionMedia? get video;
  CompanionMedia? get audio;

  /// LiveKit's speaking level of the phone, 0...1 (the desktop app's microphone meter).
  double get audioLevel;
}

/// The platform part: draws [CompanionMedia] and takes one JPEG from it.
abstract class CompanionFrameBackend {
  Future<void> attach(CompanionMedia media);
  Widget preview();
  Future<Uint8List?> grabJpeg({int maxSide = 480});

  /// Web: the <video> element (a `web.HTMLVideoElement`) for the face probe; null elsewhere.
  Object? get webVideo;
  Future<void> dispose();
}

CompanionFrameBackend createCompanionFrameBackend() => impl.createCompanionFrameBackend();

class CompanionProctorCamera implements ProctorCamera {
  CompanionProctorCamera(this.feed, {CompanionFrameBackend? backend, this.waitFor = const Duration(seconds: 15)})
      : _backend = backend ?? createCompanionFrameBackend();

  final CompanionFeed feed;
  final CompanionFrameBackend _backend;

  /// How long [open] waits for the phone's picture.
  final Duration waitFor;

  @override
  void Function()? onEnded;

  /// The phone dropped (true) or came back (false). The sitting pauses its face rules meanwhile.
  void Function(bool lost)? onSoftLoss;

  bool _lost = false;
  bool _ended = false;
  bool _open = false;
  bool _disposed = false;
  Object? _attached;

  /// The phone dropped and the picture is frozen; it may come back.
  bool get reconnecting => _lost;

  @override
  Object? get webVideo => _backend.webVideo;

  @override
  Future<void> open() async {
    if (feed.state == CompanionFeedState.ended) throw const ProctorCameraException(ProctorCameraIssue.inUse, 'companion_ended');
    if (!_hasPicture) {
      final ready = Completer<void>();
      void check() {
        if (ready.isCompleted) return;
        if (_hasPicture) {
          ready.complete();
        } else if (feed.state == CompanionFeedState.ended) {
          ready.completeError(const ProctorCameraException(ProctorCameraIssue.inUse, 'companion_ended'));
        }
      }

      feed.addListener(check);
      try {
        await ready.future.timeout(waitFor,
            onTimeout: () => throw const ProctorCameraException(ProctorCameraIssue.inUse, 'companion_not_connected'));
      } finally {
        feed.removeListener(check);
      }
    }
    if (_disposed) return;
    await _attach();
    _open = true;
    feed.addListener(_onFeed);
  }

  bool get _hasPicture => feed.state == CompanionFeedState.live && feed.video != null;

  Future<void> _attach() async {
    final v = feed.video;
    if (v == null || identical(v.track, _attached)) return;
    _attached = v.track;
    await _backend.attach(v);
  }

  void _onFeed() {
    if (_disposed || _ended) return;
    switch (feed.state) {
      case CompanionFeedState.ended:
        _ended = true;
        onEnded?.call();
      case CompanionFeedState.lost:
        if (!_lost) {
          _lost = true;
          onSoftLoss?.call(true);
        }
      case CompanionFeedState.live:
        // the phone came back, maybe with a new track (it republished after a resume)
        if (feed.video != null) unawaited(_attach().catchError((Object _) {}));
        if (_lost) {
          _lost = false;
          onSoftLoss?.call(false);
        }
      case CompanionFeedState.waiting:
        break;
    }
  }

  @override
  Widget preview() => _backend.preview();

  @override
  Future<Uint8List?> grabJpeg({int maxSide = 480}) async {
    if (!_open || _lost || _ended || _disposed) return null;
    try {
      return await _backend.grabJpeg(maxSide: maxSide);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    onEnded = null;
    onSoftLoss = null;
    feed.removeListener(_onFeed);
    try {
      await _backend.dispose();
    } catch (_) {}
  }
}

/// Tests: a backend that draws a box and hands back the bytes it was given.
@visibleForTesting
class FakeCompanionFrameBackend implements CompanionFrameBackend {
  FakeCompanionFrameBackend({this.frame});
  final Uint8List? frame;
  final List<Object> attached = [];
  bool disposed = false;

  @override
  Future<void> attach(CompanionMedia media) async => attached.add(media.track);

  @override
  Widget preview() => const SizedBox.expand();

  @override
  Future<Uint8List?> grabJpeg({int maxSide = 480}) async => frame;

  @override
  Object? get webVideo => null;

  @override
  Future<void> dispose() async => disposed = true;
}
