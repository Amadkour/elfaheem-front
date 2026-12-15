// The hall's camera in the browser: getUserMedia (front camera, 640 x 480 as a wish) into a <video autoplay muted
// playsinline> shown through HtmlElementView; a frame is the video drawn on a <canvas> and read as JPEG (toBlob works
// in every browser, Safari included). Needs a secure context: elsewhere `navigator.mediaDevices` is missing.
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'package:flutter_education_app/features/exams/proctor/proctor_camera.dart';

ProctorCamera createProctorCamera() => _WebCamera();

Future<bool> proctorEnterFullscreen() async {
  try {
    if (web.document.fullscreenElement == null) {
      await web.document.documentElement!.requestFullscreen().toDart;
    }
  } catch (_) {}
  return web.document.fullscreenElement != null;
}

Future<bool> proctorOpenSettings() async => false;

int _seq = 0;

class _WebCamera implements ProctorCamera {
  _WebCamera() : _viewType = 'nb-proctor-camera-${_seq++}' {
    _video
      ..autoplay = true
      ..muted = true
      ..playsInline = true
      ..setAttribute('playsinline', 'true')
      ..setAttribute('muted', 'true');
    _video.style
      ..width = '100%'
      ..height = '100%'
      ..objectFit = 'cover'
      ..pointerEvents = 'none'
      ..backgroundColor = 'transparent'
      ..transform = 'scaleX(-1)';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) => _video);
  }

  final String _viewType;
  final web.HTMLVideoElement _video = web.HTMLVideoElement();
  web.MediaStream? _stream;

  @override
  void Function()? onEnded;

  @override
  Object? get webVideo => _video;

  @override
  Future<void> open() async {
    final nav = web.window.navigator;
    if (!nav.has('mediaDevices') || !web.window.isSecureContext) throw const ProctorCameraException(ProctorCameraIssue.unsupported);
    try {
      _stream = await nav.mediaDevices
          .getUserMedia(web.MediaStreamConstraints(
            audio: false.toJS,
            video: {
              'facingMode': {'ideal': 'user'},
              'width': {'ideal': 640},
              'height': {'ideal': 480},
            }.jsify()!,
          ))
          .toDart;
    } catch (e) {
      throw ProctorCameraException(switch (_errorName(e)) {
        'NotAllowedError' || 'SecurityError' || 'PermissionDeniedError' => ProctorCameraIssue.blocked,
        'NotFoundError' || 'DevicesNotFoundError' || 'OverconstrainedError' => ProctorCameraIssue.noCamera,
        _ => ProctorCameraIssue.inUse,
      }, '$e');
    }
    _video.srcObject = _stream;
    try {
      await _video.play().toDart;
    } catch (_) {}
    for (var i = 0; i < 40 && _video.videoWidth == 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    final tracks = _stream!.getVideoTracks().toDart;
    if (tracks.isNotEmpty) {
      tracks.first.addEventListener('ended', ((web.Event _) => onEnded?.call()).toJS);
    }
  }

  static String _errorName(Object e) {
    try {
      final o = e as JSObject;
      if (o.has('name')) return '${o['name'].dartify()}';
    } catch (_) {}
    return '$e';
  }

  @override
  Widget preview() => HtmlElementView(viewType: _viewType);

  @override
  Future<Uint8List?> grabJpeg({int maxSide = 480}) async {
    final vw = _video.videoWidth, vh = _video.videoHeight;
    if (vw == 0 || vh == 0) return null;
    final (w, h) = proctorFrameSize(vw, vh, maxSide);
    final canvas = web.HTMLCanvasElement()
      ..width = w
      ..height = h;
    final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D?;
    if (ctx == null) return null;
    ctx.drawImage(_video, 0, 0, w, h);
    final done = Completer<web.Blob?>();
    canvas.toBlob(((web.Blob? b) => done.complete(b)).toJS, 'image/jpeg', 0.75.toJS);
    final blob = await done.future;
    if (blob == null) return null;
    return (await blob.arrayBuffer().toDart).toDart.asUint8List();
  }

  @override
  Future<void> dispose() async {
    onEnded = null;
    for (final t in _stream?.getTracks().toDart ?? const <web.MediaStreamTrack>[]) {
      t.stop();
    }
    _stream = null;
    _video.srcObject = null;
  }
}
