// VISUAL review renders of the student exam pages restyled in sweep sx: the course's exams page, the older exams'
// detail, sitting and result, the closed (frozen) page, the code sheet, the ordering question, the offline cards and
// My certificates. At 390x844 and 1360x900. Not a CI suite.
//
//   flutter test test/visual/redesign/sx --update-goldens [--plain-name quiz]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/analytics/student/flags/student_flags_provider.dart';
import 'package:flutter_education_app/features/analytics/student/flags/student_flags_screen.dart';
import 'package:flutter_education_app/features/certificates/student/my_certificate_model.dart';
import 'package:flutter_education_app/features/certificates/student/my_certificates_provider.dart';
import 'package:flutter_education_app/features/certificates/student/my_certificates_screen.dart';
import 'package:flutter_education_app/features/exams/engine_exams_section.dart';
import 'package:flutter_education_app/features/exams/exam_taking_screen.dart';
import 'package:flutter_education_app/features/exams/identity/identity_request_gate.dart';
import 'package:flutter_education_app/features/exams/identity/identity_requests.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_course_exams_widget.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_api.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_detail_screen.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_frozen_screen.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_provider.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_quiz_screen.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_result_screen.dart';
import 'package:flutter_education_app/features/exams/offline/offline_exam_core.dart';
import 'package:flutter_education_app/features/exams/offline/offline_exam_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../support/fake_api.dart';
import '../../../support/redesign/sc_fakes.dart';
import '../kit_golden_harness.dart';

const _ar = ['ar'];
const _light = [false];

Map<String, dynamic> _json(int id, String name, {int used = 0, int max = 3, double? pct, bool? passed, DateTime? start, DateTime? end, bool code = false}) => {
      'id': id, 'name': name, 'course_id': 12, 'course_name': 'الرياضيات', 'duration': 45, 'question_count': 5, 'max_submissions': max, 'submission_count': used,
      'remaining_submissions': max - used, 'is_submitted': pct != null, 'answered_count': pct == null ? 0 : 5, 'enable_passcode': code, 'passing_score': 50,
      'total_marks': 10, 'percentage': pct, 'passed': passed, 'marks_obtained': pct == null ? null : pct / 10,
      'start_date': start?.toUtc().toIso8601String(), 'end_date': end?.toUtc().toIso8601String(),
      'description': 'يغطي الاختبار الدوال الأسية وخصائصها والمعادلات الأسية، ويمكنك استخدام الآلة الحاسبة.',
    };

final _now = DateTime.now();
Duration _d(int days, [int hours = 0]) => Duration(days: days, hours: hours);

final _exams = [
  _json(1, 'اختبار الدوال الأسية', end: _now.add(_d(2))),
  _json(2, 'اختبار المتتابعات', used: 1, pct: 48, passed: false, end: _now.add(_d(5))),
  _json(3, 'اختبار اللوغاريتمات', code: true),
  _json(4, 'اختبار الوحدة الرابعة', start: _now.add(_d(3))),
  _json(5, 'اختبار الوحدة الأولى', used: 3, pct: 88, passed: true),
  _json(6, 'اختبار قديم', end: _now.subtract(_d(4))),
];

final _engine = {
  'server_time': _now.toUtc().toIso8601String(),
  'items': [
    {'id': 1, 'title': 'الاختبار النصفي', 'status': 'published', 'duration_minutes': 60, 'attempts_used': 0, 'attempts_allowed': 2, 'can_start': true, 'open_attempt_id': null, 'results': []},
    {'id': 2, 'title': 'اختبار قصير ١', 'status': 'closed', 'duration_minutes': 20, 'attempts_used': 1, 'attempts_allowed': 1, 'can_start': false, 'open_attempt_id': null,
      'results': [{'attempt_id': 4, 'visible': true, 'percentage': 92, 'passed': true}]},
    {'id': 3, 'title': 'اختبار ورقي', 'status': 'published', 'paper_only': true, 'can_start': false, 'attempts_used': 0, 'attempts_allowed': 1, 'results': []},
    {'id': 4, 'title': 'اختبار بدأته', 'status': 'published', 'duration_minutes': 30, 'can_start': true, 'open_attempt_id': 9, 'attempts_used': 1, 'attempts_allowed': 2, 'results': []},
  ],
};

final _questions = [
  {'id': 1, 'exam_id': 1, 'title': 'إذا كانت د(س) = 2^س، فما قيمة د(3)؟', 'options': ['6', '8', '9', '16'], 'marks': 2, 'order': 1},
  {'id': 2, 'exam_id': 1, 'title': 'Which word means the same as "quick"?', 'options': ['Slow', 'Fast', 'Late'], 'marks': 2, 'order': 2},
  {'id': 3, 'exam_id': 1, 'title': 'متى تكون الدالة الأسية تزايدية؟ وضّح مع مثال.', 'marks': 4, 'order': 3},
  {'id': 4, 'exam_id': 1, 'title': 'الدالة ص = (0.5)^س تزايدية.', 'options': ['صح', 'خطأ'], 'marks': 1, 'order': 4},
  {'id': 5, 'exam_id': 1, 'title': 'ما مجال الدالة الأسية؟', 'options': ['ح', 'ط'], 'marks': 1, 'order': 5},
];

FakeApi _api({double pct = 88, int used = 1}) => FakeApi({
      'GET /api/v1/courses/12/exams/student': (_) => _exams,
      'GET /api/v1/exam/student/exams': (_) => _engine,
      'GET /api/v1/exams/1/questions': (_) => _questions,
      'GET /api/v1/student/review-flags': (_) => {'items': <Object>[], 'settings': {'allow_review_flags': true, 'allow_read_flags': true}},
      'POST /api/v1/exam-answers': (_) => {'is_correct': true, 'marks_obtained': 1},
      'GET /api/v1/exams/1/results': (_) => {
            'marks_obtained': pct / 10, 'total_marks': 10, 'percentage': pct, 'passed': pct >= 50, 'answered_count': 4, 'question_count': 5,
            'submission_count': used, 'remaining_submissions': 3 - used, 'best_percentage': pct,
          },
      'POST /api/v1/student/exams/1/sync-read-flags': (_) => {'ok': true},
    }, latency: Duration.zero);

StudentExamListItem _item(Map<String, dynamic> j) => StudentExamListItem.fromJson(j);

/// A page that starts the older exam 1 and shows its sitting, or the result after [answers] are handed in.
class _Sitting extends StatefulWidget {
  const _Sitting({this.result = false});
  final bool result;

  @override
  State<_Sitting> createState() => _SittingState();
}

class _SittingState extends State<_Sitting> {
  final prov = StudentExamProvider();
  bool ready = false;

  @override
  void initState() {
    super.initState();
    () async {
      await prov.startExam(_item(_exams.first));
      if (widget.result) {
        for (final (i, a) in [(0, '8'), (1, 'Fast'), (2, 'إذا كان الأساس أكبر من 1'), (3, 'خطأ')]) {
          prov.goToQuestion(i);
          prov.selectAnswer(a);
        }
        await prov.submitExam();
      }
      if (mounted) setState(() => ready = true);
    }();
  }

  @override
  void dispose() {
    prov.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
      value: prov,
      child: !ready
          ? const SizedBox()
          : widget.result
              ? StudentExamResultScreen(session: prov.session!, onExit: () {})
              : const StudentExamQuizScreen());
}

void main() {
  late StorageService storage;
  setUpAll(() async {
    storage = await kitGoldenSetUp();
    await storage.saveUser({'id': 7, 'name': 'فيصل العنزي', 'gmail': 'faisal@example.com', 'role': 'student'});
  });

  void fake({double pct = 88, int used = 1}) {
    mockRequestPlugins();
    final api = _api(pct: pct, used: used)..install();
    addTearDown(api.uninstall);
  }

  testWidgets('course exams', (tester) async {
    fake();
    await kitRender(tester, 'sx_course_exams', () => ChangeNotifierProvider(
        create: (_) => StudentExamProvider(),
        child: SingleChildScrollView(padding: const EdgeInsets.all(AppSpace.md), child: StudentCourseExamsWidget(courseId: '12', callback: () async {}))),
        storage: storage);
  });

  testWidgets('detail', (tester) async {
    for (final (n, i) in [('open', 0), ('again', 1), ('soon', 3)]) {
      await kitRender(tester, 'sx_detail_$n', () => ChangeNotifierProvider(create: (_) => StudentExamProvider(), child: StudentExamDetailScreen(exam: _item(_exams[i]))),
          storage: storage, modes: n == 'open' ? const [false, true] : _light, langs: _ar, scaffold: false);
    }
  });

  testWidgets('frozen', (tester) async {
    for (final (n, i) in [('attempts', 4), ('deadline', 5)]) {
      await kitRender(tester, 'sx_frozen_$n', () => StudentExamFrozenScreen(exam: _item(_exams[i]), onBack: () {}),
          storage: storage, modes: n == 'attempts' ? const [false, true] : _light, langs: _ar, scaffold: false);
    }
  });

  testWidgets('quiz', (tester) async {
    fake();
    await kitRender(tester, 'sx_quiz_choice', () => const _Sitting(), storage: storage, scaffold: false, grow: false, act: (t) async {
      await t.tap(find.textContaining(RegExp(r'^[8٨]$')).last);
    });
    await kitRender(tester, 'sx_quiz_english', () => const _Sitting(), storage: storage, scaffold: false, grow: false, modes: _light, langs: _ar,
        act: (t) async => t.tap(find.text('التالي').last));
    await kitRender(tester, 'sx_quiz_written', () => const _Sitting(), storage: storage, scaffold: false, grow: false, modes: _light, langs: _ar, act: (t) async {
      await t.tap(find.text('التالي').last);
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.text('التالي').last);
    });
    await kitRender(tester, 'sx_quiz_handin', () => const _Sitting(), storage: storage, scaffold: false, grow: false, modes: _light, langs: _ar, root: true, act: (t) async {
      await t.tap(find.textContaining(RegExp(r'^[8٨]$')).last);
      await t.pump(const Duration(milliseconds: 400));
      await Navigator.of(t.element(find.byType(StudentExamQuizScreen))).maybePop();
      await t.pump(const Duration(milliseconds: 600));
    });
    await tester.pump(const Duration(seconds: 30));
  });

  testWidgets('result', (tester) async {
    fake();
    await kitRender(tester, 'sx_result_pass', () => const _Sitting(result: true), storage: storage, scaffold: false, modes: _light);
    await tester.pump(const Duration(seconds: 30));
  });

  testWidgets('result fail', (tester) async {
    fake(pct: 20, used: 1);
    await kitRender(tester, 'sx_result_fail', () => const _Sitting(result: true), storage: storage, scaffold: false, modes: _light, langs: _ar);
    await tester.pump(const Duration(seconds: 30));
  });

  testWidgets('passcode', (tester) async {
    await kitRender(tester, 'sx_passcode', () => Builder(builder: (context) => Center(
          child: AppButton.primary(label: 'افتح', onPressed: () => showAppSheet<String>(context, (_) => const ExamPasscodeSheet())))),
        storage: storage, modes: _light, langs: _ar, grow: false, root: true, act: (t) async {
      await t.tap(find.text('افتح'));
      await t.pump(const Duration(milliseconds: 600));
    });
  });

  testWidgets('ordering', (tester) async {
    final api = FakeApi({
      'PUT /api/v1/exam/attempts/7/answers': (o) => {'saved': [], 'ignored': [], 'rejected': [], 'remaining_seconds': 1934},
      'POST /api/v1/exam/attempts/7/events': (o) => {'actions': [], 'state': 'in_progress'},
      'GET /api/v1/exam/attempts/7': (o) => {'remaining_seconds': 1934},
    }, latency: Duration.zero)
      ..install();
    addTearDown(api.uninstall);
    await kitRender(tester, 'sx_ordering', () => const ExamTakingScreen(examTitle: 'اختبار العلوم', deviceId: 'd1', examId: 3, startReply: {
          'exam_session': 's1',
          'attempt': {
            'id': 7, 'state': 'in_progress', 'remaining_seconds': 1934, 'started_at': '2026-12-01T10:00:00Z', 'deadline_at': '2026-12-01T10:45:00Z', 'locked': false,
            'paper': {
              'sections': [
                {'section_id': 1, 'title': '', 'mode': 'online', 'navigation': 'free', 'questions': [
                  {'question_id': 1, 'type': 'ordering', 'points': 3, 'answer': null, 'body': {'prompt': 'رتّب مراحل دورة الماء:', 'items': ['التكثف', 'التبخر', 'الجريان', 'الهطول']}},
                  {'question_id': 2, 'type': 'true_false', 'points': 1, 'answer': null, 'body': {'prompt': 'سؤال'}},
                ]},
              ],
            },
          },
        }), storage: storage, modes: _light, langs: _ar, grow: false);
  });

  testWidgets('offline cards', (tester) async {
    await kitRender(tester, 'sx_offline_cards', () => ListView(padding: const EdgeInsets.all(AppSpace.md), children: [
          for (final s in OfflineStage.values) ...[
            OfflineExamCard(title: 'اختبار الكيمياء، الفصل الثالث', stage: s, hasKey: true, questions: 12, durationMinutes: 30, onTap: () {}),
            AppSpace.gapSm,
          ],
        ]), storage: storage, modes: _light, langs: _ar);
  });

  testWidgets('certificates', (tester) async {
    MyCertificate c(int id, String ar, String state, double progress, [String? reason]) => MyCertificate.fromJson({
          'certificate_id': id, 'course_id': id, 'course_name_ar': ar, 'course_name_en': 'Course $id', 'title': 'شهادة إتمام $ar', 'teacher_name': 'أ. ماجد الشهري',
          'progress': progress, 'state': state, 'can_request': state == 'available', 'rejection_reason': reason,
          'certificate_url': state == 'issued' ? 'https://x.test/c.png' : null, 'issued_at': state == 'issued' ? '2026-11-20T10:00:00' : null,
        });
    for (final embedded in [false, true]) {
      await kitRender(tester, 'sx_certificates_${embedded ? 'embedded' : 'page'}', () => ChangeNotifierProvider<MyCertificatesProvider>.value(
            value: MyCertificatesProvider()
              ..items = [
                c(1, 'الرياضيات', 'issued', 100), c(2, 'الفيزياء', 'available', 100), c(3, 'الكيمياء', 'pending', 100), c(4, 'الأحياء', 'ready_soon', 40),
                c(5, 'الإنجليزي', 'rejected', 100, 'الاسم في الملف الشخصي غير كامل'),
              ],
            child: MyCertificatesView(embedded: embedded),
          ), storage: storage, modes: embedded ? _light : const [false, true], langs: _ar, scaffold: embedded);
    }
    await kitRender(tester, 'sx_certificates_empty', () => ChangeNotifierProvider<MyCertificatesProvider>.value(value: MyCertificatesProvider(), child: const MyCertificatesView()),
        storage: storage, modes: _light, langs: _ar, scaffold: false);
  });

  testWidgets('engine cards', (tester) async {
    await kitRender(tester, 'sx_list_engine', () => ListView(padding: const EdgeInsets.all(AppSpace.md), children: [
          for (final e in _engine['items'] as List) ...[EngineExamCard(exam: Map<String, dynamic>.from(e as Map), onOpen: () {}), AppSpace.gapSm],
        ]), storage: storage, modes: _light, langs: _ar);
  });

  testWidgets('sheets and small pages', (tester) async {
    await kitRender(tester, 'sx_certificate_request', () => const Align(alignment: Alignment.bottomCenter, child: Material(child: CertificateRequestSheet())),
        storage: storage, modes: _light, langs: _ar, grow: false);
    await kitRender(tester, 'sx_nearby_search', () => const Center(child: SizedBox(width: 320, child: AppCard(child: NearbyExamSearch(progress: .4)))),
        storage: storage, modes: _light, langs: _ar, grow: false);
    await kitRender(tester, 'sx_identity', () => Center(child: Padding(padding: const EdgeInsets.all(AppSpace.md), child: IdentityRequestCard(
          item: IdentityRequestItem.listFrom({'items': [
            {'id': 1, 'field': {'id': 1, 'key': 'national_id', 'label_ar': 'الرقم القومي', 'label_en': 'National ID', 'kind': 'digits', 'min_len': 14, 'max_len': 14},
              'exam_title': 'اختبار الفيزياء النصفي', 'paper': true, 'message_ar': 'يحتاج معلمك إلى الرقم القومي للاختبار القادم. يُرجى إدخاله قبل يوم الاختبار.', 'message_en': 'x'},
          ]}).first,
          controller: TextEditingController(), onSubmit: () {}, onLater: () {}, index: 1, total: 2))),
        storage: storage, modes: _light, langs: _ar, grow: false);
    await kitRender(tester, 'sx_review_run', () => StudentFlagsScreen(courseNames: scCourseNames, provider: StudentFlagsProvider(api: ScFakeFlagsApi())..load()),
        storage: storage, modes: _light, langs: _ar, grow: false, root: true, act: (t) async {
      await t.tap(find.text('ابدأ المراجعة').last);
      await t.pump(const Duration(milliseconds: 800));
    });
  });
}
