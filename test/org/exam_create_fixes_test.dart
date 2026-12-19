// The new-exam wizard, review fixes: nothing typed is lost by «انسخ اختبارًا سابقًا», the bubble form follows the
// questions until it is picked by hand, the last way is the one selected, no bubble exam without a form, a failed list
// of earlier exams says so.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_all.dart';
import 'package:flutter_education_app/features/exams/exam_quick.dart';
import 'package:flutter_education_app/features/exams/hub/create/create_other_ways.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_create_logic.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_create_parts.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_create_wizard.dart';
import 'package:flutter_education_app/features/exams/paper/exam_setup.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../support/xw_strings.dart';
import '../ui/layout_harness.dart';

OmrTemplateItem _sheet(int id, int questions) =>
    OmrTemplateItem.fromJson({'id': id, 'title': 'Sheet $questions', 'kind': 'bubble', 'status': 'published', 'questions': questions, 'options': 4, 'version': 1});
final _sheets = [_sheet(1, 2), _sheet(2, 40)];

QuickQuestion _mcq() => QuickQuestion.ofType('mcq_single');

void main() {
  setUpAll(loadXwSidecars);
  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
  });

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<FakeApi> open(WidgetTester t, ExamCreatePlan p, CreateStep step, {Map<String, FakeHandler> routes = const {}, List<OmrTemplateItem>? sheets}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1440, 2400);
    addTearDown(t.view.reset);
    final fake = FakeApi(routes, latency: Duration.zero)..install();
    addTearDown(fake.uninstall);
    await t.pumpWidget(layoutHost(
        ExamCreateWizard(initialPlan: p, initialStep: step, templatesLoader: () async => (items: sheets ?? _sheets, error: null)), scaffold: false, scale: 1));
    await settle(t);
    return fake;
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  }

  testWidgets('copying an earlier exam asks about what was typed first', (t) async {
    final p = ExamCreatePlan(title: 'Mine')..exam.questions.add(_mcq());
    final fake = await open(t, p, CreateStep.answer, routes: {
      'GET /api/v1/exam/exams/mine': (_) => {'items': [{'id': 5, 'title': 'Earlier', 'status': 'closed', 'question_count': 3}]},
      'GET /api/v1/my-courses': (_) => const {'items': []},
    });
    await t.tap(find.byKey(const ValueKey('create.answer.copy')));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('create.copy.5')));
    await settle(t);
    expect(find.byType(CreateLeaveBody), findsOneWidget);
    expect([for (final c in fake.calls) if (c.method == 'POST') c.path], isEmpty, reason: 'nothing is copied before the answer');
    await close(t);
  });

  group('the bubble form', () {
    ExamCreatePlan bubble(int n) => ExamCreatePlan(title: 'x')
      ..setAnswer(AnswerFormat.bubble)
      ..exam.questions.addAll([for (var i = 0; i < n; i++) _mcq()]);

    test('grows with the questions while nobody picked it', () {
      final p = bubble(0);
      p.template = refitTemplate(p, _sheets);
      expect(p.template!.id, 1);
      p.exam.questions.addAll([_mcq(), _mcq(), _mcq()]);
      expect(bubbleCheckOf(p).over, 1);
      expect(largerTemplate(p, _sheets)!.id, 2);
      expect(largerTemplate(p, [_sheets.first]), isNull);
      p.template = refitTemplate(p, _sheets);
      expect(p.template!.id, 2);
    });

    testWidgets('in the wizard: an added question moves an unpicked form on', (t) async {
      final p = bubble(0);
      await open(t, p, CreateStep.answer);
      expect(p.template?.id, 1);
      p.exam.questions.addAll([_mcq(), _mcq(), _mcq()]);
      await t.tap(find.byKey(const ValueKey('create.answer.bubble')));
      await settle(t);
      expect(p.template?.id, 2);
      await close(t);
    });

    testWidgets('a hand-picked form stays, with a larger one a tap away', (t) async {
      final p = bubble(3)..template = _sheets.first;
      await open(t, p, CreateStep.answer);
      expect(p.template?.id, 1);
      await t.tap(find.byKey(const ValueKey('create.bubble.larger')));
      await settle(t);
      expect(p.template?.id, 2);
      await close(t);
    });

    testWidgets('without the answer-sheet step a bubble exam with no form still asks for one', (t) async {
      AppConfig.disableList = [kExamAnswerSheetFeatureKey];
      final p = bubble(3);
      await open(t, p, CreateStep.template, sheets: const []);
      final shell = t.widget<ExamCreateShell>(find.byType(ExamCreateShell));
      expect(shell.stepKey, CreateStep.template);
      expect(shell.onPrimary, isNull);
      await close(t);
    });
  });

  for (final (last, omr, want) in [('table', true, AnswerFormat.table), ('bubble', true, AnswerFormat.bubble), ('bubble', false, AnswerFormat.onPaper)]) {
    testWidgets('the last way is the one selected: $last, OMR ${omr ? 'on' : 'off'}', (t) async {
      SharedPreferences.setMockInitialValues({'exam_create.answer.0': last});
      if (!omr) AppConfig.disableList = ['exam.omr'];
      final p = ExamCreatePlan(title: 'x');
      await open(t, p, CreateStep.answer);
      final body = t.widget<CreateAnswerBody>(find.byType(CreateAnswerBody));
      expect((body.value, body.lastUsed), (want, want));
      expect(p.template?.id, want == AnswerFormat.bubble ? 1 : null);
      await close(t);
    });
  }

  testWidgets('the earlier exams could not be read: an error with a retry, not «no exams»', (t) async {
    var down = true;
    await t.pumpWidget(layoutHost(Builder(
        builder: (c) => TextButton(
            onPressed: () => pickExamToCopy(c, load: () async {
                  if (down) throw Exception('down');
                  return [AllExam(const {'id': 5, 'title': 'Earlier', 'status': 'closed', 'question_count': 3})];
                }),
            child: const Text('go')))));
    await t.tap(find.text('go'));
    await settle(t);
    expect(find.byType(AppErrorState), findsOneWidget);
    down = false;
    await t.tap(find.descendant(of: find.byType(AppErrorState), matching: find.byType(AppButton)));
    await settle(t);
    expect(find.byKey(const ValueKey('create.copy.5')), findsOneWidget);
    await close(t);
  });

  test('the review line of the schedule says when, how long, and the supervision', () {
    final p = ExamCreatePlan(title: 'x')..publish = PublishKind.electronic;
    expect(createStepValue(CreateStep.publish, p), startsWith('Opens when you publish'));
    p.proctorPreset = 'strict';
    expect(createStepValue(CreateStep.publish, p), endsWith('Supervision: Strict'));
    p.proctorPreset = 'off';
    expect(createStepValue(CreateStep.publish, p), isNot(contains('Supervision')));
  });

  testWidgets('on a phone, «Next» with an empty question brings that question into sight', (t) async {
    final p = ExamCreatePlan(title: 'x')..answer = AnswerFormat.online;
    for (var i = 0; i < 4; i++) {
      p.exam.questions.add(_mcq());
    }
    await open(t, p, CreateStep.questions);
    t.view.physicalSize = const Size(390, 844);
    await settle(t);
    final first = find.byKey(const ValueKey('create.entry.0'));
    await t.drag(find.byType(Scrollable).first, const Offset(0, -1600));
    await settle(t);
    expect(t.getRect(first).bottom, lessThan(0));
    await t.tap(find.textContaining('Next').last);
    await settle(t);
    expect(t.getRect(first).top, inInclusiveRange(0, 500));
    await close(t);
  });
}
