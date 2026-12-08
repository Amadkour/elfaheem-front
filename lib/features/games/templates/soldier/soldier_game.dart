// lib/features/games/templates/soldier/soldier_game.dart — the Flame game of Soldier (v5 G4).
//
// A fenced training yard seen from above, a little from the front. The cadet walks in it (arrows / WASD / the
// stick), turns the paint blaster where the mouse is (or where it walks, or where a finger tapped) and shoots paint
// balls (Space / Enter / a click / the fire button; held = keeps shooting). The answers of the question stand in the
// yard as word boards: each comes up at a free spot, stays a few seconds (the bar on it), goes down and comes up
// somewhere else. Shoot the right one.
//
//   a choose round   the first board that is hit is the answer (`session.answer(i, value)`): right = points and a
//                    combo, wrong = a life; the round's clock running out = a life and no answer
//   a boss round     the boards fly as drones round a boss; a select_all boss has several right drones and sends
//                    ONE answer when the last is hit, a life is lost or the clock runs out: the list of the picks
//
// Three right answers are a level: the boards stay a shorter time, the drones fly faster, the clock is shorter
// (soldier_round.dart). The game keeps the hearts itself (`lives`, 0 = no limit) and ends the round with
// `session.finish('lives')` or `('done')`; a timer or a quit from outside stops it.
//
// 60 fps: the yard and every obstacle are pictures recorded once per layout; the paint balls, the splashes and the
// pop-up numbers come from fixed pools; a board's word is laid out once per round. `step` allocates no list, no
// Paint and no Path. Reduce motion: no particles, no shake, no bobbing, boards appear at once, and everything that
// counts time is slower. It is a GuardedFlame: the frame code is `step` / `paint`, never `update` / `render`.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart' show appText;
import 'package:flutter_education_app/features/games/core/flame_host.dart';
import 'package:flutter_education_app/features/games/core/game_input.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';

import 'soldier_art.dart';
import 'soldier_round.dart';

enum SoldierPhase { ready, play, settle, won, lost }

enum SoldierTargetState { hidden, rising, live, sinking, hit, dud, reveal, gone }

/// What the view turns into a sound or a vibration.
enum SoldierCue { shot, hit, miss, timeout, bossIn, bossHit, bossDown, levelUp, won, lost }

enum SoldierOutcome { won, lost }

/// What the panel and the end card show (plain values).
@immutable
class SoldierHud {
  const SoldierHud({
    this.lives = 0,
    this.maxLives = 0,
    this.points = 0,
    this.combo = 0,
    this.bestCombo = 0,
    this.round = 0,
    this.rounds = 0,
    this.level = 1,
    this.boss = false,
    this.multi = false,
    this.prompt = '',
    this.hits = 0,
    this.misses = 0,
    this.outcome,
  });

  final int lives, maxLives, points, combo, bestCombo, round, rounds, level, hits, misses;
  final bool boss, multi;
  final String prompt;
  final SoldierOutcome? outcome;

  /// Right answers out of every answer and every round that ran out, in per cent.
  int get accuracy => hits + misses == 0 ? 0 : (hits * 100 / (hits + misses)).round();
}

/// The words the game writes on the yard.
class SoldierLabels {
  const SoldierLabels({this.round = _round, this.level = _level, this.boss = 'BOSS', this.timeUp = 'Time is up'});
  final String Function(int n) round, level;
  final String boss, timeUp;

  static String _round(int n) => 'Round $n';
  static String _level(int n) => 'Level $n';
}

/// One word board.
class SoldierTarget {
  SoldierTarget(this.option, this.index);
  final SoldierOption option;
  final int index;

  bool get correct => option.correct;
  SoldierTargetState state = SoldierTargetState.hidden;

  /// The point on the ground under the board.
  double x = 0, y = 0;

  /// The board, and how high its lower edge is over the ground.
  double w = 0, h = 0, lift = 0;

  /// Seconds in [state]; seconds before a hidden board may come back.
  double t = 0, wait = 0;

  /// Seconds it still stays, out of [lifeMax].
  double life = 0, lifeMax = 1;
  double vx = 0, vy = 0;
  bool flying = false, picked = false;
  TextPainter? label;

  double get left => x - w / 2;
  double get right => x + w / 2;
  double get top => y - lift - h;
  double get bottom => y - lift;

  /// True while a paint ball can hit it.
  bool get shootable => state == SoldierTargetState.live || (state == SoldierTargetState.rising && t > 0.1);

  /// True while it is drawn.
  bool get shown => state != SoldierTargetState.hidden && state != SoldierTargetState.gone;
}

class _Obstacle {
  _Obstacle(this.kind, this.cx, this.base, double cell)
      : l = cx - cell * 0.36,
        t = base - cell * 0.3,
        r = cx + cell * 0.36,
        b = base + cell * 0.02,
        top = base - cell * (kind == SoldierObstacle.crate ? 0.74 : (kind == SoldierObstacle.bucket ? 0.6 : 0.5)),
        half = cell * (kind == SoldierObstacle.bucket ? 0.29 : 0.4);
  final SoldierObstacle kind;

  /// The middle of its foot.
  final double cx, base;

  /// What the cadet cannot walk into.
  final double l, t, r, b;

  /// The drawn body: from [top] to [base], [half] wide each side (what stops paint, what a board stays off).
  final double top, half;
}

class _Ball {
  bool on = false;
  double x = 0, y = 0, vx = 0, vy = 0, life = 0;
  int paint = 0;
}

class _Bit {
  double x = 0, y = 0, vx = 0, vy = 0, age = 0, life = 0, size = 0;
  Color color = const Color(0x00000000);

  /// 0 a drop of paint, 1 a star.
  int kind = 0;
}

class _Mark {
  double x = 0, y = 0, r = 0, age = 0;
  bool on = false;
  int paint = 0;
}

class _Pop {
  TextPainter? tp;
  double x = 0, y = 0, age = 0, life = 0;
  bool big = false;
}

class SoldierGame extends FlameGame with GuardedFlame {
  SoldierGame({
    required this.input,
    required this.session,
    required this.look,
    required this.rounds,
    this.plan,
    int lives = 0,
    this.speed = 3,
    this.textScale = 1,
    this.quiet = false,
    this.labels = const SoldierLabels(),
    int seed = 0,
  })  : maxLives = lives.clamp(0, 9),
        _lives = lives.clamp(0, 9),
        _seed = seed,
        _rng = math.Random(seed ^ 0x51ed) {
    for (var i = 0; i < _maxBalls; i++) {
      _balls.add(_Ball());
    }
    for (var i = 0; i < _maxBits; i++) {
      _bits.add(_Bit());
    }
    for (var i = 0; i < _maxMarks; i++) {
      _marks.add(_Mark());
    }
    for (var i = 0; i < _maxPops; i++) {
      _pops.add(_Pop());
    }
    input.addEventListener(_onInput);
    final first = rounds.isEmpty ? null : rounds.first;
    hud = ValueNotifier(SoldierHud(
      lives: _lives,
      maxLives: maxLives,
      round: 1,
      rounds: rounds.length,
      boss: first?.boss ?? false,
      multi: first?.multi ?? false,
      prompt: first?.prompt ?? '',
    ));
  }

  final GameInput input;
  final GameSession session;
  final SoldierLook look;
  final List<SoldierRound> rounds;

  /// Plans the questions not shown yet again when they changed (GameSession.replan); null = the first plan stays.
  final List<SoldierRound> Function(List<GameItem> left, int from)? plan;

  /// The hearts of a round; 0 = no limit.
  final int maxLives;

  /// The level's `speed` setting, 1..5.
  final int speed;
  final double textScale;

  /// A calm round: the clock of a round does not run.
  final bool quiet;
  final SoldierLabels labels;
  late final ValueNotifier<SoldierHud> hud;
  void Function(SoldierCue cue)? onCue;

  static const int _maxBalls = 14, _maxBits = 72, _maxMarks = 12, _maxPops = 6;
  static const double _riseS = 0.26, _sinkS = 0.2;

  final int _seed;
  final math.Random _rng;
  final List<_Ball> _balls = [];
  final List<_Bit> _bits = [];
  final List<_Mark> _marks = [];
  final List<_Pop> _pops = [];
  final List<_Obstacle> _obstacles = [];
  final List<SoldierTarget> _targets = [];
  final List<int> _picks = [];
  final Int32List _order = Int32List(48);
  final Float64List _orderY = Float64List(48);
  final SoldierPose _pose = SoldierPose()
    ..aim = -math.pi / 2
    ..facing = SoldierFacing.up;
  final Paint _p = Paint();
  final Paint _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final Map<SoldierObstacle, ui.Picture> _obstaclePics = {};
  ui.Picture? _ground, _fence;

  // layout
  double _inT = 0, _inB = 0, _inL = 0, _inR = 0;
  double _cell = 48;
  int _cols = 0, _rows = 0;
  Rect _field = Rect.zero;
  bool _ready = false;
  bool reduced = false;

  // the cadet
  double _x = 0, _y = 0, _vx = 0, _vy = 0;
  double _aimX = 0, _aimY = -1;
  double _cool = 0;
  bool _queued = false, _hasTap = false, _pointerMode = false;
  double _tapX = 0, _tapY = 0, _lastPx = double.nan, _lastPy = double.nan, _ptrIdle = 0;
  int _paint = 0;

  // the round
  SoldierPhase _phase = SoldierPhase.ready;
  SoldierRound? _round;
  int _roundIndex = -1, _spawnFrom = 0;
  double _phaseT = 0, _roundLeft = 0, _roundMax = 1, _endT = 0, _time = 0;
  bool _multiSent = false, _dead = false, _ended = false;
  int _lives, _points = 0, _combo = 0, _bestCombo = 0, _hits = 0, _misses = 0, _right = 0, _level = 1;
  int _bossHp = 0, _bossMax = 0;
  double _bossHurt = 0, _bossFall = 0, _bossX = 0, _bossY = 0;
  bool _bossBeaten = false;
  double _shakeT = 0, _shakeAmp = 0;
  int _bitCursor = 0, _markCursor = 0, _popCursor = 0, _bitsAlive = 0;
  final _Pop _banner = _Pop();

  // ---- what tests and the view read ----

  SoldierPhase get phase => _phase;
  SoldierRound? get round => _round;
  int get roundIndex => _roundIndex;
  List<SoldierTarget> get targets => _targets;
  Rect get field => _field;
  double get cell => _cell;
  int get cols => _cols;
  int get rows => _rows;
  int get obstacleCount => _obstacles.length;
  double get soldierX => _x;
  double get soldierY => _y;
  SoldierFacing get facing => _pose.facing;
  double get walkPhase => _pose.walk;
  int get walkFrame => soldierWalkFrame(_pose.walk);
  bool get walking => _pose.moving > 0.5;
  double get aim => _pose.aim;
  double get flash => _pose.flash;
  double get cheer => _pose.cheer;
  int get lives => _lives;
  int get points => _points;
  int get combo => _combo;
  int get level => _level;
  int get bossHp => _bossHp;
  double get roundLeft => _roundLeft;
  double get roundTime => _roundMax;
  double get shake => _shakeT;
  int get ballCount {
    var n = 0;
    for (final b in _balls) {
      if (b.on) n++;
    }
    return n;
  }

  int get particleCount => _bitsAlive;

  /// How many boards the yard shows at once.
  int get capacity => _capacity;
  int _capacity = kSoldierMaxOptions;

  /// How tall the cadet is drawn.
  double get soldierHeight => _cell * 1.25;
  double get _u => soldierHeight / 20;
  double get _chestX => _x;
  double get _chestY => _y - 7.4 * _u;

  /// Seconds a board stays at this level.
  double get wordLife => soldierWordLife(_level, speed: speed, slow: reduced);
  double get pace => soldierPace(_level, speed: speed, slow: reduced);

  @override
  Color backgroundColor() => look.outer;

  /// Reduce motion: the view tells the game (FlameHost.onReduceMotion).
  void setReduced(bool v) {
    if (reduced == v) return;
    reduced = v;
    if (v) {
      for (final b in _bits) {
        b.life = 0;
      }
      _bitsAlive = 0;
      _shakeT = 0;
    }
  }

  /// The parts of the canvas the page's own widgets cover (the question panel, the stick, the fire button).
  void setInsets({double top = 0, double bottom = 0, double left = 0, double right = 0}) {
    if (top == _inT && bottom == _inB && left == _inL && right == _inR) return;
    _inT = top;
    _inB = bottom;
    _inL = left;
    _inR = right;
    if (hasLayout) _layout();
  }

  /// Puts the cadet at ([x], [y]) of the yard, kept inside the field (tests, the preview).
  void placeSoldier(double x, double y) {
    _x = x.clamp(_minX, _maxX);
    _y = y.clamp(_minY, _maxY);
    _vx = 0;
    _vy = 0;
  }

  /// Turns the blaster to the point ([x], [y]) of the canvas.
  void aimAt(double x, double y) {
    final dx = x - _chestX, dy = y - _chestY;
    final d = math.sqrt(dx * dx + dy * dy);
    if (d < 3) return;
    _aimX = dx / d;
    _aimY = dy / d;
    _pose.aim = math.atan2(_aimY, _aimX);
    _pose.facing = soldierFacingOf(_aimX, _aimY, _pose.facing);
  }

  /// Lets go of the input and every painter and picture. Safe to call again (the view calls it, then Flame's
  /// [onRemove]).
  void close() {
    input.removeEventListener(_onInput);
    onCue = null;
    for (final t in _targets) {
      t.label?.dispose();
      t.label = null;
    }
    _banner.tp?.dispose();
    _banner.tp = null;
    for (final p in _pops) {
      p.tp?.dispose();
      p.tp = null;
    }
    _ground?.dispose();
    _ground = null;
    _fence?.dispose();
    _fence = null;
    for (final pic in _obstaclePics.values) {
      pic.dispose();
    }
    _obstaclePics.clear();
  }

  @override
  void onRemove() {
    close();
    super.onRemove();
  }

  void _onInput(GameInputEvent e) {
    // a click or a tap on the yard: the blaster turns to it before it fires
    if (e.action != GameAction.fire || !e.down || e.position == null) return;
    _tapX = e.position!.dx;
    _tapY = e.position!.dy;
    _hasTap = true;
  }

  // ---- layout ----

  double get _minX => _field.left + _cell * 0.3;
  double get _maxX => _field.right - _cell * 0.3;
  double get _minY => _field.top + _cell * 0.42;
  double get _maxY => _field.bottom - _cell * 0.1;

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _layout();
  }

  void _layout() {
    final w = size.x, h = size.y;
    if (w < 60 || h < 60) return;
    const m = 10.0;
    var l = _inL + m, r = w - _inR - m, t = _inT + m, b = h - _inB - m;
    // insets that leave no yard (a tiny window): the yard takes what there is
    if (r - l < 150) {
      l = m;
      r = w - m;
    }
    if (b - t < 150) {
      t = math.min(t, h * 0.34);
      b = h - m;
    }
    final aw = r - l, ah = b - t;
    // a tile: about a sixth of the short side; the far fence and the near one need 0.6 + 0.4 of a tile
    var cell = (math.min(aw, ah) / 6).clamp(38.0, 68.0);
    cell = math.min(cell, math.min(aw / 5, ah / 4.4));
    final cols = math.max(4, math.min(16, (aw / cell).floor()));
    final rows = math.max(3, math.min(9, ((ah - cell) / cell).floor()));
    final fw = cols * cell, fh = rows * cell;
    final left = l + (aw - fw) / 2;
    final top = t + cell * 0.6 + math.max(0.0, ah - cell - fh) / 2;
    final old = _field;
    _cell = cell;
    _cols = cols;
    _rows = rows;
    _field = Rect.fromLTWH(left, top, fw, fh);
    // the same seed puts them on the same tiles of the same grid
    _buildObstacles();
    if (!_ready) {
      _x = _field.center.dx;
      _y = _field.bottom - cell * 0.9;
    } else if (old.width > 0 && old.height > 0) {
      _x = _field.left + (_x - old.left) / old.width * fw;
      _y = _field.top + (_y - old.top) / old.height * fh;
    }
    _x = _x.clamp(_minX, _maxX);
    _y = _y.clamp(_minY, _maxY);
    _unstick();
    _record();
    _ready = true;
    for (final t in _targets) {
      _measure(t);
    }
    _fitCapacity();
    for (final t in _targets) {
      if (t.shown) _place(t, force: true);
    }
    _bossX = _field.center.dx;
    _bossY = _field.top + cell * 0.55;
  }

  void _buildObstacles() {
    _obstacles.clear();
    final r = math.Random(_seed * 31 + 7);
    final want = (_cols * _rows * 0.075).round().clamp(2, 9);
    final homeC = _cols ~/ 2, homeR = _rows - 1;
    final taken = <int>{};
    var tries = 0;
    while (_obstacles.length < want && tries++ < 200) {
      final c = r.nextInt(_cols), row = r.nextInt(_rows);
      // the cadet's start and the tiles round it stay free; no two obstacles touch, so nothing is walled in
      if ((c - homeC).abs() <= 1 && (row - homeR).abs() <= 1) continue;
      var near = false;
      for (var dy = -1; dy <= 1 && !near; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          if (taken.contains((row + dy) * 100 + c + dx)) near = true;
        }
      }
      if (near) continue;
      taken.add(row * 100 + c);
      final kind = SoldierObstacle.values[(c * 3 + row * 5 + _obstacles.length) % SoldierObstacle.values.length];
      _obstacles.add(_Obstacle(kind, _field.left + (c + 0.5) * _cell, _field.top + (row + 1) * _cell - _cell * 0.14, _cell));
    }
  }

  void _record() {
    final sz = Size(size.x, size.y);
    var rec = ui.PictureRecorder();
    paintSoldierGround(Canvas(rec), sz, _field, _cell, _cols, _rows, look, _seed);
    _ground?.dispose();
    _ground = rec.endRecording();
    rec = ui.PictureRecorder();
    paintSoldierFence(Canvas(rec), _field, _cell, look);
    _fence?.dispose();
    _fence = rec.endRecording();
    for (final kind in SoldierObstacle.values) {
      rec = ui.PictureRecorder();
      paintSoldierObstacle(Canvas(rec), kind, _cell, look);
      _obstaclePics[kind]?.dispose();
      _obstaclePics[kind] = rec.endRecording();
    }
  }

  // ---- the cadet ----

  bool _blocked(double x, double y) {
    if (x < _minX || x > _maxX || y < _minY || y > _maxY) return true;
    final l = x - _cell * 0.24, r = x + _cell * 0.24, t = y - _cell * 0.16, b = y + _cell * 0.04;
    for (final o in _obstacles) {
      if (l < o.r && r > o.l && t < o.b && b > o.t) return true;
    }
    return false;
  }

  /// After a new layout the cadet may stand in an obstacle: step out to the nearest free place.
  void _unstick() {
    if (!_blocked(_x, _y)) return;
    for (var ring = 1; ring < 40; ring++) {
      final d = ring * _cell * 0.2;
      for (var i = 0; i < 12; i++) {
        final a = i * math.pi / 6;
        final x = _x + math.cos(a) * d, y = _y + math.sin(a) * d;
        if (!_blocked(x, y)) {
          _x = x;
          _y = y;
          return;
        }
      }
    }
  }

  void _stepSoldier(double dt) {
    final over = _phase == SoldierPhase.won || _phase == SoldierPhase.lost;
    final axis = over ? Offset.zero : input.axis;
    final walk = _cell * 4.4;
    final k = 1 - math.exp(-dt * 16);
    _vx += (axis.dx * walk - _vx) * k;
    _vy += (axis.dy * walk - _vy) * k;
    final x0 = _x, y0 = _y;
    final nx = _x + _vx * dt;
    if (_blocked(nx, _y)) {
      _vx = 0;
    } else {
      _x = nx;
    }
    final ny = _y + _vy * dt;
    if (_blocked(_x, ny)) {
      _vy = 0;
    } else {
      _y = ny;
    }
    final dx = _x - x0, dy = _y - y0;
    final moved = math.sqrt(dx * dx + dy * dy);
    final going = moved > walk * dt * 0.2;
    _pose.moving += ((going ? 1.0 : 0.0) - _pose.moving) * (1 - math.exp(-dt * 14));
    if (going) {
      // one cycle = two steps = a tile and a bit
      _pose.walk = (_pose.walk + moved / (_cell * 1.15)) % 1.0;
    } else if (_pose.moving < 0.05) {
      _pose.walk = 0;
    }
    // where the blaster points: the mouse while it moves, else the way the cadet walks
    final ptr = over ? null : input.pointer;
    if (_hasTap) {
      _hasTap = false;
      if (!over) {
        aimAt(_tapX, _tapY);
        _pointerMode = ptr != null;
        _ptrIdle = 0;
      }
    }
    if (ptr == null) {
      _pointerMode = false;
      _lastPx = double.nan;
    } else if (_lastPx.isNaN) {
      // a mouse that only rests on the yard does not take the aim
      _lastPx = ptr.dx;
      _lastPy = ptr.dy;
    } else if ((ptr.dx - _lastPx).abs() > 0.5 || (ptr.dy - _lastPy).abs() > 0.5) {
      _lastPx = ptr.dx;
      _lastPy = ptr.dy;
      _pointerMode = true;
      _ptrIdle = 0;
    } else {
      _ptrIdle += dt;
      if (_ptrIdle > 1.5 && axis != Offset.zero) _pointerMode = false;
    }
    if (_pointerMode && ptr != null) {
      aimAt(ptr.dx, ptr.dy);
    } else if (axis != Offset.zero) {
      final d = axis.distance;
      _aimX = axis.dx / d;
      _aimY = axis.dy / d;
      _pose.aim = math.atan2(_aimY, _aimX);
      _pose.facing = soldierFacingOf(_aimX, _aimY, _pose.facing);
    }
    _pose.time = _time;
    _pose.paint = _paint;
    if (_pose.recoil > 0) _pose.recoil = math.max(0, _pose.recoil - dt / 0.14);
    if (_pose.flash > 0) _pose.flash = math.max(0, _pose.flash - dt / 0.11);
    if (_pose.hurt > 0) _pose.hurt = math.max(0, _pose.hurt - dt / 0.5);
    final cheer = _phase == SoldierPhase.won ? 1.0 : 0.0;
    _pose.cheer += (cheer - _pose.cheer) * (1 - math.exp(-dt * 10));
  }

  void _stepFire(double dt) {
    _cool -= dt;
    final pressed = input.take(GameAction.fire) + input.take(GameAction.confirm);
    final can = _phase == SoldierPhase.ready || _phase == SoldierPhase.play || _phase == SoldierPhase.settle;
    if (!can) {
      _queued = false;
      return;
    }
    if (pressed > 0) _queued = true;
    if (_cool > 0 || !(_queued || input.firing || input.held(GameAction.confirm))) return;
    _queued = false;
    _cool = 0.27;
    _shoot();
  }

  void _shoot() {
    _Ball? ball;
    for (final b in _balls) {
      if (!b.on) {
        ball = b;
        break;
      }
    }
    if (ball == null) return;
    final v = _cell * 12.5, reach = kSoldierMuzzle * _u;
    ball
      ..on = true
      ..x = _chestX + _aimX * reach
      ..y = _chestY + _aimY * reach
      ..vx = _aimX * v
      ..vy = _aimY * v
      ..life = 1.5
      ..paint = _paint;
    _pose.recoil = 1;
    _pose.flash = 1;
    _paint = (_paint + 1) % look.paints.length;
    onCue?.call(SoldierCue.shot);
  }

  void _stepBalls(double dt) {
    final rad = _cell * 0.1;
    for (final b in _balls) {
      if (!b.on) continue;
      b.life -= dt;
      if (b.life <= 0) {
        b.on = false;
        continue;
      }
      final dist = math.sqrt(b.vx * b.vx + b.vy * b.vy) * dt;
      final n = math.max(1, (dist / (_cell * 0.22)).ceil());
      final sx = b.vx * dt / n, sy = b.vy * dt / n;
      for (var i = 0; i < n && b.on; i++) {
        b.x += sx;
        b.y += sy;
        if (b.x < -rad || b.y < -rad || b.x > size.x + rad || b.y > size.y + rad) {
          b.on = false;
          break;
        }
        SoldierTarget? hit;
        for (final t in _targets) {
          if (t.shootable && b.x > t.left - rad && b.x < t.right + rad && b.y > t.top - rad && b.y < t.bottom + rad) {
            hit = t;
            break;
          }
        }
        if (hit != null) {
          b.on = false;
          _splash(b.x, b.y, b.paint, mark: false);
          _hitTarget(hit);
          break;
        }
        for (final o in _obstacles) {
          if (o.kind.stopsPaint && b.x > o.cx - o.half && b.x < o.cx + o.half && b.y > o.top && b.y < o.base) {
            b.on = false;
            _splash(b.x, b.y, b.paint, mark: true);
            break;
          }
        }
      }
    }
  }

  // ---- the boards ----

  void _measure(SoldierTarget t) {
    final c = _cell;
    final font = (15.0 * textScale).clamp(13.0, 24.0);
    final padX = c * 0.24;
    final maxW = math.max(c * 1.4, math.min(_field.width * 0.5, c * 4.6) - padX * 2);
    final rtl = _rtl(t.option.text);
    t.label?.dispose();
    final tp = TextPainter(
      text: TextSpan(text: t.option.text, style: appText(font, w: FontWeight.w800, c: look.ink, h: 1.25)),
      textAlign: TextAlign.center,
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      maxLines: 2,
      ellipsis: '…',
    )..layout(maxWidth: maxW);
    t.label = tp;
    t.flying = _round?.boss ?? false;
    t.w = math.max(c * 1.5, tp.width + padX * 2);
    t.h = math.max(c * 0.74, tp.height + c * 0.36);
    t.lift = t.flying ? c * 0.8 : c * 0.46;
  }

  static bool _rtl(String s) {
    for (final r in s.runes) {
      if (r >= 0x0590 && r <= 0x08FF) return true;
    }
    return false;
  }

  void _fitCapacity() {
    if (_targets.isEmpty) return;
    var area = 0.0;
    for (final t in _targets) {
      area += (t.w + _cell * 0.4) * (t.h + t.lift + _cell * 0.4);
    }
    area /= _targets.length;
    _capacity = math.max(2, math.min(_targets.length, (_field.width * _field.height / (area * 2.4)).floor()));
  }

  int get _shownCount {
    var n = 0;
    for (final t in _targets) {
      if (t.shown) n++;
    }
    return n;
  }

  /// Finds [t] a free spot: inside the field, off the other boards, the obstacles, the boss and the cadet. False
  /// when the yard is full (then [force] puts it anywhere inside).
  bool _place(SoldierTarget t, {bool force = false}) {
    final c = _cell;
    final rotor = t.flying ? c * 0.24 : 0.0;
    _bossX = _field.center.dx;
    _bossY = _field.top + c * 0.55;
    final x0 = _field.left + t.w / 2 + 3, x1 = _field.right - t.w / 2 - 3;
    final y0 = _highest(t), y1 = _field.bottom - c * 0.12;
    final spanX = math.max(0.0, x1 - x0), spanY = math.max(0.0, y1 - y0);
    final pad = c * 0.14;
    var x = _field.center.dx, y = (y0 + y1) / 2;
    for (var i = 0; i < 60; i++) {
      x = spanX <= 0 ? _field.center.dx : x0 + _rng.nextDouble() * spanX;
      y = spanY <= 0 ? y1 : y0 + _rng.nextDouble() * spanY;
      final l = x - t.w / 2 - pad, r = x + t.w / 2 + pad, tp = y - t.lift - t.h - pad - rotor, b = y - t.lift + pad;
      var free = true;
      for (final o in _targets) {
        if (identical(o, t) || !o.shown) continue;
        if (l < o.right && r > o.left && tp < o.bottom && b > o.top) {
          free = false;
          break;
        }
      }
      // the second half of the tries only keeps the boards off each other
      if (free && i < 36) {
        for (final o in _obstacles) {
          if (l < o.cx + o.half && r > o.cx - o.half && tp < o.base && y > o.top) {
            free = false;
            break;
          }
        }
        final dx = x - _chestX, dy = (y - t.lift - t.h / 2) - _chestY;
        if (free && dx * dx + dy * dy < c * c * 3.6) free = false;
      }
      if (free) {
        t.x = x;
        t.y = y;
        return true;
      }
    }
    if (force) {
      t.x = x;
      t.y = y;
    }
    return force;
  }

  /// The highest ground point a board may stand over: under the far fence (a board may lean over it a little), and
  /// in a boss round under the boss, so no drone hides behind it.
  double _highest(SoldierTarget t) {
    final c = _cell;
    if (t.flying) {
      final under = _bossY + _bossW * 0.3 + c * 0.3;
      final y = under + t.lift + t.h;
      // a yard too low for both: the drones share the boss's height
      return y < _field.bottom - c * 0.6 ? y : _field.top + t.lift + t.h;
    }
    return math.max(_field.top + t.lift + t.h - c * 0.3, _inT + 6 + t.lift + t.h);
  }

  double get _bossW => math.min(_cell * 2.6, _field.width * 0.36);

  void _show(SoldierTarget t) {
    t.state = reduced ? SoldierTargetState.live : SoldierTargetState.rising;
    t.t = 0;
    t.lifeMax = wordLife * (0.85 + _rng.nextDouble() * 0.3);
    t.life = t.lifeMax;
    if (t.flying) {
      final a = _rng.nextDouble() * math.pi * 2;
      t.vx = math.cos(a);
      t.vy = math.sin(a) * 0.6;
    }
  }

  void _stepTargets(double dt) {
    final play = _phase == SoldierPhase.play;
    final n = _targets.length;
    for (var j = 0; j < n; j++) {
      // a different board gets the first free place each time, so every word has its turn
      final t = _targets[(j + _spawnFrom) % n];
      t.t += dt;
      switch (t.state) {
        case SoldierTargetState.hidden:
          if (!play) break;
          t.wait -= dt;
          if (t.wait <= 0 && _shownCount < _capacity && _place(t)) {
            _show(t);
            _spawnFrom = (_spawnFrom + 1) % n;
          }
        case SoldierTargetState.rising:
          if (t.t >= _riseS) {
            t.state = SoldierTargetState.live;
            t.t = 0;
          }
        case SoldierTargetState.live:
          if (!play) break;
          t.life -= dt;
          if (t.flying) _fly(t, dt);
          if (t.life <= 0) {
            t.state = reduced ? SoldierTargetState.hidden : SoldierTargetState.sinking;
            t.t = 0;
            t.wait = (0.45 + _rng.nextDouble() * 0.5) / pace;
          }
        case SoldierTargetState.sinking:
          if (t.t >= _sinkS) {
            t.state = SoldierTargetState.hidden;
            t.t = 0;
            if (t.wait <= 0) t.wait = (0.45 + _rng.nextDouble() * 0.5) / pace;
          }
        case SoldierTargetState.hit:
          if (t.t >= 0.6) t.state = SoldierTargetState.gone;
        case SoldierTargetState.dud:
          if (t.t >= 1.0) t.state = SoldierTargetState.gone;
        case SoldierTargetState.reveal:
        case SoldierTargetState.gone:
          break;
      }
    }
  }

  void _fly(SoldierTarget t, double dt) {
    final c = _cell, v = c * 0.95 * pace;
    t.x += t.vx * v * dt;
    t.y += t.vy * v * dt;
    final x0 = _field.left + t.w / 2 + 3, x1 = _field.right - t.w / 2 - 3;
    final y0 = _highest(t), y1 = _field.bottom - c * 0.12;
    if (t.x < x0) {
      t.x = x0;
      t.vx = t.vx.abs();
    } else if (t.x > x1) {
      t.x = math.max(x0, x1);
      t.vx = -t.vx.abs();
    }
    if (t.y < y0) {
      t.y = y0;
      t.vy = t.vy.abs();
    } else if (t.y > y1) {
      t.y = math.max(y0, y1);
      t.vy = -t.vy.abs();
    }
    // two drones that meet turn away from each other, so no word hides another
    for (final o in _targets) {
      if (identical(o, t) || !o.shown) continue;
      if (t.left < o.right && t.right > o.left && t.top < o.bottom && t.bottom > o.top) {
        if (t.x < o.x) {
          t.vx = -t.vx.abs();
        } else {
          t.vx = t.vx.abs();
        }
        if (t.y < o.y) {
          t.vy = -t.vy.abs();
        } else {
          t.vy = t.vy.abs();
        }
      }
    }
  }

  // ---- the round ----

  void _startRound(int i) {
    final r = rounds[i];
    _roundIndex = i;
    _round = r;
    session.show(r.item);
    _picks.clear();
    _multiSent = false;
    _phase = SoldierPhase.ready;
    _phaseT = i == 0 ? 1.0 : 0.7;
    for (final t in _targets) {
      t.label?.dispose();
    }
    _targets.clear();
    for (var k = 0; k < r.options.length; k++) {
      _targets.add(SoldierTarget(r.options[k], k));
    }
    // the right word is not always the first to come up
    final first = _rng.nextInt(_targets.length);
    for (var k = 0; k < _targets.length; k++) {
      final t = _targets[(first + k) % _targets.length];
      _measure(t);
      t.wait = 0.05 + k * 0.28 / pace;
    }
    _spawnFrom = first;
    _fitCapacity();
    _bossMax = r.boss ? math.max(1, r.rightCount) : 0;
    _bossHp = _bossMax;
    _bossHurt = 0;
    _bossFall = 0;
    _bossBeaten = false;
    _roundMax = soldierRoundTime(_level, speed: speed, slow: reduced, boss: r.boss);
    _roundLeft = _roundMax;
    _say(r.boss ? labels.boss : labels.round(i + 1), r.boss ? look.gold : look.paper);
    if (r.boss) onCue?.call(SoldierCue.bossIn);
    _pushHud();
  }

  void _stepRound(double dt) {
    switch (_phase) {
      case SoldierPhase.ready:
        _phaseT -= dt;
        if (_phaseT <= 0) _phase = SoldierPhase.play;
      case SoldierPhase.play:
        if (quiet) break;
        _roundLeft -= dt;
        if (_roundLeft <= 0) _timeout();
      case SoldierPhase.settle:
        _phaseT -= dt;
        if (_phaseT > 0) break;
        if (!_dead && plan != null) session.replan(rounds, _roundIndex + 1, (r) => r.item, plan!);
        if (_dead) {
          _end(SoldierOutcome.lost);
        } else if (_roundIndex + 1 < rounds.length) {
          _startRound(_roundIndex + 1);
        } else {
          _end(SoldierOutcome.won);
        }
      case SoldierPhase.won:
      case SoldierPhase.lost:
        if (_endT <= 0) break;
        _endT -= dt;
        // the cheer (or the sigh) first, then the round's result
        if (_endT <= 0 && !session.finished) session.finish(_phase == SoldierPhase.won ? 'done' : 'lives');
    }
  }

  void _end(SoldierOutcome outcome) {
    if (_ended) return;
    _ended = true;
    final won = outcome == SoldierOutcome.won;
    _phase = won ? SoldierPhase.won : SoldierPhase.lost;
    _endT = won ? 1.5 : 1.1;
    for (final t in _targets) {
      if (t.state == SoldierTargetState.live || t.state == SoldierTargetState.rising) {
        t.state = SoldierTargetState.sinking;
        t.t = 0;
      }
    }
    if (won) {
      _burst(_x, _chestY - _cell * 0.6, look.gold, look.paints[0], n: 30, speed: 420, stars: 10);
    }
    onCue?.call(won ? SoldierCue.won : SoldierCue.lost);
    _pushHud(outcome: outcome);
  }

  /// The timer, a quit or the session's own lives ended the round: stop where it is.
  void _stoppedOutside() {
    if (_ended) return;
    _ended = true;
    _endT = 0;
    final full = session.maxScore > 0 && session.score >= session.maxScore;
    _phase = full ? SoldierPhase.won : SoldierPhase.lost;
    _pushHud(outcome: full ? SoldierOutcome.won : SoldierOutcome.lost);
  }

  void _settle(double seconds) {
    _phase = SoldierPhase.settle;
    _phaseT = reduced ? seconds * 0.8 : seconds;
    for (final t in _targets) {
      if (t.state == SoldierTargetState.live || t.state == SoldierTargetState.rising) {
        t.state = SoldierTargetState.sinking;
        t.t = 0;
        t.wait = 99;
      }
    }
  }

  /// The learner hid this question: the boards sink and the next round comes, with no answer and no lost heart.
  void leave() {
    if (_round == null || (_phase != SoldierPhase.ready && _phase != SoldierPhase.play)) return;
    _multiSent = true;
    _picks.clear();
    _settle(0.45);
  }

  void _hitTarget(SoldierTarget t) {
    final r = _round;
    if (r == null || _phase != SoldierPhase.play) return;
    if (r.multi) {
      _hitMulti(t, r);
      return;
    }
    if (session.answer(r.item, t.option.value) == null) return;
    if (t.correct) {
      _score(t, r.boss ? kSoldierBossPoints : kSoldierHitPoints);
      if (r.boss) {
        _bossHp = 0;
        _bossDown();
      }
      _rightAnswer();
      _settle(r.boss ? 1.4 : 0.95);
    } else {
      t.state = SoldierTargetState.dud;
      t.t = 0;
      _misses++;
      _revealRight();
      _settle(1.3);
      _loseLife(SoldierCue.miss);
    }
  }

  void _hitMulti(SoldierTarget t, SoldierRound r) {
    if (t.picked) return;
    t.picked = true;
    _picks.add(t.option.value);
    if (t.correct) {
      _score(t, kSoldierBossPoints);
      _bossHp = math.max(0, _bossHp - 1);
      _bossHurt = 1;
      if (_bossHp > 0) {
        onCue?.call(SoldierCue.bossHit);
        return;
      }
      _sendMulti();
      _points += kSoldierBossBonus;
      _pop('+$kSoldierBossBonus', _bossX, _bossY, look.gold);
      _bossDown();
      _rightAnswer();
      _settle(1.5);
      return;
    }
    t.state = SoldierTargetState.dud;
    t.t = 0;
    _misses++;
    _loseLife(SoldierCue.miss);
    if (_dead) {
      // the last life: the boss still owes its answer
      _sendMulti();
      _revealRight();
      _settle(1.3);
    }
  }

  void _sendMulti() {
    final r = _round;
    if (r == null || !r.multi || _multiSent) return;
    _multiSent = true;
    session.answer(r.item, r.multiAnswer(_picks));
  }

  void _timeout() {
    final r = _round;
    if (r == null) return;
    _roundLeft = 0;
    _sendMulti();
    _misses++;
    _say(labels.timeUp, look.paper);
    _revealRight();
    _settle(1.4);
    _loseLife(SoldierCue.timeout);
  }

  /// Shows where the right word was (the ones not found yet).
  void _revealRight() {
    for (final t in _targets) {
      if (!t.correct || t.picked || t.state == SoldierTargetState.hit) continue;
      if (!t.shown) _place(t, force: true);
      t.state = SoldierTargetState.reveal;
      t.t = 0;
    }
  }

  void _rightAnswer() {
    _right++;
    final level = soldierLevel(_right);
    if (level == _level) return;
    _level = level;
    _pushHud();
    if (_roundIndex + 1 < rounds.length) {
      _say(labels.level(level), look.gold);
      onCue?.call(SoldierCue.levelUp);
    }
  }

  void _score(SoldierTarget t, int base) {
    _combo++;
    if (_combo > _bestCombo) _bestCombo = _combo;
    final gain = base * soldierMultiplier(_combo);
    _points += gain;
    _hits++;
    t.state = SoldierTargetState.hit;
    t.t = 0;
    final cx = t.x, cy = t.y - t.lift - t.h / 2;
    _burst(cx, cy, look.gold, look.success, n: 20, speed: 300, stars: 7);
    _pop('+$gain', cx, t.top - 6, look.gold);
    onCue?.call(SoldierCue.hit);
    _pushHud();
  }

  void _bossDown() {
    _bossBeaten = true;
    _bossFall = 0.001;
    _burst(_bossX, _bossY, look.gold, look.paints[0], n: 26, speed: 380, stars: 10);
    onCue?.call(SoldierCue.bossDown);
    _pushHud();
  }

  void _loseLife(SoldierCue cue) {
    _combo = 0;
    _pose.hurt = 1;
    // a calm round never shakes
    if (!reduced && !quiet) {
      _shakeT = 0.3;
      _shakeAmp = _cell * 0.09;
    }
    if (maxLives > 0 && _lives > 0) {
      _lives--;
      session.loseLife();
      if (_lives == 0) _dead = true;
    }
    onCue?.call(cue);
    _pushHud();
  }

  void _pushHud({SoldierOutcome? outcome}) {
    final r = _round;
    hud.value = SoldierHud(
      lives: _lives,
      maxLives: maxLives,
      points: _points,
      combo: _combo,
      bestCombo: _bestCombo,
      round: _roundIndex + 1,
      rounds: rounds.length,
      level: _level,
      boss: r?.boss ?? false,
      multi: r?.multi ?? false,
      prompt: r?.prompt ?? '',
      hits: _hits,
      misses: _misses,
      outcome: outcome ?? hud.value.outcome,
    );
  }

  // ---- effects (all from pools) ----

  void _burst(double x, double y, Color a, Color b, {required int n, required double speed, int stars = 0}) {
    if (reduced) return;
    for (var i = 0; i < n; i++) {
      final bit = _bits[_bitCursor];
      _bitCursor = (_bitCursor + 1) % _maxBits;
      final ang = _rng.nextDouble() * math.pi * 2, v = speed * (0.35 + _rng.nextDouble() * 0.65) * _cell / 48;
      bit
        ..x = x
        ..y = y
        ..vx = math.cos(ang) * v
        ..vy = math.sin(ang) * v
        ..age = 0
        ..life = 0.45 + _rng.nextDouble() * 0.35
        ..size = _cell * (0.05 + _rng.nextDouble() * 0.06)
        ..color = i.isEven ? a : b
        ..kind = i < stars ? 1 : 0;
    }
  }

  void _splash(double x, double y, int paint, {required bool mark}) {
    _burst(x, y, look.paints[paint % look.paints.length], look.paper, n: 7, speed: 190);
    if (!mark) return;
    final m = _marks[_markCursor];
    _markCursor = (_markCursor + 1) % _maxMarks;
    m
      ..on = true
      ..x = x
      ..y = y
      ..r = _cell * (0.1 + _rng.nextDouble() * 0.05)
      ..age = 0
      ..paint = paint;
  }

  TextPainter _text(String s, double font, Color color) => TextPainter(
        text: TextSpan(
          text: s,
          style: appText(font * textScale.clamp(1.0, 1.3), w: FontWeight.w900, c: color, h: 1.15).copyWith(
            shadows: [Shadow(color: look.ink.withValues(alpha: 0.75), blurRadius: 0, offset: const Offset(0, 2))],
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: _rtl(s) ? TextDirection.rtl : TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: math.max(120, size.x - 24));

  void _pop(String s, double x, double y, Color color) {
    final p = _pops[_popCursor];
    _popCursor = (_popCursor + 1) % _maxPops;
    p.tp?.dispose();
    p
      ..tp = _text(s, 20, color)
      ..x = x
      ..y = y
      ..age = 0
      ..life = 0.9;
  }

  /// A word across the yard: the round, the level, the boss.
  void _say(String s, Color color) {
    _banner.tp?.dispose();
    _banner
      ..tp = _text(s, 30, color)
      ..age = 0
      ..life = 1.25;
  }

  void _stepFx(double dt) {
    var alive = 0;
    for (final b in _bits) {
      if (b.age >= b.life) continue;
      b.age += dt;
      b.x += b.vx * dt;
      b.y += b.vy * dt;
      final drag = math.exp(-dt * 4.2);
      b.vx *= drag;
      b.vy *= drag;
      if (b.age < b.life) alive++;
    }
    _bitsAlive = alive;
    for (final m in _marks) {
      if (!m.on) continue;
      m.age += dt;
      if (m.age > 7) m.on = false;
    }
    for (final p in _pops) {
      if (p.tp != null && p.age < p.life) p.age += dt;
    }
    if (_banner.tp != null && _banner.age < _banner.life) _banner.age += dt;
    if (_shakeT > 0) _shakeT = math.max(0, _shakeT - dt);
    if (_bossHurt > 0) _bossHurt = math.max(0, _bossHurt - dt / 0.45);
    if (_bossFall > 0) _bossFall += dt;
  }

  // ---- the frame ----

  @override
  void step(double dt) {
    if (!_ready || dt <= 0 || session.paused) return;
    if (dt > 0.05) dt = 0.05;
    _time += dt;
    // the first round starts with the first frame (a layout pass must not change what the panel listens to)
    if (_roundIndex < 0 && !_ended) {
      if (rounds.isEmpty) {
        _ended = true;
        _phase = SoldierPhase.won;
        _endT = 0.2;
      } else {
        _startRound(0);
      }
    }
    if (session.finished) _stoppedOutside();
    _stepSoldier(dt);
    _stepFire(dt);
    _stepBalls(dt);
    _stepRound(dt);
    _stepTargets(dt);
    _stepFx(dt);
  }

  @override
  void paint(Canvas canvas) {
    final ground = _ground;
    if (!_ready || ground == null) return;
    final c = _cell;
    canvas.save();
    if (_shakeT > 0 && !reduced) {
      final k = _shakeT / 0.3 * _shakeAmp;
      canvas.translate(math.sin(_time * 71) * k, math.cos(_time * 57) * k);
    }
    canvas.drawPicture(ground);
    // paint that missed stays on the things it hit for a while
    for (final m in _marks) {
      if (!m.on) continue;
      final a = m.age > 5.5 ? (1 - (m.age - 5.5) / 1.5).clamp(0.0, 1.0) : 1.0;
      _p.color = look.paints[m.paint % look.paints.length].withValues(alpha: 0.85 * a);
      canvas.drawCircle(Offset(m.x, m.y), m.r, _p);
      canvas.drawCircle(Offset(m.x + m.r * 1.1, m.y + m.r * 0.5), m.r * 0.4, _p);
      canvas.drawCircle(Offset(m.x - m.r * 0.8, m.y + m.r * 0.9), m.r * 0.32, _p);
    }
    final playing = _phase != SoldierPhase.won && _phase != SoldierPhase.lost;
    if (_round?.boss ?? false) {
      // the boss's shadow on the grass
      _p.color = look.shadow;
      canvas.drawOval(Rect.fromCenter(center: Offset(_bossX, _bossY + c * 1.25), width: _bossW * 0.8, height: c * 0.3), _p);
    }
    if (playing) _paintAim(canvas);
    // everything that stands on the yard, the far things first
    var n = 0;
    for (var i = 0; i < _obstacles.length && n < 46; i++) {
      _order[n] = i;
      _orderY[n++] = _obstacles[i].base;
    }
    for (var i = 0; i < _targets.length && n < 47; i++) {
      if (!_targets[i].shown) continue;
      _order[n] = 100 + i;
      _orderY[n++] = _targets[i].y;
    }
    _order[n] = 1000;
    _orderY[n++] = _y;
    for (var i = 1; i < n; i++) {
      final o = _order[i], y = _orderY[i];
      var j = i - 1;
      while (j >= 0 && _orderY[j] > y) {
        _order[j + 1] = _order[j];
        _orderY[j + 1] = _orderY[j];
        j--;
      }
      _order[j + 1] = o;
      _orderY[j + 1] = y;
    }
    for (var i = 0; i < n; i++) {
      final o = _order[i];
      if (o == 1000) {
        canvas.save();
        canvas.translate(_x, _y);
        paintSoldier(canvas, look, _pose, soldierHeight);
        canvas.restore();
      } else if (o >= 100) {
        _paintTarget(canvas, _targets[o - 100]);
      } else {
        final ob = _obstacles[o];
        canvas.save();
        canvas.translate(ob.cx, ob.base);
        canvas.drawPicture(_obstaclePics[ob.kind]!);
        canvas.restore();
      }
    }
    canvas.drawPicture(_fence!);
    if (_round?.boss ?? false) _paintBoss(canvas);
    _paintBalls(canvas);
    for (final b in _bits) {
      if (b.age >= b.life) continue;
      final k = 1 - b.age / b.life;
      _p.color = b.color.withValues(alpha: k.clamp(0.0, 1.0));
      if (b.kind == 1) {
        final s = b.size * (0.8 + k);
        _line
          ..color = _p.color
          ..strokeWidth = b.size * 0.55;
        canvas.drawLine(Offset(b.x - s, b.y), Offset(b.x + s, b.y), _line);
        canvas.drawLine(Offset(b.x, b.y - s), Offset(b.x, b.y + s), _line);
      } else {
        canvas.drawCircle(Offset(b.x, b.y), b.size * (0.5 + k * 0.6), _p);
      }
    }
    for (final p in _pops) {
      final tp = p.tp;
      if (tp == null || p.age >= p.life) continue;
      final k = p.age / p.life;
      final rise = reduced ? 0.0 : k * c * 0.7;
      if (k < 0.75) tp.paint(canvas, Offset((p.x - tp.width / 2).clamp(4.0, math.max(4.0, size.x - tp.width - 4)), p.y - tp.height - rise));
    }
    canvas.restore();
    _paintClock(canvas);
    final tp = _banner.tp;
    if (tp != null && _banner.age < _banner.life) {
      final k = _banner.age / _banner.life;
      final s = reduced ? 1.0 : (k < 0.16 ? 0.6 + 0.4 * Curves.easeOutBack.transform(k / 0.16) : (k > 0.86 ? 1 - (k - 0.86) / 0.14 * 0.3 : 1.0));
      canvas.save();
      canvas.translate(_field.center.dx, _field.top + _field.height * 0.4);
      canvas.scale(s, s);
      final plate = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: tp.width + c * 0.9, height: tp.height + c * 0.36), Radius.circular(c * 0.3));
      _p.color = look.ink.withValues(alpha: 0.5);
      canvas.drawRRect(plate, _p);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
  }

  /// A few dots from the nozzle: where the paint will fly.
  void _paintAim(Canvas canvas) {
    final reach = kSoldierMuzzle * _u + _cell * 0.3, gap = _cell * 0.34;
    for (var i = 0; i < 5; i++) {
      final d = reach + i * gap;
      _p.color = look.paper.withValues(alpha: 0.6 - i * 0.1);
      canvas.drawCircle(Offset(_chestX + _aimX * d, _chestY + _aimY * d), _cell * (0.05 - i * 0.006), _p);
    }
  }

  void _paintBalls(Canvas canvas) {
    final r = _cell * 0.1;
    for (final b in _balls) {
      if (!b.on) continue;
      final color = look.paints[b.paint % look.paints.length];
      final inv = 1 / math.max(1.0, math.sqrt(b.vx * b.vx + b.vy * b.vy));
      final tx = -b.vx * inv, ty = -b.vy * inv;
      for (var i = 3; i >= 1; i--) {
        _p.color = color.withValues(alpha: 0.5 - i * 0.12);
        canvas.drawCircle(Offset(b.x + tx * r * 1.5 * i, b.y + ty * r * 1.5 * i), r * (1 - i * 0.2), _p);
      }
      _p.color = look.ink;
      canvas.drawCircle(Offset(b.x, b.y), r + math.max(1.0, r * 0.26) * look.outline, _p);
      _p.color = color;
      canvas.drawCircle(Offset(b.x, b.y), r, _p);
      _p.color = look.paper.withValues(alpha: 0.85);
      canvas.drawCircle(Offset(b.x - r * 0.3, b.y - r * 0.35), r * 0.32, _p);
    }
  }

  void _paintTarget(Canvas canvas, SoldierTarget t) {
    final c = _cell;
    var sx = 1.0, sy = 1.0, dx = 0.0;
    var mark = SoldierMark.none;
    switch (t.state) {
      case SoldierTargetState.rising:
        final k = Curves.easeOutBack.transform((t.t / _riseS).clamp(0.0, 1.0));
        sy = k;
        if (t.flying) sx = k;
      case SoldierTargetState.sinking:
        final k = 1 - (t.t / _sinkS).clamp(0.0, 1.0);
        sy = k;
        if (t.flying) sx = k;
      case SoldierTargetState.hit:
        mark = SoldierMark.right;
        if (!reduced) {
          sx = math.cos(math.min(t.t, 0.36) * 17.5).abs().clamp(0.12, 1.0);
          if (t.t > 0.36) {
            final k = 1 - ((t.t - 0.36) / 0.24).clamp(0.0, 1.0);
            sx = k;
            sy = k;
          }
        } else if (t.t > 0.45) {
          return;
        }
      case SoldierTargetState.dud:
        mark = SoldierMark.wrong;
        if (!reduced && !quiet && t.t < 0.4) dx = math.sin(t.t * 46) * c * 0.07 * (1 - t.t / 0.4);
        if (t.t > 0.8) sy = 1 - ((t.t - 0.8) / 0.2).clamp(0.0, 1.0);
      case SoldierTargetState.reveal:
        mark = SoldierMark.reveal;
      case SoldierTargetState.live:
      case SoldierTargetState.hidden:
      case SoldierTargetState.gone:
        break;
    }
    if (sx <= 0.01 || sy <= 0.01) return;
    final bob = t.flying && !reduced ? math.sin(_time * 3 + t.index * 1.7) * c * 0.05 : 0.0;
    canvas.save();
    canvas.translate(t.x + dx, t.y);
    if (t.flying) {
      _p.color = look.shadow;
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: t.w * 0.7 * sx, height: c * 0.2), _p);
      // a drone grows from its middle, a board from the ground
      final mid = -t.lift - t.h / 2 + bob;
      canvas.translate(0, mid);
      canvas.scale(sx, sy);
      canvas.translate(0, -mid + bob);
    } else {
      canvas.scale(sx, sy);
    }
    paintSoldierBoard(
      canvas,
      look,
      t.w,
      t.h,
      t.lift,
      stripe: look.paints[t.index % look.paints.length],
      cell: c,
      flying: t.flying,
      life: _phase == SoldierPhase.play && !quiet ? t.life / t.lifeMax : -1,
      mark: mark,
      pulse: reduced ? 0.3 : 0.5 + 0.5 * math.sin(_time * 7),
      spin: reduced ? 0.7 : _time * 30 + t.index,
    );
    final tp = t.label;
    if (tp != null) tp.paint(canvas, Offset(-tp.width / 2, -t.lift - t.h + (t.h - c * 0.1 - tp.height) / 2));
    if (mark == SoldierMark.right || mark == SoldierMark.wrong) {
      // a badge on the corner: a tick or a cross
      final bx = t.w / 2 - c * 0.04, by = -t.lift - t.h + c * 0.04, br = c * 0.17;
      _p.color = look.ink;
      canvas.drawCircle(Offset(bx, by), br + 1.5, _p);
      _p.color = mark == SoldierMark.right ? look.success : look.danger;
      canvas.drawCircle(Offset(bx, by), br, _p);
      _line
        ..color = look.paper
        ..strokeWidth = br * 0.34;
      if (mark == SoldierMark.right) {
        canvas.drawLine(Offset(bx - br * 0.45, by + br * 0.05), Offset(bx - br * 0.1, by + br * 0.4), _line);
        canvas.drawLine(Offset(bx - br * 0.1, by + br * 0.4), Offset(bx + br * 0.48, by - br * 0.35), _line);
      } else {
        canvas.drawLine(Offset(bx - br * 0.38, by - br * 0.38), Offset(bx + br * 0.38, by + br * 0.38), _line);
        canvas.drawLine(Offset(bx + br * 0.38, by - br * 0.38), Offset(bx - br * 0.38, by + br * 0.38), _line);
      }
    }
    canvas.restore();
  }

  void _paintBoss(Canvas canvas) {
    final w = _bossW;
    var y = _bossY, a = 1.0, tilt = 0.0;
    if (!reduced) y += math.sin(_time * 2.2) * _cell * 0.06;
    if (_bossFall > 0) {
      // beaten: it wobbles off over the fence
      final k = (_bossFall / 1.1).clamp(0.0, 1.0);
      if (reduced) {
        a = 1 - k;
      } else {
        y -= k * k * _cell * 3.2;
        tilt = math.sin(_bossFall * 9) * 0.22;
        a = 1 - k * k;
      }
    }
    if (a <= 0.02) return;
    canvas.save();
    canvas.translate(_bossX, y);
    canvas.rotate(tilt);
    canvas.scale(a.clamp(0.3, 1.0));
    paintSoldierBoss(canvas, look, w, time: _time, hp: _bossHp, maxHp: _bossMax, hurt: _bossHurt, down: _bossBeaten, still: reduced);
    canvas.restore();
  }

  /// The round's clock: a bar under the near fence.
  void _paintClock(Canvas canvas) {
    if (quiet || (_phase != SoldierPhase.play && _phase != SoldierPhase.ready)) return;
    final k = (_roundLeft / _roundMax).clamp(0.0, 1.0);
    final y = _field.bottom + _cell * 0.27, x0 = _field.left + _cell * 0.1, x1 = _field.right - _cell * 0.1;
    _line
      ..color = look.ink.withValues(alpha: 0.35)
      ..strokeWidth = math.max(5.0, _cell * 0.1);
    canvas.drawLine(Offset(x0, y), Offset(x1, y), _line);
    if (k <= 0.005) return;
    _line
      ..color = k < 0.25 ? look.danger : look.gold
      ..strokeWidth = math.max(3.0, _cell * 0.1 - 2.5);
    canvas.drawLine(Offset(x0, y), Offset(x0 + (x1 - x0) * k, y), _line);
  }
}
