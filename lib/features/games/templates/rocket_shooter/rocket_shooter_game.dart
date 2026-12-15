// lib/features/games/templates/rocket_shooter/rocket_shooter_game.dart — the Flame game of Rocket Shooter (v5 G3).
//
//   RocketShooterGame   a rocket at the bottom, the answers of one question fall as glowing capsules, a shot at the
//                       right one scores. It reads GameInput only (keys, mouse, a dragged finger, the fire button)
//                       and reports to the GameSession: `answer(i, a)` for a hit, nothing for a capsule that got
//                       away (the item stays unanswered, a life is lost here).
//   ShooterHud          what the widgets above the scene show (lives, points, combo, wave, how it ended)
//   ShooterCue          what just happened, for the sounds and the vibration of the view
//
// A wave = one item. Every wave falls faster (`shooterPace`). A boss wave: the options are the weak points under a
// ship that comes down slowly; a select_all boss takes several hits and sends ONE answer (the picks) when it is
// beaten, when it lands or when the lives end. Three lives: a wrong hit, or the right answer reaching the rocket's
// line, costs one. The round ends with `done` after the last wave or `lives` when none is left.
//
// 60 fps: the sky, the rocket, the boss and every capsule (with its text) are pictures recorded once; the bullets,
// the particles, the pops and the stars are fixed pools (a ring buffer, Float32List points); the paints and the
// shaders are made once. Nothing is laid out or recorded in a frame: only when a wave starts or the size changes.
//
// Reduce motion: no particles, no shake, no tilt, no flicker and a still sky; an explosion is one disc that fades;
// everything falls 28 % slower.
//
// Hubs U1, the guns and the power-ups:
//   - the rocket has gun 1 (one bolt), 2 (twin bolts from the wing cannons) or 3 (a triple spread, a nose cannon).
//     The round starts on the gun the learner keeps ([startGun], from the draw's `upgrades`) and a run of right
//     answers inside the round gives the next one (`shooterGunFor`); it is never lost in the round. Each gun has its
//     own rocket picture, bolts, muzzle light and pace of fire, and from gun 2 the wrong capsules break up when the
//     right one is hit. AIM never changes: a capsule is answered only by a volley whose centre line is under it, so
//     a wider gun can never pick a neighbour by accident; a side bolt that touches a capsule just sparks;
//   - a power-up is a bubble that drifts across the field once every third question (`shooterPowerFor`): a bolt
//     that touches it takes it, the volley and the bolts behind it end there and the trigger rests for 0.4 s, so
//     reaching for a bubble under a capsule does not answer the question by accident. `shield` = a ring round the rocket that takes the next lost heart
//     (the answer itself is still sent as it was); `slow` = everything falls at half pace for six seconds;
//   - Reduce motion keeps all of it playable: the bubble goes straight and slower, the rings do not pulse, a new gun
//     is a still ring that fades, and there is no muzzle light.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart' show appText;
import 'package:flutter_education_app/features/games/bases/lane_runner.dart' show textIsRtl;
import 'package:flutter_education_app/features/games/core/flame_host.dart';
import 'package:flutter_education_app/features/games/core/game_input.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';

import 'rocket_shooter_art.dart';
import 'rocket_shooter_round.dart';

enum ShooterPhase { idle, intro, play, outro, won, lost, stopped }

enum ShooterTargetState { live, hit, dud, reveal, fade, gone }

enum ShooterCue { shot, hit, miss, escape, bossHit, bossDown, wave, bossWave, won, lost, gunUp, power, shield, slow, saved }

/// How a finished round ended on the scene.
enum ShooterOutcome { won, lost }

class ShooterHud {
  const ShooterHud({
    this.lives = kShooterLives,
    this.maxLives = kShooterLives,
    this.points = 0,
    this.combo = 0,
    this.bestCombo = 0,
    this.wave = 0,
    this.waves = 0,
    this.boss = false,
    this.hits = 0,
    this.shots = 0,
    this.prompt = '',
    this.outcome,
    this.gun = 1,
    this.run = 0,
    this.nextRun,
    this.shield = false,
    this.slowS = 0,
  });

  final int lives, maxLives, points, combo, bestCombo;

  /// 1-based; 0 before the first wave.
  final int wave, waves;
  final bool boss;
  final int hits, shots;

  /// The question of the wave on the screen.
  final String prompt;
  final ShooterOutcome? outcome;

  /// The gun now (1..3), the run of right answers so far and the run that gives the next gun (null = the top).
  final int gun, run;
  final int? nextRun;

  /// A shield is held; seconds of slow time left (0 = none).
  final bool shield;
  final int slowS;

  /// Right hits out of the shots fired, 0..100.
  int get accuracy => shots == 0 ? 0 : (hits * 100 / shots).round().clamp(0, 100);
}

/// The words the scene itself draws.
class ShooterLabels {
  const ShooterLabels({
    this.wave = _wave,
    this.boss = 'BOSS',
    this.combo = 'COMBO',
    this.gun = _gun,
    this.shield = 'SHIELD',
    this.slow = 'SLOW TIME',
    this.saved = 'SHIELD USED',
  });
  final String Function(int n) wave;
  final String boss, combo;

  /// What the scene says when gun [n] (2 or 3) is earned, a bubble is taken and a shield takes a hit.
  final String Function(int n) gun;
  final String shield, slow, saved;

  static String _wave(int n) => 'WAVE $n';
  static String _gun(int n) => n >= 3 ? 'TRIPLE GUNS' : 'TWIN GUNS';
}

/// One thing to shoot. The game owns and reuses nothing of it across waves: a wave makes its targets once.
class ShooterTarget {
  ShooterTarget(this.option, this.col);
  final ShooterOption option;
  final int col;
  double x = 0, y = 0, w = 0, h = 0, baseX = 0, phase = 0, t = 0, alpha = 1;
  int tier = 0;
  ShooterTargetState state = ShooterTargetState.gone;
  ui.Picture? _pic;
  RRect _shape = RRect.zero;

  bool get correct => option.correct;
  int get value => option.value;
  Rect get rect => Rect.fromCenter(center: Offset(x, y), width: w, height: h);
}

class _Particle {
  double x = 0, y = 0, vx = 0, vy = 0, age = 0, life = 1, size = 1, rot = 0, spin = 0, drag = 0;

  /// 0 spark, 1 shard, 2 ring, 3 flash, 4 flame.
  int kind = 0, ramp = 0;
  bool on = false;
}

class _Bullet {
  double x = 0, y = 0;

  /// Sideways share of the climb (0 = straight up) and the centre line of the volley it belongs to.
  double slope = 0, aim = 0;

  /// A side bolt of the triple spread: it never answers.
  bool side = false;
  bool on = false;

  /// The volley it was fired in.
  int volley = 0;
}

class _Pop {
  TextPainter? tp;
  double x = 0, y = 0, age = 0;
  bool on = false;
}

class _Fade {
  double x = 0, y = 0, age = 0, r = 0;
  int ramp = 0;
  bool on = false;
}

// the ramps (indices into _ramps)
const int _rGold = 0, _rStar = 1, _rA = 2, _rB = 3, _rDanger = 4, _rFlame = 5;

class RocketShooterGame extends FlameGame with GuardedFlame {
  RocketShooterGame({
    required this.input,
    required this.session,
    required this.waves,
    this.plan,
    required this.look,
    this.labels = const ShooterLabels(),
    this.quiet = false,
    this.textScale = 1,
    this.powerUps = true,
    int? lives,
    int gun = 1,
  })  : maxLives = lives == null || lives <= 0 ? kShooterLives : lives,
        startGun = shooterGun(gun),
        _rng = math.Random(session.seed * 31 + 11) {
    _lives = maxLives;
    _gun = startGun;
    hud = ValueNotifier<ShooterHud>(
        ShooterHud(lives: _lives, maxLives: maxLives, waves: waves.length, gun: _gun, nextRun: shooterNextGunRun(_gun)));
    _ramps = [look.gold, look.star, look.tints[0], look.tints[1], look.danger, look.flame].map(shooterRamp).toList();
  }

  final GameInput input;
  final GameSession session;
  final List<ShooterWave> waves;

  /// Plans the questions not shown yet again when they changed (GameSession.replan); null = the first plan stays.
  final List<ShooterWave> Function(List<GameItem> left, int from)? plan;
  final ShooterLook look;
  final ShooterLabels labels;

  /// A calm round (the level's setting): no shake.
  final bool quiet;

  /// The device's text size, 1 .. 1.3: the capsules' text follows it.
  final double textScale;
  final int maxLives;

  /// The gun the learner keeps (1..3): the round starts on it.
  final int startGun;

  /// False = no bubbles (a test of the plain game).
  final bool powerUps;
  final math.Random _rng;

  late final ValueNotifier<ShooterHud> hud;

  /// Sounds and vibration are the view's: it hears what happened here.
  void Function(ShooterCue cue)? onCue;

  static const int _maxParticles = 240, _maxBullets = 24;
  static const double _spread = 0.2;
  static const double _baseFall = 12.5;

  // ---- the scene's fixed parts ----
  late final List<List<Color>> _ramps;
  final List<_Particle> _parts = List.generate(_maxParticles, (_) => _Particle());
  final List<_Bullet> _bullets = List.generate(_maxBullets, (_) => _Bullet());
  final List<_Pop> _pops = List.generate(5, (_) => _Pop());
  final List<_Fade> _fades = List.generate(6, (_) => _Fade());
  final List<Float32List> _stars = [Float32List(0), Float32List(0), Float32List(0)];
  final Path _flame = shooterFlamePath();
  final Paint _p = Paint();
  final Paint _stroke = Paint()..style = PaintingStyle.stroke;
  final Paint _layer = Paint();
  final Paint _flameOut = Paint(), _flameIn = Paint(), _engine = Paint();
  final List<Paint> _starPaint = [Paint(), Paint(), Paint()];
  final Paint _glow = Paint()..blendMode = BlendMode.plus;
  final Paint _boltGlow = Paint()..strokeCap = StrokeCap.round, _boltCore = Paint()..strokeCap = StrokeCap.round;
  ui.Picture? _sky, _rocket, _bossPic;
  final List<ui.Picture?> _bubPics = [null, null];
  int _cursor = 0, _alive = 0;

  // ---- layout ----
  double _w = 0, _h = 0, _u = 1;
  double _top = 0, _bottom = 0, _left = 0, _right = 0;
  double _insetT = 0, _insetB = 0, _insetL = 0, _insetR = 0;
  double _rocketH = 60, _rocketW = 40, _rocketY = 0, _escapeY = 0;
  bool _rtl = false;

  // ---- the round ----
  ShooterPhase _phase = ShooterPhase.idle;
  int _waveIndex = -1;
  ShooterWave? _wave;
  List<ShooterTarget> _targets = const [];
  double _time = 0, _phaseT = 0, _outroLen = 1, _endT = 0;
  int _lives = kShooterLives, _combo = 0, _bestCombo = 0, _points = 0, _hits = 0, _shots = 0;
  bool reduced = false;

  // the rocket
  double _x = -1, _tilt = 0, _cool = 0, _recoil = 0, _blinkT = 0, _shieldT = 0, _boost = 0, _flyY = 0, _emit = 0;
  double? _aim;
  Offset? _lastPointer;
  bool _queued = false, _rocketGone = false;

  // the guns and the power-ups
  int _gun = 1, _run = 0, _bestRun = 0, _slowShown = 0, _volley = 0;
  double _gunT = 9, _muzzle = 0, _slowT = 0, _guardT = 9, _gunOff = 0;
  bool _guard = false, _multiClean = true;
  bool _bubOn = false;
  ShooterPower _bubKind = ShooterPower.shield;
  double _bubX = 0, _bubY = 0, _bubT = 0, _bubGot = -1, _bubR = 18, _bubDir = 1;
  TextPainter? _notice;
  double _noticeT = 9;

  // the falling wave
  double _spawnY = 0, _fallD = 1, _prog = 0, _tierGap = 0, _sway = 0;

  // the boss
  double _bossX = 0, _bossY = 0, _bossW = 0, _bossH = 0, _bossT = 0, _bossFlash = 0, _bossFade = 1, _bossLift = 0;
  double _pitch = 0, _conv = 0, _podH = 0, _chainT = 0;
  int _cols = 0, _chain = 0;
  bool _scroll = false, _bossGone = false, _multiSent = false;
  final Set<int> _picks = {};

  // the words on the scene
  TextPainter? _banner, _comboTp, _comboLabel;
  int _comboShown = 0;
  double _comboT = 9, _shakeT = 0, _shakeAmp = 0;

  // ---- what the view and the tests read ----
  ShooterPhase get phase => _phase;
  int get waveIndex => _waveIndex;
  ShooterWave? get wave => _wave;
  List<ShooterTarget> get targets => _targets;
  int get lives => _lives;
  int get combo => _combo;
  int get points => _points;
  double get rocketX => _x;
  double get rocketY => _rocketY;

  /// The line the right answer must not reach.
  double get escapeY => _escapeY;
  int get particleCount => _alive;
  int get bulletCount => _bullets.where((b) => b.on).length;

  /// The gun now, the run of right answers so far and the best one of the round.
  int get gun => _gun;
  int get run => _run;
  int get bestRun => _bestRun;
  bool get shielded => _guard;
  bool get slowed => _slowT > 0;

  /// The bubble on the field, null when there is none to take.
  ShooterPower? get bubble => _bubOn && _bubGot < 0 ? _bubKind : null;
  Offset get bubbleAt => Offset(_bubX, _bubY);

  /// Everything alive on the scene now (the frame budget's count): targets, bolts, words, the bubble, the boss and
  /// the rocket. The particles are points of a fixed pool with their own cap ([particleCount]).
  int get liveEntities {
    var n = 1 + (_bubOn ? 1 : 0) + ((_wave?.boss ?? false) && !_bossGone ? 1 : 0);
    for (final t in _targets) {
      if (t.state != ShooterTargetState.gone) n++;
    }
    for (final b in _bullets) {
      if (b.on) n++;
    }
    for (final p in _pops) {
      if (p.on) n++;
    }
    for (final f in _fades) {
      if (f.on) n++;
    }
    return n;
  }

  /// A test: wave [k] starts now, whatever was on the scene.
  @visibleForTesting
  void debugStartWave(int k) => _startWave(k.clamp(0, waves.length - 1));
  bool get shaking => _shakeT > 0;

  /// Pixels a second the capsules of this wave fall (a boss: its ship).
  double get fallSpeed => _fallD / _fallTime * _slowK;
  double get _slowK => _slowT > 0 ? kShooterSlowFactor : 1.0;
  double get _pace => shooterPace(math.max(0, _waveIndex), speed: session.settings.speed, slow: reduced);
  double get _fallTime => math.max(4.2, _baseFall / _pace);
  double get _bossTime => math.max(9.0, (20 + 2.5 * _targets.length) * (_scroll ? 1.5 : 1) / _pace);
  double get _introLen => reduced ? 0.5 : ((_wave?.boss ?? false) ? 1.3 : 0.9);

  @override
  Color backgroundColor() => look.deep;

  /// Reduce motion, from the host.
  void setReduced(bool v) {
    if (reduced == v) return;
    reduced = v;
    if (v) {
      for (final p in _parts) {
        p.on = false;
      }
      _alive = 0;
      _shakeT = 0;
      _tilt = 0;
    }
  }

  /// The room the widgets take around the play field: the question panel on top, the fire button and the safe
  /// areas at the sides and the bottom.
  void setInsets({required double top, required double bottom, double left = 0, double right = 0, bool rtl = false}) {
    if (top == _insetT && bottom == _insetB && left == _insetL && right == _insetR && rtl == _rtl) return;
    _insetT = top;
    _insetB = bottom;
    _insetL = left;
    _insetR = right;
    _rtl = rtl;
    if (_w > 0) _layout(pictures: false);
  }

  /// Puts the rocket at [x] (a test, a screen reader's action).
  void moveTo(double x) {
    _aim = null;
    _x = x.clamp(_left + _rocketW / 2, _right - _rocketW / 2);
  }

  // ───────────────────────────────────────────────────────────────────────────
  //  Layout
  // ───────────────────────────────────────────────────────────────────────────

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (size.x == _w && size.y == _h && _sky != null) return;
    _w = size.x;
    _h = size.y;
    if (_w > 0 && _h > 0) _layout(pictures: true);
  }

  void _layout({required bool pictures}) {
    _u = (math.min(_w, _h) / 400).clamp(0.72, _w >= 900 ? 1.35 : 1.15);
    _top = math.min(_insetT, _h * 0.5);
    _bottom = _h - _insetB;
    _left = _insetL;
    _right = math.max(_left + 120, _w - _insetR);
    _rocketH = 64 * _u;
    _rocketW = shooterRocketWidth(_rocketH);
    _rocketY = _bottom - _rocketH * 0.5 - 30 * _u;
    _escapeY = _rocketY - _rocketH * 0.5 - 4 * _u;
    if (_x < 0) {
      _x = (_left + _right) / 2;
    } else {
      _x = _x.clamp(_left + _rocketW / 2, _right - _rocketW / 2);
    }
    if (pictures) {
      _sky?.dispose();
      _sky = paintShooterBackdrop(Size(_w, _h), look, seed: session.seed + 7);
      _dressRocket();
      _bubR = 19 * _u;
      for (final k in ShooterPower.values) {
        _bubPics[k.index]?.dispose();
        _bubPics[k.index] = paintShooterBubble(_bubR, look, k);
      }
      _seedStars();
      _flameOut.shader = ui.Gradient.linear(Offset.zero, const Offset(0, 1), [look.flame, look.flame.withValues(alpha: 0.85), look.trim.withValues(alpha: 0)], const [0, 0.45, 1]);
      _flameIn.shader = ui.Gradient.linear(Offset.zero, const Offset(0, 1), [look.star, look.star.withValues(alpha: 0.8), look.flame.withValues(alpha: 0)], const [0, 0.5, 1]);
      _engine.shader = ui.Gradient.radial(Offset.zero, _rocketW * 1.5, [look.flame.withValues(alpha: 0.42), look.flame.withValues(alpha: 0)]);
      _glow.shader = ui.Gradient.radial(Offset.zero, 1, [look.star, look.star.withValues(alpha: 0.5), look.star.withValues(alpha: 0)], const [0, 0.35, 1]);
    }
    if (_wave != null && (_phase == ShooterPhase.play || _phase == ShooterPhase.outro || _phase == ShooterPhase.intro)) _sizeTargets();
  }

  /// The rocket of the gun it has now, and its bolts.
  void _dressRocket() {
    _rocket?.dispose();
    _rocket = paintShooterRocket(_rocketH, look, gun: _gun);
    _gunOff = shooterGunOffset(_rocketH);
    _boltGlow
      ..strokeWidth = const [8.0, 9.0, 10.0][_gun - 1] * _u
      ..color = [look.bolt, look.trim, look.gold][_gun - 1].withValues(alpha: 0.34);
    _boltCore
      ..strokeWidth = const [3.0, 3.4, 3.8][_gun - 1] * _u
      ..color = look.star;
  }

  void _seedStars() {
    final area = (_w * _h / (390 * 800)).clamp(0.6, 3.2);
    final counts = [(46 * area).round(), (26 * area).round(), (10 * area).round()];
    final r = math.Random(session.seed + 3);
    for (var l = 0; l < 3; l++) {
      final a = Float32List(counts[l] * 2);
      for (var i = 0; i < a.length; i += 2) {
        a[i] = r.nextDouble() * _w;
        a[i + 1] = r.nextDouble() * _h;
      }
      _stars[l] = a;
      _starPaint[l]
        ..strokeCap = StrokeCap.round
        ..strokeWidth = const [1.2, 1.9, 2.8][l] * _u
        ..color = look.star.withValues(alpha: const [0.5, 0.75, 0.95][l]);
    }
  }

  TextPainter _text(String s, double size, Color c, {FontWeight w = FontWeight.w800, double? maxWidth, int? maxLines}) {
    return TextPainter(
      text: TextSpan(text: s, style: appText(size, w: w, c: c, h: 1.25)),
      textAlign: TextAlign.center,
      textDirection: textIsRtl(s) ? TextDirection.rtl : TextDirection.ltr,
      maxLines: maxLines,
      ellipsis: maxLines == null ? null : '…',
    )..layout(maxWidth: maxWidth ?? double.infinity);
  }

  /// Sizes the wave's capsules for the field as it is now and records their pictures.
  void _sizeTargets() {
    final wv = _wave;
    final n = _targets.length;
    if (wv == null || n == 0) return;
    final fw = _right - _left;
    var capW = 0.0;
    var stagger = false;
    final colW = fw / n;
    if (wv.boss) {
      // as many weak points as fit side by side; more than that go round the ship, one slot kept for the two that
      // fade in and out at the ends
      final slots = math.max(2, (fw / (112 * _u)).floor());
      _scroll = n > slots;
      _cols = _scroll ? slots - 1 : n;
      _pitch = _scroll ? fw / slots : math.min(fw / n, 150 * _u);
      capW = _pitch - 10 * _u;
    } else {
      stagger = n > 2 && colW < 128 * _u;
      capW = stagger ? math.min(colW * 1.4, 190 * _u) : math.min(colW - 12 * _u, 236 * _u);
    }
    final scale = textScale.clamp(1.0, 1.3);
    var maxH = 40.0 * _u;
    final painters = <TextPainter>[];
    for (final t in _targets) {
      var size = (15.5 * _u).clamp(12.5, 19.0) * scale;
      var tp = _text(t.option.text, size, look.text, maxWidth: math.max(24, capW - 26), maxLines: 3);
      while (tp.didExceedMaxLines && size > 11) {
        tp.dispose();
        size -= 1.5;
        tp = _text(t.option.text, size, look.text, maxWidth: math.max(24, capW - 26), maxLines: 3);
      }
      painters.add(tp);
      maxH = math.max(maxH, tp.height + 16 * _u);
    }
    for (var i = 0; i < n; i++) {
      final t = _targets[i], tp = painters[i];
      t.w = wv.boss || stagger ? capW : math.min(capW, math.max(86 * _u, tp.width + 44));
      t.h = maxH;
      t._shape = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: t.w, height: t.h), Radius.circular(math.min(t.h / 2, wv.boss ? 14 : 20)));
      t._pic?.dispose();
      t._pic = paintShooterCapsule(Size(t.w, t.h), tp, look, look.tints[t.col % look.tints.length], pod: wv.boss);
      tp.dispose();
      if (!wv.boss) {
        t.baseX = (_left + (t.col + 0.5) * colW).clamp(_left + t.w / 2 + 4, math.max(_left + t.w / 2 + 4, _right - t.w / 2 - 4));
        t.tier = stagger && (t.col + _waveIndex).isOdd ? 1 : 0;
      }
    }
    _podH = maxH;
    if (wv.boss) {
      _bossW = math.min(fw - 16, 430 * _u);
      _bossH = math.min(math.min(96 * _u, _bossW * 0.25), math.max(38.0, (_escapeY - _top) * 0.3));
      _bossPic?.dispose();
      _bossPic = paintShooterBoss(Size(_bossW, _bossH), look);
      _placeBoss();
    } else {
      _tierGap = stagger ? maxH + 14 * _u : 0;
      _sway = stagger ? 0 : math.min(7 * _u, math.max(0.0, (colW - capW) / 2));
      _spawnY = _top - maxH / 2 - 4;
      _fallD = math.max(40.0, _escapeY - _spawnY);
      _placeFalling();
    }
  }

  void _placeFalling() {
    for (final t in _targets) {
      t.y = _spawnY + _prog * _fallD - t.tier * _tierGap;
      t.x = t.baseX + (reduced ? 0 : math.sin(_time * 1.1 + t.phase) * _sway);
    }
  }

  double get _bossY0 => _top + _bossH / 2 + 10 * _u;
  double get _bossY1 => math.max(_bossY0 + 1, _escapeY - _podH - 14 * _u - _bossH / 2);

  void _placeBoss() {
    final mid = (_left + _right) / 2;
    final row = _scroll ? _right - _left : _targets.length * _pitch;
    final amp = math.max(0.0, math.min(70 * _u, (_right - _left - math.max(_bossW, row)) / 2 - 2)) * (reduced ? 0.4 : 1);
    _bossX = mid + math.sin(_bossT * (reduced ? 0.4 : 0.7)) * amp;
    _fallD = _bossY1 - _bossY0;
    var y = _bossY0 + _prog * _fallD;
    if (_phase == ShooterPhase.intro) {
      final k = Curves.easeOutCubic.transform((_phaseT / _introLen).clamp(0.0, 1.0));
      y = _top - _bossH + (_bossY0 - (_top - _bossH)) * k;
    }
    _bossY = y - _bossLift;
    final n = _targets.length;
    final rowY = _bossY + _bossH / 2 + _podH / 2 + 8 * _u;
    final window = _cols * _pitch, loop = n * _pitch;
    for (var k = 0; k < n; k++) {
      final t = _targets[k];
      t.y = rowY;
      if (_scroll) {
        final lx = ((k + 0.5) * _pitch + _conv) % loop;
        t.x = _bossX - window / 2 + lx;
        t.alpha = (math.min(lx, window - lx) / (_pitch * 0.5)).clamp(0.0, 1.0);
      } else {
        t.x = _bossX + (k - (n - 1) / 2) * _pitch;
        t.alpha = 1;
      }
    }
  }

  // ───────────────────────────────────────────────────────────────────────────
  //  The frame
  // ───────────────────────────────────────────────────────────────────────────

  @override
  void step(double dt) {
    if (_w <= 0) return;
    if (dt > 0.05) dt = 0.05;
    _time += dt;
    _ambient(dt);
    final over = _phase == ShooterPhase.won || _phase == ShooterPhase.lost;
    if (session.finished && !over) {
      _phase = ShooterPhase.stopped;
      _drain();
      return;
    }
    if (!over && (!session.started || session.paused)) {
      _drain();
      return;
    }
    switch (_phase) {
      case ShooterPhase.idle:
        if (waves.isEmpty) {
          _phase = ShooterPhase.stopped;
          session.finish('done');
        } else {
          _startWave(0);
        }
      case ShooterPhase.intro:
        _phaseT += dt;
        _steer(dt);
        _trigger(dt);
        _moveBullets(dt, hits: false);
        if (_wave!.boss) _placeBoss();
        if (_phaseT >= _introLen) _beginPlay();
      case ShooterPhase.play:
        _phaseT += dt;
        _steer(dt);
        _trigger(dt);
        if (_wave!.boss) {
          _stepBoss(dt);
        } else {
          _stepFalling(dt);
        }
        if (_phase == ShooterPhase.play) _moveBullets(dt, hits: true);
      case ShooterPhase.outro:
        _phaseT += dt;
        _steer(dt);
        _trigger(dt);
        _moveBullets(dt, hits: false);
        _stepOutro(dt);
        if (_phaseT >= _outroLen) _advance();
      case ShooterPhase.won:
        _endT -= dt;
        _boost = 1;
        _flyY -= (260 + 900 * (1.7 - _endT).clamp(0.0, 1.7)) * _u * dt * (reduced ? 0.5 : 1);
        _moveBullets(dt, hits: false);
        if (_endT <= 0 && !session.finished) session.finish('done');
      case ShooterPhase.lost:
        _endT -= dt;
        _stepOutro(dt);
        _moveBullets(dt, hits: false);
        if (_endT <= 0 && !session.finished) session.finish('lives');
      case ShooterPhase.stopped:
        break;
    }
  }

  /// A held round reads no input: what was pressed meanwhile is dropped.
  void _drain() {
    input.takeDrag();
    input.take(GameAction.fire);
    input.take(GameAction.confirm);
    _queued = false;
    _lastPointer = input.pointer;
  }

  void _ambient(double dt) {
    if (!reduced) {
      for (var l = 0; l < 3; l++) {
        final a = _stars[l];
        final v = const [7.0, 18.0, 46.0][l] * _u * (1 + _boost * 2.2) * dt;
        for (var i = 1; i < a.length; i += 2) {
          var y = a[i] + v;
          if (y > _h) y -= _h;
          a[i] = y;
        }
      }
    }
    var alive = 0;
    for (final p in _parts) {
      if (!p.on) continue;
      p.age += dt;
      if (p.age >= p.life) {
        p.on = false;
        continue;
      }
      alive++;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      final d = 1 - p.drag * dt;
      p.vx *= d;
      p.vy *= d;
      p.rot += p.spin * dt;
    }
    _alive = alive;
    for (final f in _fades) {
      if (f.on && (f.age += dt) >= 0.5) f.on = false;
    }
    for (final p in _pops) {
      if (!p.on) continue;
      p.age += dt;
      if (!reduced) p.y -= 46 * _u * dt;
      if (p.age >= 0.9) {
        p.on = false;
        p.tp?.dispose();
        p.tp = null;
      }
    }
    if (_shakeT > 0) _shakeT = math.max(0, _shakeT - dt);
    if (_blinkT > 0) _blinkT = math.max(0, _blinkT - dt);
    if (_shieldT > 0) _shieldT = math.max(0, _shieldT - dt);
    if (_recoil > 0) _recoil = math.max(0, _recoil - dt * 8);
    if (_bossFlash > 0) _bossFlash = math.max(0, _bossFlash - dt);
    if (_muzzle > 0) _muzzle = math.max(0, _muzzle - dt * 12);
    _gunT += dt;
    _guardT += dt;
    _noticeT += dt;
    if (_noticeT >= 1.4 && _notice != null) {
      _notice!.dispose();
      _notice = null;
    }
    if (_boost > 0 && _phase != ShooterPhase.won) _boost = math.max(0, _boost - dt * 1.4);
    _comboT += dt;
  }

  // ---- the rocket ----

  void _steer(double dt) {
    final before = _x;
    final drag = input.takeDrag();
    final p = input.pointer;
    if (drag.dx != 0) {
      // a dragged finger (or a pressed mouse) moves the rocket by as much
      _x += drag.dx;
      _aim = null;
      _lastPointer = p;
    } else if (p != _lastPointer) {
      // a mouse that moved without a button: the rocket goes under it. A finger that just touched does not pull it.
      if (p != null && _lastPointer != null) _aim = p.dx;
      _lastPointer = p;
    }
    final ax = input.axis.dx;
    final speed = 540 * _u * (reduced ? 0.8 : 1);
    if (ax != 0) {
      _aim = null;
      _x += ax * speed * dt;
    } else if (_aim != null) {
      final d = _aim! - _x;
      final most = speed * 2.2 * dt;
      _x += d.clamp(-most, most);
      if (d.abs() < 0.5) _aim = null;
    }
    _x = _x.clamp(_left + _rocketW / 2, math.max(_left + _rocketW / 2, _right - _rocketW / 2));
    if (reduced) {
      _tilt = 0;
    } else {
      final want = (((_x - before) / math.max(dt, 0.001)) / (speed * 1.2)).clamp(-1.0, 1.0) * 0.24;
      _tilt += (want - _tilt) * math.min(1.0, dt * 10);
    }
    // the exhaust
    if (!reduced && !_rocketGone) {
      _emit += dt * (58 + 40 * _boost);
      while (_emit >= 1) {
        _emit -= 1;
        final q = _spawn();
        if (q == null) break;
        q
          ..kind = 4
          ..x = _x + (_rng.nextDouble() - 0.5) * _rocketW * 0.24
          ..y = _rocketY + _rocketH * 0.5
          ..vx = (_rng.nextDouble() - 0.5) * 46 * _u - _tilt * 220 * _u
          ..vy = (150 + _rng.nextDouble() * 170) * _u
          ..life = 0.2 + _rng.nextDouble() * 0.22
          ..size = (1.8 + _rng.nextDouble() * 2.4) * _u
          ..drag = 1.2
          ..ramp = _rng.nextBool() ? _rFlame : _rB;
      }
    }
  }

  void _trigger(double dt) {
    _cool -= dt;
    final presses = input.take(GameAction.fire) + input.take(GameAction.confirm);
    if (presses > 0) _queued = true;
    if (_cool > 0) return;
    if (_queued) {
      _queued = false;
      _shoot(0.16);
    } else if (input.firing || input.held(GameAction.confirm)) {
      _shoot(0.26);
    }
  }

  /// One volley of the gun: one bolt, twin bolts from the wing cannons, or a triple spread. One shot in the count.
  void _shoot(double cooldown) {
    if (_rocketGone) return;
    final nose = _rocketY - _rocketH * 0.5, wing = _rocketY - _rocketH * 0.14;
    _volley++;
    var fired = false;
    switch (_gun) {
      case 1:
        fired = _bolt(_x, nose, 0, false);
      case 2:
        fired = _bolt(_x - _gunOff, wing, 0, false);
        fired = _bolt(_x + _gunOff, wing, 0, false) || fired;
      default:
        fired = _bolt(_x, nose - _rocketH * 0.08, 0, false);
        fired = _bolt(_x - _gunOff, wing, -_spread, true) || fired;
        fired = _bolt(_x + _gunOff, wing, _spread, true) || fired;
    }
    if (!fired) return;
    _cool = cooldown * shooterGunCooldown(_gun);
    _recoil = 1;
    if (!reduced) _muzzle = 1;
    _shots++;
    onCue?.call(ShooterCue.shot);
  }

  bool _bolt(double x, double y, double slope, bool side) {
    for (final b in _bullets) {
      if (b.on) continue;
      b
        ..on = true
        ..x = x
        ..y = y
        ..slope = slope
        ..aim = _x
        ..side = side
        ..volley = _volley;
      return true;
    }
    return false;
  }

  void _moveBullets(double dt, {required bool hits}) {
    final v = 980 * _u * dt;
    for (final b in _bullets) {
      if (!b.on) continue;
      final from = b.y;
      b.y -= v;
      if (b.slope != 0) b.x += v * b.slope;
      if (hits) {
        // a bubble is taken by any bolt, and its whole volley ends there: nothing behind the bubble is answered
        if (_bubOn && _bubGot < 0 && (b.x - _bubX).abs() <= _bubR + 3 && b.y <= _bubY + _bubR && from >= _bubY - _bubR) {
          _take();
          // its volley, and every bolt already on its way up to the bubble; the trigger rests for a moment, so a
          // held button does not send the next volley through to the capsule above
          for (final o in _bullets) {
            if (o.on && (o.volley == b.volley || ((o.x - _bubX).abs() <= _bubR + 3 && o.y >= _bubY - _bubR))) o.on = false;
          }
          _cool = math.max(_cool, 0.4);
          _queued = false;
          continue;
        }
        ShooterTarget? hit;
        var low = -1e9;
        for (final t in _targets) {
          if (t.state != ShooterTargetState.live && t.state != ShooterTargetState.dud) continue;
          if (t.alpha < 0.5 || (b.x - t.x).abs() > t.w / 2 + 3) continue;
          final bot = t.y + t.h / 2;
          if (b.y <= bot && from >= t.y - t.h / 2 && bot > low) {
            low = bot;
            hit = t;
          }
        }
        if (hit != null) {
          b.on = false;
          // only the volley's centre line answers: a wing or a side bolt over a neighbour is a spark
          if (b.side || (b.aim - hit.x).abs() > hit.w / 2 + 3) {
            _sparks(b.x, hit.y + hit.h / 2, _rStar, 4);
            continue;
          }
          _onHit(hit);
          if (_phase != ShooterPhase.play) hits = false;
          continue;
        }
        if (_wave!.boss && !_bossGone && (b.x - _bossX).abs() < _bossW * 0.46 && b.y <= _bossY + _bossH * 0.4 && from >= _bossY - _bossH / 2) {
          // the armour: a spark, nothing else
          b.on = false;
          _sparks(b.x, _bossY + _bossH * 0.4, _rStar, 5);
          continue;
        }
      }
      if (b.y < _top - 30 || b.x < _left - 24 || b.x > _right + 24) b.on = false;
    }
  }

  // ---- the waves ----

  void _startWave(int k) {
    _waveIndex = k;
    final wv = _wave = waves[k];
    session.show(wv.item);
    _phase = ShooterPhase.intro;
    _phaseT = 0;
    _prog = 0;
    _bossT = 0;
    _conv = 0;
    _bossFade = 1;
    _bossLift = 0;
    _bossGone = false;
    _multiSent = false;
    _multiClean = true;
    _bubOn = false;
    _chain = 0;
    _picks.clear();
    for (final t in _targets) {
      t._pic?.dispose();
      t._pic = null;
    }
    _targets = [for (var i = 0; i < wv.options.length; i++) ShooterTarget(wv.options[i], i)..phase = _rng.nextDouble() * 6.28];
    _banner?.dispose();
    _banner = _text(wv.boss ? labels.boss : labels.wave(k + 1), (wv.boss ? 40 : 30) * _u, wv.boss ? look.gold : look.text, w: FontWeight.w900);
    _sizeTargets();
    _pushHud();
    onCue?.call(wv.boss ? ShooterCue.bossWave : ShooterCue.wave);
  }

  void _beginPlay() {
    _phase = ShooterPhase.play;
    _phaseT = 0;
    for (final t in _targets) {
      t.state = ShooterTargetState.live;
      t.t = 0;
    }
    _sizeTargets();
    final power = powerUps
        ? shooterPowerFor(_waveIndex, boss: _wave!.boss, lives: _lives, maxLives: maxLives, shield: _guard)
        : null;
    if (power != null) _launch(power);
  }

  // ---- the power-ups ----

  double get _bubTime => reduced ? 8.0 : 5.6;

  void _launch(ShooterPower kind) {
    _bubKind = kind;
    _bubOn = true;
    _bubGot = -1;
    _bubT = 0;
    _bubDir = _waveIndex.isEven ? -1 : 1;
    _placeBubble();
    onCue?.call(ShooterCue.power);
  }

  void _placeBubble() {
    final k = _bubT / _bubTime, a = _left - _bubR, z = _right + _bubR;
    _bubX = _bubDir > 0 ? a + (z - a) * k : z - (z - a) * k;
    _bubY = _top + (_escapeY - _top) * 0.74 + (reduced ? 0 : math.sin(_bubT * 2.2) * 8 * _u);
  }

  void _stepBubble(double dt) {
    if (!_bubOn) return;
    if (_bubGot >= 0) {
      if ((_bubGot += dt) >= 0.3) _bubOn = false;
      return;
    }
    _bubT += dt;
    if (_bubT >= _bubTime) {
      _bubOn = false;
      return;
    }
    _placeBubble();
  }

  /// A bolt touched the bubble.
  void _take() {
    _bubGot = 0;
    final shield = _bubKind == ShooterPower.shield;
    _burst(_bubX, _bubY, shield ? _rA : _rB, _rStar, n: 14, shards: 0, ring: 44, speed: 320);
    if (shield) {
      _guard = true;
      _say(labels.shield, look.tints[0]);
      onCue?.call(ShooterCue.shield);
    } else {
      _slowT = kShooterSlowSeconds;
      _slowShown = kShooterSlowSeconds.ceil();
      _say(labels.slow, look.tints[1]);
      onCue?.call(ShooterCue.slow);
    }
    _pushHud();
  }

  void _stepSlow(double dt) {
    if (_slowT <= 0) return;
    _slowT = math.max(0, _slowT - dt);
    final s = _slowT.ceil();
    if (s != _slowShown) {
      _slowShown = s;
      _pushHud();
    }
  }

  /// One more right answer in a row: the run that earns the next gun.
  void _ran() {
    _run++;
    if (_run > _bestRun) _bestRun = _run;
    final g = shooterGunFor(startGun, _bestRun);
    if (g > _gun) {
      _gun = g;
      if (_w > 0) _dressRocket();
      _gunT = 0;
      _burst(_x, _rocketY, _rGold, _rStar, n: 22, shards: 0, ring: 84, speed: 420);
      _say(labels.gun(g), look.gold);
      onCue?.call(ShooterCue.gunUp);
    }
    _pushHud();
  }

  /// A word over the field for a moment (a new gun, a bubble taken, a shield spent).
  void _say(String s, Color c) {
    _notice?.dispose();
    _notice = _text(s, 22 * _u, c, w: FontWeight.w900, maxWidth: math.max(60, _right - _left - 48), maxLines: 1);
    _noticeT = 0;
  }

  void _stepFalling(double dt) {
    _stepSlow(dt);
    _stepBubble(dt);
    _prog += dt * _slowK / _fallTime;
    _placeFalling();
    for (final t in _targets) {
      if (t.state != ShooterTargetState.live) continue;
      t.t += dt;
      if (t.correct && t.y >= _escapeY) {
        _escape(t);
        return;
      }
      if (t.y - t.h / 2 > _h) t.state = ShooterTargetState.gone;
    }
    // no live target can clear the wave any more (no right one on the sky): it ends, no life lost, never a hang
    if (_phase == ShooterPhase.play && !_rightLeft()) {
      for (final t in _targets) {
        if (t.state != ShooterTargetState.live) continue;
        t.state = ShooterTargetState.fade;
        t.t = 0;
      }
      _resolve(0.6);
    }
  }

  /// True while a right target can still be hit (a plain loop: called every frame).
  bool _rightLeft() {
    for (final t in _targets) {
      if (t.correct && t.state == ShooterTargetState.live) return true;
    }
    return false;
  }

  void _stepBoss(double dt) {
    _stepSlow(dt);
    _bossT += dt;
    _prog += dt * _slowK / _bossTime;
    if (_scroll) _conv += dt * _slowK * _pitch / (reduced ? 3.6 : 2.4);
    _placeBoss();
    for (final t in _targets) {
      t.t += dt;
    }
    if (_prog >= 1) _bossLanded();
  }

  void _stepOutro(double dt) {
    final wv = _wave;
    _stepBubble(dt);
    for (final t in _targets) {
      t.t += dt;
      switch (t.state) {
        case ShooterTargetState.hit:
          if (t.t >= 0.2) t.state = ShooterTargetState.gone;
        case ShooterTargetState.fade:
          if (t.t >= 0.32) t.state = ShooterTargetState.gone;
        case ShooterTargetState.dud:
          if (!(wv?.boss ?? false) && t.t >= 0.5) t.state = ShooterTargetState.gone;
        default:
          break;
      }
    }
    if (wv != null && wv.boss) {
      _bossT += dt;
      if (_bossGone) {
        // beaten: it breaks up where it is; fled: it pulls away
        if (_chain > 0) {
          _chainT -= dt;
          if (_chainT <= 0) {
            _chain--;
            _chainT = 0.13;
            _burst(_bossX + (_rng.nextDouble() - 0.5) * _bossW * 0.8, _bossY + (_rng.nextDouble() - 0.5) * _bossH * 0.7, _rGold, _rB, n: 16, ring: 46);
          }
        }
        _bossFade = math.max(0, _bossFade - dt * (_chain > 0 ? 0.6 : 2.6));
      } else {
        _bossLift += dt * 420 * _u * (reduced ? 0.4 : 1);
        if (_phaseT > _outroLen - 0.35) _bossFade = math.max(0, _bossFade - dt * 3);
      }
      _placeBoss();
    }
  }

  void _resolve(double outro) {
    if (_phase == ShooterPhase.lost) return;
    _phase = ShooterPhase.outro;
    _phaseT = 0;
    _outroLen = reduced ? outro * 0.8 : outro;
  }

  /// The learner hid this question: the sky clears and the next wave comes, with no answer and no lost heart.
  void leave() {
    if (_wave == null || (_phase != ShooterPhase.intro && _phase != ShooterPhase.play)) return;
    _multiSent = true;
    _picks.clear();
    for (final t in _targets) {
      if (t.state == ShooterTargetState.gone || t.state == ShooterTargetState.hit) continue;
      t.state = ShooterTargetState.fade;
      t.t = 0;
    }
    _resolve(0.45);
  }

  void _advance() {
    final next = _waveIndex + 1;
    if (plan != null) session.replan(waves, next, (w) => w.item, plan!);
    if (next < waves.length) {
      _startWave(next);
      return;
    }
    _phase = ShooterPhase.won;
    _endT = 1.7;
    for (final t in _targets) {
      t.state = ShooterTargetState.gone;
    }
    onCue?.call(ShooterCue.won);
    _pushHud(outcome: ShooterOutcome.won);
  }

  void _settleOthers(ShooterTarget hit, {required bool reveal}) {
    for (final t in _targets) {
      if (identical(t, hit) || t.state != ShooterTargetState.live) continue;
      t.state = reveal && t.correct ? ShooterTargetState.reveal : ShooterTargetState.fade;
      t.t = 0;
      // a bigger gun: the blast of the right one breaks the others up
      if (!reveal && _gun >= 2) _sparks(t.x, t.y, t.col.isEven ? _rA : _rB, 4 + 3 * _gun);
    }
  }

  void _onHit(ShooterTarget t) {
    final wv = _wave!;
    if (t.state == ShooterTargetState.dud) {
      _sparks(t.x, t.y + t.h / 2, _rStar, 4);
      return;
    }
    if (wv.multi) {
      _pick(t);
      return;
    }
    if (session.answer(wv.item, t.value) == null) return;
    if (t.correct) {
      _score(t, wv.boss ? kShooterBossPoints : kShooterHitPoints);
      _ran();
      if (wv.boss) {
        _bossDown();
      } else {
        _settleOthers(t, reveal: false);
        onCue?.call(ShooterCue.hit);
        _resolve(0.95);
      }
    } else {
      _dud(t);
      _settleOthers(t, reveal: true);
      _loseLife(ShooterCue.miss);
      _resolve(1.35);
    }
  }

  /// A weak point of a select_all boss.
  void _pick(ShooterTarget t) {
    _picks.add(t.value);
    if (t.correct) {
      _score(t, kShooterBossPoints);
      _bossFlash = 0.25;
      if (_rightLeft()) {
        onCue?.call(ShooterCue.bossHit);
      } else {
        // every weak point and no wrong one: the whole answer is right, one more in the run
        if (_multiClean) _ran();
        _bossDown();
      }
    } else {
      _multiClean = false;
      _dud(t);
      _loseLife(ShooterCue.miss);
    }
  }

  void _sendMulti() {
    final wv = _wave;
    if (wv == null || !wv.multi || _multiSent) return;
    _multiSent = true;
    session.answer(wv.item, wv.multiAnswer(_picks));
  }

  void _score(ShooterTarget t, int base) {
    _combo++;
    if (_combo > _bestCombo) _bestCombo = _combo;
    final gain = base * shooterMultiplier(_combo);
    _points += gain;
    _hits++;
    t.state = ShooterTargetState.hit;
    t.t = 0;
    _boost = 1;
    _burst(t.x, t.y, _rGold, t.col.isEven ? _rA : _rB, n: 30 + 4 * _gun, shards: 6 + 2 * _gun, ring: 56.0 + 8 * _gun);
    _shake(0.16, 3.0 + _gun);
    _pop('+$gain', t.x, t.y, look.gold);
    if (_combo >= 2) _showCombo();
    _pushHud();
  }

  void _dud(ShooterTarget t) {
    t.state = ShooterTargetState.dud;
    t.t = 0;
    _burst(t.x, t.y, _rDanger, _rStar, n: 12, shards: 3, ring: 40);
  }

  void _bossDown() {
    _sendMulti();
    _points += kShooterBossBonus;
    _bossGone = true;
    _chain = reduced ? 1 : 5;
    _chainT = 0;
    for (final t in _targets) {
      if (t.state == ShooterTargetState.live || t.state == ShooterTargetState.dud) {
        t.state = ShooterTargetState.fade;
        t.t = 0;
      }
    }
    _shake(0.5, 7);
    _pop('+$kShooterBossBonus', _bossX, _bossY, look.gold);
    onCue?.call(ShooterCue.bossDown);
    _pushHud();
    _resolve(1.6);
  }

  /// The boss reached the rocket's line: what was picked so far is the answer.
  void _bossLanded() {
    _sendMulti();
    for (final t in _targets) {
      if (t.state != ShooterTargetState.live) continue;
      t.state = t.correct ? ShooterTargetState.reveal : ShooterTargetState.fade;
      t.t = 0;
    }
    _loseLife(ShooterCue.escape);
    _resolve(1.35);
  }

  void _escape(ShooterTarget t) {
    t.state = ShooterTargetState.reveal;
    t.t = 0;
    _settleOthers(t, reveal: false);
    _loseLife(ShooterCue.escape);
    _resolve(1.35);
  }

  void _loseLife(ShooterCue cue) {
    if (_lives <= 0) return;
    _run = 0;
    if (_guard) {
      // the shield takes it: no heart lost, the run and the combo still end
      _guard = false;
      _guardT = 0;
      _combo = 0;
      _comboT = 0;
      _burst(_x, _rocketY, _rA, _rStar, n: 18, shards: 0, ring: 70, speed: 360);
      _say(labels.saved, look.tints[0]);
      onCue?.call(ShooterCue.saved);
      _pushHud();
      return;
    }
    _lives--;
    session.loseLife();
    _combo = 0;
    _comboT = 0;
    _blinkT = 1;
    _shieldT = 0.5;
    _shake(0.32, 8);
    onCue?.call(cue);
    if (_lives > 0) {
      _pushHud();
      return;
    }
    // the last life: a select_all boss still owes its answer
    _sendMulti();
    _phase = ShooterPhase.lost;
    _endT = 1.25;
    _rocketGone = true;
    _burst(_x, _rocketY, _rFlame, _rDanger, n: 34, shards: 10, ring: 90, speed: 640);
    onCue?.call(ShooterCue.lost);
    _pushHud(outcome: ShooterOutcome.lost);
  }

  void _pushHud({ShooterOutcome? outcome}) {
    hud.value = ShooterHud(
      lives: _lives,
      maxLives: maxLives,
      points: _points,
      combo: _combo,
      bestCombo: _bestCombo,
      wave: _waveIndex + 1,
      waves: waves.length,
      boss: _wave?.boss ?? false,
      hits: _hits,
      shots: _shots,
      prompt: _wave?.prompt ?? '',
      outcome: outcome ?? hud.value.outcome,
      gun: _gun,
      run: _run,
      nextRun: shooterNextGunRun(_gun),
      shield: _guard,
      slowS: _slowT.ceil(),
    );
  }

  // ---- effects ----

  _Particle? _spawn() {
    if (reduced) return null;
    final p = _parts[_cursor];
    _cursor = (_cursor + 1) % _maxParticles;
    p
      ..on = true
      ..age = 0
      ..rot = 0
      ..spin = 0;
    return p;
  }

  void _sparks(double x, double y, int ramp, int n) {
    for (var i = 0; i < n; i++) {
      final p = _spawn();
      if (p == null) return;
      final a = _rng.nextDouble() * math.pi * 2, v = (60 + _rng.nextDouble() * 120) * _u;
      p
        ..kind = 0
        ..x = x
        ..y = y
        ..vx = math.cos(a) * v
        ..vy = math.sin(a) * v
        ..life = 0.2 + _rng.nextDouble() * 0.2
        ..size = (1.2 + _rng.nextDouble() * 1.6) * _u
        ..drag = 2
        ..ramp = ramp;
    }
  }

  void _burst(double x, double y, int rampA, int rampB, {int n = 22, int shards = 6, double ring = 60, double speed = 560}) {
    if (reduced) {
      // Reduce motion: one disc that fades where it is
      for (final f in _fades) {
        if (f.on) continue;
        f
          ..on = true
          ..age = 0
          ..x = x
          ..y = y
          ..r = ring * 0.55 * _u
          ..ramp = rampA;
        break;
      }
      return;
    }
    for (var i = 0; i < n + shards; i++) {
      final p = _spawn()!;
      final shard = i >= n;
      final a = _rng.nextDouble() * math.pi * 2, v = speed * (shard ? 0.6 : 1) * (0.25 + _rng.nextDouble() * 0.85) * _u;
      p
        ..kind = shard ? 1 : 0
        ..x = x
        ..y = y
        ..vx = math.cos(a) * v
        ..vy = math.sin(a) * v
        ..life = (shard ? 0.7 : 0.5) + _rng.nextDouble() * 0.4
        ..size = (shard ? 4 + _rng.nextDouble() * 6 : 1.5 + _rng.nextDouble() * 2.5) * _u
        ..spin = shard ? (_rng.nextDouble() - 0.5) * 18 : 0
        ..drag = shard ? 3.2 : 4.2
        ..ramp = i.isEven ? rampA : rampB;
    }
    // two rings and a flash
    for (var i = 0; i < 2; i++) {
      _spawn()!
        ..kind = 2
        ..x = x
        ..y = y
        ..vx = 0
        ..vy = 0
        ..life = i == 0 ? 0.5 : 0.34
        ..size = ring * (i == 0 ? 1.0 : 0.6) * _u
        ..drag = 0
        ..ramp = i == 0 ? rampA : _rStar;
    }
    _spawn()!
      ..kind = 3
      ..x = x
      ..y = y
      ..vx = 0
      ..vy = 0
      ..life = 0.22
      ..size = ring * 0.8 * _u
      ..drag = 0
      ..ramp = _rStar;
  }

  void _shake(double seconds, double amp) {
    if (reduced || quiet) return;
    _shakeT = seconds;
    _shakeAmp = amp * _u;
  }

  void _pop(String s, double x, double y, Color c) {
    for (final p in _pops) {
      if (p.on) continue;
      p
        ..on = true
        ..age = 0
        ..x = x
        ..y = y - 6 * _u
        ..tp = _text(s, 20 * _u, c, w: FontWeight.w900);
      return;
    }
  }

  void _showCombo() {
    _comboShown = _combo;
    _comboT = 0;
    _comboTp?.dispose();
    _comboTp = _text('×${shooterMultiplier(_combo)}', 40 * _u, look.gold, w: FontWeight.w900);
    _comboLabel ??= _text(labels.combo, 12.5 * _u, look.text.withValues(alpha: 0.86), w: FontWeight.w700);
  }

  // ───────────────────────────────────────────────────────────────────────────
  //  Painting
  // ───────────────────────────────────────────────────────────────────────────

  Color _fadeOf(int ramp, double k) => _ramps[ramp][(k.clamp(0.0, 1.0) * (kShooterRamp - 1)).round()];

  /// A soft light of [radius] at ([x], [y]): white in the middle, nothing at the rim.
  void _light(Canvas canvas, double x, double y, double radius, double alpha) {
    if (radius <= 0 || alpha <= 0.02) return;
    _glow.color = _fadeOf(_rStar, alpha);
    canvas.save();
    canvas.translate(x, y);
    canvas.scale(radius);
    canvas.drawCircle(Offset.zero, 1, _glow);
    canvas.restore();
  }

  @override
  void paint(Canvas canvas) {
    final sky = _sky;
    if (sky == null) return;
    canvas.drawPicture(sky);
    for (var l = 0; l < 3; l++) {
      canvas.drawRawPoints(ui.PointMode.points, _stars[l], _starPaint[l]);
    }
    canvas.save();
    if (_shakeT > 0) {
      final k = _shakeAmp * math.min(1.0, _shakeT * 5);
      canvas.translate(math.sin(_time * 71) * k, math.cos(_time * 53) * k * 0.7);
    }
    // the line the right answer must not cross
    _stroke
      ..strokeWidth = 1
      ..color = _fadeOf(_shieldT > 0 ? _rDanger : _rA, _shieldT > 0 ? 0.7 : 0.2);
    canvas.drawLine(Offset(_left + 8, _escapeY), Offset(_right - 8, _escapeY), _stroke);
    if (_slowT > 0) {
      // slow time: a cool wash over the whole sky, lifting in its last second
      _p
        ..style = PaintingStyle.fill
        ..color = _fadeOf(_rB, 0.13 * math.min(1.0, _slowT));
      canvas.drawRect(Rect.fromLTRB(-24, -24, _w + 24, _h + 24), _p);
    }
    _paintCombo(canvas);
    final wv = _wave;
    if (wv != null && _phase != ShooterPhase.idle && _phase != ShooterPhase.stopped) {
      if (wv.boss) _paintBoss(canvas);
      if (_phase != ShooterPhase.intro) {
        for (final t in _targets) {
          _paintTarget(canvas, t, wv.boss);
        }
      }
    }
    _paintBubble(canvas);
    final len = (14.0 + 4 * _gun) * _u;
    for (final b in _bullets) {
      if (!b.on) continue;
      final a = Offset(b.x, b.y), z = Offset(b.x - b.slope * len, b.y + len);
      canvas.drawLine(a, z, _boltGlow);
      canvas.drawLine(a, z, _boltCore);
    }
    _paintRocket(canvas);
    _paintParticles(canvas);
    _paintWords(canvas);
    canvas.restore();
  }

  void _paintTarget(Canvas canvas, ShooterTarget t, bool pod) {
    final pic = t._pic;
    if (pic == null || t.state == ShooterTargetState.gone || t.alpha <= 0.02) return;
    var alpha = t.alpha * (pod ? _bossFade : 1), scale = 1.0;
    switch (t.state) {
      case ShooterTargetState.live:
        // a pod opens out of the ship
        if (pod && t.t < 0.3) scale = reduced ? 1 : Curves.easeOutBack.transform(t.t / 0.3);
        if ((!pod || reduced) && t.t < 0.3) alpha *= t.t / 0.3;
      case ShooterTargetState.hit:
        alpha *= 1 - t.t / 0.2;
        if (!reduced) scale = 1 + t.t * 1.6;
      case ShooterTargetState.fade:
        alpha *= 1 - t.t / 0.32;
      case ShooterTargetState.dud:
        if (!pod) alpha *= 1 - t.t / 0.5;
      case ShooterTargetState.reveal:
        if (_phaseT > _outroLen - 0.3) alpha *= ((_outroLen - _phaseT) / 0.3).clamp(0.0, 1.0);
      case ShooterTargetState.gone:
        return;
    }
    if (alpha <= 0.02) return;
    canvas.save();
    canvas.translate(t.x, t.y);
    final layered = alpha < 0.99;
    if (layered) {
      _layer.color = look.star.withValues(alpha: alpha);
      canvas.saveLayer(t._shape.outerRect.inflate(14), _layer);
    }
    if (scale != 1) canvas.scale(scale);
    if (!pod && !reduced && t.state == ShooterTargetState.live) canvas.rotate(math.sin(_time * 0.9 + t.phase) * 0.025);
    canvas.drawPicture(pic);
    if (t.state == ShooterTargetState.dud) {
      _p
        ..style = PaintingStyle.fill
        ..color = look.danger.withValues(alpha: pod ? 0.34 : 0.5);
      canvas.drawRRect(t._shape, _p);
      _stroke
        ..strokeWidth = 2.4 * _u
        ..color = look.danger;
      final s = math.min(t.h * 0.22, 9 * _u), cx = t.w / 2 - 14 * _u;
      canvas.drawLine(Offset(cx - s, -s), Offset(cx + s, s), _stroke);
      canvas.drawLine(Offset(cx + s, -s), Offset(cx - s, s), _stroke);
    } else if (t.state == ShooterTargetState.reveal) {
      // "this was the answer": a ring in the success colour
      final pulse = reduced ? 0.5 : 0.5 + 0.5 * math.sin(t.t * 9);
      _stroke
        ..strokeWidth = 3 * _u
        ..color = look.success;
      canvas.drawRRect(t._shape.inflate(3 + pulse * 4), _stroke);
    }
    if (layered) canvas.restore();
    canvas.restore();
  }

  void _paintBoss(Canvas canvas) {
    final pic = _bossPic;
    if (pic == null || _bossFade <= 0.02) return;
    canvas.save();
    canvas.translate(_bossX, _bossY + (reduced ? 0 : math.sin(_bossT * 2.1) * 2.5 * _u));
    final layered = _bossFade < 0.99;
    if (layered) {
      _layer.color = look.star.withValues(alpha: _bossFade);
      canvas.saveLayer(Rect.fromCenter(center: Offset.zero, width: _bossW + 40, height: _bossH + 40), _layer);
    }
    // the beams the weak points hang on
    if (_phase == ShooterPhase.play) {
      _stroke.strokeWidth = 1.4 * _u;
      for (final t in _targets) {
        if (t.state != ShooterTargetState.live && t.state != ShooterTargetState.dud) continue;
        _stroke.color = _fadeOf(_rB, 0.42 * t.alpha * (_phaseT / 0.3).clamp(0.0, 1.0));
        canvas.drawLine(Offset(0, _bossH * 0.46), Offset(t.x - _bossX, t.y - t.h / 2 - _bossY), _stroke);
      }
    }
    canvas.drawPicture(pic);
    // the core in the keel: it beats, and flashes when a weak point goes
    final beat = reduced ? 0.6 : 0.5 + 0.5 * math.sin(_bossT * 5);
    _p
      ..style = PaintingStyle.fill
      ..color = _fadeOf(_bossFlash > 0 ? _rStar : _rB, _bossFlash > 0 ? 1 : 0.45 + 0.4 * beat);
    canvas.drawCircle(Offset(0, _bossH * 0.36), _bossH * (0.07 + 0.02 * beat), _p);
    if (_bossFlash > 0) _light(canvas, 0, _bossH * 0.2, _bossH * 1.1, _bossFlash * 3);
    // the weak points still to go, as lights along the bow
    final wv = _wave!;
    final total = wv.rightCount;
    if (total > 1) {
      var left = 0;
      for (final t in _targets) {
        if (t.correct && t.state == ShooterTargetState.live) left++;
      }
      final gap = 9.0 * _u;
      for (var i = 0; i < total; i++) {
        _p.color = i < left ? look.gold : look.star.withValues(alpha: 0.22);
        canvas.drawCircle(Offset((i - (total - 1) / 2) * gap, -_bossH * 0.37), 2.6 * _u, _p);
      }
    }
    if (layered) canvas.restore();
    canvas.restore();
  }

  void _paintRocket(Canvas canvas) {
    final pic = _rocket;
    if (pic == null || _rocketGone) return;
    final y = _rocketY + _flyY + _recoil * 3 * _u;
    if (y < -_rocketH * 2) return;
    canvas.save();
    canvas.translate(_x, y);
    if (_tilt != 0) canvas.rotate(_tilt);
    // the flame: two tongues that flicker, and the glow of the engine
    final flick = reduced ? 1.0 : 1 + 0.16 * math.sin(_time * 37) + 0.09 * math.sin(_time * 59 + 1.3);
    final len = _rocketH * (0.52 + 0.34 * _boost) * flick;
    canvas.save();
    canvas.translate(0, _rocketH * 0.47);
    canvas.drawCircle(Offset.zero, _rocketW * 1.5, _engine);
    canvas.save();
    canvas.scale(_rocketW * 1.15, len);
    canvas.drawPath(_flame, _flameOut);
    canvas.restore();
    canvas.scale(_rocketW * 0.62, len * 0.62);
    canvas.drawPath(_flame, _flameIn);
    canvas.restore();
    // hit: the rocket blinks for a second
    final hidden = !reduced && _blinkT > 0 && ((_blinkT * 12).floor()).isOdd;
    if (!hidden) canvas.drawPicture(pic);
    // the light at the muzzles of the gun that just fired
    if (_muzzle > 0) {
      final r = _rocketW * (0.26 + 0.05 * _gun), a = _muzzle * 0.9;
      if (_gun != 2) _light(canvas, 0, -_rocketH * (_gun == 3 ? 0.6 : 0.52), r, a);
      if (_gun >= 2) {
        _light(canvas, -_gunOff, -_rocketH * 0.16, r * 0.86, a);
        _light(canvas, _gunOff, -_rocketH * 0.16, r * 0.86, a);
      }
    }
    // a new gun: a gold ring opens round the rocket (Reduce motion: it stands and fades)
    if (_gunT < 0.7) {
      final k = _gunT / 0.7;
      _stroke
        ..strokeWidth = (reduced ? 3 : 5 * (1 - k) + 1) * _u
        ..color = _fadeOf(_rGold, 1 - k);
      canvas.drawCircle(Offset.zero, _rocketH * (reduced ? 0.8 : 0.5 + 0.9 * Curves.easeOutCubic.transform(k)), _stroke);
    }
    // the shield: a ring that holds, and opens when it is spent
    if (_guard) {
      final r = _rocketH * 0.74 + (reduced ? 0 : math.sin(_time * 3.2) * 1.6 * _u);
      _p
        ..style = PaintingStyle.fill
        ..color = _fadeOf(_rA, 0.12);
      canvas.drawCircle(Offset.zero, r, _p);
      _stroke
        ..strokeWidth = 2.6 * _u
        ..color = _fadeOf(_rA, 0.9);
      canvas.drawCircle(Offset.zero, r, _stroke);
    } else if (_guardT < 0.45) {
      final k = _guardT / 0.45;
      _stroke
        ..strokeWidth = 2.6 * _u
        ..color = _fadeOf(_rA, 0.9 * (1 - k));
      canvas.drawCircle(Offset.zero, _rocketH * (0.74 + (reduced ? 0 : 0.5 * k)), _stroke);
    }
    if (_shieldT > 0) {
      _stroke
        ..strokeWidth = 3 * _u
        ..color = _fadeOf(_rDanger, _shieldT * 2);
      canvas.drawCircle(Offset.zero, _rocketH * (reduced ? 0.74 : 0.6 + (0.5 - _shieldT) * 0.5), _stroke);
    }
    canvas.restore();
  }

  void _paintBubble(Canvas canvas) {
    final pic = _bubPics[_bubKind.index];
    if (!_bubOn || pic == null) return;
    canvas.save();
    canvas.translate(_bubX, _bubY);
    if (_bubGot >= 0) {
      // taken: it opens and goes
      final k = (_bubGot / 0.3).clamp(0.0, 1.0);
      _layer.color = look.star.withValues(alpha: 1 - k);
      canvas.saveLayer(Rect.fromCircle(center: Offset.zero, radius: _bubR * 2.2), _layer);
      if (!reduced) canvas.scale(1 + 0.6 * k);
      canvas.drawPicture(pic);
      canvas.restore();
    } else {
      // it fades in at one edge and out at the other
      final edge = math.min(_bubT, _bubTime - _bubT) / 0.4;
      if (edge < 1) {
        _layer.color = look.star.withValues(alpha: edge.clamp(0.0, 1.0));
        canvas.saveLayer(Rect.fromCircle(center: Offset.zero, radius: _bubR * 1.5), _layer);
        canvas.drawPicture(pic);
        canvas.restore();
      } else {
        canvas.drawPicture(pic);
      }
    }
    canvas.restore();
  }

  void _paintParticles(Canvas canvas) {
    _p.style = PaintingStyle.fill;
    for (final f in _fades) {
      if (!f.on) continue;
      _p.color = _fadeOf(f.ramp, 0.55 * (1 - f.age / 0.5));
      canvas.drawCircle(Offset(f.x, f.y), f.r, _p);
      _light(canvas, f.x, f.y, f.r * 1.5, 0.8 * (1 - f.age / 0.5));
    }
    if (_alive == 0) return;
    for (final q in _parts) {
      if (!q.on) continue;
      final k = q.age / q.life;
      switch (q.kind) {
        case 1:
          _p.color = _fadeOf(q.ramp, 1 - k * k);
          canvas.save();
          canvas.translate(q.x, q.y);
          canvas.rotate(q.rot);
          canvas.drawRect(Rect.fromLTWH(-q.size / 2, -q.size / 4, q.size, q.size / 2), _p);
          canvas.restore();
        case 2:
          _stroke
            ..strokeWidth = (1 - k) * 3.2 * _u + 0.5
            ..color = _fadeOf(q.ramp, 0.85 * (1 - k));
          canvas.drawCircle(Offset(q.x, q.y), q.size * Curves.easeOutCubic.transform(k), _stroke);
        case 3:
          // the flash; light adds up where a flash, a spark and the exhaust overlap
          _light(canvas, q.x, q.y, q.size * (0.7 + 0.5 * Curves.easeOutCubic.transform(k)), (1 - k) * (1 - k));
        case 4:
          _p
            ..blendMode = BlendMode.plus
            ..color = _fadeOf(q.ramp, 0.6 * (1 - k));
          canvas.drawCircle(Offset(q.x, q.y), q.size * (1 - k * 0.5), _p);
          _p.blendMode = BlendMode.srcOver;
        default:
          _p
            ..blendMode = BlendMode.plus
            ..color = _fadeOf(q.ramp, 1 - k * k);
          canvas.drawCircle(Offset(q.x, q.y), q.size * (1 - k * 0.7), _p);
          _p.blendMode = BlendMode.srcOver;
      }
    }
  }

  /// The combo: a big mark behind the answers, at the end side.
  void _paintCombo(Canvas canvas) {
    final ct = _comboTp, cl = _comboLabel;
    if (ct != null && cl != null && _comboShown >= 2 && (_combo >= 2 || _comboT < 0.4)) {
      final a = _combo >= 2 ? 1.0 : 1 - _comboT / 0.4;
      final s = reduced ? 1.0 : 1 + 0.45 * math.max(0, 1 - _comboT / 0.22);
      final wide = math.max(ct.width, cl.width);
      final cx = _rtl ? _left + 14 * _u + wide / 2 : _right - 14 * _u - wide / 2;
      canvas.save();
      canvas.translate(cx, _top + (_escapeY - _top) * 0.62);
      if (a < 0.99) {
        _layer.color = look.star.withValues(alpha: a.clamp(0.0, 1.0));
        canvas.saveLayer(Rect.fromCenter(center: Offset(0, cl.height / 2), width: wide * 1.7 + 8, height: (ct.height + cl.height) * 1.7), _layer);
      }
      canvas.save();
      if (s != 1) canvas.scale(s);
      ct.paint(canvas, Offset(-ct.width / 2, -ct.height / 2));
      canvas.restore();
      cl.paint(canvas, Offset(-cl.width / 2, ct.height / 2 - 2));
      if (a < 0.99) canvas.restore();
      canvas.restore();
    }
  }

  void _paintWords(Canvas canvas) {
    for (final p in _pops) {
      final tp = p.tp;
      if (!p.on || tp == null) continue;
      final a = p.age < 0.55 ? 1.0 : 1 - (p.age - 0.55) / 0.35;
      final s = reduced ? 1.0 : 1 + 0.5 * math.max(0, 1 - p.age / 0.16);
      canvas.save();
      canvas.translate(p.x.clamp(_left + tp.width / 2 + 4, math.max(_left + tp.width / 2 + 4, _right - tp.width / 2 - 4)), p.y);
      if (a < 0.99) {
        _layer.color = look.star.withValues(alpha: a.clamp(0.0, 1.0));
        canvas.saveLayer(Rect.fromCenter(center: Offset.zero, width: tp.width * 1.6 + 8, height: tp.height * 1.6 + 8), _layer);
      }
      if (s != 1) canvas.scale(s);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      if (a < 0.99) canvas.restore();
      canvas.restore();
    }
    // a new gun, a bubble taken, a shield spent: one line on a dark plate, low over the field
    final n = _notice;
    if (n != null && _noticeT < 1.4) {
      final a = (_noticeT < 0.12 ? _noticeT / 0.12 : (_noticeT > 1.05 ? (1.4 - _noticeT) / 0.35 : 1.0)).clamp(0.0, 1.0);
      final plate = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: n.width + 28 * _u, height: n.height + 10 * _u), Radius.circular(n.height));
      canvas.save();
      canvas.translate((_left + _right) / 2, _top + (_escapeY - _top) * 0.86);
      _layer.color = look.star.withValues(alpha: a);
      canvas.saveLayer(plate.outerRect.inflate(4), _layer);
      if (!reduced) canvas.scale(0.92 + 0.08 * Curves.easeOutBack.transform((_noticeT / 0.2).clamp(0.0, 1.0)));
      _p
        ..style = PaintingStyle.fill
        ..color = look.deep.withValues(alpha: 0.82);
      canvas.drawRRect(plate, _p);
      n.paint(canvas, Offset(-n.width / 2, -n.height / 2));
      canvas.restore();
      canvas.restore();
    }
    // the wave's title
    final b = _banner;
    if (b != null && _phase == ShooterPhase.intro) {
      final len = _introLen, k = _phaseT / len;
      final a = (k < 0.2 ? k / 0.2 : (k > 0.75 ? (1 - k) / 0.25 : 1.0)).clamp(0.0, 1.0);
      final cy = _top + (_escapeY - _top) * 0.52;
      final cx = (_left + _right) / 2;
      canvas.save();
      canvas.translate(cx, cy);
      _layer.color = look.star.withValues(alpha: a);
      final half = math.min((_right - _left) / 2 - 12, b.width / 2 + 74 * _u);
      canvas.saveLayer(Rect.fromCenter(center: Offset.zero, width: half * 2 + 8, height: b.height * 1.8), _layer);
      if (!reduced) canvas.scale(0.9 + 0.1 * Curves.easeOutBack.transform((k / 0.3).clamp(0.0, 1.0)));
      b.paint(canvas, Offset(-b.width / 2, -b.height / 2));
      _stroke
        ..strokeWidth = 2 * _u
        ..color = (_wave?.boss ?? false) ? look.gold : look.text.withValues(alpha: 0.7);
      if (half > b.width / 2 + 18) {
        canvas.drawLine(Offset(-half, 0), Offset(-b.width / 2 - 12, 0), _stroke);
        canvas.drawLine(Offset(b.width / 2 + 12, 0), Offset(half, 0), _stroke);
      }
      canvas.restore();
      canvas.restore();
    }
  }

  @override
  void onRemove() {
    _sky?.dispose();
    _sky = null;
    _rocket?.dispose();
    _rocket = null;
    _bossPic?.dispose();
    _bossPic = null;
    for (var i = 0; i < _bubPics.length; i++) {
      _bubPics[i]?.dispose();
      _bubPics[i] = null;
    }
    _notice?.dispose();
    _notice = null;
    for (final t in _targets) {
      t._pic?.dispose();
      t._pic = null;
    }
    for (final p in _pops) {
      p.tp?.dispose();
      p.tp = null;
      p.on = false;
    }
    _banner?.dispose();
    _banner = null;
    _comboTp?.dispose();
    _comboTp = null;
    _comboLabel?.dispose();
    _comboLabel = null;
    super.onRemove();
  }
}
