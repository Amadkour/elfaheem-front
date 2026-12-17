// lib/features/org/govorg/timetable/go_tt_controller.dart — the grid's state (plan §4.4): optimistic ops, undo / redo,
// revision. The client never decides: a refusal puts the card back and keeps the server's text; a stale revision
// reloads the board and keeps the open lens.
library;

import 'package:flutter/foundation.dart';

import '../../../../core/api_client.dart';
import '../../org_v3.dart' show orgErrorText;
import 'go_tt_api.dart';
import 'go_tt_models.dart';

enum GoTtLens { group, room, instructor }

/// `/ops` answers the findings of the CHANGED blocks only: drop the old findings that name a changed block, keep the
/// rest, add the new ones (never overwrite the whole list with the partial answer).
List<GoTtFinding> goTtMergeFindings(List<GoTtFinding> old, List<String> changed, List<GoTtFinding> fresh) {
  final ch = changed.toSet();
  return [for (final f in old) if (!f.keys.any(ch.contains)) f, ...fresh];
}

class GoTtController extends ChangeNotifier {
  GoTtController(this.api, this.versionId);

  final GoTtApi api;
  final int versionId;

  GoTtBoard? board;
  GoTtLens lens = GoTtLens.group;

  /// The open lens' subject (a group label, a room id or an instructor id as text); survives a reload.
  String? lensValue;
  bool loading = false;
  bool busy = false;

  /// The last refusal, in the user's language (null = none). `staleReloaded` = the board was reloaded after `version_changed`.
  String? notice;
  bool noticeIsError = false;
  bool staleReloaded = false;

  int get revision => board?.revision ?? 0;

  void setLens(GoTtLens l, [String? value]) {
    lens = l;
    lensValue = value;
    notifyListeners();
  }

  void clearNotice() {
    notice = null;
    staleReloaded = false;
    notifyListeners();
  }

  Future<void> load() async {
    loading = true;
    notifyListeners();
    try {
      board = await api.board(versionId);
    } on Object catch (e) {
      _fail(e);
    }
    loading = false;
    notifyListeners();
  }

  /// A live event from another editor: reload silently (no timer; the page wires this to `EventOrPoll`).
  Future<void> onRemoteChange() async {
    if (busy) return;
    try {
      board = await api.board(versionId);
      notifyListeners();
    } on Object catch (_) {}
  }

  Future<GoTtLegalMap?> legalFor(GoTtPlace p) async {
    try {
      return await api.legal(versionId, key: p.key);
    } on Object catch (e) {
      _fail(e);
      notifyListeners();
      return null;
    }
  }

  // ── ops ───────────────────────────────────────────────────────────────

  Future<bool> move(GoTtPlace p, String day, int periodId, {int? roomId, String? parity}) => _write([
        {'op': 'move', 'key': p.key, 'day': day, 'period_id': periodId, 'room_id': ?roomId, 'parity': ?parity}
      ], (b) => _replace(b, p.key, (x) => x.copyWith(day: day, periodIds: _span(b, periodId, p.periodIds.length), roomId: roomId ?? x.roomId, parity: parity ?? x.parity)));

  Future<bool> swap(GoTtPlace a, GoTtPlace b) => _write([
        {'op': 'swap', 'a': a.key, 'b': b.key}
      ], (bd) {
        final pa = a, pb = b;
        var r = _replace(bd, pa.key, (x) => x.copyWith(day: pb.day, periodIds: pb.periodIds, roomId: pb.roomId));
        r = _replace(r, pb.key, (x) => x.copyWith(day: pa.day, periodIds: pa.periodIds, roomId: pa.roomId));
        return r;
      });

  Future<bool> setRoom(GoTtPlace p, int roomId, {String? roomName}) => _write([
        {'op': 'set_room', 'key': p.key, 'room_id': roomId}
      ], (b) => _replace(b, p.key, (x) => x.copyWith(roomId: roomId, room: roomName)));

  /// Not optimistic: the tray and the unplaced count come back from the server (a reload).
  Future<bool> unplace(GoTtPlace p) => _write([
        {'op': 'unplace', 'key': p.key}
      ], null);

  Future<bool> lock(GoTtPlace p, bool locked) => _write([
        {'op': locked ? 'lock' : 'unlock', 'key': p.key}
      ], (b) => _replace(b, p.key, (x) => x.copyWith(locked: locked)));

  Future<bool> place(int activityId, String day, int periodId, {int? roomId}) => _write([
        {'op': 'place', 'activity_id': activityId, 'day': day, 'period_id': periodId, 'room_id': ?roomId}
      ], null);

  /// Apply a server-built fix (a list of ops).
  Future<bool> applyFix(GoTtFix f) => _write(f.ops, null, label: f.label);

  Future<bool> undo() => _step(true);
  Future<bool> redo() => _step(false);

  /// [n] consecutive periods starting at [first] (a multi-period meeting keeps its length).
  List<int> _span(GoTtBoard b, int first, int n) {
    final ids = [for (final q in b.periods) q.id];
    final i = ids.indexOf(first);
    if (n <= 1 || i < 0) return [first];
    return ids.sublist(i, (i + n) > ids.length ? ids.length : i + n);
  }

  GoTtBoard _replace(GoTtBoard b, String key, GoTtPlace Function(GoTtPlace) f) => b.copyWith(places: [for (final x in b.places) x.key == key ? f(x) : x]);

  /// One write: [optimistic] paints at once; on success the answer's revision and findings replace the local ones (and a
  /// board without an optimistic mirror reloads); on a refusal the board returns to the snapshot and the notice is set.
  Future<bool> _write(List<Map<String, dynamic>> ops, GoTtBoard Function(GoTtBoard)? optimistic, {String? label}) async {
    final b = board;
    if (b == null || busy) return false;
    busy = true;
    notice = null;
    staleReloaded = false;
    if (optimistic != null) board = optimistic(b);
    notifyListeners();
    try {
      final r = await api.ops(versionId, ops, b.revision, label: label);
      if (optimistic != null) {
        board = board!.copyWith(revision: r.revision, findings: goTtMergeFindings(board!.findings, r.changed, r.findings), canUndo: true, canRedo: false);
        busy = false;
        notifyListeners();
        _noteSkipped(r);
        return true;
      }
      board = await api.board(versionId);
      busy = false;
      notifyListeners();
      return true;
    } on Object catch (e) {
      board = b;
      await _refused(e);
      busy = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> _step(bool undo) async {
    final b = board;
    if (b == null || busy) return false;
    busy = true;
    notice = null;
    notifyListeners();
    try {
      final r = undo ? await api.undo(versionId, b.revision) : await api.redo(versionId, b.revision);
      board = await api.board(versionId);
      if (r.canUndo != null && board != null) board = board!.copyWith(canUndo: r.canUndo, canRedo: r.canRedo);
      busy = false;
      notifyListeners();
      return true;
    } on Object catch (e) {
      await _refused(e);
      busy = false;
      notifyListeners();
      return false;
    }
  }

  void _noteSkipped(GoTtOpsResult r) {
    if (r.skipped.isEmpty) return;
    notice = r.skipped.map(govTtSkippedText).where((s) => s.isNotEmpty).join(' · ');
    noticeIsError = true;
    notifyListeners();
  }

  Future<void> _refused(Object e) async {
    final ex = ApiException.from(e);
    _fail(e);
    if (ex.code == 'version_changed') {
      staleReloaded = true;
      try {
        board = await api.board(versionId);     // reload, the lens is kept (it lives on the controller)
      } on Object catch (_) {}
    }
  }

  void _fail(Object e) {
    notice = orgErrorText(ApiException.from(e));
    noticeIsError = true;
  }
}
