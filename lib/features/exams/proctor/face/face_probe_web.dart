// The web face probe (PROCTOR_PLAN C1): MediaPipe Face Landmarker through web/proctor/nb_face.js, self-hosted under
// proctor/mp/1.4.0/ (scripts/proctor/fetch_mediapipe.sh). Nothing is loaded until the first start(): then the
// loader script is injected from here (index.html stays untouched), the model loads (CPU delegate, at most ~20 s),
// and the camera's own <video> element (ProctorCamera.webVideo) is read about [perSecond] times a second while the
// page is visible. The angles are worked out in Dart (face_math.dart), so tests check them without a browser.
// Issues: no <video> -> unsupported; files missing, served with the wrong type or too slow -> modelLoadFailed (the
// session then sends `proctoring_unavailable`, never a fake clean state); no picture -> cameraLost.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

import 'package:flutter_education_app/features/exams/proctor/face/face_math.dart';
import 'package:flutter_education_app/features/exams/proctor/face/face_probe.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_camera.dart';

FaceProbe createFaceProbe() => _WebFaceProbe();

/// The loader script, injected once per page.
Future<bool>? _script;

Future<bool> _injectLoader() {
  if (web.window.has('nbFace')) return Future.value(true);
  final done = Completer<bool>();
  final s = web.HTMLScriptElement()
    ..src = web.URL('proctor/nb_face.js', web.document.baseURI).href
    ..async = true;
  s.onload = ((web.Event _) => done.complete(true)).toJS;
  s.onerror = ((web.Event _) => done.complete(false)).toJS;
  web.document.head!.appendChild(s);
  return done.future.timeout(const Duration(seconds: 15), onTimeout: () => false);
}

class _WebFaceProbe implements FaceProbe {
  final StreamController<FaceSample> _ctrl = StreamController<FaceSample>.broadcast();
  bool _running = false;
  int _run = 0;

  @override
  Stream<FaceSample> get samples => _ctrl.stream;

  JSObject? get _nb => web.window.getProperty<JSObject?>('nbFace'.toJS);

  @override
  Future<FaceProbeIssue?> start(ProctorCamera cam, {double perSecond = 2}) async {
    final raw = cam.webVideo;
    if (raw == null) return FaceProbeIssue.unsupported;
    final video = raw as web.HTMLVideoElement;
    await stop();
    final run = ++_run;

    // The camera's picture first: a probe on a black <video> would only ever say "no face".
    for (var i = 0; i < 80 && video.videoWidth == 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    if (video.videoWidth == 0) return FaceProbeIssue.cameraLost;

    final loaded = await (_script ??= _injectLoader());
    if (!loaded) {
      _script = null;
      return FaceProbeIssue.modelLoadFailed;
    }
    final nb = _nb;
    if (nb == null) return FaceProbeIssue.modelLoadFailed;
    try {
      final info = await nb
          .callMethod<JSPromise<JSString>>('load'.toJS)
          .toDart
          .timeout(const Duration(seconds: 25));
      if (kDebugMode) debugPrint('nbFace loaded: ${info.toDart}');
    } catch (e) {
      if (kDebugMode) debugPrint('nbFace load failed: $e');
      return FaceProbeIssue.modelLoadFailed;
    }
    if (run != _run) return null; // stop() came while loading
    try {
      nb.callMethod<JSAny?>(
        'start'.toJS,
        video,
        perSecond.toJS,
        ((JSString json) => _onDetection(run, json.toDart)).toJS,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('nbFace start failed: $e');
      return FaceProbeIssue.modelLoadFailed;
    }
    _running = true;
    return null;
  }

  void _onDetection(int run, String json) {
    if (run != _run || _ctrl.isClosed) return;
    Object? decoded;
    try {
      decoded = jsonDecode(json);
    } catch (_) {
      return;
    }
    final s = faceSampleFromDetection(decoded, DateTime.now());
    if (s != null) _ctrl.add(s);
  }

  @override
  Future<void> stop() async {
    _run++;
    if (!_running) return;
    _running = false;
    try {
      _nb?.callMethod<JSAny?>('stop'.toJS);
    } catch (_) {}
  }
}
