// The student's «نموذج الإجابة» section and the guest result page (EXAMKEY F5, D-2789): every question type returned
// with the key on it, worst cases (long prompts, a wrong pick, unanswered, cancelled, a teacher's note with criteria,
// an explanation, an older engine's answer without a body) never overflow at 320 x 640 / 1400 x 900, ar / en,
// text x 1.3; the guest page draws loading, a dead link and the result; the pure helpers route and parse.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/exam_grading.dart' show ResultAnswer;
import 'package:flutter_education_app/features/exams/exam_notice.dart';
import 'package:flutter_education_app/features/exams/exam_result_screen.dart';
import 'package:flutter_education_app/features/exams/guest/exam_guest_result_page.dart';
import 'package:flutter_education_app/features/exams/student_v2/stu_result_parts.dart';
import 'package:flutter_education_app/features/exams/student_v2/stu_result_parts.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/xw_strings.dart';
import '../support/xw_strings.dart';
import 'layout_harness.dart';

const _long = 'Photosynthesis converts light energy into chemical energy stored in glucose, releasing oxygen. ';
const _ar = 'تحوّل عملية البناء الضوئي الطاقة الضوئية إلى طاقة كيميائية مخزنة في الجلوكوز وتطلق الأكسجين. ';

final _opts = [
  for (final i in ['o3', 'o1', 'o4', 'o2']) {'id': i, 'text': 'Choice $i: $_long'},
];

Map<String, dynamic> _a(int pos, String type, Map<String, dynamic> body, {Object? your, String? yourDisplay, Object? key, String? keyDisplay,
        double? score = 1, double max = 2, bool voided = false, Map<String, dynamic> extra = const {}}) =>
    {
      'question_id': 100 + pos,
      'position': pos,
      'type': type,
      'prompt': '$_long$_ar',
      'body': {'prompt': '$_long$_ar$_long', ...body},
      'your_answer': your,
      'your_answer_display': ?yourDisplay,
      'score': score,
      'max': max,
      'voided': voided,
      if (voided) 'void_mode': 'full_marks',
      'correct_answer': key,
      'correct_display': ?keyDisplay,
      ...extra,
    };

List<Map<String, dynamic>> _answers() => [
      _a(1, 'mcq_single', {'options': _opts}, your: {'option': 'o4'}, yourDisplay: 'ج', key: {'correct': 'o1'}, keyDisplay: 'ب', score: 0,
          extra: {'explanation': _long * 3}),
      _a(2, 'mcq_multi', {'options': _opts}, your: {'options': ['o1', 'o2']}, yourDisplay: 'ب، د', key: {'correct': ['o1', 'o3']},
          keyDisplay: 'أ، ب'),
      _a(3, 'true_false', {}, your: {'value': false}, yourDisplay: 'خطأ', key: {'correct': true}, keyDisplay: 'صح', score: 0),
      _a(4, 'fill_blank', {'prompt': 'The ___ is the powerhouse of the ___.', 'blanks_count': 2}, your: {'blanks': ['x', 'cell']},
          key: {'blanks': [['mitochondrion', 'mitochondria'], ['cell']]}),
      _a(5, 'matching', {'left': ['Leaf $_long', 'Root'], 'right': ['Water', 'Light $_long']}, your: {'pairs': {'Leaf $_long': 'Water'}},
          key: {'pairs': {'Leaf $_long': 'Light $_long', 'Root': 'Water'}}, keyDisplay: 'Leaf → Light · Root → Water'),
      _a(6, 'ordering', {'items': ['one', 'two', 'three $_long']}, your: {'order': ['three $_long', 'one', 'two']},
          key: {'order': ['one', 'two', 'three $_long']}, score: 0),
      _a(7, 'numeric', {'units': ['m/s²']}, your: {'value': '3', 'unit': 'm/s²'}, key: {'value': 9.8, 'tolerance': 0.1, 'unit': 'm/s²'},
          keyDisplay: '9.8 m/s²', score: 0),
      _a(8, 'short_answer', {}, your: {'text': 'Oxygen'}, key: {'model': _long * 2, 'rubric': [{'criterion': _long, 'points': 1}]},
          score: 2, extra: {'model_answer': _long * 2, 'rubric': [{'criterion': _long, 'points': 1.5}, {'criterion': 'Names oxygen', 'points': 0.5}],
              'comment': _ar * 3, 'criteria': [{'criterion': _long, 'score': 1, 'points': 1.5}, {'criterion': 'Names oxygen', 'score': 0.5}]}),
      _a(9, 'essay', {}, your: null, key: {'model': _ar * 5}, score: 0, extra: {'model_answer': _ar * 5}),
      _a(10, 'file_upload', {}, your: {'file': {'name': 'answer-sheet-with-a-very-long-file-name-photo-from-the-phone.jpg'}},
          key: {'model': _long}, score: null, extra: {'model_answer': _long}),
      _a(11, 'mcq_single', {'options': _opts}, your: {'option': 'o1'}, key: {'correct': 'o1'}, score: 2, voided: true),
      // an older engine: no body, no display
      {'question_id': 300, 'position': 12, 'type': 'essay', 'prompt': _long * 3, 'your_answer': {'text': _long}, 'score': 1, 'max': 4,
        'correct_answer': {'model': _long, 'keywords': ['never', 'shown']}, 'comment': 'Good start'},
    ];

Map<String, dynamic> _result({bool sent = true}) => {
      'attempt_id': 77,
      'exam_id': 5,
      'visible': true,
      'state': 'graded',
      'score': 9.5,
      'max_score': 24,
      'percentage': 39.6,
      'passed': false,
      'pass_percent': 50,
      'key_sent_at': sent ? '2026-12-17T10:30:00' : null,
      'answers': _answers(),
    };

final _png = Uint8List.fromList(const [
  137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137, 0, 0, 0, 13, 73, 68, 65,
  84, 120, 156, 99, 248, 255, 255, 63, 0, 5, 254, 2, 254, 167, 53, 129, 132, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130
]);

void main() {
  setUpAll(loadXwSidecars);
  setUp(() => AppConfig.lang = 'en');

  testWidgets('the model answer section: every type, worst cases, with images', (tester) async {
    final r = _result();
    (r['answers'] as List).add(_a(13, 'mcq_single', {'options': _opts, 'media': [{'id': 'm1', 'alt': 'A leaf under light'}]},
        your: {'option': 'o3'}, key: {'correct': 'o3'}, score: 2));
    await expectNoLayoutErrors(tester, () => ExamResultBody(result: r, examTitle: 'Biology: plants and light $_long', imageLoader: (_) async => _png));
  });

  testWidgets('the answers + key view without a send date, and the filter chips', (tester) async {
    await expectNoLayoutErrors(tester, () => ExamResultBody(result: _result(sent: false), examTitle: 'Biology'));
    AppConfig.lang = 'en';
    await tester.pumpWidget(layoutHost(ExamResultBody(result: _result(), examTitle: 'Biology')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(StuAnswersSection), findsOneWidget);
    expect(find.text('Model answer'), findsWidgets);
    expect(find.textContaining('Model answer sent'), findsOneWidget);
    expect(find.textContaining('Not answered'), findsOneWidget);
    expect(find.textContaining('never'), findsNothing); // a raw key's keywords never reach the page
    await tester.ensureVisible(find.text('Wrong'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Wrong'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('exam.key.q101')), findsOneWidget);
    expect(find.byKey(const ValueKey('exam.key.q102')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a result without the key shows the answers alone', (tester) async {
    final r = _result(sent: false);
    for (final a in (r['answers'] as List).cast<Map<String, dynamic>>()) {
      a.remove('correct_answer');
      a.remove('correct_display');
    }
    await tester.pumpWidget(layoutHost(ExamResultBody(result: r, examTitle: 'Biology')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.widget<StuAnswersSection>(find.byType(StuAnswersSection)).withKey, isFalse);
    expect(find.text('Correct answer'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the guest page: loading, a dead link, the result', (tester) async {
    await expectNoLayoutErrors(tester, () => const ExamGuestResultView(loading: true));
    await expectNoLayoutErrors(tester, () => const ExamGuestResultView(loading: false, error: 'This result link has expired'));
    await expectNoLayoutErrors(tester, () => ExamGuestResultView(loading: false, title: 'Biology $_long', result: _result(), imageLoader: (_) async => _png));
    await expectNoLayoutErrors(tester, () => ExamGuestResultView(loading: false, title: 'Biology', result: const {'visible': false, 'state': 'submitted'}));
  });

  test('guest result links: the token after #, under /app/ too; no token is not a guest link', () {
    expect(examResultTokenFromRoute('/exam-result#abcdefghijklmnopqrstuvwxyz'), 'abcdefghijklmnopqrstuvwxyz');
    expect(examResultTokenFromRoute('/app/exam-result#tok.en-1'), 'tok.en-1');
    expect(examResultTokenFromRoute('/exam-result', webFragment: 'fromthebar'), 'fromthebar');
    expect(examResultTokenFromRoute('/exam-result'), isNull);
    expect(examResultTokenFromRoute('/exam-result#'), isNull);
    expect(examResultTokenFromRoute('/exam-invite#abc'), isNull);
    expect(examResultTokenFromRoute('/exam-results#abc'), isNull);
    expect(examResultTokenFromRoute(null), isNull);
  });

  test('answer_key_sent opens the student result and reloads the open page', () {
    final n = ExamNotice.parse({'kind': 'answer_key_sent', 'data': {'module': 'exam_result', 'exam_id': '5', 'attempt_id': '77'}});
    expect(examNoticeTarget(n), ExamNoticeTarget.studentResult);
    expect(n.attemptId, 77);
    expect(examResultNoticeConcerns({'kind': 'answer_key_sent', 'attempt_id': '77'}, attemptId: 77), isTrue);
    expect(examResultNoticeConcerns({'data': {'kind': 'answer_key_sent', 'attempt_id': 78}}, attemptId: 77), isFalse);
    expect(examResultNoticeConcerns({'kind': 'answer_key_sent', 'exam_id': '5'}, attemptId: 77, examId: 5), isTrue);
    expect(examResultNoticeConcerns({'kind': 'appeal_created', 'attempt_id': '77'}, attemptId: 77), isFalse);
  });

  test('the reveal: choices carry the key, every other type gets the answer in words', () {
    ResultAnswer a(int i) => ResultAnswer.fromJson(_answers()[i]);
    final mcq = examKeyReveal(a(0));
    expect(mcq.correctIds, {'o1'});
    expect(mcq.studentPickIds, {'o4'});
    expect(mcq.display, isNull);
    expect(mcq.verdict, 'wrong');
    expect(examKeyReveal(a(2)).display, 'صح');
    expect(examKeyReveal(a(3)).display, isNotNull); // blanks from the public key when no display came
    expect(examKeyReveal(a(6)).display, '9.8 m/s²');
    final open = examKeyReveal(a(7));
    expect(open.display, isNull); // the model answer is shown instead
    expect(open.hasModel, isTrue);
    expect(open.rubric.length, 2);
    expect(examKeyReveal(a(9)).verdict, 'pending');
    expect(examKeyReveal(a(10)).verdict, isNull); // cancelled: the badge says it
    expect(examKeyUnanswered(a(8)), isTrue);
    expect(examKeyUnanswered(a(0)), isFalse);
    AppConfig.lang = 'en';
    expect(examKeyMarkText(a(1)), 'Your mark 1 of 2');
  });
}
