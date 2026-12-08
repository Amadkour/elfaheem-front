// Hubs U1: the frame budget of the Flame games (HUBS_PLAN §4 "Performance budget"). A regression guard, NOT the
// device proof: the profile traces from a phone and from the web are the proof (docs/hubs/proof/<template>/).
//
// For each game: the real view is pumped once at a phone's size, the game is taken to its worst wave (the latest
// wave the harness can reach at the level's top speed, the richest question, the input held), and then
// [kBudgetTicks] frames of 1/60 s are stepped by hand, `game.update(dt)` timed with a Stopwatch. It fails when
//   - more than [kBudgetLive] things are alive at once (Flame components + what the game itself calls live:
//     targets, bolts, the boss, the bubble ...; a pooled particle is a point in a fixed list, it has its own cap),
//   - the particles pass their pool's cap,
//   - the mean `update()` passes [kBudgetMeanUs] (the test VM is unoptimised JIT on a busy computer, so this is far
//     above a phone's real cost: it catches a layout, a picture recorded or a list built every frame, not 10 %).
// A frame is also drawn into a recorder every tenth tick, so a crash in `render` fails here too.
//
// To add a game: one more [_probe] in `main`. A game without a way to start at a late wave is driven from its
// first one by a small bot; say so in its `note`.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/games/core/flame_host.dart';
import 'package:flutter_education_app/features/games/core/game_input.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/templates/catch_basket/catch_basket_game.dart';
import 'package:flutter_education_app/features/games/templates/catch_basket/catch_basket_view.dart';
import 'package:flutter_education_app/features/games/templates/jump_runner/jump_runner_view.dart';
import 'package:flutter_education_app/features/games/templates/rocket_shooter/rocket_shooter_game.dart';
import 'package:flutter_education_app/features/games/templates/rocket_shooter/rocket_shooter_view.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

/// The frames that are measured, the cap of live things and the mean `update()` in microseconds.
const int kBudgetTicks = 600;
const int kBudgetLive = 60;
const int kBudgetMeanUs = 1500;

/// The most frames a bot may take to reach the worst wave.
const int kBudgetWarmTicks = 40000;

const double _dt = 1 / 60;

class FrameBudget {
  FrameBudget(this.name);
  final String name;
  int ticks = 0, totalUs = 0, worstUs = 0, live = 0, components = 0, particles = 0, warm = 0;
  String at = '';

  double get meanUs => ticks == 0 ? 0 : totalUs / ticks;

  @override
  String toString() =>
      '$name: mean ${meanUs.toStringAsFixed(1)} us, worst $worstUs us over $ticks ticks; live $live, components $components, particles $particles; $at (after $warm ticks)';
}

/// Steps [game] by hand: [drive] runs before every frame (the bot: steer, shoot), [worst] says the worst wave is on
/// (the warm-up ends there, or at [kBudgetWarmTicks]), then [kBudgetTicks] frames are timed.
FrameBudget measure(
  String name,
  FlameGame game, {
  required void Function() drive,
  required bool Function() worst,
  required int Function() live,
  required int Function() particles,
  required String Function() at,
  bool Function()? over,
}) {
  final b = FrameBudget(name);
  while (b.warm < kBudgetWarmTicks && !worst() && !(over?.call() ?? false)) {
    drive();
    game.update(_dt);
    b.warm++;
  }
  b.at = at();
  final sw = Stopwatch();
  for (var i = 0; i < kBudgetTicks; i++) {
    drive();
    sw
      ..reset()
      ..start();
    game.update(_dt);
    sw.stop();
    final us = sw.elapsedMicroseconds;
    b.totalUs += us;
    if (us > b.worstUs) b.worstUs = us;
    b.ticks++;
    final n = live() + game.children.length;
    if (n > b.live) b.live = n;
    if (game.children.length > b.components) b.components = game.children.length;
    final p = particles();
    if (p > b.particles) b.particles = p;
    if (i % 10 == 0) {
      final rec = ui.PictureRecorder();
      game.render(Canvas(rec));
      rec.endRecording().dispose();
    }
  }
  return b;
}

void expectInBudget(FrameBudget b, {required int particleCap}) {
  // ignore: avoid_print
  print('frame budget · $b');
  expect(b.ticks, kBudgetTicks);
  expect(b.live, lessThanOrEqualTo(kBudgetLive), reason: '${b.name}: live things');
  expect(b.particles, lessThanOrEqualTo(particleCap), reason: '${b.name}: particles over the pool');
  expect(b.meanUs, lessThan(kBudgetMeanUs), reason: '${b.name}: mean update() ${b.meanUs.toStringAsFixed(1)} us');
}

GameItem _mcq(int n, {int options = 6}) => GameItem(
      n: n,
      type: ItemType.mcq,
      prompt: const GameText('ما إعراب كلمة «الطالبُ» في جملة: كتبَ الطالبُ الدرسَ؟', 'What is the role of “the student” in this sentence?'),
      body: {
        'options': [
          for (var i = 0; i < options; i++)
            {'text': const ['فاعل مرفوع بالضمة', 'مفعول به منصوب', 'مبتدأ مرفوع', 'مضاف إليه مجرور', 'خبر مرفوع', 'حال منصوبة'][i]}
        ],
        'answer': n % options,
        'show': [for (var i = 0; i < options; i++) i],
      },
    );

GameItem _multi(int n) => GameItem(
      n: n,
      type: ItemType.selectAll,
      prompt: const GameText('أي الكلمات الآتية مرفوعة؟', 'Which of these words are nominative?'),
      body: {
        'options': [for (final o in const ['الطالبُ', 'الدرسَ', 'المعلمُ', 'الكتابِ', 'العلمُ', 'البيتَ', 'القلمُ', 'المدرسةِ']) {'text': o}],
        'answers': [0, 2, 4, 6],
        'show': [0, 1, 2, 3, 4, 5, 6, 7],
      },
    );

GameItem _sort(int n) => GameItem(
      n: n,
      type: ItemType.classify,
      prompt: const GameText('صنّف الكلمات', 'Sort the words'),
      body: {
        'buckets': [
          {'key': 'verb', 'label': {'ar': 'فعل', 'en': 'verb'}},
          {'key': 'noun', 'label': {'ar': 'اسم', 'en': 'noun'}},
          {'key': 'particle', 'label': {'ar': 'حرف', 'en': 'particle'}},
        ],
        'tokens': [
          for (final (w, k) in const [('كتبَ', 'verb'), ('الطالبُ', 'noun'), ('في', 'particle'), ('الدرسَ', 'noun'), ('قرأَ', 'verb'), ('على', 'particle'), ('البيتُ', 'noun'), ('ذهبَ', 'verb')])
            {'text': w, 'bucket': k},
        ],
      },
    );

Future<void> _open(WidgetTester tester, Widget view, GameSession s) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 800);
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(layoutHost(view, scale: 1));
  s.start();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 2));
}

void main() {
  setUpAll(() {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  });
  setUp(() => AppConfig.lang = 'ar');

  testWidgets('rocket_shooter: the last boss at the top pace, the triple gun held down', (tester) async {
    // 15 questions of six options, then a select_all boss of eight weak points: the pace is at its cap (wave 13+)
    final items = [for (var i = 0; i < 15; i++) _mcq(i), _multi(15)];
    final s = GameSession(items: items, settings: const GameSettings(speed: 5, lives: 9, penalty: 'lives', bossEvery: 0));
    await _open(tester, RocketShooterView(session: s, silent: true, touch: false, gun: 3), s);
    final v = tester.state<RocketShooterViewState>(find.byType(RocketShooterView));
    final g = v.game;
    expect(g, isA<GuardedFlame>());
    expect(g.gun, 3);
    g.debugStartWave(g.waves.length - 1);
    expect(g.wave!.boss && g.wave!.multi, isTrue);
    v.input.press(GameAction.fire);
    var k = 0;
    final b = measure(
      'rocket_shooter',
      g,
      // sweep under the weak points with the fire held: every bolt of the spread, sparks on the armour, bursts
      drive: () {
        k++;
        final t = g.targets.isEmpty ? null : g.targets[(k ~/ 20) % g.targets.length];
        if (t != null && g.phase == ShooterPhase.play) g.moveTo(t.x);
      },
      worst: () => g.phase == ShooterPhase.play,
      live: () => g.liveEntities,
      particles: () => g.particleCount,
      at: () => 'wave ${g.waveIndex + 1}/${g.waves.length}, ${g.targets.length} targets, gun ${g.gun}',
    );
    v.input.release(GameAction.fire);
    expect(g.crashed, isFalse);
    expect(g.waveIndex, g.waves.length - 1, reason: 'measured on the last wave');
    expectInBudget(b, particleCap: 240);
    await _close(tester);
  });

  testWidgets('rocket_shooter: a falling wave of six with a bubble, slow time and a shield (the power-ups)', (tester) async {
    final items = [for (var i = 0; i < 14; i++) _mcq(i)];
    final s = GameSession(items: items, settings: const GameSettings(speed: 5, lives: 9, penalty: 'lives', bossEvery: 0));
    await _open(tester, RocketShooterView(session: s, silent: true, touch: false, gun: 2), s);
    final v = tester.state<RocketShooterViewState>(find.byType(RocketShooterView));
    final g = v.game;
    // wave 14 (index 13): the top pace, and a wave that brings a bubble (13 % 3 == 1)
    g.debugStartWave(13);
    v.input.press(GameAction.fire);
    final b = measure(
      'rocket_shooter (bubble)',
      g,
      drive: () {
        // under the bubble while it is there, then under the right capsule
        if (g.bubble != null) {
          g.moveTo(g.bubbleAt.dx);
        } else if (g.phase == ShooterPhase.play) {
          for (final t in g.targets) {
            if (t.correct && t.state == ShooterTargetState.live) g.moveTo(t.x);
          }
        }
      },
      worst: () => g.phase == ShooterPhase.play && g.bubble != null,
      live: () => g.liveEntities,
      particles: () => g.particleCount,
      at: () => 'wave ${g.waveIndex + 1}/${g.waves.length}, bubble ${g.bubble?.name}',
    );
    v.input.release(GameAction.fire);
    expect(g.crashed, isFalse);
    expectInBudget(b, particleCap: 240);
    await _close(tester);
  });

  testWidgets('catch_basket: the latest rain a bot reaches at the top speed', (tester) async {
    final items = [for (var i = 0; i < 12; i++) i % 3 == 2 ? _sort(i) : _mcq(i)];
    final s = GameSession(items: items, settings: const GameSettings(speed: 5, lives: 9, penalty: 'lives'));
    await _open(tester, CatchBasketView(session: s, silent: true, touch: false), s);
    final g = tester.state<CatchBasketViewState>(find.byType(CatchBasketView)).game;
    final want = g.waves.length - 2;
    final b = measure(
      'catch_basket',
      g,
      // the bot of its own test: under the lowest fruit when it is right, away from it when it is not
      drive: () {
        if (g.phase != CatchPhase.play) return;
        CatchFruit? next;
        for (final f in g.fruits) {
          if (f.inAir && f.y + f.h * 0.2 < g.rimY && (next == null || f.y > next.y)) next = f;
        }
        if (next != null) g.moveTo(next.correct ? next.x : (next.x > g.field.center.dx ? g.field.left : g.field.right));
      },
      worst: () => g.waveIndex >= want && g.phase == CatchPhase.play,
      over: () => s.finished,
      live: () => g.liveEntities,
      particles: () => g.particleCount,
      at: () => 'wave ${g.waveIndex + 1}/${g.waves.length}, ${g.fruits.length} fruits${s.finished ? ', the round was over' : ''}',
    );
    expect(g.crashed, isFalse);
    expectInBudget(b, particleCap: 400);
    await _close(tester);
  });

  testWidgets('jump_runner: the latest stretch a run without a hand reaches at the top speed', (tester) async {
    final items = [for (var i = 0; i < 12; i++) i % 4 == 3 ? _sort(i) : _mcq(i, options: 4)];
    final s = GameSession(items: items, settings: const GameSettings(speed: 5, lives: 9, penalty: 'lives'));
    await _open(tester, JumpRunnerView(session: s, silent: true, touch: false), s);
    final v = tester.state<JumpRunnerViewState>(find.byType(JumpRunnerView));
    final g = v.game;
    var k = 0;
    final b = measure(
      'jump_runner',
      g,
      // no bot knows the answers: it jumps every half second, so the runner, the signs, the coins and the dust all work
      drive: () {
        if (++k % 30 == 0) v.input.tap(GameAction.fire);
      },
      worst: () => g.stepIndex >= 5,
      over: () => s.finished,
      live: () => g.signs.length + g.gates.length + 1,
      particles: () => g.particleCount,
      at: () => 'step ${g.stepIndex + 1}/${g.steps.length}${s.finished ? ', the round was over' : ''}',
    );
    expect(g.crashed, isFalse);
    expectInBudget(b, particleCap: 400);
    await _close(tester);
  });
}
