// Grade Cam: registration and cropping on a worker isolate, so the camera preview does not stutter while a cover is
// read (about 150 ms of pure Dart per cover on the UI isolate). ONE long-lived worker is spawned on the first cover
// and kept for the session (no per-cover spawn cost); [close] ends it and the next cover spawns it again. Pixels cross
// as [TransferableTypedData] (one copy each way, no per-element message encoding). If the isolate cannot be spawned
// the work runs inline, so a cover is never lost. The web has no isolates: grade_cam_vision_isolate_stub.dart.
library;

import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'grade_cam_frames.dart';
import 'vision/cell_crops.dart';
import 'vision/cover_register.dart';
import 'vision/cover_template.dart';

/// The real vision on a worker isolate.
GcVision createGcWorkerVision() => GcIsolateVision();

class GcIsolateVision implements GcVision, GcRgbaVision, GcClosableVision {
  GcIsolateVision({GcVision inline = const GcRealVision()}) : _inline = inline;
  final GcVision _inline;

  Isolate? _isolate;
  SendPort? _worker;
  Future<SendPort?>? _starting;
  bool get running => _worker != null;

  Future<SendPort?> _start() async {
    final port = ReceivePort();
    try {
      _isolate = await Isolate.spawn(_gcVisionWorker, port.sendPort, debugName: 'grade-cam-vision');
      final p = await port.first as SendPort;
      return _worker = p;
    } catch (_) {
      _isolate = null;
      return null;
    } finally {
      port.close();
    }
  }

  @override
  Future<GcVisionResult> process(GrayImage full) => _send(full.width, full.height, full.data, false, () => _inline.process(full));

  /// The codec's RGBA goes over as it is and is turned into grey on the worker (the UI isolate never walks the pixels).
  @override
  Future<GcVisionResult> processRgba(GcRgba full) =>
      _send(full.width, full.height, full.rgba, true, () => _inline.process(gcRgbaToGray(full.width, full.height, full.rgba)));

  Future<GcVisionResult> _send(int w, int h, Uint8List data, bool rgba, Future<GcVisionResult> Function() inline) async {
    final worker = _worker ?? await (_starting ??= _start());
    if (worker == null) {
      _starting = null;
      return inline();
    }
    final reply = ReceivePort();
    try {
      worker.send([reply.sendPort, w, h, TransferableTypedData.fromList([data]), rgba]);
      final r = await reply.first as List<Object?>;
      return _decode(r);
    } catch (_) {
      return inline();
    } finally {
      reply.close();
    }
  }

  @override
  void close() {
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _worker = null;
    _starting = null;
  }
}

// ---------------------------------------------------------------------------------------------------- the protocol

/// The worker's answer: [failureIndex or -1, crops...] where a crop is [keyIndex, w, h, bytes, quad(8 doubles)].
List<Object?> _encode(GcVisionResult r) {
  final crops = r.crops;
  if (crops == null) return [r.failure == null ? -1 : r.failure!.index, null];
  return [
    -1,
    [
      for (final e in crops.entries)
        [
          e.key.index,
          e.value.image.width,
          e.value.image.height,
          TransferableTypedData.fromList([e.value.image.data]),
          [for (final p in e.value.quad) ...[p.x, p.y]],
        ],
    ],
  ];
}

GcVisionResult _decode(List<Object?> r) {
  final f = r[0] as int;
  final raw = r[1] as List<Object?>?;
  if (raw == null) return GcVisionResult(failure: f < 0 ? null : GcRegFailure.values[f]);
  final out = <GcCellKey, GcCrop>{};
  for (final c in raw.cast<List<Object?>>()) {
    final key = GcCellKey.values[c[0] as int];
    final data = (c[3] as TransferableTypedData).materialize().asUint8List();
    final q = (c[4] as List).cast<double>();
    out[key] = GcCrop(key, GrayImage(c[1] as int, c[2] as int, data), [for (var i = 0; i < 8; i += 2) GcPoint(q[i], q[i + 1])]);
  }
  return GcVisionResult(crops: out);
}

void _gcVisionWorker(SendPort main) {
  final inbox = ReceivePort();
  main.send(inbox.sendPort);
  inbox.listen((Object? m) {
    final msg = m as List<Object?>;
    final reply = msg[0] as SendPort;
    final data = (msg[3] as TransferableTypedData).materialize().asUint8List();
    final full = msg[4] == true ? gcRgbaToGray(msg[1] as int, msg[2] as int, data) : GrayImage(msg[1] as int, msg[2] as int, data);
    GcVisionResult res;
    try {
      final loc = gcLocate(full);
      final reg = loc.registration;
      res = reg == null ? GcVisionResult(failure: loc.failure) : GcVisionResult(crops: gcCropCells(full, reg));
    } catch (_) {
      res = const GcVisionResult();
    }
    reply.send(_encode(res));
  });
}
