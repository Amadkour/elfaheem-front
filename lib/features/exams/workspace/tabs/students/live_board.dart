// The live board's state (exams redesign P4): ONE board per exam, shared by the control bar (the frame's now slot) and
// the الطلاب tab, so the page asks `GET /exams/{id}/board` once. Pure helpers (filters, the lock note) sit below.
//
//   final b = LiveBoard.hold(examId, live: true);   // ref-counted: the second holder gets the same board
//   ListenableBuilder(listenable: b, builder: …)    // b.board · b.error · b.loading
//   b.reload();  b.release();                       // the last release stops the stream
//
// Live refresh: `job_updated {kind: exam_board, exam_id}` through EventOrPoll (read again when a dropped stream is
// back, its events are not replayed), a slow poll as the fallback; an exam
// that is over is read once. The clock is the server's (`server_time`), counted on a monotonic watch (ServerClock).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/live/event_wait.dart';
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show EngineResult;
import 'package:flutter_education_app/features/exams/exam_taking.dart' show ServerClock;
import 'package:flutter_education_app/features/exams/workspace/ws_api.dart';

/// The event the engine sends to the exam's owner on a start, a hand-in, a lock and an unlock.
const kExamBoardEventKind = 'exam_board';

class LiveBoard extends ChangeNotifier {
  LiveBoard._(this.examId, this.round, this._api);

  static final Map<(int, int?), LiveBoard> _open = {};

  /// The exam's shared board; [live] = students may still be in it (follow the events).
  static LiveBoard hold(int examId, {int? round, bool live = true, ExamWsApi? api}) {
    final b = _open[(examId, round)] ??= LiveBoard._(examId, round, api ?? ExamWsApi());
    b._holders++;
    if (b._holders == 1) scheduleMicrotask(b.reload);
    if (live) b._follow();
    return b;
  }

  final int examId;
  final int? round;
  final ExamWsApi _api;
  int _holders = 0, _seq = 0;
  EventOrPoll? _watch;
  bool _gone = false;

  ExamBoard? board;
  EngineResult? error;
  bool get loading => board == null && error == null;

  DateTime? _serverAt;
  Duration Function()? _since;

  /// The server's clock now (the device's until the first answer).
  DateTime get serverNow => _serverAt == null ? AppTime.now() : _serverAt!.add(_since!());

  void _follow() {
    _watch ??= EventOrPoll(
      poll: reload,
      every: const Duration(seconds: 15),
      fallbackEvery: const Duration(seconds: 60),
      pollOnReconnect: true, // the last event of a burst is not replayed
      match: (e) => e.kind == kExamBoardEventKind && (e.examId ?? int.tryParse(e.id ?? '')) == examId,
    )..start();
  }

  Future<void> reload() async {
    final seq = ++_seq;
    final r = await _api.board(examId, round: round);
    if (_gone || seq != _seq) return;
    if (r.ok) {
      board = ExamBoard.fromJson(r.map);
      error = null;
      _serverAt = board!.serverTime;
      _since = ServerClock.monotonic();
    } else if (board == null) {
      error = r; // a refresh that fails keeps the list already on screen
    }
    notifyListeners();
  }

  void release() {
    if (--_holders > 0) return;
    _gone = true;
    _watch?.dispose();
    _open.remove((examId, round));
    dispose();
  }
}

/// The chips over the list.
enum LiveFilter { all, locked, sitting, done, notStarted }

List<BoardRow> liveRows(ExamBoard b, LiveFilter f) => [
      for (final r in b.ordered)
        if (switch (f) {
          LiveFilter.all => true,
          LiveFilter.locked => r.state == BoardState.locked,
          LiveFilter.sitting => r.state == BoardState.sitting || r.state == BoardState.paused,
          LiveFilter.done => r.handedIn,
          LiveFilter.notStarted => r.state == BoardState.notStarted,
        })
          r,
    ];

/// The attempt is open: extra time may be added.
bool liveOpenAttempt(BoardRow r) =>
    r.attemptId != null && (r.state == BoardState.sitting || r.state == BoardState.paused || r.state == BoardState.locked);

/// Every locked student is locked for leaving the page (the note then says so).
bool liveLockedByLeaving(List<BoardRow> rows) {
  const leave = {'leave', 'leave_timeout', 'left_page', 'tab_hidden', 'blur', 'window_blur'};
  final locked = rows.where((r) => r.state == BoardState.locked);
  return locked.isNotEmpty &&
      locked.every((r) => (r.lockReason ?? '').replaceFirst('policy:', '').split(',').every((k) => leave.contains(k.trim())));
}
