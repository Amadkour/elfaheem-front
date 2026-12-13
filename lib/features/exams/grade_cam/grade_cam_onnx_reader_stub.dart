// Grade Cam: the web cannot run the on-device models (no dart:ffi), so the reader there reads nothing and says so:
// every cover is typed by a person, and the entry page tells the user that reading needs the phone app.
library;

import 'grade_cam_reader.dart';
import 'grade_cam_rules.dart';
import 'vision/cell_crops.dart';
import 'vision/cover_template.dart';

GcCellReader createOnnxGcCellReader() => GcUnsupportedReader();

/// "Not supported here": loads nothing, reads nothing.
class GcUnsupportedReader implements GcCellReader {
  @override
  bool get available => false;

  @override
  String? get unavailableReason => 'no dart:ffi on this platform';

  @override
  Future<void> load() async {}

  @override
  Future<GcCoverReading> read(Map<GcCellKey, GcCrop> crops, GcSetup setup) async => GcCoverReading.unreadable;

  @override
  void dispose() {}
}
