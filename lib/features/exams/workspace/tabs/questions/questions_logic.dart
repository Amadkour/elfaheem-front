// The Questions tab's decisions (exams redesign P3, T03). Pure.
//
//   wsModelAnswer(q)          the question's answer as the card shows it: the choices with the right ones ticked, a line of
//                             text, or nothing when the teacher has not written one
//   wsMissingAnswers(view)    how many placed questions have no model answer (the now card, the checklist)
//   wsChecklist(view, …)      «قبل الإرسال»: questions · model answers · students · time · when the result shows
library;

import 'package:flutter_education_app/core/app_time.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show asMap;
import 'package:flutter_education_app/features/exams/exam_authoring.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

/// A choice on a question card.
typedef WsChoice = ({String text, bool right});

class WsModelAnswer {
  const WsModelAnswer({this.choices = const [], this.text = '', this.missing = false});

  /// The choices of a choice / true-false question.
  final List<WsChoice> choices;

  /// Any other type: the answer in one text.
  final String text;

  /// No answer written: nothing grades it but the teacher.
  final bool missing;
}

WsModelAnswer wsModelAnswer(PlacedQuestion q) {
  final d = QuestionDraft.fromJson(q.raw);
  switch (q.type) {
    case 'mcq_single' || 'mcq_multi':
      final right = q.type == 'mcq_single' ? {?d.correctSingle} : d.correctMulti;
      return WsModelAnswer(choices: [for (final o in d.options) (text: o.text, right: right.contains(o.id))], missing: right.isEmpty);
    case 'true_false':
      return WsModelAnswer(choices: [
        (text: xw('xw_q_true'), right: d.tfCorrect == true),
        (text: xw('xw_q_false'), right: d.tfCorrect == false),
      ], missing: d.tfCorrect == null);
    case 'fill_blank':
      return _text([for (final b in d.blanks) b.text.trim()].where((s) => s.isNotEmpty).join(' · '));
    case 'matching':
      return _text([for (final p in d.pairs) if (p.right.trim().isNotEmpty) '${p.left.trim()} — ${p.right.trim()}'].join('\n'));
    case 'ordering':
      return _text([for (final (i, x) in d.items.indexed) if (x.text.trim().isNotEmpty) '${i + 1}. ${x.text.trim()}'].join('\n'));
    case 'numeric':
      return _text(d.numValue.trim());
    default:
      final text = d.model.trim();
      if (text.isNotEmpty) return WsModelAnswer(text: text);
      // a marking guide alone is enough for the grader to propose a mark
      final guide = [for (final c in d.rubric) if (c.criterion.trim().isNotEmpty) c.criterion.trim()].join('\n');
      return _text(guide);
  }
}

WsModelAnswer _text(String s) => WsModelAnswer(text: s, missing: s.isEmpty);

int wsMissingAnswers(ExamView v) => [for (final s in v.sections) ...s.questions].where((q) => wsModelAnswer(q).missing).length;

/// Read from the exam's dict; null when it has no sections in it (a list row).
ExamView? wsExamView(Map<String, dynamic> raw) => raw['sections'] is List ? ExamView.fromJson(raw) : null;

enum WsCheckKind { questions, answers, students, time, results }

enum WsCheckState { ok, warn, info }

class WsCheck {
  const WsCheck(this.kind, this.state, this.value);
  final WsCheckKind kind;
  final WsCheckState state;
  final String value;

  String get label => xw('xw_check_${kind.name}');
}

/// When the student sees the result, short («بعد أن تنشرها»).
String wsResultsWhen(String policy) => xw(switch (policy) {
      'after_submit' => 'xw_results_after_submit',
      'hidden' => 'xw_results_hidden',
      _ => 'xw_results_when_published',
    });

/// «٨ أسئلة · ٢٠ درجة».
String wsQuestionsLine(ExamView v) => '${xwCount(v.questionCount, 'xw_n_questions')} · ${wsPoints(v.maxScore)}';

/// «درجتان», «٢٫٥ درجة».
String wsPoints(double p) => p == p.roundToDouble() ? xwCount(p.round(), 'xw_n_marks') : xwFill('xw_marks_decimal', {'n': fmtPoints(p)});

/// [students]: the roster's size; null while it is not known.
List<WsCheck> wsChecklist(ExamView v, {required ExamWsFacts facts, int? students}) {
  final missing = wsMissingAnswers(v);
  final start = v.exam.startsAt;
  return [
    v.questionCount == 0
        ? WsCheck(WsCheckKind.questions, WsCheckState.warn, xw('xw_line_no_questions'))
        : WsCheck(WsCheckKind.questions, WsCheckState.ok, wsQuestionsLine(v)),
    if (v.questionCount > 0)
      missing == 0
          ? WsCheck(WsCheckKind.answers, WsCheckState.ok, xw('xw_answers_complete'))
          : WsCheck(WsCheckKind.answers, WsCheckState.warn, xwCount(missing, 'xw_answers_missing')),
    WsCheck(
        WsCheckKind.students,
        students == null ? WsCheckState.info : (students == 0 ? WsCheckState.warn : WsCheckState.ok),
        students == null ? xw('xw_students_course') : (students == 0 ? xw('xw_students_none') : xwCount(students, 'xw_n_students'))),
    WsCheck(WsCheckKind.time, WsCheckState.info, start == null ? xw('xw_time_on_send') : AppTime.dateTime(start)),
    WsCheck(WsCheckKind.results, WsCheckState.info, wsResultsWhen('${asMap(facts.exam.raw)['results_policy'] ?? v.exam.resultsPolicy}')),
  ];
}
