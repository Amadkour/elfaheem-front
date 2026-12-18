// The server's refusals, known before the tap (exams redesign P0, DESIGN.md §3b). Pure. Each rule the exam engine
// enforces becomes a [Guard]: the screens draw the action disabled with its reason (and the fix, as a link) instead
// of waiting for the 409. The server stays the judge: a refusal that still comes back goes through
// `Guard.fromCode(code)` (same words) or `examCodeText`.
//
//   rule (exam_engine)                                     guard                         code / fix
//   key send while the exam runs (409 exam_not_over)       canSendKey                    exam_not_over · waitForEnd
//   key send to all with marks open (409 review_pending)   canSendKey → gradedOnly true  (allowed, body graded_only)
//   key send to all also publishes the results             keySendPublishes              (the now card says it)
//   key out: reopen-continue, retry, extra time, unlock,   canReopenContinue,            key_released · withdrawKey
//     settings that reopen the window, unpublish           canUnlockRetry, canExtend,
//                                                          canEditTiming, canUnpublish
//   earlier round send while the current runs             canSendRoundKey               round_running · confirmLeak
//     (409 round_running)                                                                (allowed, needsConfirm)
//   pause a paper exam (409 paper_exam)                    canPause, canExtend           paper_exam
//   timing while paused (409 exam_paused, D-2802)          canExtend, canEditTiming,     exam_paused · resume
//                                                          canEditStart
//   start time once open (409 exam_started)                canEditStart                  exam_started
//   publish with marks open (409 review_pending)           canPublish(gradedOnly:)       review_pending · publishGradedOnly
//   reopen only when closed (409 exam_published)           canReopen*                    exam_published · endExam
//   delete only a draft                                    canDelete                     not_draft · archive
//
// Use: `final g = ExamWsGuards(facts); if (!g.canPause.allowed) … g.canPause.reason`. Tests:
// test/org/exam_ws_guards_test.dart (one case per row above).
library;

import 'package:flutter_education_app/config/app_config.dart';

import 'package:flutter_education_app/features/exams/exam_rounds.dart' show ReopenPreview, kExamPauseFeatureKey, kExamRoundsFeatureKey;
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

bool _off(String key) => AppConfig.disableList.contains(key);

/// What a disabled action offers as its way out (drawn as a link beside the reason).
enum WsFix { withdrawKey, resume, endExam, publishGradedOnly, waitForEnd, gradeFirst, archive, confirmLeak }

String wsFixLabel(WsFix f) => xw(switch (f) {
      WsFix.withdrawKey => 'xw_fix_withdraw_key',
      WsFix.resume => 'xw_fix_resume',
      WsFix.endExam => 'xw_fix_end_exam',
      WsFix.publishGradedOnly => 'xw_fix_publish_graded',
      WsFix.waitForEnd => 'xw_fix_wait_end',
      WsFix.gradeFirst => 'xw_fix_grade_first',
      WsFix.archive => 'xw_fix_archive',
      WsFix.confirmLeak => 'xw_fix_confirm_leak',
    });

/// May the action run now, and if not, why (in words) and what to do.
class Guard {
  const Guard.ok({this.gradedOnly = false})
      : allowed = true,
        needsConfirm = false,
        code = null,
        reasonKey = null,
        fix = null;

  const Guard.no(String this.code, String this.reasonKey, {this.fix})
      : allowed = false,
        needsConfirm = false,
        gradedOnly = false;

  /// Allowed after the person confirms the consequence (the body then carries the server's confirm flag).
  const Guard.confirm(String this.code, String this.reasonKey, {this.fix = WsFix.confirmLeak})
      : allowed = true,
        needsConfirm = true,
        gradedOnly = false;

  /// The server's refusal [code] as a guard (a refusal that still came back); null = a code with no guard row.
  static Guard? fromCode(String? code) => switch (code) {
        'key_released' => const Guard.no('key_released', 'xw_why_key_released', fix: WsFix.withdrawKey),
        'exam_not_over' => const Guard.no('exam_not_over', 'xw_why_not_over', fix: WsFix.waitForEnd),
        'review_pending' || 'review_items_open' => Guard.no(code!, 'xw_why_review_pending', fix: WsFix.publishGradedOnly),
        'round_running' => const Guard.confirm('round_running', 'xw_why_round_running'),
        'paper_exam' => const Guard.no('paper_exam', 'xw_why_paper'),
        'exam_paused' => const Guard.no('exam_paused', 'xw_why_paused', fix: WsFix.resume),
        'exam_started' => const Guard.no('exam_started', 'xw_why_started'),
        'exam_published' => const Guard.no('exam_published', 'xw_why_still_open', fix: WsFix.endExam),
        'exam_not_running' => const Guard.no('exam_not_running', 'xw_why_not_running'),
        'exam_closed' => const Guard.no('exam_closed', 'xw_why_closed'),
        _ => null,
      };

  final bool allowed;
  final bool needsConfirm;

  /// Allowed, but only for the graded ones: the body carries `graded_only: true` (key send / publish with marks open).
  final bool gradedOnly;

  /// The server's code this guard stands for (`key_released`, …); null when allowed.
  final String? code;

  /// The `ws_strings` key of the reason; null when allowed.
  final String? reasonKey;
  final WsFix? fix;

  /// The reason in the open language ('' when allowed).
  String get reason => reasonKey == null ? '' : xw(reasonKey!);
  String get reasonAr => reasonKey == null ? '' : xwIn(reasonKey!, 'ar');
  String get reasonEn => reasonKey == null ? '' : xwIn(reasonKey!, 'en');

  @override
  String toString() => allowed ? (needsConfirm ? 'Guard.confirm($code)' : 'Guard.ok(gradedOnly: $gradedOnly)') : 'Guard.no($code)';
}

/// Every guard of one exam (computed from [ExamWsFacts]; [now] for tests).
class ExamWsGuards {
  ExamWsGuards(this.f, {this.now}) : stage = examStageOf(f, now: now);

  final ExamWsFacts f;
  final DateTime? now;
  final ExamStage stage;

  static const _keyOut = Guard.no('key_released', 'xw_why_key_released', fix: WsFix.withdrawKey);
  static const _paper = Guard.no('paper_exam', 'xw_why_paper');
  static const _paused = Guard.no('exam_paused', 'xw_why_paused', fix: WsFix.resume);

  bool get _over => f.closed || f.archived || (f.published && f.ended(now: now) && !f.paused);

  // ── the model answer and the results ──

  /// «أرسل نموذج الإجابة» (to all, or [toOne] student). Never before the end; with marks open a send to all goes to
  /// the graded only (`graded_only`, «ويصل إلى الباقين فور تصحيحهم»).
  Guard canSendKey({bool toOne = false}) {
    if (_off(kExamKeySendFeatureKey)) return const Guard.no('feature_disabled', 'xw_why_feature_off');
    if (f.draft) return const Guard.no('exam_draft', 'xw_why_draft');
    if (!_over || (f.sitting ?? 0) > 0) return const Guard.no('exam_not_over', 'xw_why_not_over', fix: WsFix.waitForEnd);
    if (!f.graded) return const Guard.no('nothing_graded', 'xw_why_nothing_graded', fix: WsFix.gradeFirst);
    if (!toOne && f.openAnswers > 0) return const Guard.ok(gradedOnly: true);
    return const Guard.ok();
  }

  /// A send to all also publishes the results (server `published_by_send`): the publish button then goes away.
  bool get keySendPublishes => !f.resultsVisible;

  /// «أرسل نموذج الإجابة» inside an EARLIER round while the current one still runs: allowed after «قد يصل النموذج
  /// إلى الدفعة الحالية» (`confirm_leak: true`).
  Guard canSendRoundKey({required int round}) {
    final base = canSendKey();
    if (round >= f.round) return base;
    if (f.published && !f.ended(now: now)) return const Guard.confirm('round_running', 'xw_why_round_running');
    return const Guard.ok();
  }

  /// «انشر النتائج». With marks open only [gradedOnly] («انشر المصحَّحين الآن») passes.
  Guard canPublish({bool gradedOnly = false}) {
    if (f.draft) return const Guard.no('exam_draft', 'xw_why_draft');
    if (f.resultsVisible) return const Guard.no('already_published', 'xw_why_already_published');
    if (!f.graded) return const Guard.no('nothing_graded', 'xw_why_nothing_graded', fix: WsFix.gradeFirst);
    if (f.openAnswers > 0 && !gradedOnly) return const Guard.no('review_pending', 'xw_why_review_pending', fix: WsFix.publishGradedOnly);
    return Guard.ok(gradedOnly: gradedOnly);
  }

  /// «إلغاء النشر»: only what is published, never while the key is out.
  Guard canUnpublish() {
    if (!f.resultsVisible) return const Guard.no('not_published', 'xw_why_not_published');
    if (f.keyOut) return _keyOut;
    return const Guard.ok();
  }

  // ── reopening ──

  /// «أعد فتح الاختبار» at all: only once the exam is over (`exam_published` while open).
  Guard canReopen() {
    if (_off(kExamRoundsFeatureKey)) return const Guard.no('feature_disabled', 'xw_why_feature_off');
    if (f.draft || f.archived) return const Guard.no('exam_draft', 'xw_why_draft');
    if (!_over) return const Guard.no('exam_published', 'xw_why_still_open', fix: WsFix.endExam);
    return const Guard.ok();
  }

  /// «أكمل الدفعة نفسها», from `GET …/reopen-preview`: refused with `continue_block: key_released`.
  Guard canReopenContinue(ReopenPreview p) {
    final base = canReopen();
    if (!base.allowed) return base;
    if (p.status == 'published' && !p.ended) return const Guard.no('exam_published', 'xw_why_still_open', fix: WsFix.endExam);
    if (p.continueBlock == 'key_released' || p.keyReleased) return _keyOut;
    if (!p.canContinue) return Guard.no(p.continueBlock ?? 'cannot_continue', 'xw_why_cannot_continue');
    return const Guard.ok();
  }

  /// «ابدأ دفعة جديدة»: rounds on, the exam over.
  Guard canReopenNewRound(ReopenPreview p) {
    final base = canReopen();
    if (!base.allowed) return base;
    if (!p.roundsOn) return const Guard.no('feature_disabled', 'xw_why_feature_off');
    if (p.status == 'published' && !p.ended) return const Guard.no('exam_published', 'xw_why_still_open', fix: WsFix.endExam);
    return const Guard.ok();
  }

  // ── while it runs ──

  /// «إيقاف مؤقت»: an online exam that is running (not paper, not already paused).
  Guard canPause() {
    if (_off(kExamPauseFeatureKey)) return const Guard.no('feature_disabled', 'xw_why_feature_off');
    if (f.paper) return _paper;
    if (f.paused) return const Guard.no('exam_paused', 'xw_why_already_paused');
    if (!f.running(now: now)) return const Guard.no('exam_not_running', 'xw_why_not_running');
    return const Guard.ok();
  }

  /// «استئناف للجميع».
  Guard canResume() => f.paused ? const Guard.ok() : const Guard.no('exam_not_paused', 'xw_why_not_paused');

  /// «إنهاء الاختبار»: a published exam (paused too).
  Guard canEnd() => f.published && (f.paused || !f.ended(now: now) || f.paper)
      ? const Guard.ok()
      : const Guard.no('exam_not_running', 'xw_why_not_running');

  /// «مدّ الوقت» for everyone: not paper, not while paused («بعد الاستئناف»), not while the key is out.
  Guard canExtend() {
    if (f.paper) return _paper;
    if (f.paused) return _paused;
    if (f.keyOut) return _keyOut;
    if (!f.published) return const Guard.no('exam_not_running', 'xw_why_not_running');
    return const Guard.ok();
  }

  /// One student: «اسمح بالعودة» (unlock), «محاولة أخرى» (retry), extra time. Never while the key is out.
  Guard canUnlockRetry() {
    if (f.draft) return const Guard.no('exam_draft', 'xw_why_draft');
    if (f.keyOut) return _keyOut;
    return const Guard.ok();
  }

  // ── settings ──

  /// The start time («غيّر الموعد», «افتحه الآن»): only before the exam opens, never while paused.
  Guard canEditStart() {
    if (f.closed || f.archived) return const Guard.no('exam_closed', 'xw_why_closed');
    if (f.paused) return _paused;
    if (f.published && f.started(now: now)) return const Guard.no('exam_started', 'xw_why_started');
    return const Guard.ok();
  }

  /// The end, the duration, extra time for all (the time section of T14): not while paused, not once the key is out,
  /// and a closed exam keeps its results fields only.
  Guard canEditTiming() {
    if (f.closed || f.archived) return const Guard.no('exam_closed', 'xw_why_closed');
    if (f.paused) return _paused;
    if (f.keyOut) return _keyOut;
    return const Guard.ok();
  }

  /// «حذف»: drafts only; any other exam is archived.
  Guard canDelete() => f.draft ? const Guard.ok() : const Guard.no('not_draft', 'xw_why_not_draft', fix: WsFix.archive);
}
