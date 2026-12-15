// Independent review of grade_cam_rules.dart: tests that show real gaps fail on purpose (marked BUG in the name);
// the others are controls that pass.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_rules.dart';

const _setup = GcSetup(questions: 4, questionMax: [10], courseworkMax: 20);

Map<GcCell, GcCellRead> _sure(GcSetup s, List<num?> q, num? w, num? c, num? t, {num? box}) => {
      for (var i = 0; i < s.questions; i++) GcCell(GcField.question, i): GcCellRead.sure(i < q.length ? q[i] : null),
      const GcCell(GcField.written): GcCellRead.sure(w),
      const GcCell(GcField.coursework): GcCellRead.sure(c),
      const GcCell(GcField.totalTable): GcCellRead.sure(t),
      const GcCell(GcField.totalBox): GcCellRead.sure(box),
    };

const _q0 = GcCell(GcField.question, 0);
const _w = GcCell(GcField.written);
const _t = GcCell(GcField.totalTable);

GcSeatRead _seat(List<List<GcCand>> d) => GcSeatRead(d);

void main() {
  group('auto-accept', () {
    test('BUG the same look-alike digit misread in question, written and total is auto-accepted', () {
      // True cover: 1,5,7,8 / 21 / 10 / 31. The writer's "1" looks like a 7 in all three cells; the reader says 7 at
      // 0.9 with the true 1 as a 0.1 look-alike runner-up everywhere. Both readings satisfy every check.
      final m = {
        ..._sure(_setup, [7, 5, 7, 8], 27, 10, 37),
        _q0: const GcCellRead([GcCand(7, .9), GcCand(1, .1)]),
        _w: const GcCellRead([GcCand(27, .9), GcCand(21, .1)]),
        _t: const GcCellRead([GcCand(37, .9), GcCand(31, .1)]),
      };
      final d = gcDecide(_setup, m);
      expect(d.values!.total, 37); // the wrong total
      expect(d.outcome, GcOutcome.needsLook, reason: 'a second reading made only of look-alike runner-ups adds up too');
    });

    test('the correlated look-alike case is flagged as a pitfall (replaces the dead single-swap rule)', () {
      // 1 read as 7 in q1, the written subtotal and the total: the sums stay right.
      var m = _sure(_setup, [1, 5, 7, 8], 21, 10, 31);
      m[const GcCell(GcField.question, 0)] = const GcCellRead([GcCand(7, .9), GcCand(1, .1)]);
      m[_w] = const GcCellRead([GcCand(27, .9), GcCand(21, .1)]);
      m[const GcCell(GcField.totalTable)] = const GcCellRead([GcCand(37, .9), GcCand(31, .1)]);
      final d = gcDecide(_setup, m);
      expect(d.outcome, GcOutcome.needsLook);
      expect(d.looks.any((l) => l.reason == GcLookReason.pitfall), isTrue);
    });

    test('control: decisions equal a brute-force enumeration on small random covers', () {
      final rnd = math.Random(3);
      const s = GcSetup(questions: 3, questionMax: [10], courseworkMax: 10, halfMarks: true);
      for (var n = 0; n < 400; n++) {
        GcCellRead cell(num max, {bool empty = false}) {
          final k = 1 + rnd.nextInt(3);
          final vals = <num?>{};
          while (vals.length < k) {
            vals.add(empty && rnd.nextInt(5) == 0 ? null : rnd.nextInt((max * 2).toInt() + 1) / 2);
          }
          final ps = [for (var i = 0; i < k; i++) rnd.nextDouble() + .01]..sort((a, b) => b.compareTo(a));
          final sum = ps.reduce((a, b) => a + b);
          var i = 0;
          return GcCellRead([for (final v in vals) GcCand(v, ps[i++] / sum)]);
        }

        final m = <GcCell, GcCellRead>{
          for (var i = 0; i < 3; i++) GcCell(GcField.question, i): cell(3, empty: true),
          _w: cell(9),
          const GcCell(GcField.coursework): cell(2),
          _t: cell(11),
          const GcCell(GcField.totalBox): cell(11, empty: true),
        };
        final order = gcCells(s);
        final scores = <double>[];
        void walk(int i, double sc, List<num?> picked) {
          if (i == order.length) {
            final v = GcValues(questions: picked.sublist(0, 3), written: picked[3], coursework: picked[4], totalTable: picked[5], totalBox: picked[6]);
            if (picked[3] != null && picked[4] != null && picked[5] != null && gcCheckValues(s, v).isEmpty) scores.add(sc);
            return;
          }
          for (final k in m[order[i]]!.cands) {
            walk(i + 1, sc + math.log(k.p), [...picked, k.value]);
          }
        }

        walk(0, 0, []);
        scores.sort((a, b) => b.compareTo(a));
        final d = gcDecide(s, m);
        expect(d.values == null, scores.isEmpty);
        if (scores.length > 1) expect(d.margin, closeTo(scores[0] - scores[1], 1e-9));
        if (scores.length == 1) expect(d.margin, isNull);
      }
    });

    test('BUG beam pruning hides an existing consistent reading and blames the cover (arithError)', () {
      const s = GcSetup(questions: 10, questionMax: [50], courseworkMax: 20, halfMarks: true);
      final m = <GcCell, GcCellRead>{
        _q0: const GcCellRead([GcCand(25, .999), GcCand(24.5, .0009)]),
        for (var i = 1; i < 10; i++)
          GcCell(GcField.question, i): GcCellRead([GcCand(25, .9), GcCand(25 + i, .04), GcCand(35 + i, .03), GcCand(13 - i, .03)]),
        _w: GcCellRead.sure(249.5),
        const GcCell(GcField.coursework): GcCellRead.sure(20),
        _t: GcCellRead.sure(269.5),
        const GcCell(GcField.totalBox): GcCellRead.sure(null),
      };
      final wide = gcDecide(s, m, th: const GcThresholds(beam: 1 << 20));
      expect(wide.outcome, GcOutcome.needsLook); // control: without pruning the reader's own runner-up explains it
      expect(wide.values!.questions[0], 24.5);
      final d = gcDecide(s, m);
      expect(d.outcome, GcOutcome.needsLook, reason: 'q1 = 24.5 is in the candidates and adds up: a misread, not a cover error');
    });

    test('control: 10 questions x 4 candidates, worst case spread, stays fast', () {
      const s = GcSetup(questions: 10, questionMax: [50], courseworkMax: 50, practical: true, practicalMax: 50, halfMarks: true);
      final m = <GcCell, GcCellRead>{
        for (var i = 0; i < 10; i++)
          GcCell(GcField.question, i): GcCellRead([GcCand(25, .4), GcCand(25 + i + .5, .3), GcCand(36 + i, .2), GcCand(12 - i, .1)]),
        _w: const GcCellRead([GcCand(250, .4), GcCand(251.5, .3), GcCand(256, .2), GcCand(null, .1)]),
        const GcCell(GcField.coursework): const GcCellRead([GcCand(20, .4), GcCand(21, .3), GcCand(26, .2), GcCand(27, .1)]),
        const GcCell(GcField.practical): const GcCellRead([GcCand(20, .4), GcCand(21, .3), GcCand(26, .2), GcCand(27, .1)]),
        _t: const GcCellRead([GcCand(290, .4), GcCand(291, .3), GcCand(296, .2), GcCand(297, .1)]),
        const GcCell(GcField.totalBox): const GcCellRead([GcCand(290, .4), GcCand(291, .3), GcCand(296, .2), GcCand(null, .1)]),
      };
      gcDecide(s, m); // warm up
      // Best of three batches, so a busy machine (parallel test run) does not fail it.
      var best = double.infinity;
      for (var run = 0; run < 3; run++) {
        final sw = Stopwatch()..start();
        for (var i = 0; i < 20; i++) {
          gcDecide(s, m);
        }
        if (sw.elapsedMilliseconds / 20 < best) best = sw.elapsedMilliseconds / 20;
      }
      expect(best, lessThan(50));
    });
  });

  group('seat number', () {
    test('BUG review mode: a 0.97 digit is accepted although its runner-up is the next student in the sheet', () {
      final s = _seat([
        [const GcCand(1, .99)],
        [const GcCand(2, .99)],
        [const GcCand(3, .97), const GcCand(8, .03)],
      ]);
      // The same read at 0.93 / 0.07 is refused; at 0.97 / 0.03 a 3 % chance of the wrong student passes unseen.
      expect(gcSeatInSheet(s, {'123', '128'}), isNull);
    });

    test('BUG review mode: a 0.90 digit passes when the neighbour code is a runner-up under 0.05, or not listed', () {
      final low = _seat([
        [const GcCand(1, .99)],
        [const GcCand(2, .99)],
        [const GcCand(3, .90), const GcCand(8, .04), const GcCand(5, .03), const GcCand(9, .03)],
      ]);
      expect(gcSeatInSheet(low, {'123', '128'}), isNull);
      final topOnly = _seat([
        [const GcCand(1, .90)],
        [const GcCand(2, .90)],
        [const GcCand(3, .90)],
      ]); // joint confidence 0.73, sheet full of neighbours
      expect(gcSeatInSheet(topOnly, {'123', '124', '133', '223'}), isNull);
    });

    test('BUG a dropped digit is a valid shorter code when the sheet has codes of several lengths', () {
      // Seats 1..300: the cover says 123, one box was missed, the reader gives "12" surely.
      final s = _seat([
        [const GcCand(1, .99)],
        [const GcCand(2, .99)],
      ]);
      expect(gcSeatInSheet(s, {for (var i = 1; i <= 300; i++) '$i'}), isNull, reason: 'no length / box-count check in review mode');
    });
  });

  group('codes and sheet marks', () {
    test('BUG Excel forms of a code are not normalised', () {
      expect(gcNormCode('1.2345E+4'), '12345');
      expect(gcNormCode('١٢٣٤٥٫٠'), '12345'); // Arabic decimal separator
      expect(gcNormCode('${String.fromCharCode(0x202B)}12345${String.fromCharCode(0x202C)}'), '12345'); // bidi embedding marks
      expect(gcNormCode('12345\t'), '12345');
    });

    test('dashes are dropped on purpose: a handwritten seat number has none, so "12-3" in a sheet must match 123', () {
      expect(gcNormCode('12-3'), '123');
    });

    test('BUG a negative or odd sheet mark is read as a normal mark, NaN throws', () {
      expect(gcParseMark('-5'), isNot(5)); // the dash is dropped by gcNormCode
      expect(gcParseMark('0x1A'), isNull); // num.tryParse reads hex: 26
      const v = GcValues(questions: [5, 6], written: 11, coursework: 15, totalTable: 26);
      expect(() => gcCompareWithSheet(v, {GcMark.total: 'NaN'}), returnsNormally);
    });

    test('BUG two values off the half grid compare as equal (null == null)', () {
      const v = GcValues(questions: [5, 6], written: 11, coursework: 7.25, totalTable: 18.25);
      expect(gcCompareWithSheet(v, {GcMark.coursework: '7.3'}), isNotEmpty);
    });

    test('BUG a sheet with no mapped mark column "matches" every cover', () {
      const v = GcValues(questions: [5, 6], written: 11, coursework: 15, totalTable: 26);
      // Nothing was compared, yet the answer is the same as a full match: the caller cannot tell.
      expect(gcCompareWithSheet(v, const {}), isNotEmpty);
    });
  });
}
