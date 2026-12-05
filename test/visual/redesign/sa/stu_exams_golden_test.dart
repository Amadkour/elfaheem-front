// VISUAL review renders of the student's exams (v7 fidelity pass, Stu2Exams 068 … 092): the list, the consent, the
// sitting (every question type, the toast, the hand-in sheet), the result states, the appeal, the offline sitting and
// Review, with the CAST.md demo data, at 390x844 and 1360x900. Compared by eye with
// D:/platform/redesign-ref/ref/student/068_* … 092_*. Not a CI suite.
//
//   flutter test test/visual/redesign/sa/stu_exams_golden_test.dart --update-goldens [--plain-name take]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/analytics/student/flags/student_flags_provider.dart';
import 'package:flutter_education_app/features/analytics/student/flags/student_flags_screen.dart';
import 'package:flutter_education_app/features/exams/exam_consent_screen.dart';
import 'package:flutter_education_app/features/exams/exam_result_screen.dart';
import 'package:flutter_education_app/features/exams/exam_taking_screen.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_list_screen.dart';
import 'package:flutter_education_app/features/exams/offline/offline_exam_core.dart';
import 'package:flutter_education_app/features/exams/offline/offline_exam_screen.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../support/fake_api.dart';
import '../../../support/redesign/sc_fakes.dart';
import '../kit_golden_harness.dart';

bool get _ar => AppConfig.lang == 'ar';

Map<String, dynamic> _q(int id, String type, num points, Map<String, dynamic> body, [Map<String, dynamic>? answer]) =>
    {'question_id': id, 'type': type, 'points': points, 'answer': answer, 'body': body};

/// Faisal's maths exam: 20 questions, the eight kinds of the design at 1, 4, 7, 9, 12, 15, 18 and 20; every one but
/// 19 (and the open one) answered.
Map<String, dynamic> takeStart() {
  final qs = <Map<String, dynamic>>[];
  for (var n = 1; n <= 20; n++) {
    final answered = n != 19;
    qs.add(switch (n) {
      1 => _q(n, 'mcq_single', 2, {
          'prompt': 'إذا كانت د(س) = 2 أُس س، فما قيمة د(3)؟',
          'options': [
            {'id': 'a', 'text': '6'},
            {'id': 'b', 'text': '8'},
            {'id': 'c', 'text': '9'},
            {'id': 'd', 'text': '16'},
          ],
        }, {'option': 'b'}),
      4 => _q(n, 'true_false', 1, {'prompt': 'الدالة ص = (0.5) أُس س تزايدية.'}, {'value': false}),
      7 => _q(n, 'fill_blank', 2, {'prompt': 'أكمل الفراغ: 2 أُس 5 = ___', 'blanks_count': 1}, {'blanks': ['32']}),
      9 => _q(n, 'matching', 2, {
          'prompt': 'وصّل كل قوة بقيمتها:',
          'left': ['2 أُس 0', '2 أُس 3', '3 أُس 2', '10 أُس 2'],
          'right': ['100', '1', '9', '8'],
        }, {'pairs': {'2 أُس 0': '1', '2 أُس 3': '8'}}),
      12 => _q(n, 'numeric', 2, {'prompt': 'حط سعد 100 ريال بربح 5٪ كل سنة يتراكم. كم تصير بعد سنتين؟'}, {'value': '110.25'}),
      15 => _q(n, 'essay', 4, {'prompt': 'من الرسم: متى تكون الدالة الأسية تزايدية؟ وضّح مع مثال.'},
          {'text': 'تكون تزايدية لما يكون الأساس أكبر من 1، مثل ص = 2 أُس س.'}),
      18 => _q(n, 'file_upload', 3, {'prompt': 'حل المسألة 7 من ورقة العمل بخط يدك، وصوّر الحل.'},
          {'file': {'name': 'حل-المسألة-7.jpg'}}),
      20 => _q(n, 'paper', 5, {'prompt': 'ارسم منحنى ص = 2 أُس س على ورقة المربعات.'}),
      _ => _q(n, 'mcq_single', 1, {
          'prompt': 'سؤال $n',
          'options': [
            {'id': 'a', 'text': '1'},
            {'id': 'b', 'text': '2'},
          ],
        }, answered ? {'option': 'a'} : null),
    });
  }
  return {
    'exam_session': 's1',
    'attempt': {
      'id': 7, 'state': 'in_progress', 'remaining_seconds': 1934, 'locked': false,
      'paper': {
        'sections': [
          {'section_id': 1, 'title': '', 'mode': 'online', 'navigation': 'free', 'questions': qs},
        ],
      },
    },
  };
}

FakeApi takeApi() => FakeApi({
      'PUT /api/v1/exam/attempts/7/answers': (o) => {'saved': [], 'ignored': [], 'rejected': [], 'remaining_seconds': 1934},
      'POST /api/v1/exam/attempts/7/events': (o) => {'actions': [], 'state': 'in_progress'},
      'GET /api/v1/exam/attempts/7': (o) => {'remaining_seconds': 1934},
    }, latency: Duration.zero);

/// Taps Next [n] times (the sitting opens on question 1).
Future<void> Function(WidgetTester) nextTimes(int n) => (tester) async {
      for (var i = 0; i < n; i++) {
        await tester.tap(find.text(_ar ? 'التالي' : 'Next').last);
        await tester.pump(const Duration(milliseconds: 300));
      }
    };

final resultAnswers = [
  {'question_id': 1, 'position': 1, 'type': 'mcq_single', 'prompt': 'إذا كانت د(س) = 2 أُس س، فما قيمة د(3)؟', 'your_answer': '8', 'score': 2, 'max': 2},
  {'question_id': 4, 'position': 2, 'type': 'true_false', 'prompt': 'الدالة ص = (0.5) أُس س تزايدية.', 'your_answer': true, 'score': 0, 'max': 1,
    'correct_answer': false},
  {'question_id': 15, 'position': 3, 'type': 'essay', 'prompt': 'من الرسم: متى تكون الدالة الأسية تزايدية؟ وضّح مع مثال.',
    'your_answer': 'لما يكون الأساس أكبر من 1', 'score': 3, 'max': 4},
  {'question_id': 7, 'position': 4, 'type': 'fill_blank', 'prompt': 'أكمل الفراغ: 2 أُس 5 = ___', 'your_answer': '32', 'score': 2, 'max': 2},
];

void main() {
  late StorageService storage;
  setUpAll(() async {
    storage = await kitGoldenSetUp();
    await storage.saveUser({'id': 7, 'name': 'فيصل العنزي', 'gmail': 'faisal@example.com', 'role': 'student'});
  });

  testWidgets('list', (tester) async {
    await kitRender(tester, 'stu_exams_list', () => ChangeNotifierProvider(
          create: (_) => StudentExamProvider(api: ScFakeExamApi()),
          child: StudentExamListScreen(flagsApi: ScFakeFlagsApi(), showOffline: false),
        ), storage: storage, modes: const [false]);
  });

  testWidgets('consent', (tester) async {
    await kitRender(tester, 'stu_exams_consent', () => ConsentBody(
          title: 'إقرار قبل الاختبار', body: 'نص الإقرار', version: 2, requires: const {}, capabilities: const [],
          accepted: false, busy: false, onAccept: () {}, examTitle: 'اختبار الدوال الأسية', subtitle: 'الرياضيات، أ. ماجد الشهري',
          closes: _ar ? 'يقفل بكرة 9:00 م' : 'Closes tomorrow 9:00 PM', firstName: _ar ? 'فيصل' : 'Faisal', questions: 20, minutes: 45, attempts: 2,
        ), storage: storage, modes: const [false], grow: false);
  });

  for (final (i, n) in [(0, 0), (1, 3), (2, 6), (3, 8), (4, 11), (5, 14), (6, 17), (7, 19)]) {
    testWidgets('take q-$i', (tester) async {
      final api = takeApi()..install();
      addTearDown(api.uninstall);
      await kitRender(tester, 'stu_exams_take_q$i', () => ExamTakingScreen(examTitle: 'اختبار الدوال الأسية', startReply: takeStart(), deviceId: 'd1', examId: 3),
          storage: storage, modes: const [false], langs: i == 0 ? const ['ar', 'en'] : const ['ar'], grow: false, act: nextTimes(n));
    });
  }

  testWidgets('take submit sheet', (tester) async {
    await kitRender(tester, 'stu_exams_take_submit', () => const Align(
          alignment: Alignment.bottomCenter,
          child: Material(child: ExamSubmitSheet(answered: 18, left: 1, firstLeft: 19, remainingSeconds: 1934, saved: 2)),
        ), storage: storage, modes: const [false], langs: const ['ar'], grow: false);
  });

  testWidgets('result pass', (tester) async {
    await kitRender(tester, 'stu_exams_result_pass', () => ExamResultBody(
          examTitle: 'اختبار الدوال الأسية، الرياضيات', firstName: _ar ? 'فيصل' : 'Faisal', onDone: () {}, onAppeal: (_) {},
          result: {'visible': true, 'state': 'graded', 'score': 44, 'max_score': 50, 'percentage': 88, 'passed': true, 'answers': resultAnswers},
        ), storage: storage, modes: const [false]);
  });

  testWidgets('result pending', (tester) async {
    await kitRender(tester, 'stu_exams_result_pending', () => ExamResultBody(
          examTitle: 'اختبار الدوال الأسية، الرياضيات', firstName: _ar ? 'فيصل' : 'Faisal', onDone: () {},
          result: const {'visible': false, 'state': 'submitted', 'needs_review': true},
        ), storage: storage, modes: const [false], langs: const ['ar']);
  });

  testWidgets('result fail', (tester) async {
    await kitRender(tester, 'stu_exams_result_fail', () => ExamResultBody(
          examTitle: 'اختبار الدوال الأسية، الرياضيات', firstName: _ar ? 'فيصل' : 'Faisal', onDone: () {}, onAppeal: (_) {},
          result: {'visible': true, 'state': 'graded', 'score': 27, 'max_score': 50, 'percentage': 54, 'passed': false, 'answers': resultAnswers},
        ), storage: storage, modes: const [false], langs: const ['ar']);
  });

  for (final (i, tab) in ['flag', 'wrong'].indexed) {
    testWidgets('review $tab', (tester) async {
      await kitRender(tester, 'stu_exams_review_$tab', () => StudentFlagsScreen(
            initialTab: i, courseNames: scCourseNames,
            provider: StudentFlagsProvider(api: ScFakeFlagsApi())..load(),
          ), storage: storage, modes: const [false], langs: i == 0 ? const ['ar', 'en'] : const ['ar']);
    });
  }

  testWidgets('review empty', (tester) async {
    await kitRender(tester, 'stu_exams_review_empty', () => StudentFlagsScreen(
          courseNames: scCourseNames,
          provider: StudentFlagsProvider(api: ScFakeFlagsApi(empty: true))..load(),
        ), storage: storage, modes: const [false], langs: const ['ar']);
  });

  testWidgets('offline ready', (tester) async {
    await kitRender(tester, 'stu_exams_offline_ready', () => OfflineExamReadyScreen(
          title: 'اختبار الفصل الثاني، الرياضيات', opensAt: DateTime.now().add(const Duration(hours: 14, minutes: 32)), questions: 20, durationMinutes: 45,
        ), storage: storage, modes: const [false], langs: const ['ar'], scaffold: false);
  });

  for (final st in [OfflineStage.waitingToSync, OfflineStage.submitted]) {
    testWidgets('offline ${st.name}', (tester) async {
      await kitRender(tester, 'stu_exams_offline_${st.name}', () => OfflineExamStatusScreen(
            title: 'اختبار الفصل الثاني، الرياضيات',
            sitting: OfflineSitting(examId: 3, n: 1, packageHash: 'h', studentId: 7, bundleId: 'b', stage: st,
                finishedAt: DateTime(2026, 12, 3, 10, 40), bundle: const {'k': 1}),
          ), storage: storage, modes: const [false], langs: const ['ar'], scaffold: false);
    });
  }
}
