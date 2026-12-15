// VISUAL review renders of the teacher's grading pages (Tea2Exams grade / results) at 390x844 and 1360x900, compared by
// eye with D:/platform/redesign-ref/ref/teacher/085..086_Tea2Exams_*.png. Not a CI suite.
//
//   flutter test test/visual/redesign/t1/t1_grade_golden_test.dart --update-goldens [--plain-name results]
@Tags(['visual'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/app_responsive.dart';
import 'package:flutter_education_app/features/exams/exam_insights.dart' show Appeal;
import 'package:flutter_education_app/features/exams/exam_review.dart';
import 'package:flutter_education_app/features/exams/exam_review_screen.dart';
import 'package:flutter_education_app/features/exams/hub/result/exam_get_result_screen.dart';
import 'package:flutter_education_app/features/exams/hub/result/exam_result_data.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_api.dart';
import '../kit_golden_harness.dart';

String _x(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

const _arNames = ['راكان الحربي', 'فيصل العنزي', 'ليث الدوسري', 'سلمان القرني', 'نايف الشمري', 'عبدالله الغامدي', 'هشام الشمري', 'جواد الغامدي', 'يزيد العتيبي', 'ماجد القحطاني', 'تركي السبيعي', 'نواف الحربي', 'خالد العمري', 'سعد المطيري', 'بدر الزهراني', 'عمر الشهري'];
const _enNames = ['Rakan Alharbi', 'Faisal Alanazi', 'Laith Aldosari', 'Salman Alqarni', 'Nayef Alshammari', 'Abdullah Alghamdi', 'Hisham Alshammari', 'Jawad Alghamdi', 'Yazeed Alotaibi', 'Majed Alqahtani', 'Turki Alsubaie', 'Nawaf Alharbi', 'Khaled Alomari', 'Saad Almutairi', 'Badr Alzahrani', 'Omar Alshehri'];
const _scores = [20.0, 17.5, 18.0, 15.0, 16.0, 12.5, 13.0, 14.0, 10.5, 11.0, 6.0, 8.5];

ResultsBoard resultSample() {
  Map<String, dynamic> a(int id, int student, String state, {double? score}) => {
        'id': id, 'student_id': student, 'state': state, 'score': score, 'max_score': 20,
        'percentage': score == null ? null : score * 5, 'passed': score == null ? null : score >= 10, 'needs_review': false,
      };
  final prompts = [_x('حل معادلة أسية بسيطة', 'Solve a simple exponential equation'), _x('حل ٢ أس (س + ١) = ٣٢', 'Solve 2 to the (x + 1) = 32'), _x('متى تتناقص الدالة', 'When does the function decrease')];
  return ResultsBoard.fromSources(
    exam: {
      'id': 9, 'title': 'x', 'course_id': 7, 'status': 'closed', 'results_policy': 'when_published',
      'results_published_at': null, 'anonymous_grading': false, 'settings': const {}, 'max_score': 20,
      'sections': [
        {
          'title': 'A', 'mode': 'online',
          'questions': [
            for (var i = 0; i < 3; i++) {'id': 100 + i, 'type': 'mcq', 'points': 4, 'body': {'prompt': prompts[i]}},
          ],
        },
      ],
    },
    attempts: {
      'items': [
        for (var i = 0; i < 16; i++) i < 12 ? a(i + 1, 100 + i, 'graded', score: _scores[i]) : a(i + 1, 100 + i, 'submitted'),
      ],
    },
    names: {for (var i = 0; i < 16; i++) 100 + i: (AppConfig.lang == 'ar' ? _arNames : _enNames)[i]},
    analytics: {
      'state': 'ready',
      'data': {
        'items': [
          {'question_id': 100, 'answered': 12, 'difficulty': 0.92, 'points': 4},
          {'question_id': 101, 'answered': 12, 'difficulty': 0.28, 'points': 4},
          {'question_id': 102, 'answered': 12, 'difficulty': 0.71, 'points': 4},
        ],
      },
    },
    hubServer: true,
  );
}

class GradeResultsSample extends StatelessWidget {
  const GradeResultsSample();

  @override
  Widget build(BuildContext context) => T2Scope(
        child: LayoutBuilder(builder: (context, box) {
          final b = resultSample();
          return ResultPage(
            title: _x('اختبار الدوال الأسية', 'Exponential functions quiz'),
            board: b,
            onExport: () {},
            onGradeLog: () {},
            content: ResultBoardView(
              board: b,
              wide: box.maxWidth >= Breakpoints.desktop,
              appeals: 2,
              callbacks: ResultBoardCallbacks(onExport: () {}, onStudio: () {}, onImport: () {}, onScans: () {}, onAnswers: () {}, onPublish: () {}, onDataLab: () {}, onAttempts: () {}, onAllQuestions: () {}),
            ),
          );
        }),
      );
}

ReviewQueue reviewSample() {
  Map<String, dynamic> item(int id, int student, String q, String text, String ev, double conf, double score, String why) {
    final start = text.indexOf(ev);
    return {
      'answer_id': id, 'attempt_id': id, 'question_id': 3, 'type': 'essay', 'student_id': student, 'prompt': q,
      'answer': {'text': text, 'source': 'online'}, 'points': 4, 'review_state': 'proposed', 'proposed_score': score, 'confidence': conf,
      'proposal': {
        'criteria': [
          {'id': 'c1', 'criterion': 'x', 'points': 4, 'score': score, 'fraction': score / 4, 'justification': why,
            'evidence': {'start': start, 'end': start + ev.length}},
        ],
      },
    };
  }

  final q3 = _x('س٣: حل ٣ أس س = ٨١ مع الخطوات', 'Q3: solve 3 to the x = 81, show the steps');
  final q7 = _x('س٧: اشرح متى تكون الدالة الأسية متناقصة', 'Q7: explain when an exponential function decreases');
  return ReviewQueue.fromJson({
    'items': [
      item(1, 100, q3, _x('كتبت ٨١ = ٣ × ٢٧، و إذن الأس ٤ والناتج ٤، لكنني لم أوضّح السبب.', 'I wrote 81 = 3 × 27, so the power is 4 and the answer 4, without saying why.'),
          _x('إذن الأس ٤ والناتج ٤', 'so the power is 4 and the answer 4'), .41, 3, _x('الناتج صحيح، وينقص التبرير', 'Right answer, the reason is missing')),
      item(2, 106, q3, _x('أخذت لو للطرفين وقسمت على لو٣، والجواب ٤.', 'I took logs of both sides, divided by log 3, the answer is 4.'),
          _x('لو للطرفين', 'logs of both sides'), .58, 4, _x('طريقة صحيحة كاملة', 'A complete, correct method')),
      item(3, 101, q7, _x('حين يكون الأساس بين الصفر والواحد، مثل نصف أس س، تقل كلما زادت س.', 'When the base is between zero and one, like a half to the x, it falls as x grows.'),
          _x('الأساس بين الصفر والواحد', 'the base is between zero and one'), .86, 4, _x('مطابق للمفتاح مع مثال', 'Matches the key, with an example')),
    ],
    'total': 36,
    'counts': {'proposed': 12, 'reviewed': 24},
    'accept_threshold': .8,
    'policy': const {},
  });
}

class GradeReviewSample extends StatelessWidget {
  const GradeReviewSample();

  @override
  Widget build(BuildContext context) {
    final q = reviewSample();
    final names = {for (var i = 0; i < 16; i++) 100 + i: (AppConfig.lang == 'ar' ? _arNames : _enNames)[i]};
    return T2Scope(
      child: ReviewPageView(
        examTitle: _x('اختبار الدوال الأسية، الأسئلة المقالية', 'Exponential functions quiz, the essay questions'),
        queue: q,
        names: names,
        onBulk: () {},
        onAppeals: () {},
        onSheets: () {},
        appeals: [
          Appeal.fromJson({'id': 1, 'attempt_id': 1, 'question_id': 3, 'state': 'open', 'reason': _x('كتبت الخطوات صحيحة', 'I wrote the steps right'), 'student_id': 107, 'position': 3}),
          Appeal.fromJson({'id': 2, 'attempt_id': 2, 'question_id': 12, 'state': 'open', 'reason': _x('مفتاح الإجابة', 'The answer key'), 'student_id': 108, 'position': 12}),
        ],
        cards: [
          for (final it in q.items)
            ReviewAnswerCard(item: it, threshold: q.threshold, studentName: names[it.studentId], onAccept: () {}, onEdit: () {}),
        ],
      ),
    );
  }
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

  Future<void> render(WidgetTester t, String name, Widget Function() build, {List<String> langs = const ['ar', 'en']}) async {
    await kitRender(t, 't1/grade_$name', build, storage: storage, modes: const [false], langs: langs);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  }

  testWidgets('grade review', (t) => render(t, 'review', () => const GradeReviewSample()));
  testWidgets('grade results', (t) => render(t, 'results', () => const GradeResultsSample()));
}
