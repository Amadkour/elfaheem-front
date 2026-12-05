// VISUAL review renders of the teacher's exams (Tea2Exams): the hub at 390x844 and 1360x900, compared by eye with
// D:/platform/redesign-ref/ref/teacher/078..086_Tea2Exams_*.png. Not a CI suite.
//
//   flutter test test/visual/redesign/t1/t1_exams_golden_test.dart --update-goldens [--plain-name hub]
@Tags(['visual'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/exams/exam_all.dart' show NewExamPlace;
import 'package:flutter_education_app/features/exams/exam_quick.dart';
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

void main() {
  late StorageService storage;
  late FakeApi fake;
  setUp(() async {
    storage = await kitGoldenSetUp();
    await storage.saveUser({'id': 7, 'name': 'أ. ماجد الشهري', 'gmail': 'teacher@example.test', 'role': 'teacher'});
    fake = FakeApi(const {}, latency: const Duration(milliseconds: 5))..install();
  });
  tearDown(() => fake.uninstall());

  Future<void> render(WidgetTester t, String name, Widget Function() build, {List<String> langs = const ['ar'], Future<void> Function(WidgetTester)? act}) async {
    await kitRender(t, 't1/exams_$name', build, storage: storage, modes: const [false], langs: langs, scaffold: false, act: act);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  }

  testWidgets('exams hub', (t) => render(t, 'hub', () => ExamHubScreen(now: _now, loader: () async => hubSample()), langs: const ['ar', 'en']));
  for (final step in const [CreateStep.where, CreateStep.questions, CreateStep.publish, CreateStep.review]) {
    testWidgets('exams wizard ${step.name}', (t) => render(t, 'wizard_${step.name}', () => _wizard(step)));
  }
  testWidgets('exams wizard paper sheets', (t) => render(t, 'wizard_sheets', () => _wizard(CreateStep.sheets, paper: true)));
}
