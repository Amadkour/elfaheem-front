// Grade Cam: reading one cover = the crops through the model. The model call itself is a function ([GcInferFn]) so this
// part (normalise, decode, fold to candidates) is plain Dart: it runs inline or in the worker isolate, and the tests give
// it logits recorded from the Python reader.
library;

import 'dart:typed_data';

import 'grade_cam_decode.dart';
import 'grade_cam_reader.dart';
import 'grade_cam_rules.dart';
import 'vision/cell_crops.dart';
import 'vision/cover_template.dart';
import 'vision/spec_crop.dart';

/// Runs the cell model (or the seat model when [seat]) on a normalised [1, 1, 48, width] input; answers the logits
/// ([steps] x 23, row-major) and [steps].
typedef GcInferFn = (Float32List, int) Function(Float32List input, int width, bool seat);

/// One crop: normalise, infer, decode. Up to 4 (value, p) candidates.
List<(num?, double)> gcReadCellCrop(GcCrop crop, GcInferFn infer) {
  final (lg, steps) = infer(gcNormalise(crop.image), crop.image.width, false);
  return gcCellCandidates(lg, steps);
}

GcSeatRead? gcReadSeatCrop(GcCrop crop, GcInferFn infer) {
  final (lg, steps) = infer(gcNormalise(crop.image), crop.image.width, true);
  return gcSeatRead(gcSeatCandidates(lg, steps));
}

/// Every cell the setup uses plus the seat number. A cell with no crop, or that gave nothing at all, is left out
/// (= unreadable, a person types it).
GcCoverReading gcReadCover(Map<GcCellKey, GcCrop> crops, GcSetup setup, GcInferFn infer) {
  final clock = Stopwatch()..start();
  final cells = <GcCell, GcCellRead>{};
  for (final c in gcCells(setup)) {
    final crop = crops[GcCellKey.fromKey(c.key)];
    if (crop == null) continue;
    final cands = gcReadCellCrop(crop, infer);
    if (cands.isNotEmpty) cells[c] = gcCellRead(cands);
  }
  final seatCrop = crops[GcCellKey.seat];
  final seat = seatCrop == null ? null : gcReadSeatCrop(seatCrop, infer);
  return GcCoverReading(cells: cells, seat: seat, took: clock.elapsed);
}
