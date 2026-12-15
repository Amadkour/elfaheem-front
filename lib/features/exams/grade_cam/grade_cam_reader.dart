// Grade Cam: the cell reader's seam. The pipeline hands it the cropped cells of one cover and gets back, per cell, a
// short list of candidate readings with probabilities (the verification logic in grade_cam_rules.dart does the rest).
// The real model (ONNX Runtime on the phone: grade_cam_onnx_reader.dart, the web gets a stub that reads nothing) implements
// [GcCellReader]; [FakeGcCellReader] is for tests and demos.
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'grade_cam_onnx_reader_stub.dart' if (dart.library.io) 'grade_cam_onnx_reader.dart';
import 'grade_cam_rules.dart';
import 'vision/cell_crops.dart';
import 'vision/cover_template.dart';

/// What the reader says about one cover.
class GcCoverReading {
  const GcCoverReading({required this.cells, this.seat, this.took = Duration.zero});

  /// Per cell; a missing cell = unreadable.
  final Map<GcCell, GcCellRead> cells;

  /// The seat number as digits; null = the reader did not read it.
  final GcSeatRead? seat;
  final Duration took;

  /// Nothing readable at all.
  static const GcCoverReading unreadable = GcCoverReading(cells: {});
}

abstract class GcCellReader {
  /// False once [load] found the reader cannot run here (no runtime for this CPU, models missing, the web): every
  /// cover is then typed by a person. Meaningful after [load].
  bool get available;

  /// Why it is unavailable (for the log); null when available.
  String? get unavailableReason => null;

  /// Loads the model. Called once before the first [read].
  Future<void> load();

  /// Reads every cell of one cover. [crops] holds the table cells, the big total box and the seat band.
  Future<GcCoverReading> read(Map<GcCellKey, GcCrop> crops, GcSetup setup);

  void dispose();
}

/// A reading in which every cell of [values] (and the seat [seat]) is read with certainty.
GcCoverReading gcSureReading(GcSetup setup, GcValues values, {String? seat}) => GcCoverReading(
      cells: {for (final c in gcCells(setup)) c: GcCellRead.sure(values.valueOf(c))},
      seat: seat == null ? null : GcSeatRead([for (final ch in seat.split('')) [GcCand(int.parse(ch), 1)]]),
    );

/// Tests and demos: answers the scripted readings in order, then [fallback] (default: nothing readable).
class FakeGcCellReader implements GcCellReader {
  FakeGcCellReader({Iterable<GcCoverReading> script = const [], this.fallback = GcCoverReading.unreadable}) : _script = [...script];

  final List<GcCoverReading> _script;
  final GcCoverReading fallback;
  /// Tests set it to false to play a device without the runtime.
  @override
  bool available = true;

  @override
  String? get unavailableReason => available ? null : 'fake';
  bool loaded = false, disposed = false;
  int reads = 0;

  /// Queue one more answer.
  void push(GcCoverReading r) => _script.add(r);

  @override
  Future<void> load() async => loaded = true;

  @override
  Future<GcCoverReading> read(Map<GcCellKey, GcCrop> crops, GcSetup setup) async {
    reads++;
    return _script.isEmpty ? fallback : _script.removeAt(0);
  }

  @override
  void dispose() => disposed = true;
}

/// The real reader: the trained models on the phone (and desktop); on the web a reader that reads nothing.
GcCellReader createGcCellReader() => createOnnxGcCellReader();

/// Whether this platform can read a cover by itself. False on the web: every cover is typed by a person there.
bool get gcReaderSupported => !kIsWeb;
