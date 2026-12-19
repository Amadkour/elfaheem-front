// One exam's results as the engine sends them (exams redesign P6): the mock-up's «اختبار الوحدة الثانية» with 12 students,
// two attempts of the first one, two earlier rounds, and one student's paper. Used by the layout tests, the visual
// renders and the flow test of the results tab, the student's paper and the sheets.
import 'package:flutter_education_app/features/exams/hub/result/exam_result_data.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/results_data.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/student_paper_data.dart';

final xwNow = DateTime.utc(2026, 12, 19, 10);

const xwNames = ['مريم خالد', 'يوسف أحمد', 'عمر حسن', 'ليلى نبيل', 'كريم فؤاد', 'سارة محمود', 'أحمد عبد الرحمن السيد', 'نور الدين', 'هنا سامي', 'زياد طارق', 'ملك عادل', 'علي رضا'];
const _marks = [17.0, 19.0, 9.0, 15.5, 12.0, 18.0, 16.0, 14.0, 20.0, 6.0, 16.5, 13.0];

Map<String, dynamic> xwExam({bool published = false, int round = 1, bool keySent = false, int open = 0}) => {
      'id': 9,
      'title': 'اختبار الوحدة الثانية',
      'course_id': 7,
      'status': 'closed',
      'question_count': 20,
      'results_policy': 'when_published',
      'results_published_at': published ? '2026-12-18T12:00:00' : null,
      'current_round': round,
      'round_opened_at': round > 1 ? '2026-12-16T09:00:00' : null,
      'starts_at': '2026-12-16T08:00:00',
      'ends_at': '2026-12-16T10:00:00',
      'max_score': 20,
      'passing_percent': 50,
      'high_stakes': false,
      'settings': {
        if (keySent) 'key_release': {'all': true, 'at': '2026-12-18T12:00:00', 'explain': true},
        'info_fields': [
          {'key': 'class', 'label': 'الفصل'},
        ],
      },
      'grading': {'ended': true, 'state': open > 0 ? 'in_progress' : 'corrected', 'answers_open': open, 'submitted': 12, 'papers': 0, 'has_degrees': true, 'results_published': published},
      'sections': [
        {
          'id': 1,
          'title': '',
          'questions': [
            for (var i = 1; i <= 12; i++)
              {
                'id': i,
                'question_id': i,
                'position': i,
                'type': 'mcq_single',
                'points': 2,
                'prompt': i == 6 ? 'أيّ الدوال الآتية دالة أسية متناقصة؟' : 'السؤال رقم $i',
                'body': {
                  'prompt': 'السؤال رقم $i',
                  'options': [
                    {'id': 'a', 'text': '٢'},
                    {'id': 'b', 'text': '٨'},
                  ],
                },
                'answer': {'correct': 'b'},
              },
          ],
        },
      ],
    };

Map<String, dynamic> xwAttempts({int open = 0, bool keySent = false, int round = 1}) => {
      'items': [
        for (final (i, _) in xwNames.indexed)
          {
            'id': 101 + i,
            'student_id': 11 + i,
            'attempt_no': i == 0 ? 2 : 1,
            'state': i < open ? 'submitted' : 'graded',
            'score': i < open ? null : _marks[i],
            'max_score': 20,
            'percentage': i < open ? null : _marks[i] * 5,
            'passed': i < open ? null : _marks[i] >= 10,
            'needs_review': i < open,
            'started_at': '2026-12-16T09:0${i % 10}:00',
            'round_no': round,
            'period_id': 'r$round-202612160900',
            'info': {'class': i.isEven ? '٣ / ١' : '٣ / ٢'},
            'flags': {if (keySent) 'key_sent': true},
          },
        {
          'id': 90,
          'student_id': 11,
          'attempt_no': 1,
          'state': 'graded',
          'score': 11,
          'max_score': 20,
          'percentage': 55,
          'passed': true,
          'needs_review': false,
          'started_at': '2026-12-16T08:05:00',
          'round_no': round,
          'period_id': 'r$round-202612160900',
          'flags': const {},
        },
      ],
    };

const xwAnalytics = {
  'state': 'ready',
  'data': {
    'attempts': 12,
    'items': [
      {'question_id': 6, 'type': 'mcq_single', 'points': 2, 'answered': 12, 'difficulty': .38, 'flags': ['negative_discrimination']},
      {'question_id': 11, 'type': 'mcq_single', 'points': 2, 'answered': 12, 'difficulty': .45, 'flags': []},
    ],
  },
};

Map<int, String> get xwNameMap => {for (final (i, n) in xwNames.indexed) 11 + i: n};

ResultsSources xwSources({bool published = false, int round = 1, bool keySent = false, int open = 0}) => ResultsSources(
      exam: xwExam(published: published, round: round, keySent: keySent, open: open),
      attempts: xwAttempts(open: open, keySent: keySent, round: round),
      analytics: xwAnalytics,
      names: xwNameMap,
    );

ResultsBoard xwBoard({bool published = false, int round = 1, bool keySent = false, int open = 0}) =>
    xwSources(published: published, round: round, keySent: keySent, open: open).board();

/// `GET …/rounds`: two earlier rounds and the current one, as T10 draws them.
const xwRounds = {
  'current': 3,
  'rounds': [
    {
      'no': 1,
      'label': 'الدفعة الأولى',
      'opened_at': '2026-11-03T08:00:00',
      'attempts': 40,
      'students': 40,
      'published_at': '2026-11-06T10:00:00',
      'key': {'all': true, 'count': 40},
      'periods': [
        {'id': 'r1-202611030800', 'from': '2026-11-03T08:00:00', 'to': '2026-11-03T10:00:00', 'attempts': 22, 'students': 22, 'submitted': 22, 'graded': 22, 'average': 74.0, 'pass_rate': 86.0},
        {'id': 'r1-202611050800', 'from': '2026-11-05T08:00:00', 'to': '2026-11-05T10:00:00', 'attempts': 18, 'students': 18, 'submitted': 18, 'graded': 18, 'average': 77.5, 'pass_rate': 89.0},
      ],
    },
    {
      'no': 2,
      'label': 'الدفعة الثانية',
      'opened_at': '2026-11-10T08:00:00',
      'attempts': 18,
      'students': 18,
      'published_at': '2026-11-12T10:00:00',
      'key': {'all': false, 'count': 0},
      'periods': [
        {'id': 'r2-202611100800', 'from': '2026-11-10T08:00:00', 'to': '2026-11-10T10:00:00', 'attempts': 18, 'students': 18, 'submitted': 18, 'graded': 18, 'average': 84.0, 'pass_rate': 94.0},
      ],
    },
    {
      'no': 3,
      'label': 'إعادة للغائبين',
      'current': true,
      'retake': false,
      'opened_at': '2026-12-16T08:00:00',
      'attempts': 6,
      'students': 6,
      'published_at': null,
      'key': {'all': false, 'count': 0},
      'periods': [
        {'id': 'r3-202612160900', 'from': '2026-12-16T09:00:00', 'to': '2026-12-16T10:00:00', 'attempts': 6, 'students': 6, 'submitted': 6, 'graded': 6, 'average': 62.0, 'pass_rate': 66.0},
      ],
    },
  ],
  'repeats': {'count': 2, 'student_ids': [11, 12]},
};

const _longText = 'يمرّ بالنقطة (٠، ١)، ومتزايد دائمًا، ومجاله كل الأعداد الحقيقية.';

/// `GET /attempts/101/review`.
Map<String, dynamic> xwReview({bool keySent = false}) => {
      'id': 101,
      'exam_id': 9,
      'student_id': 11,
      'attempt_no': 2,
      'state': 'graded',
      'started_at': '2026-12-16T08:04:00',
      'submitted_at': '2026-12-16T08:42:00',
      'score': 17,
      'max_score': 20,
      'passed': true,
      'risk_score': 0,
      'key_sent_at': keySent ? '2026-12-18T12:00:00' : null,
      'info': {'class': '٣ / ١'},
      'answers': [
        for (final (i, x) in [
          ('إذا كانت د(س) = ٢س، فما قيمة د(٣)؟', 'mcq_single', 'c', 'c', 2.0, 2.0),
          ('أيّ الدوال الآتية دالة أسية متناقصة؟', 'mcq_single', 'a', 'b', 0.0, 2.0),
        ].indexed)
          {
            'answer_id': 501 + i,
            'question_id': 1 + i,
            'type': x.$2,
            'prompt': x.$1,
            'answer': {'option': x.$3},
            'model_answer': {'correct': x.$4},
            'options': const [
              {'id': 'a', 'label': 'أ', 'text': '٢'},
              {'id': 'b', 'label': 'ب', 'text': '٤'},
              {'id': 'c', 'label': 'ج', 'text': '٨'},
            ],
            'final_score': x.$5,
            'points': x.$6,
            'review_state': 'auto',
          },
        {
          'answer_id': 503,
          'question_id': 3,
          'type': 'essay',
          'prompt': 'حلّ المعادلة ٣^(س+١) = ٨١، ووضّح خطوات الحل.',
          'answer': {'text': '٣^(س+١) = ٣^٤، إذن س + ١ = ٤، س = ٤'},
          'model_answer': {'text': '٨١ = ٣^٤، إذن س + ١ = ٤، ومنها س = ٣'},
          'final_score': 3,
          'points': 4,
          'review_state': 'reviewed',
        },
        {
          'answer_id': 504,
          'question_id': 4,
          'type': 'essay',
          'prompt': 'ارسم منحنى ص = ٢^س واذكر خاصيتين له.',
          'answer': {'text': _longText},
          'model_answer': {'text': 'يمرّ بـ (٠، ١)، متزايد، مداه الأعداد الموجبة، والمحور السيني خط تقارب.'},
          'final_score': 4,
          'points': 4,
          'review_state': 'reviewed',
        },
        {
          'answer_id': 505,
          'question_id': 5,
          'type': 'short_answer',
          'prompt': 'اكتب مدى الدالة ص = ٢^س.',
          'answer': null,
          'model_answer': {'text': 'الأعداد الحقيقية الموجبة'},
          'final_score': 0,
          'points': 1,
          'review_state': 'auto',
        },
      ],
    };

/// `GET /attempts/101/key-view` for the same paper: the comment and the explanation come from here.
const xwKeyView = {
  'attempt_id': 101,
  'state': 'graded',
  'answers': [
    {'question_id': 1, 'position': 1, 'type': 'mcq_single', 'prompt': 'إذا كانت د(س) = ٢س، فما قيمة د(٣)؟', 'your_answer': {'option': 'c'}, 'your_answer_display': 'ج) ٨', 'score': 2, 'max': 2, 'correct_answer': {'correct': 'c'}, 'correct_display': 'ج) ٨'},
    {'question_id': 2, 'position': 2, 'type': 'mcq_single', 'prompt': 'أيّ الدوال الآتية دالة أسية متناقصة؟', 'your_answer': {'option': 'a'}, 'your_answer_display': 'أ) ٢', 'score': 0, 'max': 2, 'correct_answer': {'correct': 'b'}, 'correct_display': 'ب) ٤', 'explanation': 'لأن الأساس بين الصفر والواحد'},
    {'question_id': 3, 'position': 3, 'type': 'essay', 'prompt': 'حلّ المعادلة ٣^(س+١) = ٨١، ووضّح خطوات الحل.', 'your_answer': {'text': '٣^(س+١) = ٣^٤، إذن س + ١ = ٤، س = ٤'}, 'score': 3, 'max': 4, 'model_answer': '٨١ = ٣^٤، إذن س + ١ = ٤، ومنها س = ٣', 'comment': 'الخطوات صحيحة، والخطأ في الطرح الأخير.'},
  ],
};

StudentPaper xwPaper({bool keySent = false}) => StudentPaper.fromJson(xwReview(keySent: keySent), xwKeyView);

/// `GET …/reopen-preview`.
Map<String, dynamic> xwReopenPreview({bool key = true, int unfinished = 0, bool needsEnd = true}) => {
      'status': 'closed',
      'ended': true,
      'paused': false,
      'current_round': 1,
      'round': {
        'label': '',
        'attempts': 40,
        'students': 40,
        'unfinished': {'in_progress': unfinished, 'locked': 0},
        'published': true,
        'key_released': key,
        'unpublished_graded': 0,
      },
      'can_continue': !key,
      'continue_block': key ? 'key_released' : null,
      'suggest': key ? 'new_round' : 'continue',
      'needs_end': needsEnd,
      'rounds_on': true,
    };
