// The hall's camera on Android / iOS (flutter_webrtc, the pinned fork). A frame is MediaStreamTrack.captureFrame()
// (JPEG on Android, PNG on iOS), decoded and re-encoded small off the UI thread. One capture at a time: the fork
// always writes the same temp file.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' as rtc;
import 'package:image/image.dart' as img;
import 'package:permission_handler/permission_handler.dart';

import 'package:flutter_education_app/features/exams/proctor/proctor_camera.dart';

ProctorCamera createProctorCamera() => _NativeCamera();

Future<bool> proctorEnterFullscreen() async => true;

Future<bool> proctorOpenSettings() => openAppSettings();

/// Plain numbers, never `{'ideal': n}` (the plugin reads `ideal` only on the outer map; see omr_camera_native).
@visibleForTesting
const Map<String, Object> proctorNativeVideoConstraints = {'facingMode': 'user', 'width': 640, 'height': 480, 'frameRate': 24};

/// Decode (JPEG or PNG), shrink, encode as JPEG q75. Top-level: `compute` runs it.
Uint8List _shrink((Uint8List, int) a) {
  final src = img.decodeImage(a.$1);
  if (src == null) return Uint8List(0);
  final (w, h) = proctorFrameSize(src.width, src.height, a.$2);
  final out = (w == src.width) ? src : img.copyResize(src, width: w, height: h, interpolation: img.Interpolation.average);
  return Uint8List.fromList(img.encodeJpg(out, quality: 75));
}

class _NativeCamera implements ProctorCamera {
  final _renderer = rtc.RTCVideoRenderer();
  bool _rendererReady = false;
  bool _disposed = false;
  rtc.MediaStream? _stream;
  Future<void>? _grab;

  @override
  void Function()? onEnded;

  @override
  Object? get webVideo => null;

  rtc.MediaStreamTrack? get _track {
    final v = _stream?.getVideoTracks();
    return (v == null || v.isEmpty) ? null : v.first;
  }

  @override
  Future<void> open() async {
    final s = await Permission.camera.request();
    if (!(s.isGranted || s.isLimited)) {
      throw ProctorCameraException(s.isPermanentlyDenied || s.isRestricted ? ProctorCameraIssue.blocked : ProctorCameraIssue.denied);
    }
    if (_disposed) return;
    if (!_rendererReady) {
      await _renderer.initialize();
      _rendererReady = true;
    }
    try {
      _stream = await rtc.navigator.mediaDevices.getUserMedia({'audio': false, 'video': proctorNativeVideoConstraints});
    } catch (e) {
      final m = '$e'.toLowerCase();
      if (m.contains('permission') || m.contains('notallowed')) throw ProctorCameraException(ProctorCameraIssue.denied, '$e');
      if (m.contains('notfound') || m.contains('no camera')) throw ProctorCameraException(ProctorCameraIssue.noCamera, '$e');
      throw ProctorCameraException(ProctorCameraIssue.inUse, '$e');
    }
    if (_disposed) return dispose();
    final t = _track;
    if (t == null) throw const ProctorCameraException(ProctorCameraIssue.noCamera);
    t.onEnded = () => onEnded?.call();
    _renderer.srcObject = _stream;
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
    onEnded = null;
    final st = _stream;
    _stream = null;
    for (final t in st?.getTracks() ?? const <rtc.MediaStreamTrack>[]) {
      try {
        await t.stop();
      } catch (_) {}
    }
    try {
      await st?.dispose();
    } catch (_) {}
    if (_rendererReady) {
      _rendererReady = false;
      try {
        _renderer.srcObject = null;
        await _renderer.dispose();
      } catch (_) {}
    }
  }
}
