// lib/features/games/templates/catch_basket/catch_basket_game.dart — the Flame game of Catch Basket (hubs E1).
//
//   CatchBasketGame   a basket at the bottom, the answers rain down as fruit. It reads GameInput only (a finger, a
//                     mouse, the arrows or A / D) and reports to the GameSession: `answer(i, a)` per catch, one answer
//                     for a whole `many` wave.
//   CatchHud          what the widgets above the scene show
//   CatchMessage      what just happened in words: right, the wrong one and the right answer, what got away
//   CatchCue          what just happened, for the sounds and the vibration of the view
//
// The basket has weight: a finger or a mouse pulls it on a spring (a short lag, a little overshoot), the keys push it
// up to speed and it glides to a stop; it leans into the move and squashes under a catch. A fruit is caught when it
// crosses the rim over the mouth; one that only clips the rim bounces off it once and can still be caught.
//
// A wave = one question or one group (`CatchWave`). Every wave falls faster (`catchPace`) and richer (`catchTier`).
// What was not caught rains once more (all of it, so the second rain gives nothing away); a right one lost twice, or a
// wrong catch, costs a life. Every miss teaches: the right fruit comes back to the middle of the sky with its mark and
// the explanation, until the player goes on. Three right catches in a row: the basket is wide and golden until a miss.
// Stars are arcade points; a clock slows the rain. After the last answer stars rain for a few seconds (the round's
// graded time is already over).
//
// 60 fps: no components; everything is fixed pools (fruit made once a wave, 8 extras, 120 particles, 6 pops) and two
// sprite sheets (the props once a size, the words once a wave). `step` allocates nothing except on an event; a word is
// laid out and drawn when its wave starts, never in a frame. The sheets are drawn again after the app comes back (a
// phone may drop its textures).
//
// Reduce motion: no particles, sway, lean, squash, freeze or finale; everything falls 30 % slower. It is still played.
library;

import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart' show appText;
import 'package:flutter_education_app/features/games/bases/lane_runner.dart' show textIsRtl;
import 'package:flutter_education_app/features/games/core/flame_host.dart';
import 'package:flutter_education_app/features/games/core/game_input.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';

import 'catch_basket_art.dart';
import 'catch_basket_round.dart';

enum CatchPhase { idle, read, play, outro, lesson, finale, won, lost, stopped }

enum CatchFruitState { waiting, fall, loose, caught, tossed, landed, reveal, fade, gone }

enum CatchCue { wave, right, pick, wrong, missed, again, rim, star, clock, hot, clear, won, lost }

enum CatchOutcome { won, lost }

enum CatchSaid { right, perfect, fix, again, wrong, missed }

class CatchMessage {
  const CatchMessage(this.said, {this.word = '', this.answer = '', this.explain = '', this.points = 0});
  final CatchSaid said;

  /// The word that was caught by mistake.
  final String word;

  /// The right answer, or what [word] really is (a sort wave).
  final String answer;
  final String explain;
  final int points;

  /// The round waits for the player on this one.
  bool get holds => said == CatchSaid.wrong || said == CatchSaid.missed;
}

class CatchHud {
  const CatchHud({
    this.lives = kCatchLives,
    this.maxLives = kCatchLives,
    this.points = 0,
    this.combo = 0,
    this.bestCombo = 0,
    this.wave = 0,
    this.waves = 0,
    this.mode = CatchMode.one,
    this.prompt = '',
    this.target = '',
    this.got = 0,
    this.want = 0,
    this.hits = 0,
    this.tries = 0,
    this.finale = false,
    this.options = const [],
    this.message,
    this.outcome,
  });

  final int lives, maxLives, points, combo, bestCombo;

  /// 1-based; 0 before the first wave.
  final int wave, waves;
  final CatchMode mode;
  final String prompt, target;

  /// Caught and asked for in a `many` / `sort` wave.
  final int got, want;

  /// Right catches, and catches plus right ones that got away.
  final int hits, tries;
  final bool finale;

  /// What can still be caught (a screen reader's actions).
  final List<CatchOption> options;
  final CatchMessage? message;
  final CatchOutcome? outcome;

  bool get hot => combo >= kCatchHotFrom;
  int get accuracy => tries == 0 ? 0 : (hits * 100 / tries).round().clamp(0, 100);
}

/// The words the scene itself draws.
class CatchLabels {
  const CatchLabels({this.wave = _wave, this.close = 'So close!', this.combo = _combo, this.slow = 'Slow!', this.finale = 'Star rain!', this.number = _number});
  final String Function(int n) wave, combo, number;
  final String close, slow, finale;

  static String _wave(int n) => 'Wave $n';
  static String _combo(int n) => 'Combo ×$n';
  static String _number(int n) => '$n';
}

/// One fruit. Made once a wave.
class CatchFruit {
  CatchFruit(this.option, this.color);
  final CatchOption option;
  final int color;

  double x = 0, y = 0, w = 80, h = 56, baseX = 0, amp = 0, freq = 1, phase = 0, rate = 1, delay = 0;
  double vx = 0, vy = 0, rot = 0, spin = 0, t = 0, fromX = 0, fromY = 0;
  int cell = 0;

  /// It already bounced off the rim in this rain.
  bool bounced = false;
  CatchFruitState state = CatchFruitState.waiting;

  bool get correct => option.correct;
  bool get inAir => state == CatchFruitState.fall || state == CatchFruitState.loose;
}

class _Extra {
  double x = 0, y = 0, vy = 0, phase = 0, delay = 0;

  /// 0 star, 1 clock.
  int kind = 0;
  bool on = false;
}

class _Bit {
  double x = 0, y = 0, vx = 0, vy = 0, age = 0, life = 1, size = 1, g = 0;

  /// 0 dot, 1 ring, 2 bar.
  int kind = 0, ramp = 0;
  bool on = false;
}

class _Pop {
  TextPainter? tp;
  double x = 0, y = 0, age = 0;
  bool on = false;
}

const int _rGold = 0, _rPaper = 1, _rDanger = 2, _rFruit = 3;

class CatchBasketGame extends FlameGame with GuardedFlame {
  CatchBasketGame({
    required this.input,
    required this.session,
    required this.waves,
    this.plan,
    required this.look,
    this.labels = const CatchLabels(),
    this.quiet = false,
    this.textScale = 1,
    this.dpr = 1,
    int? lives,
  })  : maxLives = lives == null || lives <= 0 ? kCatchLives : lives,
        _rng = math.Random(session.seed * 31 + 17) {
    _lives = maxLives;
    hud = ValueNotifier<CatchHud>(CatchHud(lives: _lives, maxLives: maxLives, waves: waves.length));
    _ramps = [look.gold, look.paper, look.danger, ...look.fruits].map(catchRamp).toList();
  }

  final GameInput input;
  final GameSession session;
  final List<CatchWave> waves;

  /// Plans the questions not shown yet again when they changed (GameSession.replan); null = the first plan stays.
  final List<CatchWave> Function(List<GameItem> left, int from)? plan;
  final CatchLook look;
  final CatchLabels labels;

  /// A calm round (the level's setting): no shake.
  final bool quiet;

  /// The device's text size, 1 .. 1.3: the words follow it.
  final double textScale;
  final double dpr;
  final int maxLives;
  final math.Random _rng;

  late final ValueNotifier<CatchHud> hud;

  /// Sounds and vibration are the view's: it hears what happened here.
  void Function(CatchCue cue)? onCue;

  static const int _maxBits = 120, _maxExtras = 8;
  static const double _baseFall = 5.4, _finaleLen = 4.6, _endLen = 2.2;

  // ---- the pools ----
  final List<_Bit> _bits = List.generate(_maxBits, (_) => _Bit());
  final List<_Extra> _extras = List.generate(_maxExtras, (_) => _Extra());
  final List<_Pop> _pops = List.generate(6, (_) => _Pop());
  final List<int> _pile = List.filled(5, 0);
  late final List<List<Color>> _ramps;
  late final List<Color> _shade = catchRamp(look.ink.withValues(alpha: 0.26));
  final Paint _p = Paint();
  final Paint _ring = Paint()..style = PaintingStyle.stroke;
  final Paint _img = Paint()..filterQuality = FilterQuality.medium;
  CatchSheet? _props, _words;
  bool _stale = false;
  int _bitAt = 0, _alive = 0, _piled = 0;

  // ---- layout ----
  double _w = 0, _h = 0, _u = 1;
  double _insetT = 0, _insetB = 0, _insetL = 0, _insetR = 0;
  double _top = 0, _ground = 0, _left = 0, _right = 0, _mouth = 120, _basketH = 70, _basketY = 0, _rimY = 0;

  // ---- the round ----
  CatchPhase _phase = CatchPhase.idle;
  int _waveIndex = -1, _rain = 1;
  CatchWave? _wave;
  List<CatchFruit> _fruits = const [];
  final Set<int> _picks = {};
  final Set<String> _settled = {};
  double _time = 0, _phaseT = 0, _phaseLen = 1, _messageT = 0, _slowT = 0, _freeze = 0;
  int _lives = kCatchLives, _combo = 0, _bestCombo = 0, _points = 0, _hits = 0, _tries = 0, _got = 0, _want = 0;
  bool _sent = false, _clean = true, _long = false;
  CatchFruit? _shown;
  CatchMessage? _message;
  bool reduced = false;

  // the basket
  double _x = -1, _v = 0, _aim = 0, _wide = 1, _lean = 0, _squash = 0, _squashV = 0, _hurt = 0;
  bool _pulled = false;
  Offset? _lastPointer;

  /// A screen reader's choice: the basket goes under this value and lets the others by (-1: lets everything by).
  int? _chase;

  TextPainter? _banner;
  double _shakeT = 0;

  // ---- what the view and the tests read ----
  CatchPhase get phase => _phase;
  int get waveIndex => _waveIndex;

  /// 1, or 2 when what was missed rains once more.
  int get rain => _rain;
  CatchWave? get wave => _wave;
  List<CatchFruit> get fruits => _fruits;
  int get lives => _lives;
  int get combo => _combo;
  int get points => _points;
  double get basketX => _x;
  double get lean => _lean;

  /// The width a fruit's middle must fall in.
  double get mouth => _mouth * _wide;
  double get rimY => _rimY;
  double get groundY => _ground;
  Rect get field => Rect.fromLTRB(_left, _top, _right, _ground);
  int get particleCount => _alive;
  int get starCount => _extras.where((e) => e.on).length;
  bool get slowed => _slowT > 0;

  /// Everything that moves now, the particles aside.
  int get liveEntities => _fruits.where((f) => f.inAir || f.state == CatchFruitState.caught || f.state == CatchFruitState.tossed).length + starCount + 1;

  /// Seconds one fruit takes from the sky to the rim.
  double get fallTime => math.max(
      2.4,
      _baseFall /
          catchPace(math.max(0, _waveIndex), speed: session.settings.speed, slow: reduced) *
          (_long ? 1.18 : 1) *
          (_rain > 1 ? 0.94 : 1));

  @override
  Color backgroundColor() => look.paper.withValues(alpha: 0);

  /// Reduce motion, from the host.
  void setReduced(bool v) {
    if (reduced == v) return;
    reduced = v;
    if (!v) return;
    for (final b in _bits) {
      b.on = false;
    }
    _alive = 0;
    _shakeT = _lean = _squash = _squashV = _freeze = 0;
  }

  /// The room the widgets take around the play field.
  void setInsets({required double top, required double bottom, double left = 0, double right = 0}) {
    if (top == _insetT && bottom == _insetB && left == _insetL && right == _insetR) return;
    _insetT = top;
    _insetB = bottom;
    _insetL = left;
    _insetR = right;
    if (_w > 0) _layout(props: false);
  }

  /// Puts the basket at [x], at rest (a test).
  void moveTo(double x) {
    _x = _aim = x.clamp(_minX, _maxX);
    _v = 0;
    _pulled = false;
  }

  /// A screen reader chose [value]: the basket waits for it.
  void chase(int value) => _chase = value;

  @override
  void resumeEngine() {
    super.resumeEngine();
    _stale = _props != null;
  }

  // ───────────────────────────────────────────────────────────────────────────
  //  Layout
  // ───────────────────────────────────────────────────────────────────────────

  double get _minX => _left + _mouth * _wide / 2;
  double get _maxX => math.max(_minX, _right - _mouth * _wide / 2);

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (size.x == _w && size.y == _h && _props != null) return;
    _w = size.x;
    _h = size.y;
    if (_w > 0 && _h > 0) _layout(props: true);
  }

  void _layout({required bool props}) {
    final oldW = _right - _left, share = oldW > 0 && _x >= 0 ? (_x - _left) / oldW : 0.5;
    final oldLeft = _left, oldMouth = _mouth, oldTop = _top, oldDrop = _ground - _top;
    _u = (math.min(_w, _h) / 400).clamp(0.74, _w >= 900 ? 1.4 : 1.15);
    // a very wide window plays in its middle, so the basket can reach everything
    final side = math.max(0.0, (_w - _insetL - _insetR - 1000) / 2);
    _left = _insetL + side + 6;
    _right = math.max(_left + 160, _w - _insetR - side - 6);
    _top = math.min(_insetT, _h * 0.55);
    _ground = _h - _insetB;
    _mouth = math.min(122 * _u, (_right - _left) * 0.4);
    _basketH = catchBasketHeight(_mouth);
    _basketY = _ground - _basketH / 2;
    _rimY = _basketY - catchRim(_mouth);
    _x = (_left + share * (_right - _left)).clamp(_minX, _maxX);
    // a card that changes its height must not let go of the finger
    if (!_pulled) _aim = _x;
    if (props || _mouth != oldMouth) _drawProps();
    if (_fruits.isEmpty) return;
    if (props || _words == null) _drawWords();
    // what is in the air keeps its place in the field
    for (final f in _fruits) {
      final lo = _left + f.w / 2, hi = math.max(lo, _right - f.w / 2);
      final k = oldW > 0 ? (_right - _left) / oldW : 1.0;
      f.baseX = (_left + (f.baseX - oldLeft) * k).clamp(lo, hi);
      f.x = (_left + (f.x - oldLeft) * k).clamp(lo, hi);
      f.amp = math.min(f.amp, math.min(f.baseX - lo, hi - f.baseX));
      if (oldDrop > 0) f.y = _top + (f.y - oldTop) * (_ground - _top) / oldDrop;
    }
  }

  void _drawProps() {
    _props?.dispose();
    _props = CatchSheet.build(catchPropCells(look, _mouth, _u), dpr: dpr);
  }

  TextPainter _text(String s, double size, Color c, {double? maxWidth, int? maxLines, List<Shadow>? shadows}) => TextPainter(
        text: TextSpan(text: s, style: appText(size, w: FontWeight.w800, c: c, h: 1.3).copyWith(shadows: shadows)),
        textAlign: TextAlign.center,
        textDirection: textIsRtl(s) ? TextDirection.rtl : TextDirection.ltr,
        maxLines: maxLines,
        ellipsis: maxLines == null ? null : '…',
      )..layout(maxWidth: maxWidth ?? double.infinity);

  /// Lays out and draws the wave's words: once, when it starts (and when the size changes).
  void _drawWords() {
    final most = math.min((_right - _left) * 0.56, 230 * _u);
    final scale = textScale.clamp(1.0, 1.3);
    final painters = <TextPainter>[];
    final cells = <CatchCell>[];
    for (var i = 0; i < _fruits.length; i++) {
      final f = _fruits[i];
      var size = 20.0 * _u.clamp(0.85, 1.3) * scale;
      var tp = _text(f.option.text, size, look.inkOn(f.color), maxWidth: most - 36 * _u, maxLines: 3);
      while ((tp.didExceedMaxLines || tp.height > 78 * _u) && size > 12) {
        tp.dispose();
        size -= 1.5;
        tp = _text(f.option.text, size, look.inkOn(f.color), maxWidth: most - 36 * _u, maxLines: 3);
      }
      painters.add(tp);
      f.h = math.max(64 * _u, tp.height + 28 * _u);
      f.w = math.max(f.h * 1.14, tp.width + 44 * _u);
      f.cell = i;
      cells.add(catchFruitCell(look, f.color, tp, f.w, f.h));
    }
    _words?.dispose();
    _words = CatchSheet.build(cells, dpr: dpr);
    for (final tp in painters) {
      tp.dispose();
    }
  }

  // ───────────────────────────────────────────────────────────────────────────
  //  The frame
  // ───────────────────────────────────────────────────────────────────────────

  @override
  void step(double dt) {
    if (_w <= 0) return;
    if (dt > 0.05) dt = 0.05;
    if (_stale) {
      _stale = false;
      _drawProps();
      if (_fruits.isNotEmpty) _drawWords();
    }
    final over = _phase == CatchPhase.won || _phase == CatchPhase.lost;
    if (session.finished && !over) {
      _phase = CatchPhase.stopped;
      _drain();
      return;
    }
    if (!over && (!session.started || session.paused)) {
      _drain();
      return;
    }
    _time += dt;
    _ambient(dt);
    // a right catch stops the world for a blink: the hit is felt
    if (_freeze > 0) {
      _freeze -= dt;
      _steer(dt);
      return;
    }
    _phaseT += dt;
    // a press means something in a lesson only: an old one must not skip the next
    final pressed = input.take(GameAction.fire) + input.take(GameAction.confirm) > 0;
    _steer(dt);
    switch (_phase) {
      case CatchPhase.idle:
        _nextWave();
      case CatchPhase.read:
        _moveFruits(dt);
        if (_phaseT >= _phaseLen) _startRain();
      case CatchPhase.play:
        _moveFruits(dt);
        _moveExtras(dt);
        if (_phase == CatchPhase.play && !_raining) _rainOver();
      case CatchPhase.outro:
        _moveFruits(dt);
        _moveExtras(dt);
        if (_phaseT >= _phaseLen) _nextWave();
      case CatchPhase.lesson:
        _moveFruits(dt);
        if (_phaseT >= _phaseLen || (pressed && _phaseT > 0.45)) _afterLesson();
      case CatchPhase.finale:
        _moveExtras(dt);
        if (_phaseT >= _phaseLen) _win();
      case CatchPhase.won:
      case CatchPhase.lost:
        _moveFruits(dt);
        if (_phaseT >= _endLen && !session.finished) session.finish(_phase == CatchPhase.won ? 'done' : 'lives');
      case CatchPhase.stopped:
        break;
    }
  }

  /// A held round reads no input: what was pressed meanwhile is dropped.
  void _drain() {
    input.takeDrag();
    input.take(GameAction.fire);
    input.take(GameAction.confirm);
    _lastPointer = input.pointer;
  }

  void _ambient(double dt) {
    var alive = 0;
    for (var i = 0; i < _maxBits; i++) {
      final b = _bits[i];
      if (!b.on) continue;
      b.age += dt;
      if (b.age >= b.life) {
        b.on = false;
        continue;
      }
      alive++;
      b.vy += b.g * dt;
      b.x += b.vx * dt;
      b.y += b.vy * dt;
    }
    _alive = alive;
    for (var i = 0; i < _pops.length; i++) {
      final p = _pops[i];
      if (!p.on) continue;
      p.age += dt;
      if (!reduced) p.y -= 52 * _u * dt * (1 - p.age).clamp(0.2, 1.0);
      if (p.age >= 1) {
        p.on = false;
        p.tp?.dispose();
        p.tp = null;
      }
    }
    if (_shakeT > 0) _shakeT = math.max(0, _shakeT - dt);
    if (_hurt > 0) _hurt = math.max(0, _hurt - dt);
    if (_slowT > 0 && _phase == CatchPhase.play) _slowT = math.max(0, _slowT - dt);
    if (_messageT > 0) {
      _messageT -= dt;
      if (_messageT <= 0 && _message != null && !_message!.holds) {
        _message = null;
        _pushHud();
      }
    }
    // the basket grows and shrinks, it does not jump
    final want = _combo >= kCatchHotFrom || _phase == CatchPhase.finale ? 1.28 : 1.0;
    _wide += (want - _wide) * math.min(1.0, dt * 9);
    if (reduced) {
      _squash = 0;
    } else {
      // a damped spring: the basket gives under a catch and comes back
      _squashV += (-340 * _squash - 17 * _squashV) * dt;
      _squash += _squashV * dt;
    }
  }

  // ---- the basket ----

  void _steer(double dt) {
    input.takeDrag();
    final p = input.pointer;
    if (p != _lastPointer) {
      if (p != null) {
        _aim = p.dx;
        _pulled = true;
        _chase = null;
      }
      _lastPointer = p;
    }
    final axis = input.axis.dx;
    if (axis != 0) {
      _pulled = false;
      _chase = null;
    }
    final chased = _chaseX();
    if (chased != null) {
      _aim = chased;
      _pulled = true;
    }
    final top = math.max(900 * _u, (_right - _left) * 1.5);
    // small steps: the spring is stiff and a slow phone's frame is long
    final n = (dt / 0.009).ceil(), h = dt / math.max(1, n);
    for (var i = 0; i < n; i++) {
      if (_pulled) {
        const om = 25.0, damp = 0.82;
        _v += (om * om * (_aim.clamp(_minX, _maxX) - _x) - 2 * damp * om * _v) * h;
      } else if (axis != 0) {
        // a turn bites harder than a start
        _v += axis * (axis * _v < 0 ? 7.5 : 4.4) * top * h;
        _v = _v.clamp(-top * 0.82, top * 0.82);
      } else {
        _v *= math.max(0.0, 1 - 11 * h);
      }
      _v = _v.clamp(-top * 2.6, top * 2.6);
      _x += _v * h;
      if (_x < _minX) {
        _x = _minX;
        if (_v < 0) _v = 0;
      } else if (_x > _maxX) {
        _x = _maxX;
        if (_v > 0) _v = 0;
      }
    }
    if (reduced) {
      _lean = 0;
    } else {
      _lean += ((_v / top).clamp(-1.0, 1.0) * 0.2 - _lean) * math.min(1.0, dt * 13);
    }
  }

  double? _chaseX() {
    final c = _chase;
    if (c == null) return null;
    for (var i = 0; i < _fruits.length; i++) {
      final f = _fruits[i];
      if (f.option.value == c && f.inAir && f.y > _top) return f.x;
    }
    return null;
  }

  // ---- the waves ----

  /// The learner hid this question: the sky clears and the next one comes, with no answer and no lost heart.
  void leave() {
    if (_wave == null) return;
    if (_phase == CatchPhase.lesson) {
      _phaseLen = 0;
      return;
    }
    if (_phase != CatchPhase.read && _phase != CatchPhase.play) return;
    _sent = true;
    _picks.clear();
    _fadeRest();
    for (var i = 0; i < _maxExtras; i++) {
      _extras[i].on = false;
    }
    _message = null;
    _phase = CatchPhase.outro;
    _phaseT = 0;
    _phaseLen = 0.45;
    _pushHud();
  }

  void _nextWave() {
    if (plan != null) session.replan(waves, _waveIndex + 1, (w) => w.item, plan!);
    for (var k = _waveIndex + 1; k < waves.length; k++) {
      final w = waves[k];
      final options = [for (final o in w.options) if (w.mode != CatchMode.sort || !_settled.contains(w.unitOf(o))) o];
      // every word of this group was already caught as something else
      if (!options.any((o) => o.correct)) continue;
      _startWave(k, w, options);
      return;
    }
    _endRound();
  }

  void _startWave(int k, CatchWave w, List<CatchOption> options) {
    _waveIndex = k;
    _wave = w;
    session.show(w.item);
    _rain = 1;
    _picks.clear();
    _sent = false;
    _clean = true;
    _got = 0;
    _want = options.where((o) => o.correct).length;
    _shown = null;
    _chase = null;
    _slowT = 0;
    _message = null;
    final shift = _rng.nextInt(look.fruits.length);
    _fruits = [for (var i = 0; i < options.length; i++) CatchFruit(options[i], (i + shift) % look.fruits.length)];
    _long = options.any((o) => o.text.length > 14);
    _drawWords();
    _banner?.dispose();
    _banner = _text(labels.wave(k + 1), 34 * _u, look.onSky);
    _phase = CatchPhase.read;
    _phaseT = 0;
    _phaseLen = catchReadTime(w);
    _pushHud();
    onCue?.call(CatchCue.wave);
  }

  /// Puts every fruit that is still to catch (and the wrong ones left) back in the sky, in a new order.
  void _startRain() {
    _phase = CatchPhase.play;
    _phaseT = 0;
    final tier = catchTier(_waveIndex);
    final left = [for (final f in _fruits) if (!_taken(f)) f]..shuffle(_rng);
    // a question's right answer is not the first thing to fall: there is something to choose from
    if (_wave!.mode == CatchMode.one && left.length > 2 && left.first.correct) {
      left.insert(1 + _rng.nextInt(left.length - 1), left.removeAt(0));
    }
    final beat = fallTime / (2.5 + 0.35 * tier);
    var at = 0.0, last = _x;
    for (var i = 0; i < left.length; i++) {
      final f = left[i];
      f
        ..state = CatchFruitState.waiting
        ..delay = at
        ..bounced = false
        ..t = 0
        ..rot = 0
        ..spin = 0
        ..phase = _rng.nextDouble() * 6.28
        ..rate = tier >= 2 ? 0.92 + _rng.nextDouble() * 0.2 : 1
        ..freq = tier >= 3 ? 1.7 : 1.25;
      final lo = _left + f.w / 2, hi = math.max(lo, _right - f.w / 2);
      // far enough from the one before to make the basket move, never out of reach
      var x = lo + _rng.nextDouble() * (hi - lo);
      for (var k = 0; k < 8 && ((x - last).abs() < (hi - lo) * 0.28 || (x - last).abs() > (hi - lo) * 0.85); k++) {
        x = lo + _rng.nextDouble() * (hi - lo);
      }
      last = x;
      f
        ..amp = reduced || tier == 0 ? 0 : math.min(math.min(x - lo, hi - x), (tier >= 3 ? 46 : 18) * _u)
        ..baseX = x
        ..x = x
        ..y = _top - f.h * 0.6;
      // pairs from tier 2 on: two nearly together, on two sides
      at += tier >= 2 ? beat * (i.isOdd ? 1.35 : 0.62) : beat;
    }
    // the extras between them
    final stars = tier == 0 ? 0 : tier + 1;
    for (var i = 0; i < _maxExtras; i++) {
      _extras[i].on = false;
      if (i < stars) _dropExtra(_extras[i], _rng.nextDouble() * at, tier >= 2 && i == 0 && _rain == 1 ? 1 : 0);
    }
    _pushHud();
  }

  /// Caught already, right or wrong: it falls no more.
  bool _taken(CatchFruit f) => switch (_wave!.mode) {
        CatchMode.one => false,
        CatchMode.many => _picks.contains(f.option.value),
        CatchMode.sort => _settled.contains(_wave!.unitOf(f.option)),
      };

  void _dropExtra(_Extra e, double delay, int kind) {
    e
      ..on = true
      ..kind = kind
      ..delay = delay
      ..x = _left + 24 * _u + _rng.nextDouble() * math.max(1, _right - _left - 48 * _u)
      ..y = _top - 10 * _u
      ..phase = _rng.nextDouble() * 6.28
      ..vy = (_rimY - _top) / fallTime * (1.15 + _rng.nextDouble() * 0.3) * (_phase == CatchPhase.finale ? 1.9 : 1);
  }

  bool get _raining {
    for (var i = 0; i < _fruits.length; i++) {
      switch (_fruits[i].state) {
        case CatchFruitState.waiting:
        case CatchFruitState.fall:
        case CatchFruitState.loose:
        case CatchFruitState.caught:
        case CatchFruitState.tossed:
          return true;
        default:
          break;
      }
    }
    return false;
  }

  void _moveFruits(double dt) {
    final slow = _slowT > 0 ? 0.5 : 1.0;
    final speed = (_rimY - _top) / fallTime;
    final playing = _phase == CatchPhase.play;
    for (var i = 0; i < _fruits.length; i++) {
      final f = _fruits[i];
      switch (f.state) {
        case CatchFruitState.waiting:
          if (!playing) break;
          f.delay -= dt * slow;
          if (f.delay <= 0) f.state = CatchFruitState.fall;
        case CatchFruitState.fall:
          f.t += dt * slow;
          final before = f.y + f.h * 0.2;
          f.y += speed * f.rate * slow * dt;
          f.x = f.baseX + (f.amp == 0 ? 0 : math.sin(f.t * f.freq + f.phase) * f.amp);
          f.rot = reduced ? 0 : math.sin(f.t * 1.6 + f.phase) * 0.07;
          _meet(f, before);
        case CatchFruitState.loose:
          final before = f.y + f.h * 0.2;
          f.vy += 900 * _u * dt;
          f.x += f.vx * dt;
          f.y += f.vy * dt;
          f.rot += f.spin * dt;
          final lo = _left + f.w / 2, hi = math.max(lo, _right - f.w / 2);
          if (f.x < lo || f.x > hi) {
            f.x = f.x.clamp(lo, hi);
            f.vx = -f.vx * 0.6;
          }
          if (f.vy > 0) _meet(f, before);
        case CatchFruitState.caught:
          f.t += dt;
          if (f.t >= 0.2) {
            f.state = CatchFruitState.gone;
            _pile[_piled % _pile.length] = f.color;
            _piled++;
          }
        case CatchFruitState.tossed:
          // a wrong one is thrown back out
          f.t += dt;
          if (!reduced) f.vy += 1250 * _u * dt;
          f.x += f.vx * dt;
          f.y += f.vy * dt;
          f.rot += f.spin * dt;
          if (f.t >= 0.85) f.state = CatchFruitState.gone;
        case CatchFruitState.fade:
          f.t += dt;
          if (f.t >= 0.3) f.state = CatchFruitState.gone;
        case CatchFruitState.landed:
        case CatchFruitState.reveal:
          f.t += dt;
        case CatchFruitState.gone:
          break;
      }
    }
  }

  /// Does [f] cross the rim this frame, and where?
  void _meet(CatchFruit f, double before) {
    if (_phase != CatchPhase.play) return;
    final now = f.y + f.h * 0.2;
    if (before < _rimY && now >= _rimY) {
      final d = (f.x - _x).abs(), half = _mouth * _wide / 2, c = _chase;
      if (c != null ? f.option.value == c : d <= half + 5 * _u) {
        _catch(f);
        return;
      }
      if (c == null && !f.bounced && d <= half + f.w * 0.3 + 8 * _u) {
        _clip(f);
        return;
      }
    }
    if (f.y + f.h / 2 >= _ground + 4 * _u) _land(f);
  }

  /// It clipped the rim: one bounce, still to be had.
  void _clip(CatchFruit f) {
    final side = f.x >= _x ? 1.0 : -1.0;
    f
      ..bounced = true
      ..state = CatchFruitState.loose
      ..vx = side * 95 * _u + _v * 0.12
      ..vy = -430 * _u
      ..spin = reduced ? 0 : side * 1.3;
    if (!reduced) _lean = side * 0.16;
    _burst(f.x - side * f.w * 0.3, _rimY, _rPaper, n: 8, speed: 190);
    _pop(labels.close, f.x, f.y - f.h * 0.9, look.onSky, size: 18);
    onCue?.call(CatchCue.rim);
  }

  void _land(CatchFruit f) {
    f
      ..state = CatchFruitState.landed
      ..t = 0
      ..y = _ground - f.h / 2;
    _burst(f.x, _ground, _rPaper, n: 6, speed: 120, up: true);
    if (!f.correct) return;
    _clean = false;
    if (_combo > 0) {
      _combo = 0;
      _pushHud();
    }
  }

  void _catch(CatchFruit f) {
    final w = _wave!;
    // a screen reader's basket lets the rest by until the next choice
    if (_chase != null) _chase = -1;
    if (w.mode == CatchMode.many) {
      _picks.add(f.option.value);
    } else {
      if (session.answer(w.item, w.answerOf(f.option)) == null) return;
      if (w.mode == CatchMode.sort) _settled.add(w.unitOf(f.option));
    }
    _tries++;
    if (!f.correct) {
      _wrong(f, w);
      return;
    }
    _hits++;
    _got++;
    _combo++;
    if (_combo > _bestCombo) _bestCombo = _combo;
    final gain = kCatchPoints * catchMultiplier(_combo);
    _points += gain;
    f
      ..state = CatchFruitState.caught
      ..t = 0
      ..fromX = f.x - _x
      ..fromY = f.y;
    if (!reduced) {
      _squashV += 5.2;
      _freeze = 0.045;
    }
    _burst(_x, _rimY, _rGold, n: 16 + 4 * math.min(_combo, 5), speed: 420, up: true);
    _burst(_x, _rimY, _rFruit + f.color, n: 10, speed: 340, up: true, bars: true);
    _ringAt(_x, _rimY, _rGold);
    _pop('+${labels.number(gain)}', _x, _rimY - 44 * _u, look.gold, size: 26);
    if (_combo >= 2) _pop(labels.combo(_combo), _x, _rimY - 82 * _u, look.onSky, size: 20);
    if (_combo == kCatchHotFrom) onCue?.call(CatchCue.hot);
    if (_got >= _want) {
      _clear(gain);
    } else {
      onCue?.call(w.mode == CatchMode.many ? CatchCue.pick : CatchCue.right);
      _pushHud();
    }
  }

  void _fadeRest({CatchFruit? keep}) {
    for (final f in _fruits) {
      if (identical(f, keep)) continue;
      if (f.state == CatchFruitState.waiting) f.state = CatchFruitState.gone;
      if (f.inAir) {
        f
          ..state = CatchFruitState.fade
          ..t = 0;
      }
    }
  }

  /// Everything the wave asked for is in the basket.
  void _clear(int gain) {
    final w = _wave!;
    _sendPicks();
    final perfect = w.mode != CatchMode.one && _clean;
    if (perfect) _points += kCatchPerfectPoints;
    _fadeRest();
    _say(CatchMessage(perfect ? CatchSaid.perfect : CatchSaid.right, points: perfect ? kCatchPerfectPoints : gain), 1.1);
    _phase = CatchPhase.outro;
    _phaseT = 0;
    _phaseLen = 1.15;
    onCue?.call(CatchCue.clear);
    _pushHud();
  }

  void _wrong(CatchFruit f, CatchWave w) {
    _clean = false;
    final side = f.x >= _x ? 1.0 : -1.0;
    f
      ..state = CatchFruitState.tossed
      ..t = 0
      ..vx = reduced ? 0 : side * 210 * _u
      ..vy = reduced ? 0 : -560 * _u
      ..spin = reduced ? 0 : side * 1.6;
    _hurt = 0.5;
    if (!reduced) _squashV += 3;
    _burst(_x, _rimY, _rDanger, n: 14, speed: 280, up: true);
    onCue?.call(CatchCue.wrong);
    _loseLife();
    if (w.mode == CatchMode.one || _lives == 0) {
      _sendPicks();
      _teach(CatchMessage(CatchSaid.wrong, word: f.option.text, answer: w.mode == CatchMode.sort ? f.option.note : _rightOnes(), explain: w.explain));
      return;
    }
    _say(CatchMessage(CatchSaid.fix, word: f.option.text, answer: f.option.note), 2.2);
    _pushHud();
  }

  /// The rain is over and something it asked for was not caught: it rains once more, then it is shown.
  void _rainOver() {
    if (_rain == 1) {
      _rain = 2;
      _say(const CatchMessage(CatchSaid.again), 1.6);
      onCue?.call(CatchCue.again);
      _phase = CatchPhase.read;
      _phaseT = 0;
      _phaseLen = 0.8;
      _pushHud();
      return;
    }
    _tries += _want - _got;
    _sendPicks();
    onCue?.call(CatchCue.missed);
    _loseLife();
    _teach(CatchMessage(CatchSaid.missed, answer: _rightOnes(), explain: _wave!.explain));
  }

  /// The right ones that are not in the basket.
  String _rightOnes() => [for (final f in _fruits) if (f.correct && !_taken(f)) f.option.text].join(' · ');

  /// The round waits: what was right is shown, large.
  void _teach(CatchMessage m) {
    if (_wave!.mode == CatchMode.one) {
      for (final f in _fruits) {
        if (!f.correct) continue;
        final seen = f.inAir;
        _shown = f
          ..fromX = seen ? f.x : (_left + _right) / 2
          ..fromY = seen ? f.y : _top
          ..state = CatchFruitState.reveal
          ..rot = 0
          ..t = 0;
      }
    }
    _fadeRest(keep: _shown);
    for (var i = 0; i < _maxExtras; i++) {
      _extras[i].on = false;
    }
    _message = m;
    _phase = CatchPhase.lesson;
    _phaseT = 0;
    _phaseLen = (3.2 + 0.035 * (m.explain.length + m.answer.length)).clamp(3.2, 8.0);
    _pushHud();
  }

  void _afterLesson() {
    _message = null;
    _shown?.state = CatchFruitState.gone;
    _shown = null;
    if (_lives > 0) {
      _nextWave();
      return;
    }
    _phase = CatchPhase.lost;
    _phaseT = 0;
    onCue?.call(CatchCue.lost);
    _pushHud(outcome: CatchOutcome.lost);
  }

  /// The one answer of a `many` wave.
  void _sendPicks() {
    final w = _wave;
    if (w == null || w.mode != CatchMode.many || _sent) return;
    _sent = true;
    session.answer(w.item, w.picksAnswer(_picks));
  }

  void _loseLife() {
    _combo = 0;
    if (_lives <= 0) return;
    _lives--;
    session.loseLife();
    if (!reduced && !quiet) _shakeT = 0.28;
  }

  void _endRound() {
    _fruits = const [];
    _wave = null;
    _message = null;
    if (waves.isEmpty) {
      _phase = CatchPhase.stopped;
      session.finish('done');
      return;
    }
    // the star rain: the last answer is in, so it costs no graded time; not when the clock is about to end the round
    if (reduced || _hits == 0 || (session.hasTimer && session.remainingS < 9)) {
      _win();
      return;
    }
    _phase = CatchPhase.finale;
    _phaseT = 0;
    _phaseLen = _finaleLen;
    for (var i = 0; i < _maxExtras; i++) {
      _dropExtra(_extras[i], i * 0.22, 0);
    }
    _banner?.dispose();
    _banner = _text(labels.finale, 34 * _u, look.onSky);
    _pushHud();
    onCue?.call(CatchCue.hot);
  }

  void _win() {
    _phase = CatchPhase.won;
    _phaseT = 0;
    for (var i = 0; i < _maxExtras; i++) {
      _extras[i].on = false;
    }
    for (var i = 0; i < 5; i++) {
      _burst(_left + (_right - _left) * (0.1 + 0.2 * i), _top + (_ground - _top) * 0.2, i.isEven ? _rGold : _rFruit + i % look.fruits.length, n: 18, speed: 380, bars: true);
    }
    onCue?.call(CatchCue.won);
    _pushHud(outcome: CatchOutcome.won);
  }

  void _moveExtras(double dt) {
    final slow = _slowT > 0 ? 0.5 : 1.0;
    for (var i = 0; i < _maxExtras; i++) {
      final e = _extras[i];
      if (!e.on) continue;
      if (e.delay > 0) {
        e.delay -= dt;
        continue;
      }
      final before = e.y;
      e.y += e.vy * slow * dt;
      if (before < _rimY && e.y >= _rimY && (e.x - _x).abs() <= _mouth * _wide / 2 + 10 * _u) {
        e.on = false;
        _takeExtra(e);
      } else if (e.y > _ground) {
        e.on = false;
      }
      if (!e.on && _phase == CatchPhase.finale && _phaseT < _phaseLen - 1.6) _dropExtra(e, _rng.nextDouble() * 0.15, 0);
    }
  }

  void _takeExtra(_Extra e) {
    if (e.kind == 1) {
      _slowT = 3.5;
      _pop(labels.slow, _x, _rimY - 44 * _u, look.onSky, size: 22);
      onCue?.call(CatchCue.clock);
    } else {
      _points += kCatchStarPoints;
      _pop('+${labels.number(kCatchStarPoints)}', _x, _rimY - 36 * _u, look.gold, size: 20);
      onCue?.call(CatchCue.star);
    }
    if (!reduced) _squashV += 1.6;
    _burst(_x, _rimY, _rGold, n: 8, speed: 260, up: true);
    _pushHud();
  }

  void _say(CatchMessage m, double seconds) {
    _message = m;
    _messageT = seconds;
  }

  void _pushHud({CatchOutcome? outcome}) {
    final w = _wave;
    hud.value = CatchHud(
      lives: _lives,
      maxLives: maxLives,
      points: _points,
      combo: _combo,
      bestCombo: _bestCombo,
      wave: _waveIndex + 1,
      waves: waves.length,
      mode: w?.mode ?? CatchMode.one,
      prompt: w?.prompt ?? hud.value.prompt,
      target: w?.target ?? '',
      got: _got,
      want: _want,
      hits: _hits,
      tries: _tries,
      finale: _phase == CatchPhase.finale,
      options: w == null || _phase != CatchPhase.play ? const [] : [for (final f in _fruits) if (!_taken(f)) f.option],
      message: _message,
      outcome: outcome ?? hud.value.outcome,
    );
  }

  // ---- effects ----

  void _burst(double x, double y, int ramp, {required int n, required double speed, bool up = false, bool bars = false}) {
    if (reduced) return;
    for (var i = 0; i < n; i++) {
      final b = _bits[_bitAt];
      _bitAt = (_bitAt + 1) % _maxBits;
      final a = up ? -math.pi * (0.08 + 0.84 * _rng.nextDouble()) : _rng.nextDouble() * 2 * math.pi;
      final v = speed * _u * (0.4 + 0.6 * _rng.nextDouble());
      b
        ..on = true
        ..kind = bars && i.isOdd ? 2 : 0
        ..ramp = ramp
        // it starts a little out, so the burst is open from its first frame
        ..x = x + math.cos(a) * v * 0.07
        ..y = y + math.sin(a) * v * 0.07
        ..vx = math.cos(a) * v
        ..vy = math.sin(a) * v
        ..g = 620 * _u
        ..age = 0
        ..life = 0.45 + 0.4 * _rng.nextDouble()
        ..size = (2.4 + 3.4 * _rng.nextDouble()) * _u;
    }
  }

  void _ringAt(double x, double y, int ramp) {
    if (reduced) return;
    final b = _bits[_bitAt];
    _bitAt = (_bitAt + 1) % _maxBits;
    b
      ..on = true
      ..kind = 1
      ..ramp = ramp
      ..x = x
      ..y = y
      ..vx = 0
      ..vy = 0
      ..g = 0
      ..age = 0
      ..life = 0.45
      ..size = _mouth * _wide * 0.5;
  }

  void _pop(String s, double x, double y, Color c, {required double size}) {
    var slot = _pops[0];
    for (final p in _pops) {
      if (!p.on) {
        slot = p;
        break;
      }
      if (p.age > slot.age) slot = p;
    }
    slot.tp?.dispose();
    // the sky's other tone behind it, so it reads on every scene; gold on a light sky is deepened
    final dark = look.onSky == look.paper;
    final tp = _text(s, size * _u, c == look.gold && !dark ? Color.lerp(look.gold, look.ink, 0.5)! : c,
        shadows: [Shadow(color: (dark ? look.ink : look.paper).withValues(alpha: 0.6), blurRadius: 5)]);
    slot
      ..on = true
      ..age = 0
      ..tp = tp
      ..x = x.clamp(_left + tp.width / 2, math.max(_left + tp.width / 2, _right - tp.width / 2))
      ..y = y;
  }

  // ───────────────────────────────────────────────────────────────────────────
  //  Drawing
  // ───────────────────────────────────────────────────────────────────────────

  static int _step(double a) => (a.clamp(0.0, 1.0) * kCatchRamp).round();

  void _sprite(Canvas canvas, CatchSheet sheet, int cell, double x, double y, {double sx = 1, double? sy, double alpha = 1}) {
    final s = sheet.sizes[cell];
    _img.color = _ramps[_rPaper][_step(alpha)];
    canvas.drawImageRect(sheet.image, sheet.src[cell], Rect.fromCenter(center: Offset(x, y), width: s.width * sx, height: s.height * (sy ?? sx)), _img);
  }

  void _fruit(Canvas canvas, CatchFruit f, double x, double y, {double scale = 1, double? sy, double alpha = 1}) {
    if (f.rot == 0) {
      _sprite(canvas, _words!, f.cell, x, y, sx: scale, sy: sy, alpha: alpha);
      return;
    }
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(f.rot);
    _sprite(canvas, _words!, f.cell, 0, 0, sx: scale, sy: sy, alpha: alpha);
    canvas.restore();
  }

  @override
  void paint(Canvas canvas) {
    final props = _props;
    if (props == null) return;
    canvas.save();
    if (_shakeT > 0) canvas.translate(math.sin(_shakeT * 70) * 7 * _u * _shakeT / 0.28, 0);
    _paintBanner(canvas);
    // the things in the sky
    for (var i = 0; i < _maxExtras; i++) {
      final e = _extras[i];
      if (!e.on || e.delay > 0) continue;
      final turn = reduced || e.kind == 1 ? 1.0 : 0.7 + 0.3 * math.cos(_time * 3 + e.phase).abs();
      _sprite(canvas, props, e.kind == 1 ? CatchProp.clock : CatchProp.star, e.x, e.y, sx: turn, sy: 1, alpha: (e.y - _top) / (18 * _u) + 0.5);
    }
    for (var i = 0; i < _fruits.length; i++) {
      final f = _fruits[i];
      switch (f.state) {
        case CatchFruitState.fall:
        case CatchFruitState.loose:
          _shadow(canvas, f.x, f.w * 0.7, (f.y - _top) / (_ground - _top));
          // it comes out from behind the question card
          _fruit(canvas, f, f.x, f.y, alpha: (f.y - _top + f.h * 0.6) / (f.h * 0.6));
        case CatchFruitState.landed:
          final k = (1 - f.t / 0.35).clamp(0.0, 1.0);
          if (k > 0) _fruit(canvas, f, f.x, f.y + f.h * 0.2 * (1 - k), scale: reduced ? 1 : 1 + (1 - k) * 0.2, sy: reduced ? 1 : 0.55 + 0.45 * k, alpha: k);
        case CatchFruitState.fade:
          _fruit(canvas, f, f.x, f.y, scale: reduced ? 1 : 1 - f.t * 0.8, alpha: 1 - f.t / 0.3);
        default:
          break;
      }
    }
    _paintBasket(canvas, props);
    for (var i = 0; i < _fruits.length; i++) {
      final f = _fruits[i];
      if (f.state != CatchFruitState.tossed) continue;
      final a = (0.85 - f.t) / 0.25;
      _fruit(canvas, f, f.x, f.y, scale: 0.9, alpha: a);
      _sprite(canvas, props, CatchProp.cross, f.x + f.w * 0.4, f.y - f.h * 0.42, sx: 1.2, alpha: a);
    }
    _paintShown(canvas, props);
    _paintBits(canvas);
    _paintPops(canvas);
    canvas.restore();
  }

  void _paintPops(Canvas canvas) {
    for (var i = 0; i < _pops.length; i++) {
      final p = _pops[i];
      final tp = p.tp;
      if (!p.on || tp == null) continue;
      var k = 1.0;
      if (!reduced) {
        k = p.age < 0.16 ? 0.6 + 0.5 * p.age / 0.16 : math.max(1.0, 1.1 - (p.age - 0.16));
        if (p.age > 0.8) k *= ((1 - p.age) * 5).clamp(0.0, 1.0);
      }
      canvas.save();
      canvas.translate(p.x, p.y);
      canvas.scale(k);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
  }

  /// Where it will land: the player reads the place from it.
  void _shadow(Canvas canvas, double x, double w, double k) {
    k = k.clamp(0.0, 1.0);
    _p.color = _shade[_step(0.35 + 0.65 * k)];
    canvas.drawOval(Rect.fromCenter(center: Offset(x, _ground + 2 * _u), width: w * (0.45 + 0.55 * k), height: 9 * _u), _p);
  }

  void _paintBanner(Canvas canvas) {
    final b = _banner;
    if (b == null || _rain > 1) return;
    if (_phase != CatchPhase.read && !(_phase == CatchPhase.finale && _phaseT < 1.4)) return;
    final len = _phase == CatchPhase.read ? _phaseLen : 1.4;
    final out = ((len - _phaseT) / 0.2).clamp(0.0, 1.0);
    if (out < 0.05) return;
    canvas.save();
    canvas.translate((_left + _right) / 2, _top + (_rimY - _top) * 0.36);
    if (!reduced) canvas.scale((0.7 + 0.3 * Curves.easeOutBack.transform((_phaseT / 0.3).clamp(0.0, 1.0))) * (0.6 + 0.4 * out));
    b.paint(canvas, Offset(-b.width / 2, -b.height / 2));
    canvas.restore();
  }

  void _paintBasket(Canvas canvas, CatchSheet props) {
    final hot = ((_wide - 1) / 0.28).clamp(0.0, 1.0);
    final w = _mouth * _wide;
    _p.color = _shade[kCatchRamp];
    canvas.drawOval(Rect.fromCenter(center: Offset(_x, _ground + 1 * _u), width: w * 0.92, height: 14 * _u), _p);
    if (hot > 0.02) {
      final pulse = reduced ? 1.0 : 1 + 0.06 * math.sin(_time * 6);
      _sprite(canvas, props, CatchProp.glow, _x, _basketY - _basketH * 0.1, sx: w * 1.5 / 134 * pulse, sy: w * 0.98 / 134 * pulse, alpha: hot);
    }
    canvas.save();
    // it stands on its foot: the lean and the squash turn around it
    final jolt = _hurt > 0 && !reduced ? math.sin(_hurt * 50) * 12 * _u * _hurt : 0.0;
    canvas.translate(_x + jolt, _ground);
    canvas.rotate(_lean);
    final sq = _squash.clamp(-0.22, 0.3);
    canvas.scale(_wide * (1 + sq * 0.5), 1 - sq);
    final cy = -_basketH / 2, rim = cy - catchRim(_mouth);
    _sprite(canvas, props, CatchProp.back, 0, cy);
    // the harvest so far, heaped behind the front of the basket
    final n = math.min(_piled, _pile.length);
    for (var i = 0; i < n; i++) {
      final dx = (i - (n - 1) / 2) * _mouth * 0.17;
      _sprite(canvas, props, CatchProp.mini + _pile[i], dx, rim + (i.isEven ? 2 : -5) * _u, sx: 0.92 / _wide, sy: 0.92);
    }
    for (var i = 0; i < _fruits.length; i++) {
      final f = _fruits[i];
      if (f.state != CatchFruitState.caught) continue;
      // it drops in: from where it crossed the rim to the bottom of the basket
      final k = Curves.easeIn.transform((f.t / 0.2).clamp(0.0, 1.0)), s = 1 - 0.55 * k;
      _fruit(canvas, f, f.fromX * (1 - k) / _wide, (f.fromY - _ground) * (1 - k) + (rim + _basketH * 0.2) * k, scale: s / _wide, sy: s);
    }
    _sprite(canvas, props, CatchProp.front, 0, cy);
    canvas.restore();
  }

  /// The right answer, held up in the sky.
  void _paintShown(Canvas canvas, CatchSheet props) {
    final f = _shown;
    if (f == null || f.state != CatchFruitState.reveal) return;
    final k = reduced ? 1.0 : Curves.easeOutCubic.transform((f.t / 0.45).clamp(0.0, 1.0));
    final x = f.fromX + (shownX - f.fromX) * k, y = f.fromY + (shownY - f.fromY) * k;
    final s = 1 + 0.15 * k, pulse = reduced ? 1.0 : 1 + 0.04 * math.sin(f.t * 5);
    _sprite(canvas, props, CatchProp.glow, x, y, sx: f.w * 1.9 / 134 * pulse, sy: f.h * 2.6 / 134 * pulse, alpha: k);
    _fruit(canvas, f, x, y, scale: s);
    _sprite(canvas, props, CatchProp.check, x + f.w * 0.44 * s, y - f.h * 0.4 * s, sx: 1.3, alpha: k);
  }

  /// A short field (a phone on its side) holds the fruit up beside the lesson, not over it.
  bool get shownBeside => _h < 480;
  double get shownX => shownBeside ? _left + (_right - _left) * 0.2 : (_left + _right) / 2;
  double get shownY => shownBeside ? (_top + _rimY) / 2 : _top + (_shown?.h ?? 64) * 0.6 + 30 * _u;

  /// Where the words of a lesson start: under the fruit that is held up.
  double get lessonY => _shown == null || shownBeside ? _top + 10 * _u : shownY + _shown!.h * 0.6 + 20 * _u;

  void _paintBits(Canvas canvas) {
    if (_alive == 0) return;
    for (var i = 0; i < _maxBits; i++) {
      final b = _bits[i];
      if (!b.on) continue;
      final k = (b.age / b.life).clamp(0.0, 1.0);
      final c = _ramps[b.ramp][_step(1 - k)];
      if (b.kind == 1) {
        _ring
          ..strokeWidth = 5 * _u * (1 - k)
          ..color = c;
        canvas.drawOval(Rect.fromCenter(center: Offset(b.x, b.y), width: b.size * 2 * (0.8 + 0.7 * k), height: b.size * (0.5 + 0.5 * k)), _ring);
        continue;
      }
      _p.color = c;
      if (b.kind == 2) {
        canvas.drawRect(Rect.fromCenter(center: Offset(b.x, b.y), width: b.size * 2 * math.cos(b.age * 12).abs() + 1, height: b.size), _p);
      } else {
        canvas.drawCircle(Offset(b.x, b.y), b.size * (1 - 0.5 * k), _p);
      }
    }
  }

  @override
  void onRemove() {
    _props?.dispose();
    _props = null;
    _words?.dispose();
    _words = null;
    _banner?.dispose();
    _banner = null;
    for (final p in _pops) {
      p.tp?.dispose();
      p
        ..tp = null
        ..on = false;
    }
    super.onRemove();
  }
}
