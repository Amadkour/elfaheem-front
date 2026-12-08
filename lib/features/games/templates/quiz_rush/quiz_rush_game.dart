// lib/features/games/templates/quiz_rush/quiz_rush_game.dart — the rules of the rush (hubs E3). No widget.
//
//   RushSession   the round on the rush's own clock (see below)
//   RushOption    one answer of a question, in the order the draw shows it
//   QuizRushGame  the tank of seconds, the levels, the run, the questions that come back
//
// The clock: `timer_s` is what the tank HOLDS; the round starts with half of it. A right answer gives back about the time
// its text takes to read, less at each level (every five right answers), so the tank starts to lose; a fast answer gives
// one second more. A miss costs three seconds but never the last one and a half. The clock stands still while an answer is
// shown and while a lesson is read: only thinking costs time. No clock at all when the level has none, when the text is
// sacred, or while a screen reader is on.
//
// The draw is finite (at most 30 questions), so the rush ends in one of two ways: the tank runs dry, or the player clears
// every question, the missed ones included (each comes back once, not reported).
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_education_app/features/games/bases/stage_kit.dart' show stageText;
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/templates/quick_kit/quick_rules.dart';

/// The host's round without the host's countdown: a [GameSession] cannot be given more time, and the rush lives by that.
/// It takes over the host's items, ids and callbacks; the host stands still behind it and reports nothing itself. (When
/// GameSession learns to add time, this class goes.)
class RushSession extends GameSession {
  RushSession(this.host)
      : super(
          items: host.items,
          deck: host.deck,
          upgrades: host.upgrades,
          settings: _untimed(host.settings),
          templateKey: host.templateKey,
          sacred: host.sacred,
          difficulty: host.difficulty,
          drawId: host.drawId,
          roundId: host.roundId,
          seed: host.seed,
          reciter: host.reciter,
        ) {
    onFinished = (s) => host.onFinished?.call(s);
    if (host.onRestart != null) onRestart = () => host.onRestart?.call();
    if (host.onExit != null) onExit = () => host.onExit?.call();
    ownLives = true;
    host
      ..pause(GamePauseReason.loading)
      ..addListener(_follow);
  }

  final GameSession host;

  static GameSettings _untimed(GameSettings s) => GameSettings(
        lives: s.lives,
        speed: s.speed,
        penalty: s.penalty,
        theme: s.theme,
        music: s.music,
        hints: s.hints,
        tilt: s.tilt,
        count: s.count,
        calm: s.calm,
        timeBonus: s.timeBonus,
        bossEvery: s.bossEvery,
      );

  void _follow() {
    if (host.started && !started) start();
  }

  @override
  void dispose() {
    host.removeListener(_follow);
    super.dispose();
  }
}

class RushOption {
  const RushOption(this.value, this.text, {this.image, this.right = false});

  /// What is reported: the option's index, or 1 / 0 for true / false.
  final int value;
  final String text;
  final String? image;
  final bool right;
}

enum RushPhase { ask, right, wrong, lesson, outro }

enum RushCue { ask, right, level, saved, wrong, lesson, second, cleared, timeUp, lost }

/// Right answers per level.
const int kRushLevel = 5;

/// From this many seconds left the rush is in its last seconds.
const double kRushUrgent = 8;

/// The share of a question's reading time a right answer gives back at [level] (1..) and the level's [speed] (1..5).
double rushShare(int level, int speed) => math.max(0.3, (1.02 - 0.1 * (level - 1)) * (1.18 - 0.06 * speed));

class QuizRushGame {
  QuizRushGame({required this.session, required this.lang, required this.yes, required this.no, int? tank, this.onCue})
      : tank = (tank ?? 0).toDouble() {
    _deck = QuickDeck([for (var i = 0; i < session.items.length; i++) if (playable(session.items[i])) i]);
    total = _deck.length;
    seconds = ValueNotifier(this.tank * 0.5);
    session.onLeave = leave;
    turn = _deck.next();
    if (turn == null) {
      phase = RushPhase.outro;
    } else {
      _ask();
    }
  }

  static bool playable(GameItem i) {
    final a = i.body['answer'], o = i.body['options'];
    if (i.type == ItemType.trueFalse) return a is bool;
    return i.type == ItemType.mcq && o is List && o.length >= 2 && a is int && a >= 0 && a < o.length;
  }

  final GameSession session;
  final String lang, yes, no;

  /// What the clock can hold (`timer_s`); 0 = no clock.
  final double tank;
  void Function(RushCue cue)? onCue;
  late final QuickDeck _deck;
  late final int total;

  RushPhase phase = RushPhase.ask;
  QuickTurn? turn;
  List<RushOption> options = const [];

  /// The place in [options] of the last answer; -1 = none yet.
  int picked = -1;

  /// Seconds left.
  late final ValueNotifier<double> seconds;

  /// Reduce motion; a screen reader is on (no clock then).
  bool still = false, patient = false;

  int points = 0, run = 0, best = 0, hits = 0, misses = 0;

  /// What the last answer gave: points, seconds (negative for a miss), and whether it was fast.
  int gained = 0, time = 0;
  bool fast = false, comesBack = false, lost = false, dry = false;
  double _asked = 0, _clock = 0;
  int _second = 0;

  bool get quiet => session.calm || session.sacred;
  bool get timed => tank > 0 && !quiet && !patient;
  GameItem get item => session.items[turn!.item];
  int get level => math.min(8, 1 + hits ~/ kRushLevel);
  int get times => quickTimes(run);
  bool get urgent => timed && seconds.value <= kRushUrgent && phase != RushPhase.outro;
  bool get open => session.running && phase == RushPhase.ask && _asked >= 0.18;
  RushOption? get truth => options.where((o) => o.right).firstOrNull;

  String get quote {
    final q = item.body['quote'];
    return q is Map && q['text'] is String ? '﴿ ${q['text']} ﴾' : '';
  }

  double get _read => quickRead(item.prompt.of(lang).length + quote.length + [for (final o in options) o.text.length].fold(0, (a, b) => a + b) ~/ 2);

  /// The seconds a right answer gives now.
  int get reward => math.max(1, (_read * rushShare(level, session.settings.speed)).round());

  void _ask() {
    session.show(turn!.item, again: turn!.again);
    final it = item;
    if (it.type == ItemType.trueFalse) {
      final t = it.body['answer'] == true;
      // false on the left of the screen, true on the right, as in the card stack
      options = [RushOption(0, no, right: !t), RushOption(1, yes, right: t)];
    } else {
      final raw = it.body['options'] as List, answer = it.body['answer'] as int;
      RushOption of(int k) {
        final o = raw[k];
        final img = o is Map ? o['image'] : null;
        return RushOption(k, stageText(o is Map ? o['text'] : o), image: img is String && img.isNotEmpty ? img : null, right: k == answer);
      }

      final show = it.show.where((k) => k >= 0 && k < raw.length).toSet();
      options = [for (final k in {...show, for (var k = 0; k < raw.length; k++) k}) of(k)];
    }
    picked = -1;
    _asked = 0;
    phase = RushPhase.ask;
  }

  /// Answers with the option at place [at].
  void choose(int at) {
    if (!open || at < 0 || at >= options.length) return;
    final o = options[at], t = turn!;
    picked = at;
    if (!t.again) session.answer(t.item, o.value);
    if (session.finished) return;
    _clock = 0;
    if (o.right) {
      fast = _asked < _read * 0.45;
      time = timed ? reward + (fast ? 1 : 0) : 0;
      final saved = urgent && seconds.value <= 3;
      final was = level;
      hits++;
      run++;
      best = math.max(best, run);
      gained = kQuickPoints * times + (saved ? kQuickPoints : 0);
      points += gained;
      if (timed) seconds.value = math.min(tank, seconds.value + time);
      phase = RushPhase.right;
      onCue?.call(RushCue.right);
      if (saved) {
        onCue?.call(RushCue.saved);
      } else if (level > was && timed) {
        onCue?.call(RushCue.level);
      }
      return;
    }
    misses++;
    run = 0;
    comesBack = _deck.miss(t);
    if (session.hasLives && !t.again) lost = session.loseLife() == 0;
    time = 0;
    if (timed) {
      final left = math.max(math.min(1.5, seconds.value), seconds.value - 3);
      time = -(seconds.value - left).round();
      seconds.value = left;
    }
    phase = RushPhase.wrong;
    onCue?.call(RushCue.wrong);
  }

  /// Goes on from a lesson, or from the end card.
  void go() {
    if (phase == RushPhase.outro) return _finish();
    if (phase == RushPhase.lesson && session.running) _next();
  }

  /// The learner hid this question: on to the next one, with no answer.
  void leave() {
    if (phase != RushPhase.outro && !lost && !session.finished) _next();
  }

  void _next() {
    session.deck.close();
    _deck.drop(session.deck.isHidden);
    if (lost) return _outro(RushCue.lost);
    turn = _deck.next();
    if (turn == null) return _outro(RushCue.cleared);
    _ask();
    onCue?.call(RushCue.ask);
  }

  void _outro(RushCue cue) {
    phase = RushPhase.outro;
    _clock = 0;
    onCue?.call(cue);
  }

  void _finish() {
    if (!session.finished) session.finish(lost ? 'lives' : (dry ? 'timer' : 'done'));
  }

  bool step(double dt) {
    if (session.finished) return false;
    switch (phase) {
      case RushPhase.ask:
        _asked += dt;
        if (!timed) return _asked < 0.3;
        seconds.value = math.max(0, seconds.value - dt);
        final s = seconds.value.ceil();
        if (s != _second) {
          _second = s;
          if (urgent && s > 0) onCue?.call(RushCue.second);
        }
        if (seconds.value <= 0) {
          dry = true;
          _outro(RushCue.timeUp);
        }
        return true;
      case RushPhase.right:
        _clock += dt;
        if (_clock >= (still ? 0.5 : 0.42)) _next();
        return true;
      case RushPhase.wrong:
        _clock += dt;
        if (_clock >= 0.75) {
          phase = RushPhase.lesson;
          onCue?.call(RushCue.lesson);
        }
        return true;
      case RushPhase.lesson:
        return false;
      case RushPhase.outro:
        if (patient) return false;
        _clock += dt;
        if (_clock >= kQuickOutroS) _finish();
        return !session.finished;
    }
  }

  void dispose() => seconds.dispose();
}
