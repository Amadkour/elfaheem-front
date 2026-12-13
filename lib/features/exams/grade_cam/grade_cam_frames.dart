// Grade Cam: where the pictures come from and what turns one into cell crops. Both are seams so the controller is
// tested with plain values (no camera, no real cover photo).
//   GcFrameSource    one grab per tick: the full frame as the camera gave it, plus a small grey copy for the gate
//   GcVision         register the cover on the full frame and cut the cells (the real one runs gcLocate + gcCropCells)
//   GcOmrFrames      the real source over OmrCamera: ONE capture serves the gate (downscaled) and the still (full)
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter_education_app/features/exams/paper/scan/omr_camera.dart';

import 'vision/cell_crops.dart';
import 'vision/cover_register.dart';
import 'vision/cover_template.dart';

/// One grabbed frame.
class GcRawFrame {
  GcRawFrame({required this.encoded, required this.small, required this.decodeFull, Future<Uint8List> Function()? still})
      : _still = still;

  /// The frame as the camera produced it (JPEG / PNG), full resolution.
  final Uint8List encoded;

  /// A small grey copy (long side about 640) for the gate.
  final GrayImage small;

  /// The full frame as grey pixels (decoded once, only when the gate fires).
  final Future<GrayImage?> Function() decodeFull;
  final Future<Uint8List> Function()? _still;

  /// The bytes to keep as the cover's photo (a sensible JPEG).
  Future<Uint8List> still() => _still == null ? Future.value(encoded) : _still();
}

abstract class GcFrameSource {
  /// The next frame; null when the camera had none this time.
  Future<GcRawFrame?> next();
}

/// What registering a full frame gave.
class GcVisionResult {
  const GcVisionResult({this.crops, this.failure});

  /// Every cell of the cover; null when the cover was not found.
  final Map<GcCellKey, GcCrop>? crops;
  final GcRegFailure? failure;
}

abstract class GcVision {
  Future<GcVisionResult> process(GrayImage full);
}

/// A vision that holds a worker (an isolate): closed when a scanning session ends; the next cover starts it again.
abstract class GcClosableVision {
  void close();
}

/// The real thing: the cover's table found on the full frame, then one crop per cell.
class GcRealVision implements GcVision {
  const GcRealVision();

  @override
  Future<GcVisionResult> process(GrayImage full) async {
    final r = gcLocate(full);
    final reg = r.registration;
    if (reg == null) return GcVisionResult(failure: r.failure);
    return GcVisionResult(crops: gcCropCells(full, reg));
  }
}


// ---------------------------------------------------------------------------------------------- the real camera

/// Full frames are decoded no larger than this (the table is about half the width: plenty for 48-px cells).
const int kGcFullMaxSide = 2560;

/// The gate's frames.
const int kGcPreviewSide = 640;

class GcOmrFrames implements GcFrameSource {
  GcOmrFrames(this.camera);
  final OmrCamera camera;

  @override
  Future<GcRawFrame?> next() async {
    final cam = camera;
    final full = cam is OmrFullFrameCamera ? await (cam as OmrFullFrameCamera).frameFull() : await cam.photo();
    if (full == null || full.isEmpty) return null;
    final small = await gcDecodeGray(full, maxSide: kGcPreviewSide);
    if (small == null) return null;
    return GcRawFrame(
      encoded: full,
      small: small,
      decodeFull: () => gcDecodeGray(full, maxSide: kGcFullMaxSide),
      still: () => omrUploadPhoto(full),
    );
  }
}

/// Decodes a JPEG / PNG natively, downscaled so the long side is at most [maxSide], to grey pixels.
Future<GrayImage?> gcDecodeGray(Uint8List encoded, {required int maxSide}) async {
  try {
    final buffer = await ui.ImmutableBuffer.fromUint8List(encoded);
    final desc = await ui.ImageDescriptor.encoded(buffer);
    final w = desc.width, h = desc.height;
    final long = w > h ? w : h;
    final s = long > maxSide ? maxSide / long : 1.0;
    final tw = (w * s).round().clamp(1, w), th = (h * s).round().clamp(1, h);
    final codec = await desc.instantiateCodec(targetWidth: tw, targetHeight: th);
    final fi = await codec.getNextFrame();
    final rgba = await fi.image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final iw = fi.image.width, ih = fi.image.height;
    fi.image.dispose();
    codec.dispose();
    desc.dispose();
    buffer.dispose();
    if (rgba == null) return null;
    final bytes = rgba.buffer.asUint8List(rgba.offsetInBytes, rgba.lengthInBytes);
    // a big frame is converted off the UI isolate; a preview is small enough to do here
    final data = iw * ih > 600000 ? await compute(_rgbaToGray, bytes) : _rgbaToGray(bytes);
    return GrayImage(iw, ih, data);
  } catch (_) {
    return null;
  }
}

Uint8List _rgbaToGray(Uint8List rgba) {
  final n = rgba.length ~/ 4;
  final out = Uint8List(n);
  for (var i = 0, p = 0; i < n; i++, p += 4) {
    out[i] = (rgba[p] * 77 + rgba[p + 1] * 150 + rgba[p + 2] * 29) >> 8;
  }
  return out;
}
