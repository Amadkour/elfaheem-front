// The exam workspace's new engine calls (exams redesign P0 — the client side of P1's endpoints). Pure models + the
// calls, through `engineCall` → `EngineResult` like every engine call. The shapes follow P1's REAL payloads, recorded
// in test/fixtures/payloads/exam_board.json and student_exams_all.json (back `exam_engine/services/exam_board.py`).
//
//   GET  /api/v1/exam/exams/{id}/board?round=current
//        {exam_id, round, current_round, status, server_time, anonymous, device_check_required, total_questions,
//         counts: {not_started, sitting, paused, submitted, locked, graded, total, ready, not_ready, unchecked},
//         items: [{key, student_id, name, guest, source, state: not_started|sitting|paused|submitted|locked|graded,
//                  attempt_state, attempt_id, attempt_no, attempts, answered, total, started_at, submitted_at,
//                  deadline_at, last_seen_at, flags_count, lock_reason, extra_minutes, score, max_score,
//                  ready: bool|null, ready_missing: [..], checked_at, key_sent_at}]}            → ExamBoard
//        live: `job_updated {kind: exam_board, exam_id}` (≤ 1 per 3 s per exam), through EventOrPoll
//   POST /api/v1/exam/exams/{id}/remind {who: not_ready|not_started, student_ids?}  → {who, sent, capped}
//        409 `exam_not_open` (a sent exam that has not ended only), 422 `bad_who` / `bad_student_ids` (≤ 500)
//   GET  /api/v1/exam/student/exams/all → {items: [...]}: the SAME item shape as `/student/exams`, capped at 200,
//        ordered open now → upcoming → recent                                           → StudentExamsAll
//
// Tests: test/org/exam_ws_state_test.dart (the fixture parses, counts add up).
library;

import 'package:flutter_education_app/core/api_client.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMap, asMapList;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show parseEngineUtc;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show EngineResult, engineCall;

/// A board row's state.
enum BoardState { notStarted, sitting, paused, submitted, locked, graded }

BoardState boardStateOf(String s) => switch (s) {
      'sitting' || 'in_progress' => BoardState.sitting,
      'paused' => BoardState.paused,
      'submitted' || 'auto_submitted' => BoardState.submitted,
      'locked' => BoardState.locked,
      'graded' => BoardState.graded,
      _ => BoardState.notStarted,
    };

double? _num(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');

/// One student on the board (the roster includes who never started, and invited guests).
class BoardRow {
  const BoardRow({
    required this.studentId,
    this.no = 0,
    this.key = '',
    this.name = '',
    this.guest = false,
    this.source = '',
    this.state = BoardState.notStarted,
    this.attemptState,
    this.attemptId,
    this.attemptNo = 0,
    this.attempts = 0,
    this.answered = 0,
    this.total = 0,
    this.startedAt,
    this.submittedAt,
    this.deadlineAt,
    this.lastSeenAt,
    this.flagsCount = 0,
    this.lockReason,
    this.extraMinutes = 0,
    this.score,
    this.maxScore,
    this.ready,
    this.readyMissing = const [],
    this.checkedAt,
    this.keySentAt,
  });

  /// [no] = the row's place in the server's list, from 1.
  factory BoardRow.fromJson(Map<String, dynamic> j, {int no = 0}) => BoardRow(
        studentId: asInt(j['student_id']),
        no: no,
        key: '${j['key'] ?? '#$no'}',
        name: '${j['name'] ?? ''}'.trim(),
        guest: j['guest'] == true,
        source: '${j['source'] ?? ''}',
        state: boardStateOf('${j['state'] ?? ''}'),
        attemptState: j['attempt_state']?.toString(),
        attemptId: j['attempt_id'] == null ? null : asInt(j['attempt_id']),
        attemptNo: asInt(j['attempt_no']),
        attempts: asInt(j['attempts']),
        answered: asInt(j['answered']),
        total: asInt(j['total']),
        startedAt: parseEngineUtc(j['started_at']),
        submittedAt: parseEngineUtc(j['submitted_at']),
        deadlineAt: parseEngineUtc(j['deadline_at']),
        lastSeenAt: parseEngineUtc(j['last_seen_at']),
        flagsCount: asInt(j['flags_count']),
        lockReason: j['lock_reason'] == null || '${j['lock_reason']}'.isEmpty ? null : '${j['lock_reason']}',
        extraMinutes: asInt(j['extra_minutes']),
        score: _num(j['score']),
        maxScore: _num(j['max_score']),
        ready: j['ready'] is bool ? j['ready'] as bool : null,
        readyMissing: [for (final x in (j['ready_missing'] is List ? j['ready_missing'] as List : const [])) '$x'],
        checkedAt: parseEngineUtc(j['checked_at']),
        keySentAt: parseEngineUtc(j['key_sent_at']),
      );

  /// 0 while names are hidden (and for a guest): never an identity, use [key].
  final int studentId;

  /// The place in the server's list: what a row without a name is called by.
  final int no;

  /// The row's stable, opaque key: the same before and after the student starts.
  final String key;

  /// Empty under anonymous grading (the server hides names).
  final String name;
  final bool guest;

  /// Where the student comes from: course · audience · invite.
  final String source;
  final BoardState state;

  /// The engine's own attempt state (in_progress, submitted, …); null before a start.
  final String? attemptState;
  final int? attemptId;
  final int attemptNo, attempts;
  final int answered, total;
  final DateTime? startedAt, submittedAt, deadlineAt, lastSeenAt;
  final int flagsCount;
  final String? lockReason;
  final int extraMinutes;
  final double? score, maxScore;

  /// The device check: passed / failed / never done (null); what was missing on a failed one.
  final bool? ready;
  final List<String> readyMissing;
  final DateTime? checkedAt;
  final DateTime? keySentAt;

  /// Answered out of total, 0 – 1.
  double get progress => total <= 0 ? 0 : (answered / total).clamp(0, 1).toDouble();
  bool get handedIn => state == BoardState.submitted || state == BoardState.graded;
}

/// The board's counts, from the rows so the filter chips always add up: sitting + paused + handed in + not started +
/// locked = [all], and ready + not ready + not checked = [all].
class BoardCounts {
  const BoardCounts({
    this.all = 0,
    this.sitting = 0,
    this.paused = 0,
    this.handedIn = 0,
    this.notStarted = 0,
    this.locked = 0,
    this.graded = 0,
    this.ready = 0,
    this.notReady = 0,
    this.notChecked = 0,
    this.flagged = 0,
  });

  factory BoardCounts.of(List<BoardRow> rows) {
    int n(bool Function(BoardRow r) test) => rows.where(test).length;
    return BoardCounts(
      all: rows.length,
      sitting: n((r) => r.state == BoardState.sitting),
      paused: n((r) => r.state == BoardState.paused),
      handedIn: n((r) => r.handedIn),
      notStarted: n((r) => r.state == BoardState.notStarted),
      locked: n((r) => r.state == BoardState.locked),
      graded: n((r) => r.state == BoardState.graded),
      ready: n((r) => r.ready == true),
      notReady: n((r) => r.ready == false),
      notChecked: n((r) => r.ready == null),
      flagged: n((r) => r.flagsCount > 0),
    );
  }

  final int all, sitting, paused, handedIn, notStarted, locked, graded;

  /// The device check (T04): passed · failed · not done yet.
  final int ready, notReady, notChecked;
  final int flagged;
}

class ExamBoard {
  const ExamBoard({
    this.examId = 0,
    this.round = 1,
    this.currentRound = 1,
    this.status = '',
    this.serverTime,
    this.anonymous = false,
    this.deviceCheckRequired = false,
    this.totalQuestions = 0,
    this.satEarlier = 0,
    this.rows = const [],
    this.counts = const BoardCounts(),
    this.serverCounts = const {},
  });

  factory ExamBoard.fromJson(Map<String, dynamic> j) {
    final rows = [for (final (i, r) in asMapList(j['items'] ?? j['rows']).indexed) BoardRow.fromJson(r, no: i + 1)];
    return ExamBoard(
      examId: asInt(j['exam_id']),
      round: asInt(j['round'], 1),
      currentRound: asInt(j['current_round'] ?? j['round'], 1),
      status: '${j['status'] ?? ''}',
      serverTime: parseEngineUtc(j['server_time']),
      anonymous: j['anonymous'] == true,
      deviceCheckRequired: j['device_check_required'] == true,
      totalQuestions: asInt(j['total_questions']),
      satEarlier: asInt(j['sat_earlier']),
      rows: rows,
      counts: BoardCounts.of(rows),
      serverCounts: {for (final e in asMap(j['counts']).entries) e.key: asInt(e.value)},
    );
  }

  final int examId, round, currentRound;

  /// The exam's status (draft · published · closed · archived).
  final String status;

  /// The server's clock when it answered (`ServerClock` offsets).
  final DateTime? serverTime;

  /// Anonymous grading: names are empty.
  final bool anonymous;

  /// The exam asks for the device check (T04's readiness counts apply).
  final bool deviceCheckRequired;
  final int totalQuestions;

  /// A later round: who sat an earlier one and may not start again (no row, in no count).
  final int satEarlier;
  final List<BoardRow> rows;

  /// Computed from [rows], so the chips always add up.
  final BoardCounts counts;

  /// The server's own `counts` as sent (`total`, `unchecked`, …).
  final Map<String, int> serverCounts;

  /// The live board's order: locked first (they wait for a decision), then sitting, paused, handed in, not started;
  /// by name inside each.
  List<BoardRow> get ordered {
    int rank(BoardRow r) => switch (r.state) {
          BoardState.locked => 0,
          BoardState.sitting => 1,
          BoardState.paused => 2,
          BoardState.submitted || BoardState.graded => 3,
          BoardState.notStarted => 4,
        };
    return [...rows]..sort((a, b) {
        final r = rank(a).compareTo(rank(b));
        if (r != 0) return r;
        final n = a.name.compareTo(b.name);
        return n != 0 ? n : a.no.compareTo(b.no);
      });
  }
}

/// Who «ذكّرهم» reaches.
enum RemindWho { notReady, notStarted }

/// `POST …/remind`'s body.
Map<String, dynamic> remindBody(RemindWho who, {List<int>? studentIds}) => {
      'who': who == RemindWho.notReady ? 'not_ready' : 'not_started',
      if (studentIds != null && studentIds.isNotEmpty) 'student_ids': studentIds.take(500).toList(),
    };

/// `{who, sent, capped}`; [capped] = more than 500 matched, the first 500 were reminded.
class RemindOutcome {
  const RemindOutcome({this.sent = 0, this.capped = false});
  factory RemindOutcome.fromJson(Map<String, dynamic> j) => RemindOutcome(sent: asInt(j['sent']), capped: j['capped'] == true);
  final int sent;
  final bool capped;
}

/// `GET /student/exams/all`: every exam the student may sit, across courses (items as `/student/exams`).
class StudentExamsAll {
  const StudentExamsAll({this.items = const []});
  factory StudentExamsAll.fromJson(Map<String, dynamic> j) => StudentExamsAll(items: asMapList(j['items'] ?? j['exams']));
  final List<Map<String, dynamic>> items;
}

class ExamWsApi {
  ExamWsApi([ApiClient? api]) : _api = api ?? ApiClient();
  final ApiClient _api;
  static const base = '/api/v1/exam';

  /// [round] null = the current one.
  Future<EngineResult> board(int examId, {int? round}) =>
      engineCall(() => _api.get('$base/exams/$examId/board', queryParams: {'round': round == null ? 'current' : '$round'}));

  Future<EngineResult> remind(int examId, RemindWho who, {List<int>? studentIds}) =>
      engineCall(() => _api.post('$base/exams/$examId/remind', body: remindBody(who, studentIds: studentIds)));

  Future<EngineResult> studentExamsAll() => engineCall(() => _api.get('$base/student/exams/all'));
}
