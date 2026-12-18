// The exam workspace's new engine calls (exams redesign P0 — the client side of P1's endpoints, the agreed payloads
// of IMPLEMENTATION_PLAN.md P1). Pure models + the calls, through `engineCall` → `EngineResult` like every engine call.
// Until P1 is deployed, P4 / P8 build on FakeApi with these shapes; the contract test lists the three paths in
// `knownMissing` until P1 regenerates `test/contract/api_paths.json` (then P9 deletes those entries).
//
//   GET  /api/v1/exam/exams/{id}/board?round=current
//        {exam_id, round, rows: [{student_id, name, state: not_started|sitting|paused|submitted|locked|graded,
//         attempt_id, answered, total, last_seen_at, flags_count, lock_reason, extra_minutes, ready: bool|null,
//         key_sent_at}], counts: {...}}                                    → ExamBoard (counts computed from rows when
//                                                                           the server sends none)
//        live: `job_updated {kind: exam_board, exam_id}` (≤ 1 per 3 s per exam), through EventOrPoll
//   POST /api/v1/exam/exams/{id}/remind {who: not_ready|not_started, student_ids?}   → RemindOutcome
//        429 / 409 `remind_too_soon` (1 per 10 min per exam), at most 500 students
//   GET  /api/v1/exam/student/exams/all                                   → StudentExamsAll (items: the SAME shape as
//        `/student/exams`, capped at 200, ordered open now → upcoming → recent)
//
// Tests: test/org/exam_ws_state_test.dart (board parse, counts add up).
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

/// One student on the board (the roster includes who never started).
class BoardRow {
  const BoardRow({
    required this.studentId,
    this.name = '',
    this.state = BoardState.notStarted,
    this.attemptId,
    this.answered = 0,
    this.total = 0,
    this.lastSeenAt,
    this.flagsCount = 0,
    this.lockReason,
    this.extraMinutes = 0,
    this.ready,
    this.keySentAt,
  });

  factory BoardRow.fromJson(Map<String, dynamic> j) => BoardRow(
        studentId: asInt(j['student_id']),
        name: '${j['name'] ?? ''}'.trim(),
        state: boardStateOf('${j['state'] ?? ''}'),
        attemptId: j['attempt_id'] == null ? null : asInt(j['attempt_id']),
        answered: asInt(j['answered']),
        total: asInt(j['total']),
        lastSeenAt: parseEngineUtc(j['last_seen_at']),
        flagsCount: asInt(j['flags_count']),
        lockReason: j['lock_reason'] == null || '${j['lock_reason']}'.isEmpty ? null : '${j['lock_reason']}',
        extraMinutes: asInt(j['extra_minutes']),
        ready: j['ready'] is bool ? j['ready'] as bool : null,
        keySentAt: parseEngineUtc(j['key_sent_at']),
      );

  final int studentId;

  /// Empty under anonymous grading (the server hides names).
  final String name;
  final BoardState state;
  final int? attemptId;
  final int answered, total;
  final DateTime? lastSeenAt;
  final int flagsCount;
  final String? lockReason;
  final int extraMinutes;

  /// The device check: passed / failed / never done (null).
  final bool? ready;
  final DateTime? keySentAt;

  /// Answered out of total, 0 – 1.
  double get progress => total <= 0 ? 0 : (answered / total).clamp(0, 1).toDouble();
  bool get handedIn => state == BoardState.submitted || state == BoardState.graded;
}

/// The board's counts. The four live counts (sitting, handed in, not started, locked) add up to [all] with paused.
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

  /// From [rows] (the source of truth for the filter chips: they always add up).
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
  const ExamBoard({this.examId = 0, this.round = 1, this.rows = const [], this.counts = const BoardCounts(), this.serverCounts = const {}});

  factory ExamBoard.fromJson(Map<String, dynamic> j) {
    final rows = [for (final r in asMapList(j['rows'])) BoardRow.fromJson(r)];
    return ExamBoard(
      examId: asInt(j['exam_id']),
      round: asInt(j['round'], 1),
      rows: rows,
      counts: BoardCounts.of(rows),
      serverCounts: {for (final e in asMap(j['counts']).entries) e.key: asInt(e.value)},
    );
  }

  final int examId, round;
  final List<BoardRow> rows;

  /// Computed from [rows], so the chips always add up.
  final BoardCounts counts;

  /// The server's own `counts` as sent (e.g. invited guests the rows do not show); may be empty.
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
        return r != 0 ? r : a.name.compareTo(b.name);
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

class RemindOutcome {
  const RemindOutcome({this.sent = 0, this.nextAt});
  factory RemindOutcome.fromJson(Map<String, dynamic> j) =>
      RemindOutcome(sent: asInt(j['sent'] ?? j['count']), nextAt: parseEngineUtc(j['next_at']));
  final int sent;

  /// When the next reminder is allowed (1 per 10 min per exam), when the server says.
  final DateTime? nextAt;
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
