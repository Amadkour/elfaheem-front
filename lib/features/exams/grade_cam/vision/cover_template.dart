// Grade Cam vision: the printed cover (Menoufia University answer booklet) as numbers.
//
// Everything is in the TABLE's frame: the centre lines of the marks table's outer border are the unit square,
// u to the right (0 = the left border, beside «المصحح»), v down (0 = the top border, above the header row). The
// table is what the camera registers on, so the big total box and the seat rule are given in the same frame, even
// though they lie outside the square. Measured on the blank cover (the backend's
// exam_engine/data/builtin_templates/menoufia_cover/blank.jpg) with tool/grade_cam_measure.dart.
library;

import 'gray_image.dart';

/// The cells a cover is cut into. [key] is the grade logic's cell key (`GcCell.key` in grade_cam_rules.dart).
enum GcCellKey {
  q1('q1'),
  q2('q2'),
  q3('q3'),
  q4('q4'),
  q5('q5'),
  q6('q6'),
  q7('q7'),
  q8('q8'),
  q9('q9'),
  q10('q10'),
  written('written'),
  coursework('coursework'),
  practical('practical'),
  totalTable('totalTable'),
  totalBox('totalBox'),
  seat('seat');

  const GcCellKey(this.key);
  final String key;

  /// The 14 cells of the marks column, top to bottom.
  static const tableCells = [q1, q2, q3, q4, q5, q6, q7, q8, q9, q10, written, coursework, practical, totalTable];

  static GcCellKey question(int index) => tableCells[index];

  static GcCellKey? fromKey(String key) {
    for (final k in values) {
      if (k.key == key) return k;
    }
    return null;
  }
}

/// A rectangle in the table frame.
class GcTableRect {
  const GcTableRect(this.u0, this.v0, this.u1, this.v1);
  final double u0, v0, u1, v1;
  double get width => u1 - u0;
  double get height => v1 - v0;
}

class GcCoverTemplate {
  const GcCoverTemplate._();
  static const instance = GcCoverTemplate._();

  /// Table height / width on paper.
  static const aspect = 1.9569;

  /// The 16 horizontal lines (centres): top border, under the header, under Q1 … Q10, under the written total,
  /// coursework, practical, and the bottom border (the last row, the total, is the tall one).
  List<double> get rowLines => _rowLines;
  static const _rowLines = <double>[
    0.0, 0.0585, 0.1199, 0.1813, 0.2426, 0.3037, 0.3652, 0.4266, 0.4879, 0.5491, 0.6107, 0.6725, 0.7520, 0.8143, 0.8764, 1.0, //
  ];

  /// The 4 vertical lines: left border, «المصحح» | «الدرجة», «الدرجة» | «السؤال», right border.
  List<double> get colLines => _colLines;
  static const _colLines = <double>[0.0, 0.3401, 0.6693, 1.0];

  /// The big «مجموع الدرجات» box to the right of the table (centre lines of its border).
  GcTableRect get totalBox => const GcTableRect(1.4735, 0.4758, 2.2135, 0.7659);

  /// The lower slanted rule of the flap, where the seat number is written: its start (lower left) and its end
  /// (upper right, where the printed «رقم الجلوس» begins).
  GcPoint get seatP1 => const GcPoint(0.4720, -0.1743);
  GcPoint get seatP2 => const GcPoint(1.0836, -0.4831);

  /// How far (as a share of the rule's length) the rule is searched for on each side of its expected place.
  double get seatSearch => 0.11;

  /// The writing band over the rule: how far above it and below it, as shares of the rule's length.
  double get seatAbove => 0.17;
  double get seatBelow => 0.045;

  /// The marks cell of a row of the table (between the centre lines of its four borders).
  GcTableRect cell(GcCellKey key, [List<double>? rowV]) {
    assert(key != GcCellKey.seat, 'the seat number is a slanted band, not a rectangle');
    if (key == GcCellKey.totalBox) return totalBox;
    final rows = rowV ?? _rowLines;
    final r = key.index + 1; // row 0 is the header
    return GcTableRect(_colLines[1], rows[r], _colLines[2], rows[r + 1]);
  }
}
