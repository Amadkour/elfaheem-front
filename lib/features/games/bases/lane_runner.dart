// lib/features/games/bases/lane_runner.dart — the lane-runner base of Games v4 (T38, CONTRACT §2: car_race, space_rocket).
//
//   RunnerGate       one fork: a label per lane (a word, a number, an answer); a gate hangs over the road with a sign above
//                    every lane
//   LaneRunnerGame   a Flame game: a vanishing-point road with parallax hills, speed lines, roadside scenery, a gate that
//                    comes towards the player, a car that steers between lanes and the particles of game_fx. A template
//                    shows a gate (`showGate`), hears the lane the player drove through (`onChosen`) and answers
//                    (`resolve`). Calm (sacred text): the gate WAITS in front of the car and the lane is chosen by a tap
//                    on it (no time pressure, no speed lines, no shake); a wrong lane is a quiet retry (`retry: true`).
//   LaneRunnerView   the widget: GameInputSurface + FlameHost(session:) and tilt (setting `tilt`)
//
// v5 G2 (the shared module of G1, docs/v5/GAME_MODULE.md):
//   - GuardedFlame: the frame code is `step` / `paint`; the engine stops with the round (`FlameHost(session:)`) and the
//     game also holds still while `active` is false, so nothing moves or answers behind the pause sheet;
//   - GameInput: arrows and A / D steer (held = repeat), Space / Enter / Up drive through in a calm round, a finger or
//     a pressed mouse drags the car continuously (it leans into the move and settles in the nearest lane), a tap picks
//     the lane under the finger AT THE TAP'S DEPTH (the lanes are narrower far away), the tilt is filtered and mapped
//     to a lane with a dead band;
//   - the car follows its lane on a critically damped spring (no step, no overshoot);
//   - the signs keep a readable size while the gate is still far: they hang over the road, tied to their lanes, and
//     settle on the gate as it arrives;
//   - the bought vehicle and trail are drawn (bases/runner_art.dart); a calm round keeps the default look;
//   - every colour comes from the GamePalette, right / wrong from the theme tokens the view hands over.
//
// Everything that costs is cached once per size: the sky, hills, road, scenery and car are recorded Pictures, the sign
// words are laid-out TextPainters per gate, the paints, paths and sign colours are reused; a frame allocates no Paint,
// Path or Picture of its own (only the particles of game_fx, at most 80). The game never touches a platform object
// (headless tests drive `onGameResize` / `update` / `render` directly).
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/extensions.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart' show appText;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/bases/runner_art.dart';
import 'package:flutter_education_app/features/games/core/flame_host.dart';
import 'package:flutter_education_app/features/games/core/game_input.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/shell/game_sounds.dart';
import 'package:flutter_education_app/features/games/core/game_character.dart';
import 'package:flutter_education_app/features/games/core/game_fx.dart';
import 'package:flutter_education_app/features/games/bases/stage_kit.dart' show quranTextStyle;

/// True when [s] holds a right-to-left letter (Arabic, Hebrew, Syriac, Thaana).
bool textIsRtl(String s) => s.runes.any((r) => r >= 0x0590 && r <= 0x08FF);

/// One fork of the road: [labels] has one entry per lane (2..4), left to right on the screen.
class RunnerGate {
  const RunnerGate({required this.labels, this.quran = false, this.badges = false, this.wait = false});

  /// The gate waits in front of the car for a tap (or Enter) even in a round that is not calm: its answers are long
  /// and take time to read.
  final bool wait;
  final List<String> labels;

  /// The labels are lane marks (1, 2, 3) of answers written elsewhere on the screen: every sign wears its lane's
  /// colour ([runnerLaneColor]).
  final bool badges;

  /// The labels are words of the Quran or a Hadith: drawn in the Quran role (`quranTextStyle`).
  final bool quran;
  int get lanes => labels.length;
}

/// What the lane runner draws: a road with a car (Car Race) or a lane of space with planets and a rocket (Space Rocket, T46).
enum RunnerSkin { road, space }

enum RunnerPhase { idle, approach, hold, commit, judging, pass, retry }

/// How a lane sign is drawn.
enum _Sign { plain, hint, good, bad, dim }

/// The colour of lane [i] where the answers are written beside the road and the signs only carry a mark.
Color runnerLaneColor(GamePalette p, int i) => switch (i % 4) {
      0 => p.accent,
      1 => p.gold,
      2 => Color.lerp(p.accent2, p.ink, 0.55)!,
      _ => Color.lerp(p.accent, p.paper, 0.45)!,
    };

class LaneRunnerGame extends FlameGame with GuardedFlame {
  LaneRunnerGame({
    required this.theme,
    this.speed = 3,
    Map<String, String?> equipped = const {},
    this.lanes = 3,
    this.skin = RunnerSkin.road,
    this.input,
    Color? good,
    Color? bad,
  })  : calm = theme.calm,
        _equipped = equipped,
        _carLane = (lanes - 1) ~/ 2 {
    final p = theme.palette;
    this.good = good ?? Color.lerp(p.near, p.accent, 0.35)!;
    this.bad = bad ?? Color.lerp(p.accent2, p.ink, 0.2)!;
  }

  final AgeTheme theme;

  /// The player's input (the view sets it): polled in [step], its presses arrive through [onInputEvent].
  GameInput? input;

  /// False = the round is paused or over: nothing moves and no lane is chosen.
  bool active = true;

  /// The colours of a right and a wrong sign (the theme's success / danger tokens; from the palette when not given).
  late Color good, bad;

  /// The car moved to another lane (a light tick for the view).
  ValueChanged<int>? onLaneChanged;

  /// The lane the car is in or heading to (a widget that marks it listens here).
  late final ValueNotifier<int> lane = ValueNotifier<int>(_carLane);

  void _setLane(int v) {
    _carLane = v;
    lane.value = v;
    onLaneChanged?.call(v);
  }

  /// True when the open gate waits for the player instead of arriving by itself.
  bool get waits => calm || (_gate?.wait ?? false);

  /// `space`: a starfield, a planet per lane and a rocket with a flame instead of the road and the car (T46).
  final RunnerSkin skin;
  bool get _space => skin == RunnerSkin.space;

  /// 1..5 (`settings.speed`): how fast the gate comes.
  final int speed;
  Map<String, String?> _equipped;

  /// What the learner wears: the `vehicle` and `trail` slots are drawn, the rest dresses the driver.
  Map<String, String?> get equipped => _equipped;
  set equipped(Map<String, String?> v) {
    if (_sameWear(v, _equipped)) return;
    _equipped = v;
    for (final c in _car.values) {
      c.dispose();
    }
    _car.clear();
  }

  static bool _sameWear(Map<String, String?> a, Map<String, String?> b) {
    if (a.length != b.length) return false;
    for (final e in a.entries) {
      if (b[e.key] != e.value) return false;
    }
    return true;
  }

  /// The vehicle and the trail on the road. A calm round keeps the default look (the wardrobe is not worn there).
  RunnerVehicle get vehicle => calm ? RunnerVehicle.classic : runnerVehicleOf(_equipped['vehicle']);
  RunnerTrail get trail => calm ? RunnerTrail.none : runnerTrailOf(_equipped['trail']);

  /// Lanes of the road until the first gate says otherwise.
  int lanes;
  final bool calm;

  /// Reduce motion: no speed lines, no particles, a slow road.
  bool reduceMotion = false;

  /// The lane the player drove through (only once per gate, at the gate or when a calm tap commits).
  ValueChanged<int>? onChosen;

  /// The gate left the road (or a calm retry is ready for the next try).
  VoidCallback? onResolved;

  // ---- state ----
  RunnerGate? _gate;
  RunnerPhase _phase = RunnerPhase.idle;
  double _gateT = 0.1;
  double _phaseTime = 0;
  int _chosen = -1;
  int _carLane;
  double _carU = 0, _carVel = 0;
  bool _dragging = false, _pointerDown = false;
  double _goalU = 0, _pressMoved = 0, _holdT = 0, _tiltF = 0, _pop = 0, _ring = 0;
  int _axisDir = 0, _tiltLane = -1;
  double _time = 0, _scroll = 0, _boost = 0, _shake = 0;
  GameMood _mood = GameMood.idle;
  double _moodLeft = 0;
  bool _correct = false;
  final List<_Sign> _signs = [_Sign.plain, _Sign.plain, _Sign.plain, _Sign.plain];
  final List<_Plate?> _plates = [null, null, null, null];

  RunnerPhase get phase => _phase;
  RunnerGate? get gate => _gate;
  int get carLane => _carLane;
  bool get awaitingChoice => _phase == RunnerPhase.hold || _phase == RunnerPhase.approach;
  int get laneCount => _gate?.lanes ?? lanes;
  double get gateProgress => _gateT;

  /// Where the car is across the road right now: -1 the left edge … 1 the right edge.
  double get carU => _carU;

  /// How far the car leans into its move (radians, + = to the right).
  double get carLean => (_carVel * 0.06).clamp(-0.2, 0.2);
  bool get dragging => _dragging;

  /// The distance travelled (tests: it stands still while the round is paused).
  double get travelled => _scroll;

  // ---- geometry ----
  static const double _tCar = 0.9, _tHold = 0.74, _tStart = 0.12;

  /// The signs are never drawn smaller than they are at this depth.
  static const double _tRead = 0.6;

  /// The depth the signs are drawn at: the gate's own once it is near enough to read.
  double get _signT => math.max(_gateT, _tRead);
  double _w = 0, _h = 0, _hy = 0, _half = 0;

  double _yAt(double t) => _hy + t * (_h - _hy);
  double _xAt(double u, double t) => _w / 2 + u * _half * t;
  static double _laneU(int i, int n) => -1 + (2 * i + 1) / n;

  // ---- caches ----
  ui.Picture? _sky, _hillsFar, _hillsNear, _road, _tree, _tree2;
  final Map<GameMood, ui.Picture> _car = {};
  final List<ui.Picture?> _planets = [null, null, null, null];
  late final Paint _fill = Paint();
  late final Paint _line = Paint()..style = PaintingStyle.stroke..strokeCap = StrokeCap.round;
  final Path _path = Path();
  final GameParticles _particles = GameParticles();
  final RunnerTrailArt _trailArt = RunnerTrailArt();
  late Color _asphalt = theme.palette.ink;
  late Color _post = theme.palette.ink, _hang = theme.palette.ink;

  // ---- speed lines (fixed, no per-frame randomness) ----
  static const int _nLines = 18;
  final List<double> _lineAng = List.generate(_nLines, (i) => (i / _nLines) * math.pi * 2 + (i.isOdd ? 0.11 : -0.05));
  final List<double> _linePh = List.generate(_nLines, (i) => ((i * 0.6180339) % 1.0));

  // ---- stars (space; fixed positions, drift by the scroll) ----
  static const int _nStars = 44;
  final List<double> _starX = List.generate(_nStars, (i) => (i * 0.7548776662) % 1.0);
  final List<double> _starY = List.generate(_nStars, (i) => (i * 0.5698402909 + 0.13) % 1.0);
  final List<double> _starR = List.generate(_nStars, (i) => 0.7 + ((i * 37) % 11) / 11 * 1.5);

  /// How many lines the player sees, tests read it.
  bool get speedLinesOn => !calm && !reduceMotion;

  @override
  Color backgroundColor() => const Color(0x00000000);

  // ---------------------------------------------------------------------------------------------- input

  /// Steers one lane ([d] is -1 left, +1 right).
  void steer(int d) => moveTo(_carLane + d);

  void moveTo(int lane) {
    final n = laneCount;
    final next = lane.clamp(0, n - 1);
    _dragging = false;
    if (next == _carLane) return;
    _setLane(next);
  }

  /// The lane under the point ([x], [y]) of the game's pixels. The road narrows with the distance, so the depth is
  /// the tap's own: a tap on a sign or above the gate is read where the signs hang, a tap between the gate and the
  /// car where it landed. Without [y] it is read at the car.
  int laneAt(double x, [double? y]) {
    final n = laneCount;
    var t = _tCar;
    if (y != null && _h > _hy) {
      final far = _gate == null ? _tStart : (_space ? _gateT : _signT).clamp(_tStart, 1.0);
      t = ((y - _hy) / (_h - _hy)).clamp(far, 1.0);
    }
    final u = (x - _w / 2) / (_half * t);
    return (((u + 1) / 2) * n).floor().clamp(0, n - 1);
  }

  /// The lane under screen x at the car's depth.
  int laneAtX(double x) => laneAt(x);

  /// A tap: the car goes to the lane under it; in a calm round the tap also commits to it (the gate then comes).
  void tapAt(double x, [double? y]) {
    if (!active) return;
    moveTo(laneAt(x, y));
    if (waits && _phase == RunnerPhase.hold) commit();
  }

  /// A finger moved [dx] pixels sideways: the car follows it (not lane by lane) and aims at the nearest lane.
  void dragBy(double dx) {
    if (!active || dx == 0 || _half <= 0) return;
    final n = laneCount;
    if (!_dragging) {
      _dragging = true;
      _goalU = _carU;
    }
    final lim = 1 - 1 / n + 0.1;
    _goalU = (_goalU + dx / (_half * _tCar)).clamp(-lim, lim);
    final lane = (((_goalU + 1) / 2) * n).floor().clamp(0, n - 1);
    if (lane != _carLane) _setLane(lane);
  }

  /// The finger left: the car settles in the lane it is nearest to.
  void endDrag() => _dragging = false;

  /// Tilt: [x] is the accelerometer's x (positive when the phone leans left). Filtered, then mapped to a lane with a
  /// dead band, so a shaking hand does not flip between two lanes.
  void tiltTo(double x) {
    if (!active) return;
    _tiltF += (x - _tiltF) * 0.22;
    final n = laneCount;
    final pos = ((-_tiltF / 4.2).clamp(-1.0, 1.0) + 1) / 2 * n;
    var lane = _tiltLane < 0 ? _carLane : _tiltLane;
    // leave the lane only when the tilt is clearly inside the next one
    if (pos > lane + 1.18 || pos < lane - 0.18) lane = pos.floor().clamp(0, n - 1);
    if (lane != _tiltLane) {
      _tiltLane = lane;
      moveTo(lane);
    }
  }

  /// A discrete input (GameInput's listener): a press on the scene starts a tap or a drag, its release ends it;
  /// Space / Enter / Up drive through the gate of a calm round.
  void onInputEvent(GameInputEvent e) => guard(() {
        final pointer = e.source == GameInputSource.mouse || e.source == GameInputSource.touch;
        if (e.action == GameAction.fire && pointer) {
          if (e.down) {
            _pointerDown = true;
            _pressMoved = 0;
          } else {
            final at = e.position;
            final tap = _pointerDown && _pressMoved < _tapSlop && at != null;
            _pointerDown = false;
            endDrag();
            if (tap) tapAt(at.dx, at.dy);
          }
          return;
        }
        if (!e.down || !active) return;
        if (e.action == GameAction.confirm || e.action == GameAction.fire || e.action == GameAction.up) commit();
      });

  static const double _tapSlop = 10;

  void _readInput(GameInput inp, double dt) {
    final left = inp.take(GameAction.left), right = inp.take(GameAction.right);
    for (var i = 0; i < left; i++) {
      steer(-1);
    }
    for (var i = 0; i < right; i++) {
      steer(1);
    }
    // a held key (or a stick) repeats after a short wait
    final ax = inp.axis.dx;
    final dir = ax > 0.5 ? 1 : (ax < -0.5 ? -1 : 0);
    if (dir == 0) {
      _holdT = 0;
    } else if (dir != _axisDir) {
      _holdT = 0;
      if (left + right == 0) steer(dir);
    } else {
      _holdT += dt;
      if (_holdT > 0.34) {
        _holdT -= 0.16;
        steer(dir);
      }
    }
    _axisDir = dir;
    final d = inp.takeDrag();
    if (_pointerDown && d.dx != 0) {
      _pressMoved += d.dx.abs();
      if (_pressMoved >= _tapSlop) dragBy(d.dx);
    }
  }

  /// Calm: drive through the lane the car is in. Does nothing unless the gate is waiting.
  void commit([int? lane]) {
    if (!active || _phase != RunnerPhase.hold) return;
    if (lane != null) moveTo(lane);
    _phase = RunnerPhase.commit;
    _phaseTime = 0;
  }

  // ---------------------------------------------------------------------------------------------- the gate

  /// A new fork comes down the road.
  void showGate(RunnerGate g) {
    assert(g.lanes >= 2 && g.lanes <= 4, 'a gate has 2..4 lanes');
    _gate = g;
    _gateT = _tStart;
    _phase = RunnerPhase.approach;
    _phaseTime = 0;
    _chosen = -1;
    for (var i = 0; i < 4; i++) {
      _signs[i] = _Sign.plain;
      // the old fork's words are laid-out painters: free them before the new ones
      _plates[i]?.dispose();
      _plates[i] = i < g.lanes
          ? _Plate(g.labels[i], theme.palette, quran: g.quran, calm: calm, outline: theme.outline, good: good, bad: bad, lane: g.badges ? runnerLaneColor(theme.palette, i) : null)
          : null;
    }
    _carLane = _carLane.clamp(0, g.lanes - 1);
    lane.value = _carLane;
    _dragging = false;
    _tiltLane = -1;
  }

  /// Lights up the sign of [lane] (a hint).
  void hintLane(int lane) {
    if (lane >= 0 && lane < 4 && _signs[lane] == _Sign.plain) _signs[lane] = _Sign.hint;
  }

  /// The template's verdict on the lane just chosen. Right: the car speeds up and the sign lights. Wrong in a calm
  /// round ([retry]): the sign dims and the gate waits for another try. Wrong otherwise: a bump, the right sign lights
  /// and the gate passes. [correctLane] is shown on the signs when known.
  void resolve({required bool correct, int? correctLane, bool retry = false}) {
    if (_gate == null || _phase == RunnerPhase.pass || _phase == RunnerPhase.retry) return;
    _correct = correct;
    if (correct) {
      _signs[_chosen.clamp(0, 3)] = _Sign.good;
      _boost = 1;
      _pop = 1;
      _ring = reduceMotion ? 0 : 1;
      _setMood(GameMood.happy, 1.4);
      if (!reduceMotion) _burst(GameFxKind.correct);
      _phase = RunnerPhase.pass;
    } else if (retry || calm) {
      _signs[_chosen.clamp(0, 3)] = _Sign.dim;
      _setMood(GameMood.idle, 0);
      _phase = RunnerPhase.retry;
    } else {
      _signs[_chosen.clamp(0, 3)] = _Sign.bad;
      if (correctLane != null && correctLane >= 0 && correctLane < 4) _signs[correctLane] = _Sign.good;
      _shake = reduceMotion ? 0 : 1;
      _setMood(GameMood.sad, 1.4);
      _phase = RunnerPhase.pass;
    }
    _phaseTime = 0;
  }

  void _setMood(GameMood m, double secs) {
    _mood = m;
    _moodLeft = secs;
  }

  void _burst(GameFxKind kind) {
    final c = theme.palette;
    _particles.emit(kind, Offset(_xAt(_laneU(_carLane, laneCount), _tCar), _yAt(_tCar) - _half * 0.2), Size(_w, _h),
        [c.gold, c.accent, c.accent2, c.paper], calm: calm, seed: (_time * 1000).toInt());
  }

  void _choose(int lane) {
    _chosen = lane;
    _phase = RunnerPhase.judging;
    _phaseTime = 0;
    final cb = onChosen;
    if (cb != null) cb(lane);
  }

  // ---------------------------------------------------------------------------------------------- update

  @override
  void step(double dt) {
    if (_w == 0 || !active) return;
    if (dt > 0.1) dt = 0.1;
    final inp = input;
    if (inp != null) _readInput(inp, dt);
    _time += dt;
    _phaseTime += dt;
    final base = reduceMotion ? 0.35 : 1.0;
    _scroll += dt * (1.5 + 0.45 * speed) * (1 + _boost * 1.6) * (calm ? 0.55 : 1) * base;
    _boost = math.max(0, _boost - dt * 0.9);
    _shake = math.max(0, _shake - dt * 2.2);
    _pop = math.max(0, _pop - dt * 2.4);
    _ring = math.max(0, _ring - dt * 1.7);
    if (_moodLeft > 0) {
      _moodLeft -= dt;
      if (_moodLeft <= 0) _mood = GameMood.idle;
    }

    // the car follows its lane (or the finger) on a critically damped spring, solved exactly: smooth at any frame
    // time, no overshoot, and its speed is the lean
    final goal = _dragging ? _goalU : _laneU(_carLane, laneCount);
    final w = _dragging ? 30.0 : (reduceMotion ? 22.0 : 14.0);
    final off = _carU - goal;
    final c1 = _carVel + w * off;
    final decay = math.exp(-w * dt);
    _carU = goal + (off + c1 * dt) * decay;
    _carVel = (_carVel - c1 * w * dt) * decay;

    final g = _gate;
    if (g != null) {
      switch (_phase) {
        case RunnerPhase.approach:
          final d = math.max(2.0, 7.0 - 0.9 * speed);
          final waits = calm || g.wait;
          _gateT += dt * ((waits ? _tHold : _tCar) - _tStart) / d;
          if (waits && _gateT >= _tHold) {
            _gateT = _tHold;
            _phase = RunnerPhase.hold;
          } else if (!waits && _gateT >= _tCar) {
            _gateT = _tCar;
            _choose(_carLane);
          }
        case RunnerPhase.commit:
          _gateT += dt * (_tCar - _tHold) / 0.55;
          if (_gateT >= _tCar) {
            _gateT = _tCar;
            _choose(_carLane);
          }
        case RunnerPhase.pass:
          _gateT += dt * (_correct ? 0.9 : 0.6);
          if (_gateT > 1.28) {
            _gate = null;
            _phase = RunnerPhase.idle;
            onResolved?.call();
          }
        case RunnerPhase.retry:
          _gateT += (_tHold - _gateT) * (1 - math.exp(-5 * dt));
          if (_phaseTime > 0.9) {
            _gateT = _tHold;
            _chosen = -1;
            _phase = RunnerPhase.hold;
            onResolved?.call();
          }
        case RunnerPhase.hold:
        case RunnerPhase.judging:
        case RunnerPhase.idle:
          break;
      }
    }
    if (!reduceMotion) _particles.step(dt);
  }

  // ---------------------------------------------------------------------------------------------- caches

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (size.x <= 0 || size.y <= 0) return;
    if (size.x == _w && size.y == _h) return;
    _w = size.x;
    _h = size.y;
    _hy = _h * 0.3;
    _half = math.min(_w * 0.5, (_h - _hy) * 0.62);
    _buildCaches();
  }

  void _buildCaches() {
    final p = theme.palette;
    _asphalt = Color.lerp(p.ink, p.near, theme.calm ? 0.45 : 0.3)!;
    _post = Color.lerp(p.ink, p.paper, 0.15)!;
    _hang = Color.lerp(p.ink, p.paper, 0.3)!;
    if (_space) {
      _sky?.dispose();
      _road?.dispose();
      _sky = _record(_paintSpace);
      _road = _record(_paintLanes);
      for (var i = 0; i < 4; i++) {
        _planets[i]?.dispose();
        _planets[i] = _record((c) => _paintPlanet(c, i), width: 200, height: 200);
      }
      for (final c in _car.values) {
        c.dispose();
      }
      _car.clear();
      return;
    }
    _sky = _record((c) => _paintSky(c));
    _hillsFar = _record((c) => _paintHills(c, far: true), width: _w * 1.5);
    _hillsNear = _record((c) => _paintHills(c, far: false), width: _w * 1.5);
    _road = _record((c) => _paintRoad(c));
    _tree = _record((c) => _paintTree(c, 0), width: 70, height: 100);
    _tree2 = _record((c) => _paintTree(c, 1), width: 70, height: 100);
    _car.clear();
  }

  ui.Picture _record(void Function(Canvas) draw, {double? width, double? height}) {
    final r = ui.PictureRecorder();
    final c = Canvas(r, Rect.fromLTWH(0, 0, width ?? _w, height ?? _h));
    draw(c);
    return r.endRecording();
  }

  // ---------------------------------------------------------------------------------------------- space (T46)

  Color get _deep => Color.lerp(theme.palette.ink, theme.palette.skyTop, 0.06)!;

  void _paintSpace(Canvas c) {
    final p = theme.palette;
    c.drawRect(
        Rect.fromLTWH(0, 0, _w, _h),
        Paint()
          ..shader = ui.Gradient.linear(Offset.zero, Offset(0, _h), [_deep, Color.lerp(p.ink, p.skyTop, 0.3)!, Color.lerp(p.ink, p.skyTop, 0.16)!], [0, 0.5, 1]));
    // nebulae
    final k = theme.calm ? 0.5 : 1.0;
    void cloud(Offset o, double r, Color col, double a) =>
        c.drawCircle(o, r, Paint()..shader = ui.Gradient.radial(o, r, [col.withValues(alpha: a * k), col.withValues(alpha: 0)]));
    cloud(Offset(_w * 0.18, _h * 0.42), _h * 0.42, p.accent, 0.3);
    cloud(Offset(_w * 0.86, _h * 0.7), _h * 0.4, p.accent2, 0.2);
    cloud(Offset(_w * 0.7, _h * 0.12), _h * 0.3, p.accent, 0.16);
    // the glow at the vanishing point: the far side of the lane
    final vp = Offset(_w / 2, _hy);
    cloud(vp, _h * 0.42, p.glow, 0.55);
    c.drawCircle(vp, _h * 0.005, Paint()..color = p.paper.withValues(alpha: 0.85));
  }

  void _paintLanes(Canvas c) {
    final p = theme.palette;
    final b = _yAt(1.3);
    final hw = _half * 1.3;
    final lane = Path()
      ..moveTo(_w / 2, _hy)
      ..lineTo(_w / 2 + hw, b)
      ..lineTo(_w / 2 - hw, b)
      ..close();
    c.drawPath(
        lane,
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, _hy), Offset(0, _h),
              [p.paper.withValues(alpha: 0.0), p.paper.withValues(alpha: theme.calm ? 0.05 : 0.09), p.paper.withValues(alpha: theme.calm ? 0.09 : 0.15)], [0, 0.4, 1]));
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = theme.calm ? 1.2 : 2
      ..shader = ui.Gradient.linear(Offset(0, _hy), Offset(0, _h), [p.accent.withValues(alpha: 0), p.accent.withValues(alpha: theme.calm ? 0.4 : 0.8)]);
    for (final s in [-1.0, 1.0]) {
      c.drawLine(Offset(_w / 2, _hy), Offset(_w / 2 + s * hw, b), edge);
    }
  }

  void _paintPlanet(Canvas c, int i) {
    final p = theme.palette;
    final base = [p.accent, p.accent2, Color.lerp(p.accent, p.accent2, 0.5)!, Color.lerp(p.gold, p.accent, 0.35)!][i % 4];
    const ctr = Offset(100, 100);
    const r = 78.0;
    final ring = i % 4 == 1 || i % 4 == 3;
    final ringRect = Rect.fromCenter(center: ctr, width: 196, height: 52);
    void ringHalf(bool front) {
      c.save();
      c.translate(100, 100);
      c.rotate(-0.32);
      c.translate(-100, -100);
      c.drawArc(
          ringRect,
          front ? 0 : math.pi,
          math.pi,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 9
            ..color = Color.lerp(base, p.paper, 0.55)!.withValues(alpha: 0.9));
      c.restore();
    }

    if (ring) ringHalf(false);
    final body = Paint()
      ..shader = ui.Gradient.radial(const Offset(72, 70), 120, [Color.lerp(base, p.paper, 0.4)!, base, Color.lerp(base, p.ink, 0.55)!], [0, 0.5, 1]);
    c.drawCircle(ctr, r, body);
    c.save();
    c.clipPath(Path()..addOval(Rect.fromCircle(center: ctr, radius: r)));
    final band = Paint()..color = Color.lerp(base, p.paper, 0.35)!.withValues(alpha: 0.35);
    if (i % 4 == 0 || i % 4 == 3) {
      for (final y in [62.0, 96.0, 126.0]) {
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(10, y, 180, 12), const Radius.circular(6)), band);
      }
    } else {
      final crater = Paint()..color = Color.lerp(base, p.ink, 0.35)!.withValues(alpha: 0.4);
      for (final o in const [Offset(64, 70), Offset(126, 62), Offset(112, 128), Offset(70, 132)]) {
        c.drawCircle(o, 11 + (o.dx % 7), crater);
      }
    }
    // the night side
    c.drawCircle(const Offset(150, 140), 100, Paint()..color = p.ink.withValues(alpha: 0.22));
    c.restore();
    if (theme.outline > 0.4) {
      c.drawCircle(ctr, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 3 * theme.outline..color = p.ink);
    }
    if (ring) ringHalf(true);
  }

  /// The character as the driver (a 100 x 100 picture), in everything worn but the ride and the trail.
  ui.Picture _driverPicture(GameMood mood) {
    final eq = {..._equipped}..remove('vehicle')..remove('trail');
    final cr = ui.PictureRecorder();
    CharacterPainter(theme, eq, mood, const AlwaysStoppedAnimation<double>(0)).paint(Canvas(cr), const Size(100, 100));
    return cr.endRecording();
  }

  ui.Picture _rocketPicture(GameMood mood) {
    return _car.putIfAbsent(mood, () {
      final r = ui.PictureRecorder();
      final c = Canvas(r, const Rect.fromLTWH(0, 0, 80, 130));
      paintRunnerRocket(c, theme.palette, vehicle,
          outline: theme.outline,
          deep: _deep,
          // the driver looks out of the porthole unless the round is calm
          porthole: theme.calm
              ? null
              : (c, wc, radius) {
                  final driver = _driverPicture(mood);
                  c.save();
                  c.clipPath(Path()..addOval(Rect.fromCircle(center: wc, radius: radius)));
                  c.translate(wc.dx - 0.2 * 100, wc.dy - 0.27 * 100);
                  c.scale(0.4);
                  c.drawPicture(driver);
                  c.restore();
                  driver.dispose();
                });
      return r.endRecording();
    });
  }

  void _paintSky(Canvas c) {
    final p = theme.palette;
    final rect = Rect.fromLTWH(0, 0, _w, _h);
    c.drawRect(
        rect,
        Paint()
          ..shader = ui.Gradient.linear(Offset.zero, Offset(0, _hy), [p.skyTop, p.skyMid, p.skyBottom], [0, 0.55, 1]));
    // the ground behind the road
    c.drawRect(
        Rect.fromLTWH(0, _hy, _w, _h - _hy),
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, _hy), Offset(0, _h), [Color.lerp(p.mid, p.skyBottom, 0.45)!, p.near]));
    // a sun / moon glow on the horizon
    c.save();
    c.clipRect(Rect.fromLTWH(0, 0, _w, _hy + 1));
    final sun = Offset(_w * 0.72, _hy - _h * 0.09);
    c.drawCircle(
        sun,
        _h * 0.34,
        Paint()
          ..shader = ui.Gradient.radial(sun, _h * 0.34, [p.glow.withValues(alpha: theme.calm ? 0.45 : 0.75), p.glow.withValues(alpha: 0)]));
    c.drawCircle(sun, _h * 0.045, Paint()..color = p.paper.withValues(alpha: 0.92));
    final cloud = Paint()..color = p.cloud.withValues(alpha: theme.night ? 0.22 : 0.8);
    final r = math.Random(5);
    for (var i = 0; i < (theme.calm ? 3 : 5); i++) {
      final x = _w * (0.08 + 0.2 * i + r.nextDouble() * 0.08);
      final y = _hy * (0.18 + r.nextDouble() * 0.5);
      final s = _h * (0.03 + r.nextDouble() * 0.025);
      c.drawOval(Rect.fromCenter(center: Offset(x, y), width: s * 4.6, height: s * 1.5), cloud);
      c.drawOval(Rect.fromCenter(center: Offset(x + s * 0.9, y - s * 0.55), width: s * 2.6, height: s * 1.5), cloud);
    }
    c.restore();
    if (theme.night) {
      final star = Paint()..color = p.paper.withValues(alpha: 0.85);
      for (var i = 0; i < 46; i++) {
        c.drawCircle(Offset(r.nextDouble() * _w, r.nextDouble() * _hy * 0.8), 0.6 + r.nextDouble() * 1.1, star);
      }
    }
  }

  void _paintHills(Canvas c, {required bool far}) {
    final p = theme.palette;
    final w = _w * 1.5;
    final base = _hy + 1;
    final amp = _h * (far ? 0.075 : 0.05);
    final path = Path()..moveTo(0, base);
    for (var x = 0.0; x <= w; x += 6) {
      final y = base - amp * (0.55 + 0.3 * math.sin(x / w * math.pi * (far ? 5 : 8) + (far ? 0.4 : 2.0)) + 0.15 * math.sin(x / w * math.pi * 17));
      path.lineTo(x, y);
    }
    path.lineTo(w, base);
    path.close();
    final top = far ? p.far : p.mid;
    c.drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, base - amp), Offset(0, base), [Color.lerp(top, p.skyBottom, far ? 0.3 : 0.1)!, top]));
    if (theme.age == GameAge.teen && !far) {
      // a lit skyline on the near layer
      final lit = Paint()..color = p.accent2.withValues(alpha: 0.7);
      final r = math.Random(9);
      for (var x = 10.0; x < w; x += 20 + r.nextDouble() * 18) {
        final bh = amp * (0.4 + r.nextDouble() * 0.9);
        c.drawRect(Rect.fromLTWH(x, base - bh, 12, bh), Paint()..color = p.near.withValues(alpha: 0.9));
        if (r.nextBool()) c.drawRect(Rect.fromLTWH(x + 3, base - bh + 4, 3, 3), lit);
      }
    }
  }

  void _paintRoad(Canvas c) {
    final p = theme.palette;
    final b = _yAt(1.3);
    final hw = _half * 1.3;
    final road = Path()
      ..moveTo(_w / 2, _hy)
      ..lineTo(_w / 2 + hw, b)
      ..lineTo(_w / 2 - hw, b)
      ..close();
    c.drawPath(
        road,
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, _hy), Offset(0, _h), [
            Color.lerp(_asphalt, p.skyBottom, 0.5)!,
            Color.lerp(_asphalt, p.skyBottom, 0.12)!,
            _asphalt,
          ], [0, 0.35, 1]));
    // the edge lines
    final edge = Paint()..color = p.paper.withValues(alpha: theme.calm ? 0.55 : 0.9);
    for (final s in [-1.0, 1.0]) {
      final e = Path()
        ..moveTo(_w / 2 + s * 0.955 * 0.0, _hy)
        ..lineTo(_w / 2 + s * 0.94 * hw, b)
        ..lineTo(_w / 2 + s * 0.985 * hw, b)
        ..close();
      c.drawPath(e, edge);
    }
    // the haze at the horizon
    c.drawRect(
        Rect.fromLTWH(0, _hy - 2, _w, _h * 0.05),
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, _hy - 2), Offset(0, _hy + _h * 0.05),
              [p.skyBottom.withValues(alpha: 0.7), p.skyBottom.withValues(alpha: 0)]));
  }

  void _paintTree(Canvas c, int kind) {
    final p = theme.palette;
    // origin at the bottom centre (35, 100)
    if (theme.age == GameAge.teen && !theme.calm) {
      // a neon lamp post
      c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(32, 18, 6, 82), const Radius.circular(3)), Paint()..color = p.ink);
      c.drawCircle(const Offset(35, 16), 13, Paint()..shader = ui.Gradient.radial(const Offset(35, 16), 13, [p.accent.withValues(alpha: 0.85), p.accent.withValues(alpha: 0)]));
      c.drawCircle(const Offset(35, 16), 5, Paint()..color = p.paper);
      return;
    }
    final trunk = Color.lerp(p.hair, p.ink, 0.3)!;
    final leaf = kind == 0 ? p.near : Color.lerp(p.near, p.mid, 0.45)!;
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(31, 56, 8, 44), const Radius.circular(3)), Paint()..color = trunk);
    if (theme.age == GameAge.adult || theme.calm) {
      // a slim cypress
      final cy = Path()
        ..moveTo(35, 4)
        ..quadraticBezierTo(58, 46, 47, 78)
        ..lineTo(23, 78)
        ..quadraticBezierTo(12, 46, 35, 4);
      c.drawPath(cy, Paint()..color = leaf);
      c.drawPath(
          cy,
          Paint()
            ..shader = ui.Gradient.linear(const Offset(15, 0), const Offset(55, 0),
                [p.paper.withValues(alpha: 0.12), p.ink.withValues(alpha: 0.14)]));
      return;
    }
    // a round cartoon tree: three lobes, a light side and a dark side
    for (final o in const [Offset(35, 34), Offset(21, 46), Offset(49, 46)]) {
      c.drawCircle(o, 21, Paint()..color = leaf);
    }
    c.drawCircle(const Offset(28, 28), 9, Paint()..color = p.paper.withValues(alpha: 0.18));
    c.drawCircle(const Offset(48, 52), 14, Paint()..color = p.ink.withValues(alpha: 0.1));
    if (kind == 1) {
      for (final o in const [Offset(24, 38), Offset(44, 30), Offset(38, 52)]) {
        c.drawCircle(o, 3, Paint()..color = p.accent);
      }
    }
  }

  ui.Picture _carPicture(GameMood mood) {
    return _car.putIfAbsent(mood, () {
      final r = ui.PictureRecorder();
      final c = Canvas(r, const Rect.fromLTWH(0, 0, 100, 80));
      final driver = _driverPicture(mood);
      paintRunnerCar(c, theme.palette, vehicle, outline: theme.outline, driver: driver);
      driver.dispose();
      return r.endRecording();
    });
  }

  // ---------------------------------------------------------------------------------------------- render

  @override
  void paint(Canvas canvas) {
    if (_w == 0 || _sky == null) return;
    final p = theme.palette;
    final steer = _carU * theme.parallax;
    if (_space) {
      canvas.drawPicture(_sky!);
      _drawStars(canvas, p);
      canvas.drawPicture(_road!);
      _drawStripes(canvas, p);
      if (speedLinesOn) _drawSpeedLines(canvas, p);
      final g = _gate;
      if (g != null) _drawPlanets(canvas, g, p);
      _drawRocket(canvas, p);
      if (!reduceMotion) _drawParticles(canvas);
      return;
    }
    canvas.drawPicture(_sky!);
    // the hills are wider than the scene (they slide with the steering): keep them inside it
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, _w, _h));
    canvas.save();
    canvas.translate(-_w * 0.25 - steer * 14, 0);
    canvas.drawPicture(_hillsFar!);
    canvas.restore();
    canvas.save();
    canvas.translate(-_w * 0.25 - steer * 34, 0);
    canvas.drawPicture(_hillsNear!);
    canvas.restore();
    canvas.restore();
    _drawBands(canvas, p, road: false);
    canvas.drawPicture(_road!);
    _drawBands(canvas, p, road: true);
    _drawStripes(canvas, p);
    _drawPosts(canvas, p);
    _drawScenery(canvas);
    if (speedLinesOn) _drawSpeedLines(canvas, p);
    final g = _gate;
    if (g != null) _drawGate(canvas, g, p);
    _drawCar(canvas, p);
    if (!reduceMotion) _drawParticles(canvas);
  }

  void _drawStars(Canvas canvas, GamePalette p) {
    for (var i = 0; i < _nStars; i++) {
      final layer = 0.3 + 0.7 * ((i % 3) / 2);
      final y = ((_starY[i] + _scroll * 0.045 * layer) % 1.0) * _h;
      final tw = theme.calm || reduceMotion ? 0.0 : 0.25 * math.sin(_time * 2 + i);
      _fill.color = p.paper.withValues(alpha: (0.35 + 0.5 * layer + tw).clamp(0.0, 1.0));
      canvas.drawCircle(Offset(_starX[i] * _w, y), _starR[i] * (theme.calm ? 0.8 : 1), _fill);
    }
  }

  void _drawPlanets(Canvas canvas, RunnerGate g, GamePalette p) {
    final t = _gateT;
    final n = g.lanes;
    final fade = _phase == RunnerPhase.pass ? (1 - ((t - 0.97) / 0.13)).clamp(0.0, 1.0) : 1.0;
    if (fade <= 0) return;
    final ground = _yAt(t);
    final unit = _half * t;
    if (_phase == RunnerPhase.hold || _phase == RunnerPhase.commit || _phase == RunnerPhase.approach) {
      final u0 = -1 + 2 * _carLane / n, u1 = -1 + 2 * (_carLane + 1) / n;
      _path
        ..reset()
        ..moveTo(_xAt(u0, t), ground)
        ..lineTo(_xAt(u1, t), ground)
        ..lineTo(_xAt(u1, _tCar + 0.1), _yAt(_tCar + 0.1))
        ..lineTo(_xAt(u0, _tCar + 0.1), _yAt(_tCar + 0.1))
        ..close();
      _fill.color = p.paper.withValues(alpha: 0.1 * fade);
      canvas.drawPath(_path, _fill);
    }
    final laneW = 2 * unit / n;
    final r = laneW * 0.5;
    final cy = ground - r * 1.02 - unit * 0.12;
    final dim = _deep;
    for (var i = 0; i < n; i++) {
      final plate = _plates[i];
      final pic = _planets[i];
      if (plate == null || pic == null) continue;
      final cx = _xAt(_laneU(i, n), t);
      final state = _signs[i];
      if (state == _Sign.good || state == _Sign.hint) {
        final pulse = state == _Sign.hint && !reduceMotion ? 0.12 * math.sin(_time * 5) : 0.0;
        _fill.color = (state == _Sign.good ? good : p.gold).withValues(alpha: (0.3 + pulse) * fade);
        canvas.drawCircle(Offset(cx, cy), r * 1.2, _fill);
      }
      canvas.save();
      canvas.translate(cx, cy);
      canvas.scale(r / 78);
      canvas.translate(-100, -100);
      canvas.drawPicture(pic);
      canvas.restore();
      final veil = math.max(state == _Sign.dim ? 0.5 : 0.0, 1 - fade);
      if (veil > 0) {
        _fill.color = dim.withValues(alpha: veil);
        canvas.drawCircle(Offset(cx, cy), r * 1.02, _fill);
      }
      canvas.save();
      canvas.translate(cx, cy);
      canvas.scale(r * 1.62 / 120);
      plate.paint(canvas, state, fade);
      canvas.restore();
    }
  }

  void _drawRocket(Canvas canvas, GamePalette p) {
    final t = _tCar;
    final n = laneCount;
    final x = _xAt(_carU, t);
    final y = _yAt(t) - _half * 0.06;
    final laneW = 2 * _half * t / n;
    final cw = math.min(math.min(laneW * 0.6, _half * 0.35), _h * 0.11);
    final k = cw / 70;
    final bob = reduceMotion ? 0.0 : math.sin(_time * 3.2) * 2.2 * theme.bounce;
    final jolt = _shake > 0 ? math.sin(_shake * 38) * _shake * cw * 0.07 : 0.0;
    canvas.save();
    canvas.translate(x + jolt, y + bob);
    canvas.rotate(carLean * 1.2 + (_shake > 0 ? math.sin(_shake * 30) * _shake * 0.05 : 0));
    if (trail != RunnerTrail.none && !reduceMotion) {
      _trailArt.paint(canvas, p, trail, _fill, width: cw * 1.5, length: math.max(cw * 0.9, _h - y), phase: _time, strength: 0.8 + 0.2 * _boost);
    }
    canvas.scale(k);
    canvas.translate(-40, -102);
    // the flame: three nested teardrops that flicker with the clock (one reused path, no allocation)
    final flick = reduceMotion ? 0.0 : math.sin(_time * (theme.calm ? 9 : 31));
    final len = (theme.calm ? 20 : 30) + 5 * flick + _boost * 34;
    final wide = theme.calm ? 0.8 : 1.0;
    for (var l = 0; l < 3; l++) {
      final s = 1 - l * 0.3;
      final hw = 10 * s * wide;
      _path
        ..reset()
        ..moveTo(40 - hw, 102)
        ..quadraticBezierTo(40 - hw, 102 + len * s * 0.55, 40, 102 + len * s)
        ..quadraticBezierTo(40 + hw, 102 + len * s * 0.55, 40 + hw, 102)
        ..close();
      _fill.color = (l == 0 ? p.accent2 : l == 1 ? p.gold : p.paper).withValues(alpha: l == 0 ? 0.85 : 1);
      canvas.drawPath(_path, _fill);
    }
    canvas.drawPicture(_rocketPicture(_mood));
    canvas.restore();
  }

  /// The feeling of speed: every other stretch of the verge ([road] false, under the road) and of the asphalt
  /// ([road] true) is a shade apart, and the stretches run towards the car.
  void _drawBands(Canvas canvas, GamePalette p, {required bool road}) {
    final scrollIdx = _scroll.floor();
    final frac = _scroll - scrollIdx;
    _fill.color = road ? p.paper.withValues(alpha: theme.calm ? 0.025 : 0.05) : p.ink.withValues(alpha: theme.calm ? 0.03 : 0.07);
    for (var k = 15; k >= 0; k--) {
      if (((k + scrollIdx) & 1) != 0) continue;
      final d0 = math.max(0.77, 0.8 + k - frac), d1 = 1.8 + k - frac;
      if (d1 <= d0) continue;
      final t0 = 1 / d0, t1 = 1 / d1;
      final y0 = _yAt(t0), y1 = _yAt(t1);
      if (!road) {
        canvas.drawRect(Rect.fromLTRB(0, y1, _w, math.min(y0, _h)), _fill);
        continue;
      }
      _path
        ..reset()
        ..moveTo(_xAt(-0.94, t0), y0)
        ..lineTo(_xAt(0.94, t0), y0)
        ..lineTo(_xAt(0.94, t1), y1)
        ..lineTo(_xAt(-0.94, t1), y1)
        ..close();
      canvas.drawPath(_path, _fill);
    }
  }

  /// Reflector posts on both shoulders: the nearest layer of the roadside, so the fastest one.
  void _drawPosts(Canvas canvas, GamePalette p) {
    const gap = 1.6;
    final scrollIdx = (_scroll / gap).floor();
    final frac = _scroll / gap - scrollIdx;
    final lit = theme.calm ? 0.55 : 0.95;
    for (var k = 7; k >= 0; k--) {
      final d = 0.95 + (k - frac) * gap;
      if (d < 0.8) continue;
      final t = 1 / d;
      final y = _yAt(t), unit = _half * t;
      for (final s in const [-1.0, 1.0]) {
        final x = _xAt(s * 1.17, t);
        _line
          ..strokeWidth = math.max(1, unit * 0.022)
          ..color = _post.withValues(alpha: (t * 3).clamp(0.0, 1.0));
        canvas.drawLine(Offset(x, y), Offset(x, y - unit * 0.14), _line);
        _fill.color = ((k + scrollIdx).isEven ? p.gold : p.paper).withValues(alpha: lit * (t * 3).clamp(0.0, 1.0));
        canvas.drawCircle(Offset(x, y - unit * 0.15), math.max(1, unit * 0.028), _fill);
      }
    }
  }

  void _drawStripes(Canvas canvas, GamePalette p) {
    final n = laneCount;
    final scrollIdx = _scroll.floor();
    final frac = _scroll - scrollIdx;
    const gap = 1.0, len = 0.5;
    final da = _space ? (theme.calm ? 0.16 : 0.3) : (theme.calm ? 0.6 : 0.88);
    final dash = _fill..color = p.paper.withValues(alpha: da);
    for (var k = 16; k >= 0; k--) {
      final d0 = 1.0 + k * gap - frac * gap - 0.2;
      final d1 = d0 + len;
      if (d1 <= 0.9) continue;
      final t0 = 1 / math.max(d0, 0.8), t1 = 1 / d1;
      final y0 = _yAt(t0), y1 = _yAt(t1);
      // lane dividers
      for (var j = 1; j < n; j++) {
        final u = -1 + 2 * j / n;
        final w0 = 0.014 * _half * t0, w1 = 0.014 * _half * t1;
        _path
          ..reset()
          ..moveTo(_xAt(u, t0) - w0, y0)
          ..lineTo(_xAt(u, t0) + w0, y0)
          ..lineTo(_xAt(u, t1) + w1, y1)
          ..lineTo(_xAt(u, t1) - w1, y1)
          ..close();
        canvas.drawPath(_path, dash);
      }
      // rumble strips on the shoulder: alternate by the stripe's identity
      if (!_space && !theme.calm && ((k + scrollIdx) & 1) == 0) {
        _fill.color = p.accent.withValues(alpha: 0.85);
        for (final s in const [-1.0, 1.0]) {
          _path
            ..reset()
            ..moveTo(_xAt(s * 0.985, t0), y0)
            ..lineTo(_xAt(s * 1.075, t0), y0)
            ..lineTo(_xAt(s * 1.075, t1), y1)
            ..lineTo(_xAt(s * 0.985, t1), y1)
            ..close();
          canvas.drawPath(_path, _fill);
        }
        _fill.color = p.paper.withValues(alpha: theme.calm ? 0.6 : 0.88);
      }
    }
  }

  void _drawScenery(Canvas canvas) {
    const gap = 3.2;
    final scrollIdx = (_scroll / gap).floor();
    final frac = _scroll / gap - scrollIdx;
    for (var k = 5; k >= 0; k--) {
      final d = 1.1 + k * gap - frac * gap;
      if (d < 0.75) continue;
      final t = 1 / d;
      final id = k + scrollIdx;
      for (final side in const [-1.0, 1.0]) {
        final h = ((id * 2654435761 + (side > 0 ? 7 : 3)) & 0xffff) / 65535.0;
        final u = side * (1.28 + h * 0.5);
        final x = _xAt(u, t), y = _yAt(t);
        final sc = (math.min(_half * 0.9, _h * 0.3) * t) / 100;
        if (x < -80 || x > _w + 80) continue;
        canvas.save();
        canvas.translate(x, y);
        canvas.scale(sc);
        canvas.translate(-35, -100);
        canvas.drawPicture(h > 0.5 ? _tree! : _tree2!);
        canvas.restore();
      }
    }
  }

  void _drawSpeedLines(Canvas canvas, GamePalette p) {
    final strength = 0.1 + _boost * 0.9;
    final vx = _w / 2, vy = _hy;
    final reach = math.max(_w, _h);
    _line.strokeWidth = 1.4 + _boost * 1.6;
    for (var i = 0; i < _nLines; i++) {
      final ph = (_time * (0.55 + 0.6 * _boost) + _linePh[i]) % 1.0;
      final a = _lineAng[i];
      final dx = math.cos(a), dy = math.sin(a).abs();
      if (dy < 0.12) continue;
      final r0 = reach * (0.1 + ph * ph * 0.95);
      final r1 = r0 + reach * (0.04 + 0.16 * ph);
      _line.color = p.paper.withValues(alpha: (strength * (0.15 + ph * 0.5)).clamp(0.0, 0.85));
      canvas.drawLine(Offset(vx + dx * r0, vy + dy * r0 * 0.9), Offset(vx + dx * r1, vy + dy * r1 * 0.9), _line);
    }
  }

  void _drawGate(Canvas canvas, RunnerGate g, GamePalette p) {
    final t = _gateT;
    final n = g.lanes;
    final fade = _phase == RunnerPhase.pass ? (1 - ((t - 0.97) / 0.13)).clamp(0.0, 1.0) : 1.0;
    if (fade <= 0) return;
    final ground = _yAt(t);
    final unit = _half * t;
    // the target lane glows on the road between the gate and the car
    if (_phase == RunnerPhase.hold || _phase == RunnerPhase.commit || _phase == RunnerPhase.approach) {
      final u0 = -1 + 2 * _carLane / n, u1 = -1 + 2 * (_carLane + 1) / n;
      _path
        ..reset()
        ..moveTo(_xAt(u0, t), ground)
        ..lineTo(_xAt(u1, t), ground)
        ..lineTo(_xAt(u1, _tCar + 0.1), _yAt(_tCar + 0.1))
        ..lineTo(_xAt(u0, _tCar + 0.1), _yAt(_tCar + 0.1))
        ..close();
      _fill.color = p.paper.withValues(alpha: 0.11 * fade);
      canvas.drawPath(_path, _fill);
    }
    final beamY = ground - unit * 0.96;
    // posts and beam, at the gate's own depth
    _line
      ..strokeWidth = math.max(2, unit * 0.05)
      ..color = _post.withValues(alpha: fade);
    for (final s in const [-1.0, 1.0]) {
      canvas.drawLine(Offset(_xAt(s * 1.1, t), ground), Offset(_xAt(s * 1.1, t), beamY), _line);
    }
    canvas.drawLine(Offset(_xAt(-1.1, t), beamY), Offset(_xAt(1.1, t), beamY), _line);
    // a sign above every lane. While the gate is far the signs hang nearer (readable), each tied to its lane on the
    // gate; from [_tRead] on they sit on the beam.
    final ts = _signT;
    final far = ts > t + 0.001;
    final su = _half * ts;
    final signBeam = _yAt(ts) - su * 0.96;
    final laneW = 2 * su / n;
    final pw = laneW * 0.9;
    final k = pw / _Plate.w;
    final ph = _Plate.h * k;
    final seen = ((t - _tStart) / 0.06).clamp(0.0, 1.0) * fade;
    final cy = signBeam + ph * 0.5 + su * 0.07;
    for (var i = 0; i < n; i++) {
      final plate = _plates[i];
      if (plate == null) continue;
      final cx = _xAt(_laneU(i, n), ts);
      final state = _signs[i];
      _line
        ..strokeWidth = math.max(1, su * 0.014)
        ..color = _hang.withValues(alpha: (far ? 0.75 : 1) * seen);
      if (far) {
        canvas.drawLine(Offset(cx, cy - ph * 0.5), Offset(_xAt(_laneU(i, n), t), beamY), _line);
      } else {
        canvas.drawLine(Offset(cx - pw * 0.3, signBeam), Offset(cx - pw * 0.3, cy - ph * 0.45), _line);
        canvas.drawLine(Offset(cx + pw * 0.3, signBeam), Offset(cx + pw * 0.3, cy - ph * 0.45), _line);
      }
      final lift = i == _carLane && state == _Sign.plain && _phase != RunnerPhase.pass ? 1.05 : 1.0;
      canvas.save();
      canvas.translate(cx, cy);
      canvas.scale(k * lift * (state == _Sign.good ? 1 + 0.16 * _pop : 1));
      plate.paint(canvas, state, seen);
      canvas.restore();
      if (state == _Sign.hint && !reduceMotion) {
        // a gentle pulse under the hinted sign
        _fill.color = p.gold.withValues(alpha: (0.12 + 0.1 * math.sin(_time * 5)) * fade);
        canvas.drawOval(Rect.fromCenter(center: Offset(_xAt(_laneU(i, n), t), ground), width: 2 * unit / n * 0.8, height: unit * 0.16), _fill);
      }
    }
  }

  void _drawCar(Canvas canvas, GamePalette p) {
    final t = _tCar;
    final n = laneCount;
    final x = _xAt(_carU, t);
    final y = _yAt(t) + _half * 0.06;
    final laneW = 2 * _half * t / n;
    final cw = math.min(laneW * 0.84, _half * 0.52);
    final k = cw / 100;
    final pod = vehicle == RunnerVehicle.pod;
    // the shadow
    _fill.color = p.ink.withValues(alpha: 0.28);
    canvas.drawOval(Rect.fromCenter(center: Offset(x, y - cw * 0.03), width: cw * 1.05, height: cw * 0.2), _fill);
    if (_ring > 0) {
      // a right answer: a ring of light opens around the car
      _line
        ..strokeWidth = math.max(1.5, cw * 0.05 * _ring)
        ..color = p.gold.withValues(alpha: 0.7 * _ring);
      canvas.drawOval(Rect.fromCenter(center: Offset(x, y - cw * 0.3), width: cw * (1.2 + 1.6 * (1 - _ring)), height: cw * (0.7 + 0.9 * (1 - _ring))), _line);
    }
    if (trail != RunnerTrail.none && !reduceMotion) {
      canvas.save();
      canvas.translate(x, y - cw * 0.08);
      _trailArt.paint(canvas, p, trail, _fill, width: cw, length: math.max(cw * 0.55, _h - y + cw * 0.3), phase: _time, strength: 0.8 + 0.2 * _boost);
      canvas.restore();
    }
    final bob = reduceMotion ? 0.0 : math.sin(_time * (pod ? 3.2 : 14)) * (pod ? 2.0 : 0.6) * theme.bounce;
    final jolt = _shake > 0 ? math.sin(_shake * 38) * _shake * cw * 0.07 : 0.0;
    canvas.save();
    canvas.translate(x + jolt, y + bob);
    // the car leans into its move
    canvas.rotate(carLean + (_shake > 0 ? math.sin(_shake * 30) * _shake * 0.05 : 0));
    canvas.scale(k);
    canvas.translate(-50, -78);
    if ((_boost > 0.05 || vehicle == RunnerVehicle.rocket) && !reduceMotion) {
      // exhaust glow
      final glow = vehicle == RunnerVehicle.rocket ? math.max(_boost, 0.35 + 0.1 * math.sin(_time * 23)) : _boost;
      _fill.color = p.gold.withValues(alpha: 0.5 * glow);
      canvas.drawOval(const Rect.fromLTWH(30, 70, 40, 14), _fill);
    }
    canvas.drawPicture(_carPicture(_mood));
    canvas.restore();
  }

  void _drawParticles(Canvas canvas) {
    final items = _particles.items;
    for (var i = 0; i < items.length; i++) {
      final q = items[i];
      final f = 1 - q.age / q.life;
      _fill.color = q.color.withValues(alpha: f.clamp(0.0, 1.0));
      canvas.drawCircle(Offset(q.x, q.y), q.size * (0.4 + 0.6 * f), _fill);
    }
  }

  /// Frees the cached pictures (the host calls it with the game's removal).
  @override
  void onRemove() {
    _sky?.dispose();
    _hillsFar?.dispose();
    _hillsNear?.dispose();
    _road?.dispose();
    _tree?.dispose();
    _tree2?.dispose();
    for (final pl in _planets) {
      pl?.dispose();
    }
    for (final c in _car.values) {
      c.dispose();
    }
    _car.clear();
    for (var i = 0; i < _plates.length; i++) {
      _plates[i]?.dispose();
      _plates[i] = null;
    }
    _sky = _hillsFar = _hillsNear = _road = _tree = _tree2 = null;
    super.onRemove();
  }
}

/// One sign: the plate and its word, laid out once (the Arabic text keeps its marks: a tall line, no clipping). A
/// long answer wraps (up to three lines) at the largest of four sizes that fits before it is scaled down; the plate's
/// colours for every state are worked out here, so a frame only draws.
class _Plate {
  _Plate(this.label, GamePalette p,
      {bool quran = false, bool calm = false, double outline = 0, required Color good, required Color bad, Color? lane}) {
    final rtl = textIsRtl(label);
    final sacred = quran && rtl;
    TextPainter build(double size, double width) => TextPainter(
          text: TextSpan(
              text: label,
              style: sacred ? quranTextStyle(size * 0.84, color: p.ink).copyWith(height: 1.7) : appText(size, w: FontWeight.w800, c: p.ink, h: rtl ? 1.5 : 1.2)),
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          textAlign: TextAlign.center,
          maxLines: 3,
        )..layout(maxWidth: width);
    final words = label.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    final longest = words.isEmpty ? label : words.reduce((a, b) => a.length >= b.length ? a : b);
    TextPainter? fit;
    for (final size in const [38.0, 31.0, 25.0, 20.0]) {
      final tp = build(size, textW);
      final word = TextPainter(text: TextSpan(text: longest, style: tp.text!.style), textDirection: tp.textDirection, maxLines: 1)..layout();
      final ok = !tp.didExceedMaxLines && tp.height <= textH && word.width <= textW;
      word.dispose();
      if (ok) {
        fit = tp;
        break;
      }
      tp.dispose();
    }
    _tp = fit ?? build(20, textW * 1.7);
    _fit = math.min(1.0, math.min(textW / math.max(1, _tp.width), textH / math.max(1, _tp.height)));
    final badge = lane != null;
    _stroke = badge ? 7 : (calm ? 2.5 : 3.5 + outline);
    _fill = [p.paper, p.paper, Color.lerp(p.paper, good, 0.26)!, Color.lerp(p.paper, bad, 0.24)!, Color.lerp(p.paper, p.far, 0.5)!];
    _edge = [lane ?? (calm ? Color.lerp(p.paper, p.accent, 0.5)! : p.accent), p.gold, good, bad, p.far];
    _shadow = p.ink;
    _lip = p.paper;
  }

  /// The plate and the room for its word, in design units.
  static const double w = 120, h = 76, textW = 104, textH = 62;

  final String label;
  late final TextPainter _tp;

  void dispose() => _tp.dispose();
  late final double _fit, _stroke;
  late final List<Color> _fill, _edge;
  late final Color _shadow, _lip;
  final Paint _paint = Paint();
  static final RRect _rr = RRect.fromRectAndRadius(const Rect.fromLTWH(-w / 2, -h / 2, w, h), const Radius.circular(15));
  static final RRect _rrShadow = _rr.shift(const Offset(0, 5));
  static final RRect _rrLip = RRect.fromRectAndRadius(const Rect.fromLTWH(-w / 2 + 8, -h / 2 + 4, w - 16, 9), const Radius.circular(5));

  void paint(Canvas c, _Sign state, double alpha) {
    if (alpha <= 0) return;
    final s = state.index;
    // a soft drop shadow, the plate, its edge, a lip of light at the top
    _paint
      ..style = PaintingStyle.fill
      ..color = _shadow.withValues(alpha: 0.22 * alpha);
    c.drawRRect(_rrShadow, _paint);
    _paint.color = _fill[s].withValues(alpha: (state == _Sign.dim ? 0.8 : 1) * alpha);
    c.drawRRect(_rr, _paint);
    _paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke + (state == _Sign.good || state == _Sign.hint ? 1.5 : 0)
      ..color = _edge[s].withValues(alpha: alpha);
    c.drawRRect(_rr, _paint);
    _paint
      ..style = PaintingStyle.fill
      ..color = _lip.withValues(alpha: 0.4 * alpha);
    c.drawRRect(_rrLip, _paint);
    if (alpha < 0.45) return;
    c.save();
    c.scale(_fit);
    _tp.paint(c, Offset(-_tp.width / 2, -_tp.height / 2));
    c.restore();
  }
}

/// The widget: the game inside a [FlameHost], fed by a [GameInputSurface] (keys, a tap, a continuous drag) and the
/// tilt. With a [session] the engine and the input stop while the round is paused.
class LaneRunnerView extends StatefulWidget {
  const LaneRunnerView({
    super.key,
    required this.game,
    required this.semanticLabel,
    this.session,
    this.silent = false,
    this.tilt = false,
    this.tiltEvents,
    this.laneLabels = const [],
  });
  final LaneRunnerGame game;
  final String semanticLabel;

  /// The round: paused or over = the road stands still and no input is read.
  final GameSession? session;

  /// No vibration (tests).
  final bool silent;

  /// The answer of each lane (the open gate): a screen reader gets one button per lane to drive through it.
  final List<String> laneLabels;

  /// Steer by tilting the phone (setting `tilt`).
  final bool tilt;

  /// The tilt source ([tiltStream] by default); tests pass their own.
  final Stream<({double x, double y})>? tiltEvents;

  @override
  State<LaneRunnerView> createState() => _LaneRunnerViewState();
}

class _LaneRunnerViewState extends State<LaneRunnerView> {
  StreamSubscription<({double x, double y})>? _tilt;
  late final GameInput _input = GameInput(calm: widget.game.calm);

  @override
  void initState() {
    super.initState();
    _bind(widget.game);
    widget.session?.addListener(_sync);
    _sync();
    if (widget.tilt) {
      // accelerometer x is positive when the phone leans left; the game filters it
      _tilt = (widget.tiltEvents ?? tiltStream()).listen((e) => widget.game.tiltTo(e.x));
    }
  }

  void _bind(LaneRunnerGame g) {
    g.input = _input;
    g.onLaneChanged = _tick;
    _input.addEventListener(g.onInputEvent);
  }

  void _unbind(LaneRunnerGame g) {
    _input.removeEventListener(g.onInputEvent);
    if (identical(g.input, _input)) g.input = null;
    g.onLaneChanged = null;
  }

  void _sync() {
    final s = widget.session;
    widget.game.active = s == null || !(s.paused || s.finished);
  }

  void _tick(int lane) {
    if (!widget.silent) GameFeedback.instance.vibrate(GameHaptic.select, calm: widget.game.calm);
  }

  @override
  void didUpdateWidget(LaneRunnerView old) {
    super.didUpdateWidget(old);
    if (old.game != widget.game) {
      _unbind(old.game);
      _bind(widget.game);
    }
    if (old.session != widget.session) {
      old.session?.removeListener(_sync);
      widget.session?.addListener(_sync);
    }
    _sync();
  }

  @override
  void dispose() {
    _tilt?.cancel();
    widget.session?.removeListener(_sync);
    _unbind(widget.game);
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GameInputSurface(
      input: _input,
      session: widget.session,
      child: Stack(fit: StackFit.expand, children: [
        FlameHost(
          game: widget.game,
          session: widget.session,
          semanticLabel: widget.semanticLabel,
          onReduceMotion: (v) => widget.game.reduceMotion = v,
        ),
        if (widget.laneLabels.isNotEmpty)
          Row(textDirection: TextDirection.ltr, children: [
            for (var i = 0; i < widget.laneLabels.length; i++)
              Expanded(
                child: Semantics(
                  button: true,
                  label: t('الطريق ${i + 1} من ${widget.laneLabels.length}: ${widget.laneLabels[i]}',
                      'Lane ${i + 1} of ${widget.laneLabels.length}: ${widget.laneLabels[i]}'),
                  onTap: () {
                    widget.game.moveTo(i);
                    widget.game.commit(i);
                  },
                  child: const SizedBox.expand(),
                ),
              ),
          ]),
      ]),
    );
  }
}
