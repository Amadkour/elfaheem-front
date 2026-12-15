// Grade Cam: the real cell reader, the trained INT8 models (assets/models/grade_cam/, see MANIFEST.json there) run by
// ONNX Runtime through FFI. Inference runs on a worker isolate, so the camera preview does not stutter while a cover is read;
// if that isolate cannot be started the same code runs inline. If the runtime cannot load at all, [read] answers
// "nothing readable" and every cover is typed by a person (the flow around the reader keeps working).
//
// Phone / desktop only (dart:ffi): the web gets grade_cam_onnx_reader_stub.dart.
library;

import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show rootBundle;
import 'package:onnxruntime/onnxruntime.dart';

import 'grade_cam_read_cover.dart';
import 'grade_cam_reader.dart';
import 'grade_cam_rules.dart';
import 'vision/cell_crops.dart';
import 'vision/cover_template.dart';

const String kGcModelDir = 'assets/models/grade_cam';

GcCellReader createOnnxGcCellReader() => OnnxGcCellReader();

/// One model session pair (cell + seat) in the isolate that created it.
class _GcSessions {
  _GcSessions(Uint8List cell, Uint8List seat) {
    OrtEnv.instance.init();
    final o = OrtSessionOptions()
      ..setIntraOpNumThreads(2)
      ..setInterOpNumThreads(1);
    _opts = o;
    _cell = OrtSession.fromBuffer(cell, o);
    _seat = OrtSession.fromBuffer(seat, o);
    _run = OrtRunOptions();
  }

  late final OrtSessionOptions _opts;
  late final OrtSession _cell, _seat;
  late final OrtRunOptions _run;

  (Float32List, int) infer(Float32List input, int width, bool seat) {
    final tensor = OrtValueTensor.createTensorWithDataList(input, [1, 1, 48, width]);
    List<OrtValue?>? outs;
    try {
      outs = (seat ? _seat : _cell).run(_run, {'input': tensor});
      final v = outs.first!.value as List; // [1][T][23]
      final rows = v.first as List;
      final steps = rows.length;
      final flat = Float32List(steps * 23);
      for (var t = 0; t < steps; t++) {
        final row = rows[t] as List;
        for (var c = 0; c < 23; c++) {
          flat[t * 23 + c] = (row[c] as num).toDouble();
        }
      }
      return (flat, steps);
    } finally {
      tensor.release();
      if (outs != null) {
        for (final o in outs) {
          o?.release();
        }
      }
    }
  }

  void release() {
    _run.release();
    _cell.release();
    _seat.release();
    _opts.release();
  }
}

class OnnxGcCellReader implements GcCellReader {
  Isolate? _isolate;
  SendPort? _worker;
  _GcSessions? _inline;
  bool _failed = false;
  Future<void>? _loading;

  /// False once the models could not be loaded: every cover then goes to a person.
  @override
  bool get available => !_failed && (_worker != null || _inline != null);

  @override
  String? get unavailableReason => _reason;
  String? _reason;

  @override
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final cell = (await rootBundle.load('$kGcModelDir/model_cell.onnx')).buffer.asUint8List();
      final seat = (await rootBundle.load('$kGcModelDir/model_seat.onnx')).buffer.asUint8List();
      try {
        final port = ReceivePort();
        _isolate = await Isolate.spawn(_gcReaderWorker, [port.sendPort, TransferableTypedData.fromList([cell]), TransferableTypedData.fromList([seat])],
            debugName: 'grade-cam-reader');
        final first = await port.first;
        port.close();
        if (first is SendPort) {
          _worker = first;
          return;
        }
        _isolate?.kill(priority: Isolate.immediate);
        _isolate = null;
      } catch (_) {
        _isolate = null;
      }
      _inline = _GcSessions(cell, seat);
    } catch (e) {
      _failed = true;
      _reason = e.toString();
      debugPrint('Grade Cam: the number reader is unavailable on this device ($e)');
    }
  }

  @override
  Future<GcCoverReading> read(Map<GcCellKey, GcCrop> crops, GcSetup setup) async {
    await load();
    if (_failed) return GcCoverReading.unreadable;
    final worker = _worker;
    if (worker != null) {
      final reply = ReceivePort();
      try {
        worker.send([reply.sendPort, crops, setup]);
        final r = await reply.first;
        if (r is GcCoverReading) return r;
      } catch (_) {
        // the worker died: nothing readable
      } finally {
        reply.close();
      }
      return GcCoverReading.unreadable;
    }
    final s = _inline;
    return s == null ? GcCoverReading.unreadable : gcReadCover(crops, setup, s.infer);
  }

  @override
  void dispose() {
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _worker = null;
    _inline?.release();
    _inline = null;
  }
}

void _gcReaderWorker(List<Object?> init) {
  final main = init[0] as SendPort;
  final inbox = ReceivePort();
  _GcSessions sessions;
  try {
    sessions = _GcSessions(
      (init[1] as TransferableTypedData).materialize().asUint8List(),
      (init[2] as TransferableTypedData).materialize().asUint8List(),
    );
  } catch (_) {
    main.send('failed'); // the caller then loads the models itself, or gives up
    return;
  }
  main.send(inbox.sendPort);
  inbox.listen((Object? m) {
    final msg = m as List<Object?>;
    final reply = msg[0] as SendPort;
    GcCoverReading r;
    try {
      r = gcReadCover((msg[1] as Map).cast<GcCellKey, GcCrop>(), msg[2] as GcSetup, sessions.infer);
    } catch (_) {
      r = GcCoverReading.unreadable;
    }
    reply.send(r);
  });
}
