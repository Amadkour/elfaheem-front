// Exam rounds «الدفعات» and periods «الفترات» (D-2800 – D-2812): the parsers, the reopen body, the result scope, the period
// grouping (24 h from the first start, 12 h idle gap, never across rounds), the selection / merge, the duplicate-student
// flag, the pick rule and the new error texts. Pure: no widgets.
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/exams/exam_all.dart';
import 'package:flutter_education_app/features/exams/exam_rounds.dart';
import 'package:flutter_education_app/features/exams/exam_taking.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime _u(int d, int h, [int m = 0]) => DateTime.utc(2026, 12, d, h, m);

RoundAttempt _a(int id, DateTime at, {int? student, int round = 1, String period = '', double? score, int no = 1}) =>
    RoundAttempt(id: id, startedAt: at, studentId: student, roundNo: round, periodId: period, score: score, attemptNo: no);

void main() {
  setUp(() {
    AppConfig.lang = 'ar';
    AppDigits.mode = 'latin';
  });
  tearDown(() => AppDigits.mode = AppDigits.productDefault);

  group('parsers', () {
    test('RoundsInfo reads rounds, periods, key and repeats', () {
      final info = RoundsInfo.fromJson({
        'current': 2,
        'rounds': [
          {
            'no': 2,
            'current': true,
            'label': '',
            'opened_at': '2026-12-18T08:00:00',
            'closed_at': null,
            'retake': true,
            'attempts': 3,
            'students': 3,
            'published_at': null,
            'key': {'all': false, 'count': 0},
            'periods': [],
          },
          {
            'no': 1,
            'label': 'الدفعة الأولى',
            'opened_at': '2026-12-14T08:00:00',
            'closed_at': '2026-12-15T10:00:00',
            'attempts': 40,
            'students': 32,
            'published_at': '2026-12-15T12:00:00',
            'key': {'all': true, 'count': 32},
            'periods': [
              {'id': 'r1-202612140900', 'from': '2026-12-14T09:00:00', 'to': '2026-12-14T11:40:00', 'attempts': 30, 'students': 25, 'submitted': 30, 'graded': 28, 'average': 71.5, 'pass_rate': 0.8},
              {'id': 'r1-202612150800', 'from': '2026-12-15T08:00:00', 'to': '2026-12-15T09:00:00', 'attempts': 10, 'students': 10, 'average': null},
            ],
          },
        ],
        'repeats': {'count': 3, 'student_ids': [5, 6, 7]},
      });
      expect(info.current, 2);
      expect(info.rounds.map((r) => r.no), [1, 2]); // sorted
      expect(info.multi, isTrue);
      expect(info.currentRound!.retake, isTrue);
      expect(info.currentRound!.current, isTrue);
      expect(info.currentRound!.open, isTrue);
      expect(info.currentRound!.name, 'الدفعة 2');
      final r1 = info.round(1)!;
      expect(r1.name, 'الدفعة الأولى');
      expect(r1.published, isTrue);
      expect(r1.keyAll, isTrue);
      expect(r1.keySent, isTrue);
      expect(r1.periods.length, 2);
      expect(r1.periods.first.average, 71.5);
      expect(r1.periods.last.average, isNull);
      expect(r1.periods.first.roundNo, 1);
      expect(info.archived.map((r) => r.no), [1]);
      expect(info.archivedStudents, 32);
      expect(info.allPeriods.length, 2);
      expect(info.period('r1-202612150800')!.students, 10);
      expect(info.period('nope'), isNull);
      expect(info.repeatCount, 3);
      expect(info.repeatStudentIds, [5, 6, 7]);
    });

    test('an older engine without round fields = one round, no bar', () {
      final info = RoundsInfo.fromJson({});
      expect(info.current, 1);
      expect(info.multi, isFalse);
      expect(info.archived, isEmpty);
    });

    test('ReopenPreview', () {
      final p = ReopenPreview.fromJson({
        'status': 'closed',
        'ended': true,
        'paused': false,
        'current_round': 1,
        'round': {
          'no': 1,
          'label': 'x',
          'opened_at': '2026-12-14T08:00:00',
          'attempts': 40,
          'students': 32,
          'unfinished': {'in_progress': 2, 'locked': 1},
          'published': true,
          'key_released': true,
          'unpublished_graded': 4,
        },
        'can_continue': false,
        'continue_block': 'key_released',
        'suggest': 'new_round',
        'suggest_reason': 'window_ended',
        'needs_end': true,
        'offline_out': 0,
      });
      expect(p.students, 32);
      expect(p.unfinished, 3);
      expect(p.canContinue, isFalse);
      expect(p.continueBlock, 'key_released');
      expect(p.suggest, 'new_round');
      expect(p.needsEnd, isTrue);
      expect(p.leakRisk, isTrue);
      expect(p.studentsLine, 'أدّى الاختبار 32 طالبًا حتى الآن');
      expect(p.suggestReasonText, isNotEmpty);
      expect(ReopenPreview.fromJson({'suggest_reason': 'zzz'}).suggestReasonText, '');
      expect(ReopenPreview.fromJson({}).roundsOn, isTrue);
      expect(ReopenPreview.fromJson({'rounds_on': false, 'closed_at': '2026-12-15T10:00:00', 'round': {'last_started_at': '2026-12-15T09:00:00'}}).lastStartedAt, DateTime.utc(2026, 12, 15, 9));
      expect(ReopenPreview.fromJson({}).canContinue, isTrue);
      expect(ReopenPreview.fromJson({}).suggest, 'continue');
      expect(ReopenPreview.fromJson({'continue_block': null}).continueBlock, isNull);
    });

    test('PauseState / results', () {
      expect(PauseState.maybe(null), isNull);
      final s = PauseState.maybe({'at': '2026-12-18T10:00:00', 'note': ' استراحة ', 'seconds_left': 1380})!;
      expect(s.note, 'استراحة');
      expect(s.secondsLeft, 1380);
      expect(s.at, DateTime.utc(2026, 12, 18, 10));
      expect(PauseResult.fromJson({'pause': {'paused': 4, 'offline_out': 1}}).offlineOut, 1);
      expect(ResumeResult.fromJson({'resume': {'resumed': 4, 'ends_at_moved': true}}).endsAtMoved, isTrue);
      final r = ReopenResult.fromJson({'reopen': {'mode': 'new_round', 'round': 2, 'resumed': 0, 'reopened': 0, 'submitted': 3, 'notified': 17}});
      expect(r.newRound, isTrue);
      expect(r.round, 2);
      expect(r.notified, 17);
      expect(ReopenResult.fromJson({}).newRound, isFalse);
      final u = UndoResult.fromJson({'undo': {'current_round': 1, 'status': 'closed'}});
      expect((u.currentRound, u.status), (1, 'closed'));
      expect(RoundPublishResult.fromJson({'round': 2, 'round_published_at': '2026-12-18T10:00:00'}).published, isTrue);
      expect(RoundPublishResult.fromJson({'round': 2, 'round_published_at': null}).published, isFalse);
    });

    test('AllExam paused / currentRound, with and without', () {
      final base = {'id': 1, 'title': 'x', 'status': 'published'};
      final e = AllExam({...base, 'paused': {'at': '2026-12-18T10:00:00', 'note': ''}, 'current_round': 3});
      expect(e.paused, isNotNull);
      expect(e.currentRound, 3);
      final old = AllExam(base);
      expect(old.paused, isNull);
      expect(old.currentRound, 1);
      expect(AllExam({...base, 'paused': null}).paused, isNull);
    });

    test('attemptPaused', () {
      expect(attemptPaused({'paused': null}), isNull);
      expect(attemptPaused({'paused': {'at': '2026-12-18T10:00:00', 'seconds_left': 60}})!.secondsLeft, 60);
      expect(attemptPaused({}), isNull);
    });
  });

  group('reopen body', () {
    test('continue = mode only (+ the new end)', () {
      expect(const ReopenChoice.continued().body, {'mode': 'continue'});
      final b = ReopenChoice.continued(endsAt: _u(20, 10), expectedVersion: 7).body;
      expect(b['mode'], 'continue');
      expect(b['ends_at'], '2026-12-20T10:00:00.000Z');
      expect(b['expected_version'], 7);
      expect(b.containsKey('retake'), isFalse);
    });

    test('new round defaults: keep, no retake, no shuffle, no label', () {
      expect(const ReopenChoice.newRound().body, {'mode': 'new_round', 'retake': false, 'unfinished': 'keep', 'shuffle': false});
    });

    test('new round with every option', () {
      final b = ReopenChoice.newRound(label: ' دفعة المساء ', retake: true, submitUnfinished: true, endsAt: _u(21, 8), shuffle: true).body;
      expect(b, {
        'mode': 'new_round',
        'label': 'دفعة المساء',
        'retake': true,
        'unfinished': 'submit',
        'ends_at': '2026-12-21T08:00:00.000Z',
        'shuffle': true,
      });
    });
  });

  group('ResultScope', () {
    test('current sends nothing', () {
      expect(ResultScope.current.query, isEmpty);
      expect(ResultScope.current.isCurrent, isTrue);
    });

    test('rounds and all', () {
      expect(ResultScope.everything.query, {'round': 'all'});
      expect(ResultScope.round(3).query, {'round': '3'});
      expect(const ResultScope(rounds: {3, 1}).query, {'round': '1,3'});
    });

    test('periods override the round, sorted, and pick is never a query parameter', () {
      final s = ResultScope.periodIds(['r2-202612160800', 'r1-202612140900'], pick: ResultPick.best);
      expect(s.query, {'periods': 'r1-202612140900,r2-202612160800'});
      expect(s.byPeriods, isTrue);
      expect(const ResultScope(all: true, periods: {'r1-202612140900'}).query, {'periods': 'r1-202612140900'});
    });

    test('Data Lab body carries the pick', () {
      expect(ResultScope.current.dataLabBody, {'scope': {'pick': 'last'}});
      expect(ResultScope.round(2).dataLabBody, {'scope': {'round': 2, 'pick': 'last'}});
      expect(ResultScope.everything.withPick(ResultPick.all).dataLabBody, {'scope': {'round': 'all', 'pick': 'all'}});
      expect(
        ResultScope.periodIds(['r1-b', 'r1-a'], pick: ResultPick.best).dataLabBody,
        {'scope': {'periods': ['r1-a', 'r1-b'], 'pick': 'best'}},
      );
    });

    test('round body for publish / key', () {
      expect(ResultScope.roundBody(null), isEmpty);
      expect(ResultScope.roundBody(2), {'round': 2});
    });

    test('equality ignores order', () {
      expect(ResultScope.periodIds(['a', 'b']) == ResultScope.periodIds(['b', 'a']), isTrue);
      expect(ResultScope.round(1) == ResultScope.round(2), isFalse);
      expect(ResultScope.current == const ResultScope(), isTrue);
      expect(ResultScope.round(1).hashCode, ResultScope.round(1).hashCode);
    });
  });

  group('derivePeriods', () {
    test('one sitting inside a day is one period, id from the anchor', () {
      final ps = derivePeriods([_a(1, _u(14, 9)), _a(2, _u(14, 9, 30)), _a(3, _u(14, 11, 40))]);
      expect(ps.length, 1);
      expect(ps.single.id, 'r1-202612140900');
      expect(ps.single.attemptIds, [1, 2, 3]);
      expect(ps.single.to, _u(14, 11, 40));
    });

    test('24 h from the first start: 23:59 stays, 24:00 splits', () {
      // steps under 12 h keep the idle rule quiet, so only the 24 h span decides
      final mid = [_a(1, _u(14, 9)), _a(2, _u(14, 17)), _a(3, _u(15, 1))];
      expect(derivePeriods([...mid, _a(4, _u(15, 8, 59))]).length, 1);
      final split = derivePeriods([...mid, _a(4, _u(15, 9))]);
      expect(split.length, 2);
      expect(split.last.id, 'r1-202612150900');
    });

    test('a 12 h idle gap splits, 11 h 59 does not', () {
      expect(derivePeriods([_a(1, _u(14, 9)), _a(2, _u(14, 20, 59))]).length, 1);
      expect(derivePeriods([_a(1, _u(14, 9)), _a(2, _u(14, 21))]).length, 2);
    });

    test('drifting sessions: day 1 at 10:00, day 2 at 09:00 are two periods', () {
      final ps = derivePeriods([_a(1, _u(14, 10)), _a(2, _u(14, 10, 40)), _a(3, _u(15, 9)), _a(4, _u(15, 9, 50))]);
      expect(ps.length, 2);
      expect(ps[1].attemptIds, [3, 4]);
    });

    test('never crosses a round, even at the same minute', () {
      final ps = derivePeriods([_a(1, _u(14, 9)), _a(2, _u(14, 9, 5), round: 2)]);
      expect(ps.map((p) => p.id), ['r1-202612140900', 'r2-202612140905']);
    });

    test('input order does not matter; a late row is placed by its own start', () {
      final ps = derivePeriods([_a(3, _u(14, 9, 20)), _a(1, _u(14, 9)), _a(9, _u(18, 7)), _a(2, _u(14, 9, 10))]);
      expect(ps.length, 2);
      expect(ps.first.attemptIds, [1, 2, 3]);
      expect(ps.last.attemptIds, [9]);
    });

    test('empty', () => expect(derivePeriods(const []), isEmpty));
  });

  group('PeriodSelection', () {
    const p1 = 'r1-202612140900', p2 = 'r1-202612150800', p3 = 'r2-202612170900';

    test('toggle, merge flag, rounds touched', () {
      var s = const PeriodSelection();
      expect(s.isEmpty, isTrue);
      s = s.toggle(p1);
      expect(s.isMerge, isFalse);
      s = s.toggle(p3);
      expect(s.isMerge, isTrue);
      expect(s.rounds, {1, 2});
      s = s.toggle(p1);
      expect(s.ids, {p3});
    });

    test('prune drops periods the server no longer lists, silently', () {
      final s = PeriodSelection({p1, p2, 'r9-x'}).prune([p1, p3]);
      expect(s.ids, {p1});
    });

    test('encode / decode round trip; garbage decodes to empty entries', () {
      final s = PeriodSelection({p3, p1});
      expect(s.encode(), '$p1,$p3');
      expect(PeriodSelection.decode(s.encode()).ids, {p1, p3});
      expect(PeriodSelection.decode('junk,,  ').isEmpty, isTrue);
      expect(PeriodSelection.decode(null).isEmpty, isTrue);
    });

    test('scope: empty = current round, else the periods', () {
      expect(const PeriodSelection().scope(), ResultScope.current);
      expect(PeriodSelection({p1, p2}).scope().query, {'periods': '$p1,$p2'});
      expect(PeriodSelection({p1}).scope(pick: ResultPick.all).pick, ResultPick.all);
    });

    test('withRound ticks / unticks a whole round, totals sum the picked periods', () {
      const periods = [
        ExamPeriod(id: p1, attempts: 30, students: 25),
        ExamPeriod(id: p2, attempts: 10, students: 10),
        ExamPeriod(id: p3, attempts: 5, students: 5),
      ];
      var s = const PeriodSelection().withRound(periods.take(2), true);
      expect(s.ids, {p1, p2});
      final t = s.totals(periods);
      expect((t.count, t.attempts, t.students), (2, 40, 35));
      s = s.toggle(p3).withRound(periods.take(2), false);
      expect(s.ids, {p3});
    });
  });

  group('duplicateStudents', () {
    test('a student in two different periods is flagged, in one period twice is not', () {
      final rows = [
        _a(1, _u(14, 9), student: 5, period: 'r1-a'),
        _a(2, _u(15, 9), student: 5, period: 'r1-b'),
        _a(3, _u(14, 9), student: 6, period: 'r1-a'),
        _a(4, _u(14, 10), student: 6, period: 'r1-a', no: 2),
        _a(5, _u(14, 9), student: 7, period: 'r1-a'),
        _a(6, _u(20, 9), student: 7, period: 'r2-c'),
      ];
      expect(duplicateStudents(rows), {5, 7});
    });

    test('guests and period-less rows are ignored', () {
      expect(duplicateStudents([_a(1, _u(14, 9), period: 'r1-a'), _a(2, _u(15, 9), period: 'r1-b'), _a(3, _u(15, 9), student: 5), _a(4, _u(16, 9), student: 5)]), isEmpty);
    });
  });

  group('pickAttempts', () {
    final rows = [
      _a(1, _u(14, 9), student: 5, score: 80, no: 1),
      _a(2, _u(15, 9), student: 5, score: 60, no: 2),
      _a(3, _u(14, 9), student: 6, score: 70),
      _a(4, _u(14, 9), period: 'g'), // a guest
      _a(5, _u(16, 9), student: 7, score: null),
      _a(6, _u(14, 9), student: 7, score: 10),
    ];

    test('last = the latest start per student, order kept, guests kept', () {
      expect(pickAttempts(rows, ResultPick.last).map((r) => r.id), [2, 3, 4, 5]);
    });

    test('best = the highest score; a missing score is lowest', () {
      expect(pickAttempts(rows, ResultPick.best).map((r) => r.id), [1, 3, 4, 6]);
    });

    test('all keeps every row', () {
      expect(pickAttempts(rows, ResultPick.all).length, rows.length);
    });

    test('ties go to the later attempt', () {
      final tie = [_a(1, _u(14, 9), student: 5, score: 50), _a(2, _u(14, 9), student: 5, score: 50, no: 2)];
      expect(pickAttempts(tie, ResultPick.best).single.id, 2);
      expect(pickAttempts(tie, ResultPick.last).single.id, 2);
    });
  });

  group('labels and texts', () {
    test('periodStudentsText follows the Arabic plural forms', () {
      expect(periodStudentsText(1), 'طالب واحد');
      expect(periodStudentsText(2), 'طالبان');
      expect(periodStudentsText(5), '5 طلاب');
      expect(periodStudentsText(32), '32 طالبًا');
      AppConfig.lang = 'en';
      expect(periodStudentsText(1), '1 student');
      expect(periodStudentsText(32), '32 students');
    });

    test('periodLabel: day, time span and students; periodRoundOf', () {
      final p = ExamPeriod(id: 'r1-202612140900', from: _u(14, 9), to: _u(14, 11, 40), students: 32);
      final l = periodLabel(p);
      expect(l, contains('32'));
      expect(l, contains(' – '));
      expect(periodLabel(p, withStudents: false), isNot(contains('32')));
      expect(periodLabel(const ExamPeriod(id: 'x', students: 3)), periodStudentsText(3));
      expect(periodRoundOf('r12-202612140900'), 12);
      expect(periodRoundOf('zz'), 0);
    });

    test('roundName', () {
      expect(roundName(3), 'الدفعة 3');
      expect(roundName(3, ' مساء '), 'مساء');
      AppConfig.lang = 'en';
      expect(roundName(2), 'Round 2');
    });

    test('every new code has a text in both languages, and examCodeText knows the student ones', () {
      const codes = [
        'sat_before', 'key_seen', 'exam_paused', 'exam_not_paused', 'exam_not_running', 'key_released', 'ends_at_required',
        'round_conflict', 'round_has_attempts', 'round_not_found', 'round_running', 'stale_version', 'no_round', 'exam_published',
        'bad_mode', 'bad_unfinished', 'bad_ends_at', 'bad_round',
      ];
      for (final lang in ['ar', 'en']) {
        AppConfig.lang = lang;
        for (final c in codes) {
          final text = roundCodeText(c);
          expect(text, isNotNull, reason: c);
          expect(text, isNot(c), reason: c);
        }
      }
      expect(roundCodeText('something_else'), isNull);
      AppConfig.lang = 'ar';
      expect(examCodeText('sat_before'), 'أدّيت هذا الاختبار في دفعة سابقة');
      expect(examCodeText('key_seen'), roundCodeText('key_seen'));
      expect(examCodeText('exam_paused'), roundCodeText('exam_paused'));
      expect(examCodeText('unknown_code'), 'unknown_code');
    });
  });
}
