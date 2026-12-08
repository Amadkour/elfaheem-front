// lib/features/games/templates/jump_runner/jump_runner_game.dart — the Flame game of Jump Runner (hubs E2).
//
//   JumpRunnerGame   the owl runs by itself, the answers fly in as signs on three heights. It reads GameInput only (a
//                    finger, a mouse, the keys) and reports to the GameSession: one `answer(i, a)` per sign.
//   RunHud           what the widgets above the scene show
//   RunMessage       what just happened in words: right, the wrong one and the right answer, what got away
//   RunCue           what just happened, for the sounds and the vibration of the view
//
// The direction is the reader's: in Arabic the owl runs to the LEFT and everything comes from the left. The world is
// kept in "forward" pixels from the trailing edge and turned only when it is drawn ([sx]); words are never mirrored.
//
// The jump is tight: it starts on the press, a held press goes higher (a tap just reaches the first island), a press
// shortly before the landing is kept (buffer), one shortly after the edge still counts (coyote time), a second press in
// the air beats the wings once. Down ducks on the road, drops through an island, and slams down from the air. A finger
// taps to jump and swipes down to duck: a touch waits 45 ms to tell the two apart.
//
// A step = one thing to choose (`RunStep`). First a stretch of road with obstacles and coins while the question is on the
// card; then the signs fly in, keep pace with the owl until they can be read (`runHold`), and come. The owl bursts
// through the right one. A wrong one is hard: it stumbles, loses a life and runs on; the right sign is shown with the
// explanation while the owl jogs, until the player goes on. A gate that is run past comes once more; the second time it
// costs a life. An obstacle only costs the rhythm: a stumble, a few coins, one step of the combo. Right answers in a row
// raise the speed (`runPace`); from three on the owl is golden and pulls the coins in. After the last answer it runs
// through a rain of coins (the round's graded time is already over).
//
// 60 fps: no components; everything is fixed pools (obstacles, coins, 120 particles, 6 pops), three sprite sheets (the
// owl and the things once a size, the signs once a step) and four tiles of scenery. `step` allocates nothing except on an
// event; the words of a step are laid out and drawn while the owl is still on the road to them, one sign a frame
// ([_signJobs]): all of them in the frame a step starts was a tick of 50 ms in the test VM. The images are drawn again after the app
// comes back (a phone may drop its textures).
//
// Reduce motion: the hills stand still, no particles, squash, shake, freeze or finale, 28 % slower. It is still played.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart' show appText;
import 'package:flutter_education_app/features/games/bases/lane_runner.dart' show textIsRtl;
import 'package:flutter_education_app/features/games/core/flame_host.dart';
import 'package:flutter_education_app/features/games/core/game_input.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';

import 'jump_runner_art.dart';
import 'jump_runner_round.dart';

enum RunPhase { idle, road, gate, outro, lesson, finale, won, lost, stopped }

enum RunGateState { waiting, enter, hold, come, passed }

enum RunSignState { up, burst, hard, fade, reveal, gone }

enum RunCue { step, gate, jump, flap, land, duck, coin, right, wrong, missed, again, stumble, shield, hot, faster, won, lost }

enum RunOutcome { won, lost }

enum RunSaid { right, perfect, fix, again, wrong, missed }

class RunMessage {
  const RunMessage(this.said, {this.word = '', this.asked = '', this.answer = '', this.explain = '', this.points = 0});
  final RunSaid said;

  /// The sign that was run into.
  final String word;

  /// The word that was asked for (a sort step).
  final String asked;

  /// The right answer.
  final String answer;
  final String explain;
  final int points;

  /// The round waits for the player on this one.
  bool get holds => said == RunSaid.wrong || said == RunSaid.missed;
}

class RunHud {
  const RunHud({
    this.lives = kRunLives,
    this.maxLives = kRunLives,
    this.points = 0,
    this.coins = 0,
    this.combo = 0,
    this.bestCombo = 0,
    this.step = 0,
    this.steps = 0,
    this.mode = RunMode.pick,
    this.prompt = '',
    this.focus = '',
    this.words = const [],
    this.blanks = const {},
    this.place = 0,
    this.gate = 0,
    this.gates = 1,
    this.hits = 0,
    this.tries = 0,
    this.finale = false,
    this.options = const [],
    this.message,
    this.outcome,
  });

  final int lives, maxLives, points, coins, combo, bestCombo;

  /// 1-based; 0 before the first step.
  final int step, steps;
  final RunMode mode;

  /// The question; the word a sort step asks about; the sentence of a word step with its empty places and this one.
  final String prompt, focus;
  final List<String> words;
  final Set<int> blanks;
  final int place;

  /// The gate that is coming (1-based, 0 on the road before it) of how many.
  final int gate, gates;

  /// Right answers, and answers plus right ones that got away.
  final int hits, tries;
  final bool finale;

  /// What can be chosen now (a screen reader's actions).
  final List<RunOption> options;
  final RunMessage? message;
  final RunOutcome? outcome;

  bool get hot => combo >= kRunHotFrom;
  int get accuracy => tries == 0 ? 0 : (hits * 100 / tries).round().clamp(0, 100);
}

/// The words the scene itself draws.
class RunLabels {
  const RunLabels({this.go = 'Go!', this.faster = 'Faster!', this.oops = 'Oops!', this.shield = 'Shield!', this.finale = 'Coin rain!', this.combo = _combo, this.number = _number});
  final String go, faster, oops, shield, finale;
  final String Function(int n) combo, number;

  static String _combo(int n) => 'Combo ×$n';
  static String _number(int n) => '$n';
}

/// One answer. Made once a step.
class RunSign {
  RunSign(this.option, this.color);
  final RunOption option;
  final int color;

  int lane = 0, cell = 0;
  double w = 80, h = 50, t = 0, vy = 0, fall = 0, rot = 0, fromX = 0, fromY = 0;

  /// The sign as it is drawn, recorded once for the step (the second try draws it again).
  ui.Picture? art;
  RunSignState state = RunSignState.up;
}

/// The signs that come together. [x] is their front, in forward pixels.
class RunGate {
  RunGate(this.signs);
  final List<RunSign> signs;
  final List<(int lane, int cell)> islands = [];
  double x = 0, t = 0, holdX = 0, hold = 1, runUp = 60, body = 80, tail = 40;
  int? free;
  RunGateState state = RunGateState.waiting;

  double get front => x - runUp;
  double get end => x + body + tail;
}

class _Block {
  double x = 0, lift = 0, t = 0, vy = 0, rot = 0, y = 0;
  RunThing thing = RunThing.books;
  bool on = false, hit = false;
}

class _Coin {
  double x = 0, y = 0, phase = 0;

  /// 0 coin, 1 shield.
  int kind = 0;
  bool on = false, pulled = false;
}

class _Bit {
  double x = 0, y = 0, vx = 0, vy = 0, age = 0, life = 1, size = 1, g = 0;

  /// 0 dot, 1 ring, 2 a piece of paper, 3 a puff of dust.
  int kind = 0, ramp = 0;
  bool on = false;
}

class _Pop {
  TextPainter? tp;
  double x = 0, y = 0, age = 0;
  bool on = false;
}

const int _rGold = 0, _rPaper = 1, _rDanger = 2, _rSign = 3;

class JumpRunnerGame extends FlameGame with GuardedFlame {
  JumpRunnerGame({
    required this.input,
    required this.session,
    required this.steps,
    this.plan,
    required this.look,
    required this.rtl,
    this.labels = const RunLabels(),
    this.quiet = false,
    this.textScale = 1,
    this.dpr = 1,
    int? lives,
  })  : maxLives = lives == null || lives <= 0 ? kRunLives : lives,
        _rng = math.Random(session.seed * 31 + 11) {
    _lives = maxLives;
    hud = ValueNotifier<RunHud>(RunHud(lives: _lives, maxLives: maxLives, steps: steps.length));
    _ramps = [look.gold, look.paper, look.danger, ...look.signs].map(runRamp).toList();
    input.addEventListener(_onInput);
  }

  final GameInput input;
  final GameSession session;
  final List<RunStep> steps;

  /// Plans the questions not shown yet again when they changed (GameSession.replan); null = the first plan stays.
  final List<RunStep> Function(List<GameItem> left, int from)? plan;
  final RunLook look;

  /// The owl runs to the left.
  final bool rtl;
  final RunLabels labels;

  /// A calm round (the level's setting): no shake.
  final bool quiet;

  /// The device's text size, 1 .. 1.3: the words follow it.
  final double textScale;
  final double dpr;
  final int maxLives;
  final math.Random _rng;

  late final ValueNotifier<RunHud> hud;

  /// Sounds and vibration are the view's: it hears what happened here.
  void Function(RunCue cue)? onCue;

  static const int _maxBits = 120, _maxCoins = 36, _maxBlocks = 6;
  static const double _finaleLen = 5, _endLen = 2.2, _owlUnit = 0.0061;

  // the jump, in lane heights: a held one rises 1.38, a tap 1.05, the second press as much again
  static const double _g = 21.3, _v0 = 7.67, _cut = 2.2, _fallG = 1.55, _minHold = 0.12;

  /// A press this long after the edge still jumps; one this long before the landing is kept.
  static const double coyote = 0.1, buffer = 0.13;

  /// How long a touch waits to be told from a swipe.
  static const double touchWait = 0.045;

  // ---- the pools ----
  final List<_Bit> _bits = List.generate(_maxBits, (_) => _Bit());
  final List<_Coin> _coins = List.generate(_maxCoins, (_) => _Coin());
  final List<_Block> _blocks = List.generate(_maxBlocks, (_) => _Block());
  final List<_Pop> _pops = List.generate(6, (_) => _Pop());
  late final List<List<Color>> _ramps;
  late final List<Color> _shade = runRamp(look.ink.withValues(alpha: 0.3));
  final Paint _p = Paint();
  final Paint _ring = Paint()..style = PaintingStyle.stroke;
  final Paint _img = Paint()..filterQuality = FilterQuality.medium;
  final Paint _bg = Paint()..filterQuality = FilterQuality.low;
  RunSheet? _props, _owl, _signSheet, _pastSheet;

  /// The gate behind the owl: it stays until it is out of sight, with the sheet it was drawn from.
  RunGate? _past;
  final Map<RunLayer, ui.Image> _layers = {};
  double _tileW = 900;
  bool _stale = false;
  int _bitAt = 0, _alive = 0;

  // ---- layout ----
  double _w = 0, _h = 0, _u = 1, _insetT = 0, _insetB = 0, _insetL = 0, _insetR = 0;
  double _rainX = 0;
  int _rainN = 0;
  double _top = 0, _ground = 0, _lane = 120, _home = 80, _base = 220, _drawnLane = 0;

  // ---- the round ----
  RunPhase _phase = RunPhase.idle;
  int _index = -1, _gateAt = -1, _try = 1, _tier = 0;
  RunStep? _step;
  List<RunSign> _signs = const [];
  List<RunGate> _gates = const [];

  /// What is left to draw of the step's sheet, one a frame; the last one builds it.
  final List<void Function()> _signJobs = [];
  double _time = 0, _dist = 0, _phaseT = 0, _phaseLen = 1, _messageT = 0, _freeze = 0, _shakeT = 0, _bannerT = 0;
  int _lives = kRunLives, _combo = 0, _bestCombo = 0, _points = 0, _coinCount = 0, _hits = 0, _tries = 0;
  bool _clean = true, _answered = false, _again = false;
  RunSign? _shown;
  RunMessage? _message;
  TextPainter? _banner;
  bool reduced = false;

  // the owl
  double _y = 0, _vy = 0, _v = 0, _lead = 0, _stride = 0, _air = 0, _jumpT = 0, _buf = 0, _duckT = 0, _dropT = 0, _flapT = 0;
  double _stumbleT = 0, _safeT = 0, _dashT = 0, _hot = 0, _squash = 0, _squashV = 0;
  int _jumps = 0, _support = 0;
  bool _grounded = true, _jumpHeld = false, _duckHeld = false, _cutNow = false, _shield = false, _go = false;

  // the finger
  bool _finger = false, _swiped = false;
  double _pend = -1, _dragY = 0;

  /// A screen reader is on: the gates wait for a choice and the owl takes the obstacles by itself.
  bool assist = false;
  int? _chase;

  // ---- what the view and the tests read ----
  RunPhase get phase => _phase;
  int get stepIndex => _index;

  /// 1, or 2 when the gates come once more.
  int get attempt => _try;
  RunStep? get current => _step;
  List<RunSign> get signs => _signs;
  RunGate? get gate => _gateAt >= 0 && _gateAt < _gates.length ? _gates[_gateAt] : null;
  List<RunGate> get gates => _gates;
  int get lives => _lives;
  int get combo => _combo;
  int get points => _points;
  int get coins => _coinCount;
  double get speed => _v;

  /// The height of a lane, and the owl's feet over the road, in lanes.
  double get lane => _lane;
  double get height => _y / _lane;
  bool get grounded => _grounded;

  /// 0 the road, 1 / 2 the island under its feet.
  int get support => _support;
  bool get ducking => _duckT > 0 || (_duckHeld && _grounded);
  bool get stumbling => _stumbleT > 0;
  bool get shielded => _shield;
  int get jumps => _jumps;
  double get squash => _squash;
  double get owlX => _home + _lead;
  double get groundY => _ground;
  Rect get field => Rect.fromLTRB(0, _top, _w, _ground);
  int get particleCount => _alive;

  /// The distance (forward pixels) and the kind of the next thing on the road, or null.
  (double, RunThing)? get nextThing {
    _Block? n;
    for (final b in _blocks) {
      if (b.on && !b.hit && b.x > owlX - _lane * 0.3 && (n == null || b.x < n.x)) n = b;
    }
    return n == null ? null : (n.x - owlX, n.thing);
  }

  /// Everything that moves now, the particles aside.
  int get liveEntities {
    var n = 1;
    for (final b in _blocks) {
      if (b.on) n++;
    }
    for (final c in _coins) {
      if (c.on) n++;
    }
    return n + _signs.where((s) => s.state != RunSignState.gone).length + (gate?.islands.length ?? 0);
  }

  /// A slow run jumps slower too, so a held jump always carries over a thing on the road.
  double get tempo => (cruise / _lane / 1.75).clamp(0.66, 1.0);

  /// The running speed the owl aims at, stumbles and dashes aside.
  double get cruise => _base * runPace(math.max(0, _index), combo: _combo, speed: session.settings.speed, slow: reduced);

  @override
  Color backgroundColor() => look.paper.withValues(alpha: 0);

  double sx(double forward) => rtl ? _w - forward : forward;

  /// Reduce motion, from the host.
  void setReduced(bool v) {
    if (reduced == v) return;
    reduced = v;
    if (!v) return;
    for (final b in _bits) {
      b.on = false;
    }
    _alive = 0;
    _shakeT = _squash = _squashV = _freeze = _lead = 0;
  }

  /// The room the widgets take around the play field.
  void setInsets({required double top, required double bottom, double left = 0, double right = 0}) {
    if (top == _insetT && bottom == _insetB && left == _insetL && right == _insetR) return;
    _insetT = top;
    _insetB = bottom;
    _insetL = left;
    _insetR = right;
    if (_w > 0) _layout(resized: false);
  }

  /// A screen reader chose [value]: the owl runs to it by itself.
  void chase(int value) => _chase = value;

  @override
  void resumeEngine() {
    super.resumeEngine();
    _stale = _props != null;
  }

  // ───────────────────────────────────────────────────────────────────────────
  //  Layout
  // ───────────────────────────────────────────────────────────────────────────

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (size.x == _w && size.y == _h && _props != null) return;
    _w = size.x;
    _h = size.y;
    if (_w > 0 && _h > 0) _layout(resized: true);
  }

  void _layout({required bool resized}) {
    final oldLane = _lane, oldHome = _home, oldAhead = _ahead;
    _u = (math.min(_w, _h) / 400).clamp(0.74, _w >= 900 ? 1.4 : 1.15);
    final lead = rtl ? _insetR : _insetL;
    _home = lead + (_w * 0.21).clamp(62.0, 300.0);
    _top = math.min(_insetT, _h * 0.6);
    _ground = _h - _insetB;
    // three lanes, the highest jump and the owl's cap fit under the card
    // ... and a narrow phone still sees what comes
    final lane = math.min((_ground - _top) / 3.45, _w * 0.335).clamp(40.0, 172.0);
    // a card that grows a line must not redraw the world
    if (resized || _drawnLane == 0 || (lane - _drawnLane).abs() > _drawnLane * 0.12) {
      _lane = _drawnLane = lane;
      _drawWorld();
    }
    _base = math.min(_ahead / 1.45, _lane * 2.75);
    if (_lane != oldLane) {
      final k = _lane / oldLane;
      _y *= k;
      _vy *= k;
      for (final c in _coins) {
        c.y *= k;
      }
    }
    final k = oldAhead > 0 ? _ahead / oldAhead : 1.0;
    for (final b in _blocks) {
      b.x = _home + (b.x - oldHome) * k;
    }
    for (final c in _coins) {
      c.x = _home + (c.x - oldHome) * k;
    }
    if (_signs.isEmpty || (!resized && _lane == oldLane)) return;
    for (final g in _gates) {
      g.x = _home + (g.x - oldHome) * k;
    }
    if (_pastSheet != _signSheet) _pastSheet?.dispose();
    _past = null;
    _pastSheet = null;
    _drawSigns();
  }

  double get _ahead => _w - _home - (rtl ? _insetL : _insetR);

  void _drawWorld() {
    _props?.dispose();
    _props = RunSheet.build(runPropCells(look, _lane), dpr: dpr);
    _owl?.dispose();
    _owl = RunSheet.build(RunOwl.cells(look, _lane * _owlUnit), dpr: math.min(dpr, 2.5), width: 1100);
    for (final i in _layers.values) {
      i.dispose();
    }
    _tileW = (_lane * 8).roundToDouble();
    for (final l in RunLayer.values) {
      _layers[l] = runLayer(look, l, Size(_tileW, _layerHeight(l)), _lane, dpr: dpr);
    }
  }

  double _layerHeight(RunLayer l) => switch (l) {
        RunLayer.clouds => math.max(60.0, (_ground - _top) * 0.6),
        RunLayer.far => _lane * 2.45,
        RunLayer.near => _lane * 1.6,
        RunLayer.road => math.max(40.0, _h - _ground + _lane * 0.1),
      };

  double _layerTop(RunLayer l) => switch (l) {
        RunLayer.clouds => _top * 0.7,
        RunLayer.road => _ground - _lane * 0.1,
        _ => _ground + 4 - _layerHeight(l),
      };

  TextPainter _text(String s, double size, Color c, {double? maxWidth, int? maxLines, List<Shadow>? shadows}) => TextPainter(
        text: TextSpan(text: s, style: appText(size, w: FontWeight.w800, c: c, h: 1.3).copyWith(shadows: shadows)),
        textAlign: TextAlign.center,
        textDirection: textIsRtl(s) ? TextDirection.rtl : TextDirection.ltr,
        maxLines: maxLines,
        ellipsis: maxLines == null ? null : '…',
      )..layout(maxWidth: maxWidth ?? double.infinity);

  /// The size changed: every sign and island again, now.
  void _drawSigns() {
    _dropArt(_signs);
    _planSigns();
    _finishSigns();
  }

  void _dropArt(List<RunSign> signs) {
    for (final s in signs) {
      s.art?.dispose();
      s.art = null;
    }
  }

  /// Lists what has to be laid out and drawn for the step's signs and islands: one thing each, the sheet last.
  void _planSigns() {
    final cells = <RunCell>[];
    _signJobs
      ..clear()
      ..addAll([
        for (final s in _signs) if (s.art == null) () => _drawSign(s),
        () => _placeGates(cells),
        () {
          if (_signSheet != _pastSheet) _signSheet?.dispose();
          _signSheet = RunSheet.build(cells, dpr: dpr);
        },
      ]);
  }

  /// What is left of the sheet, at once: the gate is here.
  void _finishSigns() {
    while (_signJobs.isNotEmpty) {
      _signJobs.removeAt(0)();
    }
  }

  void _drawSign(RunSign s) {
    final most = math.min(_ahead * 0.5, 250 * _u), tall = _lane * 0.6;
    final scale = textScale.clamp(1.0, 1.3);
    var size = math.min(27.0 * _u.clamp(0.85, 1.25) * scale, _lane * 0.28);
    final pad = 24 * _u;
    var tp = _text(s.option.text, size, look.inkOn(s.color), maxWidth: most - pad, maxLines: 3);
    while ((tp.didExceedMaxLines || tp.height > tall - 4) && size > 11) {
      tp.dispose();
      size -= 1.25;
      tp = _text(s.option.text, size, look.inkOn(s.color), maxWidth: most - pad, maxLines: 3);
    }
    s
      ..h = tall
      ..w = math.max(tall * 1.15, tp.width + pad);
    final rec = ui.PictureRecorder();
    runSignCell(look, s.color, tp, s.w, s.h).draw(Canvas(rec));
    s.art = rec.endRecording();
    tp.dispose();
  }

  void _placeGates(List<RunCell> cells) {
    for (final s in _signs) {
      final art = s.art!;
      s.cell = cells.length;
      cells.add(RunCell(Size(s.w + kRunSignPad * 2, s.h + kRunSignPad * 2), (c) => c.drawPicture(art)));
    }
    for (final g in _gates) {
      g.body = 0;
      for (final s in g.signs) {
        g.body = math.max(g.body, s.w);
      }
      g.holdX = _home + _ahead - g.body - kRunSignPad - 4;
      // a wide window does not make the player wait for a far gate
      g.holdX = math.min(g.holdX, _home + cruise * 1.9);
      g.runUp = math.max(_lane * 0.2, math.min(cruise * 0.62, g.holdX - _home - _lane * 0.34));
      g.tail = _lane * 0.4;
      g.islands.clear();
      // a free way over the signs is an island too: no one has to float past a wide sign
      final high = g.signs.fold<int>(_gates.length > 1 && g.free == 2 ? 2 : 0, (m, s) => math.max(m, s.lane));
      for (var l = 1; l <= high; l++) {
        g.islands.add((l, cells.length));
        cells.add(runIslandCell(look, g.runUp + g.body + g.tail, _lane, _index * 5 + l));
      }
    }
  }

  // ───────────────────────────────────────────────────────────────────────────
  //  The player's hands
  // ───────────────────────────────────────────────────────────────────────────

  void _onInput(GameInputEvent e) {
    final touch = e.source == GameInputSource.touch;
    switch (e.action) {
      case GameAction.fire:
      case GameAction.confirm:
      case GameAction.up:
        if (e.down) {
          _go = true;
          if (_phase == RunPhase.lesson) return;
          if (touch) {
            _finger = true;
            _swiped = false;
            _dragY = 0;
            _pend = touchWait;
          } else {
            jump();
          }
          return;
        }
        if (touch) {
          // a quick tap: the finger is gone before the wait is over
          if (_pend >= 0) {
            _pend = -1;
            jump();
          }
          _finger = false;
          if (_swiped) _duckHeld = false;
        }
        if (!input.held(GameAction.fire) && !input.held(GameAction.up) && !input.held(GameAction.confirm)) releaseJump();
      case GameAction.down:
        e.down ? duck() : releaseDuck();
      default:
        break;
    }
  }

  /// The finger since the last frame: a swipe down ducks (and slams down from the air), a swipe up jumps at once.
  void _readFinger(double dt) {
    final d = input.takeDrag();
    if (!_finger) return;
    _dragY += d.dy;
    if (!_swiped && _dragY > 16) {
      _swiped = true;
      _pend = -1;
      duck();
      return;
    }
    if (_pend < 0) return;
    _pend -= dt;
    if (_pend <= 0 || _dragY < -8) {
      _pend = -1;
      jump();
    }
  }

  /// A press of the jump.
  void jump() {
    _jumpHeld = true;
    if (!_canPlay) return;
    _duckHeld = false;
    _duckT = 0;
    if (_grounded || _air < coyote && _jumps == 0) {
      _takeOff();
    } else if (_jumps < 2) {
      _vy = _v0 * _lane;
      _jumps = 2;
      _jumpT = 0;
      _cutNow = false;
      _flapT = 0.26;
      if (!reduced) _squashV -= 3.4;
      _burst(owlX - _lane * 0.1, _ground - _y, _rPaper, n: 7, speed: 150, dust: true);
      onCue?.call(RunCue.flap);
    } else {
      _buf = buffer;
    }
  }

  void releaseJump() => _jumpHeld = false;

  /// A press of the duck: on the road a slide, on an island down through it, in the air straight down.
  void duck() {
    _duckHeld = true;
    if (!_canPlay) return;
    if (_grounded && _support > 0) {
      _grounded = false;
      _dropT = 0.2;
      _jumps = 1;
      _vy = -2.4 * _lane;
      return;
    }
    if (!_grounded) _vy = math.min(_vy, -13 * _lane);
    _startDuck();
  }

  void releaseDuck() => _duckHeld = false;

  void _startDuck() {
    if (_duckT <= 0) onCue?.call(RunCue.duck);
    _duckT = 0.52;
  }

  bool get _canPlay => _phase == RunPhase.road || _phase == RunPhase.gate || _phase == RunPhase.outro || _phase == RunPhase.finale;

  void _takeOff() {
    _vy = _v0 * _lane;
    _grounded = false;
    _support = 0;
    _jumps = 1;
    _jumpT = _buf = 0;
    _air = coyote;
    _cutNow = false;
    if (!reduced) _squashV -= 4.4;
    _burst(owlX, _ground - _y, _rPaper, n: 6, speed: 130, dust: true);
    onCue?.call(RunCue.jump);
  }

  /// A screen reader's round: the owl jumps and ducks by itself, to the chosen sign.
  void _pilot() {
    if (_chase == null && !assist) return;
    final n = nextThing;
    if (n != null && _grounded && n.$1 > 0) {
      final rel = n.$2 == RunThing.plane ? 1.35 : 1.0;
      if (n.$2.duck) {
        if (n.$1 < _lane * 0.75 + _v * rel * 0.1) _startDuck();
      } else if (n.$1 < _v * 0.33 / tempo) {
        jump();
      }
    }
    final g = gate;
    if (g == null || g.state != RunGateState.come) return;
    var want = g.free ?? 0;
    for (final s in g.signs) {
      if (s.option.value == _chase) want = s.lane;
    }
    final left = (g.x - owlX) / math.max(1, _v) * tempo;
    if (left < 0) return;
    if (want == 0) {
      if (_support > 0) duck();
    } else if (_grounded && _support < want && left < (want == 2 && _support == 0 ? 0.95 : 0.56)) {
      jump();
    } else if (!_grounded && want == 2 && _jumps == 1 && _vy < _lane * 0.6 && _y < _lane * 1.9) {
      jump();
    } else if (_support > want) {
      duck();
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
      _drawWorld();
      if (_signs.isNotEmpty) _drawSigns();
    }
    final over = _phase == RunPhase.won || _phase == RunPhase.lost;
    if (session.finished && !over) {
      _phase = RunPhase.stopped;
      _drain();
      return;
    }
    if (!over && (!session.started || session.paused)) {
      _drain();
      return;
    }
    _time += dt;
    _readFinger(dt);
    _ambient(dt);
    // the burst through the right sign stops the world for a blink: the hit is felt
    if (_freeze > 0) {
      _freeze -= dt;
      return;
    }
    if (_signJobs.isNotEmpty) _signJobs.removeAt(0)();
    _phaseT += dt;
    final go = _go;
    _go = false;
    _pilot();
    final dx = _run(dt);
    _moveBlocks(dt, dx);
    _moveCoins(dt, dx);
    _moveGates(dt, dx);
    switch (_phase) {
      case RunPhase.idle:
        _nextStep();
      case RunPhase.road:
        if (_phaseT >= _phaseLen && nextThing == null) _startGate(0);
      case RunPhase.gate:
        break;
      case RunPhase.outro:
        if (_phaseT >= _phaseLen) _nextStep();
      case RunPhase.lesson:
        if (_phaseT >= _phaseLen || (go && _phaseT > 0.8)) _afterLesson();
      case RunPhase.finale:
        if (_phaseT >= _phaseLen) _win();
      case RunPhase.won:
      case RunPhase.lost:
        if (_phaseT >= _endLen && !session.finished) session.finish(_phase == RunPhase.won ? 'done' : 'lives');
      case RunPhase.stopped:
        break;
    }
  }

  /// A held round reads no input: what was pressed meanwhile is dropped.
  void _drain() {
    input.takeDrag();
    _go = _finger = _jumpHeld = _duckHeld = false;
    _pend = -1;
  }

  void _ambient(double dt) {
    var alive = 0;
    final drift = reduced ? 0.0 : _v * dt;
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
      // the dust stays on the road, the paper is carried along a little
      b.x += b.vx * dt - drift * (b.kind == 3 ? 0.9 : (b.kind == 1 ? 0.2 : 0.45));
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
    if (_bannerT > 0) _bannerT = math.max(0, _bannerT - dt);
    if (_messageT > 0) {
      _messageT -= dt;
      if (_messageT <= 0 && _message != null && !_message!.holds) {
        _message = null;
        _pushHud();
      }
    }
    final hot = _combo >= kRunHotFrom || _phase == RunPhase.finale ? 1.0 : 0.0;
    _hot += (hot - _hot) * math.min(1.0, dt * 7);
    if (reduced) {
      _squash = _squashV = 0;
    } else {
      // a damped spring: + pressed flat, - stretched
      final n = (dt / 0.009).ceil(), h = dt / math.max(1, n);
      for (var i = 0; i < n; i++) {
        _squashV += (-420 * _squash - 20 * _squashV) * h;
        _squash += _squashV * h;
      }
    }
  }

  // ---- the run ----

  /// Moves the owl for [dt]; returns how far the road passed.
  double _run(double dt) {
    var want = cruise;
    switch (_phase) {
      case RunPhase.lesson:
        want *= 0.34;
      case RunPhase.won:
      case RunPhase.lost:
      case RunPhase.stopped:
        want = 0;
      case RunPhase.finale:
        want *= 1.2;
      default:
        break;
    }
    if (_dashT > 0) {
      _dashT -= dt;
      if (!reduced) want *= 1.22;
    }
    if (_stumbleT > 0) {
      _stumbleT = math.max(0, _stumbleT - dt);
      final k = 1 - _stumbleT / 0.85;
      want *= 0.3 + 0.7 * k * k;
    }
    if (_safeT > 0) _safeT -= dt;
    if (_flapT > 0) _flapT -= dt;
    if (_dropT > 0) _dropT -= dt;
    if (_buf > 0) _buf -= dt;
    if (_duckT > 0) {
      _duckT -= dt;
      if (_duckHeld && _duckT < 0.05) _duckT = 0.05;
    }
    _v += (want - _v) * math.min(1.0, dt * (_stumbleT > 0.6 ? 16 : 6));
    final lead = reduced ? 0.0 : (_dashT > 0 ? 0.16 : (_stumbleT > 0.3 ? -0.14 : 0.06 * _hot)) * _lane;
    _lead += (lead - _lead) * math.min(1.0, dt * 6);
    final dx = _v * dt;
    _dist += dx;
    if (_grounded) _stride += dx / (_lane * 1.18);
    final n = (dt / 0.0085).ceil(), h = dt / math.max(1, n) * tempo;
    for (var i = 0; i < n; i++) {
      _fly(h);
    }
    return dx;
  }

  void _fly(double h) {
    if (_grounded) {
      _air = 0;
      if (_support > 0 && !_over(_support)) {
        // it ran off the edge
        _grounded = false;
        _support = 0;
        _vy = 0;
        _jumps = 0;
      } else {
        return;
      }
    }
    _air += h;
    if (_air >= coyote && _jumps == 0) _jumps = 1;
    _jumpT += h;
    var g = _g * _lane;
    if (_vy > 0) {
      if (!_jumpHeld && _jumpT >= _minHold) _cutNow = true;
      if (_cutNow) g *= _cut;
    } else {
      g *= _fallG;
    }
    final before = _y;
    _vy -= g * h;
    if (_vy < -15 * _lane) _vy = -15 * _lane;
    _y += _vy * h;
    if (_vy <= 0 && _dropT <= 0) {
      for (var l = 2; l >= 1; l--) {
        final at = l * _lane;
        // feet that nearly made it are lifted over the edge
        if (before >= at - _lane * 0.09 && _y <= at && _over(l)) {
          _land(l, at);
          return;
        }
      }
    }
    if (_y <= 0) _land(0, 0);
  }

  /// Is the island of lane [l] under the owl?
  bool _over(int l) {
    // a lesson is read from the road: up on an island the owl would stand behind its words
    if (_phase == RunPhase.lesson) return false;
    return _under(gate, l) || _under(_past, l);
  }

  bool _under(RunGate? g, int l) {
    if (g == null || g.state == RunGateState.waiting) return false;
    for (final i in g.islands) {
      if (i.$1 == l) return owlX > g.front - _lane * 0.12 && owlX < g.end + _lane * 0.08;
    }
    return false;
  }

  void _land(int l, double y) {
    final hard = (-_vy / _lane / 12).clamp(0.2, 1.0);
    _y = y;
    _vy = 0;
    _grounded = true;
    _support = l;
    _jumps = 0;
    _dropT = 0;
    _flapT = 0;
    if (!reduced) _squashV += 5.6 * hard;
    _burst(owlX, _ground - _y, _rPaper, n: (4 + 6 * hard).round(), speed: 170, dust: true);
    onCue?.call(RunCue.land);
    if (_buf > 0 && _canPlay) {
      _buf = 0;
      _takeOff();
      if (!_jumpHeld) _cutNow = false;
    }
  }

  // ---- the steps ----

  /// The learner hid this question: the signs fade and the next one comes, with no answer and no lost heart.
  void leave() {
    if (_step == null) return;
    if (_phase == RunPhase.lesson) {
      _phaseLen = 0;
      return;
    }
    if (_phase != RunPhase.road && _phase != RunPhase.gate) return;
    _answered = true;
    _message = null;
    _finishStep(0.4);
  }

  void _nextStep() {
    if (plan != null) session.replan(steps, _index + 1, (s) => s.item, plan!);
    if (_index + 1 >= steps.length) {
      _endRound();
      return;
    }
    _index++;
    final s = _step = steps[_index];
    session.show(s.item);
    _keepGate();
    final tier = runTier(_index);
    _try = 1;
    _gateAt = -1;
    _answered = false;
    if (s.first) _clean = true;
    _shown = null;
    _chase = null;
    if (_message?.said != RunSaid.fix) _message = null;
    final shift = _rng.nextInt(look.signs.length);
    _dropArt(_signs);
    _signs = [for (var i = 0; i < s.options.length; i++) RunSign(s.options[i], (i + shift) % look.signs.length)];
    _again = _index > 0 && _sameSigns(steps[_index - 1], s);
    _dealGates();
    _planSigns();
    _phase = RunPhase.road;
    _phaseT = 0;
    final sec = planSection(_index, s, _rng);
    _phaseLen = sec.pieces.isEmpty ? sec.length : 0;
    _spawn(sec);
    if (_index == 0 || tier > _tier) {
      _banner?.dispose();
      _banner = _text(_index == 0 ? labels.go : labels.faster, 38 * _u, look.onSky);
      _bannerT = 1.3;
      if (_index > 0) onCue?.call(RunCue.faster);
    }
    _tier = tier;
    onCue?.call(RunCue.step);
    _pushHud();
  }

  static bool _sameSigns(RunStep a, RunStep b) =>
      a.options.length == b.options.length && a.mode == b.mode && a.mode == RunMode.sort && [for (final o in a.options) o.text].join('|') == [for (final o in b.options) o.text].join('|');

  /// The gate that was just met goes on behind the owl while the next signs are made.
  void _keepGate() {
    final g = gate;
    if (_pastSheet != _signSheet) _pastSheet?.dispose();
    _past = g != null && g.state != RunGateState.waiting ? g : null;
    _pastSheet = _past == null ? null : _signSheet;
    // what is drawn from the old sheet is dropped with it
    if (_past == null) return;
    for (final s in g!.signs) {
      if (s.state == RunSignState.up) s.state = RunSignState.gone;
    }
  }

  /// Deals the signs over the gates and the three heights, in a new order each time.
  void _dealGates() {
    final order = [..._signs];
    // the same groups keep their heights from word to word: the hand learns them
    if (!_again && _step!.mode != RunMode.sort) order.shuffle(_rng);
    final out = <RunGate>[];
    var at = 0;
    for (final n in splitGates(order.length)) {
      final g = RunGate(order.sublist(at, at + n));
      at += n;
      final lanes = [0, 1, 2];
      if (n == 2) {
        // two signs: the free height is the road, the first island or the high one
        g.free = _index == 0 ? 2 : _rng.nextInt(kRunLanes);
        if (_step!.mode == RunMode.sort) g.free = 2;
        lanes.remove(g.free);
      }
      for (var i = 0; i < n; i++) {
        g.signs[i]
          ..lane = n == 1 ? 1 : lanes[i]
          ..state = RunSignState.up
          ..t = 0
          ..fall = 0
          ..vy = 0
          ..rot = 0;
      }
      if (n == 1) g.free = 0;
      g.hold = runHold([for (final s in g.signs) s.option], again: _again || _try > 1) * (reduced ? 1.15 : 1);
      out.add(g);
    }
    _gates = out;
  }

  void _spawn(RunSection sec) {
    final v = cruise;
    // nothing appears in the middle of the screen
    final first = sec.pieces.isEmpty ? 0.0 : sec.pieces.first.at;
    final shift = math.max(0.0, (_w + _lane * 0.5 - _home) / v - first);
    for (final p in sec.pieces) {
      for (final b in _blocks) {
        if (b.on) continue;
        final at = p.at + shift;
        b
          ..on = true
          ..hit = false
          ..thing = p.thing
          ..t = 0
          ..y = runThingBox(p.thing).$3 * _lane
          ..vy = 0
          ..rot = 0
          ..lift = 0
          ..x = _home + at * v * (p.thing == RunThing.plane ? 1.35 : 1);
        final x = _home + at * v;
        if (p.coins == 1) {
          for (var i = -2; i <= 2; i++) {
            _dropCoin(x + i * _lane * 0.34, _lane * (1.12 - 0.13 * i * i));
          }
        } else if (p.coins == 2) {
          final y = p.thing.duck ? _lane * 0.17 : _lane * 0.3;
          final from = p.thing.duck ? -1.0 : 2.0;
          for (var i = 0; i < 3; i++) {
            _dropCoin(x + (from + i) * _lane * 0.36, y);
          }
        }
        break;
      }
    }
    final sh = sec.shield;
    if (sh != null && !_shield) _dropCoin(_home + (shift + first * 0.4) * v, _lane * 1.15, kind: 1);
  }

  void _dropCoin(double x, double y, {int kind = 0}) {
    for (final c in _coins) {
      if (c.on) continue;
      c
        ..on = true
        ..pulled = false
        ..kind = kind
        ..x = x
        ..y = y
        ..phase = x / _lane * 0.8;
      return;
    }
  }

  void _startGate(int i) {
    _finishSigns();
    _phase = RunPhase.gate;
    _phaseT = 0;
    _gateAt = i;
    _gates[i]
      ..state = RunGateState.enter
      ..t = 0
      ..x = _w + _gates[i].runUp + _lane * 0.3;
    onCue?.call(RunCue.gate);
    _pushHud();
  }

  void _moveGates(double dt, double dx) {
    for (var i = 0; i < _gates.length; i++) {
      final g = _gates[i];
      switch (g.state) {
        case RunGateState.waiting:
          continue;
        case RunGateState.enter:
          g.t += dt;
          final k = Curves.easeOutCubic.transform((g.t / 0.5).clamp(0.0, 1.0)), from = _w + g.runUp + _lane * 0.3;
          g.x = reduced ? g.holdX : from + (g.holdX - from) * k;
          if (g.t >= 0.5) {
            g.state = RunGateState.hold;
            g.t = 0;
          }
        case RunGateState.hold:
          g.t += dt;
          // a screen reader's round waits for the choice
          if (g.t >= g.hold && (!assist || _chase != null)) {
            g.state = RunGateState.come;
            g.t = 0;
          }
        case RunGateState.come:
          g.t += dt;
          final k = (g.t / 0.45).clamp(0.0, 1.0);
          g.x -= dx * (0.25 + 0.75 * k);
          if (_phase == RunPhase.gate && !_answered) _meet(g);
          if (g.x + g.body < owlX - _lane * 0.3) {
            g.state = RunGateState.passed;
            if (_phase == RunPhase.gate && !_answered) _gatePassed(i);
          }
        case RunGateState.passed:
          g.x -= dx;
      }
    }
    final past = _past;
    if (past != null) {
      past.x -= dx;
      _ageSigns(past.signs, dt);
      if (past.end < -_lane) _past = null;
    }
    _ageSigns(_signs, dt);
  }

  void _ageSigns(List<RunSign> signs, double dt) {
    for (var i = 0; i < signs.length; i++) {
      final s = signs[i];
      switch (s.state) {
        case RunSignState.burst:
          s.t += dt;
          if (s.t >= 0.22) s.state = RunSignState.gone;
        case RunSignState.hard:
          s.t += dt;
          if (!reduced) {
            s.vy += 1500 * _u * dt;
            s.fall += s.vy * dt;
            s.rot += 2.6 * dt;
          }
          if (s.t >= 0.55) s.state = RunSignState.gone;
        case RunSignState.fade:
          s.t += dt;
          if (s.t >= (s.option.correct ? 1.6 : 0.35)) s.state = RunSignState.gone;
        case RunSignState.reveal:
          s.t += dt;
        case RunSignState.up:
        case RunSignState.gone:
          break;
      }
    }
  }

  double signBottom(RunSign s) => s.lane * _lane + _lane * 0.06;

  /// Does the owl run into a sign of [g] this frame?
  void _meet(RunGate g) {
    final nose = owlX + _lane * 0.2, back = owlX - _lane * 0.12;
    if (nose < g.x) return;
    RunSign? best;
    var most = _lane * 0.17;
    final head = _y + _lane * 0.52;
    for (final s in g.signs) {
      if (s.state != RunSignState.up || back > g.x + s.w) continue;
      final lo = signBottom(s), over = math.min(head, lo + s.h) - math.max(_y, lo);
      if (over > most) {
        most = over;
        best = s;
      }
    }
    if (best != null) _take(best, g);
  }

  void _take(RunSign s, RunGate g) {
    final st = _step!;
    if (session.answer(st.item, st.answerOf(s.option)) == null) return;
    _answered = true;
    _tries++;
    final x = owlX + _lane * 0.3, y = _ground - signBottom(s) - s.h / 2;
    if (!s.option.correct) {
      _wrong(s, x, y);
      return;
    }
    _hits++;
    _combo++;
    if (_combo > _bestCombo) _bestCombo = _combo;
    final gain = kRunPoints * runMultiplier(_combo);
    _points += gain;
    s
      ..state = RunSignState.burst
      ..t = 0;
    _dashT = 0.45;
    if (!reduced) _freeze = 0.05;
    _burst(x, y, _rSign + s.color, n: 26, speed: 430, paper: true);
    _burst(x, y, _rGold, n: 12 + 3 * math.min(_combo, 5), speed: 400);
    _ringAt(x, y, _rGold);
    final py = math.max(_top + 60 * _u, _ground - _y - _lane * 1.02);
    _pop('+${labels.number(gain)}', owlX + _lane * 0.25, py, look.gold, size: 28);
    if (_combo >= 2) _pop(labels.combo(_combo), owlX + _lane * 0.25, py - 36 * _u, look.onSky, size: 21);
    if (_combo == kRunHotFrom) onCue?.call(RunCue.hot);
    onCue?.call(RunCue.right);
    final perfect = st.last && !st.first && _clean;
    if (perfect) _points += kRunPerfectPoints;
    _say(RunMessage(perfect ? RunSaid.perfect : RunSaid.right, points: perfect ? kRunPerfectPoints : gain), st.last ? 1.1 : 0.7);
    _finishStep(st.last ? 0.75 : 0.42);
  }

  void _finishStep(double wait) {
    _fadeRest();
    _phase = RunPhase.outro;
    _phaseT = 0;
    _phaseLen = wait;
    _pushHud();
  }

  void _fadeRest({RunSign? keep}) {
    for (final s in _signs) {
      if (identical(s, keep) || s.state != RunSignState.up) continue;
      s
        ..state = RunSignState.fade
        ..t = 0;
    }
  }

  void _wrong(RunSign s, double x, double y) {
    _clean = false;
    s
      ..state = RunSignState.hard
      ..t = 0
      ..vy = -300 * _u;
    _burst(x, y, _rDanger, n: 14, speed: 300);
    _trip();
    onCue?.call(RunCue.wrong);
    _loseLife();
    _teach(RunSaid.wrong, word: s.option.text);
  }

  /// A gate is behind the owl and nothing was chosen.
  void _gatePassed(int i) {
    if (i + 1 < _gates.length) {
      _startGate(i + 1);
      return;
    }
    if (_try == 1) {
      _try = 2;
      _say(const RunMessage(RunSaid.again), 1.6);
      onCue?.call(RunCue.again);
      _keepGate();
      _signs = [
        for (final s in _signs)
          RunSign(s.option, s.color)
            ..w = s.w
            ..h = s.h
            ..art = s.art,
      ];
      _dealGates();
      _planSigns();
      _startGate(0);
      return;
    }
    _answered = true;
    _clean = false;
    _tries++;
    onCue?.call(RunCue.missed);
    _loseLife();
    _teach(RunSaid.missed);
  }

  /// What was right. A question waits with the sign held up; the next word of a sentence or of a list does not stop the
  /// run: the right answer is said (and the card shows it) while the owl gets back to speed.
  void _teach(RunSaid said, {String word = ''}) {
    final st = _step!, right = st.right.text;
    if (st.mode != RunMode.pick && _lives > 0) {
      _say(RunMessage(RunSaid.fix, word: word, asked: st.focus, answer: right), 2.6);
      _finishStep(1.25);
      return;
    }
    for (final s in _signs) {
      if (!s.option.correct) continue;
      final g = _gates.firstWhere((g) => g.signs.contains(s));
      final seen = s.state == RunSignState.up && g.state != RunGateState.waiting && g.x + s.w > 0 && g.x < _w;
      _shown = s
        ..fromX = seen ? sx(g.x + s.w / 2) : _w / 2
        ..fromY = seen ? _ground - signBottom(s) - s.h / 2 : _top
        ..state = RunSignState.reveal
        ..t = 0;
    }
    _fadeRest(keep: _shown);
    _message = RunMessage(said, word: word, asked: st.focus, answer: right, explain: st.explain);
    _messageT = 0;
    _phase = RunPhase.lesson;
    _phaseT = 0;
    _phaseLen = (3.2 + 0.035 * (st.explain.length + right.length)).clamp(3.2, 8.0);
    _go = false;
    _pushHud();
  }

  void _afterLesson() {
    _message = null;
    _shown?.state = RunSignState.gone;
    _shown = null;
    if (_lives > 0) {
      _nextStep();
      return;
    }
    _phase = RunPhase.lost;
    _phaseT = 0;
    onCue?.call(RunCue.lost);
    _pushHud(outcome: RunOutcome.lost);
  }

  void _loseLife() {
    _combo = 0;
    if (_lives <= 0) return;
    _lives--;
    session.loseLife();
  }

  /// The owl loses its step, never its run.
  void _trip() {
    _stumbleT = 0.85;
    _safeT = 1.5;
    _dashT = 0;
    _duckT = 0;
    if (_vy > 0) _vy = 0;
    if (!reduced) {
      _squashV += 3.5;
      if (!quiet) _shakeT = 0.28;
    }
  }

  void _endRound() {
    _keepGate();
    _signs = const [];
    _gates = const [];
    _gateAt = -1;
    _step = null;
    _message = null;
    if (steps.isEmpty) {
      _phase = RunPhase.stopped;
      session.finish('done');
      return;
    }
    // the coin rain: the last answer is in, so it costs no graded time; not when the clock is about to end the round
    if (reduced || _hits == 0 || (session.hasTimer && session.remainingS < 9)) {
      _win();
      return;
    }
    _phase = RunPhase.finale;
    _phaseT = 0;
    _phaseLen = _finaleLen;
    _rainX = _home + _lane * 2.2;
    _rainN = 0;
    _banner?.dispose();
    _banner = _text(labels.finale, 36 * _u, look.onSky);
    _bannerT = 1.5;
    _pushHud();
    onCue?.call(RunCue.hot);
  }

  void _win() {
    _phase = RunPhase.won;
    _phaseT = 0;
    for (final c in _coins) {
      c.on = false;
    }
    for (var i = 0; i < 5; i++) {
      _burst(_w * (0.1 + 0.2 * i), _top + (_ground - _top) * 0.2, i.isEven ? _rGold : _rSign + i % look.signs.length, n: 18, speed: 380, paper: true);
    }
    onCue?.call(RunCue.won);
    _pushHud(outcome: RunOutcome.won);
  }

  // ---- the road's things ----

  void _moveBlocks(double dt, double dx) {
    final x = owlX, low = _y, high = _y + _lane * (ducking ? 0.28 : 0.5);
    for (var i = 0; i < _maxBlocks; i++) {
      final b = _blocks[i];
      if (!b.on) continue;
      b.t += dt;
      b.x -= b.thing == RunThing.plane && !b.hit ? dx * 1.35 : dx;
      if (b.hit) {
        b.vy -= 2600 * _u * dt;
        b.y += b.vy * dt;
        b.x += 260 * _u * dt;
        b.rot += 7 * dt;
        if (b.y < -_lane) b.on = false;
        continue;
      }
      final (bw, bh, _) = runThingBox(b.thing);
      if (b.x < -_lane) {
        b.on = false;
        continue;
      }
      // kind: the outer fifth of a thing does not count
      final half = (bw * 0.34 + 0.13) * _lane;
      if (_safeT > 0 || (b.x - x).abs() > half) continue;
      if (high <= b.y + bh * _lane * 0.08 || low >= b.y + bh * _lane * 0.84) continue;
      _hit(b);
    }
  }

  void _hit(_Block b) {
    b
      ..hit = true
      ..vy = (reduced ? 200 : 720) * _u;
    final y = _ground - b.y - _lane * 0.2;
    if (_shield) {
      _shield = false;
      _safeT = 0.5;
      _burst(b.x, y, _rPaper, n: 20, speed: 360);
      _ringAt(owlX, _ground - _y - _lane * 0.3, _rPaper);
      onCue?.call(RunCue.shield);
      return;
    }
    _trip();
    if (_combo > 0) _combo--;
    final lost = math.min(3, _coinCount);
    _coinCount -= lost;
    _points = math.max(0, _points - lost * kRunCoinPoints);
    _burst(b.x, y, _rPaper, n: 10, speed: 260, paper: true);
    if (lost > 0) _burst(owlX, _ground - _y - _lane * 0.4, _rGold, n: lost * 4, speed: 360);
    _pop(labels.oops, owlX + _lane * 0.2, _ground - _y - _lane * 1.0, look.onSky, size: 22);
    onCue?.call(RunCue.stumble);
    _pushHud();
  }

  void _moveCoins(double dt, double dx) {
    final x = owlX, y = _y + _lane * (ducking ? 0.16 : 0.32);
    final reach = _lane * 0.36, pull = _hot > 0.5 ? _lane * 1.5 : 0.0;
    if (_phase == RunPhase.finale) {
      // two ribbons of coins that cross, as far as the eye sees, until the last second
      final step = math.max(_lane * 0.36, _w / (_maxCoins * 0.42));
      _rainX -= dx;
      while (_rainX < _w + _lane * 0.4 && _phaseT < _phaseLen - 1) {
        final s = math.sin(_rainN * 0.5);
        _dropCoin(_rainX, _lane * (1.05 + 0.8 * s));
        _dropCoin(_rainX, _lane * (1.05 - 0.8 * s));
        _rainX += step;
        _rainN++;
      }
    }
    for (var i = 0; i < _maxCoins; i++) {
      final c = _coins[i];
      if (!c.on) continue;
      c.x -= dx;
      if (c.x < -_lane * 0.3) {
        c.on = false;
        continue;
      }
      var ex = x - c.x, ey = y - c.y, d = math.sqrt(ex * ex + ey * ey);
      if (c.kind == 0 && (c.pulled || d < pull)) {
        c.pulled = true;
        final v = math.min(d, (9 * _lane + _v) * dt);
        if (d > 0.1) {
          c.x += ex / d * v;
          c.y += ey / d * v;
        }
        ex = x - c.x;
        ey = y - c.y;
        d = math.sqrt(ex * ex + ey * ey);
      }
      if (d > reach) continue;
      c.on = false;
      if (c.kind == 1) {
        _shield = true;
        _pop(labels.shield, x + _lane * 0.2, _ground - _y - _lane, look.onSky, size: 22);
        _ringAt(x, _ground - y, _rPaper);
        onCue?.call(RunCue.shield);
        continue;
      }
      _coinCount++;
      _points += kRunCoinPoints;
      _burst(c.x, _ground - c.y, _rGold, n: 5, speed: 190);
      onCue?.call(RunCue.coin);
      _pushHud();
    }
  }

  void _say(RunMessage m, double seconds) {
    _message = m;
    _messageT = seconds;
  }

  void _pushHud({RunOutcome? outcome}) {
    final s = _step, old = hud.value;
    final filled = _phase == RunPhase.outro || _phase == RunPhase.lesson;
    hud.value = RunHud(
      lives: _lives,
      maxLives: maxLives,
      points: _points,
      coins: _coinCount,
      combo: _combo,
      bestCombo: _bestCombo,
      step: _index + 1,
      steps: steps.length,
      mode: s?.mode ?? RunMode.pick,
      prompt: s?.prompt ?? old.prompt,
      focus: s?.focus ?? '',
      words: s?.words ?? const [],
      // right or wrong, the word is in its place now
      blanks: s == null ? const {} : (filled ? s.blanks.difference({s.unit}) : s.blanks),
      place: s?.unit ?? 0,
      gate: _phase == RunPhase.gate ? _gateAt + 1 : 0,
      gates: math.max(1, _gates.length),
      hits: _hits,
      tries: _tries,
      finale: _phase == RunPhase.finale,
      options: s == null || _answered || (_phase != RunPhase.gate && _phase != RunPhase.road) ? const [] : s.options,
      message: _message,
      outcome: outcome ?? old.outcome,
    );
  }

  // ---- effects (forward x, screen y) ----

  void _burst(double x, double y, int ramp, {required int n, required double speed, bool paper = false, bool dust = false}) {
    if (reduced) return;
    for (var i = 0; i < n; i++) {
      final b = _bits[_bitAt];
      _bitAt = (_bitAt + 1) % _maxBits;
      final a = dust ? math.pi * (1.02 + 0.5 * _rng.nextDouble()) : _rng.nextDouble() * 2 * math.pi;
      final v = speed * _u * (0.4 + 0.6 * _rng.nextDouble());
      b
        ..on = true
        ..kind = dust ? 3 : (paper ? 2 : 0)
        ..ramp = ramp
        // it starts a little out, so the burst is open from its first frame
        ..x = x + math.cos(a) * v * 0.07
        ..y = y + math.sin(a) * v * (dust ? 0.02 : 0.07)
        ..vx = math.cos(a) * v
        ..vy = math.sin(a) * v * (dust ? 0.5 : 1)
        ..g = dust ? -40 * _u : 620 * _u
        ..age = 0
        ..life = dust ? 0.3 + 0.2 * _rng.nextDouble() : 0.45 + 0.45 * _rng.nextDouble()
        ..size = (paper ? 5 + 6 * _rng.nextDouble() : (dust ? 5 + 5 * _rng.nextDouble() : 2.4 + 3.4 * _rng.nextDouble())) * _u;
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
      ..size = _lane * 0.5;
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
      ..x = sx(x).clamp(tp.width / 2 + 6, math.max(tp.width / 2 + 6, _w - tp.width / 2 - 6))
      ..y = math.max(_top + tp.height, y);
  }

  // ───────────────────────────────────────────────────────────────────────────
  //  Drawing
  // ───────────────────────────────────────────────────────────────────────────

  static int _ramp(double a) => (a.clamp(0.0, 1.0) * kRunRamp).round();

  void _sprite(Canvas canvas, RunSheet sheet, int cell, double x, double y, {double kx = 1, double? ky, double alpha = 1}) {
    final s = sheet.sizes[cell];
    _img.color = _ramps[_rPaper][_ramp(alpha)];
    canvas.drawImageRect(sheet.image, sheet.src[cell], Rect.fromCenter(center: Offset(x, y), width: s.width * kx, height: s.height * (ky ?? kx)), _img);
  }

  void _turned(Canvas canvas, RunSheet sheet, int cell, double x, double y, double rot, {double kx = 1, double? ky, double alpha = 1}) {
    if (rot == 0) {
      _sprite(canvas, sheet, cell, x, y, kx: kx, ky: ky, alpha: alpha);
      return;
    }
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(rot);
    _sprite(canvas, sheet, cell, 0, 0, kx: kx, ky: ky, alpha: alpha);
    canvas.restore();
  }

  @override
  void paint(Canvas canvas) {
    final props = _props;
    if (props == null || _owl == null) return;
    for (final l in RunLayer.values) {
      _layer(canvas, l);
    }
    canvas.save();
    if (_shakeT > 0) canvas.translate(math.sin(_shakeT * 70) * 7 * _u * _shakeT / 0.28, 0);
    _paintBanner(canvas);
    _paintGates(canvas, props);
    _paintBlocks(canvas, props);
    _paintCoins(canvas, props);
    _paintOwl(canvas, props);
    _paintShown(canvas, props);
    _paintBits(canvas, props);
    _paintPops(canvas);
    canvas.restore();
  }

  void _layer(Canvas canvas, RunLayer l) {
    final img = _layers[l];
    if (img == null) return;
    final s = reduced && l != RunLayer.road ? 0.0 : runLayerSpeed(l);
    final top = _layerTop(l), h = _layerHeight(l), off = (_dist * s) % _tileW;
    final src = Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
    // whole pixels and no overlap where the tile is see-through: an overlap would be a line in the sky
    final clear = l == RunLayer.clouds;
    for (var x = rtl ? off - _tileW : -off; x < _w; x += _tileW) {
      if (x + _tileW > 0) canvas.drawImageRect(img, src, Rect.fromLTWH(clear ? x.roundToDouble() : x, top, clear ? _tileW : _tileW + 0.6, h), _bg);
    }
  }

  void _paintBanner(Canvas canvas) {
    final b = _banner;
    if (b == null || _bannerT <= 0) return;
    final age = 1.3 - _bannerT, out = (_bannerT / 0.2).clamp(0.0, 1.0);
    if (out < 0.05) return;
    canvas.save();
    canvas.translate(_w / 2, _top + (_ground - _top) * 0.2);
    if (!reduced) canvas.scale((0.7 + 0.3 * Curves.easeOutBack.transform((age / 0.3).clamp(0.0, 1.0))) * (0.6 + 0.4 * out));
    b.paint(canvas, Offset(-b.width / 2, -b.height / 2));
    canvas.restore();
  }

  double _bob(RunGate g, int lane) => reduced || g.state == RunGateState.come || g.state == RunGateState.passed ? 0 : math.sin(_time * 3 + lane * 1.3) * 3 * _u;

  void _paintGates(Canvas canvas, RunSheet props) {
    final past = _past, pastSheet = _pastSheet, sheet = _signSheet;
    if (past != null && pastSheet != null) _paintGate(canvas, props, past, pastSheet);
    if (sheet == null) return;
    for (var i = 0; i < _gates.length; i++) {
      _paintGate(canvas, props, _gates[i], sheet);
    }
  }

  void _paintGate(Canvas canvas, RunSheet props, RunGate g, RunSheet sheet) {
    if (g.state == RunGateState.waiting || g.end < -_lane) return;
    final h = runIslandHeight(_lane);
    for (final i in g.islands) {
      final s = sheet.sizes[i.$2];
      final y = _ground - i.$1 * _lane + _bob(g, i.$1);
      _sprite(canvas, sheet, i.$2, sx((g.front + g.end) / 2), y + h / 2 - h * kRunIslandTop, ky: 1, kx: (g.end - g.front + 12) / s.width);
    }
    for (final s in g.signs) {
      if (s.state == RunSignState.gone || s.state == RunSignState.reveal) continue;
      final x = sx(g.x + s.w / 2), y = _ground - signBottom(s) - s.h / 2 + _bob(g, s.lane);
      if (s.lane == 0 && s.state == RunSignState.up) {
        _p.color = _shade[_ramp(0.8)];
        canvas.drawOval(Rect.fromCenter(center: Offset(x, _ground + 3), width: s.w * 0.9, height: 8 * _u), _p);
      }
      switch (s.state) {
        case RunSignState.up:
          _sprite(canvas, sheet, s.cell, x, y);
        case RunSignState.burst:
          final k = s.t / 0.22;
          _sprite(canvas, sheet, s.cell, x, y, kx: reduced ? 1 : 1 + 0.3 * k, alpha: 1 - k);
        case RunSignState.hard:
          final a = ((0.55 - s.t) / 0.3).clamp(0.0, 1.0);
          _turned(canvas, sheet, s.cell, x, y + s.fall, rtl ? -s.rot : s.rot, alpha: a);
          _sprite(canvas, props, RunProp.cross, x, y + s.fall - s.h * 0.62, kx: 1.3, alpha: a);
        case RunSignState.fade:
          // the right one is marked on its way out
          if (s.option.correct) {
            _sprite(canvas, sheet, s.cell, x, y);
            _sprite(canvas, props, RunProp.check, x, y - s.h * 0.6, kx: 1.3);
          } else {
            _sprite(canvas, sheet, s.cell, x, y, kx: reduced ? 1 : 1 - s.t * 0.6, alpha: 1 - s.t / 0.35);
          }
        default:
          break;
      }
    }
  }

  void _paintBlocks(Canvas canvas, RunSheet props) {
    for (var i = 0; i < _maxBlocks; i++) {
      final b = _blocks[i];
      if (!b.on || b.x > _w + _lane) continue;
      final (bw, bh, hang) = runThingBox(b.thing);
      final fly = hang > 0 && !reduced && !b.hit ? math.sin(b.t * 4) * 0.025 * _lane : 0.0;
      final x = sx(b.x), y = _ground - b.y - bh * _lane / 2 + fly;
      if (!b.hit) {
        _p.color = _shade[_ramp(hang > 0 ? 0.6 : 1)];
        canvas.drawOval(Rect.fromCenter(center: Offset(x, _ground + 2), width: bw * _lane * (hang > 0 ? 0.7 : 1.1), height: 8 * _u), _p);
      }
      canvas.save();
      canvas.translate(x, y);
      if (rtl) canvas.scale(-1, 1);
      if (b.rot != 0) canvas.rotate(b.rot);
      _sprite(canvas, props, b.thing.index, 0, 0);
      canvas.restore();
    }
  }

  void _paintCoins(Canvas canvas, RunSheet props) {
    for (var i = 0; i < _maxCoins; i++) {
      final c = _coins[i];
      if (!c.on || c.x > _w + _lane * 0.4) continue;
      if (c.kind == 1) {
        _sprite(canvas, props, RunProp.glow, sx(c.x), _ground - c.y, kx: _lane * 0.75 / 134);
        _sprite(canvas, props, RunProp.shield, sx(c.x), _ground - c.y + (reduced ? 0 : math.sin(_time * 4) * 4 * _u));
        continue;
      }
      final turn = reduced ? 1.0 : 0.28 + 0.72 * math.cos(_time * 4.2 + c.phase).abs();
      _sprite(canvas, props, RunProp.coin, sx(c.x), _ground - c.y, kx: turn, ky: 1);
    }
  }

  int get _frame {
    if (_phase == RunPhase.won) return RunOwl.cheer + (reduced ? 0 : (_time * 5).floor() % RunOwl.cheers);
    if (_phase == RunPhase.lost) return RunOwl.stumble;
    if (_stumbleT > 0.12) return RunOwl.stumble + (reduced ? 0 : (_time * 13).floor() % RunOwl.stumbles);
    if (ducking && _grounded) return RunOwl.slide + (reduced ? 0 : (_time * 9).floor() % RunOwl.slides);
    if (!_grounded) {
      if (_flapT > 0) return RunOwl.flap + ((0.26 - _flapT) / 0.26 * RunOwl.flaps).floor().clamp(0, RunOwl.flaps - 1);
      return _vy > 0 ? RunOwl.rise : RunOwl.fall;
    }
    return (_stride % 1 * RunOwl.stride).floor() % RunOwl.stride;
  }

  void _paintOwl(Canvas canvas, RunSheet props) {
    final x = sx(owlX), feet = _ground - _y, dir = rtl ? -1.0 : 1.0;
    final floor = _grounded ? feet : _ground - (_y >= 2 * _lane && _over(2) ? 2 : (_y >= _lane && _over(1) ? 1 : 0)) * _lane;
    final up = ((floor - feet) / (_lane * 2)).clamp(0.0, 1.0);
    _p.color = _shade[_ramp(1 - up * 0.6)];
    canvas.drawOval(Rect.fromCenter(center: Offset(x, floor + 2), width: _lane * 0.62 * (1 - up * 0.45), height: 10 * _u), _p);
    if (_hot > 0.04) {
      final pulse = reduced ? 1.0 : 1 + 0.06 * math.sin(_time * 7);
      _sprite(canvas, props, RunProp.glow, x, feet - _lane * 0.34, kx: _lane * 1.45 / 134 * pulse, alpha: _hot * 0.85);
    }
    final frame = _frame, unit = _lane * _owlUnit;
    // the rush: streaks behind it, and the owl twice more in gold light
    if (!reduced && (_dashT > 0 || _hot > 0.5) && _v > 20 && _phase != RunPhase.won) {
      for (var i = 0; i < 5; i++) {
        final k = (_time * 2.6 + i * 0.37) % 1.0, yy = feet - _lane * (0.1 + 0.15 * i);
        _ring
          ..strokeWidth = 2.6 * _u
          ..color = _ramps[_rPaper][_ramp(0.7 * (1 - k))];
        final from = x - dir * _lane * (0.42 + 0.7 * k);
        canvas.drawLine(Offset(from, yy), Offset(from - dir * _lane * 0.3, yy), _ring);
      }
    }
    canvas.save();
    canvas.translate(x, feet);
    final tilt = _grounded || reduced ? 0.0 : (-_vy / _lane / 15).clamp(-0.22, 0.3);
    final sq = _squash.clamp(-0.26, 0.3);
    canvas.scale(dir * (1 + sq * 0.7), 1 - sq);
    if (tilt != 0) {
      canvas.translate(0, -_lane * 0.3);
      canvas.rotate(tilt);
      canvas.translate(0, _lane * 0.3);
    }
    // the cell's ground line is footY under its middle
    final cy = -RunOwl.footY * unit;
    // hurt: it blinks, as every arcade hero does
    final blink = _safeT > 0 && _phase != RunPhase.lesson && _stumbleT <= 0.1 && !reduced && (_time * 14).floor().isOdd;
    _sprite(canvas, _owl!, frame, 0, cy, alpha: blink ? 0.45 : 1);
    canvas.restore();
    if (_shield) _sprite(canvas, props, RunProp.bubble, x, feet - _lane * 0.36, kx: reduced ? 1 : 1 + 0.03 * math.sin(_time * 5));
    if (_stumbleT > 0.1 || _phase == RunPhase.lost) {
      for (var i = 0; i < 3; i++) {
        final a = (reduced ? 0.6 : _time * 5) + i * 2.094;
        _sprite(canvas, props, RunProp.star, x + dir * _lane * 0.2 + math.cos(a) * _lane * 0.3, feet - _lane * 0.74 + math.sin(a) * _lane * 0.08, kx: 0.75 + 0.25 * math.sin(a));
      }
    }
  }

  /// The right answer, held up in the sky.
  void _paintShown(Canvas canvas, RunSheet props) {
    final s = _shown, sheet = _signSheet;
    if (s == null || sheet == null || s.state != RunSignState.reveal) return;
    final k = reduced ? 1.0 : Curves.easeOutCubic.transform((s.t / 0.45).clamp(0.0, 1.0));
    final x = s.fromX + (shownX - s.fromX) * k, y = s.fromY + (shownY - s.fromY) * k;
    final g = 1 + 0.12 * k, pulse = reduced ? 1.0 : 1 + 0.04 * math.sin(s.t * 5);
    _sprite(canvas, props, RunProp.glow, x, y, kx: s.w * 1.8 / 134 * pulse, ky: s.h * 2.5 / 134 * pulse, alpha: k);
    _sprite(canvas, sheet, s.cell, x, y, kx: g);
    _sprite(canvas, props, RunProp.check, x + s.w * 0.5 * g, y - s.h * 0.5 * g, kx: 1.2, alpha: k);
  }

  /// A short field (a phone on its side) holds the sign up beside the lesson, not over it.
  bool get shownBeside => _h < 480;
  double get shownX => shownBeside ? sx(_w * 0.82) : _w / 2;
  double get shownY => shownBeside ? (_top + _ground) / 2 : _top + (_shown?.h ?? 64) * 0.6 + 24 * _u;

  /// Where the words of a lesson start: under the sign that is held up.
  double get lessonY => _shown == null || shownBeside ? _top + 10 * _u : shownY + _shown!.h * 0.56 + 18 * _u;

  void _paintBits(Canvas canvas, RunSheet props) {
    if (_alive == 0) return;
    for (var i = 0; i < _maxBits; i++) {
      final b = _bits[i];
      if (!b.on) continue;
      final k = (b.age / b.life).clamp(0.0, 1.0), x = sx(b.x);
      if (b.kind == 3) {
        final s = b.size * (1 + 1.4 * k) * 2 / props.sizes[RunProp.puff].width;
        _sprite(canvas, props, RunProp.puff, x, b.y, kx: s, alpha: 0.75 * (1 - k));
        continue;
      }
      final c = _ramps[b.ramp][_ramp(1 - k * k)];
      if (b.kind == 1) {
        _ring
          ..strokeWidth = 6 * _u * (1 - k)
          ..color = c;
        canvas.drawCircle(Offset(x, b.y), b.size * (0.7 + 1.0 * k), _ring);
        continue;
      }
      _p.color = c;
      if (b.kind == 2) {
        canvas.save();
        canvas.translate(x, b.y);
        canvas.rotate(b.age * 9 + i);
        canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: b.size * 1.7 * math.cos(b.age * 11 + i).abs() + 1.5, height: b.size), _p);
        canvas.restore();
      } else {
        canvas.drawCircle(Offset(x, b.y), b.size * (1 - 0.5 * k), _p);
      }
    }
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

  @override
  void onRemove() {
    input.removeEventListener(_onInput);
    _signJobs.clear();
    _dropArt(_signs);
    for (final s in {_props, _owl, _signSheet, _pastSheet}) {
      s?.dispose();
    }
    _props = _owl = _signSheet = _pastSheet = null;
    _past = null;
    for (final i in _layers.values) {
      i.dispose();
    }
    _layers.clear();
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
