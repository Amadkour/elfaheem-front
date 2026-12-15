// lib/features/games/templates/tf_swipe/tf_swipe_game.dart — the rules and the weight of the card stack (hubs E3). No
// widget: the view gives it a size, a finger and time, and draws the poses.
//
//   - a card follows the finger one to one and tilts around the point it was taken by; let go past a third of its width,
//     or thrown, it leaves with the speed it had. Anything less and it springs back;
//   - right: it flies off and the next card rises; the run heats the multiplier, which cools when a card waits too long
//     (longer texts wait longer);
//   - wrong: the card swings out, comes back and turns over: the truth and why are on its back. It returns once, later;
//   - a card that may hold an ayah or a hadith (quickSacred) is never tilted, thrown or turned: it slides aside and fades.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/templates/quick_kit/quick_rules.dart';

enum SwipePhase {
  /// A card waits for an answer, or a finger holds it.
  ask,
  hold,

  /// A button or a key answered: the stamp lands, then the card goes.
  stamp,

  /// A wrong card on its way back.
  wrong,

  /// Its back is up until a press.
  lesson,

  /// The last card is leaving.
  ending,
  outro,
}

/// What just happened (the view plays the sound and the effect).
enum SwipeCue { armed, right, wrong, lesson, next, cooled, won, lost }

/// How a card that is done leaves.
enum SwipeLeave { fly, slide, tuck }

class TfSwipeGame {
  TfSwipeGame({required this.session, required this.lang, this.onCue}) {
    _deck = QuickDeck([for (var i = 0; i < session.items.length; i++) if (playable(session.items[i])) i], gap: 6);
    total = _deck.length;
    session.onLeave = pass;
    top = _deck.next();
    if (top == null) {
      phase = SwipePhase.outro;
    } else {
      session.show(top!.item);
    }
  }

  static bool playable(GameItem i) => i.type == ItemType.trueFalse && i.body['answer'] is bool;

  final GameSession session;
  final String lang;
  void Function(SwipeCue cue)? onCue;
  late final QuickDeck _deck;

  /// How many cards the draw has.
  late final int total;

  SwipePhase phase = SwipePhase.ask;
  QuickTurn? top, gone;
  SwipeLeave leave = SwipeLeave.fly;

  /// The last answer given, and whether it was right.
  bool said = true, right = false;

  /// The missed card comes back later.
  bool comesBack = false;
  int points = 0, run = 0, best = 0, hits = 0, misses = 0, gained = 0;
  int _fire = 0;
  bool lost = false;

  /// How much of the multiplier's time is left.
  final ValueNotifier<double> heat = ValueNotifier(1);

  /// Reduce motion: cards change places at once. [patient]: a screen reader is on, so nothing cools.
  bool still = false, patient = false;

  // the card in play, from the middle of the stack
  final QuickSpring x = QuickSpring(stiffness: 300, damping: 25), y = QuickSpring(stiffness: 300, damping: 25);
  final QuickSpring rise = QuickSpring(value: 1, stiffness: 240, damping: 21);

  /// 0 = its face, 1 = its back.
  double turn = 0;
  double _grab = 1, _clock = 0, _gate = 0;
  bool _armed = false;

  // the card that leaves
  double gx = 0, gy = 0, gr = 0, gAge = 0;
  double _gvx = 0, _gvy = 0, _gvr = 0;

  Size field = Size.zero, card = const Size(300, 380);

  GameItem itemOf(QuickTurn t) => session.items[t.item];
  bool get quiet => session.calm || session.sacred;
  bool calmOf(QuickTurn t) => quiet || quickSacred(itemOf(t));
  bool truthOf(QuickTurn t) => itemOf(t).body['answer'] == true;
  int get times => quickTimes(_fire);

  /// The card [n] places under the top one.
  QuickTurn? under(int n) => _deck.peek(n);
  int get left => _deck.length + (top == null ? 0 : 1);

  double get threshold => card.width * 0.32;

  /// -1 (false) .. 1 (true): how far the card leans to an answer.
  double get lean {
    if (phase == SwipePhase.stamp) return said ? 1 : -1;
    return phase == SwipePhase.ask || phase == SwipePhase.hold ? (x.value / threshold).clamp(-1.0, 1.0) : 0;
  }

  double get angle => top == null || still || calmOf(top!) ? 0 : (x.value / card.width * 0.36 * _grab).clamp(-0.5, 0.5);

  bool get open => session.running && (phase == SwipePhase.ask || phase == SwipePhase.hold) && _gate <= 0;

  // ---- the finger ----

  /// [localY]: where the card was taken, 0 at its top, 1 at its bottom: taken low, it tilts the other way.
  void grab(double localY) {
    if (!open || phase != SwipePhase.ask) return;
    phase = SwipePhase.hold;
    _grab = localY > 0.6 ? -0.7 : 1;
    x.velocity = y.velocity = 0;
  }

  void drag(double dx, double dy) {
    if (phase != SwipePhase.hold || top == null) return;
    final calm = calmOf(top!);
    x.value += dx * (calm ? 0.7 : 1);
    y.value += calm ? 0 : dy * 0.6;
    final armed = x.value.abs() >= threshold;
    if (armed && !_armed) onCue?.call(SwipeCue.armed);
    _armed = armed;
  }

  void release(double vx, double vy) {
    if (phase != SwipePhase.hold) return;
    phase = SwipePhase.ask;
    _armed = false;
    // where it would come to rest decides, not only where it is
    final far = x.value + vx * 0.11;
    if (far.abs() >= threshold && (far > 0) == (x.value + vx * 0.02 > 0)) {
      _commit(far > 0, vx, vy);
    } else {
      x.velocity = vx.clamp(-1500, 1500);
      y.velocity = (vy * 0.5).clamp(-900, 900);
    }
  }

  // ---- a button or a key ----

  void press(bool yes) {
    if (!open || phase != SwipePhase.ask) return;
    said = yes;
    if (still || calmOf(top!)) return _commit(yes, 0, 0);
    phase = SwipePhase.stamp;
    _clock = 0.13;
    _grab = 1;
    x.target = (yes ? 1 : -1) * threshold * 0.8;
    x.velocity = (yes ? 1 : -1) * 700;
  }

  /// Goes on from a lesson, or from the end card.
  void go() {
    if (phase == SwipePhase.outro) return _finish();
    if (phase != SwipePhase.lesson || !session.running) return;
    onCue?.call(SwipeCue.next);
    _let(SwipeLeave.tuck, 0, 0);
    if (lost) _end();
  }

  /// The learner hid this card: it goes aside with no answer and the next one comes.
  void pass() {
    if (top == null || lost || session.finished) return;
    onCue?.call(SwipeCue.next);
    _let(SwipeLeave.slide, 0, 0);
    if (top == null) _end();
  }

  void _commit(bool yes, double vx, double vy) {
    final t = top;
    if (t == null || !session.running) return;
    said = yes;
    right = yes == truthOf(t);
    if (!t.again) session.answer(t.item, yes ? 1 : 0);
    if (session.finished) return;
    if (right) {
      hits++;
      run++;
      _fire++;
      best = math.max(best, run);
      gained = kQuickPoints * times;
      points += gained;
      heat.value = 1;
      onCue?.call(SwipeCue.right);
      final dir = yes ? 1.0 : -1.0;
      _let(still || calmOf(t) ? SwipeLeave.slide : SwipeLeave.fly, dir * math.max(vx.abs(), 1250), vy.clamp(-900, 500) - 160);
      if (top == null) _end();
      return;
    }
    misses++;
    run = _fire = 0;
    comesBack = _deck.miss(t);
    if (session.hasLives && !t.again) lost = session.loseLife() == 0;
    phase = SwipePhase.wrong;
    _clock = 0;
    onCue?.call(SwipeCue.wrong);
    if (still || calmOf(t)) {
      x.jump(0);
      y.jump(0);
      turn = 1;
      _lesson();
    } else {
      x.target = y.target = 0;
      x.velocity = (yes ? 1 : -1) * math.max(1100, vx.abs().clamp(0, 1700)).toDouble();
      y.velocity = vy.clamp(-500, 500) - 120;
    }
  }

  void _lesson() {
    phase = SwipePhase.lesson;
    onCue?.call(SwipeCue.lesson);
  }

  /// The top card leaves and the next one rises.
  void _let(SwipeLeave how, double vx, double vy) {
    gone = still ? null : top;
    leave = how;
    gx = x.value;
    gy = y.value;
    gr = angle;
    gAge = 0;
    _gvx = vx;
    _gvy = vy;
    _gvr = vx / card.width * 0.3 * _grab;
    _turned = turn;
    session.deck.close();
    _deck.drop(session.deck.isHidden);
    top = lost ? null : _deck.next();
    if (top != null) session.show(top!.item, again: top!.again);
    turn = 0;
    x.jump(0);
    y.jump(0);
    rise.jump(still ? 1 : 0);
    rise.target = 1;
    phase = SwipePhase.ask;
    // a press meant for the last card never answers the new one unread
    _gate = 0.2;
  }

  /// The side that was up when the card left.
  double _turned = 0;
  double get goneTurn => _turned;

  void _end() {
    phase = SwipePhase.ending;
    _clock = still ? 0 : 0.55;
  }

  void _finish() {
    if (!session.finished) session.finish(lost ? 'lives' : 'done');
  }

  /// Moves everything by [dt]; false when nothing is left to move.
  bool step(double dt) {
    var alive = false;
    if (_gate > 0) {
      _gate -= dt;
      alive = true;
    }
    if (rise.step(dt)) alive = true;
    switch (phase) {
      case SwipePhase.ask:
        if (x.step(dt, unit: 200)) alive = true;
        if (y.step(dt, unit: 200)) alive = true;
        if (_cool(dt)) alive = true;
      case SwipePhase.hold:
        if (_cool(dt)) alive = true;
      case SwipePhase.stamp:
        x.step(dt, unit: 200);
        _clock -= dt;
        if (_clock <= 0) {
          x.target = 0;
          _commit(said, 0, 0);
        }
        alive = true;
      case SwipePhase.wrong:
        x.step(dt, unit: 200);
        y.step(dt, unit: 200);
        _clock += dt;
        // it turns over on the way back
        turn = ((_clock - 0.2) / 0.42).clamp(0.0, 1.0);
        if (turn >= 1) _lesson();
        alive = true;
      case SwipePhase.lesson:
        if (x.step(dt, unit: 200)) alive = true;
        if (y.step(dt, unit: 200)) alive = true;
      case SwipePhase.ending:
        _clock -= dt;
        if (_clock <= 0) {
          phase = SwipePhase.outro;
          _clock = 0;
          onCue?.call(lost ? SwipeCue.lost : SwipeCue.won);
        }
        alive = true;
      case SwipePhase.outro:
        if (!patient && !session.finished) {
          _clock += dt;
          if (_clock >= kQuickOutroS) _finish();
          alive = !session.finished;
        }
    }
    if (gone != null) {
      alive = true;
      gAge += dt;
      switch (leave) {
        case SwipeLeave.fly:
          _gvy += 1500 * dt;
          gx += _gvx * dt;
          gy += _gvy * dt;
          gr += _gvr * dt;
          if (gx.abs() > field.width / 2 + card.width || gy > field.height) gone = null;
        case SwipeLeave.slide:
          if (gAge >= 0.42) gone = null;
        case SwipeLeave.tuck:
          if (gAge >= 0.28) gone = null;
      }
    }
    return alive;
  }

  /// The multiplier cools while a card waits.
  bool _cool(double dt) {
    final t = top;
    if (_fire < 2 || patient || quiet || t == null) return false;
    heat.value -= dt / (quickRead(itemOf(t).prompt.of(lang).length) * 1.7);
    if (heat.value <= 0) {
      _fire = math.max(0, _fire - 2);
      heat.value = 1;
      onCue?.call(SwipeCue.cooled);
    }
    return true;
  }

  void dispose() => heat.dispose();
}
