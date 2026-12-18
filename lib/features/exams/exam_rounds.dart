// Exam rounds «الدفعات» and periods «الفترات» (D-2800 – D-2812, EXAMROUNDS_PLAN.md): the pure part. Models of the engine's
// round payloads, the reopen question's answer, the result scope (query / body), the period grouping and merge, the
// «in two periods» flag, the pick rule (last / best / all) and the Arabic + English texts of every new error code.
// The screens (the reopen sheet, the stop / open button, the archive) live elsewhere and only draw this.
//
//   POST /api/v1/exam/exams/{id}/close          {submit_open?}                    (body optional)
//   GET  /api/v1/exam/exams/{id}/reopen-preview one call fills the sheet
//   POST /api/v1/exam/exams/{id}/reopen         {mode?, label?, retake?, unfinished?, ends_at?, shuffle?, expected_version?}
//   GET  /api/v1/exam/exams/{id}/rounds         rounds with their periods
//   PUT  /api/v1/exam/exams/{id}/rounds/{no}    {label}
//   POST /api/v1/exam/exams/{id}/rounds/undo
//   POST /api/v1/exam/exams/{id}/pause | resume (Phase B, behind `exam.pause`)
//
// A period is DERIVED (never stored) by the engine; [derivePeriods] repeats its rule so the app can check what it is
// told and place rows without a round trip. Every field is read tolerantly: an older engine answers no round fields at
// all and the exam then simply has one round.
library;

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asDouble, asInt, asMap, asMapList, t;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show engineIso, parseEngineUtc;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart';

/// Kill switches (`../back/services/feature_catalog.py`, E1 / C1 add them): rounds off = reopen is "continue" only, no bar,
/// no archive; pause is Phase B.
const kExamRoundsFeatureKey = 'exam.rounds';
const kExamPauseFeatureKey = 'exam.pause';

/// A period never spans more than this from its first start, and a gap this long between two starts splits it (D-2807).
const kPeriodSpan = Duration(hours: 24);
const kPeriodIdleGap = Duration(hours: 12);

// ───────────────────────────── pause (Phase B) ─────────────────────────────

/// `paused: {at, note, seconds_left}` on an exam row or an attempt; null when it is not paused.
class PauseState {
  const PauseState({this.at, this.note = '', this.secondsLeft});

  factory PauseState.fromJson(Map<String, dynamic> j) => PauseState(
        at: parseEngineUtc(j['at']),
        note: '${j['note'] ?? ''}'.trim(),
        secondsLeft: j['seconds_left'] == null ? null : asInt(j['seconds_left']),
      );

  /// null (or not a map) → not paused.
  static PauseState? maybe(Object? v) => v is Map ? PauseState.fromJson(asMap(v)) : null;

  final DateTime? at;
  final String note;

  /// Time the student still has, frozen (attempt view only).
  final int? secondsLeft;
}

/// The reply of `POST …/pause`: `{pause: {paused, offline_out}}`.
class PauseResult {
  const PauseResult({this.paused = 0, this.offlineOut = 0});

  factory PauseResult.fromJson(Map<String, dynamic> exam) {
    final p = asMap(exam['pause']);
    return PauseResult(paused: asInt(p['paused']), offlineOut: asInt(p['offline_out']));
  }

  /// Attempts paused; students whose phone was offline and may not have heard it.
  final int paused, offlineOut;
}

/// The reply of `POST …/resume`: `{resume: {resumed, ends_at_moved}}`.
class ResumeResult {
  const ResumeResult({this.resumed = 0, this.endsAtMoved = false});

  factory ResumeResult.fromJson(Map<String, dynamic> exam) {
    final r = asMap(exam['resume']);
    return ResumeResult(resumed: asInt(r['resumed']), endsAtMoved: r['ends_at_moved'] == true);
  }

  final int resumed;
  final bool endsAtMoved;
}

// ───────────────────────────── rounds and periods ─────────────────────────────

/// One period of a round (what `GET …/rounds` lists); [id] is `r{round}-{anchor UTC yyyymmddHHMM}`.
class ExamPeriod {
  const ExamPeriod({
    required this.id,
    this.from,
    this.to,
    this.attempts = 0,
    this.students = 0,
    this.submitted = 0,
    this.graded = 0,
    this.average,
    this.passRate,
  });

  factory ExamPeriod.fromJson(Map<String, dynamic> j) => ExamPeriod(
        id: '${j['id'] ?? ''}',
        from: parseEngineUtc(j['from']),
        to: parseEngineUtc(j['to']),
        attempts: asInt(j['attempts']),
        students: asInt(j['students']),
        submitted: asInt(j['submitted']),
        graded: asInt(j['graded']),
        average: j['average'] == null ? null : asDouble(j['average']),
        passRate: j['pass_rate'] == null ? null : asDouble(j['pass_rate']),
      );

  final String id;
  final DateTime? from, to;
  final int attempts, students, submitted, graded;

  /// null while nothing is graded.
  final double? average, passRate;

  /// The round number inside the id (`r2-…` → 2); 0 when the id is not of that shape.
  int get roundNo => periodRoundOf(id);
}

/// `r3-202612140900` → 3; 0 for anything else.
int periodRoundOf(String id) {
  final m = RegExp(r'^r(\d+)-').firstMatch(id);
  return m == null ? 0 : int.parse(m.group(1)!);
}

/// A round: opened by «بدء دفعة جديدة», never merged into another; round 1 exists for every exam.
class ExamRound {
  const ExamRound({
    required this.no,
    this.label = '',
    this.openedAt,
    this.closedAt,
    this.retake = false,
    this.current = false,
    this.attempts = 0,
    this.students = 0,
    this.publishedAt,
    this.keyAll = false,
    this.keyCount = 0,
    this.periods = const [],
  });

  factory ExamRound.fromJson(Map<String, dynamic> j) {
    final key = asMap(j['key']);
    return ExamRound(
      no: asInt(j['no'], 1),
      label: '${j['label'] ?? ''}'.trim(),
      openedAt: parseEngineUtc(j['opened_at']),
      closedAt: parseEngineUtc(j['closed_at']),
      retake: j['retake'] == true,
      current: j['current'] == true,
      attempts: asInt(j['attempts']),
      students: asInt(j['students']),
      publishedAt: parseEngineUtc(j['published_at']),
      keyAll: key['all'] == true,
      keyCount: asInt(key['count']),
      periods: [for (final p in asMapList(j['periods'])) ExamPeriod.fromJson(p)],
    );
  }

  final int no;

  /// The teacher's name for it; empty = the auto name [roundName] gives.
  final String label;
  final DateTime? openedAt, closedAt, publishedAt;
  final bool retake;

  /// The round students sit now (the server flags it; `RoundsInfo.current` says the same).
  final bool current;
  final int attempts, students;

  /// The answer key went to everyone of this round / to [keyCount] students.
  final bool keyAll;
  final int keyCount;
  final List<ExamPeriod> periods;

  bool get published => publishedAt != null;
  bool get keySent => keyAll || keyCount > 0;
  bool get open => closedAt == null;

  /// «الدفعة ٢» or the teacher's name.
  String get name => roundName(no, label);
}

/// «الدفعة ٢» / «Round 2», or the teacher's own [label].
String roundName(int no, [String label = '']) =>
    label.trim().isNotEmpty ? label.trim() : t('الدفعة ${appDigits('$no')}', 'Round ${appDigits('$no')}');

/// `GET …/rounds`: the rounds, which one is current, and the students who sat in more than one.
class RoundsInfo {
  const RoundsInfo({this.current = 1, this.rounds = const [], this.repeatCount = 0, this.repeatStudentIds = const []});

  factory RoundsInfo.fromJson(Map<String, dynamic> j) {
    final repeats = asMap(j['repeats']);
    final rounds = [for (final r in asMapList(j['rounds'])) ExamRound.fromJson(r)]..sort((a, b) => a.no.compareTo(b.no));
    return RoundsInfo(
      current: asInt(j['current'], 1),
      rounds: rounds,
      repeatCount: asInt(repeats['count']),
      repeatStudentIds: [
        for (final v in (repeats['student_ids'] is List ? repeats['student_ids'] as List : const [])) asInt(v),
      ],
    );
  }

  final int current;
  final List<ExamRound> rounds;

  /// Students with attempts in more than one round (the ids are capped at 200 by the server).
  final int repeatCount;
  final List<int> repeatStudentIds;

  /// More than one round: the results page shows its bar and the archive.
  bool get multi => current > 1 || rounds.length > 1;

  ExamRound? round(int no) {
    for (final r in rounds) {
      if (r.no == no) return r;
    }
    return null;
  }

  ExamRound? get currentRound => round(current);

  /// Rounds before the current one, newest first (the archive's sections).
  List<ExamRound> get archived => [for (final r in rounds.reversed) if (r.no != current) r];

  /// Students of the archive: every round but the current one.
  int get archivedStudents => archived.fold(0, (a, r) => a + r.students);

  /// Every period of every round, oldest first.
  List<ExamPeriod> get allPeriods => [for (final r in rounds) ...r.periods];

  /// The period with [id], or null.
  ExamPeriod? period(String id) {
    for (final p in allPeriods) {
      if (p.id == id) return p;
    }
    return null;
  }
}

// ───────────────────────────── the reopen question ─────────────────────────────

/// `GET …/reopen-preview` → the sheet «هل تعزل الطلاب السابقين؟».
class ReopenPreview {
  const ReopenPreview({
    this.status = '',
    this.ended = false,
    this.paused = false,
    this.currentRound = 1,
    this.roundLabel = '',
    this.openedAt,
    this.attempts = 0,
    this.students = 0,
    this.inProgress = 0,
    this.locked = 0,
    this.published = false,
    this.keyReleased = false,
    this.unpublishedGraded = 0,
    this.canContinue = true,
    this.continueBlock,
    this.suggest = 'continue',
    this.suggestReason = '',
    this.needsEnd = false,
    this.offlineOut = 0,
    this.closedAt,
    this.lastStartedAt,
    this.roundsOn = true,
  });

  factory ReopenPreview.fromJson(Map<String, dynamic> j) {
    final r = asMap(j['round']);
    final un = asMap(r['unfinished']);
    final block = j['continue_block'];
    return ReopenPreview(
      status: '${j['status'] ?? ''}',
      ended: j['ended'] == true,
      paused: j['paused'] == true,
      currentRound: asInt(j['current_round'], 1),
      roundLabel: '${r['label'] ?? ''}'.trim(),
      openedAt: parseEngineUtc(r['opened_at']),
      attempts: asInt(r['attempts']),
      students: asInt(r['students']),
      inProgress: asInt(un['in_progress']),
      locked: asInt(un['locked']),
      published: r['published'] == true,
      keyReleased: r['key_released'] == true,
      unpublishedGraded: asInt(r['unpublished_graded']),
      canContinue: j['can_continue'] != false,
      continueBlock: block == null || '$block'.isEmpty ? null : '$block',
      suggest: '${j['suggest']}' == 'new_round' ? 'new_round' : 'continue',
      suggestReason: '${j['suggest_reason'] ?? ''}'.trim(),
      needsEnd: j['needs_end'] == true,
      offlineOut: asInt(j['offline_out']),
      closedAt: parseEngineUtc(j['closed_at']),
      lastStartedAt: parseEngineUtc(r['last_started_at']),
      roundsOn: j['rounds_on'] != false,
    );
  }

  final String status;

  /// The window's end has passed (a new end time is then required).
  final bool ended, paused;
  final int currentRound;
  final String roundLabel;
  final DateTime? openedAt;

  /// The current round: attempts, distinct students, and the ones still writing / locked.
  final int attempts, students, inProgress, locked;
  final bool published, keyReleased;
  final int unpublishedGraded;

  /// «لا، أكمِل معهم» is possible; when not, [continueBlock] is `key_released`.
  final bool canContinue;
  final String? continueBlock;

  /// `continue` | `new_round`: only the «مقترح» badge, never a pre-selected card.
  final String suggest;
  final String suggestReason;
  final bool needsEnd;
  final int offlineOut;

  /// When the exam was closed, and when the round's last student started.
  final DateTime? closedAt, lastStartedAt;

  /// `exam.rounds` is on: false = only «لا، أكمِل معهم» (no isolation card).
  final bool roundsOn;

  /// The server's `suggest_reason` code in words (the «مقترح» badge's second line).
  String get suggestReasonText => switch (suggestReason) {
        'no_attempts' => t('لم يبدأ أحد الاختبار بعد', 'Nobody has started the exam yet'),
        'key_released' => t('أُرسل نموذج الإجابة لهذه الدفعة', 'The answer key was sent for this round'),
        'results_published' => t('نُشرت نتائج هذه الدفعة', 'This round''s results were published'),
        'window_ended' => t('انتهت مدة الاختبار', 'The exam window has ended'),
        'idle' => t('مضى وقت طويل على آخر طالب', 'A long time has passed since the last student'),
        'recent' => t('بدأ آخر طالب قبل وقت قصير', 'The last student started a short while ago'),
        _ => '',
      };

  /// Students still writing or locked: shown (and the «submit» choice offered) only when > 0.
  int get unfinished => inProgress + locked;

  /// «أدّى الاختبار ٣٢ طالبًا حتى الآن».
  String get studentsLine => countText(
        students,
        ar1: 'أدّى الاختبار طالب واحد حتى الآن',
        ar2: 'أدّى الاختبار طالبان حتى الآن',
        arFew: 'أدّى الاختبار {n} طلاب حتى الآن',
        arMany: 'أدّى الاختبار {n} طالبًا حتى الآن',
        en1: '1 student has sat the exam so far',
        en: '{n} students have sat the exam so far',
        ar0: 'لم يؤدِّ الاختبار أحد بعد',
        en0: 'Nobody has sat the exam yet',
      );

  /// The round's key or results went out: the new round's students may have seen the answers (the safety card).
  bool get leakRisk => keyReleased || published;
}

/// What the teacher picked on the reopen sheet, as the body of `POST …/reopen`.
/// Continue sends `{mode: continue}` (plus the new end when asked); the engine reads an empty body the same way.
class ReopenChoice {
  const ReopenChoice.continued({this.endsAt, this.expectedVersion})
      : newRound = false,
        label = '',
        retake = false,
        submitUnfinished = false,
        shuffle = false;

  const ReopenChoice.newRound({
    this.label = '',
    this.retake = false,
    this.submitUnfinished = false,
    this.endsAt,
    this.shuffle = false,
    this.expectedVersion,
  }) : newRound = true;

  /// «نعم، اعزلهم وابدأ دفعة جديدة».
  final bool newRound;

  /// Empty = the server names it («الدفعة ٢»).
  final String label;

  /// «يُسمح له بإعادته في هذه الدفعة» (never for invited guests).
  final bool retake;

  /// «تُسلَّم إجاباتهم الآن»; false (default) = they finish their time inside their own round.
  final bool submitUnfinished;

  /// The new end (UTC); required when the window is over (422 `ends_at_required`).
  final DateTime? endsAt;

  /// «خلط ترتيب الأسئلة والخيارات» (the safety card).
  final bool shuffle;
  final int? expectedVersion;

  Map<String, dynamic> get body => {
        'mode': newRound ? 'new_round' : 'continue',
        if (newRound && label.trim().isNotEmpty) 'label': label.trim(),
        if (newRound) 'retake': retake,
        if (newRound) 'unfinished': submitUnfinished ? 'submit' : 'keep',
        'ends_at': ?engineIso(endsAt),
        if (newRound) 'shuffle': shuffle,
        'expected_version': ?expectedVersion,
      };
}

/// The reply of `POST …/rounds/undo`: the exam plus `undo: {current_round, status}`.
class UndoResult {
  const UndoResult({this.currentRound = 1, this.status = ''});

  factory UndoResult.fromJson(Map<String, dynamic> exam) {
    final u = asMap(exam['undo']);
    return UndoResult(currentRound: asInt(u['current_round'], 1), status: '${u['status'] ?? ''}');
  }

  final int currentRound;
  final String status;
}

/// A per-round publish / unpublish reply: the exam plus `round` and `round_published_at` (null after an unpublish).
class RoundPublishResult {
  const RoundPublishResult({this.round, this.publishedAt});

  factory RoundPublishResult.fromJson(Map<String, dynamic> j) =>
      RoundPublishResult(round: j['round'] == null ? null : asInt(j['round']), publishedAt: parseEngineUtc(j['round_published_at']));

  final int? round;
  final DateTime? publishedAt;
  bool get published => publishedAt != null;
}

/// The reply of `POST …/reopen`: `{reopen: {mode, round, resumed, reopened, submitted, notified}}`.
class ReopenResult {
  const ReopenResult({this.newRound = false, this.round = 1, this.resumed = 0, this.reopened = 0, this.submitted = 0, this.notified = 0});

  factory ReopenResult.fromJson(Map<String, dynamic> exam) {
    final r = asMap(exam['reopen']);
    return ReopenResult(
      newRound: '${r['mode']}' == 'new_round',
      round: asInt(r['round'], 1),
      resumed: asInt(r['resumed']),
      reopened: asInt(r['reopened']),
      submitted: asInt(r['submitted']),
      notified: asInt(r['notified']),
    );
  }

  final bool newRound;
  final int round, resumed, reopened, submitted, notified;
}

// ───────────────────────────── the scope of a results view ─────────────────────────────

/// How a student with more than one attempt in the selection is drawn: the last (default, the Data Lab rule), the best
/// score, or every attempt.
enum ResultPick { last, best, all }

/// Which attempts a results view, export or Data Lab run covers: the current round (default, nothing sent), every round,
/// named rounds, or a selection of periods (which wins over the rounds).
class ResultScope {
  const ResultScope({this.all = false, this.rounds = const {}, this.periods = const {}, this.pick = ResultPick.last});

  /// The current round: no parameter at all, so an old server answers the whole exam as it always did.
  static const current = ResultScope();
  static const everything = ResultScope(all: true);

  factory ResultScope.round(int no) => ResultScope(rounds: {no});
  factory ResultScope.periodIds(Iterable<String> ids, {ResultPick pick = ResultPick.last}) => ResultScope(periods: {...ids}, pick: pick);

  final bool all;
  final Set<int> rounds;
  final Set<String> periods;
  final ResultPick pick;

  bool get isCurrent => !all && rounds.isEmpty && periods.isEmpty;
  bool get byPeriods => periods.isNotEmpty;

  /// `round=` value: `all`, `3` / `1,3`, or null for the current round.
  String? get roundParam {
    if (all) return 'all';
    if (rounds.isEmpty) return null;
    return (rounds.toList()..sort()).join(',');
  }

  /// `periods=` value, ids sorted for a stable URL; null without a selection.
  String? get periodsParam => periods.isEmpty ? null : (periods.toList()..sort()).join(',');

  /// Query parameters for the GET endpoints. A period selection overrides the round, so only it is sent; `pick` is NEVER
  /// a query parameter (it is drawn client-side, see [pickAttempts]).
  Map<String, dynamic> get query {
    final p = periodsParam;
    if (p != null) return {'periods': p};
    return {'round': ?roundParam};
  }

  /// The `scope` body of Data Lab preview / apply, the only place `pick` travels.
  Map<String, dynamic> get dataLabBody {
    final r = roundParam;
    return {
      'scope': {
        if (byPeriods)
          'periods': (periods.toList()..sort())
        else if (r != null)
          'round': all ? 'all' : (rounds.length == 1 ? rounds.first : (rounds.toList()..sort())),
        'pick': pick.name,
      },
    };
  }

  /// `round: n` of publish / unpublish / key send / withdraw: one round only (null = the current, nothing sent).
  static Map<String, dynamic> roundBody(int? no) => {'round': ?no};

  ResultScope withPick(ResultPick p) => ResultScope(all: all, rounds: rounds, periods: periods, pick: p);

  @override
  bool operator ==(Object other) =>
      other is ResultScope &&
      other.all == all &&
      other.pick == pick &&
      other.rounds.length == rounds.length &&
      other.rounds.containsAll(rounds) &&
      other.periods.length == periods.length &&
      other.periods.containsAll(periods);

  @override
  int get hashCode => Object.hash(all, pick, Object.hashAllUnordered(rounds), Object.hashAllUnordered(periods));
}

// ───────────────────────────── periods: grouping, selection, labels ─────────────────────────────

/// One attempt as the grouping and the pick rule need it (`round_no` / `period_id` come from the engine's attempt rows).
class RoundAttempt {
  const RoundAttempt({
    required this.id,
    required this.startedAt,
    this.studentId,
    this.roundNo = 1,
    this.periodId = '',
    this.score,
    this.attemptNo = 1,
  });

  factory RoundAttempt.fromJson(Map<String, dynamic> j) => RoundAttempt(
        id: asInt(j['id'] ?? j['attempt_id']),
        startedAt: parseEngineUtc(j['started_at']) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        studentId: j['student_id'] == null || asInt(j['student_id']) == 0 ? null : asInt(j['student_id']),
        roundNo: asInt(j['round_no'], 1),
        periodId: '${j['period_id'] ?? ''}',
        score: j['score'] == null ? null : asDouble(j['score']),
        attemptNo: asInt(j['attempt_no'], 1),
      );

  final int id;
  final DateTime startedAt;

  /// null for a guest: never counted as a repeat.
  final int? studentId;
  final int roundNo;
  final String periodId;
  final double? score;
  final int attemptNo;
}

/// A period found by [derivePeriods].
class DerivedPeriod {
  const DerivedPeriod({required this.id, required this.roundNo, required this.from, required this.to, required this.attemptIds});

  final String id;
  final int roundNo;

  /// First and last START inside it (UTC).
  final DateTime from, to;
  final List<int> attemptIds;
}

/// `r{round}-{yyyyMMddHHmm}` of the anchor (UTC): the engine's period id.
String periodIdFor(int roundNo, DateTime anchor) {
  final u = anchor.toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  return 'r$roundNo-${u.year.toString().padLeft(4, '0')}${two(u.month)}${two(u.day)}${two(u.hour)}${two(u.minute)}';
}

/// The engine's rule (D-2807), per round: attempts by start time; a period starts at the first attempt; the next attempt
/// opens a NEW period when it starts ≥ 24 h after the period's first start OR ≥ 12 h after the previous start. Never
/// crosses a round. Oldest first.
List<DerivedPeriod> derivePeriods(Iterable<RoundAttempt> attempts) {
  final byRound = <int, List<RoundAttempt>>{};
  for (final a in attempts) {
    (byRound[a.roundNo] ??= []).add(a);
  }
  final out = <DerivedPeriod>[];
  for (final no in (byRound.keys.toList()..sort())) {
    final rows = byRound[no]!..sort((a, b) => a.startedAt != b.startedAt ? a.startedAt.compareTo(b.startedAt) : a.id.compareTo(b.id));
    DateTime? anchor, prev;
    var ids = <int>[];
    for (final a in rows) {
      final s = a.startedAt.toUtc();
      if (anchor != null && prev != null && (s.difference(anchor) >= kPeriodSpan || s.difference(prev) >= kPeriodIdleGap)) {
        out.add(DerivedPeriod(id: periodIdFor(no, anchor), roundNo: no, from: anchor, to: prev, attemptIds: ids));
        anchor = null;
      }
      if (anchor == null) {
        anchor = s;
        ids = [];
      }
      ids.add(a.id);
      prev = s;
    }
    if (anchor != null && prev != null) {
      out.add(DerivedPeriod(id: periodIdFor(no, anchor), roundNo: no, from: anchor, to: prev, attemptIds: ids));
    }
  }
  return out;
}

/// The ticked periods of the archive (D-2808): a SELECTION, never a write. Two or more = a merge.
class PeriodSelection {
  const PeriodSelection([this.ids = const {}]);

  /// Decodes what [encode] stored in the preferences; anything else = empty.
  factory PeriodSelection.decode(String? s) => PeriodSelection({
        for (final p in (s ?? '').split(','))
          if (periodRoundOf(p.trim()) > 0) p.trim(),
      });

  final Set<String> ids;

  bool get isEmpty => ids.isEmpty;
  bool get isMerge => ids.length >= 2;
  bool contains(String id) => ids.contains(id);

  PeriodSelection toggle(String id) => PeriodSelection(ids.contains(id) ? ({...ids}..remove(id)) : {...ids, id});

  /// Drops ids the server no longer lists (a late offline row re-cut a period), silently.
  PeriodSelection prune(Iterable<String> existing) {
    final have = existing.toSet();
    return PeriodSelection({for (final i in ids) if (have.contains(i)) i});
  }

  /// Every period of one round ticked / unticked in one tap.
  PeriodSelection withRound(Iterable<ExamPeriod> periods, bool on) {
    final mine = {for (final p in periods) p.id};
    return PeriodSelection(on ? {...ids, ...mine} : {for (final i in ids) if (!mine.contains(i)) i});
  }

  /// The rounds the selection touches: the question analysis is offered only when this is exactly one.
  Set<int> get rounds => {for (final i in ids) periodRoundOf(i)}..remove(0);

  String encode() => (ids.toList()..sort()).join(',');

  /// The selection as a scope (with [pick] for the students who sat in two of the periods).
  ResultScope scope({ResultPick pick = ResultPick.last}) => isEmpty ? ResultScope.current : ResultScope.periodIds(ids, pick: pick);

  /// Sums over the selected periods (the bottom bar, the file name).
  PeriodTotals totals(Iterable<ExamPeriod> all) {
    var attempts = 0, students = 0;
    for (final p in all) {
      if (!ids.contains(p.id)) continue;
      attempts += p.attempts;
      students += p.students;
    }
    return PeriodTotals(count: ids.length, attempts: attempts, students: students);
  }
}

/// `students` is the sum of the periods' own counts: a student in two periods is counted in both (see [duplicateStudents]).
class PeriodTotals {
  const PeriodTotals({this.count = 0, this.attempts = 0, this.students = 0});

  final int count, attempts, students;
}

/// Students who have an attempt in two or more DIFFERENT periods of [rows] (the tag «في فترتين» and the warning
/// «ظهر ٣ طلاب في أكثر من فترة»). Guests (no student id) and rows without a period are ignored.
Set<int> duplicateStudents(Iterable<RoundAttempt> rows) {
  final seen = <int, String>{};
  final dup = <int>{};
  for (final r in rows) {
    final s = r.studentId;
    if (s == null || r.periodId.isEmpty) continue;
    final first = seen[s];
    if (first == null) {
      seen[s] = r.periodId;
    } else if (first != r.periodId) {
      dup.add(s);
    }
  }
  return dup;
}

/// The rows to draw under [pick]: `all` keeps every row; `last` the latest start per student (ties: the higher attempt no.,
/// then id); `best` the highest score (a missing score is lowest; ties: the later one). Rows without a student id (guests)
/// are always kept. The order of the input is kept.
List<RoundAttempt> pickAttempts(List<RoundAttempt> rows, ResultPick pick) {
  if (pick == ResultPick.all) return List.of(rows);
  final chosen = <int, RoundAttempt>{};
  bool later(RoundAttempt a, RoundAttempt b) {
    final c = a.startedAt.compareTo(b.startedAt);
    if (c != 0) return c > 0;
    return a.attemptNo != b.attemptNo ? a.attemptNo > b.attemptNo : a.id > b.id;
  }

  for (final r in rows) {
    final s = r.studentId;
    if (s == null) continue;
    final cur = chosen[s];
    if (cur == null) {
      chosen[s] = r;
    } else if (pick == ResultPick.last) {
      if (later(r, cur)) chosen[s] = r;
    } else {
      final rs = r.score ?? double.negativeInfinity, cs = cur.score ?? double.negativeInfinity;
      if (rs > cs || (rs == cs && later(r, cur))) chosen[s] = r;
    }
  }
  return [for (final r in rows) if (r.studentId == null || identical(chosen[r.studentId], r)) r];
}

/// «الأحد ١٤ ديسمبر · ٩:٠٠ – ١١:٤٠ · ٣٢ طالبًا» (AppTime: the platform / organization zone and 12 h / 24 h). Across
/// midnight the end carries its own date.
String periodLabel(ExamPeriod p, {bool withStudents = true}) {
  final from = p.from;
  final to = p.to;
  final students = withStudents ? ' · ${periodStudentsText(p.students)}' : '';
  if (from == null) return withStudents ? periodStudentsText(p.students) : '';
  final day = AppTime.date(from, pattern: 'EEEE d MMMM');
  if (to == null || to.isAtSameMomentAs(from)) return '$day · ${AppTime.time(from)}$students';
  final sameDay = AppTime.date(from) == AppTime.date(to);
  final end = sameDay ? AppTime.time(to) : '${AppTime.date(to, pattern: 'd MMM')} ${AppTime.time(to)}';
  return '$day · ${AppTime.time(from)} – $end$students';
}

/// «٣٢ طالبًا».
String periodStudentsText(int n) => countText(
      n,
      ar1: 'طالب واحد',
      ar2: 'طالبان',
      arFew: '{n} طلاب',
      arMany: '{n} طالبًا',
      en1: '1 student',
      en: '{n} students',
      ar0: 'لا طلاب',
      en0: 'No students',
    );

/// «الدفعة ٣ · من … إلى …» for a file's meta line.
String roundSpanLine(ExamRound r) {
  final from = r.openedAt ?? (r.periods.isEmpty ? null : r.periods.first.from);
  final to = r.closedAt ?? (r.periods.isEmpty ? null : r.periods.last.to);
  final name = r.name;
  if (from == null) return name;
  if (to == null) return t('$name · من ${AppTime.dateTime(from)}', '$name · from ${AppTime.dateTime(from)}');
  return t('$name · من ${AppTime.dateTime(from)} إلى ${AppTime.dateTime(to)}', '$name · ${AppTime.dateTime(from)} to ${AppTime.dateTime(to)}');
}

// ───────────────────────────── error texts ─────────────────────────────

/// Bilingual text of every code the rounds routes and the start / save routes add; null for any other code.
String? roundCodeText(String? code) => switch (code) {
      'sat_before' => t('أدّيت هذا الاختبار في دفعة سابقة', 'You sat this exam in an earlier round'),
      'key_seen' => t('اطّلعت على نموذج الإجابة في دفعة سابقة', 'You saw the answer key in an earlier round'),
      'exam_paused' => t('أوقف المعلم الاختبار مؤقتًا — يعود تلقائيًا عند استئنافه', 'The teacher paused the exam — it returns automatically when resumed'),
      'exam_not_paused' => t('الاختبار غير متوقف مؤقتًا', 'The exam is not paused'),
      'exam_not_running' => t('الاختبار ليس قيد الأداء الآن', 'The exam is not running now'),
      'key_released' => t('أُرسل نموذج الإجابة لهذه الدفعة. ابدأ دفعة جديدة أو اسحب النموذج.', 'The answer key was sent for this round. Start a new round or withdraw the key.'),
      'ends_at_required' => t('انتهت مدة الاختبار — حدّد وقت الانتهاء الجديد', 'The exam window is over — set the new end time'),
      'round_conflict' => t('بدأت دفعة جديدة للتو — حدّث الصفحة', 'A new round was just started — refresh the page'),
      'round_has_attempts' => t('بدأ طلاب أداء هذه الدفعة، فلا يمكن التراجع عن عزل من سبقهم', 'Students already started this round, so the isolation cannot be undone'),
      'round_not_found' => t('هذه الدفعة غير موجودة', 'This round was not found'),
      'round_running' => t('الدفعة ما زالت مفتوحة للطلاب', 'The round is still open to students'),
      'stale_version' || 'version_conflict' => t('تغيّر الاختبار منذ فتحت الصفحة — حدّثها وحاول مجددًا', 'The exam changed since you opened the page — refresh and try again'),
      'no_round' => t('لا توجد دفعة جديدة للتراجع عنها', 'There is no new round to undo'),
      'exam_published' => t('الاختبار مفتوح للطلاب الآن — أوقفه أولًا', 'The exam is open to students — stop it first'),
      'bad_mode' || 'bad_unfinished' || 'bad_round' => t('الخيار المرسل غير صالح — حدّث التطبيق وحاول مجددًا', 'That option is not valid — update the app and try again'),
      'bad_ends_at' => t('وقت الانتهاء يجب أن يكون في المستقبل', 'The end time must be in the future'),
      _ => null,
    };

// ───────────────────────────── the API ─────────────────────────────

/// The calls of the stop / open button, the reopen sheet and the archive (`/api/v1/exam/exams/{id}/…`). Phase A: close,
/// reopen, rounds. Pause / resume are Phase B behind `exam.pause`.
class ExamRoundsApi {
  ExamRoundsApi([ApiClient? api]) : _api = api ?? ApiClient();
  final ApiClient _api;
  static const base = ExamEngineApi.base;

  /// Stop the exam (close). [submitOpen] also hands in the answers of everyone still writing; the body is omitted when
  /// false so an older engine sees the request it always saw.
  Future<EngineResult> close(int id, {bool submitOpen = false}) =>
      engineCall(() => _api.post('$base/exams/$id/close', body: submitOpen ? {'submit_open': true} : null));

  Future<EngineResult> reopenPreview(int id) => engineCall(() => _api.get('$base/exams/$id/reopen-preview'));

  Future<EngineResult> reopen(int id, ReopenChoice choice) => engineCall(() => _api.post('$base/exams/$id/reopen', body: choice.body));

  Future<EngineResult> rounds(int id) => engineCall(() => _api.get('$base/exams/$id/rounds'));

  Future<EngineResult> renameRound(int id, int no, String label) =>
      engineCall(() => _api.put('$base/exams/$id/rounds/$no', body: {'label': label.trim()}));

  /// «تراجع عن العزل»: only while the new round has no attempt (409 `round_has_attempts` after).
  Future<EngineResult> undoRound(int id) => engineCall(() => _api.post('$base/exams/$id/rounds/undo'));

  // Phase B
  Future<EngineResult> pause(int id, {String? note, bool extendEnd = true}) => engineCall(() => _api.post('$base/exams/$id/pause',
      body: {if (note != null && note.trim().isNotEmpty) 'note': note.trim(), 'extend_end': extendEnd}));

  Future<EngineResult> resume(int id) => engineCall(() => _api.post('$base/exams/$id/resume'));
}
