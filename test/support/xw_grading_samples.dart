// The grading tab's sample exam (exams redesign P5) in the server's shapes: `GET …/review`, `…/grading`, `…/appeals`,
// `…/attempts`, `…/review-items`, `…/omr/batches`. Used by test/org/exam_ws_grading_test.dart,
// test/ui/exam_ws_grading_layout_test.dart and test/visual/exam_ws_grading_golden_test.dart.
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';

import 'fake_api.dart';

const gradingExamId = 77;
const base = '/api/v1/exam';

const people = {101: 'عمر حسن', 102: 'مريم خالد', 103: 'كريم فؤاد', 104: 'يوسف أحمد', 105: 'ليلى نبيل', 106: 'سلمى عادل', 107: 'آدم سامي', 108: 'نور محمود'};

Map<String, dynamic> answer(int id, int question, {int student = 101, String prompt = 'اشرح القانون الثالث بمثال من الحياة', String? text, String state = 'proposed',
        double? score = 4, double points = 5, double? confidence = .92, bool abstain = false, String type = 'essay', String? why, String model = 'لكل فعل ردّ فعل مساوٍ له في المقدار ومضادّ في الاتجاه؛ مثال: دفع الحائط، ارتداد البندقية.',
        String source = 'online', int? page, List<Map<String, dynamic>>? criteria, List<String> flags = const [], double? finalScore}) =>
    {
      'answer_id': id,
      'attempt_id': 900 + student,
      'question_id': question,
      'type': type,
      'student_id': student,
      'prompt': prompt,
      'answer': {'text': text ?? 'عندما أدفع الحائط بيدي يدفعني الحائط بقوة مساوية في الاتجاه المعاكس، لذلك أشعر بالضغط على يدي.', 'source': source, 'scan_page_id': page},
      'points': points,
      'key': {'model': model},
      'review_state': state,
      'proposal': score == null
          ? null
          : {
              'abstain': abstain,
              'flags': flags,
              'criteria': criteria ??
                  [
                    {'id': 'c1', 'criterion': 'ذكر القانون', 'points': points, 'score': score, 'fraction': .8, 'justification': why ?? 'ذكر القانون ومثالًا صحيحًا ولم يذكر المقدار.'}
                  ],
            },
      'proposed_score': score,
      'confidence': score == null ? null : confidence,
      'final_score': finalScore,
    };

/// The mockup: question 7 with 8 answers (5 sure), question 12 with 4.
List<Map<String, dynamic>> mockupAnswers() => [
      for (var i = 0; i < 8; i++)
        answer(i + 1, 507, student: 101 + i, confidence: i == 0 ? .92 : (i < 6 ? .96 : .7), score: i == 0 ? 4 : 5),
      for (var i = 0; i < 4; i++)
        answer(i + 20, 512, student: 101 + i, prompt: 'احسب تسارع الجسم ووضّح خطوات الحل', confidence: .7, score: 3),
    ];

Map<String, dynamic> review(List<Map<String, dynamic>> items, {double threshold = .95, Map<String, dynamic> policy = const {}}) => {
      'items': items,
      'total': items.length,
      'counts': {for (final s in {for (final i in items) '${i['review_state']}'}) s: items.where((i) => i['review_state'] == s).length},
      'policy': {'auto_accept': false, 'double_marking': false, 'show_feedback': true, ...policy},
      'accept_threshold': threshold,
    };

Map<String, dynamic> appeal(int id, int student, {int question = 504, int position = 4, String state = 'open', String reason = 'كتبت الوحدة الصحيحة في آخر السطر ولم تُحسب لي.'}) => {
      'id': id, 'attempt_id': 900 + student, 'question_id': question, 'state': state, 'reason': reason,
      'student_id': student, 'position': position, 'max': 2, 'score_before': 1, 'has_photo': false,
    };

Map<String, dynamic> attempt(int student, {String state = 'submitted', double? score, String platform = 'web'}) => {
      'id': 900 + student, 'student_id': student, 'state': state, 'score': score, 'max_score': 20, 'platform': platform, 'needs_review': score == null, 'info': null,
    };

Map<String, dynamic> examRaw({bool paper = false, int open = 12, bool highStakes = false, bool hasDegrees = true}) => {
      'id': gradingExamId,
      'title': 'قوانين نيوتن',
      'status': 'closed',
      'course_id': 10,
      'question_count': 20,
      'high_stakes': highStakes,
      'can_manage': true,
      'settings': {if (paper) 'mode': 'offline'},
      'grading': {'ended': true, 'state': open > 0 ? 'in_progress' : 'corrected', 'submitted': 34, 'papers': paper ? 50 : 0, 'answers_open': open, 'review_open': 0, 'has_degrees': hasDegrees},
      'sections': [
        {
          'id': 1,
          'title': '',
          'position': 0,
          'questions': [for (var n = 1; n <= 20; n++) {'placement_id': n, 'id': 500 + n, 'type': n > 6 ? 'essay' : 'mcq', 'body': {'prompt': 'سؤال $n'}, 'points': 5}],
        }
      ],
    };

/// Everything the tab reads; [onPost] sees every change sent.
FakeApi gradingApi({
  List<Map<String, dynamic>>? items,
  Map<String, int>? answers,
  List<Map<String, dynamic>>? appeals,
  List<Map<String, dynamic>>? attempts,
  Map<String, dynamic> policy = const {},
  List<Map<String, dynamic>> omrItems = const [],
  List<Map<String, dynamic>> batches = const [],
  List<Map<String, dynamic>> unmatched = const [],
  Map<String, FakeHandler> more = const {},
}) {
  final rows = items ?? mockupAnswers();
  final q = review(rows, policy: policy);
  const ex = '$base/exams/$gradingExamId';
  return FakeApi({
    'GET $ex/review': (o) {
      final from = (o.queryParameters['offset'] as int?) ?? 0, n = (o.queryParameters['limit'] as int?) ?? 100;
      return {...q, 'items': rows.skip(from).take(n).toList()};
    },
    'GET $ex/grading': (_) => {'policy': q['policy'], 'queue': {}, 'answers': answers ?? {'none': 224, ...q['counts'] as Map<String, dynamic>, 'reviewed': 19}},
    'GET $ex/appeals': (_) => {'items': appeals ?? [appeal(1, 102), appeal(2, 103)]},
    'GET $ex/attempts': (_) => {'items': attempts ?? [for (final s in people.keys) attempt(s)]},
    'GET $ex/people/names': (_) => {'names': {for (final e in people.entries) '${e.key}': e.value}},
    'GET $ex/omr/students': (_) => {'items': [for (final e in people.entries) {'id': e.key, 'name': e.value}]},
    'GET $ex/review-items': (_) => {'items': omrItems, 'total': omrItems.length, 'open_by_kind': {}},
    'GET $ex/omr/batches': (_) => {'items': batches},
    'GET $ex/scans': (_) => {'items': unmatched},
    ...more,
  });
}

ExamWsContext gradingWs({bool paper = false, int open = 12, bool highStakes = false, bool hasDegrees = true, List<String>? log}) =>
    ExamWsContext.fake(raw: examRaw(paper: paper, open: open, highStakes: highStakes, hasDegrees: hasDegrees), now: DateTime.utc(2026, 12, 18, 10), log: log);

Map<String, dynamic> omrItem(int id, String kind, {String ar = 'دائرتان مظللتان في السؤال ٤', int? student = 102, int page = 3}) => {
      'id': id, 'kind': kind, 'code': 'multiple', 'status': 'open', 'ar': ar, 'en': 'Two bubbles are filled in question 4', 'attempt_id': student == null ? null : 900 + student,
      'question_id': 504, 'student': student == null ? null : {'id': student, 'name': people[student]}, 'page_label': '$page', 'file_name': 'scan-a.pdf',
    };

Map<String, dynamic> batch({int total = 55, int graded = 44, int review = 6, int rejected = 2, int pending = 3}) => {
      'batch_id': 5, 'kind': 'omr', 'total': total, 'done': graded + review + rejected, 'graded': graded, 'review': review, 'rejected': rejected, 'pending': pending,
      'status': pending > 0 ? 'processing' : 'done', 'created_at': '2026-12-17T18:00:00', 'en': '', 'ar': '',
    };
