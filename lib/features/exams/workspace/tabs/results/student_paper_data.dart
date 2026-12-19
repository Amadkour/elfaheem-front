// One student's paper next to the model answer (exams redesign P6, DESIGN T08): the pure half.
//
// Two replies make the page: `GET /attempts/{a}/review` (the marks, the answer ids a mark edit needs, the options in
// this student's order) and `GET /attempts/{a}/key-view` (exactly what the student gets: the answers as readable text,
// the explanation, the teacher's comment). The second is optional: without it the first still fills both boxes.
library;

import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_table_export.dart' show AppColType, AppExportColumn, AppTableExport;
import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMap, asMapList;
import 'package:flutter_education_app/features/exams/exam_answer_key.dart' show keyViewAnswers, optionIdsOf;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show attemptMarked;
import 'package:flutter_education_app/features/exams/exam_grading.dart' show ResultAnswer, answerValueText, keyValueText;
import 'package:flutter_education_app/features/exams/exam_review.dart' show ReviewItem;
import 'package:flutter_education_app/features/exams/exam_taking.dart' show examParseUtc;
import 'package:flutter_education_app/features/exams/workspace/ws_kit.dart' show AnswerTone;
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

double? _num(Object? v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse('$v'));

/// «١٥٫٥», «١٧».
String paperNum(double? v) => v == null ? '—' : appNumber(v, decimals: v == v.roundToDouble() ? 0 : ((v * 10).roundToDouble() == v * 10 ? 1 : 2));

class PaperAnswer {
  const PaperAnswer({
    required this.n,
    required this.questionId,
    required this.prompt,
    required this.answer,
    required this.tone,
    this.answerId,
    this.model,
    this.comment,
    this.score,
    this.max,
    this.proposed,
    this.voided = false,
    this.file,
    this.raw = const {},
  });

  final int n, questionId;

  /// Null: no stored answer to mark (an old paper): the pencil is not drawn.
  final int? answerId;
  final String prompt;

  /// '' = not answered.
  final String answer;
  final String? model, comment;
  final double? score, max;

  /// A mark the machine proposes while the answer waits for the teacher.
  final double? proposed;
  final AnswerTone tone;
  final bool voided;

  /// The uploaded file's name (a file answer), downloadable.
  final String? file;
  final Map<String, dynamic> raw;

  /// What the mark editor needs (the question's rubric opens one stepper per criterion).
  ReviewItem reviewItem(int attemptId) => ReviewItem.fromJson({
        ...raw,
        'attempt_id': attemptId,
        'prompt': prompt,
        'key': raw['model_answer'],
        'proposal': raw['auto_feedback'],
        'proposed_score': score ?? proposed,
      });
}

/// The option ids in words, with this student's letters: «(ج) ٨».
String? _options(Map<String, dynamic> it, Set<String> ids) {
  if (ids.isEmpty) return null;
  final picked = [
    for (final o in asMapList(it['options']))
      if (ids.contains('${o['id']}')) '(${o['label']}) ${o['text']}'.trim(),
  ];
  return picked.isEmpty ? null : picked.join(xw('xw_p6_list_sep'));
}

String _clean(String s) => s.trim() == '—' ? '' : s.trim();

/// A key is {correct | blanks | model …}; a plain answer shape ({text: …}) is read as an answer.
String _modelText(dynamic model) {
  final s = _clean(keyValueText(model));
  return s.isNotEmpty ? s : _clean(answerValueText(model));
}

PaperAnswer _answerOf(int n, Map<String, dynamic> it, ResultAnswer? view) {
  final ans = asMap(it['answer']);
  final file = ans['file'] is Map ? '${asMap(ans['file'])['name'] ?? ''}' : null;
  final model = it['model_answer'];
  final answer = file ?? _options(it, optionIdsOf(ans)) ?? view?.yourAnswerDisplay ?? (ans['source'] == 'manual' ? xw('xw_p6_mark_by_hand') : _clean(answerValueText(ans)));
  final right = _options(it, optionIdsOf(model)) ?? view?.modelAnswer ?? view?.correctDisplay ?? _modelText(model);
  final why = view?.explanation;
  final max = view?.max ?? _num(it['points']);
  final score = view?.voided != null ? view?.score : _num(it['final_score']);
  final empty = answer.trim().isEmpty;
  return PaperAnswer(
    n: n,
    questionId: asInt(it['question_id']),
    answerId: it['answer_id'] == null ? null : asInt(it['answer_id']),
    prompt: '${it['prompt'] ?? view?.prompt ?? ''}'.trim(),
    answer: empty ? '' : answer.trim(),
    model: [if (right.trim().isNotEmpty) right.trim(), if ((why ?? '').isNotEmpty) why!].join(' — '),
    comment: view?.comment,
    score: score,
    max: max,
    proposed: score == null ? _num(it['auto_score']) : null,
    tone: paperTone(score: score, max: max, empty: empty),
    voided: view?.isVoided ?? false,
    file: file,
    raw: it,
  );
}

AnswerTone paperTone({required double? score, required double? max, required bool empty}) {
  if (empty && (score == null || score <= 0)) return AnswerTone.unanswered;
  if (score == null) return AnswerTone.pending;
  if (score <= 0 && (max ?? 0) > 0) return AnswerTone.wrong;
  return max == null || score >= max ? AnswerTone.right : AnswerTone.partial;
}

enum PaperFilter { all, wrong, partial }

class StudentPaper {
  const StudentPaper({
    required this.attemptId,
    required this.answers,
    this.studentId,
    this.attemptNo = 1,
    this.state = '',
    this.platform,
    this.startedAt,
    this.submittedAt,
    this.score,
    this.max,
    this.passed,
    this.keySentAt,
    this.risk = 0,
    this.locked = false,
    this.info = const {},
  });

  final int attemptId, attemptNo, risk;
  final int? studentId;
  final String state;
  final String? platform;
  final DateTime? startedAt, submittedAt, keySentAt;
  final double? score, max;
  final bool? passed;
  final bool locked;
  final Map<String, String> info;
  final List<PaperAnswer> answers;

  /// Counts as graded (D-2820).
  bool get marked => attemptMarked(state, score, platform: platform);
  bool get flagged => risk > 0 || locked;

  int? get minutes => startedAt == null || submittedAt == null ? null : submittedAt!.difference(startedAt!).inMinutes;

  bool _is(PaperAnswer a, PaperFilter f) => switch (f) {
        PaperFilter.all => true,
        PaperFilter.wrong => a.tone == AnswerTone.wrong || a.tone == AnswerTone.unanswered,
        PaperFilter.partial => a.tone == AnswerTone.partial,
      };
  List<PaperAnswer> of(PaperFilter f) => [for (final a in answers) if (_is(a, f)) a];

  factory StudentPaper.fromJson(Map<String, dynamic> review, [Map<String, dynamic>? keyView]) {
    final view = {for (final a in keyView == null ? const <ResultAnswer>[] : keyViewAnswers(keyView)) a.questionId: a};
    final items = asMapList(review['answers'] ?? review['items']);
    // the paper's own order when the key view tells it
    if (view.isNotEmpty && view.values.any((a) => a.position > 0)) {
      int at(Map<String, dynamic> x) => view[asInt(x['question_id'])]?.position ?? 1 << 20;
      final order = {for (final (i, x) in items.indexed) asInt(x['question_id']): i};
      items.sort((a, b) => at(a) != at(b) ? at(a).compareTo(at(b)) : order[asInt(a['question_id'])]!.compareTo(order[asInt(b['question_id'])]!));
    }
    return StudentPaper(
      attemptId: asInt(review['id']),
      studentId: review['student_id'] == null ? null : asInt(review['student_id']),
      attemptNo: asInt(review['attempt_no'], 1),
      state: '${review['state'] ?? ''}',
      platform: review['platform']?.toString(),
      startedAt: examParseUtc(review['started_at']),
      submittedAt: examParseUtc(review['submitted_at']),
      score: _num(review['score']),
      max: _num(review['max_score']),
      passed: review['passed'] as bool?,
      keySentAt: examParseUtc(review['key_sent_at']),
      risk: asInt(review['risk_score']),
      locked: '${review['state']}' == 'locked' || '${review['lock_reason'] ?? ''}'.isNotEmpty,
      info: {for (final e in asMap(review['info']).entries) e.key: '${e.value ?? ''}'},
      answers: [for (final (i, x) in items.indexed) _answerOf(i + 1, x, view[asInt(x['question_id'])])],
    );
  }
}

/// The paper as a file to print: every question with the answer, the model answer and the mark. Call inside
/// `bilingualExport(() => …)`.
AppTableExport studentPaperExport(StudentPaper p, {required String student, required String exam}) => AppTableExport(
      id: 'exam.student.paper',
      title: '$exam — $student',
      fileName: '$exam — $student',
      meta: ['${xw('xw_p6_col_mark')}: ${paperNum(p.score)} / ${paperNum(p.max)}'],
      columns: [
        AppExportColumn('n', xw('xw_p6_question_no'), type: AppColType.number, locked: true),
        AppExportColumn('prompt', xw('xw_p6_question')),
        AppExportColumn('answer', xw('xw_pair_answer_title')),
        AppExportColumn('model', xw('xw_pair_model_title')),
        AppExportColumn('score', xw('xw_p6_col_mark'), type: AppColType.number, decimals: 2),
        AppExportColumn('max', xw('xw_p6_out_of'), type: AppColType.number, decimals: 2),
        AppExportColumn('comment', xw('xw_p6_comment')),
      ],
      rows: [
        for (final a in p.answers)
          {
            'n': a.n,
            'prompt': a.prompt,
            'answer': a.answer.isEmpty ? xw('xw_pair_no_answer') : a.answer,
            'model': a.model ?? '',
            'score': a.score,
            'max': a.max,
            'comment': a.comment ?? '',
          },
      ],
    );
