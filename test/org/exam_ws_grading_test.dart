// Exams redesign P5: the التصحيح tab's decisions — grouping by question, what a bulk approval takes and sends, the now
// sentence (an all-objective exam says it was graded automatically, D-2820), marking moves to the next answer.
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/exam_quick.dart' show ResultRow;
import 'package:flutter_education_app/features/exams/exam_review.dart';
import 'package:flutter_education_app/features/exams/paper/review/omr_review.dart' show OmrReviewItem;
import 'package:flutter_education_app/features/exams/paper/scan/omr_scan.dart' show OmrBatchProgress;
import 'package:flutter_education_app/features/exams/workspace/tabs/grading/grading_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/grading/grading_store.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart' show ExamWsContext;
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import '../support/xw_grading_samples.dart';
import '../support/xw_strings.dart';

List<ReviewItem> items(List<Map<String, dynamic>> l) => [for (final i in l) ReviewItem.fromJson(i)];
List<ResultRow> rows(List<Map<String, dynamic>> l) => ResultRow.fromAttempts({'items': l}, const {});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadXwSidecars);
  setUp(() => AppConfig.lang = 'ar');
  tearDown(() => AppConfig.setDisableList(const []));

  group('totals', () {
    test('the machine marked what settled on submit and what it accepted', () {
      final t = GradingTotals.of({'none': 200, 'auto_accepted': 24, 'reviewed': 19, 'proposed': 10, 'needs_review': 1, 'queued': 1});
      expect((t.auto, t.byTeacher, t.waiting, t.queued), (224, 19, 12, 1));
      expect(t.autoPercent, 88);
    });

    test('never 100% while something waits, never 0% when it did something', () {
      expect(GradingTotals.of({'none': 999, 'proposed': 1}).autoPercent, 99);
      expect(GradingTotals.of({'none': 1, 'proposed': 999}).autoPercent, 1);
      expect(GradingTotals.of({}).autoPercent, 0);
    });

    test('a submitted attempt with its score is marked; a paper one needs `graded` (D-2820)', () {
      final t = GradingTotals.of({'none': 60}, rows([
        attempt(1, score: 18),
        attempt(2, state: 'auto_submitted', score: 12),
        attempt(3),
        attempt(4, score: 9, platform: 'paper'),
        attempt(5, state: 'in_progress'),
      ]));
      expect((t.students, t.studentsMarked), (4, 2));
    });
  });

  group('the queue', () {
    test('answers group by question in the exam order, unknown numbers last', () {
      final g = groupAnswers(items([answer(1, 512), answer(2, 507), answer(3, 999), answer(4, 512)]), {507: 7, 512: 12});
      expect([for (final x in g) x.questionId], [507, 512, 999]);
      expect([for (final x in g[1].items) x.answerId], [1, 4]);
      expect(g.last.place, isNull);
    });

    test('only sure proposals may be approved at once: not the unsure, the abstained or the unproposed', () {
      final g = groupAnswers(items([
        answer(1, 507, confidence: .97),
        answer(2, 507, confidence: .80),
        answer(3, 507, confidence: .99, abstain: true),
        answer(4, 507, confidence: .99, state: 'needs_review'),
        answer(5, 507, score: null, state: 'queued'),
      ])).single;
      expect(g.confident(.95), [1]);
      expect((g.queued, g.open.length), (1, 5));
    });

    test('the small line says what the grader made of them', () {
      final all = groupAnswers(items(mockupAnswers()), {507: 7, 512: 12});
      expect(answerGroupLine(all[0], .95), '٨ إجابات · ٥ منها اقتراحها بثقة عالية');
      expect(answerGroupLine(all[1], .95), '٤ إجابات · اقتراحات جاهزة');
      expect(answerGroupLine(groupAnswers(items([answer(1, 5, score: null, state: 'needs_review')])).single, .95), 'إجابة وحدة · حط الدرجة بنفسك');
    });

    test('appeals name the question and who asked', () {
      expect(appealFrom(['مريم خالد', 'كريم فؤاد']), 'من مريم خالد وكريم فؤاد');
      expect(appealFrom(['مريم', 'كريم', 'عمر', 'ليلى']), 'من مريم و٣ طلاب ثانيين');
      expect(appealFrom([]), '');
    });
  });

  group('the now sentence', () {
    test('mixed: the share the machine graded, then what is left', () {
      final n = gradingNow(GradingTotals.of({'none': 224, 'proposed': 12, 'reviewed': 19}), essays: true, proposals: true);
      expect(n.title, 'تصحّح ٨٨٪ آليًا، وبقيت ١٢ إجابة مقالية تنتظرك');
      expect((n.step, n.label), (GradingStep.reviewAnswers, 'راجع الـ١٢ إجابة'));
    });

    test('an all-objective exam says plainly that everything was graded automatically', () {
      final n = gradingNow(GradingTotals.of({'none': 680}, rows([for (var i = 1; i <= 34; i++) attempt(i, score: 15)])));
      expect(n.title, 'الاختبار كله تصحّح آليًا، وما فيه شي ينتظرك');
      expect(n.line, contains('٦٨٠ إجابة'));
      expect(n.line, contains('٣٤ طالب'));
      expect(n.step, GradingStep.results);
    });

    test('nothing left but appeals', () {
      final n = gradingNow(GradingTotals.of({'none': 10, 'reviewed': 5}), appeals: 2);
      expect((n.step, n.label), (GradingStep.appeals, 'راجع التظلّمين'));
      expect(n.line, contains('وبقي تظلّمين'));
    });

    test('paper: the readings come before the written answers; nothing scanned asks for the photos', () {
      final scans = ScanQueue(
          items: [OmrReviewItem.fromJson(omrItem(1, 'bubble')), OmrReviewItem.fromJson(omrItem(2, 'identifier', student: null)), OmrReviewItem.fromJson(omrItem(3, 'quality'))],
          batches: [OmrBatchProgress.fromJson(batch())],
          unmatchedPages: 1);
      expect((scans.readings.length, scans.unmatched, scans.retakes, scans.waiting), (1, 2, 3, 6));
      final n = gradingNow(GradingTotals.of({'none': 300, 'proposed': 4}), paper: true, scans: scans);
      expect(n.title, 'انقرت ٥٠ ورقة، وبقيت ٦ قراءات تحتاج قرارك');
      expect(n.step, GradingStep.reviewScans);
      expect(gradingNow(const GradingTotals(), paper: true).step, GradingStep.scanPapers);
    });

    test('everything with the grader: no button, nobody is asked yet', () {
      final n = gradingNow(GradingTotals.of({'none': 5, 'queued': 3}));
      expect(n.step, isNull);
      expect(n.title, 'المصحّح الذكي يقرأ ٣ إجابات الحين');
    });
  });

  test('the other ways follow the kill switches', () {
    ExamWsFacts f({bool paper = false}) => ExamWsContext.fake(raw: examRaw(paper: paper)).facts;
    expect(gradeWays(f()), [GradeWay.camera, GradeWay.sheets, GradeWay.excel, GradeWay.recheck]);
    expect(gradeWays(f(paper: true)), contains(GradeWay.written));
    AppConfig.setDisableList(const ['exam.grade_cam', 'exam.auto_correct', 'exam.results.import']);
    expect(gradeWays(f()), isEmpty);
  });

  group('the store', () {
    late FakeApi api;
    final sent = <(String, Object?)>[];
    GradingStore? store;

    Future<GradingStore> open({List<Map<String, dynamic>>? list}) async {
      sent.clear();
      api = gradingApi(items: list, more: {
        for (var i = 1; i < 40; i++)
          'POST $base/answers/$i/mark': (o) {
            sent.add(('mark $i', o.data));
            return {'answer_id': i, 'review_state': 'reviewed', 'final_score': 4};
          },
        'POST $base/exams/$gradingExamId/review/bulk-approve': (o) {
          sent.add(('bulk', o.data));
          return {'approved': 5};
        },
        'PUT $base/exams/$gradingExamId/grading': (o) => {
              'policy': {'auto_accept': true}
            },
      })
        ..install();
      addTearDown(api.uninstall);
      final s = GradingStore(gradingExamId, paper: false, sections: examRaw()['sections']);
      store = s;
      await s.ensure();
      return s;
    }

    tearDown(() => store?.dispose());

    test('reads the tab in one wave and opens the first answer', () async {
      final s = await open();
      expect(api.calls.where((c) => c.path.startsWith('$base/exams/$gradingExamId') && c.depth == 1).length, 4);
      expect([for (final g in s.groups) g.place], [7, 12]);
      expect((s.pick! as PickAnswer).answerId, 1);
      expect(s.who(101, null), 'عمر حسن');
      expect(s.openAppeals, 2);
    });

    test('a mark sends the note, drops the answer, moves on and counts it', () async {
      final s = await open();
      expect(await s.mark(s.groups.first.items.first, accept: true, comment: ' أحسنت '), isNull);
      expect(sent.single.$2, {'comment': 'أحسنت', 'accept': true});
      expect((s.pick! as PickAnswer).answerId, 2);
      expect(s.groups.first.items.length, 7);
      expect((s.totals.waiting, s.totals.byTeacher), (11, 20));
    });

    test('the last answer of a question moves to the next question', () async {
      final s = await open(list: [answer(1, 507), answer(2, 512)]);
      await s.mark(s.groups.first.items.first, accept: true);
      expect(s.groups.single.questionId, 512);
      expect((s.pick! as PickAnswer).answerId, 2);
    });

    test('a bulk approval names its answers, and an empty one sends nothing', () async {
      final s = await open();
      expect(await s.approve(const []), (0, null));
      expect(sent, isEmpty);
      final (n, why) = await s.approve(s.groups.first.confident(s.threshold));
      expect((n, why), (5, null));
      expect(sent.single.$2, {'min_confidence': .95, 'answer_ids': [2, 3, 4, 5, 6], 'dry_run': false});
    });

    test('a large class is read to the end, so the groups are whole', () async {
      final s = await open(list: [for (var i = 0; i < 1100; i++) answer(i + 100, 501 + i % 20, student: 101 + i % 8)]);
      expect(s.queue!.items.length, 1100);
      expect(s.groups.length, 20);
    });
  });
}
