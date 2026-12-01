// Games v5 G3: Rocket Shooter. The waves (pure), the controls (keys, mouse, a dragged finger, the fire button), a
// right hit, a wrong hit, a capsule that gets away, the combo, the pace, the boss (select_all), the sacred lock,
// Reduce motion, the trace against the contract's grader and the layout harness.
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/game_grade.dart';
import 'package:flutter_education_app/features/games/core/game_input.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/core/game_template.dart';
import 'package:flutter_education_app/features/games/templates/register_all.dart';
import 'package:flutter_education_app/features/games/templates/rocket_shooter/rocket_shooter.dart';
import 'package:flutter_education_app/features/games/templates/rocket_shooter/rocket_shooter_art.dart';
import 'package:flutter_education_app/features/games/templates/rocket_shooter/rocket_shooter_game.dart';
import 'package:flutter_education_app/features/games/templates/rocket_shooter/rocket_shooter_round.dart';
import 'package:flutter_education_app/features/games/templates/rocket_shooter/rocket_shooter_view.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

GameItem mcq(int n, {int answer = 1, int options = 3, bool sacred = false, String? source}) => GameItem(
      n: n,
      type: ItemType.mcq,
      sacred: sacred,
      sourceKind: source,
      prompt: const GameText('ما عاصمة مصر؟', 'Capital of Egypt?'),
      body: {
        'options': [for (var i = 0; i < options; i++) {'text': const ['Alexandria', 'Cairo', 'Giza', 'Luxor', 'Aswan', 'Suez'][i]}],
        'answer': answer,
        'show': [for (var i = 0; i < options; i++) i],
      },
    );

GameItem tf(int n, {bool answer = true}) =>
    GameItem(n: n, type: ItemType.trueFalse, prompt: const GameText('الشمس نجم', 'The Sun is a star'), body: {'answer': answer});

GameItem multi(int n) => GameItem(
      n: n,
      type: ItemType.selectAll,
      prompt: const GameText('أي الكواكب صخري؟', 'Which planets are rocky?'),
      body: {
        'options': [for (final o in const ['Mars', 'Jupiter', 'Earth', 'Saturn', 'Mercury']) {'text': o}],
        'answers': [0, 2, 4],
        'show': [0, 1, 2, 3, 4],
      },
    );

void sizeView(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> pumpUntil(WidgetTester tester, bool Function() done, {int max = 1200, int ms = 25}) async {
  for (var i = 0; i < max && !done(); i++) {
    await tester.pump(Duration(milliseconds: ms));
  }
}

/// Lets [ms] of the game pass (the game takes at most 50 ms a frame).
Future<void> run(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 25) {
    await tester.pump(const Duration(milliseconds: 25));
  }
}

/// Opens the view on a started round and waits for the first wave to be in play.
Future<RocketShooterViewState> open(WidgetTester tester, GameSession s,
    {Size size = const Size(390, 800), bool touch = false, bool reduced = false, bool play = true}) async {
  sizeView(tester, size);
  Widget page = RocketShooterView(session: s, silent: true, touch: touch);
  if (reduced) page = MediaQuery(data: MediaQueryData(size: size, disableAnimations: true), child: page);
  await tester.pumpWidget(layoutHost(page, scale: 1));
  s.start();
  await tester.pump();
  final v = tester.state<RocketShooterViewState>(find.byType(RocketShooterView));
  if (play) await pumpUntil(tester, () => v.game.phase == ShooterPhase.play);
  return v;
}

/// Flies under a right (or wrong) target that can be hit and shoots it.
Future<ShooterTarget> shoot(WidgetTester tester, RocketShooterViewState v, {bool right = true}) async {
  final g = v.game;
  bool ok(ShooterTarget x) => x.correct == right && x.state == ShooterTargetState.live && x.alpha > 0.9 && x.y > 0;
  await pumpUntil(tester, () => g.phase == ShooterPhase.play && g.targets.any(ok));
  final target = g.targets.firstWhere(ok);
  // a boss slides: shoot again until the shot lands
  for (var i = 0; i < 40 && target.state == ShooterTargetState.live; i++) {
    g.moveTo(target.x);
    v.input.tap(GameAction.fire);
    await run(tester, 50);
    await pumpUntil(tester, () => target.state != ShooterTargetState.live || g.bulletCount == 0, max: 80);
  }
  expect(target.state, isNot(ShooterTargetState.live));
  return target;
}

void main() {
  setUp(() => AppConfig.lang = 'en');

  group('the template', () {
    test('registered once, plays choose and select_all items, never sacred text', () {
      final t = kReadyTemplates.where((e) => e.key == 'rocket_shooter').toList();
      expect(t, hasLength(1));
      expect(t.single.accepts, {ItemType.mcq, ItemType.trueFalse, ItemType.selectAll});
      expect(t.single.kinds, {MechanicKind.choose, MechanicKind.selectAll});
      expect(t.single.sacredAllowed, isFalse);
    });

    testWidgets('a sacred draw or a Quran / Hadith item is refused in code', (tester) async {
      const t = RocketShooterTemplate(silent: true);
      expect(t.locks(GameSession(items: [mcq(0)])), isFalse);
      expect(t.locks(GameSession(items: [mcq(0)], sacred: true)), isTrue);
      expect(t.locks(GameSession(items: [mcq(0), mcq(1, sacred: true)])), isTrue);
      expect(t.locks(GameSession(items: [mcq(0, source: 'quran')])), isTrue);
      expect(t.locks(GameSession(items: [mcq(0, source: 'hadith')])), isTrue);
      final s = GameSession(items: [mcq(0, source: 'quran')]);
      await tester.pumpWidget(layoutHost(t.play(s)));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(SacredLocked), findsOneWidget);
      expect(find.byType(RocketShooterView), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the game is a deferred part: the loader builds the view once it is loaded', (tester) async {
      sizeView(tester, const Size(390, 800));
      final s = GameSession(items: [mcq(0)]);
      await tester.pumpWidget(layoutHost(const RocketShooterTemplate(silent: true, touch: false).play(s)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(RocketShooterView), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('the waves (pure)', () {
    List<ShooterWave> plan(List<GameItem> items, {int bossEvery = kShooterBossEvery}) =>
        planShooterWaves(items, lang: 'en', yes: 'True', no: 'False', bossEvery: bossEvery);

    test('a question is a wave of its options in the draw\'s order; true / false reports 1 / 0', () {
      final w = plan([
        GameItem(n: 0, type: ItemType.mcq, body: {
          'options': [{'text': 'a'}, {'text': 'b'}, {'text': 'c'}],
          'answer': 2,
          'show': [1, 2, 0],
        }),
        tf(1, answer: false),
      ]);
      expect(w, hasLength(2));
      expect([for (final o in w[0].options) (o.value, o.text, o.correct)], [(1, 'b', false), (2, 'c', true), (0, 'a', false)]);
      expect(w[0].boss, isFalse);
      expect([for (final o in w[1].options) (o.value, o.correct)], [(1, false), (0, true)]);
    });

    test('a boss wave is a select_all item: every right option a weak point, one answer of the picks', () {
      final w = plan([mcq(0), multi(1), mcq(2)], bossEvery: 2);
      expect([for (final x in w) (x.item, x.boss, x.multi)], [(0, false, false), (1, true, true), (2, false, false)]);
      expect(w[1].rightCount, 3);
      expect(w[1].multiAnswer([4, 0, 2, 0]), [0, 2, 4]);
    });

    test('fix 5: an answer outside the options is not played; trimming to 8 never cuts the right option', () {
      expect(shooterPlays(mcq(0, answer: 3, options: 3)), isFalse);
      expect(shooterPlays(mcq(0, answer: -1)), isFalse);
      expect(shooterPlays(mcq(0, answer: 2, options: 3)), isTrue);
      final outside = GameItem(n: 0, type: ItemType.selectAll, body: {
        'options': [{'text': 'a'}, {'text': 'b'}],
        'answers': [5],
      });
      expect(shooterPlays(outside), isFalse);
      final many = GameItem(n: 0, type: ItemType.mcq, body: {
        'options': [for (var i = 0; i < 10; i++) {'text': 'o$i'}],
        'answer': 9,
        'show': [for (var i = 0; i < 10; i++) i],
      });
      final w = plan([many]).single;
      expect(w.options, hasLength(kShooterMaxOptions));
      expect(w.options.where((o) => o.correct).single.value, 9);
    });

    test('every fifth wave is a boss; without a select_all left it is a question of three or more options', () {
      final w = plan([for (var i = 0; i < 10; i++) mcq(i)]);
      expect([for (final x in w) x.boss], [false, false, false, false, true, false, false, false, false, true]);
      expect(w[4].multi, isFalse);
      // a select_all waits for the boss turn; left-over ones close the round, still as bosses
      final m = plan([mcq(0), multi(1), multi(2), mcq(3)], bossEvery: 3);
      expect([for (final x in m) (x.item, x.boss)], [(0, false), (3, false), (1, true), (2, true)]);
      // true / false is never a boss; an item this game cannot play is skipped
      expect(plan([tf(0)], bossEvery: 1).single.boss, isFalse);
      expect(plan([GameItem(n: 0, type: ItemType.pair, body: const {'pairs': []})]), isEmpty);
    });

    test('the pace rises with every wave and with the level\'s speed; Reduce motion slows it', () {
      for (var k = 1; k < 12; k++) {
        expect(shooterPace(k), greaterThan(shooterPace(k - 1)));
      }
      expect(shooterPace(40), shooterPace(12));
      expect(shooterPace(0, speed: 5), greaterThan(shooterPace(0, speed: 1)));
      expect(shooterPace(3, slow: true), lessThan(shooterPace(3)));
      expect([for (final c in [0, 1, 2, 5, 9]) shooterMultiplier(c)], [1, 1, 2, 5, 5]);
    });
  });

  group('the controls', () {
    testWidgets('arrows and A / D steer', (tester) async {
      final s = GameSession(items: [mcq(0)], settings: const GameSettings(speed: 1));
      final v = await open(tester, s);
      final g = v.game;
      final x0 = g.rocketX;
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
      final x1 = g.rocketX;
      expect(x1, greaterThan(x0 + 10));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
      final x2 = g.rocketX;
      expect(x2, lessThan(x1 - 10));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyD);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyD);
      final x3 = g.rocketX;
      expect(x3, greaterThan(x2 + 10));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
      expect(g.rocketX, lessThan(x3 - 10));
      // a released key stops the rocket; it never leaves the field
      final still = g.rocketX;
      await tester.pump(const Duration(milliseconds: 50));
      expect(g.rocketX, still);
      v.input.press(GameAction.left);
      await pumpUntil(tester, () => false, max: 60);
      v.input.release(GameAction.left);
      expect(g.rocketX, greaterThan(0));
      expect(g.rocketX, lessThan(60));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a moved mouse pulls the rocket under it; a dragged finger moves it by as much', (tester) async {
      final s = GameSession(items: [mcq(0)], settings: const GameSettings(speed: 1));
      final v = await open(tester, s);
      final g = v.game;
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(200, 500));
      await mouse.moveTo(const Offset(198, 500));
      await tester.pump(const Duration(milliseconds: 20));
      // where the mouse comes in is not an order; where it goes is
      expect(g.rocketX, closeTo(195, 1));
      await mouse.moveTo(const Offset(90, 520));
      await pumpUntil(tester, () => (g.rocketX - 90).abs() < 1, max: 80);
      expect(g.rocketX, closeTo(90, 1));
      await mouse.moveTo(const Offset(300, 420));
      await pumpUntil(tester, () => (g.rocketX - 300).abs() < 1, max: 80);
      expect(g.rocketX, closeTo(300, 1));
      await mouse.removePointer();
      await tester.pump(const Duration(milliseconds: 20));

      // a finger that only touches does not pull the rocket; dragging it does, pixel for pixel
      final finger = await tester.startGesture(const Offset(60, 600));
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 20));
      expect(g.rocketX, closeTo(300, 1));
      await finger.moveBy(const Offset(-120, 0));
      await tester.pump(const Duration(milliseconds: 20));
      expect(g.rocketX, closeTo(180, 1));
      await finger.moveBy(const Offset(40, 30));
      await tester.pump(const Duration(milliseconds: 20));
      expect(g.rocketX, closeTo(220, 1));
      await finger.up();
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Space, Enter and a click shoot; a held key keeps shooting', (tester) async {
      final s = GameSession(items: [tf(0)], settings: const GameSettings(speed: 1));
      final v = await open(tester, s, size: const Size(1000, 800));
      final g = v.game;
      final cues = <ShooterCue>[];
      final was = g.onCue;
      g.onCue = (c) {
        cues.add(c);
        was?.call(c);
      };
      int shots() => cues.where((c) => c == ShooterCue.shot).length;
      // two capsules on a wide field: the middle is free, nothing is hit
      expect(g.targets.every((t) => (t.x - 500).abs() > t.w / 2 + 20), isTrue);
      expect(g.rocketX, 500);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await run(tester, 50);
      expect(shots(), 1);
      expect(g.bulletCount, 1);
      await run(tester, 300);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await run(tester, 50);
      expect(shots(), 2);
      await run(tester, 300);
      // no fire button on this screen: a click on the scene shoots
      expect(find.byType(FireButton), findsNothing);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(500, 600));
      await mouse.down(const Offset(500, 600));
      await run(tester, 50);
      await mouse.up();
      expect(shots(), 3);
      await mouse.removePointer();
      await run(tester, 300);
      // two quick presses between two frames are two shots
      v.input.tap(GameAction.fire);
      v.input.tap(GameAction.fire);
      await run(tester, 25);
      expect(shots(), 4);
      await run(tester, 250);
      expect(shots(), 4);
      v.input.tap(GameAction.fire);
      await run(tester, 25);
      expect(shots(), 5);
      await run(tester, 400);
      final before = shots();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await run(tester, 1000);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      expect(shots() - before, greaterThanOrEqualTo(3));
      final held = shots();
      await run(tester, 500);
      expect(shots(), held);
      // nothing was answered by all that
      expect(s.trace, isEmpty);
      expect(g.rocketX, 500);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('on a phone the fire button shoots, at the end side in both directions', (tester) async {
      for (final lang in ['en', 'ar']) {
        AppConfig.lang = lang;
        // two capsules: a shot from the middle passes between them
        final s = GameSession(items: [tf(0)], settings: const GameSettings(speed: 1));
        final v = await open(tester, s, touch: true);
        final g = v.game;
        final cues = <ShooterCue>[];
        g.onCue = cues.add;
        final button = find.byType(FireButton);
        expect(button, findsOneWidget);
        expect(find.byType(VirtualJoystick), findsNothing);
        final at = tester.getCenter(button);
        expect(at.dx, lang == 'ar' ? lessThan(195) : greaterThan(195));
        // the rocket flies above the button, never under it
        expect(g.rocketY, lessThan(tester.getTopLeft(button).dy));
        final finger = await tester.startGesture(at);
        await run(tester, 50);
        await finger.up();
        await run(tester, 50);
        expect(cues.where((c) => c == ShooterCue.shot), hasLength(1));
        // with the button on screen a tap on the scene is steering, not a shot
        await tester.tapAt(const Offset(195, 560));
        await run(tester, 250);
        expect(cues.where((c) => c == ShooterCue.shot), hasLength(1));
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a paused round reads no input', (tester) async {
      final s = GameSession(items: [mcq(0)], settings: const GameSettings(speed: 1));
      final v = await open(tester, s);
      final g = v.game;
      final x = g.rocketX;
      s.pause();
      await tester.pump(const Duration(milliseconds: 30));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
      expect(g.rocketX, x);
      expect(g.bulletCount, 0);
      s.resume();
      await tester.pump(const Duration(milliseconds: 60));
      expect(g.bulletCount, 0);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('the round', () {
    testWidgets('a right hit scores, a second one is a combo', (tester) async {
      final s = GameSession(items: [mcq(0), mcq(1, answer: 2), mcq(2, answer: 0)], settings: const GameSettings(speed: 3));
      final v = await open(tester, s);
      final g = v.game;
      await shoot(tester, v);
      expect([for (final e in s.trace) (e['i'], e['a'])], [(0, 1)]);
      expect(s.score, 1);
      expect(g.points, kShooterHitPoints);
      expect(g.combo, 1);
      expect(g.lives, 3);
      expect(g.particleCount, greaterThan(10));
      expect(g.hud.value.points, kShooterHitPoints);
      await pumpUntil(tester, () => g.waveIndex == 1 && g.phase == ShooterPhase.play);
      await shoot(tester, v);
      expect(g.combo, 2);
      expect(g.points, kShooterHitPoints + kShooterHitPoints * 2);
      expect(g.hud.value.combo, 2);
      // a wrong hit breaks the combo
      await pumpUntil(tester, () => g.waveIndex == 2 && g.phase == ShooterPhase.play);
      await shoot(tester, v, right: false);
      expect(g.combo, 0);
      expect(g.hud.value.bestCombo, 2);
      expect(s.score, 2);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a wrong hit costs a life and is the answer of the item', (tester) async {
      final s = GameSession(items: [mcq(0), mcq(1)], settings: const GameSettings(speed: 3));
      final v = await open(tester, s);
      final g = v.game;
      final hit = await shoot(tester, v, right: false);
      expect(hit.correct, isFalse);
      expect(g.lives, 2);
      expect(g.hud.value.lives, 2);
      expect([for (final e in s.trace) (e['i'], e['a'])], [(0, hit.value)]);
      expect(s.score, 0);
      expect(g.points, 0);
      // the right capsule is shown before the next wave
      expect(g.targets.where((t) => t.correct).single.state, ShooterTargetState.reveal);
      await pumpUntil(tester, () => g.waveIndex == 1);
      expect(s.finished, isFalse);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the right answer getting away costs a life and answers nothing', (tester) async {
      final s = GameSession(items: [mcq(0), mcq(1)], settings: const GameSettings(speed: 5));
      final v = await open(tester, s);
      final g = v.game;
      g.moveTo(1);
      await pumpUntil(tester, () => g.phase != ShooterPhase.play, ms: 40);
      expect(g.lives, 2);
      expect(s.trace, isEmpty);
      expect(g.targets.where((t) => t.correct).single.state, ShooterTargetState.reveal);
      // a wrong capsule that leaves the screen costs nothing: the next wave comes with two lives
      await pumpUntil(tester, () => g.waveIndex == 1 && g.phase == ShooterPhase.play);
      expect(g.lives, 2);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('fix 5: a wave no live target can clear ends by itself, no life lost', (tester) async {
      final s = GameSession(items: [mcq(0), mcq(1)], settings: const GameSettings(speed: 3));
      final v = await open(tester, s);
      final g = v.game;
      // the right capsule is no longer live (it left the sky without a resolution)
      g.targets.firstWhere((t) => t.correct).state = ShooterTargetState.gone;
      await pumpUntil(tester, () => g.waveIndex == 1 && g.phase == ShooterPhase.play);
      expect(g.waveIndex, 1);
      expect(g.lives, 3);
      expect(s.trace, isEmpty);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('every wave falls faster', (tester) async {
      final s = GameSession(items: [for (var i = 0; i < 4; i++) mcq(i)], settings: const GameSettings(speed: 3));
      final v = await open(tester, s);
      final g = v.game;
      final speeds = <double>[];
      for (var k = 0; k < 4; k++) {
        await pumpUntil(tester, () => g.waveIndex == k && g.phase == ShooterPhase.play);
        speeds.add(g.fallSpeed);
        final y0 = g.targets.first.y;
        await tester.pump(const Duration(milliseconds: 40));
        await tester.pump(const Duration(milliseconds: 40));
        // what is drawn moves at that speed
        expect((g.targets.first.y - y0) / 0.08, closeTo(g.fallSpeed, g.fallSpeed * 0.05));
        await shoot(tester, v);
      }
      for (var k = 1; k < speeds.length; k++) {
        expect(speeds[k], greaterThan(speeds[k - 1] * 1.05));
      }
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('three lives: the third miss ends the round with `lives`', (tester) async {
      GameSession? done;
      final s = GameSession(items: [for (var i = 0; i < 5; i++) mcq(i)], settings: const GameSettings(speed: 3), onFinished: (x) => done = x);
      final v = await open(tester, s);
      final g = v.game;
      for (var k = 0; k < 3; k++) {
        await pumpUntil(tester, () => g.waveIndex == k && g.phase == ShooterPhase.play);
        await shoot(tester, v, right: false);
      }
      expect(g.lives, 0);
      expect(g.phase, ShooterPhase.lost);
      expect(g.hud.value.outcome, ShooterOutcome.lost);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(RocketShooterOutro), findsOneWidget);
      await pumpUntil(tester, () => done != null);
      expect(s.endedBy, 'lives');
      expect(s.trace.last, containsPair('a', 'lives'));
      expect(s.trace.last['i'], -1);
      expect(gradeTrace(s.items, s.trace).score, 0);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('the boss', () {
    testWidgets('a select_all item is a boss: every right weak point, then ONE answer of the picks', (tester) async {
      GameSession? done;
      final s = GameSession(items: [multi(0)], settings: const GameSettings(speed: 3), onFinished: (x) => done = x);
      final v = await open(tester, s, size: const Size(900, 800));
      final g = v.game;
      expect(g.wave!.boss, isTrue);
      expect(g.wave!.multi, isTrue);
      expect(g.targets, hasLength(5));
      expect(g.hud.value.boss, isTrue);
      await shoot(tester, v);
      await shoot(tester, v);
      // nothing is sent before the boss is beaten
      expect(s.trace, isEmpty);
      expect(g.phase, ShooterPhase.play);
      expect(g.combo, 2);
      await shoot(tester, v);
      expect([for (final e in s.trace) (e['i'], e['a'])], hasLength(1));
      expect(s.trace.single['a'], [0, 2, 4]);
      expect(s.score, 3);
      expect(g.points, kShooterBossPoints * (1 + 2 + 3) + kShooterBossBonus);
      await pumpUntil(tester, () => done != null);
      expect(s.endedBy, 'done');
      expect(done!.result!.score, 3);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a wrong weak point costs a life and counts against the answer', (tester) async {
      final s = GameSession(items: [multi(0), mcq(1)], settings: const GameSettings(speed: 3));
      final v = await open(tester, s, size: const Size(900, 800));
      final g = v.game;
      // the select_all is the boss of the round: it waits for its turn (after the question)
      expect(g.wave!.boss, isFalse);
      await shoot(tester, v);
      await pumpUntil(tester, () => g.waveIndex == 1 && g.phase == ShooterPhase.play);
      expect(g.wave!.multi, isTrue);
      final wrong = await shoot(tester, v, right: false);
      expect(wrong.state, ShooterTargetState.dud);
      expect(g.lives, 2);
      expect(g.phase, ShooterPhase.play);
      for (var i = 0; i < 3; i++) {
        await shoot(tester, v);
      }
      final a = s.trace.last['a'] as List;
      expect(a, [0, 2, 4, wrong.value]..sort());
      expect(s.score, 1 + 2);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('on a narrow phone the weak points go round the ship, so each one can be hit', (tester) async {
      final s = GameSession(items: [multi(0)], settings: const GameSettings(speed: 3));
      final v = await open(tester, s, size: const Size(320, 640));
      // five weak points, room for two at a time
      expect(v.game.targets.where((t) => t.alpha > 0.5).length, lessThan(5));
      for (var i = 0; i < 3; i++) {
        await shoot(tester, v);
      }
      expect(s.trace.single['a'], [0, 2, 4]);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a boss that lands sends what was picked and costs a life', (tester) async {
      final s = GameSession(items: [multi(0), mcq(1)], settings: const GameSettings(speed: 5));
      final v = await open(tester, s, size: const Size(900, 800));
      final g = v.game;
      await shoot(tester, v);
      await pumpUntil(tester, () => g.waveIndex == 1 && g.phase == ShooterPhase.play);
      await shoot(tester, v);
      g.moveTo(1);
      await pumpUntil(tester, () => g.phase != ShooterPhase.play, ms: 40);
      expect(g.lives, 2);
      expect(s.trace.last['a'], hasLength(1));
      expect(s.score, 2);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('the rules around it', () {
    testWidgets('Reduce motion: no particles, no shake, slower', (tester) async {
      final s = GameSession(items: [mcq(0), mcq(1)], settings: const GameSettings(speed: 3));
      final v = await open(tester, s, reduced: true);
      final g = v.game;
      expect(g.reduced, isTrue);
      final slow = g.fallSpeed;
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 30));
      }
      expect(g.particleCount, 0);
      await shoot(tester, v, right: false);
      expect(g.particleCount, 0);
      expect(g.shaking, isFalse);
      await pumpUntil(tester, () => g.waveIndex == 1 && g.phase == ShooterPhase.play);
      await shoot(tester, v);
      expect(g.particleCount, 0);
      expect(g.shaking, isFalse);
      await tester.pumpWidget(const SizedBox());

      final s2 = GameSession(items: [mcq(0), mcq(1)], settings: const GameSettings(speed: 3));
      final v2 = await open(tester, s2);
      expect(v2.game.reduced, isFalse);
      expect(v2.game.fallSpeed, greaterThan(slow * 1.2));
      // the exhaust alone is particles
      expect(v2.game.particleCount, greaterThan(0));
      await shoot(tester, v2, right: false);
      expect(v2.game.shaking, isTrue);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a whole round: the trace is the contract\'s, the grader takes it', (tester) async {
      GameSession? done;
      final items = [mcq(0), tf(1, answer: false), mcq(2, answer: 0, options: 4), multi(3), tf(4)];
      final s = GameSession(items: items, settings: const GameSettings(speed: 4), onFinished: (x) => done = x);
      final v = await open(tester, s, size: const Size(1000, 800));
      final g = v.game;
      // the order of play: the four questions, then the boss (the fifth wave)
      final right = [true, true, false, true, true];
      for (var k = 0; k < 5; k++) {
        await pumpUntil(tester, () => g.waveIndex == k && g.phase == ShooterPhase.play);
        if (g.wave!.multi) {
          for (var i = 0; i < 3; i++) {
            await shoot(tester, v);
          }
        } else {
          await shoot(tester, v, right: right[k]);
        }
      }
      await pumpUntil(tester, () => done != null);
      expect(s.endedBy, 'done');
      for (final e in s.trace) {
        expect(e.keys.toSet(), {'i', 'a', 'ms'});
        expect(e['ms'], isA<int>());
      }
      expect([for (final e in s.trace) e['i']], [0, 1, 2, 4, 3]);
      expect(s.trace[0]['a'], 1);
      expect(s.trace[1]['a'], 0);
      expect(s.trace[2]['a'], isNot(0));
      expect(s.trace[3]['a'], 1);
      expect(s.trace[4]['a'], [0, 2, 4]);
      final ms = [for (final e in s.trace) e['ms'] as int];
      expect(ms, [...ms]..sort());
      final r = gradeTrace(items, s.trace);
      expect(r.end, 'done');
      expect(r.counted, 5);
      expect(r.perItem, [1, 1, 0, 3, 1]);
      expect(r.maxScore, 7);
      expect(done!.result!.score, r.score);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the timer or a quit ends it from outside: the game stops and answers nothing more', (tester) async {
      final s = GameSession(items: [mcq(0), mcq(1)], settings: const GameSettings(speed: 2));
      final v = await open(tester, s);
      final g = v.game;
      s.finish('quit');
      await tester.pump(const Duration(milliseconds: 30));
      expect(g.phase, ShooterPhase.stopped);
      final n = s.trace.length;
      v.input.tap(GameAction.fire);
      await tester.pump(const Duration(milliseconds: 200));
      expect(s.trace.length, n);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('layout', () {
    final look = ShooterLook.from(AgeTheme.build(GameAge.teen).palette, danger: const Color(0xFFD94A4A), success: const Color(0xFF2E9E6B));

    testWidgets('the round with its controls fits a phone and a desktop, ar / en, large text', (tester) async {
      final sessions = <GameSession>[];
      GameSession round(List<GameItem> items, GameSettings settings) {
        final s = GameSession(items: items, settings: settings)..start();
        sessions.add(s);
        return s;
      }

      await expectNoLayoutErrors(
          tester,
          () => RocketShooterView(
              session: round([mcq(0, options: 6), multi(1)], const GameSettings(speed: 3, timerS: 90, lives: 3, penalty: 'lives')), silent: true, touch: true),
          frames: 14);
      await expectNoLayoutErrors(tester, () => RocketShooterView(session: round([multi(0)], const GameSettings(speed: 3)), silent: true, touch: false),
          frames: 20);
      // the countdown of a round is the session's: it ends with it
      for (final s in sessions) {
        s.dispose();
      }
    });

    testWidgets('a phone on its side: the rocket gives the fire button its corner', (tester) async {
      final s = GameSession(items: [mcq(0, options: 4)], settings: const GameSettings(speed: 3));
      final v = await open(tester, s, size: const Size(640, 320), touch: true);
      final g = v.game;
      expect(tester.takeException(), isNull);
      final button = tester.getRect(find.byType(FireButton));
      v.input.press(GameAction.right);
      await pumpUntil(tester, () => false, max: 80);
      v.input.release(GameAction.right);
      expect(g.rocketX, lessThan(button.left));
      for (final t in g.targets) {
        expect(t.rect.right, lessThanOrEqualTo(button.left));
        expect(t.rect.left, greaterThanOrEqualTo(0));
      }
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the panel and the end card: long text, every state', (tester) async {
      const long = 'ما هي العاصمة الإدارية الجديدة لجمهورية مصر العربية التي انتقلت إليها الوزارات في السنوات الأخيرة وما اسمها الرسمي؟';
      await expectNoLayoutErrors(
          tester,
          () => ListView(children: [
                RocketShooterPanel(hud: const ShooterHud(wave: 3, waves: 12, points: 123400, lives: 1, prompt: long), look: look),
                RocketShooterPanel(hud: const ShooterHud(wave: 5, waves: 5, boss: true, maxLives: 9, lives: 9, prompt: long), look: look, multi: true),
                RocketShooterPanel(hud: const ShooterHud(waves: 0), look: look),
                SizedBox(height: 420, child: RocketShooterOutro(hud: const ShooterHud(points: 987650, bestCombo: 12, hits: 7, shots: 9, outcome: ShooterOutcome.won), look: look)),
                SizedBox(height: 420, child: RocketShooterOutro(hud: const ShooterHud(lives: 0, outcome: ShooterOutcome.lost), look: look)),
              ]));
    });

    testWidgets('capsules stay inside the field at every size, six options included', (tester) async {
      for (final size in const [Size(320, 640), Size(390, 800), Size(820, 1180), Size(1400, 900)]) {
        final s = GameSession(items: [mcq(0, options: 6)], settings: const GameSettings(speed: 3));
        final v = await open(tester, s, size: size);
        final g = v.game;
        expect(g.targets, hasLength(6));
        for (final t in g.targets) {
          expect(t.rect.left, greaterThanOrEqualTo(0), reason: '$size');
          expect(t.rect.right, lessThanOrEqualTo(size.width), reason: '$size');
          expect(t.w, greaterThanOrEqualTo(60), reason: '$size');
        }
        // every capsule shows a part of itself that no lower capsule covers
        for (final t in g.targets.where((t) => t.tier == 1)) {
          var l = t.rect.left, r = t.rect.right;
          for (final o in g.targets.where((o) => o.tier == 0)) {
            if (o.rect.right > l && o.rect.left <= l) l = o.rect.right;
            if (o.rect.left < r && o.rect.right >= r) r = o.rect.left;
          }
          expect(r - l, greaterThan(10), reason: '$size');
        }
        await tester.pumpWidget(const SizedBox());
      }
    });
  });
}
