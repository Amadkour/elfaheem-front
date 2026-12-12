// VISUAL review renders of the teacher's exams (Tea2Exams): the hub at 390x844 and 1360x900, compared by eye with
// D:/platform/redesign-ref/ref/teacher/078..086_Tea2Exams_*.png. Not a CI suite.
//
//   flutter test test/visual/redesign/t1/t1_exams_golden_test.dart --update-goldens [--plain-name hub]
@Tags(['visual'])
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart' show Material, MaterialType;
import 'package:flutter/widgets.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/exams/exam_all.dart' show NewExamPlace;
import 'package:flutter_education_app/features/exams/exam_quick.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppCard, AppTabItem, AppTabs, AppSpace;
import 'package:flutter_education_app/features/exams/exam_paper.dart';
import 'package:flutter_education_app/features/exams/exam_paper_pdf.dart';
import 'package:flutter_education_app/features/exams/hub/create/answer_format.dart' show AnswerFormat;
import 'package:flutter_education_app/features/exams/hub/deliver/deliver_logic.dart';
import 'package:flutter_education_app/features/exams/hub/deliver/deliver_summary_card.dart';
import 'package:flutter_education_app/features/exams/hub/deliver/exam_deliver_screen.dart';
import 'package:flutter_education_app/features/exams/hub/deliver/paper_page_replay.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_create_logic.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_create_sync.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_create_wizard.dart';
import 'package:flutter_education_app/features/exams/hub/exam_hub_screen.dart';
import 'package:flutter_education_app/features/exams/paper/exam_setup.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_api.dart';
import '../../exam_hub_simple_golden_test.dart' show hubSample;
import '../kit_golden_harness.dart';

final _now = DateTime.utc(2026, 11, 13, 8);

String _x(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

QuickQuestion _mcq(String prompt) {
  final q = QuickQuestion.ofType('mcq_single')
    ..prompt = prompt
    ..correct = 'a';
  for (var i = 0; i < q.options.length; i++) {
    q.options[i].text = ['2', '3', '4', '5'][i];
  }
  return q;
}

Future<(List<NewExamPlace>, Map<int, String>)> _places() async => (
      <NewExamPlace>[
        (courseId: 7, orgId: null, name: _x('الرياضيات ٣ ثانوي، مجموعة أ', 'Math Grade 12, Group A')),
        (courseId: null, orgId: null, name: _x('بدون دورة (اختبار شخصي)', 'No course (personal exam)')),
      ],
      <int, String>{},
    );

Future<CreateTemplates> _templates() async => (
      items: const [OmrTemplateItem(id: 3, version: 1, name: 'Bubble 60', questions: 60, kind: 'bubble')],
      error: null,
    );

ExamCreatePlan _plan({bool paper = false}) {
  final p = ExamCreatePlan(place: (courseId: 7, orgId: null, name: _x('الرياضيات ٣ ثانوي، مجموعة أ', 'Math Grade 12, Group A')),
      title: _x('اختبار الدوال الأسية', 'Exponential functions quiz'))
    ..setOffline(paper);
  for (var i = 0; i < 4; i++) {
    p.exam.questions.add(_mcq(_x('كم يساوي ٢ + $i؟', 'What is 2 + $i?')));
  }
  if (paper) {
    p
      ..setLayout(PaperLayout.bubbleObjective)
      ..template = const OmrTemplateItem(id: 3, version: 1, name: 'Bubble 60', questions: 60, kind: 'bubble');
  }
  return p;
}

Widget _wizard(CreateStep step, {bool paper = false}) => ExamCreateWizard(
    initialPlan: _plan(paper: paper),
    initialStep: step,
    startedQuestions: step != CreateStep.where,
    placesLoader: _places,
    templatesLoader: _templates,
    sync: const {CreateStep.where, CreateStep.answer, CreateStep.questions, CreateStep.layout, CreateStep.template}.contains(step) ? null : (ExamCreateSync()..examId = 501));

Future<List<ReplayedPage>> _paper() async {
  final d = ExamPaperDoc(
    institution: _x('مدرسة النور الثانوية', 'Al Noor High School'),
    course: _x('الرياضيات', 'Math'),
    title: _x('اختبار تحصيلي تجريبي', 'Mock achievement test'),
    dateText: '1/12/2026',
    durationText: _x('50 دقيقة', '50 minutes'),
    total: 20,
    instructions: const [],
    rtl: AppConfig.lang == 'ar',
    studentName: _x('مروان حسن', 'Marwan Hassan'),
    qrPages: const ['NB1:SAMPLE.CODE'],
    sections: [
      PaperSection(title: '', instructions: '', questions: [
        PaperQuestion(number: 1, type: 'mcq_single', prompt: _x('إذا كان 2 أس س = 32 فإن س تساوي:', 'If 2 to the x = 32, x is:'), points: 5, options: ['4', '5', '6', '16'], correct: {1}),
        PaperQuestion(number: 2, type: 'mcq_single', prompt: _x('ميل المستقيم المار بالنقطتين (1، 2) و(3، 8):', 'The slope through (1, 2) and (3, 8):'), points: 5, options: ['2', '3', '4', '6'], correct: {1}),
        PaperQuestion(number: 3, type: 'short_answer', prompt: _x('أوجد مجموعة حل المتباينة 3س - 5 < 7', 'Solve 3x - 5 < 7'), points: 10),
      ]),
    ],
  );
  final st = PaperStyle.of(PaperTemplate.modern);
  Future<ByteData> f(String p) async => ByteData.sublistView(File(p).readAsBytesSync());
  final out = await examPaperPdfMany([d], PaperTemplate.modern, regular: await f(st.regular), bold: await f(st.bold));
  return replayPdfPages(out.document!);
}

class _Deliver extends StatelessWidget {
  const _Deliver(this.pages, {this.email = false});
  final List<ReplayedPage> pages;
  final bool email;

  @override
  Widget build(BuildContext context) => T2Scope(
        child: DeliverPageView(
          title: _x('اختبار تحصيلي تجريبي، ورقي', 'Mock achievement test, on paper'),
          line: deliverHeroLine(course: '', students: 18, versions: [_x('أ', 'A'), _x('ب', 'B')], named: true),
          onStudio: () {},
          onVersions: () {},
          preview: DeliverPreviewPane(
              pages: pages, busy: false, studentName: _x('مروان حسن', 'Marwan Hassan'), studentIndex: 1, studentCount: 18, versions: const [], onPrevStudent: () {}, onNextStudent: () {}),
          actions: [
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                AppTabs(expand: true, items: [AppTabItem(_x('طباعة', 'Print')), AppTabItem(_x('بريد إلكتروني', 'Email'))], index: email ? 1 : 0, onChanged: (_) {}),
                AppSpace.gapMd,
                if (email)
                  DeliverEmailCard(
                      canStudents: true, studentCount: 18, noEmailNames: [_x('مروان حسن', 'Marwan Hassan')], coverageKnown: true, deliveries: const [], onStudents: () {}, onWhole: () {})
                else
                  DeliverPrintCard(
                    scope: DeliverScope.students,
                    onScope: (_) {},
                    word: false,
                    onWord: (_) {},
                    studentCount: 18,
                    versionCount: 2,
                    showStudents: true,
                    blank: 30,
                    onBlank: (_) {},
                    onPrint: () {},
                    onMore: () {},
                    summary: DeliverSummaryCard(
                        pages: 36, summary: deliverPrintSummary(scope: DeliverScope.students, format: AnswerFormat.bubble, booklet: false, students: 18, versions: 2, blank: 30)),
                  ),
              ]),
            ),
            DeliverCoverRow(text: _x('شعار المدرسة، اسم المعلم، التعليمات، ومكان توقيع المراقب.', 'The school\'s logo, the teacher, the instructions, the invigilator\'s signature.'), onChange: () {}),
          ],
        ),
      );
}

void main() {
  late StorageService storage;
  late FakeApi fake;
  setUp(() async {
    storage = await kitGoldenSetUp();
    await storage.saveUser({'id': 7, 'name': 'أ. ماجد الشهري', 'gmail': 'teacher@example.test', 'role': 'teacher'});
    fake = FakeApi(const {}, latency: const Duration(milliseconds: 5))..install();
  });
  tearDown(() => fake.uninstall());

  Future<void> render(WidgetTester t, String name, Widget Function() build, {List<String> langs = const ['ar'], Future<void> Function(WidgetTester)? act, bool root = false}) async {
    await kitRender(t, 't1/exams_$name', build, storage: storage, modes: const [false], langs: langs, scaffold: false, act: act, root: root, grow: !root);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  }

  testWidgets('exams hub', (t) => render(t, 'hub', () => ExamHubScreen(now: _now, loader: () async => hubSample()), langs: const ['ar', 'en']));
  for (final step in const [CreateStep.where, CreateStep.answer, CreateStep.questions, CreateStep.publish, CreateStep.review]) {
    testWidgets('exams wizard ${step.name}', (t) => render(t, 'wizard_${step.name}', () => _wizard(step)));
  }
  testWidgets('exams papers', (t) => render(t, 'papers', () => ExamHubScreen(now: _now, loader: () async => hubSample()), root: true, act: (t) async {
        await t.tap(find.byKey(const ValueKey('exam.hub.quick.grade')));
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
      }));
  testWidgets('exams wizard layout', (t) => render(t, 'wizard_layout', () => _wizard(CreateStep.layout, paper: true)));
  testWidgets('exams wizard paper sheets', (t) => render(t, 'wizard_sheets', () => _wizard(CreateStep.sheets, paper: true)));
  for (final email in const [false, true]) {
    testWidgets('exams deliver ${email ? 'email' : 'print'}', (t) async {
      AppConfig.lang = 'ar';
      final pages = (await t.runAsync(_paper))!;
      await render(t, email ? 'deliver_email' : 'deliver', () => Material(type: MaterialType.transparency, child: _Deliver(pages, email: email)));
    });
  }
}
