// lib/features/games/templates/memory_match/memory_match_game.dart — the rules of Memory Match (hubs E3). No widget.
//
// One `pair` item is one board: each pair gives two cards, one of each back (the two sides of a pair have two backs, so a
// turn is always one of each and never a wasted one). The boards are played from the small to the large.
//
//   - the cards are dealt, shown for a moment, then turned down;
//   - two that belong together stay up; two that do not turn back after a time to read them;
//   - grading is fair to luck. The grader counts the FIRST try of each pair, and in a memory game a first look at an
//     unknown card is not a mistake. So a miss is reported only when the player KNEW: the card chosen and the right one
//     had both been turned up before. Then the truth is shown. Everything else is looking, and costs nothing;
//   - the hint turns every card up again for a moment, once a board. It shows where, not what belongs to what.
//
// Calm (sacred text): the cards fade in and turn slowly, nothing hops and nothing bursts (the view reads [quiet]).
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_education_app/features/games/bases/stage_kit.dart' show stageText;
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/templates/quick_kit/quick_rules.dart';

class MemoCard {
  MemoCard(this.pair, this.text, {required this.first, this.image});

  /// The pair it belongs to, and which side of it ([first] = `a`).
  final int pair;
  final bool first;
  final String text;
  final String? image;

  /// Wanted up; turned up by the player before; found.
  bool up = false, seen = false, found = false;

  /// 0 = its back, 1 = its face.
  double face = 0;

  /// Seconds before it moves (a wave across the board).
  double wait = 0;

  /// 0..1: dealt. A hop and a shake run from 0 to 1 and rest at 1.
  double dealt = 0, hop = 1, shake = 1;
}

enum MemoPhase { deal, peek, play, match, miss, clear, explain, outro }

enum MemoCue { deal, peek, flip, side, match, miss, knew, down, clear, outro }

/// The seconds every card stays up at the start of a board of [pairs].
double memoPeek(int pairs) => 1.1 + 0.45 * pairs;

class MemoryMatchGame {
  MemoryMatchGame({required this.session, required this.lang, this.onCue}) {
    boards = [for (var i = 0; i < session.items.length; i++) if (playable(session.items[i])) i];
    // the small boards first; boards of one size keep the draw's order
    final order = {for (final (n, i) in boards.indexed) i: n};
    boards.sort((a, b) {
      final d = _pairs(session.items[a]).length - _pairs(session.items[b]).length;
      return d != 0 ? d : order[a]! - order[b]!;
    });
    session.onLeave = leave;
    if (boards.isEmpty) phase = MemoPhase.outro;
  }

  static List _pairs(GameItem i) => i.body['pairs'] is List ? i.body['pairs'] as List : const [];

  static bool playable(GameItem i) => i.type == ItemType.pair && _pairs(i).length >= 2 && _pairs(i).every((p) => p is Map && p['a'] != null && p['b'] != null);

  final GameSession session;
  final String lang;
  void Function(MemoCue cue)? onCue;

  /// The items, in the order they are played.
  late final List<int> boards;
  int board = -1;
  List<MemoCard> cards = const [];
  MemoPhase phase = MemoPhase.deal;

  /// The open cards (places in [cards]); -1 = none.
  int one = -1, two = -1;

  /// The place whose back did not fit the turn.
  int refused = -1;

  /// The last miss was a known one: the truth is shown.
  bool knew = false;
  bool still = false, patient = false, lost = false;

  /// The hint of this board is used.
  bool peeked = false;
  int points = 0, run = 0, best = 0, matches = 0, turns = 0, gained = 0;
  double clock = 0;
  final Set<int> _reported = {};

  bool get quiet => session.calm || session.sacred || (board >= 0 && quickSacred(item));
  GameItem get item => session.items[boards[board.clamp(0, boards.length - 1)]];
  int get pairs => cards.length ~/ 2;
  int get found => cards.where((c) => c.found).length ~/ 2;
  int get times => quickTimes(run);
  bool get canPeek => phase == MemoPhase.play && !peeked && one < 0 && found < pairs - 1;

  /// The card that belongs to the one at [i].
  int partner(int i) => cards.indexWhere((c) => c.pair == cards[i].pair && c.first != cards[i].first);

  void start() {
    if (board < 0 && boards.isNotEmpty) _board(0);
  }

  void _board(int n) {
    board = n;
    session.show(boards[n]);
    final list = _pairs(item);
    cards = [
      for (var i = 0; i < list.length; i++)
        for (final first in const [true, false])
          MemoCard(i, stageText((list[i] as Map)[first ? 'a' : 'b']),
              first: first, image: first && (list[i] as Map)['image'] is String ? (list[i] as Map)['image'] as String : null),
    ]..shuffle(math.Random(session.seed * 31 + boards[n]));
    _reported.clear();
    one = two = refused = -1;
    peeked = knew = false;
    clock = 0;
    phase = MemoPhase.deal;
    for (var i = 0; i < cards.length; i++) {
      cards[i]
        ..dealt = still ? 1 : 0
        ..wait = still ? 0 : 0.05 * i;
    }
    onCue?.call(MemoCue.deal);
  }

  /// Every card up (or down) in a wave.
  void _all(bool up) {
    for (var i = 0; i < cards.length; i++) {
      final c = cards[i];
      if (c.found) continue;
      c
        ..up = up
        ..wait = still ? 0 : 0.03 * i;
    }
  }

  void _peek() {
    phase = MemoPhase.peek;
    clock = 0;
    _all(true);
    onCue?.call(MemoCue.peek);
  }

  void _play() {
    phase = MemoPhase.play;
    clock = 0;
    _all(false);
    onCue?.call(MemoCue.down);
  }

  void hint() {
    if (!canPeek || !session.running) return;
    peeked = true;
    _peek();
  }

  /// A press on the card at [i], or (with -1) anywhere: it also hurries what is only being read.
  void press(int i) {
    if (!session.running) return;
    switch (phase) {
      case MemoPhase.peek:
        if (clock > 0.5) _play();
      case MemoPhase.miss:
        if (clock > 0.45) {
          _back();
          if (phase == MemoPhase.play && i >= 0) _open(i);
        }
      case MemoPhase.match:
        _settle();
        if (phase == MemoPhase.play && i >= 0) _open(i);
      case MemoPhase.play:
        if (i >= 0) _open(i);
      case MemoPhase.explain:
      case MemoPhase.deal:
      case MemoPhase.clear:
      case MemoPhase.outro:
        break;
    }
  }

  /// Goes on from a board's explanation, or from the end card.
  void go() {
    if (phase == MemoPhase.outro) return _finish();
    if (phase == MemoPhase.explain && session.running) {
      _nextBoard();
    } else {
      press(-1);
    }
  }

  void _open(int i) {
    final c = cards[i];
    if (c.found || i == one) return;
    if (one >= 0 && cards[one].first == c.first) {
      refused = i;
      c.shake = 0;
      onCue?.call(MemoCue.side);
      return;
    }
    refused = -1;
    c
      ..up = true
      ..wait = 0;
    onCue?.call(MemoCue.flip);
    if (one < 0) {
      one = i;
      c.seen = true;
      return;
    }
    two = i;
    turns++;
    clock = 0;
    final open = cards[one];
    if (open.pair == c.pair) {
      _match();
    } else {
      // known: the chosen card and the right one had both been up before this turn
      knew = c.seen && cards[partner(one)].seen;
      phase = MemoPhase.miss;
      final a = open.first ? open : c, b = open.first ? c : open;
      if (knew) {
        run = 0;
        if (_reported.add(a.pair)) {
          session.answer(boards[board], [a.pair, b.pair]);
          if (session.hasLives) lost = session.loseLife() == 0;
        }
      }
      onCue?.call(knew ? MemoCue.knew : MemoCue.miss);
    }
    c.seen = true;
  }

  void _match() {
    phase = MemoPhase.match;
    matches++;
    run++;
    best = math.max(best, run);
    gained = kQuickPoints * times;
    points += gained;
    final pair = cards[one].pair;
    if (_reported.add(pair)) session.answer(boards[board], [pair, pair]);
    for (final i in [one, two]) {
      cards[i].found = true;
    }
    onCue?.call(MemoCue.match);
  }

  /// The hop of a found pair is over.
  void _settle() {
    one = two = -1;
    clock = 0;
    if (found < pairs) {
      phase = MemoPhase.play;
      return;
    }
    phase = MemoPhase.clear;
    for (var i = 0; i < cards.length; i++) {
      cards[i]
        ..hop = still || quiet ? 1 : 0
        ..wait = still || quiet ? 0 : 0.2 + 0.045 * i;
    }
    onCue?.call(MemoCue.clear);
  }

  /// Two cards that do not belong turn back.
  void _back() {
    for (final i in [one, two]) {
      if (i >= 0) cards[i].up = false;
    }
    one = two = -1;
    clock = 0;
    knew = false;
    if (lost) return _outro();
    phase = MemoPhase.play;
    onCue?.call(MemoCue.down);
  }

  void _nextBoard() {
    session.deck.close();
    var n = board + 1;
    while (n < boards.length && (session.deck.isHidden(boards[n]) || !playable(session.items[boards[n]]))) {
      n++;
    }
    n < boards.length ? _board(n) : _outro();
  }

  /// The learner hid this board: on to the next one, with no answer.
  void leave() {
    if (phase != MemoPhase.outro && board >= 0 && !lost && !session.finished) _nextBoard();
  }

  void _outro() {
    phase = MemoPhase.outro;
    clock = 0;
    onCue?.call(MemoCue.outro);
  }

  void _finish() {
    if (!session.finished) session.finish(lost ? 'lives' : 'done');
  }

  /// How long two cards that do not match stay up: time to read them, more when the truth is shown.
  double get missFor {
    if (one < 0 || two < 0) return 0.9;
    final chars = cards[one].text.length + cards[two].text.length + (knew ? cards[partner(one)].text.length : 0);
    return (knew ? 1.8 : 0.8) + chars / 22;
  }

  bool step(double dt) {
    if (session.finished) return false;
    var alive = false;
    final pace = quiet ? 0.55 : 0.34;
    for (final c in cards) {
      if (c.wait > 0) {
        c.wait -= dt;
        alive = true;
        continue;
      }
      if (c.dealt < 1) {
        c.dealt = math.min(1, c.dealt + dt / 0.34);
        alive = true;
      }
      final want = c.up ? 1.0 : 0.0;
      if (c.face != want && c.dealt >= 1) {
        if (still) {
          c.face = want;
        } else {
          c.face = want > c.face ? math.min(1, c.face + dt / pace) : math.max(0, c.face - dt / pace);
        }
        alive = true;
      } else if (c.hop < 1 && c.dealt >= 1) {
        c.hop = math.min(1, c.hop + dt / 0.5);
        alive = true;
      }
      if (c.shake < 1) {
        c.shake = math.min(1, c.shake + dt / 0.4);
        alive = true;
      }
    }
    switch (phase) {
      case MemoPhase.deal:
        if (cards.every((c) => c.dealt >= 1)) _peek();
        return true;
      case MemoPhase.peek:
        clock += dt;
        if (clock >= memoPeek(pairs) && !patient) _play();
        return alive || !patient;
      case MemoPhase.play:
        return alive;
      case MemoPhase.match:
        clock += dt;
        if (clock >= 0.95) _settle();
        return true;
      case MemoPhase.miss:
        clock += dt;
        // a screen reader reads at its own pace: the next press turns them back
        if (clock >= missFor && !patient) _back();
        return alive || !patient;
      case MemoPhase.clear:
        clock += dt;
        if (clock >= (still ? 0.6 : 1.25)) {
          if (item.explain.of(lang).isNotEmpty) {
            phase = MemoPhase.explain;
            onCue?.call(MemoCue.down);
          } else {
            _nextBoard();
          }
        }
        return true;
      case MemoPhase.explain:
        return alive;
      case MemoPhase.outro:
        if (patient) return false;
        clock += dt;
        if (clock >= kQuickOutroS) _finish();
        return !session.finished;
    }
  }
}

/// The grid of [n] cards in [room]: the columns and the size of a card (gaps of [gap] between them). The largest cards
/// that are neither too tall nor too flat; a full last row wins over a broken one.
({int cols, Size card}) memoGrid(int n, Size room, {double gap = 10, double max = 190}) {
  var best = (cols: 2, card: const Size(40, 40));
  var score = -1.0;
  for (var cols = 2; cols <= n; cols++) {
    final rows = (n / cols).ceil();
    var w = math.min((room.width - gap * (cols - 1)) / cols, max), h = math.min((room.height - gap * (rows - 1)) / rows, max);
    if (w < 24 || h < 24) continue;
    h = math.min(h, w * 1.3);
    w = math.min(w, h * 1.45);
    final s = w * h * (n % cols == 0 ? 1 : 0.8);
    if (s > score) {
      score = s;
      best = (cols: cols, card: Size(w, h));
    }
  }
  return best;
}
