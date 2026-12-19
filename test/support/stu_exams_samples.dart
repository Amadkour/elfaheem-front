// The student's exams of the redesign mockups (S01 - S04), as server payloads: shared by the logic, layout, request
// and visual tests.
import 'package:flutter_education_app/features/exams/student_v2/stu_exam_cards.dart';

/// A Monday.
final stuNow = DateTime.utc(2026, 12, 14, 7);

String _at(Duration d) => stuNow.add(d).toIso8601String().replaceAll('Z', '');

Map<String, dynamic> stuItem(int id, String title, [Map<String, dynamic> more = const {}]) => {
      'id': id, 'title': title, 'status': 'published', 'course_id': 100, 'my_course_id': 100, 'duration_minutes': 45, 'max_attempts': 1,
      'attempts_used': 0, 'attempts_allowed': 1, 'open_attempt_id': null, 'can_start': false, 'start_block': null, 'paper_only': false,
      'results': <Map<String, dynamic>>[], 'shared': false, ...more,
    };

Map<String, dynamic> stuResultRow([Map<String, dynamic> more = const {}]) =>
    {'attempt_id': 70, 'state': 'graded', 'visible': true, 'score': 17, 'max_score': 20, 'percentage': 85, 'passed': true, ...more};

const stuCourses = <int, StuCourse>{
  100: (title: 'الرياضيات ٣ ثانوي', teacher: 'أ. منى سالم'),
  101: (title: 'الكيمياء ١ ثانوي', teacher: 'أ. هالة عمر'),
  102: (title: 'الفيزياء ٢ ثانوي', teacher: 'أ. كريم فؤاد'),
};

/// S01: one open, two upcoming (one proctored, one on paper in class), two finished.
List<Map<String, dynamic>> stuListItems() => [
      stuItem(1, 'الدوال الأسية', {'can_start': true, 'ends_at': _at(const Duration(minutes: 22)), 'question_count': 20}),
      stuItem(2, 'مراجعة الفصل الأول', {
        'course_id': 101, 'my_course_id': 101, 'duration_minutes': 60, 'question_count': 30, 'opens_at': _at(const Duration(days: 3)),
        'start_block': {'code': 'exam_not_started'}, 'device_ready': false,
        'proctoring_brief': {'device_check': true, 'camera': true, 'mic': true, 'rules': <String>[]},
      }),
      stuItem(3, 'اختبار الفيزياء الشهري', {
        'course_id': 102, 'my_course_id': 102, 'duration_minutes': 0, 'paper_only': true, 'slot_id': 9, 'starts_at': _at(const Duration(days: 6, hours: 2)),
      }),
      stuItem(4, 'اختبار الوحدة الثانية', {
        'attempts_used': 1, 'results': [stuResultRow({'key_sent_at': _at(const Duration(days: -1))})],
      }),
      stuItem(5, 'قوانين نيوتن', {
        'course_id': 102, 'my_course_id': 102, 'attempts_used': 1,
        'results': [{'attempt_id': 71, 'state': 'submitted', 'visible': false, 'submitted_at': _at(const Duration(days: -1))}],
      }),
    ];

Map<String, dynamic> stuSlots() => {
      'items': [
        {'id': 9, 'role': 'student', 'starts_at': _at(const Duration(days: 6, hours: 2)), 'ends_at': _at(const Duration(days: 6, hours: 3)),
          'course': {'name_ar': 'الفيزياء', 'name_en': 'Physics'}, 'rooms': [{'name': 'القاعة ٣'}], 'seat': '١٤'},
      ],
    };

Map<String, dynamic> _answer(int id, int pos, String type, String prompt, {Map<String, dynamic> body = const {}, Object? your, String? words, num? score = 0,
        num max = 1, Object? key, String? keyWords, Map<String, dynamic> more = const {}}) =>
    {
      'question_id': id, 'position': pos, 'type': type, 'prompt': prompt, 'body': {'prompt': prompt, ...body}, 'your_answer': your,
      'your_answer_display': ?words, 'score': score, 'max': max, 'voided': false, 'correct_answer': ?key, 'correct_display': ?keyWords, ...more,
    };

const _choices = {'options': [{'id': 'a', 'text': '٦'}, {'id': 'b', 'text': '٩'}, {'id': 'c', 'text': '٨'}, {'id': 'd', 'text': '١٦'}]};

/// S03: the mark with the model answer.
Map<String, dynamic> stuKeyResult({bool key = true}) => {
      'attempt_id': 70, 'exam_id': 4, 'visible': true, 'state': 'graded', 'score': 17, 'max_score': 20, 'percentage': 85, 'passed': true, 'pass_percent': 50,
      'submitted_at': _at(const Duration(days: -2)),
      if (key) 'key_sent_at': _at(const Duration(days: -1)),
      'answers': [
        _answer(1, 1, 'mcq_single', 'إذا كانت د(س) = ٢^س، فما قيمة د(٣)؟', body: _choices, your: {'option': 'c'}, words: 'ج', score: 1,
            key: key ? {'correct': 'c'} : null, keyWords: key ? 'ج' : null),
        _answer(2, 2, 'mcq_single', 'ما مدى الدالة د(س) = ٢^س؟', body: const {
              'options': [{'id': 'a', 'text': 'كل الأعداد الحقيقية'}, {'id': 'b', 'text': 'الأعداد الموجبة'}, {'id': 'c', 'text': 'الأعداد السالبة'}]},
            your: {'option': 'a'}, words: 'أ', key: key ? {'correct': 'b'} : null, keyWords: key ? 'ب' : null,
            more: {if (key) 'explanation': 'الأساس موجب، فالناتج موجب دائمًا مهما كانت قيمة س.'}),
        _answer(3, 3, 'short_answer', 'متى تكون الدالة الأسية متناقصة؟', your: {'text': 'لما الأساس يكون صغير'}, score: 1, max: 2,
            key: key ? {'model': 'عندما يكون الأساس بين الصفر والواحد'} : null,
            more: {if (key) 'model_answer': 'عندما يكون الأساس بين الصفر والواحد', 'comment': 'الفكرة صحيحة، حدّد الفترة بدقة في المرة القادمة.'}),
        _answer(4, 4, 'numeric', 'أوجد قيمة س إذا كان ٣^س = ٨١', your: null, words: '', key: key ? {'value': 4} : null, keyWords: key ? '٤' : null),
      ],
    };

/// S04: handed in, not marked yet.
Map<String, dynamic> stuPendingResult() =>
    {'attempt_id': 71, 'visible': false, 'state': 'submitted', 'submitted_at': _at(const Duration(days: -1)), 'answered': 18, 'questions_total': 20};

/// S04: under the pass mark with a try left.
Map<String, dynamic> stuFailedResult() => {
      'attempt_id': 72, 'visible': true, 'state': 'graded', 'score': 9, 'max_score': 20, 'percentage': 45, 'passed': false, 'pass_percent': 50, 'attempt_no': 1,
      'max_attempts': 2,
    };

/// S04: a certificate exam passed.
Map<String, dynamic> stuCertResult() => {
      'attempt_id': 73, 'visible': true, 'state': 'graded', 'score': 19, 'max_score': 20, 'percentage': 95, 'passed': true, 'pass_percent': 50,
      'certificate': {'issued': true, 'certificate_id': 5},
    };
