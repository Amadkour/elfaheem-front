// The exam hall's camera (PROCTOR_PLAN B6): the FRONT camera at 640 x 480, a preview widget and one small JPEG on
// request. Same technique as the scanner's camera (paper/scan/omr_camera_*, which stay untouched), cut to what the
// hall needs, with its own problem list ("in use by another app" is its own case here).
//   - Android / iOS: flutter_webrtc (the pinned fork) getUserMedia + RTCVideoView + captureFrame().
//   - Web: package:web getUserMedia into a <video playsinline muted> through HtmlElementView, frames from a canvas.
// The screen sees only [ProctorCamera]; tests hand it a fake (no platform object).
library;

import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import 'package:flutter_education_app/features/exams/proctor/proctor_camera_native.dart'
    if (dart.library.js_interop) 'package:flutter_education_app/features/exams/proctor/proctor_camera_web.dart' as impl;

/// Why the camera is not running; each one has its own plain-words fix.
enum ProctorCameraIssue {
  /// The person said no (asking again is possible).
  denied,

  /// Refused for good: only the phone's or the browser's settings can change it.
  blocked,

  /// No camera on this device.
  noCamera,

  /// The page is not a secure context, or the browser has no camera API.
  unsupported,

  /// Another app holds the camera, or it failed to start.
  inUse,
}

class ProctorCameraException implements Exception {
  const ProctorCameraException(this.issue, [this.detail]);
  final ProctorCameraIssue issue;
  final String? detail;

  @override
  String toString() => 'ProctorCameraException($issue${detail == null ? '' : ': $detail'})';
}

abstract class ProctorCamera {
  /// Opens the front camera; throws [ProctorCameraException].
  Future<void> open();

  /// The live picture (mirrored, like a mirror).
  Widget preview();

  /// One frame as a JPEG whose long side is at most [maxSide]; null when there is no frame yet.
  Future<Uint8List?> grabJpeg({int maxSide = 480});

  /// Called once when the track ends by itself (unplugged, taken by another app).
  void Function()? onEnded;

  /// Web: the <video> element that shows the picture (a `web.HTMLVideoElement`), for the face probe. Null elsewhere.
  Object? get webVideo => null;

  Future<void> dispose();
}

ProctorCamera createProctorCamera() => impl.createProctorCamera();

/// Web: asks the browser for full screen; true when the page is in full screen afterwards. On a phone there is
/// nothing to ask: true.
Future<bool> proctorEnterFullscreen() => impl.proctorEnterFullscreen();

/// The phone's settings page for this app; false where there is none (the browser).
Future<bool> proctorOpenSettings() => impl.proctorOpenSettings();

/// The long side of [w] x [h] scaled to at most [maxSide] (never up).
(int, int) proctorFrameSize(int w, int h, int maxSide) {
  final long = w > h ? w : h;
  if (long <= maxSide || long == 0) return (w, h);
  final s = maxSide / long;
  return ((w * s).round(), (h * s).round());
}
