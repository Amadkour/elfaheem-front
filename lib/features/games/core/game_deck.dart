// lib/features/games/core/game_deck.dart — which question of a draw is played next (Hubs U2, ../back docs/hubs/api_games.md
// §3, §4, §6). Pure: no widget, no clock.
//
//   GameDeck   the questions of one round as the template sees them ([items], its index = the trace's `i` on the device),
//              behind them the ladder (one step harder after 3 right in a row, one easier after 2 wrong, only with what
//              the server sent), which questions were shown, and the ones the learner hid.
//
// A round without a ladder plays the draw as it is. With one, [items] has `ladder.count` places; a place that was shown
// never changes, the others are filled again whenever the step changes. What the server needs at the end is [picked]
// (the positions served, in order), [sent] (the trace counted in that order), [shownIds] and [wholeMax].
library;

import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter_education_app/features/hubs/games_hub.dart' show GameLadder, GameLadderStep;

import 'game_items.dart';

/// Fewer graded questions than this are never left by a hidden one, and at most a fifth of the round leaves it.
const int kDeckMinGraded = 5;

class GameDeck {
  GameDeck(this.drawn, {GameLadder? ladder}) : ladder = _clean(ladder, drawn.length) {
    final l = this.ladder;
    if (l == null) {
      _pos = [for (var i = 0; i < drawn.length; i++) i];
      items = drawn;
      return;
    }
    _step = math.max(0, l.steps.indexWhere((s) => s.level == l.centre));
    final n = math.min(l.count > 0 ? l.count : drawn.length, drawn.length);
    _pos = List.filled(n, -1);
    _slots = List.filled(n, drawn.first);
    items = UnmodifiableListView(_slots);
    _fill();
    version = 0;
  }

  /// Every item the server sent, in its order.
  final List<GameItem> drawn;

  /// Null = the items are played in order.
  final GameLadder? ladder;

  /// The round's questions, as the template counts them.
  late final List<GameItem> items;
  List<GameItem> _slots = const [];
  late final List<int> _pos;

  /// Grows whenever a question that was not shown yet changed (a game that plans ahead plans again).
  int version = 0;

  final List<int> _served = [];
  final Set<int> _settled = {};
  final Map<int, int> _tried = {}, _points = {};
  final List<int> _hidden = [];
  int _step = 0, _right = 0, _wrong = 0;
  bool _again = false;

  /// The question on screen (-1 = none yet).
  int current = -1;

  /// The level of the questions that come next; null without a ladder.
  String? get level => ladder?.steps[_step].level;

  /// The steps of a ladder that can be played: known positions, each once. Null when nothing is left.
  static GameLadder? _clean(GameLadder? l, int n) {
    if (l == null || n == 0) return null;
    final seen = <int>{};
    final steps = [
      for (final s in l.steps) GameLadderStep(level: s.level, positions: [for (final p in s.positions) if (p >= 0 && p < n && seen.add(p)) p]),
    ];
    if (seen.isEmpty) return null;
    return GameLadder(centre: l.centre, count: l.count, upAfter: math.max(1, l.upAfter), downAfter: math.max(1, l.downAfter), steps: steps);
  }

  bool isHidden(int i) => i >= 0 && i < items.length && items[i].id > 0 && _hidden.contains(items[i].id);
  bool answered(int i) => (_tried[i] ?? 0) > 0;
  bool wasShown(int i) => _served.contains(i);

  /// The questions not shown yet and not hidden, as they stand now.
  List<GameItem> get upcoming => [for (var i = 0; i < items.length; i++) if (!wasShown(i) && !isHidden(i)) items[i]];

  // ---- what happens ----

  /// The question after [after] that is not hidden and that [where] takes; it is on screen from now on. -1 = the end.
  int next(int after, {bool Function(GameItem item)? where}) {
    close();
    for (var i = after + 1; i < items.length; i++) {
      if (isHidden(i) || (where != null && !where(items[i]))) continue;
      show(i);
      return i;
    }
    return -1;
  }

  /// Question [i] is on screen; [again] = only a repeat of one already answered (nothing more is reported for it).
  void show(int i, {bool again = false}) {
    if (i < 0 || i >= items.length) return;
    if (current != i) close();
    current = i;
    _again = again;
    if (!wasShown(i)) _served.add(i);
  }

  /// The question on screen is over: one that got no (full) answer counts as missed for the ladder.
  void close() {
    if (current >= 0) _settle(current);
  }

  /// A first try of question [i] counted; [points] = what the question has scored so far.
  void answer(int i, int points) {
    if (!wasShown(i)) show(i);
    final n = _tried[i] = (_tried[i] ?? 0) + 1;
    _points[i] = points;
    final it = items[i];
    if (it.type == ItemType.program) return; // three runs: settled when the next one comes
    if (!it.type.perUnit || n >= it.max) _settle(i);
  }

  /// Hides every item of [ids]. True = the question on screen is one of them and has no answer (or is only a repeat):
  /// leave it.
  bool hide(Iterable<int> ids) {
    for (final id in ids) {
      if (!_hidden.contains(id)) _hidden.add(id);
    }
    version++;
    _fill();
    return isHidden(current) && (_again || !answered(current));
  }

  // ---- the ladder ----

  void _settle(int i) {
    if (ladder == null || !_settled.add(i)) return;
    if (isHidden(i) && !answered(i)) return;
    final it = items[i], points = _points[i] ?? 0;
    final full = points >= it.max || (it.type == ItemType.program && points > 0);
    if (full) {
      _wrong = 0;
      if (++_right >= ladder!.upAfter) _move(1);
    } else if (points * 2 < it.max) {
      _right = 0;
      if (++_wrong >= ladder!.downAfter) _move(-1);
    } else {
      // a board half done is neither right nor wrong
      _right = _wrong = 0;
    }
  }

  void _move(int by) {
    _right = _wrong = 0;
    final to = _step + by;
    if (to < 0 || to >= ladder!.steps.length || _left(to).isEmpty) return;
    _step = to;
    _fill();
  }

  Set<int> get _used => {for (final i in _served) _pos[i]};

  List<int> _left(int step) {
    final used = _used;
    return [for (final p in ladder!.steps[step].positions) if (!used.contains(p) && !_hidden.contains(drawn[p].id)) p];
  }

  /// Fills the places not shown yet: this step first, then the nearest one (the easier of two) that has some left.
  void _fill() {
    final l = ladder;
    if (l == null) return;
    final order = [for (var k = 0; k < l.steps.length; k++) k]
      ..sort((a, b) {
        final d = (a - _step).abs() - (b - _step).abs();
        return d != 0 ? d : a - b;
      });
    final queue = [for (final k in order) ..._left(k)];
    // nothing else is left: a hidden one keeps its place and is passed over
    final used = _used;
    for (var p = 0; p < drawn.length; p++) {
      if (!used.contains(p) && !queue.contains(p)) queue.add(p);
    }
    var q = 0;
    for (var i = 0; i < _pos.length; i++) {
      if (wasShown(i)) continue;
      final p = queue[q++];
      if (_pos[i] == p) continue;
      _pos[i] = p;
      _slots[i] = drawn[p].at(i);
      version++;
    }
  }

  // ---- the end ----

  /// The positions served, in the order they were; null without a ladder or before the first question.
  List<int>? get picked => ladder == null || _served.isEmpty ? null : [for (final i in _served) _pos[i]];

  /// Every item that was on screen, answered or not.
  List<int> get shownIds => [for (final i in _served) if (items[i].id > 0) items[i].id];

  /// [trace] as the server reads it: with a ladder `i` counts in [picked].
  List<Map<String, dynamic>> sent(List<Map<String, dynamic>> trace) => ladder == null
      ? [for (final e in trace) {...e}]
      : [for (final e in trace) {...e, 'i': e['i'] is int && (e['i'] as int) >= 0 ? _served.indexOf(e['i'] as int) : e['i']}];

  /// The positions the server grades (api_games.md §4): what was served, filled up to `count` from the centre step.
  List<int> get graded {
    final l = ladder;
    if (l == null) return _pos;
    final out = [...?picked];
    final centre = [for (final s in l.steps) if (s.level == l.centre) ...s.positions];
    for (final p in [...centre, for (var i = 0; i < drawn.length; i++) i]) {
      if (out.length >= l.count) break;
      if (!out.contains(p)) out.add(p);
    }
    return out;
  }

  /// The points of the whole graded list: what the play sends.
  int get wholeMax => graded.fold(0, (a, p) => a + drawn[p].max);

  /// The item ids that leave the total: hidden in this round and not answered, first hidden first, within the server's
  /// limits (api_reports.md §1.1). The server's own `excluded_ids` win once they came.
  List<int> get leftOut {
    if (_hidden.isEmpty) return const [];
    final list = graded, asked = list.length;
    final room = math.min(math.max(1, asked ~/ 5), asked - kDeckMinGraded);
    if (room <= 0) return const [];
    final done = {for (final i in _tried.keys) drawn[_pos[i]].id};
    final ids = {for (final p in list) drawn[p].id};
    return [for (final id in _hidden) if (ids.contains(id) && !done.contains(id)) id].take(room).toList();
  }

  /// The total to show: [wholeMax] without what was left out.
  int get max {
    final out = leftOut;
    return out.isEmpty ? wholeMax : graded.fold(0, (a, p) => a + (out.contains(drawn[p].id) ? 0 : drawn[p].max));
  }

  /// How many questions the round has for the learner ("4 of 9"): the hidden ones without an answer are gone.
  int get length {
    var n = 0;
    for (var i = 0; i < items.length; i++) {
      if (!isHidden(i) || answered(i)) n++;
    }
    return n;
  }
}
