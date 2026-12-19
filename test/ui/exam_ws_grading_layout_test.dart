// Exams redesign P5: the التصحيح tab lays out at 320 × 640 and 1400 × 900, Arabic and English, text × 1.3 — nothing
// waiting, 500 waiting, long essays with every extra open, appeals, a paper exam's scans, and the whole tab over a
// fake server.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asMap;
import 'package:flutter_education_app/features/exams/exam_insights.dart' show Appeal;
import 'package:flutter_education_app/features/exams/exam_review.dart';
import 'package:flutter_education_app/features/exams/paper/review/omr_review.dart' show OmrReviewItem;
import 'package:flutter_education_app/features/exams/paper/scan/omr_scan.dart' show OmrBatchProgress;
import 'package:flutter_education_app/features/exams/workspace/tabs/grading/grading_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/grading/grading_parts.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/grading/grading_tab.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart' show mockRequestPlugins;
import '../support/xw_grading_samples.dart';
import '../support/xw_strings.dart';
import 'layout_harness.dart';

List<ReviewItem> items(List<Map<String, dynamic>> l) => [for (final i in l) ReviewItem.fromJson(i)];

final longEssay = List.filled(25, 'عندما يؤثر جسم بقوة في جسم آخر فإن الجسم الثاني يؤثر في الأول بقوة مساوية في المقدار ومضادة في الاتجاه').join('، ');

Widget page(List<Widget> children) => SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );

void main() {
  setUpAll(loadXwSidecars);
  setUp(mockRequestPlugins);
  tearDown(() => AppConfig.lang = 'ar');

  testWidgets('nothing waiting: auto-graded whole, done, nobody yet', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => page([
              for (final t in const [GradingTotals(auto: 680, students: 34, studentsMarked: 34), GradingTotals(auto: 200, byTeacher: 48), GradingTotals()]) ...[
                GradingNowCardView(now: gradingNow(t, appeals: t.byTeacher), onStep: (_) {}),
                GradingKpis(auto: t.auto, waiting: 0, appeals: 0),
                GradingQueueCard(groups: const [], threshold: .95, autoGraded: t.auto, byTeacher: t.byTeacher, onShowAll: (_) {}, onAllAppeals: () {}),
              ],
            ]));
  });

  testWidgets('500 waiting over 40 questions, long prompts, appeals', (tester) async {
    final groups = groupAnswers(
        items([for (var i = 0; i < 500; i++) answer(i + 1, 500 + i % 40, student: 101 + i % 8, confidence: i.isEven ? .97 : .4, prompt: 'اشرح ${longEssay.substring(0, 160)}؟')]),
        {for (var q = 0; q < 40; q++) 500 + q: q + 1});
    final appeals = groupAppeals([for (var i = 0; i < 12; i++) Appeal.fromJson(appeal(i, 101 + i % 8, position: 1 + i % 3, question: 501 + i % 3))]);
    await expectNoLayoutErrors(
        tester,
        () => page([
              GradingNowCardView(now: gradingNow(const GradingTotals(auto: 12345, waiting: 500), essays: true, proposals: true), onStep: (_) {}),
              const GradingKpis(auto: 12345, waiting: 500, appeals: 12),
              GradingQueueCard(
                  groups: groups, appeals: appeals, threshold: .95, byTeacher: 3, who: (a) => people[a.studentId]!, onReview: (_) {}, onApprove: (_) {}, onAppeals: (_) {}, onShowAll: (_) {}, onAllAppeals: () {}),
            ]), act: (tester) async {
      await tester.ensureVisible(find.byKey(const ValueKey('xw.grading.more')));
      await tester.tap(find.byKey(const ValueKey('xw.grading.more')));
    });
  });

  testWidgets('the answer: a long essay with everything open, no proposal, marked', (tester) async {
    final it = items([
      answer(1, 507, text: longEssay, model: longEssay, why: longEssay.substring(0, 300), flags: const ['negation', 'trap', 'role_swap'], source: 'ocr', page: 3, criteria: [
        for (var i = 0; i < 5; i++) {'id': 'c$i', 'criterion': 'يذكر المقدار والاتجاه ويعطي مثالًا واضحًا من الحياة اليومية', 'points': 1, 'score': i.isEven ? 1 : .5, 'fraction': .5, 'justification': 'ذكر المثال ولم يذكر المقدار'},
      ]),
      answer(2, 507, text: '', score: null, state: 'needs_review', model: ''),
      answer(3, 507, state: 'reviewed', finalScore: 2.5),
    ]);
    await expectNoLayoutErrors(
        tester,
        () => page([
              for (final (i, x) in it.indexed)
                GradingAnswerPane(
                    key: ValueKey(i),
                    item: x,
                    name: 'عبد الرحمن محمد عبد العزيز المصري',
                    threshold: .95,
                    place: i == 1 ? null : 112,
                    index: 37,
                    count: 120,
                    info: 'رقم الهاتف: 01012345678 · المدرسة: مدرسة المستقبل الثانوية للبنين',
                    onAccept: (_) {},
                    onEdit: (_) {},
                    onPrevious: () {},
                    onNext: () {},
                    onPage: () {},
                    onPaperReview: () {},
                    onMemory: () {},
                    onStudent: () {}),
            ]), act: (tester) async {
      await tester.ensureVisible(find.byKey(const ValueKey('xw.grading.how')).first);
      await tester.tap(find.byKey(const ValueKey('xw.grading.how')).first);
    });
  });

  testWidgets('paper scans, appeals pane, the side cards', (tester) async {
    final scans = ScanQueue(
        items: [for (var i = 0; i < 9; i++) OmrReviewItem.fromJson(omrItem(i, const ['bubble', 'identifier', 'quality', 'completion'][i % 4], student: i % 4 == 1 ? null : 102))],
        batches: [OmrBatchProgress.fromJson(batch())],
        unmatchedPages: 4);
    await expectNoLayoutErrors(
        tester,
        () => page([
              GradingNowCardView(now: gradingNow(const GradingTotals(auto: 900, waiting: 14), paper: true, scans: scans), onStep: (_) {}),
              GradingScansCard(scans: scans, onReadings: () {}, onItem: (_) {}, onUnmatched: () {}, onRetakes: () {}, onScan: () {}),
              GradingScansCard(scans: const ScanQueue(), onScan: () {}),
              GradingScansCard(scans: ScanQueue(batches: [OmrBatchProgress.fromJson(batch(graded: 55, review: 0, rejected: 0, pending: 0))]), onScan: () {}),
              GradingAppealsPane(
                  group: groupAppeals([Appeal.fromJson(appeal(1, 102, reason: longEssay.substring(0, 400))), Appeal.fromJson(appeal(2, 103, state: 'in_review'))]).first,
                  who: (a) => people[a.studentId]!,
                  onClaim: (_) {},
                  onDecide: (_) {},
                  onPhoto: (_) {},
                  onStudent: (_) {}),
              GradingWaysCard(ways: GradeWay.values, onWay: (_) {}),
              for (final high in [false, true])
                GradingPolicyCard(
                    policy: {'auto_accept': true, 'double_marking': !high, 'show_feedback': true}, highStakes: high, onSwitch: (_, _) {}, onMore: () {}, onMemory: () {}, onLog: () {}, onOffline: () {}),
            ]));
  });

  for (final paper in [false, true]) {
    testWidgets('the whole tab over the server (${paper ? 'paper' : 'online'})', (tester) async {
      final api = gradingApi(
          omrItems: [if (paper) ...[omrItem(1, 'bubble'), omrItem(2, 'identifier', student: null)]], batches: [if (paper) batch(pending: 0)])
        ..install();
      addTearDown(api.uninstall);
      await expectNoLayoutErrors(tester, () {
        final ws = gradingWs(paper: paper);
        return Builder(builder: (context) => page([const GradingTab().nowCard(context, ws)!, const GradingTab().build(context, ws)]));
      }, frames: 12);
    });
  }

  testWidgets('approve saves the mark and the pane shows the next answer; the now card counts down', (tester) async {
    AppConfig.lang = 'ar';
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 2400);
    addTearDown(tester.view.reset);
    final sent = <Map<String, dynamic>>[];
    final api = gradingApi(more: {
      'POST $base/answers/1/mark': (o) {
        sent.add(asMap(o.data));
        return {'answer_id': 1, 'review_state': 'reviewed', 'final_score': 4};
      }
    })
      ..install();
    addTearDown(api.uninstall);
    final ExamWsContext ws = gradingWs();
    await tester.pumpWidget(layoutHost(
        Builder(builder: (context) => page([const GradingTab().nowCard(context, ws)!, const GradingTab().build(context, ws)])),
        scale: 1));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('إجابة عمر حسن'), findsOneWidget);
    // one read for the two of them
    expect(api.calls.where((c) => c.path.endsWith('/review')).length, 1);
    await tester.enterText(find.byKey(const ValueKey('xw.grading.note')), 'أحسنت');
    await tester.tap(find.byKey(const ValueKey('xw.grading.accept')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(sent.single, {'comment': 'أحسنت', 'accept': true});
    expect(find.text('إجابة مريم خالد'), findsOneWidget);
    expect(find.textContaining('وبقيت ١١ إجابة مقالية تنتظرك'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
