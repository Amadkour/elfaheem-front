// Sample exams for the workspace frame's tests and goldens (exams redesign P3): one engine dict per stage, with the
// words of the mockups (png/t03*, t04*, t14*). The clock is pinned to [wsNow].
import 'package:flutter_education_app/features/exams/workspace/ws_api.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';

final wsNow = DateTime.utc(2026, 12, 22, 4);
String wsIso(Duration d) => wsNow.add(d).toIso8601String().replaceAll('Z', '');

Map<String, dynamic> _q(int id, String type, String prompt, double points, {List<String>? options, Object? correct, String? model}) => {
      'placement_id': 100 + id,
      'id': id,
      'type': type,
      'points': points,
      'version': 1,
      'pinned_version': 1,
      'body': {
        'prompt': prompt,
        if (options != null) 'options': [for (final (i, o) in options.indexed) {'id': '$i', 'text': o}],
      },
      'answer': {'correct': ?correct, 'model': ?model, 'model_answer': ?model},
    };

/// Eight questions, the essay and the last one without a model answer.
List<Map<String, dynamic>> wsQuestions() => [
      _q(1, 'mcq_single', 'إذا كانت د(س) = س³ − ٤س، فما قيمة د′(٢)؟', 2, options: ['٤', '٨', '١٢', '٠'], correct: '1'),
      _q(2, 'short_answer', 'أوجد معادلة المماس لمنحنى ص = جا س عند س = ٠.', 3, model: 'ص = س'),
      _q(3, 'essay', 'اشرح لماذا تكون الدالة المتصلة غير قابلة للاشتقاق عند نقطة ركنية، مع مثال.', 5),
      _q(4, 'true_false', 'كل دالة قابلة للاشتقاق متصلة.', 1, correct: true),
      _q(5, 'mcq_single', 'مشتقة الدالة هـ^س هي:', 2, options: ['هـ^س', 'س هـ^(س−١)', '١'], correct: '0'),
      _q(6, 'true_false', 'مشتقة الثابت تساوي الثابت نفسه.', 1, correct: false),
      _q(7, 'mcq_single', 'ميل المماس الأفقي يساوي:', 2, options: ['٠', '١', 'غير معرّف'], correct: '0'),
      _q(8, 'essay', 'أوجد القيم القصوى للدالة د(س) = س³ − ٣س مع خطوات الحل.', 4),
    ];

Map<String, dynamic> wsExam(ExamStage stage, {bool paper = false, String? title, bool empty = false}) {
  final after = examStageAfter(stage);
  return {
    'id': 7,
    'title': title ?? (stage == ExamStage.scheduled ? 'مراجعة الفصل الأول' : 'اختبار قصير: الاشتقاق'),
    'status': switch (stage) {
      ExamStage.draft => 'draft',
      ExamStage.scheduled || ExamStage.live || ExamStage.paused || ExamStage.printing => 'published',
      _ => 'closed',
    },
    'version': 3,
    'org_id': null,
    'course_id': 10,
    'course_ids': stage == ExamStage.scheduled ? [10, 11, 12] : [10],
    'duration_minutes': stage == ExamStage.scheduled ? 60 : 30,
    'max_attempts': 1,
    'has_passcode': stage != ExamStage.draft,
    'results_policy': 'when_published',
    'starts_at': switch (stage) {
      ExamStage.draft || ExamStage.printing => null,
      ExamStage.scheduled => wsIso(const Duration(days: 2, hours: 3)),
      _ => wsIso(const Duration(minutes: -23)),
    },
    'ends_at': switch (stage) {
      ExamStage.draft || ExamStage.printing => null,
      ExamStage.scheduled => wsIso(const Duration(days: 2, hours: 5)),
      _ => wsIso(Duration(minutes: after ? -2 : 22)),
    },
    if (stage == ExamStage.paused) 'paused': {'at': wsIso(const Duration(minutes: -3)), 'note': 'انقطع الإنترنت', 'waiting': 12},
    'settings': {
      if (paper) 'mode': 'offline',
      if (stage == ExamStage.finished) 'key_release': {'all': true, 'at': wsIso(Duration.zero)},
    },
    'proctoring': {
      'options': {'preset': stage == ExamStage.scheduled ? 'strict' : 'standard'}
    },
    'sections': [
      {
        'id': 1,
        'title': '',
        'weight': 1,
        'questions': empty ? const [] : wsQuestions(),
      }
    ],
    'max_score': empty ? 0 : 20,
    'question_count': empty ? 0 : 8,
    'can_manage': true,
    'proctored': !paper,
    'attempts': {
      'total': after ? 32 : 0,
      'by_state': {if (examStageRunning(stage)) 'in_progress': 24},
    },
    if (after || paper)
      'grading': {
        'ended': after,
        'state': stage == ExamStage.grading ? 'in_progress' : (stage == ExamStage.sat || stage == ExamStage.printing ? 'waiting' : 'corrected'),
        'submitted': stage == ExamStage.sat || stage == ExamStage.printing ? 0 : 32,
        'papers': 0,
        'answers_open': stage == ExamStage.grading ? 14 : 0,
        'review_open': 0,
        'has_degrees': stage == ExamStage.results || stage == ExamStage.finished || stage == ExamStage.grading && !paper,
        'results_published': stage == ExamStage.finished,
      },
    if (stage == ExamStage.finished) ...{
      'results_published_at': wsIso(const Duration(minutes: -1)),
      'results_policy': 'when_published',
    },
  };
}

ExamBoard wsBoard({int n = 62, int ready = 41, bool check = true}) {
  const names = ['يوسف أحمد', 'مريم خالد', 'عمر حسن', 'سارة محمود', 'ليان عبد الله', 'كريم فؤاد'];
  final items = [
    for (var i = 0; i < n; i++)
      {
        'key': 's$i',
        'student_id': i + 1,
        'name': '${names[i % names.length]}${i < names.length ? '' : ' ${i + 1}'}',
        'guest': i == 2,
        'source': i == 2 ? 'invite' : 'course',
        'state': 'not_started',
        'ready': i >= n - ready ? true : (i == 1 ? false : null),
        'ready_missing': i == 1 ? ['camera'] : const [],
      }
  ];
  return ExamBoard.fromJson({
    'exam_id': 7,
    'round': 1,
    'current_round': 1,
    'status': 'published',
    'device_check_required': check,
    'total_questions': 8,
    'counts': {'not_started': n, 'total': n, 'ready': ready, 'not_ready': 1, 'unchecked': n - ready - 1},
    'items': items,
  });
}

ExamWsContext wsSample(ExamStage stage, {bool paper = false, String? title, bool empty = false, int? missing, List<String>? log, ExamBoard? board}) =>
    ExamWsContext.fake(
      facts: ExamWsFacts.fromJson(wsExam(stage, paper: paper, title: title, empty: empty), missingAnswers: missing ?? (stage == ExamStage.draft && !empty ? 2 : null)),
      now: wsNow,
      course: stage == ExamStage.scheduled ? 'الكيمياء ١ ثانوي' : 'الرياضيات ٣ ثانوي (ب)',
      board: board ?? (stage == ExamStage.scheduled ? wsBoard() : (stage == ExamStage.draft ? wsBoard(n: 34, ready: 0, check: false) : null)),
      log: log,
    );

/// `GET …/live-settings`.
Map<String, dynamic> wsLiveSettings({String status = 'published', bool started = true, Map<String, dynamic>? over}) => {
      'exam_id': 7,
      'status': status,
      'version': 3,
      'starts_at': status == 'draft' ? null : wsIso(const Duration(minutes: -23)),
      'ends_at': status == 'draft' ? null : wsIso(const Duration(minutes: 22)),
      'duration_minutes': 45,
      'max_attempts': 1,
      'has_passcode': true,
      'results_policy': 'when_published',
      'results_view': 'score',
      'show_explanations': true,
      'shuffle_questions': true,
      'shuffle_options': true,
      'has_online_sections': true,
      'sitting': status == 'published' && started ? 24 : 0,
      'started': started,
      'editable': status == 'closed'
          ? ['results_policy', 'results_view', 'show_explanations']
          : [
              if (!started || status == 'draft') 'starts_at',
              'ends_at', 'duration_minutes', if (status != 'draft') 'extra_minutes', 'passcode', 'max_attempts',
              'results_policy', 'results_view', 'show_explanations', 'shuffle_questions', 'shuffle_options', 'info_fields', //
            ],
      'info_fields': const [],
      ...?over,
    };
