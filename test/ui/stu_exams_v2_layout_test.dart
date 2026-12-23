// The student's Exams page and result states (P8, S01 - S04) at 320x640 and 1400x900, ar / en, text x1.3, with the
// longest words; what each button does; and how often the page asks the server.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/courses/student/my_courses/my_courses_provider.dart';
import 'package:flutter_education_app/features/exams/exam_result_screen.dart';
import 'package:flutter_education_app/features/exams/exam_taking_screen.dart' show ExamSubmitSheet;
import 'package:flutter_education_app/features/exams/stu_exam_sit.dart';
import 'package:flutter_education_app/features/exams/student_v2/my_exams_screen.dart';
import 'package:flutter_education_app/features/exams/student_v2/stu_exams_logic.dart';
import 'package:flutter_education_app/features/exams/student_v2/stu_exams_view.dart';
import 'package:flutter_education_app/features/home/student/home_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../support/stu_exams_samples.dart';
import '../support/xw_strings.dart';
import 'layout_harness.dart';

const _long = 'الكيمياء العضوية وتطبيقاتها للصف الثالث الثانوي، الفصل الدراسي الثاني ';

List<StuExam> _exams() => mergeStuExams([
      ...stuListItems(),
      stuItem(10, _long * 2, {'open_attempt_id': 4, 'shared': true, 'shared_count': 3}),
      stuItem(11, _long * 2, {'opens_at': '2026-12-30T09:00:00', 'offline': true, 'start_block': {'code': 'exam_not_started'}}),
      stuItem(12, _long, {'attempts_used': 1, 'attempts_allowed': 2, 'can_start': true, 'results': [stuResultRow({'percentage': 30, 'score': 6, 'passed': false})]}),
      stuItem(13, _long, {'status': 'closed'}),
      stuItem(14, _long, {
        'opens_at': '2026-12-18T09:00:00', 'device_ready': false, 'start_block': {'code': 'exam_not_started'},
        'proctoring_brief': {'device_check': true, 'camera': true, 'rules': <String>[]},
      }),
    ], ExamSlot.parse(stuSlots()));

void main() {
  setUpAll(loadXwSidecars);
  setUp(() => AppConfig.lang = 'en');

  Widget list({void Function(String what, StuExam e)? on}) => SingleChildScrollView(
        child: StuExamsView(
          exams: _exams(),
          now: stuNow,
          courses: {for (final e in stuCourses.entries) e.key: (title: '${e.value.title} $_long', teacher: e.value.teacher)},
          waiting: const [(examId: 20, title: _long, finished: true), (examId: 21, title: '', finished: false)],
          saved: const {2},
          onOpen: (e) => on?.call('open', e),
          onResult: (e) => on?.call('result', e),
          onCheck: (e) => on?.call('check', e),
          onDownload: (e) async => on?.call('download', e),
          onWaiting: (_) {},
        ),
      );

  testWidgets('the list, its finished tab and an empty one never overflow', (tester) async {
    await expectNoLayoutErrors(tester, list);
    await expectNoLayoutErrors(tester, list, act: (t) async {
      final all = find.byKey(const ValueKey('stu.exams.all_finished'));
      await t.ensureVisible(all);
      await t.tap(all);
    });
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: StuExamsView(exams: const [], now: stuNow)));
  });

  testWidgets('the page hero (D-2860): loading, a long kicker and the sentence of the day never overflow', (tester) async {
    for (final exams in [null, const <StuExam>[], _exams()]) {
      await expectNoLayoutErrors(tester, () => SingleChildScrollView(
            child: StuExamsHero(exams: exams, now: stuNow, kicker: 'Good luck, $_long', headAction: const Icon(Icons.refresh_rounded)),
          ));
    }
  });

  testWidgets('each card does its one thing', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 3000);
    addTearDown(tester.view.reset);
    final did = <String>[];
    await tester.pumpWidget(layoutHost(list(on: (w, e) => did.add('$w ${e.id}')), scale: 1));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('stu.exam.open.e1')));
    await tester.tap(find.byKey(const ValueKey('stu.exam.check.e2')));
    await tester.tap(find.byKey(const ValueKey('stu.exam.download.e11')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('stu.exam.e4')));
    expect(did, ['open 1', 'check 2', 'download 11', 'result 4']);
    expect(find.textContaining('xw_p8_'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('every result state', (tester) async {
    for (final r in [stuKeyResult(), stuKeyResult(key: false), stuPendingResult(), stuFailedResult(), stuCertResult()]) {
      await expectNoLayoutErrors(tester, () => ExamResultBody(result: r, examTitle: _long, firstName: 'عبدالرحمن', onDone: () {}, onRetry: () async {},
          onCertificate: () {}, onAppeal: (_) {}));
      expect(find.textContaining('xw_p8_'), findsNothing);
    }
  });

  testWidgets('a result offers only what is true of it', (tester) async {
    Future<void> show(Map<String, dynamic> r) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(layoutHost(ExamResultBody(result: r, examTitle: 'Quiz', onRetry: () async {}, onCertificate: () {}, onDone: () {})));
      await tester.pump(const Duration(milliseconds: 400));
    }

    final retry = find.byKey(const ValueKey('exam.result.retry')), cert = find.byKey(const ValueKey('exam.result.certificate'));
    await show(stuFailedResult());
    expect(retry, findsOneWidget);
    expect(cert, findsNothing);
    await show(stuCertResult());
    expect(cert, findsOneWidget);
    await show(stuPendingResult());
    expect(cert, findsNothing);
    expect(find.textContaining('%'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the exam room bar and the hand-in sheet', (tester) async {
    await expectNoLayoutErrors(tester, () => Column(children: [
          ExamSitBar(title: _long, subtitle: 'Every answer is saved', saved: true, actions: [ExamProctorPill(lost: false, semantics: 'x', onTap: () {})]),
          ExamSitBar(title: _long, subtitle: 'Saving', saved: false, actions: [ExamProctorPill(lost: true, semantics: 'x', onTap: () {})]),
        ]));
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(
          child: ExamSubmitSheet(answered: 18, left: 2, firstLeft: 4, remainingSeconds: 1934, saved: 1, current: 19,
              answeredMap: {for (var i = 1; i <= 20; i++) i: i != 4 && i != 9}, flagged: const {6}, onJump: (_) {}),
        ));
  });

  testWidgets('the page asks for the list once, and not again each minute', (tester) async {
    AppConfig.lang = 'ar';
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    final storage = await StorageService.getInstance();
    final api = FakeApi({'GET /api/v1/exam/student/exams/all': (_) => {'items': stuListItems()}})..install();
    addTearDown(api.uninstall);
    await tester.pumpWidget(MultiProvider(providers: [
      ChangeNotifierProvider(create: (_) => MyAuthProvider(storage: storage)),
      ChangeNotifierProvider(create: (_) => HomeProvider()),
      ChangeNotifierProvider(create: (_) => MyCoursesProvider()),
    ], child: layoutHost(const MyExamsScreen(), scaffold: false, scale: 1)));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final asked = [for (final c in api.calls) if (c.path.contains('exam')) c.key];
    expect(asked, hasLength(1), reason: '$asked');
    expect(find.byType(StuExamsView), findsOneWidget);
    // the tab opens on the home's hero (D-2860), on phones and wide windows alike
    expect(find.byKey(const ValueKey('stu.exams.hero')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
