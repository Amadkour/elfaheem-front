// The التصحيح tab's decisions (exams redesign P5, DESIGN.md T06 / T13). Pure: no widget, no call.
//
//   GradingTotals.of(answers, sitters)   `GET /exams/{id}/grading` → `answers` ({review_state: n}): what the machine
//                                        marked (`none` = settled on submit, `auto_accepted`), what a person marked,
//                                        what waits; and the students, by `attemptMarked` (D-2820): an all-objective
//                                        attempt stays `submitted` with its score and IS marked
//   groupAnswers(items, place)           the open answers by question, in the exam's order
//   groupAppeals(appeals)                the open appeals by question
//   AnswerGroup.confident(threshold)     the answer ids a bulk approval may take (proposed, sure, not abstained)
//   ScanQueue                            a paper exam's scans: readings, sheets of nobody, photos to retake
//   gradingNow(...)                      the now card: one sentence that says what was auto-graded and what is left
//   gradeWays(facts)                     «طرق أخرى لإدخال الدرجات» under the platform's switches
//
// Tests: test/org/exam_ws_grading_test.dart.
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';

import 'package:flutter_education_app/features/exams/exam_insights.dart' show Appeal;
import 'package:flutter_education_app/features/exams/exam_quick.dart' show ResultRow;
import 'package:flutter_education_app/features/exams/exam_review.dart';
import 'package:flutter_education_app/features/exams/hub/hub_logic.dart' show GradeKind, hubCanImport, hubGradeKinds, kHubAutoCorrectKey, kHubRevisionKey;
import 'package:flutter_education_app/features/exams/paper/review/omr_review.dart' show OmrReviewItem;
import 'package:flutter_education_app/features/exams/paper/scan/omr_scan.dart' show OmrBatchProgress;
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

/// The review states that still need a person (or the grader).
const kOpenAnswerStates = {'needs_review', 'queued', 'proposed', 'second_pending', 'moderation'};

// ─────────────────────────────── totals ───────────────────────────────

class GradingTotals {
  const GradingTotals({this.auto = 0, this.byTeacher = 0, this.waiting = 0, this.queued = 0, this.students = 0, this.studentsMarked = 0});

  /// [answers]: the counts by review state; [sitters]: the exam's attempts.
  factory GradingTotals.of(Map<String, dynamic> answers, [List<ResultRow> sitters = const []]) {
    int at(String k) => (answers[k] as num?)?.toInt() ?? 0;
    final finished = [for (final r in sitters) if (r.finished) r];
    return GradingTotals(
      auto: at('none') + at('auto_accepted'),
      byTeacher: at('reviewed'),
      waiting: kOpenAnswerStates.fold(0, (a, k) => a + at(k)),
      queued: at('queued'),
      students: finished.length,
      studentsMarked: finished.where((r) => r.marked).length,
    );
  }

  /// Answers the machine settled: choice questions on submit, and proposals accepted automatically.
  final int auto;

  /// Answers a person marked.
  final int byTeacher;

  /// Answers still open ([queued] of them are with the automatic grader).
  final int waiting, queued;

  /// Finished papers, and how many of them carry a final mark.
  final int students, studentsMarked;

  int get all => auto + byTeacher + waiting;

  /// The machine's share; never 100 while something waits, never 0 when it did something.
  int get autoPercent {
    if (all == 0) return 0;
    final p = (auto * 100 / all).round();
    if (p >= 100 && auto < all) return 99;
    if (p <= 0 && auto > 0) return 1;
    return p;
  }
}

// ─────────────────────────────── the queue ───────────────────────────────

/// One question's answers in the queue.
class AnswerGroup {
  const AnswerGroup({required this.questionId, required this.prompt, required this.items, this.place});
  final int questionId;
  final String prompt;
  final List<ReviewItem> items;

  /// The question's number in the exam (1…); null = not known.
  final int? place;

  List<ReviewItem> get open => [for (final i in items) if (i.isOpen) i];

  /// The proposals one tap may approve: proposed, at least [threshold] sure, not abstained.
  List<int> confident(double threshold) =>
      [for (final i in items) if (i.reviewState == 'proposed' && !i.abstain && (i.confidence ?? 0) >= threshold) i.answerId];

  /// Still with the automatic grader.
  int get queued => items.where((i) => i.reviewState == 'queued').length;
  int get proposed => items.where((i) => i.isOpen && i.hasProposal).length;
}

const _last = 1 << 30;

/// [place]: question id → its number in the exam. Known numbers first, in order; the answers keep the server's order
/// (least sure first).
List<AnswerGroup> groupAnswers(List<ReviewItem> items, [Map<int, int> place = const {}]) {
  final by = <int, List<ReviewItem>>{};
  for (final i in items) {
    (by[i.questionId] ??= []).add(i);
  }
  final out = [
    for (final e in by.entries)
      AnswerGroup(questionId: e.key, prompt: e.value.map((i) => i.prompt.trim()).firstWhere((p) => p.isNotEmpty, orElse: () => ''), items: e.value, place: place[e.key]),
  ];
  out.sort((a, b) {
    final c = (a.place ?? _last).compareTo(b.place ?? _last);
    return c != 0 ? c : a.questionId.compareTo(b.questionId);
  });
  return out;
}

/// The small line of a question in the queue: how many answers and what the grader made of them.
String answerGroupLine(AnswerGroup g, double threshold, {bool doubleMarking = false}) {
  final n = g.open.length;
  if (n == 0) return xwCount(g.items.length, 'xw_p5_n_done');
  final sure = g.confident(threshold).length;
  return [
    xwCount(n, 'xw_p5_n_answers'),
    if (g.queued == n)
      xw('xw_p5_line_queued')
    else if (sure > 0)
      xwCount(sure, 'xw_p5_line_sure')
    else if (g.proposed == n)
      xw('xw_p5_line_ready')
    else if (g.proposed > 0)
      xwCount(g.proposed, 'xw_p5_line_some')
    else
      xw('xw_p5_line_manual'),
    if (doubleMarking) xw('xw_p5_line_double'),
  ].join(' · ');
}

class AppealGroup {
  const AppealGroup({required this.questionId, required this.items});
  final int questionId;
  final List<Appeal> items;
  int? get place => items.map((a) => a.position).whereType<int>().firstOrNull;
}

List<AppealGroup> groupAppeals(List<Appeal> appeals) {
  final by = <int, List<Appeal>>{};
  for (final a in appeals) {
    if (a.open) (by[a.questionId] ??= []).add(a);
  }
  return [for (final e in by.entries) AppealGroup(questionId: e.key, items: e.value)]
    ..sort((a, b) => (a.place ?? _last).compareTo(b.place ?? _last));
}

/// «تظلّمان على السؤال ٤».
String appealGroupTitle(AppealGroup g) {
  final q = g.place == null ? xw('xw_p5_a_question') : xwFill('xw_p5_the_question_n', {'n': appNumber(g.place!)});
  return xwCount(g.items.length, 'xw_p5_appeals_on').replaceAll('{q}', q);
}

/// «من مريم خالد وكريم فؤاد»; more than two: «من مريم خالد و٣ طلاب آخرين».
String appealFrom(List<String> names) {
  final who = [for (final n in names) if (n.trim().isNotEmpty) n.trim()];
  if (who.isEmpty) return '';
  if (who.length == 1) return xwFill('xw_p5_from_one', {'a': who[0]});
  if (who.length == 2) return xwFill('xw_p5_from_two', {'a': who[0], 'b': who[1]});
  return xwFill('xw_p5_from_many', {'a': who[0], 'n': xwCount(who.length - 1, 'xw_p5_n_others')});
}

// ─────────────────────────────── paper scans ───────────────────────────────

/// What a paper exam's scans need from a person, in the order the tab shows it.
class ScanQueue {
  const ScanQueue({this.items = const [], this.batches = const [], this.unmatchedPages = 0});

  /// The open review items (`GET …/review-items?status=open`).
  final List<OmrReviewItem> items;

  /// The scan batches, newest first (`GET …/omr/batches`).
  final List<OmrBatchProgress> batches;

  /// Written pages no student was found for (`GET …/scans?status=unmatched`).
  final int unmatchedPages;

  /// Marks the reader was not sure of (bubbles, completions, short answers, the form).
  List<OmrReviewItem> get readings => [for (final i in items) if (i.open && i.kind != 'identifier' && i.kind != 'quality') i];
  List<OmrReviewItem> get identifiers => [for (final i in items) if (i.open && i.kind == 'identifier') i];
  List<OmrReviewItem> get blurry => [for (final i in items) if (i.open && i.kind == 'quality') i];

  int get unmatched => identifiers.length + unmatchedPages;
  int get rejected => batches.fold(0, (a, b) => a + b.rejected);
  int get retakes => blurry.length + rejected;

  /// The newest batch with refused photos: where a retake starts.
  OmrBatchProgress? get retakeBatch => batches.where((b) => b.rejected > 0).firstOrNull;

  int get read => batches.fold(0, (a, b) => a + b.graded + b.review);
  int get total => batches.fold(0, (a, b) => a + b.total);
  int get reading => batches.fold(0, (a, b) => a + b.pending);
  int get waiting => readings.length + unmatched + retakes;
  bool get any => total > 0 || items.isNotEmpty || unmatchedPages > 0;
}

// ─────────────────────────────── the now card ───────────────────────────────

/// What the now card's button opens.
enum GradingStep { reviewAnswers, reviewScans, scanPapers, appeals, results }

class GradingNow {
  const GradingNow({required this.title, this.line, this.step, this.label});
  final String title;
  final String? line;
  final GradingStep? step;
  final String? label;
}

/// The one sentence (DESIGN §1.6: say what the machine already did). [essays]: every waiting answer is an essay;
/// [proposals]: the grader suggested a mark for some of them.
GradingNow gradingNow(GradingTotals t, {int appeals = 0, bool paper = false, ScanQueue scans = const ScanQueue(), bool essays = false, bool proposals = false}) {
  final pct = appNumber(t.autoPercent);
  if (paper && scans.waiting > 0) {
    return GradingNow(
      title: scans.read > 0
          ? xwFill('xw_p5_now_scans', {'read': xwCount(scans.read, 'xw_p5_n_papers_read'), 'left': xwCount(scans.waiting, 'xw_p5_n_left_scans')})
          : xwCount(scans.waiting, 'xw_p5_now_scans_only'),
      line: t.waiting > 0 ? xwCount(t.waiting, 'xw_p5_now_scans_then') : xw('xw_p5_now_scans_line'),
      step: GradingStep.reviewScans,
      label: xwCount(scans.waiting, 'xw_p5_do_scans'),
    );
  }
  if (paper && !scans.any && t.all == 0) {
    return GradingNow(title: xw('xw_p5_now_no_scans'), line: xw('xw_p5_now_no_scans_line'), step: GradingStep.scanPapers, label: xw('xw_act_scan'));
  }
  if (t.waiting > 0 && t.queued == t.waiting) {
    return GradingNow(title: xwCount(t.waiting, 'xw_p5_now_queued'), line: t.auto > 0 ? xwFill('xw_p5_auto_part', {'pct': pct}) : null);
  }
  if (t.waiting > 0) {
    final left = xwCount(t.waiting, essays ? 'xw_p5_left_essays' : 'xw_p5_left_answers');
    return GradingNow(
      title: t.auto > 0 ? xwFill('xw_p5_now_mixed', {'pct': pct, 'left': left}) : xwCount(t.waiting, 'xw_p5_now_manual'),
      line: [if (t.auto > 0) xw('xw_p5_now_mixed_line'), if (proposals) xw('xw_p5_now_proposals')].join(' '),
      step: GradingStep.reviewAnswers,
      label: xwCount(t.waiting, 'xw_p5_do_review'),
    );
  }
  final after = appeals > 0
      ? (step: GradingStep.appeals, label: xwCount(appeals, 'xw_p5_do_appeals'))
      : (step: GradingStep.results, label: xw('xw_p5_do_results'));
  final appealLine = appeals > 0 ? xwCount(appeals, 'xw_p5_now_appeals') : null;
  if (t.all == 0) {
    // marks typed or imported leave no answers, only marked papers
    if (t.studentsMarked == 0) return GradingNow(title: xw('xw_p5_now_nobody'), line: xw('xw_p5_now_nobody_line'));
    return GradingNow(title: xw('xw_p5_now_done'), line: appealLine, step: after.step, label: after.label);
  }
  // everything was marked by the machine: say so plainly, with the figures (an all-objective exam never reads as
  // "not graded")
  if (t.byTeacher == 0) {
    return GradingNow(
      title: xw('xw_p5_now_all_auto'),
      line: [
        if (t.studentsMarked > 0)
          xwFill('xw_p5_now_all_auto_line', {'answers': xwCount(t.auto, 'xw_p5_n_auto_answers'), 'students': xwCount(t.studentsMarked, 'xw_p5_n_students')})
        else
          xwCount(t.auto, 'xw_p5_now_auto_answers'),
        ?appealLine,
      ].join(' '),
      step: after.step,
      label: after.label,
    );
  }
  return GradingNow(
    title: xw('xw_p5_now_done'),
    line: [
      if (t.auto > 0) xwFill('xw_p5_now_done_line', {'pct': pct, 'mine': xwCount(t.byTeacher, 'xw_p5_n_by_you')}),
      ?appealLine,
    ].join(' '),
    step: after.step,
    label: after.label,
  );
}

// ─────────────────────────────── other ways in ───────────────────────────────

/// «طرق أخرى لإدخال الدرجات».
enum GradeWay { camera, sheets, written, excel, recheck }

bool _off(String key) => AppConfig.disableList.contains(key);

/// The ways this exam offers under the platform's switches, in the card's order.
List<GradeWay> gradeWays(ExamWsFacts f) => [
      if (!_off('exam.grade_cam')) GradeWay.camera,
      if (!_off(kHubAutoCorrectKey)) GradeWay.sheets,
      if (f.paper && (f.exam.grading?.run == 'essay' || (f.exam.courseId != null && hubGradeKinds().contains(GradeKind.essay)))) GradeWay.written,
      if (hubCanImport(f.exam)) GradeWay.excel,
      if (!_off(kHubRevisionKey) && !_off(kHubAutoCorrectKey)) GradeWay.recheck,
    ];

String gradeWayLabel(GradeWay w) => xw(switch (w) {
      GradeWay.camera => 'xw_p5_way_camera',
      GradeWay.sheets => 'xw_p5_way_sheets',
      GradeWay.written => 'xw_p5_way_written',
      GradeWay.excel => 'xw_p5_way_excel',
      GradeWay.recheck => 'xw_p5_way_recheck',
    });
