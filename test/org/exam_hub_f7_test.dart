// Exam preview and the model-answer entries (D-2780; EXAMKEY F3): the hub's new actions, the readable answer the
// preview gives types the server sends no display for, and ExamPreviewBody's modes (nothing leaves the screen, the
// key mode is read-only and carries the marks).
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/exam_all.dart';
import 'package:flutter_education_app/features/exams/exam_answer_key.dart';
import 'package:flutter_education_app/features/exams/exam_preview_screen.dart';
import 'package:flutter_education_app/features/exams/hub/hub_logic.dart';
import 'package:flutter_education_app/features/exams/hub/hub_widgets.dart' show hubActionIcon;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../ui/layout_harness.dart';

AllExam _e({int q = 5, String status = 'published', String type = 'online', Map<String, dynamic>? g}) => AllExam({
      'id': 1,
      'title': 'Exam',
      'status': status,
      'course_id': 10,
      'question_count': q,
      'settings': type == 'online' ? null : {'mode': 'offline'},
      'attempts': {'total': 3},
      'grading': ?g,
    });

PreviewQuestion _pq(String type, Map<String, dynamic> body, Map<String, dynamic> key, {String? display}) =>
    PreviewQuestion(questionId: 1, type: type, points: 2, body: body, key: key, keyDisplay: display);

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
  });
  setUp(() => AppConfig.lang = 'en');

  group('hub actions', () {
    test('preview is offered once an exam has questions, never as an empty exam', () {
      expect(hubMenuActions(_e(q: 0)), isNot(contains(HubAction.preview)));
      final a = hubMenuActions(_e(q: 3, status: 'draft'));
      expect(a, contains(HubAction.preview));
    });

    test('words, icons and steps exist for both new actions', () {
      expect(hubActionLabel(HubAction.preview), 'Preview the exam');
      expect(hubActionLabel(HubAction.sendKey), 'Send the model answer');
      AppConfig.lang = 'ar';
      expect(hubActionLabel(HubAction.preview), 'معاينة الاختبار');
      expect(hubActionLabel(HubAction.sendKey), 'إرسال نموذج الإجابة');
      expect(hubStepOfAction(HubAction.preview), HubStep.questions);
      expect(hubStepOfAction(HubAction.sendKey), HubStep.results);
      for (final x in [HubAction.preview, HubAction.sendKey]) {
        expect(hubActionIcon(x), isA<IconData>());
      }
    });
  });

  group('readable answers for types with no option to tick', () {
    test('the server display wins', () => expect(previewDisplayOf(_pq('numeric', {}, {'value': 3}, display: 'three')), 'three'));

    test('blanks, numbers, ordering and matching resolve against the body', () {
      expect(previewDisplayOf(_pq('fill_blank', {}, {'blanks': [['a', 'b'], 'c']})), '1) a / b   2) c');
      expect(previewDisplayOf(_pq('numeric', {}, {'value': 9.8, 'tolerance': 0.1, 'unit': 'm'})), '9.8 ± 0.1 m');
      expect(previewDisplayOf(_pq('ordering', {'items': ['x', 'y', 'z']}, {'order': [2, 0, 1]})), '1) z   2) x   3) y');
      expect(previewDisplayOf(_pq('matching', {'left': ['a', 'b'], 'right': ['1', '2']}, {'pairs': [[0, 1], [1, 0]]})), 'a ← 2\nb ← 1');
    });

    test('options and open types give none; a keyless question gives none', () {
      expect(previewDisplayOf(_pq('mcq_single', {}, {'correct': 'o1'})), isNull);
      expect(previewDisplayOf(_pq('essay', {}, {})), isNull);
      expect(previewDisplayOf(_pq('numeric', {}, {})), isNull);
    });

    test('previewReveal keeps the ids and fills the display', () {
      final r = previewReveal(_pq('numeric', {}, {'value': 5}));
      expect(r.display, '5');
      final m = previewReveal(_pq('mcq_single', {}, {'correct': 'o2'}));
      expect(m.correctIds, {'o2'});
    });

    test('marks read like the rest of the page', () {
      expect(previewPointsText(2), '2 marks');
      expect(previewPointsText(1), '1 mark');
      expect(previewPointsText(2.5), '2.5 marks');
      AppConfig.lang = 'ar';
      expect(previewPointsText(2), '٢ درجة');
    });
  });

  group('ExamPreviewBody', () {
    PreviewPaper paper({bool shuffle = false}) => PreviewPaper.fromJson({
          'exam': {'id': 7, 'title': 'T', 'duration_minutes': 45, 'total_points': 6, 'shuffle_questions': shuffle},
          'seed': 7,
          'forms': ['A', 'B'],
          'paper': {
            'sections': [
              {
                'section_id': 1, 'title': 'Part 1', 'mode': 'online', 'navigation': 'free',
                'questions': [
                  {
                    'question_id': 11, 'type': 'mcq_single', 'points': 2,
                    'body': {'prompt': 'Pick', 'options': [{'id': 'o1', 'text': 'Alpha'}, {'id': 'o2', 'text': 'Beta'}]},
                    'key': {'correct': 'o2'}, 'key_display': 'B', 'rubric': [], 'explanation': 'Because beta',
                  },
                  {'question_id': 12, 'type': 'essay', 'points': 4, 'body': {'prompt': 'Explain'}, 'key': {}, 'model_answer': 'The model text', 'rubric': [{'criterion': 'Clarity', 'points': 4}]},
                ],
              },
            ],
          },
        });

    Future<void> pump(WidgetTester tester, Widget w) async {
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(layoutHost(w, scale: 1));
      await tester.pump(const Duration(milliseconds: 200));
    }

    Future<void> details(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('exam.preview.tools')));
      await tester.pump(const Duration(milliseconds: 200));
    }

    testWidgets('student mode: notice always; duration, versions in Details; no model answer, no marks badge', (tester) async {
      await pump(tester, ExamPreviewBody(paper: paper(), keyMode: false, onKeyMode: (_) {}));
      expect(find.byKey(const ValueKey('exam.preview.banner')), findsOneWidget);
      expect(find.text('Duration: 45 min'), findsNothing);
      await details(tester);
      expect(find.text('Duration: 45 min'), findsOneWidget);
      expect(find.byKey(const ValueKey('exam.preview.form.A')), findsOneWidget);
      expect(find.byKey(const ValueKey('exam.preview.form.B')), findsOneWidget);
      expect(find.textContaining('2 questions'), findsOneWidget);
      expect(find.text('2 marks'), findsNothing);
      expect(find.byKey(const ValueKey('exam.preview.reshuffle')), findsNothing);
      expect(find.byKey(const ValueKey('exam.preview.print')), findsNothing);
    });

    testWidgets('key mode: marks and explanation on the first question, the model text on the next, print in Details', (tester) async {
      await pump(tester, ExamPreviewBody(paper: paper(), keyMode: true, onKeyMode: (_) {}, onPrintKey: () {}, onReshuffle: () {}));
      expect(find.text('2 marks'), findsOneWidget);
      expect(find.textContaining('Because beta'), findsOneWidget);
      expect(find.text('The model text'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('exam.preview.next')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('4 marks'), findsOneWidget);
      expect(find.text('The model text'), findsOneWidget);
      expect(find.byKey(const ValueKey('exam.preview.position')), findsOneWidget);
      await details(tester);
      expect(find.textContaining('1 question graded by hand'), findsOneWidget);
      expect(find.byKey(const ValueKey('exam.preview.print')), findsOneWidget);
      expect(find.byKey(const ValueKey('exam.preview.reshuffle')), findsOneWidget);
    });

    testWidgets('the mode tabs and the version chips call back', (tester) async {
      bool? mode;
      String? form;
      await pump(tester, ExamPreviewBody(paper: paper(), keyMode: false, onKeyMode: (v) => mode = v, onForm: (f) => form = f));
      await tester.tap(find.text('Model answer'));
      await tester.pump();
      expect(mode, isTrue);
      await details(tester);
      await tester.tap(find.byKey(const ValueKey('exam.preview.form.B')));
      await tester.pump();
      expect(form, 'B');
    });
  });
}
