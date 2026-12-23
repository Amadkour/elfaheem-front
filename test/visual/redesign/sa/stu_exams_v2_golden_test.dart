// VISUAL review renders of the student side of the exams redesign (S01 - S04) at 390 and 1360, Arabic, against
// D:/platform/EXAMS_REDESIGN/png/s01* to s04*. Not a CI suite.
//
//   flutter test test/visual/redesign/sa/stu_exams_v2_golden_test.dart --update-goldens [--plain-name list]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_page_width.dart';
import 'package:flutter_education_app/features/exams/exam_result_screen.dart';
import 'package:flutter_education_app/features/exams/exam_taking.dart';
import 'package:flutter_education_app/features/exams/exam_taking_screen.dart';
import 'package:flutter_education_app/features/exams/stu_exam_parts.dart';
import 'package:flutter_education_app/features/exams/stu_exam_sit.dart';
import 'package:flutter_education_app/features/exams/student_v2/stu_exams_logic.dart';
import 'package:flutter_education_app/features/exams/student_v2/stu_exams_view.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/stu_exams_samples.dart';
import '../../../support/xw_strings.dart';
import '../kit_golden_harness.dart';

Map<String, dynamic> _q(int id) => {
      'question_id': id, 'type': 'mcq_single', 'points': 1, 'save_seq': 1, 'answer': id < 8 && id != 4 ? {'option': 'a'} : null,
      'body': {'prompt': 'أيّ الدوال التالية تمثّل دالة أسية متزايدة؟', 'options': [
        {'id': 'a', 'text': 'د(س) = ٢^س'}, {'id': 'b', 'text': 'د(س) = (١/٢)^س'}, {'id': 'c', 'text': 'د(س) = ٢س + ١'}, {'id': 'd', 'text': 'د(س) = س^٢'},
      ]},
    };

class _Sitting extends StatelessWidget {
  const _Sitting();

  @override
  Widget build(BuildContext context) {
    final p = Paper.fromJson({'sections': [{'section_id': 1, 'title': 'الأساسيات', 'mode': 'online', 'navigation': 'free', 'questions': [for (var i = 1; i <= 20; i++) _q(i)]}]});
    final all = p.all, ids = [for (final q in all) q.questionId], answered = {for (final q in all) q.questionId: q.answered};
    const flagged = {4};
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth > 900;
      final card = ExamQuestionCard(question: all[6], number: 7, section: p.sections[0], enabled: true, onAnswer: (_) {}, onFlag: () {});
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: ExamSitBar(title: 'الدوال الأسية', subtitle: 'كل إجاباتك محفوظة', saved: true, actions: [
          ExamProctorPill(lost: false, semantics: 'x', onTap: () {}),
          const ExamTimerChip(remainingSeconds: 1934, timed: true, totalSeconds: 2700),
        ]),
        body: Column(children: [
          ExamProgressBar(index: 6, total: all.length, answered: p.answeredCount, locked: false, pendingSaves: 0,
              answeredFlags: [for (final q in all) q.answered], savedFlags: [for (final i in ids) flagged.contains(i)], onOpenGrid: wide ? null : () {},
              width: wide ? AppWidth.content : AppWidth.reading),
          Expanded(
            child: wide
                ? ExamPageWidth(
                    width: AppWidth.content,
                    builder: (side) => Padding(padding: EdgeInsets.symmetric(horizontal: side - AppSpace.md), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: card),
                      Padding(
                        padding: const EdgeInsetsDirectional.only(top: AppSpace.md, end: AppSpace.md),
                        child: SizedBox(
                          width: AppWidth.control - AppTouch.min,
                          child: ExamQuestionPanel(answered: answered, questionIds: ids, current: 6, onJump: (_) {}, flagged: flagged, onSubmit: () {}),
                        ),
                      ),
                    ])),
                  )
                : card,
          ),
          ExamNavBar(index: 6, total: all.length, canBack: true, submitting: false, onBack: () {}, onNext: () {}, onJump: (_) {}, answered: answered,
              questionIds: ids, onSubmit: () {}, showGrid: !wide, onGrid: () {}, flagged: flagged, width: wide ? AppWidth.full : AppWidth.reading),
        ]),
      );
    });
  }
}

void main() {
  late StorageService storage;
  setUpAll(() async {
    storage = await kitGoldenSetUp();
    loadXwSidecars();
  });

  Future<void> shot(WidgetTester tester, String name, Widget Function() build, {bool grow = true, List<String> langs = const ['ar']}) =>
      kitRender(tester, 'p8_$name', () => AppAreaScope(area: AppArea.exam, child: build()), storage: storage, modes: const [false], langs: langs, grow: grow);

  Widget list({bool some = true}) {
    final exams = some ? mergeStuExams(stuListItems(), ExamSlot.parse(stuSlots())) : const <StuExam>[];
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          StuExamsHero(exams: exams, now: stuNow, kicker: AppConfig.lang == 'ar' ? 'بالتوفيق يا مريم' : 'Good luck, Mariam'),
          Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: AppWidth.content.max),
                child: StuExamsView(exams: exams, now: stuNow, courses: stuCourses, onOpen: (_) {}, onResult: (_) {}, onCheck: (_) {}),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  testWidgets('s01 list', (tester) => shot(tester, 's01_list', list, langs: const ['ar', 'en']));
  testWidgets('s01 empty', (tester) => shot(tester, 's01_empty', () => list(some: false), langs: const ['ar', 'en']));
  testWidgets('s02 taking', (tester) => shot(tester, 's02_taking', () => const _Sitting(), grow: false));
  testWidgets('s02 hand in', (tester) => shot(tester, 's02_submit', () => Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: ExamSubmitSheet(answered: 18, left: 2, firstLeft: 4, remainingSeconds: 1934, saved: 1, current: 19,
            answeredMap: {for (var i = 1; i <= 20; i++) i: i != 4 && i != 9}, flagged: const {6}, onJump: (_) {}),
      )));

  Widget result(Map<String, dynamic> r, {String title = 'اختبار الوحدة الثانية'}) =>
      ExamResultBody(result: r, examTitle: title, firstName: 'مريم', onDone: () {}, onRetry: () async {}, onCertificate: () {}, onAppeal: (_) {});

  testWidgets('s03 key', (tester) => shot(tester, 's03_key', () => result(stuKeyResult())));
  testWidgets('s03 answers only', (tester) => shot(tester, 's03_answers', () => result(stuKeyResult(key: false))));
  testWidgets('s04 waiting', (tester) => shot(tester, 's04_waiting', () => result(stuPendingResult(), title: 'قوانين نيوتن')));
  testWidgets('s04 failed', (tester) => shot(tester, 's04_failed', () => result(stuFailedResult(), title: 'اختبار الفيزياء الشهري')));
  testWidgets('s04 certificate', (tester) => shot(tester, 's04_certificate', () => result(stuCertResult(), title: 'الاختبار النهائي')));
}
