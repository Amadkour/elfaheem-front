// The phone's picture in the browser (plan §4.5): the browser's own track behind the flutter_webrtc wrapper (its
// `.jsTrack`, as recorder_web_impl.dart reads it) in a fresh `MediaStream`, played by our own <video playsinline muted>
// so the face probe can read it; a frame is that video drawn on a canvas (the hall camera's code).
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'package:flutter_education_app/features/exams/proctor/companion/companion_camera.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_camera.dart' show proctorFrameSize;

CompanionFrameBackend createCompanionFrameBackend() => _WebBackend();

JSAny? _asJs(Object? v) {
  if (v == null) return null;
  try {
    return v as JSAny;
  } catch (_) {
    return null;
  }
}

/// The browser's MediaStreamTrack behind a flutter_webrtc track; null when it cannot be reached.
web.MediaStreamTrack? companionJsTrack(Object? track) {
  if (track == null) return null;
  try {
    if (_asJs(track).isA<web.MediaStreamTrack>()) return track as web.MediaStreamTrack;
    final dynamic wrapped = track;
    final Object? js = wrapped.jsTrack;
    if (_asJs(js).isA<web.MediaStreamTrack>()) return js as web.MediaStreamTrack;
  } catch (_) {}
  return null;
}

int _seq = 0;

class _WebBackend implements CompanionFrameBackend {
  _WebBackend() : _viewType = 'nb-companion-camera-${_seq++}' {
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

  @override
  Object? get webVideo => _video;

  @override
  Future<void> attach(CompanionMedia media) async {
    final js = companionJsTrack(media.track);
    if (js == null) throw StateError('companion: no browser track');
    _video.srcObject = web.MediaStream([js].toJS);
    try {
      await _video.play().toDart;
    } catch (_) {}
    for (var i = 0; i < 40 && _video.videoWidth == 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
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
    // the track belongs to the room: only our element lets go of it
    _video.srcObject = null;
  }
}
