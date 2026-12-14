import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_rules.dart';

const _setup = GcSetup(questions: 4, questionMax: [10], courseworkMax: 20);
const _setupP = GcSetup(questions: 3, questionMax: [10], courseworkMax: 10, practical: true, practicalMax: 10);
const _setupHalf = GcSetup(questions: 2, questionMax: [5], courseworkMax: 10, halfMarks: true);

/// A cover read with certainty: q values, written, coursework, total, box (null = empty).
Map<GcCell, GcCellRead> _sure(GcSetup s, List<num?> q, num? w, num? c, num? t, {num? box, num? p}) => {
      for (var i = 0; i < s.questions; i++) GcCell(GcField.question, i): GcCellRead.sure(i < q.length ? q[i] : null),
      const GcCell(GcField.written): GcCellRead.sure(w),
      const GcCell(GcField.coursework): GcCellRead.sure(c),
      if (s.practical) const GcCell(GcField.practical): GcCellRead.sure(p),
      const GcCell(GcField.totalTable): GcCellRead.sure(t),
      const GcCell(GcField.totalBox): GcCellRead.sure(box),
    };

Map<GcCell, GcCellRead> _with(Map<GcCell, GcCellRead> m, GcCell c, List<GcCand> cands) => {...m, c: GcCellRead(cands)};

const _q0 = GcCell(GcField.question, 0);
const _q1 = GcCell(GcField.question, 1);
const _w = GcCell(GcField.written);
const _cw = GcCell(GcField.coursework);
const _t = GcCell(GcField.totalTable);
const _box = GcCell(GcField.totalBox);

void main() {
  group('setup', () {
    test('valid and invalid setups', () {
      expect(_setup.problem, isNull);
      expect(_setup.writtenMax, 40);
      expect(_setup.totalMax, 60);
      expect(_setupP.totalMax, 50);
      expect(const GcSetup(questions: 0, questionMax: [5], courseworkMax: 0).problem, 'questions_range');
      expect(const GcSetup(questions: 11, questionMax: [5], courseworkMax: 0).problem, 'questions_range');
      expect(const GcSetup(questions: 3, questionMax: [5, 5], courseworkMax: 0).problem, 'question_max_count');
      expect(const GcSetup(questions: 2, questionMax: [5, 0], courseworkMax: 0).problem, 'question_max_positive');
      expect(const GcSetup(questions: 2, questionMax: [5], courseworkMax: 0, practical: true).problem, 'max_positive');
      final per = const GcSetup(questions: 3, questionMax: [5, 10, 15], courseworkMax: 0);
      expect(per.writtenMax, 30);
      expect(per.maxOfQuestion(2), 15);
      expect(GcSetup.fromJson(per.toJson()).writtenMax, 30);
    });
  });

  group('clean covers', () {
    test('all sure and consistent → clean', () {
      final d = gcDecide(_setup, _sure(_setup, [5, 6, 7, 8], 26, 15, 41, box: 41));
      expect(d.outcome, GcOutcome.clean);
      expect(d.values!.written, 26);
      expect(d.values!.total, 41);
      expect(d.looks, isEmpty);
    });

    test('empty big box is allowed', () {
      expect(gcDecide(_setup, _sure(_setup, [5, 6, 7, 8], 26, 15, 41)).outcome, GcOutcome.clean);
    });

    test('an empty question counts as zero', () {
      final d = gcDecide(_setup, _sure(_setup, [5, null, 7, 8], 20, 15, 35));
      expect(d.outcome, GcOutcome.clean);
      expect(d.values!.questions[1], isNull);
    });

    test('practical is added to the total', () {
      expect(gcDecide(_setupP, _sure(_setupP, [5, 5, 5], 15, 8, 30, p: 7)).outcome, GcOutcome.clean);
      expect(gcDecide(_setupP, _sure(_setupP, [5, 5, 5], 15, 8, 23, p: 7)).outcome, GcOutcome.arithError);
    });

    test('half marks when enabled', () {
      expect(gcDecide(_setupHalf, _sure(_setupHalf, [2.5, 3], 5.5, 4, 9.5)).outcome, GcOutcome.clean);
    });

    test('a seat not accepted keeps a clean reading from being clean', () {
      final d = gcDecide(_setup, _sure(_setup, [5, 6, 7, 8], 26, 15, 41), seatOk: false);
      expect(d.outcome, GcOutcome.needsLook);
      expect(d.values, isNotNull);
    });
  });

  group('arithmetic errors on the cover', () {
    test('sum of questions differs from written', () {
      final d = gcDecide(_setup, _sure(_setup, [5, 6, 7, 8], 25, 15, 40));
      expect(d.outcome, GcOutcome.arithError);
      final i = d.issues.firstWhere((x) => x.check == GcCheck.sumQuestions);
      expect(i.computed, 26);
      expect(i.written, 25);
    });

    test('written + coursework differs from total', () {
      final d = gcDecide(_setup, _sure(_setup, [5, 6, 7, 8], 26, 15, 40));
      expect(d.outcome, GcOutcome.arithError);
      expect(d.issues.single.check, GcCheck.total);
      expect(d.issues.single.computed, 41);
    });

    test('table total differs from the big box', () {
      final d = gcDecide(_setup, _sure(_setup, [5, 6, 7, 8], 26, 15, 41, box: 14));
      expect(d.outcome, GcOutcome.arithError);
      expect(d.issues.single.check, GcCheck.boxTotal);
    });

    test('a value over its maximum is impossible, never accepted', () {
      final d = gcDecide(_setup, _sure(_setup, [12, 6, 7, 1], 26, 15, 41));
      expect(d.outcome, GcOutcome.needsLook);
      expect(d.looks.single.cell, _q0);
      expect(d.looks.single.reason, GcLookReason.impossible);
    });

    test('a half mark when half marks are off is impossible', () {
      final d = gcDecide(_setup, _sure(_setup, [5.5, 6, 7, 7.5], 26, 15, 41));
      expect(d.outcome, GcOutcome.needsLook);
      expect(d.looks.map((l) => l.reason).toSet(), {GcLookReason.impossible});
    });

    test('an empty written cell is never accepted', () {
      final d = gcDecide(_setup, _sure(_setup, [5, 6, 7, 8], null, 15, 41));
      expect(d.outcome, GcOutcome.needsLook);
      expect(d.looks.single.reason, GcLookReason.emptyRequired);
    });

    test('gcCheckValues on typed values', () {
      expect(gcCheckValues(_setup, const GcValues(questions: [5, 6, 7, 8], written: 26, coursework: 15, totalTable: 41)), isEmpty);
      expect(gcCheckValues(_setup, const GcValues(questions: [5, 6, 7, 8], written: 26, coursework: null, totalTable: 26)), isEmpty);
      expect(gcCheckValues(_setup, const GcValues(questions: [5, 6, 7, 8], written: 26, coursework: 25, totalTable: 51)).single.check, GcCheck.overMax);
    });
  });

  group('the arithmetic decides between readings', () {
    test('a misread digit is corrected by the sum only when the cell itself is unsure → person', () {
      // q1 read 6 (0.6) or 5 (0.4); sum says 5. The top reading is not the consistent one → a person looks.
      final m = _with(_sure(_setup, [5, 6, 7, 8], 25, 15, 40), _q1, const [GcCand(6, .6), GcCand(5, .4)]);
      final d = gcDecide(_setup, m);
      expect(d.outcome, GcOutcome.needsLook);
      expect(d.values!.questions[1], 5);
      expect(d.looks.single.cell, _q1);
      expect(d.looks.single.reason, GcLookReason.ambiguous);
    });

    test('confident top reading confirmed by the sums → clean even with a weak runner-up', () {
      final m = _with(_sure(_setup, [5, 6, 7, 8], 26, 15, 41), _q1, const [GcCand(6, .97), GcCand(8, .03)]);
      expect(gcDecide(_setup, m).outcome, GcOutcome.clean);
    });

    test('low confidence top reading, even if consistent → person', () {
      final m = _with(_sure(_setup, [5, 6, 7, 8], 26, 15, 41), _q1, const [GcCand(6, .8), GcCand(8, .2)]);
      final d = gcDecide(_setup, m);
      expect(d.outcome, GcOutcome.needsLook);
      expect(d.looks.any((l) => l.cell == _q1 && l.reason == GcLookReason.lowConfidence), isTrue);
    });

    test('two misreads that cancel each other: a second consistent reading blocks auto-accept', () {
      // q0 5↔6 and q1 6↔5 both plausible: 5+6 = 6+5, the sums cannot tell.
      var m = _sure(_setup, [5, 6, 7, 8], 26, 15, 41);
      m = _with(m, _q0, const [GcCand(5, .92), GcCand(6, .08)]);
      m = _with(m, _q1, const [GcCand(6, .92), GcCand(5, .08)]);
      // Runner-ups at 8 % are plausible: a second reading that adds up goes to a person whatever the margin.
      expect(gcDecide(_setup, m).outcome, GcOutcome.needsLook);
      m = _with(m, _q0, const [GcCand(5, .97), GcCand(6, .03)]);
      m = _with(m, _q1, const [GcCand(6, .97), GcCand(5, .03)]);
      // Below plausibleMin, the alternative is out-voted by the margin: clean.
      expect(gcDecide(_setup, m).outcome, GcOutcome.clean);
      m = _with(m, _q0, const [GcCand(5, .91), GcCand(6, .09)]);
      m = _with(m, _q1, const [GcCand(6, .91), GcCand(5, .09)]);
      final strict = gcDecide(_setup, m, th: const GcThresholds(jointMargin: 5));
      expect(strict.outcome, GcOutcome.needsLook);
      expect(strict.looks.map((l) => l.cell).toSet(), containsAll([_q0, _q1]));
    });

    test('written and total both misread consistently with a misread question → margin', () {
      // Real cover: 5,6,7,8 / 26 / 15 / 41. A plausible alternative: q3 = 9, written 27, total 42.
      var m = _sure(_setup, [5, 6, 7, 8], 26, 15, 41);
      m = _with(m, const GcCell(GcField.question, 3), const [GcCand(8, .6), GcCand(9, .4)]);
      m = _with(m, _w, const [GcCand(26, .6), GcCand(27, .4)]);
      m = _with(m, _t, const [GcCand(41, .6), GcCand(42, .4)]);
      expect(gcDecide(_setup, m).outcome, GcOutcome.needsLook);
    });

    test('nothing consistent and unsure cells → needs look, not an arithmetic error', () {
      final m = _with(_sure(_setup, [5, 6, 7, 8], 25, 15, 40), _q1, const [GcCand(6, .7), GcCand(8, .3)]);
      final d = gcDecide(_setup, m);
      expect(d.outcome, GcOutcome.needsLook);
      expect(d.values, isNull);
      expect(d.looks.single.cell, _q1);
    });

    test('unreadable cell → needs look', () {
      final m = _with(_sure(_setup, [5, 6, 7, 8], 26, 15, 41), _cw, const []);
      final d = gcDecide(_setup, m);
      expect(d.outcome, GcOutcome.needsLook);
      expect(d.looks.single.reason, GcLookReason.unreadable);
    });

    test('the big box can break a tie', () {
      var m = _sure(_setup, [5, 6, 7, 8], 26, 15, 41, box: 41);
      m = _with(m, _cw, const [GcCand(15, .55), GcCand(16, .45)]);
      m = _with(m, _t, const [GcCand(41, .55), GcCand(42, .45)]);
      // cw/total ambiguous together, but the box says 41 surely → only one consistent reading; still unsure cells.
      final d = gcDecide(_setup, m);
      expect(d.values!.coursework, 15);
      expect(d.outcome, GcOutcome.needsLook); // 0.55 < cellMin
      m = _with(m, _cw, const [GcCand(15, .93), GcCand(16, .07)]);
      m = _with(m, _t, const [GcCand(41, .93), GcCand(42, .07)]);
      m = _with(m, _box, const [GcCand(41, .99)]);
      expect(gcDecide(_setup, m).outcome, GcOutcome.clean);
    });

    test('duplicate candidate values are merged', () {
      final m = _with(_sure(_setup, [5, 6, 7, 8], 26, 15, 41), _q1, const [GcCand(6, .5), GcCand(6, .48), GcCand(8, .02)]);
      expect(gcDecide(_setup, m).outcome, GcOutcome.clean);
    });

    test('ten questions with three candidates each stays fast', () {
      const s = GcSetup(questions: 10, questionMax: [10], courseworkMax: 40);
      final m = <GcCell, GcCellRead>{
        for (var i = 0; i < 10; i++) GcCell(GcField.question, i): const GcCellRead([GcCand(5, .9), GcCand(6, .06), GcCand(3, .04)]),
        _w: const GcCellRead([GcCand(50, .9), GcCand(56, .1)]),
        _cw: const GcCellRead([GcCand(30, .95), GcCand(36, .05)]),
        _t: const GcCellRead([GcCand(80, .9), GcCand(86, .1)]),
        _box: const GcCellRead([GcCand(80, .9), GcCand(null, .1)]),
      };
      final sw = Stopwatch()..start();
      final d = gcDecide(s, m);
      expect(sw.elapsedMilliseconds, lessThan(50));
      expect(d.values!.written, 50);
    });
  });

  group('pitfalls', () {
    test('look-alike pairs by value', () {
      expect(gcIsPitfall(0, 5), isTrue);
      expect(gcIsPitfall(7, 6), isTrue);
      expect(gcIsPitfall(2, 3), isTrue);
      expect(gcIsPitfall(1, 7), isTrue);
      expect(gcIsPitfall(15, 10), isTrue); // differs in one digit, 5/0
      expect(gcIsPitfall(15, 20), isFalse); // two digits differ
      expect(gcIsPitfall(4, 5), isFalse);
      expect(gcIsPitfall(5, 50), isFalse);
    });

    test('a look-alike runner-up that also adds up alone is never auto-accepted', () {
      // q1 = 6 or 7 (pitfall); written given as 26 → 6 adds up; 7 alone would not. Clean.
      final m = _with(_sure(_setup, [5, 6, 7, 8], 26, 15, 41), _q1, const [GcCand(6, .93), GcCand(7, .07)]);
      expect(gcDecide(_setup, m).outcome, GcOutcome.clean);
    });
  });

  group('seat number', () {
    GcSeatRead seat(List<List<GcCand>> d) => GcSeatRead(d);
    test('entry mode needs every digit sure', () {
      final s = seat([
        [const GcCand(1, .99)],
        [const GcCand(2, .99)],
        [const GcCand(3, .99)],
      ]);
      expect(s.text, '123');
      expect(gcSeatAccepted(s), isTrue);
      expect(gcSeatAccepted(s, expectedLength: 4), isFalse);
      expect(gcSeatAccepted(seat([[const GcCand(1, .9)]])), isFalse);
      expect(gcSeatAccepted(seat([[const GcCand(null, .99)]])), isFalse);
    });

    test('review mode accepts a medium read only when no runner-up hits another code', () {
      final s = seat([
        [const GcCand(1, .99)],
        [const GcCand(2, .93), const GcCand(3, .07)],
        [const GcCand(3, .99)],
      ]);
      expect(gcSeatInSheet(s, {'123', '555'}), '123');
      expect(gcSeatInSheet(s, {'123', '133'}), isNull);
      expect(gcSeatInSheet(s, {'999'}), isNull);
    });
  });

  group('codes and the sheet', () {
    test('normalising codes', () {
      expect(gcNormCode('١٢٣٤٥'), '12345');
      expect(gcNormCode(' 12-345 '), '12345');
      expect(gcNormCode('12345.0'), '12345');
      expect(gcNormCode(12345), '12345');
      expect(gcNormCode('۱۲۳'), '123');
    });

    test('one digit apart', () {
      expect(gcOneDigitApart('12345', '12355'), isTrue);
      expect(gcOneDigitApart('12345', '1235'), isTrue);
      expect(gcOneDigitApart('12345', '123456'), isTrue);
      expect(gcOneDigitApart('12345', '12345'), isFalse);
      expect(gcOneDigitApart('12345', '12354'), isFalse);
    });

    test('matching with suggestions, look-alikes first', () {
      expect(gcMatchCode('١٠٠٢', ['1002', '2002']).match, GcCodeMatch.exact);
      final r = gcMatchCode('1007', ['1006', '1004', '100', '9999']);
      expect(r.match, GcCodeMatch.notFound);
      expect(r.suggestions.first, '1006'); // 7/6 look-alike
      expect(r.suggestions, containsAll(['1004', '100']));
      expect(r.suggestions, isNot(contains('9999')));
    });

    test('comparing a cover with a sheet row', () {
      const v = GcValues(questions: [5, 6], written: 11, coursework: 15, totalTable: 26);
      expect(gcCompareWithSheet(v, {GcMark.written: '11', GcMark.coursework: 15, GcMark.total: '٢٦'}), isEmpty);
      final d = gcCompareWithSheet(v, {GcMark.written: 12, GcMark.coursework: '', GcMark.total: 26});
      expect(d.map((x) => x.mark), [GcMark.written, GcMark.coursework]);
      expect(d.first.cover, 11);
      expect(d.first.sheet, 12);
      expect(gcCompareWithSheet(v, {GcMark.total: 26}), isEmpty); // unmapped columns are not compared
      expect(gcParseMark('٧٫٥'), 7.5);
      expect(gcParseMark('7,5'), 7.5);
      expect(gcParseMark('abc'), isNull);
    });
  });
}
