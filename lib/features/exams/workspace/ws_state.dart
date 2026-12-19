// The exam workspace's state (exams redesign P0, DESIGN.md §1 – §3, IMPLEMENTATION_PLAN.md P0). Pure: no widget,
// no call. Every package of the redesign reads where an exam stands from here, never from its own guess.
//
//   ExamWsFacts(exam, key:, printed:, missingAnswers:)   plain facts: the exam (`AllExam` = a row of GET /exams/mine,
//                                                         or `AllExam(GET /exams/{id} dict + the row's grading)`),
//                                                         `settings.key_release`, the round, paper printed or not
//   examStageOf(facts)          ExamStage: draft · scheduled · live · paused · grading · results · finished, and the
//                               paper stages printing (not printed / printed before the date) · sat (after the date,
//                               nothing scanned yet)
//   examSteps(facts)            the five-step stepper: FIXED labels (review F-12), the fact in the small line
//   examFirstTab(stage)         the tab the workspace opens on · examTabDimmed / examTabHint: a tab too early
//   examPrimary / examSecondary the one orange action and the one secondary of the now card (null = none; live has
//                               the control bar instead, paused its «استئناف للجميع»)
//   examStateButton(stage)      the header's one state button (draft preview · scheduled copy link · paper print ·
//                               results / finished export)
//   examMenu(facts)             the ⋯ menu: the five items of DESIGN §2 (delete on drafts only, archive otherwise)
//   examStageTone(...)          lives in ws_kit.dart (it needs a BuildContext)
//
// It reuses the hub's decisions (`hub_logic.dart`: hubEnded, hubScheduled, hubCorrectionOf, hubNeedsCorrection,
// hubUnpublished, hubShortWhen) rather than copying them. Words: `ws_strings.dart` keys (sidecar
// assets/translation.json). Tests: test/org/exam_ws_state_test.dart.
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_time.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMap;
import 'package:flutter_education_app/features/exams/exam_all.dart';
import 'package:flutter_education_app/features/exams/exam_answer_key.dart' show KeyReleaseState;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show parseEngineUtc;
import 'package:flutter_education_app/features/exams/exam_rounds.dart' show kExamRoundsFeatureKey;
import 'package:flutter_education_app/features/exams/hub/hub_duplicate.dart' show hubCanDuplicate;
import 'package:flutter_education_app/features/exams/hub/hub_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

/// Sending the model answer (`exam_answer_key.dart`); off = the key steps are skipped.
const kExamKeySendFeatureKey = 'exam.answer_key_send';

bool _off(String key) => AppConfig.disableList.contains(key);

// ─────────────────────────────── the facts ───────────────────────────────

/// Everything the stage, the steps, the actions and the guards are decided from: plain values.
class ExamWsFacts {
  ExamWsFacts(this.exam, {KeyReleaseState? key, bool printed = false, this.missingAnswers, this.unsure = false, int? sitting, int? round})
      : printed = printed || asMap(exam.raw['settings'])['paper_printed'] is Map,
        key = key ?? KeyReleaseState.fromSettings(asMap(exam.raw['settings'])['key_release']),
        sitting = sitting ?? _sittingOf(exam),
        round = round ?? exam.currentRound;

  /// From a plain exam map (tests, the pushed pages): the list row's shape.
  factory ExamWsFacts.fromJson(Map<String, dynamic> raw, {KeyReleaseState? key, bool printed = false, int? missingAnswers, bool unsure = false}) =>
      ExamWsFacts(AllExam(raw), key: key, printed: printed, missingAnswers: missingAnswers, unsure: unsure);

  final AllExam exam;

  /// The model answer's release (`settings.key_release`, or the counts from the board / attempts list).
  final KeyReleaseState key;

  /// Paper: the papers were printed at least once (`settings.paper_printed`, D-2846). Online exams ignore it.
  final bool printed;

  /// How many copies, when the print said so.
  int? get printedCopies => asInt(asMap(asMap(exam.raw['settings'])['paper_printed'])['copies']);

  /// Questions without a model answer; null = not known (the list row does not say).
  final int? missingAnswers;

  /// Neither the exam nor a list's row said how the marking stands (a grading assistant on an older server): the
  /// grading tab leads and nothing is claimed about the results.
  final bool unsure;

  /// Students answering now (`attempts.by_state.in_progress`); null = unknown.
  final int? sitting;

  /// The round students sit now (1 until a new round).
  final int round;

  static int? _sittingOf(AllExam e) {
    final by = asMap(asMap(e.raw['attempts'])['by_state']);
    return by.isEmpty ? null : asInt(by['in_progress']);
  }

  int get id => exam.id;
  String get title => exam.displayTitle;

  /// On paper: nobody sits it in the app (no pause, no extend, the print stages). An attached exam file may be either.
  bool get paper => exam.onPaper;
  bool get draft => exam.draft;
  bool get published => exam.published;
  bool get closed => exam.status == 'closed';
  bool get archived => exam.status == 'archived';
  bool get paused => exam.paused != null;

  /// The model answer is out to anyone in the current round: the server answers 409 `key_released` to whatever
  /// would let a student answer again (DESIGN §3b).
  bool get keyOut => key.any;

  /// Answers and scanned items still waiting for a person.
  int get openAnswers => (exam.grading?.answersOpen ?? 0) + (exam.grading?.reviewOpen ?? 0);

  /// Some answer carries a mark.
  bool get graded => exam.grading?.hasDegrees ?? exam.resultsPublished;

  int get submitted => exam.grading?.submitted ?? exam.attempts;

  bool get _afterSubmit => '${exam.raw['results_policy'] ?? asMap(exam.raw['settings'])['results_policy'] ?? ''}' == 'after_submit';

  /// Students can see their marks: published, shown right after submitting, or published by a send to all.
  bool get resultsVisible => exam.resultsPublished || (exam.grading?.resultsPublished ?? false) || _afterSubmit || key.all;

  /// The model answer step applies: an online exam somebody answered, with the feature on.
  bool get keyApplies => !paper && submitted > 0 && !_off(kExamKeySendFeatureKey);

  /// Has the window ended (the server's word when it sent one, else the end time)?
  bool ended({DateTime? now}) => hubEnded(exam, now: now);

  /// The start is behind us (an exam without a start opened when it was sent).
  bool started({DateTime? now}) {
    final s = exam.startsAt;
    return s == null || !s.isAfter(now ?? DateTime.now().toUtc());
  }

  /// Students may still answer: published, not paused, its window not over.
  bool running({DateTime? now}) => published && !paused && !ended(now: now) && started(now: now);
}

// ─────────────────────────────── the stage ───────────────────────────────

/// Where an exam stands (DESIGN §1.2). printing / sat are the paper exam's steps 2 and 3.
enum ExamStage { draft, scheduled, live, paused, printing, sat, grading, results, finished }

ExamStage examStageOf(ExamWsFacts f, {DateTime? now}) {
  final e = f.exam;
  if (f.draft) return ExamStage.draft;
  if (f.archived) return ExamStage.finished;
  final g = e.grading;
  final ended = f.ended(now: now);
  if (f.paper && !f.graded) {
    // papers are being scanned or marked: the grading leads, whatever the date says
    if (g != null && (g.papers > 0 || g.state == 'in_progress' || f.openAnswers > 0)) return ExamStage.grading;
    if (f.published && !ended && (!f.printed || !f.started(now: now) || e.startsAt == null)) return ExamStage.printing;
    return f.unsure ? ExamStage.grading : ExamStage.sat;
  }
  if (!f.paper && f.published && !ended) {
    if (f.paused) return ExamStage.paused;
    if (hubScheduled(e, now: now)) return ExamStage.scheduled;
    return ExamStage.live;
  }
  if (!f.paper && f.paused) return ExamStage.paused;
  // the window is over (or a paper exam has marks)
  if (f.unsure) return ExamStage.grading;
  if (g == null) return f.resultsVisible ? ExamStage.finished : ExamStage.results;
  if (hubNeedsCorrection(e) || hubCorrectionOf(e) == HubCorrection.inProgress) return ExamStage.grading;
  if (!f.graded) return (!f.paper && f.submitted == 0) ? ExamStage.finished : ExamStage.grading;
  if (!f.resultsVisible) return ExamStage.results;
  if (f.keyApplies && !f.keyOut) return ExamStage.results;
  return ExamStage.finished;
}

/// The pill's words.
String examStageLabel(ExamStage s) => xw(switch (s) {
      ExamStage.draft => 'xw_stage_draft',
      ExamStage.scheduled => 'xw_stage_scheduled',
      ExamStage.live => 'xw_stage_live',
      ExamStage.paused => 'xw_stage_paused',
      ExamStage.printing => 'xw_stage_printing',
      ExamStage.sat => 'xw_stage_sat',
      ExamStage.grading => 'xw_stage_grading',
      ExamStage.results => 'xw_stage_results',
      ExamStage.finished => 'xw_stage_finished',
    });

/// Students can (or soon will) be in it: the live board's stages.
bool examStageRunning(ExamStage s) => s == ExamStage.live || s == ExamStage.paused;

/// The window is over: grading, results, finished (and a paper exam that was sat).
bool examStageAfter(ExamStage s) => const {ExamStage.sat, ExamStage.grading, ExamStage.results, ExamStage.finished}.contains(s);

// ─────────────────────────────── the stepper ───────────────────────────────

enum WsStepState { done, current, todo }

/// One step: its fixed label, its state and the one fact in its small line (null = none).
class WsStep {
  const WsStep({required this.index, required this.label, required this.state, this.line});
  final int index;
  final String label;
  final WsStepState state;
  final String? line;
}

/// The step a stage stands on (0 – 4); 5 = every step done.
int examStepIndex(ExamStage s) => switch (s) {
      ExamStage.draft => 0,
      ExamStage.scheduled || ExamStage.printing => 1,
      ExamStage.live || ExamStage.paused || ExamStage.sat => 2,
      ExamStage.grading => 3,
      ExamStage.results => 4,
      ExamStage.finished => 5,
    };

/// The five labels: مسودة → مجدول → جارٍ → التصحيح → النتائج, or for paper مسودة → الطباعة والتسليم → أُدّي → التصحيح →
/// النتائج. They never change with the state.
List<String> examStepLabels({required bool paper}) => [
      xw('xw_step_draft'),
      xw(paper ? 'xw_step_print' : 'xw_step_scheduled'),
      xw(paper ? 'xw_step_sat' : 'xw_step_live'),
      xw('xw_step_grading'),
      xw('xw_step_results'),
    ];

List<WsStep> examSteps(ExamWsFacts f, {DateTime? now}) {
  final stage = examStageOf(f, now: now);
  final at = examStepIndex(stage);
  final labels = examStepLabels(paper: f.paper);
  return [
    for (var i = 0; i < 5; i++)
      WsStep(
        index: i,
        label: labels[i],
        state: i < at ? WsStepState.done : (i == at ? WsStepState.current : WsStepState.todo),
        line: _stepLine(f, stage, i, i < at ? WsStepState.done : (i == at ? WsStepState.current : WsStepState.todo), now),
      ),
  ];
}

String? _stepLine(ExamWsFacts f, ExamStage stage, int i, WsStepState s, DateTime? now) {
  if (s == WsStepState.todo) return null;
  final e = f.exam;
  final done = s == WsStepState.done;
  switch (i) {
    case 0:
      if (done) return null;
      return e.questionCount == 0 ? xw('xw_line_no_questions') : xwCount(e.questionCount, 'xw_n_questions');
    case 1:
      if (f.paper) {
        final copies = f.printedCopies ?? 0;
        if (copies > 0) return xwCount(copies, 'xw_line_n_printed');
        return done ? null : xw(f.printed ? 'xw_line_printed' : 'xw_line_not_printed');
      }
      if (done) return null; // an exam without a start time skips «مجدول» the moment it is sent
      return e.startsAt == null ? null : xwFill('xw_line_opens', {'when': hubShortWhen(e.startsAt!, now: now)});
    case 2:
      if (f.paper) return e.startsAt == null ? null : hubShortWhen(e.startsAt!, now: now);
      if (stage == ExamStage.paused) return xw('xw_line_paused');
      if (done) {
        // ended by hand before its time: the moment it was ended, not the planned close (a reopen clears the stamp)
        final byHand = parseEngineUtc(asMap(e.raw['settings'])['closed_at']);
        final end = byHand != null && (e.endsAt == null || byHand.isBefore(e.endsAt!)) ? byHand : e.endsAt;
        return end == null ? xw('xw_line_ended') : xwFill('xw_line_ended_at', {'when': hubShortWhen(end, now: now)});
      }
      final start = e.startsAt;
      if (start == null || f.round > 1) return null; // a new round keeps the first one's start: «since 3 days» would be wrong
      final mins = (now ?? DateTime.now().toUtc()).difference(start).inMinutes;
      return mins < 1 ? xw('xw_line_just_opened') : xwFill('xw_line_since', {'span': _span(mins)});
    case 3:
      if (done) return xw('xw_line_complete');
      if (f.openAnswers > 0) return xwCount(f.openAnswers, 'xw_n_answers_waiting');
      if (f.paper && (e.grading?.papers ?? 0) == 0) return xw('xw_line_not_scanned');
      return null;
    default:
      if (done) return xw('xw_line_visible');
      if (!f.resultsVisible) return xw('xw_line_not_published');
      return f.keyApplies && !f.keyOut ? xw('xw_line_key_not_sent') : null;
  }
}

String _span(int minutes) => minutes < 60
    ? xwCount(minutes, 'xw_n_minutes')
    : minutes < 60 * 48
        ? xwCount(minutes ~/ 60, 'xw_n_hours')
        : xwCount(minutes ~/ (60 * 24), 'xw_n_days');

// ─────────────────────────────── the tabs ───────────────────────────────

/// The workspace's four tabs (DESIGN §2): الأسئلة | الطلاب | التصحيح | النتائج.
enum WsTab { questions, students, grading, results }

String wsTabLabel(WsTab t) => xw(switch (t) {
      WsTab.questions => 'xw_tab_questions',
      WsTab.students => 'xw_tab_students',
      WsTab.grading => 'xw_tab_grading',
      WsTab.results => 'xw_tab_results',
    });

/// Draft → الأسئلة, scheduled / live / paper before scanning → الطلاب, grading → التصحيح, results → النتائج.
WsTab examFirstTab(ExamStage s) => switch (s) {
      ExamStage.draft => WsTab.questions,
      ExamStage.scheduled || ExamStage.live || ExamStage.paused || ExamStage.printing || ExamStage.sat => WsTab.students,
      ExamStage.grading => WsTab.grading,
      ExamStage.results || ExamStage.finished => WsTab.results,
    };

/// Too early for [t]: drawn dimmed, still opens, and says when it applies ([examTabHint]).
bool examTabDimmed(WsTab t, ExamStage s) => examTabHint(t, s) != null;

/// What a dimmed tab says; null = the tab applies now.
String? examTabHint(WsTab t, ExamStage s) {
  final before = const {ExamStage.draft, ExamStage.scheduled, ExamStage.live, ExamStage.paused, ExamStage.printing}.contains(s);
  return switch (t) {
    WsTab.questions => null,
    WsTab.students => s == ExamStage.draft ? xw('xw_hint_students_after_send') : null,
    // a paper exam's scans may be graded as soon as they come in
    WsTab.grading => before && s != ExamStage.printing ? xw('xw_hint_grading_after_end') : (s == ExamStage.printing ? xw('xw_hint_grading_after_scan') : null),
    WsTab.results => before || s == ExamStage.sat ? xw('xw_hint_results_after_grading') : null,
  };
}

// ─────────────────────────────── the actions ───────────────────────────────

/// Every action the workspace's now card, header and ⋯ offer. The sheet / page each opens is the owning package's
/// (DESIGN §4); [wsActionLabel] is its words.
enum WsAction {
  addQuestions,
  publish,
  preparePrint,
  preview,
  copyLink,
  print,
  scanPapers,
  reviewAnswers,
  resume,
  publishResults,
  sendKey,
  reopen,
  export,
  duplicate,
  printPaper,
  end,
  archive,
  delete,
}

String wsActionLabel(WsAction a) => xw(switch (a) {
      WsAction.addQuestions => 'xw_act_add_questions',
      WsAction.publish => 'xw_act_publish',
      WsAction.preparePrint => 'xw_act_prepare_print',
      WsAction.preview => 'xw_act_preview',
      WsAction.copyLink => 'xw_act_copy_link',
      WsAction.print => 'xw_act_print',
      WsAction.scanPapers => 'xw_act_scan',
      WsAction.reviewAnswers => 'xw_act_review',
      WsAction.resume => 'xw_act_resume',
      WsAction.publishResults => 'xw_act_publish_results',
      WsAction.sendKey => 'xw_act_send_key',
      WsAction.reopen => 'xw_act_reopen',
      WsAction.export => 'xw_act_export',
      WsAction.duplicate => 'xw_act_duplicate',
      WsAction.printPaper => 'xw_act_print_paper',
      WsAction.end => 'xw_p4_end',
      WsAction.archive => 'xw_act_archive',
      WsAction.delete => 'xw_act_delete',
    });

/// The now card's ONE primary (orange) action; null = none (live: the control bar; finished: secondary only).
WsAction? examPrimary(ExamWsFacts f, {DateTime? now}) {
  switch (examStageOf(f, now: now)) {
    case ExamStage.draft:
      if (f.exam.questionCount == 0) return WsAction.addQuestions;
      return f.paper ? WsAction.preparePrint : WsAction.publish;
    case ExamStage.scheduled:
      return WsAction.preview;
    case ExamStage.live:
      return null;
    case ExamStage.paused:
      return WsAction.resume;
    case ExamStage.printing:
      return f.printed ? WsAction.scanPapers : WsAction.print;
    case ExamStage.sat:
      return WsAction.scanPapers;
    case ExamStage.grading:
      return f.paper && (f.exam.grading?.papers ?? 0) == 0 && f.openAnswers == 0 ? WsAction.scanPapers : WsAction.reviewAnswers;
    case ExamStage.results:
      return f.resultsVisible ? WsAction.sendKey : WsAction.publishResults;
    case ExamStage.finished:
      return null;
  }
}

/// The now card's one secondary action; null = none.
WsAction? examSecondary(ExamWsFacts f, {DateTime? now}) {
  switch (examStageOf(f, now: now)) {
    case ExamStage.results:
      // «أرسل نموذج الإجابة» beside «انشر النتائج» (sending to all publishes too, the card says so)
      return !f.resultsVisible && f.keyApplies ? WsAction.sendKey : null;
    case ExamStage.finished:
      return examCanReopen(f, now: now) ? WsAction.reopen : null;
    default:
      return null;
  }
}

/// «أعد فتح الاختبار» exists only after the end (server: `exam_published` while open), with rounds on.
bool examCanReopen(ExamWsFacts f, {DateTime? now}) =>
    f.exam.canManage && !f.archived && !f.draft && (f.closed || (f.published && f.ended(now: now))) && !_off(kExamRoundsFeatureKey);

/// The header's one state button (DESIGN §2); null = none.
WsAction? examStateButton(ExamStage s) => switch (s) {
      ExamStage.draft => WsAction.preview,
      ExamStage.scheduled => WsAction.copyLink,
      ExamStage.live || ExamStage.paused || ExamStage.grading => null,
      ExamStage.printing || ExamStage.sat => WsAction.print,
      ExamStage.results || ExamStage.finished => WsAction.export,
    };

/// On a phone the state button is an app-bar icon only when it is export or print; otherwise it lives in ⋯.
bool examStateButtonIsIcon(WsAction? a) => a == WsAction.export || a == WsAction.print;

/// The ⋯ menu: نسخ الاختبار · طباعة ورقة الاختبار · نسخ الرابط · معاينة كطالب · إنهاء الاختبار (ورقي: لا شريط تحكم له) ·
/// أرشفة / حذف (حذف: مسودة فقط).
List<WsAction> examMenu(ExamWsFacts f) => [
      if (hubCanDuplicate(f.exam)) WsAction.duplicate,
      if (f.exam.type != AllExamType.file) WsAction.printPaper,
      if (!f.draft) WsAction.copyLink,
      if (f.exam.questionCount > 0) WsAction.preview,
      if (f.paper && f.published) WsAction.end,
      if (f.draft) WsAction.delete else if (!f.archived) WsAction.archive,
    ];

// ─────────────────────────────── the now card's sentence ───────────────────────────────

/// A default one-sentence "where it stands" for the now card; the owning tab package may say more.
String examNowText(ExamWsFacts f, {DateTime? now}) {
  final e = f.exam;
  switch (examStageOf(f, now: now)) {
    case ExamStage.draft:
      if (e.questionCount == 0) return xw('xw_now_draft_empty');
      final miss = f.missingAnswers ?? 0;
      if (miss > 0) return xwCount(miss, 'xw_now_draft_missing');
      return xw(f.paper ? 'xw_now_draft_paper' : 'xw_now_draft_ready');
    case ExamStage.scheduled:
      return xwFill('xw_now_scheduled', {'when': e.startsAt == null ? '' : AppTime.dateTime(e.startsAt!)});
    case ExamStage.live:
      return e.endsAt == null ? xw('xw_now_live_open') : xwFill('xw_now_live', {'when': AppTime.time(e.endsAt!)});
    case ExamStage.paused:
      return xw('xw_now_paused');
    case ExamStage.printing:
      return xw(f.printed ? 'xw_now_printed' : 'xw_now_not_printed');
    case ExamStage.sat:
      return xw('xw_now_sat');
    case ExamStage.grading:
      if (f.openAnswers > 0) return xwCount(f.openAnswers, 'xw_now_grading');
      return xw(f.paper ? 'xw_now_grading_papers' : 'xw_now_grading_none');
    case ExamStage.results:
      return xw(f.resultsVisible ? 'xw_now_results_published' : 'xw_now_results');
    case ExamStage.finished:
      if (!f.paper && f.submitted == 0 && !f.graded) return xw('xw_now_finished_nobody');
      return xw(f.keyOut ? 'xw_now_finished_key' : 'xw_now_finished');
  }
}
