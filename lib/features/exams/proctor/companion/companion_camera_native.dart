// The phone's picture in the desktop app (plan §4.5): an RTCVideoRenderer on the remote stream for the preview, and
// `captureFrame()` on the remote video track for a frame (the plugin's track lookup covers the peer connections'
// remote tracks). JPEG / PNG in, a small JPEG out, decoded off the UI thread; one capture at a time (the plugin
// writes the same temp file).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' as rtc;
import 'package:image/image.dart' as img;

import 'package:flutter_education_app/features/exams/proctor/companion/companion_camera.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_camera.dart' show proctorFrameSize;

CompanionFrameBackend createCompanionFrameBackend() => _NativeBackend();

Uint8List _shrink((Uint8List, int) a) {
  final src = img.decodeImage(a.$1);
  if (src == null) return Uint8List(0);
  final (w, h) = proctorFrameSize(src.width, src.height, a.$2);
  final out = (w == src.width) ? src : img.copyResize(src, width: w, height: h, interpolation: img.Interpolation.average);
  return Uint8List.fromList(img.encodeJpg(out, quality: 75));
}

class _NativeBackend implements CompanionFrameBackend {
  final _renderer = rtc.RTCVideoRenderer();
  bool _ready = false;
  bool _disposed = false;
  rtc.MediaStreamTrack? _track;
  Future<void>? _grab;

  @override
  Object? get webVideo => null;

  @override
  Future<void> attach(CompanionMedia media) async {
    if (_disposed) return;
    if (!_ready) {
      await _renderer.initialize();
      _ready = true;
    }
    final t = media.track;
    _track = t is rtc.MediaStreamTrack ? t : null;
    final s = media.stream;
    if (s is rtc.MediaStream) _renderer.srcObject = s;
  }

  @override
  Widget preview() => rtc.RTCVideoView(_renderer, objectFit: rtc.RTCVideoViewObjectFit.RTCVideoViewObjectFitCover, mirror: true);

  @override
  Future<Uint8List?> grabJpeg({int maxSide = 480}) async {
    final t = _track;
    if (t == null || _disposed) return null;
    while (_grab != null) {
      await _grab;
    }
    final done = Completer<void>();
    _grab = done.future;
    try {
      final raw = (await t.captureFrame()).asUint8List();
      final jpeg = await compute(_shrink, (raw, maxSide));
      return jpeg.isEmpty ? null : jpeg;
    } catch (_) {
      return null;
    } finally {
      _grab = null;
      done.complete();
    }
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _track = null;
    if (_ready) {
      _ready = false;
      try {
        _renderer.srcObject = null;
        await _renderer.dispose();
      } catch (_) {}
    }
  }
}
