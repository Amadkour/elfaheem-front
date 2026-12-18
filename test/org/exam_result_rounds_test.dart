// Exam rounds on the results page (F3, D-2807 – D-2809): the current view exports the current round only, the archive
// exports the ticked periods with «الفترة» / «الدفعة» columns, a merge flags the students in two periods and draws them by
// the pick rule (last / best / all), the Data Lab gets the scope, and an exam with one round shows no switch.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/exams/exam_rounds.dart';
import 'package:flutter_education_app/features/exams/hub/result/exam_get_result_screen.dart';
import 'package:flutter_education_app/features/exams/hub/result/exam_result_data.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_report.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../ui/layout_harness.dart';

Map<String, dynamic> _exam({int round = 1}) => {
      'id': 9,
      'title': 'Physics midterm',
      'course_id': 7,
      'status': 'closed',
      'results_policy': 'when_published',
      'settings': const {},
      'max_score': 20,
      'current_round': round,
      'round_opened_at': round > 1 ? '2026-12-16T09:00:00' : null,
      'sections': const [],
    };

const _p1 = 'r1-202612140900', _p2 = 'r1-202612150900', _p3 = 'r2-202612160900';

Map<String, dynamic> _attempt(int id, int? student, double score, {int round = 1, String period = _p1, String started = '2026-12-14T09:10:00'}) => {
      'id': id,
      'student_id': student,
      'state': 'graded',
      'score': score,
      'max_score': 20,
      'percentage': score * 5,
      'passed': score >= 10,
      'needs_review': false,
      'started_at': started,
      'round_no': round,
      'period_id': period,
    };

/// Student 11 sat in period 1 (12/20) and again in period 3 of round 2 (18/20); 12 only in period 2; 13 only in period 3.
final _merged = {
  'items': [
    _attempt(1, 11, 12, period: _p1),
    _attempt(2, 12, 8, period: _p2, started: '2026-12-15T09:05:00'),
    _attempt(3, 11, 18, round: 2, period: _p3, started: '2026-12-16T09:10:00'),
    _attempt(4, 13, 15, round: 2, period: _p3, started: '2026-12-16T09:20:00'),
  ],
};
const _names = {11: 'Sara', 12: 'Omar', 13: 'Lina'};

ResultsBoard _archiveBoard(ResultPick pick) => ResultsBoard.fromSources(
      exam: _exam(round: 3),
      attempts: _merged,
      names: _names,
      scope: ResultScope.periodIds({_p1, _p2, _p3}, pick: pick),
      degrees: {
        'items': [
          {'student_id': 99, 'score': 10, 'max_score': 20},
        ],
      },
      withQuestions: false,
    );

void main() {
  setUp(() => AppConfig.lang = 'en');

  group('export', () {
    test('the current view exports the current round only, named after it, with no period column for one period', () {
      final b = ResultsBoard.fromSources(exam: _exam(round: 2), attempts: {
        'items': [_attempt(3, 11, 18, round: 2, period: _p3), _attempt(4, 13, 15, round: 2, period: _p3, started: '2026-12-16T09:20:00')],
      }, names: _names);
      expect(b.multiRound, isTrue);
      expect(b.archived, isFalse);
      final x = examHubResultsExport(b);
      expect(x.fileName, 'Physics midterm — Round 2');
      expect(x.meta.first, allOf(startsWith('Round 2 · '), contains(' to ')));
      expect([for (final c in x.columns) c.id], isNot(contains('period')));
      expect([for (final c in x.columns) c.id], isNot(contains('round')));
      expect(x.rows, hasLength(2));
    });

    test('an exam with one round exports exactly as before', () {
      final b = ResultsBoard.fromSources(exam: _exam(), attempts: {'items': [_attempt(1, 11, 12)]}, names: _names);
      final x = examHubResultsExport(b);
      expect(x.fileName, 'Physics midterm');
      expect(x.meta.first, startsWith('Students: 1'));
    });

    test('the archive exports the ticked periods with a period and a round column, never the imported totals', () {
      final b = _archiveBoard(ResultPick.all);
      final x = examHubResultsExport(b);
      expect(x.fileName, 'Physics midterm — Archive');
      expect(x.meta.first, startsWith('From the archive: 3 periods · Round 1, Round 2'));
      final keys = [for (final c in x.columns) c.id];
      expect(keys.sublist(0, 3), ['student', 'round', 'period']);
      expect(x.rows, hasLength(4)); // every attempt, no imported total (student 99)
      final sara = [for (final r in x.rows) if (r['student'] == 'Sara') r];
      expect({for (final r in sara) r['round']}, {'Round 1', 'Round 2'});
      for (final r in x.rows) {
        expect('${r['period']}', isNotEmpty);
      }
    });

    test('the calls: the current view asks round=current, the archive the sorted period ids, a round publish its round', () async {
      final api = FakeApi({
        'GET /api/v1/exam/exams/9/attempts': (_) => {'items': []},
        'GET /api/v1/exam/exams/9/omr/results': (_) => {'students': []},
        'POST /api/v1/exam/exams/9/results/publish': (_) => _exam(),
        'POST /api/v1/exam/exams/9/answer-key/send': (_) => {'sent': 1},
      }, latency: const Duration(milliseconds: 1))..install();
      addTearDown(api.uninstall);
      await ApiClient().primeSession();
      await ResultsHubApi().attempts(9, scope: ResultScope.current);
      await ResultsHubApi().attempts(9, scope: ResultScope.periodIds({_p3, _p1}));
      await ResultsHubApi().omrResults(9, scope: ResultScope.periodIds({_p2}));
      expect([for (final c in api.calls) c.key], [
        'GET /api/v1/exam/exams/9/attempts?round=current',
        'GET /api/v1/exam/exams/9/attempts?periods=$_p1,$_p3',
        'GET /api/v1/exam/exams/9/omr/results?include=questions&periods=$_p2',
      ]);
      expect(ResultsHubApi.roundKeyBody(1, confirmLeak: true), {'all': true, 'explain': true, 'round': 1, 'confirm_leak': true});
      expect(ResultsHubApi.roundKeyBody(2), {'all': true, 'explain': true, 'round': 2});
    });
  });

  group('merge', () {
    test('a student in two periods is flagged; last keeps the latest, best the highest, all every attempt', () {
      final last = _archiveBoard(ResultPick.last);
      expect(last.stats.entries, hasLength(3));
      final sara = last.stats.entries.firstWhere((e) => e.studentId == 11);
      expect(sara.repeated, isTrue);
      expect(sara.periodCount, 2);
      expect(sara.score, 18);
      expect(last.repeatedStudents, 1);
      expect(last.stats.entries.where((e) => e.repeated), hasLength(1));

      final best = _archiveBoard(ResultPick.best);
      expect(best.stats.entries.firstWhere((e) => e.studentId == 11).score, 18);

      final all = _archiveBoard(ResultPick.all);
      expect(all.stats.entries.where((e) => e.studentId == 11).map((e) => e.score).toList()..sort(), [12, 18]);
      expect(all.stats.entries.where((e) => e.studentId == 11).every((e) => e.repeated), isTrue);
    });

    test('best keeps the earlier attempt when it scored higher', () {
      final b = ResultsBoard.fromSources(exam: _exam(round: 2), attempts: {
        'items': [_attempt(1, 11, 19, period: _p1), _attempt(3, 11, 9, round: 2, period: _p3, started: '2026-12-16T09:10:00')],
      }, scope: ResultScope.periodIds({_p1, _p3}, pick: ResultPick.best));
      expect(b.stats.entries.single.score, 19);
      expect(b.stats.entries.single.repeated, isTrue);
    });

    test('the Data Lab gets the scope with the pick from the archive, nothing for the current round', () {
      expect(resultLabScopeBody(_archiveBoard(ResultPick.best)), {
        'scope': {
          'periods': [_p1, _p2, _p3],
          'pick': 'best',
        },
      });
      final current = ResultsBoard.fromSources(exam: _exam(round: 2), attempts: {'items': []});
      expect(resultLabScopeBody(current), isEmpty);
      expect(resultLabScopeLine(current), contains('Round 2'));
      expect(resultLabScopeLine(ResultsBoard.fromSources(exam: _exam(), attempts: {'items': []})), isNull);
    });

    test('the current board with a period chip sends that period to the Data Lab (review nit)', () {
      final b = ResultsBoard.fromSources(exam: _exam(round: 2), attempts: {
        'items': [_attempt(3, 11, 18, round: 2, period: _p3, started: '2026-12-16T09:10:00')],
      }, onlyPeriod: _p3, names: _names);
      expect(resultLabScopeBody(b), {
        'scope': {
          'periods': [_p3],
          'pick': 'last',
        },
      });
      expect(resultLabScopeLine(b), contains('chosen period'));
    });

    test('a period chip narrows the current round on the device and keeps every period for the chips', () {
      final b = ResultsBoard.fromSources(exam: _exam(), attempts: {
        'items': [_attempt(1, 11, 12, period: _p1), _attempt(2, 12, 8, period: _p2, started: '2026-12-15T09:05:00')],
      }, onlyPeriod: _p2, names: _names);
      expect([for (final e in b.stats.entries) e.name], ['Omar']);
      expect([for (final p in b.periods) p.id], [_p1, _p2]);
    });
  });

  group('proctoring report', () {
    test('rows carry their round; the list starts on the current round', () {
      final items = parseProctorAttempts({
        'items': [
          {'attempt_id': 1, 'student_id': 11, 'round_no': 1},
          {'attempt_id': 2, 'student_id': 12, 'round_no': 2},
          {'attempt_id': 3, 'student_id': 13},
        ],
      });
      expect(proctorRoundsOf(items), [1, 2]);
      expect(proctorCurrentRound(items, null), 2);
      expect([for (final i in filterProctorRound(items, proctorCurrentRound(items, 2))) i.attemptId], [2]);
      expect(filterProctorRound(items, null), hasLength(3));
    });
  });

  group('the switch', () {
    final degreeQueries = <Map<String, dynamic>>[];
    Future<void> pumpScreen(WidgetTester tester, Map<String, dynamic> exam) async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      mockRequestPlugins();
      final api = FakeApi({
        'GET /api/v1/exam/exams/9': (_) => exam,
        'GET /api/v1/exam/exams/9/attempts': (_) => {'items': [_attempt(3, 11, 18, round: asRound(exam), period: _p3)]},
        'GET /api/v1/courses/7/students': (_) => {'items': [{'id': 11, 'name': 'Sara'}]},
        'GET /api/v1/exam/exams/9/degrees': (o) {
          degreeQueries.add({...o.queryParameters});
          return {'items': []};
        },
        'GET /api/v1/exam/exams/9/rounds': (_) => {
              'current': 2,
              'rounds': [
                {
                  'no': 1,
                  'opened_at': '2026-12-14T09:00:00',
                  'closed_at': '2026-12-15T12:00:00',
                  'students': 2,
                  'periods': [
                    {'id': _p1, 'from': '2026-12-14T09:10:00', 'to': '2026-12-14T09:30:00', 'students': 1, 'submitted': 1, 'graded': 1, 'average': 60, 'pass_rate': 100},
                    {'id': _p2, 'from': '2026-12-15T09:05:00', 'to': '2026-12-15T09:05:00', 'students': 1, 'submitted': 1, 'graded': 1, 'average': 40, 'pass_rate': 0},
                  ],
                },
                {'no': 2, 'current': true, 'opened_at': '2026-12-16T09:00:00', 'students': 1, 'periods': []},
              ],
              'repeats': {'count': 0},
            },
      }, latency: const Duration(milliseconds: 5))..install();
      addTearDown(api.uninstall);
      tester.view.physicalSize = const Size(1000, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(layoutHost(const ExamGetResultScreen(examId: 9, title: 'Physics midterm', courseId: 7), scale: 1, scaffold: false));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('an exam with one round has no «current | archive» switch', (tester) async {
      await pumpScreen(tester, _exam());
      expect(find.byKey(const ValueKey('result.board')), findsOneWidget);
      expect(find.byKey(const ValueKey('result.roundBar')), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('an exam in its second round shows the switch, and the archive lists the earlier periods', (tester) async {
      degreeQueries.clear();
      await pumpScreen(tester, _exam(round: 2));
      expect(degreeQueries.first, {'round': 'current'}, reason: 'imported totals of the current round only (review S3)');
      expect(find.byKey(const ValueKey('result.roundBar')), findsOneWidget);
      expect(find.byKey(const ValueKey('result.roundLine')), findsOneWidget);
      await tester.tap(find.text('Archive'));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byKey(const ValueKey('result.archive')), findsOneWidget);
      expect(find.byKey(const ValueKey('result.archive.period.$_p1')), findsOneWidget);
      expect(find.byKey(const ValueKey('result.archive.compare')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  });
}

int asRound(Map<String, dynamic> exam) => (exam['current_round'] as int?) ?? 1;
