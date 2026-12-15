// Grade Cam: where the pictures come from and what turns one into cell crops. Both are seams so the controller is
// tested with plain values (no camera, no real cover photo).
//   GcFrameSource    one grab per tick: the full frame as the camera gave it, plus a small grey copy for the gate
//   GcVision         register the cover on the full frame and cut the cells (the real one runs gcLocate + gcCropCells)
//   GcOmrFrames      the real source over OmrCamera: ONE capture serves the gate (downscaled) and the still (full)
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;
import 'package:flutter_education_app/features/exams/paper/scan/omr_camera.dart';

import 'vision/cell_crops.dart';
import 'vision/cover_register.dart';
import 'vision/cover_template.dart';

/// One grabbed frame.
class GcRawFrame {
  GcRawFrame({required this.encoded, required this.small, required this.decodeFull, this.decodeFullRgba, Future<Uint8List> Function()? still})
      : _still = still;

  /// The frame as the camera produced it (JPEG / PNG), full resolution.
  final Uint8List encoded;

  /// A small grey copy (long side about 640) for the gate.
  final GrayImage small;

  /// The full frame as grey pixels (decoded once, only when the gate fires).
  final Future<GrayImage?> Function() decodeFull;

  /// The same decode but left as RGBA, for a vision that turns it into grey on its own isolate; null = not offered.
  final Future<GcRgba?> Function()? decodeFullRgba;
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

/// A vision that takes the decoded RGBA and does the grey conversion itself (on its worker isolate).
abstract class GcRgbaVision {
  /// Null result of the decode must be handled by the caller; this gets the pixels as the codec gave them.
  Future<GcVisionResult> processRgba(GcRgba full);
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

/// Full frames are decoded no larger than this (the table is about half the width: plenty for 48-px cells; the training covers are about 1300x1600, so a larger frame only costs decode time).
const int kGcFullMaxSide = 1800;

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
      decodeFullRgba: () => gcDecodeRgba(full, maxSide: kGcFullMaxSide),
      still: () => omrUploadPhoto(full),
    );
  }
}

/// Decodes a JPEG / PNG natively (the platform codec, which also applies the EXIF orientation on Android / iOS),
/// downscaled so the long side is at most [maxSide] (never upscaled), to grey pixels. Without a working platform codec
/// (a test, an odd platform) it falls back to package:image.
Future<GrayImage?> gcDecodeGray(Uint8List encoded, {required int maxSide}) async {
  final n = await _gcDecodeNative(encoded, maxSide: maxSide, toGray: true);
  return n?.gray ?? await compute(_gcDecodeFallback, (encoded, maxSide));
}

/// The decoded picture as RGBA, for the vision worker to turn into grey (so the UI isolate never walks the pixels).
class GcRgba {
  GcRgba(this.width, this.height, this.rgba);
  final int width, height;
  final Uint8List rgba;
}

/// Like [gcDecodeGray] but leaves the RGBA to the caller; null when the platform codec is not available.
Future<GcRgba?> gcDecodeRgba(Uint8List encoded, {required int maxSide}) async => (await _gcDecodeNative(encoded, maxSide: maxSide, toGray: false))?.rgba;

/// Turns RGBA into grey pixels (Rec. 601), on whichever isolate calls it.
GrayImage gcRgbaToGray(int width, int height, Uint8List rgba) => GrayImage(width, height, _rgbaToGray(rgba));

GrayImage? _gcDecodeFallback((Uint8List, int) a) {
  try {
    final im = img.decodeImage(a.$1);
    if (im == null) return null;
    final oriented = img.bakeOrientation(im);
    final long = oriented.width > oriented.height ? oriented.width : oriented.height;
    final r = long > a.$2 ? (oriented.width >= oriented.height ? img.copyResize(oriented, width: a.$2) : img.copyResize(oriented, height: a.$2)) : oriented;
    return GrayImage.fromImage(r);
  } catch (_) {
    return null;
  }
}

Future<({GrayImage? gray, GcRgba? rgba})?> _gcDecodeNative(Uint8List encoded, {required int maxSide, required bool toGray}) async {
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
    if (!toGray) return (gray: null, rgba: GcRgba(iw, ih, bytes));
    // a big frame is converted off the UI isolate; a preview is small enough to do here
    final data = iw * ih > 600000 ? await compute(_rgbaToGray, bytes) : _rgbaToGray(bytes);
    return (gray: GrayImage(iw, ih, data), rgba: null);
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
