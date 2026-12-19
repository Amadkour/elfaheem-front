// The student's older course exams after their move to the new design (sweep sx): the behaviour that had to stay.
//   - the course's exams page asks for its list itself (it waited on its skeleton for ever when no session card had);
//   - detail → sitting → result sends the same requests: one answer per answered question, then the result;
//   - the time running out under the open "Hand in now?" sheet shows the result in place of the sitting;
//   - the result's button is its own button for a screen reader;
//   - an English question on an Arabic page keeps its own direction.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/certificates/student/my_certificates_screen.dart' show CertificateRequestSheet;
import 'package:flutter_education_app/features/exams/engine_exams_section.dart' show ExamPasscodeSheet;
import 'package:flutter_education_app/features/exams/exam_result_screen.dart' show ExamResultBody;
import 'package:flutter_education_app/features/exams/legacy/student/student_course_exams_widget.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_api.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_detail_screen.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_provider.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_quiz_screen.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_result_screen.dart';
import 'package:flutter_education_app/features/exams/offline/offline_exam_screen.dart' show NearbyExamSearch;
import 'package:flutter_education_app/features/exams/stu_exam_sit.dart' show ExamRichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../support/xw_strings.dart';
import '../ui/layout_harness.dart';

Map<String, dynamic> _exam(int id, String name, {int minutes = 10, int max = 3, int used = 0}) => {
      'id': id, 'name': name, 'course_id': 9, 'duration': minutes, 'question_count': 3, 'max_submissions': max, 'submission_count': used,
      'remaining_submissions': max - used, 'is_submitted': false, 'answered_count': 0, 'enable_passcode': false, 'passing_score': 60, 'total_marks': 3,
    };

final _questions = [
  {'id': 1, 'exam_id': 1, 'title': 'What is 2 + 2?', 'options': ['3', '4'], 'marks': 1, 'order': 1},
  {'id': 2, 'exam_id': 1, 'title': 'Capital of Egypt?', 'options': ['Cairo', 'Giza'], 'marks': 1, 'order': 2},
  {'id': 3, 'exam_id': 1, 'title': 'Say why', 'marks': 1, 'order': 3},
];

void main() {
  setUpAll(loadXwSidecars);
  late List<Map<String, dynamic>> sent;
  late FakeApi fake;

  setUp(() {
    AppConfig.lang = 'en';
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    sent = [];
    fake = FakeApi({
      'GET /api/v1/courses/9/exams/student': (_) => [_exam(1, 'Unit quiz'), _exam(2, 'Second quiz')],
      'GET /api/v1/exam/student/exams': (_) => {'items': <Object>[]},
      'GET /api/v1/exams/1/questions': (_) => _questions,
      'GET /api/v1/student/review-flags': (_) => {
            'items': <Object>[],
            'settings': {'allow_review_flags': true, 'allow_read_flags': true},
          },
      'POST /api/v1/exam-answers': (o) {
        sent.add(Map<String, dynamic>.from(o.data as Map));
        return {'is_correct': true, 'marks_obtained': 1};
      },
      'GET /api/v1/exams/1/results': (_) => {
            'marks_obtained': 2, 'total_marks': 3, 'percentage': 66.7, 'passed': true, 'answered_count': 2, 'question_count': 3,
            'submission_count': 1, 'remaining_submissions': 2, 'best_percentage': 66.7,
          },
      'POST /api/v1/student/exams/1/sync-read-flags': (_) => {'ok': true},
    }, latency: const Duration(milliseconds: 5))
      ..install();
  });
  tearDown(() => fake.uninstall());

  Future<void> frames(WidgetTester tester, [int n = 12]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  late GlobalKey<NavigatorState> nav;

  Future<void> start(WidgetTester tester, StudentExamProvider prov, {int minutes = 10}) async {
    nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(layoutHost(Navigator(
      key: nav,
      onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => const Scaffold(body: Text('the course'))),
    ), scale: 1, scaffold: false));
    nav.currentState!.push(MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
            value: prov, child: StudentExamDetailScreen(exam: StudentExamListItem.fromJson(_exam(1, 'Unit quiz', minutes: minutes))))));
    await frames(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('exam.detail.start')));
    await tester.tap(find.byKey(const ValueKey('exam.detail.start')));
    await frames(tester);
    expect(find.byType(StudentExamQuizScreen), findsOneWidget);
  }

  testWidgets('the exams of a course load on their own', (tester) async {
    final prov = StudentExamProvider();
    addTearDown(prov.dispose);
    await tester.pumpWidget(layoutHost(
        ChangeNotifierProvider.value(value: prov, child: SingleChildScrollView(child: StudentCourseExamsWidget(courseId: '9', callback: () async {}))),
        scale: 1));
    await frames(tester);
    expect(find.text('Unit quiz'), findsOneWidget);
    expect(find.text('Second quiz'), findsOneWidget);
    expect(fake.calls.where((c) => c.path == '/api/v1/courses/9/exams/student'), hasLength(1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('sitting → result: the same answers are sent, the flow ends once', (tester) async {
    final prov = StudentExamProvider();
    addTearDown(prov.dispose);
    var finished = 0;
    prov.onFlowFinished = () async => finished++;
    await start(tester, prov);
    expect(find.textContaining('1 of 3'), findsOneWidget);
    expect(prov.secondsLeft, lessThanOrEqualTo(600));
    expect(prov.secondsLeft, greaterThan(590));

    await tester.tap(find.text('4'));
    await frames(tester, 3);
    await tester.tap(find.text('Next'));
    await frames(tester, 5);
    expect(find.textContaining('2 of 3'), findsOneWidget);
    await tester.tap(find.text('Next')); // question 2 stays without an answer
    await frames(tester, 5);
    await tester.enterText(find.byType(TextField), 'Because');
    await frames(tester, 2);
    // back and forth keeps the written answer
    await tester.tap(find.text('Back'));
    await frames(tester, 5);
    await tester.tap(find.text('Next'));
    await frames(tester, 5);
    expect(find.text('Because'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('exam.submit')));
    await frames(tester);
    expect(sent, isEmpty);
    await tester.tap(find.byKey(const ValueKey('exam.submit.confirm')));
    await frames(tester, 20);
    expect(sent.map((a) => (a['exam_id'], a['question_id'], a['answer'])).toList(), [(1, 1, '4'), (1, 3, 'Because')]);
    expect(find.byType(StudentExamResultScreen), findsOneWidget);
    expect(find.byType(StudentExamQuizScreen), findsNothing);
    expect(finished, 0);

    final done = find.byKey(const ValueKey('exam.result.done'));
    await tester.scrollUntilVisible(done, 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(done);
    await tester.pump();
    await tester.tap(done);
    await frames(tester, 20);
    expect(find.text('the course'), findsOneWidget);
    expect(finished, 1);
    expect(prov.session, isNull);
  });

  testWidgets('a new attempt from the result opens a fresh sitting', (tester) async {
    final prov = StudentExamProvider();
    addTearDown(prov.dispose);
    var finished = 0;
    prov.onFlowFinished = () async => finished++;
    await start(tester, prov);
    await tester.tap(find.text('4'));
    await frames(tester, 2);
    await nav.currentState!.maybePop(); // back asks to hand in, as before
    await frames(tester);
    await tester.tap(find.byKey(const ValueKey('exam.submit.confirm')));
    await frames(tester, 20);
    final again = find.byKey(const ValueKey('exam.result.retry'));
    await tester.ensureVisible(again);
    await tester.tap(again);
    await frames(tester, 20);
    expect(find.byType(StudentExamQuizScreen), findsOneWidget);
    expect(prov.session!.answers, isEmpty);
    expect(finished, 0);
    prov.closeSession();
  });

  testWidgets('the time runs out under the open sheet: the result takes the place of the sitting', (tester) async {
    final prov = StudentExamProvider();
    addTearDown(prov.dispose);
    await start(tester, prov, minutes: 1);
    await tester.tap(find.text('4'));
    await frames(tester, 2);
    await nav.currentState!.maybePop();
    await frames(tester);
    expect(find.byKey(const ValueKey('exam.submit.confirm')), findsOneWidget);
    for (var i = 0; i < 66; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await frames(tester, 20);
    expect(find.byType(StudentExamResultScreen), findsOneWidget);
    expect(find.byType(StudentExamQuizScreen, skipOffstage: false), findsNothing);
    expect(find.byKey(const ValueKey('exam.submit.confirm')), findsNothing);
    expect(sent, hasLength(1));
    await nav.currentState!.maybePop();
    await frames(tester, 20);
    expect(find.text('the course'), findsOneWidget);
  });

  testWidgets('the result: its button is a node of its own', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(layoutHost(
        ExamResultBody(
            result: const {'visible': true, 'state': 'graded', 'percentage': 20.0, 'passed': false, 'score': 4.33, 'max_score': 22, 'pass_percent': 50},
            examTitle: 'Unit quiz',
            doneLabel: 'Back to the course',
            onDone: () {}),
        scale: 1));
    await frames(tester, 15);
    expect(tester.getSemantics(find.text('Back to the course')).label, 'Back to the course');
    expect(find.textContaining('Not this time'), findsOneWidget); // far under the pass mark: not "Almost there"
    handle.dispose();
  });

  testWidgets('a question keeps its own direction, on the page\'s start edge', (tester) async {
    AppConfig.lang = 'ar';
    await tester.pumpWidget(layoutHost(const Column(children: [
      ExamRichText('What is this?', style: TextStyle()),
      ExamRichText('ما هذا؟', style: TextStyle()),
      ExamRichText('2. Why?', style: TextStyle()),
    ])));
    // a numbered question: the number on the page's side, the question isolated in its own direction
    expect(tester.widget<Text>(find.textContaining('Why?')).textDirection, TextDirection.rtl);
    final en = tester.widget<Text>(find.text('What is this?')), ar = tester.widget<Text>(find.text('ما هذا؟'));
    expect((en.textDirection, en.textAlign), (TextDirection.ltr, TextAlign.end));
    expect((ar.textDirection, ar.textAlign), (TextDirection.rtl, TextAlign.start));
  });

  testWidgets('layouts: the page before the exam (open, not yet, done), the course exams, the code sheet', (tester) async {
    Map<String, dynamic> long(Map<String, dynamic> more) =>
        {..._exam(1, 'A long final examination title that wraps over two lines'), 'description': 'What it covers, at some length', 'course_name': 'Course', ...more};
    for (final more in [
      <String, dynamic>{},
      {'start_date': DateTime.now().toUtc().add(const Duration(days: 3)).toIso8601String()},
      {'is_submitted': true, 'submission_count': 2, 'percentage': 72.5, 'passed': true, 'marks_obtained': 2, 'answered_count': 3},
    ]) {
      await expectNoLayoutErrors(tester, () => ExamDetailBody(exam: StudentExamListItem.fromJson(long(more)), firstName: 'Abdulrahman', error: 'It did not start', onStart: () {}, onBack: () {}));
    }
    await expectNoLayoutErrors(tester, () => const ExamPasscodeSheet());
    await expectNoLayoutErrors(tester, () => const CertificateRequestSheet());
    await expectNoLayoutErrors(tester, () => const NearbyExamSearch());
    final prov = StudentExamProvider();
    addTearDown(prov.dispose);
    await expectNoLayoutErrors(
        tester, () => ChangeNotifierProvider.value(value: prov, child: SingleChildScrollView(child: StudentCourseExamsWidget(courseId: '9', callback: () async {}))), frames: 8);
  });
}
