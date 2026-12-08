// V5 G1b + G5 + G11: the fixes round over the shared game module and the older games. One group per fix, named after
// its task (G1b) or its review finding (PLAN.md 9 / 13, GAME_REVIEW.md G0-n).
import 'dart:math';


import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/games/admin/v4/admin_grid.dart';

import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/flame_host.dart' show GuardedFlame;
import 'package:flutter_education_app/features/games/core/game_fx.dart';

import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/engines/fill_blank_engine.dart';
import 'package:flutter_education_app/features/games/engines/game_text.dart';
import 'package:flutter_education_app/features/games/engines/memory_engine.dart';
import 'package:flutter_education_app/features/games/engines/quiz_engine.dart';
import 'package:flutter_education_app/features/games/engines/word_puzzle_engine.dart';
import 'package:flutter_education_app/features/games/learner/result_sheet.dart';
import 'package:flutter_education_app/features/games/shell/game_shell.dart';
import 'package:flutter_education_app/features/games/shell/game_tile.dart';
import 'package:flutter_education_app/features/games/templates/constellation/constellation.dart';
import 'package:flutter_education_app/features/games/templates/fractions_farm/farm_art.dart';
import 'package:flutter_education_app/features/games/templates/fractions_farm/fractions_farm.dart';
import 'package:flutter_education_app/features/games/templates/robot_coding/robot_coding.dart';
import 'package:flutter_education_app/features/games/templates/science_lab/lab_art.dart';
import 'package:flutter_education_app/features/games/templates/science_lab/science_lab.dart';
import 'package:flutter_education_app/features/games/templates/word_fishing/word_fishing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';
import 'v4_constellation_test.dart' as cst;
import 'v4_fractions_farm_test.dart' show farmSession, opItem, shapeItem;
import 'v4_robot_coding_test.dart' as robot;
import 'v4_science_lab_test.dart' as lab;
import 'v4_word_fishing_test.dart' as fishing;
import 'v5_rocket_shooter_test.dart' as rocket;
import 'v5_soldier_test.dart' as soldier;

Future<void> spin(WidgetTester tester, int ms, {int step = 50}) async {
  for (var t = 0; t < ms; t += step) {
    await tester.pump(Duration(milliseconds: step));
  }
}

/// An engine inside a shell, on a tall page (the engines are columns).
Future<void> pumpEngine(WidgetTester tester, GameShellController shell, Widget engine) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1000, 2400);
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(layoutHost(SingleChildScrollView(child: GameShellScope(controller: shell, child: engine)), scale: 1));
  await spin(tester, 600);
}

void main() {
  setUp(() {
    AppConfig.lang = 'en';
    GameFeedback.instance.reset();
  });

  // ─────────────────────────────────────────── G1b ───────────────────────────────────────────

  group('G1b boss_every', () {
    test('parsed 0..20, default 5', () {
      expect(GameSettings.fromJson(const {}, sacred: false).bossEvery, 5);
      expect(GameSettings.fromJson(const {'boss_every': 0}, sacred: false).bossEvery, 0);
      expect(GameSettings.fromJson(const {'boss_every': 7}, sacred: false).bossEvery, 7);
      expect(GameSettings.fromJson(const {'boss_every': 40}, sacred: false).bossEvery, 20);
      expect(GameSettings.fromJson(const {'boss_every': -3}, sacred: false).bossEvery, 0);
      expect(GameSettings.fromJson(const {'boss_every': 'x'}, sacred: false).bossEvery, 5);
    });

    testWidgets('rocket_shooter and soldier plan their bosses from the level', (tester) async {
      final items = [for (var n = 0; n < 4; n++) rocket.mcq(n)];
      var v = await rocket.open(tester, GameSession(items: items, settings: const GameSettings(bossEvery: 2)), play: false);
      expect([for (final w in v.game.waves) w.boss], [false, true, false, true]);
      await tester.pumpWidget(const SizedBox());
      v = await rocket.open(tester, GameSession(items: items, settings: const GameSettings(bossEvery: 0)), play: false);
      expect(v.game.waves.any((w) => w.boss), isFalse);
      await tester.pumpWidget(const SizedBox());
      final sv = await soldier.open(tester, GameSession(items: [for (var n = 0; n < 4; n++) soldier.mcq(n)], settings: const GameSettings(bossEvery: 0)),
          play: false);
      expect(sv.game.rounds.any((r) => r.boss), isFalse);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('G1b the template keeps the hearts', () {
    GameSession livesSession() => GameSession(
          items: [GameItem(n: 0, type: ItemType.trueFalse, prompt: const GameText('س', 'q'), body: const {'answer': true})],
          settings: const GameSettings(lives: 3, penalty: 'lives'),
        )..start();

    test('ownLives: a wrong answer takes no life; loseLife mirrors the template and may end the round', () {
      final s = livesSession()..ownLives = true;
      s.answer(0, false);
      expect(s.lives, 3);
      expect(s.loseLife(), 2);
      expect(s.loseLife(), 1);
      expect(s.loseLife(), 0);
      expect(s.finished, isFalse, reason: 'the template ends it after its own animation');
      final t = livesSession()..ownLives = true;
      t.loseLife();
      t.loseLife();
      t.loseLife(end: true);
      expect(t.endedBy, 'lives');
      final none = GameSession(items: livesSession().items)..start();
      expect(none.loseLife(), 0, reason: 'no lives level: nothing to lose');
    });

    testWidgets('the shell draws no heart row with showLives: false', (tester) async {
      final s = livesSession();
      await tester.pumpWidget(layoutHost(GameSessionShell(session: s, showLives: false, child: const SizedBox.expand()), scale: 1));
      expect(find.byIcon(Icons.favorite_rounded), findsNothing);
      await tester.pumpWidget(layoutHost(GameSessionShell(session: s, child: const SizedBox.expand()), scale: 1));
      expect(find.byIcon(Icons.favorite_rounded), findsNWidgets(3));
    });

    testWidgets('rocket_shooter on a lives level: one heart row, the session follows the game', (tester) async {
      final s = GameSession(items: [rocket.mcq(0), rocket.mcq(1), rocket.mcq(2)], settings: const GameSettings(lives: 3, penalty: 'lives', speed: 1));
      final v = await rocket.open(tester, s);
      expect(s.ownLives, isTrue);
      expect(find.byIcon(Icons.favorite_rounded), findsNWidgets(3));
      await rocket.shoot(tester, v, right: false);
      await rocket.run(tester, 200);
      expect(v.game.lives, 2);
      expect(s.lives, 2);
      expect(find.byIcon(Icons.favorite_rounded), findsNWidgets(2));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('soldier on a lives level: one heart row', (tester) async {
      final s = GameSession(items: [soldier.mcq(0), soldier.mcq(1)], settings: const GameSettings(lives: 3, penalty: 'lives', speed: 1));
      await soldier.open(tester, s);
      expect(s.ownLives, isTrue);
      expect(find.byIcon(Icons.favorite_rounded), findsNWidgets(3));
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('G1b the shell effects can be switched off', () {
    Future<bool> busyAfterFire(WidgetTester tester, {required bool enabled}) async {
      final fx = GameFxController();
      addTearDown(fx.dispose);
      await tester.pumpWidget(layoutHost(GameFxLayer(controller: fx, enabled: enabled, origin: const Offset(0.5, 0.9), child: const SizedBox.expand()), scale: 1));
      await tester.pump();
      fx.fire(GameFxKind.combo);
      await tester.pump(const Duration(milliseconds: 16));
      final busy = tester.binding.hasScheduledFrame;
      await spin(tester, 2000);
      return busy;
    }

    testWidgets('enabled: false draws nothing (no ticker)', (tester) async {
      expect(await busyAfterFire(tester, enabled: false), isFalse);
    });

    testWidgets('the shell hands fx / fxOrigin to its layer; rocket_shooter and soldier turn it off', (tester) async {
      final s = GameSession(items: [rocket.mcq(0)])..start();
      await tester.pumpWidget(layoutHost(GameSessionShell(session: s, fx: false, fxOrigin: const Offset(0.5, 0.2), child: const SizedBox.expand()), scale: 1));
      final layer = tester.widget<GameFxLayer>(find.byType(GameFxLayer));
      expect(layer.enabled, isFalse);
      expect(layer.origin, const Offset(0.5, 0.2));
      await rocket.open(tester, GameSession(items: [rocket.mcq(0)]), play: false);
      expect(tester.widget<GameFxLayer>(find.byType(GameFxLayer)).enabled, isFalse);
      await tester.pumpWidget(const SizedBox());
      await soldier.open(tester, GameSession(items: [soldier.mcq(0)]), play: false);
      expect(tester.widget<GameFxLayer>(find.byType(GameFxLayer)).enabled, isFalse);
      await tester.pumpWidget(const SizedBox());
    });
  });

  // ─────────────────────────────────────────── G5 ───────────────────────────────────────────

  group('G5 finding 13: the coins line', () {
    String line(WidgetTester tester) => tester.widgetList<Text>(find.descendant(of: find.byKey(const ValueKey('games.v4.extras')), matching: find.byType(Text))).first.data!;

    testWidgets('Arabic forms 1 / 2 / 3-10 / 11+, English 1 / many', (tester) async {
      AppConfig.lang = 'ar';
      final want = {1: '+١ عملة واحدة', 2: '+٢ عملتان', 5: '+٥ عملات', 11: '+١١ عملة'};
      for (final e in want.entries) {
        await tester.pumpWidget(layoutHost(GameResultExtras(coinsAwarded: e.key), scale: 1));
        expect(line(tester), appDigits(e.value));
      }
      await tester.pumpWidget(layoutHost(const GameResultExtras(coinsAwarded: 2, coins: 40), scale: 1));
      expect(line(tester), appDigits('+2 عملتان · رصيدك 40'));
      AppConfig.lang = 'en';
      await tester.pumpWidget(layoutHost(const GameResultExtras(coinsAwarded: 1), scale: 1));
      expect(line(tester), '+1 coin');
      await tester.pumpWidget(layoutHost(const GameResultExtras(coinsAwarded: 3, coins: 9), scale: 1));
      expect(line(tester), '+3 coins · you have 9');
    });

    testWidgets('layout', (tester) async {
      await expectNoLayoutErrors(tester, () => const GameResultExtras(coinsAwarded: 12, coins: 1250, unlocked: 2));
    });
  });

  group('G5 finding 9: the token games', () {
    Future<WordFishingViewState> openFishing(WidgetTester tester, GameSession s) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 780);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(layoutHost(Material(child: AgeThemeScope(theme: AgeTheme.build(GameAge.kids), child: WordFishingTemplate(silent: true).build(s))), scale: 1, scaffold: false));
      s.start();
      await fishing.pumpFor(tester, 40);
      return tester.state<WordFishingViewState>(find.byType(WordFishingView));
    }

    testWidgets('the game is guarded and stands still while the round is paused', (tester) async {
      final s = GameSession(items: [fishing.order(0)], settings: const GameSettings(speed: 3));
      final v = await openFishing(tester, s);
      expect(v.game, isA<GuardedFlame>());
      s.pause();
      await tester.pump();
      expect(v.game.paused, isTrue);
      s.resume();
      await tester.pump();
      expect(v.game.paused, isFalse);
    });

    testWidgets('a screen reader gets one button per live token; choosing one answers', (tester) async {
      final s = GameSession(items: [fishing.order(0)], settings: const GameSettings(speed: 3));
      final v = await openFishing(tester, s);
      final buttons = find.byWidgetPredicate((w) => w is Semantics && w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('games.tokens.'));
      expect(buttons, findsNWidgets(v.game.liveCount));
      final first = tester.widget<Semantics>(find.byKey(const ValueKey('games.tokens.0')));
      expect(first.properties.button, isTrue);
      expect(first.properties.label, isNotEmpty);
      first.properties.onTap!();
      await fishing.pumpFor(tester, 4);
      expect(s.trace, hasLength(1));
    });

    testWidgets('the arrows move a focus ring, Enter chooses', (tester) async {
      final s = GameSession(items: [fishing.order(0)], settings: const GameSettings(speed: 3));
      final v = await openFishing(tester, s);
      expect(v.game.focused, isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      final a = v.game.focused;
      expect(a, isNotNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(v.game.focused, isNotNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await fishing.pumpFor(tester, 4);
      expect(s.trace, hasLength(1));
    });

    testWidgets('moveFocus goes the way of the arrow', (tester) async {
      final s = GameSession(items: [fishing.order(0)], settings: const GameSettings(speed: 3));
      final v = await openFishing(tester, s);
      final g = v.game;
      g.moveFocus(const Offset(1, 0));
      final start = g.focused!;
      final at = g.tokenCenter(start);
      g.moveFocus(const Offset(0, 1));
      if (g.focused != start) expect(g.tokenCenter(g.focused!).dy, greaterThan(at.dy));
    });

    testWidgets('constellation: guarded, held while paused', (tester) async {
      final s = GameSession(items: [cst.order(0)], settings: const GameSettings());
      await cst.pumpView(tester, s);
      s.start();
      final v = tester.state<ConstellationViewState>(find.byType(ConstellationView));
      expect(v.game, isA<GuardedFlame>());
      s.pause();
      await tester.pump();
      expect(v.game.paused, isTrue);
    });
  });

  // ─────────────────────────────────────────── G11 ───────────────────────────────────────────

  group('G0-1 / G0-3 Robot Coding', () {
    testWidgets('the third run spent, Reset keeps Next: never stuck', (tester) async {
      robot.phone(tester);
      final s = GameSession(items: [robot.item(0)], templateKey: 'robot_coding')..start();
      await tester.pumpWidget(layoutHost(RobotCodingView(session: s, silent: true, advanceMs: 0), scaffold: false));
      await robot.spin(tester, 600);
      Future<void> cmd(String c) async {
        await tester.tap(find.byKey(ValueKey('cmd-$c')));
        await tester.pump(const Duration(milliseconds: 50));
      }

      for (final c in ['F', 'F', 'F', 'F', 'F']) {
        await cmd(c);
      }
      for (var run = 1; run <= 3; run++) {
        await tester.tap(find.byKey(const ValueKey('run')));
        await robot.spin(tester, 4000);
        if (run < 3) await cmd('L');
      }
      expect(find.byKey(const ValueKey('next')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('reset')));
      await robot.spin(tester, 300);
      expect(find.byKey(const ValueKey('next')), findsOneWidget, reason: 'Reset after the last run must not take Next away');
      await tester.tap(find.byKey(const ValueKey('next')));
      await robot.spin(tester, 300);
      expect(s.finished, isTrue);
    });

    test('the board label names the robot, its facing, the goal and the crates', () {
      final sp = RobotSpec.fromBody(robot.body());
      final label = robotBoardLabel(sp, null);
      expect(label, contains('Robot grid 5 by 5.'));
      expect(label, contains('The robot is at column 1, row 5, facing up.'));
      expect(label, contains('The goal is at column 3, row 3.'));
      expect(label, contains('Crates at (column-row): 2-2, 4-3, 2-4.'));
      expect(robotBoardLabel(sp, const RobotPose(2, 1, 1, 0, 0)), contains('column 3, row 2, facing right'));
      expect(robotBoardLabel(sp, const RobotPose(2, 1, -1, 0, 0)), contains('facing left'));
    });

    testWidgets('the loop buttons are labelled', (tester) async {
      robot.phone(tester);
      final s = GameSession(items: [robot.item(0)], templateKey: 'robot_coding')..start();
      await tester.pumpWidget(layoutHost(RobotCodingView(session: s, silent: true, advanceMs: 0), scaffold: false));
      await robot.spin(tester, 600);
      await tester.tap(find.byKey(const ValueKey('cmd-LOOP')));
      await robot.spin(tester, 200);
      expect(find.bySemanticsLabel('Remove the loop'), findsOneWidget);
      expect(find.bySemanticsLabel('Close the loop'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^Robot grid 5 by 5\. The robot is at')), findsOneWidget);
    });
  });

  group('G0-2 / G0-12 repaint cost', () {
    testWidgets('robot: the still board is its own layer; the moving painter repaints only on change', (tester) async {
      robot.phone(tester);
      final s = GameSession(items: [robot.item(0)], templateKey: 'robot_coding')..start();
      await tester.pumpWidget(layoutHost(RobotCodingView(session: s, silent: true, advanceMs: 0), scaffold: false));
      await robot.spin(tester, 300);
      final paints = tester.widgetList<CustomPaint>(find.byType(CustomPaint)).map((c) => c.painter).toList();
      expect(paints.whereType<RobotBasePainter>(), hasLength(1));
      final moving = paints.whereType<RobotBoardPainter>().single;
      final again = RobotBoardPainter(
          spec: moving.spec, theme: moving.theme, frames: moving.frames, move: moving.move, pulse: moving.pulse, reached: moving.reached, still: moving.still);
      expect(again.shouldRepaint(moving), isFalse);
    });

    testWidgets('fractions farm: the field loop runs only once something sways', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(430, 1000);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(layoutHost(FractionsFarmGame(session: farmSession([shapeItem(0, shape: 'field', num: 2, d: 4)]), silent: true), scaffold: false));
      await spin(tester, 1500);
      final board = find.byType(FarmBoard);
      expect((tester.state(board) as dynamic).looping, isFalse, reason: 'an empty field stands still');
      final box = tester.getRect(board);
      await tester.tapAt(box.topLeft + FarmGeometry('field', 4, box.size).centreOf(0));
      await spin(tester, 300);
      expect((tester.state(board) as dynamic).looping, isTrue);
    });

    testWidgets('science lab: an empty flask does not wave', (tester) async {
      Future<bool> waving(double level) async {
        await tester.pumpWidget(layoutHost(LabFlask(palette: AgeTheme.build(GameAge.kids).palette, level: level, liquid: Colors.teal), scale: 1));
        await tester.pump();
        return tester.state<LabFlaskState>(find.byType(LabFlask)).waving;
      }

      expect(await waving(0), isFalse);
      expect(await waving(0.5), isTrue);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('G0-4 Constellation drag', () {
    Future<(GameSession, ConstellationViewState, int)> setUpSky(WidgetTester tester) async {
      final s = GameSession(items: [cst.order(0)], settings: const GameSettings());
      await cst.pumpView(tester, s);
      final v = tester.state<ConstellationViewState>(find.byType(ConstellationView));
      return (s, v, v.round!.stars.indexWhere((x) => x.label == 'x'));
    }

    testWidgets('a slow finger moving over a star does not take it', (tester) async {
      final (s, v, wrong) = await setUpSky(tester);
      final origin = tester.getTopLeft(find.byType(ConstellationView));
      final star = origin + v.game.starCenter(wrong);
      final g = await tester.startGesture(origin + const Offset(5, 200));
      await g.moveTo(star - const Offset(6, 0));
      // half a second on the star, never still
      for (var i = 0; i < 10; i++) {
        await g.moveTo(star + Offset(i.isEven ? 6 : -6, 0));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await g.moveTo(origin + const Offset(5, 300));
      await g.up();
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.trace, isEmpty);
    });

    testWidgets('a drag that stops on a star for 250 ms takes it', (tester) async {
      final (s, v, wrong) = await setUpSky(tester);
      final origin = tester.getTopLeft(find.byType(ConstellationView));
      final g = await tester.startGesture(origin + const Offset(5, 200));
      await g.moveTo(origin + v.game.starCenter(wrong));
      await spin(tester, 400);
      expect(s.trace, hasLength(1));
      await g.up();
    });
  });

  group('G0-7 typed answers keep the case ending', () {
    test('a typed mark must be one the answer has; no marks typed is still right', () {
      expect(gameSameTyped('العلمَ', 'العلمُ'), isFalse);
      expect(gameSameTyped('العلمُ', 'العلمُ'), isTrue);
      expect(gameSameTyped('العلم', 'العِلْمُ'), isTrue);
      expect(gameSameTyped('العِلمُ', 'العِلْمُ'), isTrue);
      expect(gameSameTyped('العـــلمُ', 'العلمُ'), isTrue);
      expect(gameSameTyped('مَدّرسة', 'مَدْرسة'), isFalse);
      expect(gameSameTyped('شَدَّ', 'شَدَّ'), isTrue);
      expect(gameSameTyped('شَدَّ', 'شَدّ' 'َ'), isTrue, reason: 'shadda and fatha in either order');
      expect(gameSameTyped('  BLUE ', 'Blue'), isTrue);
      expect(gameSameTyped('red', 'Blue'), isFalse);
      final item = (text: '___ نورٌ', answer: 'العلمُ', options: const <String>[]);
      expect(FillBlankEngine.isRight(item, 'العلمَ'), isFalse);
      expect(FillBlankEngine.isRight(item, 'العلم'), isTrue);
    });
  });

  group('G0-8 Word Puzzle', () {
    testWidgets('a word solved after a slip is reported correct', (tester) async {
      final config = <String, dynamic>{
        'words': [
          {'word': 'cat'},
        ],
      };
      final shell = GameShellController(total: 1);
      addTearDown(shell.dispose);
      await pumpEngine(tester, shell, WordPuzzleEngine(config: config, random: Random(8), onFinished: (_, _) {}));
      for (final k in [1, 0, 2]) {
        await tester.tap(find.byKey(ValueKey('word.tile.$k')));
        await spin(tester, 400);
      }
      expect(shell.lastCorrect, isFalse);
      await tester.tap(find.byKey(const ValueKey('learn.feedback.action')));
      await spin(tester, 400);
      for (final k in [0, 1, 2]) {
        await tester.tap(find.byKey(ValueKey('word.tile.$k')));
        await spin(tester, 400);
      }
      expect(shell.lastCorrect, isTrue);
      expect(shell.score, 0, reason: 'the score still leaves the slipped word out');
    });
  });

  group('G0-9 / G0-17 Science Lab', () {
    testWidgets('the third wrong mix shows the right set and moves on', (tester) async {
      lab.phone(tester);
      final s = lab.session([lab.combine(0), lab.mcq(1)]);
      await tester.pumpWidget(layoutHost(ScienceLabGame(session: s, silent: true, advanceMs: 1500), scaffold: false));
      await spin(tester, 700, step: 100);
      expect(find.bySemanticsLabel(RegExp(r'^Flask: empty')), findsOneWidget);
      for (var miss = 1; miss <= kLabMaxMisses; miss++) {
        await tester.tap(find.byKey(const ValueKey('tray-2')));
        await spin(tester, 100);
        await tester.tap(find.byKey(const ValueKey('slot-0')));
        await spin(tester, 200);
        if (miss == 1) expect(find.bySemanticsLabel(RegExp(r'^Flask: 1 ingredient')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('lab-mix')));
        await spin(tester, 1600, step: 100);
      }
      expect(s.trace, hasLength(1), reason: 'only the first mix counts');
      expect(find.byKey(const ValueKey('lab-result')), findsOneWidget);
      expect(find.textContaining('This is the right mix'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^Flask: 2 ingredients')), findsOneWidget);
      await spin(tester, 1800, step: 100);
      expect(find.text('Which gas was made?'), findsOneWidget);
    });
  });

  group('G0-10 / G0-13 sacred fill-blank and memory', () {
    final config = <String, dynamic>{
      'items': [
        {'text': 'قُلْ ___ ٱللَّهُ أَحَدٌ', 'answer': 'هُوَ', 'options': ['هُوَ', 'هِيَ']},
      ],
    };

    testWidgets('a wrong pick never sits inside the ayah', (tester) async {
      final shell = GameShellController(total: 1, category: 'quran');
      addTearDown(shell.dispose);
      await pumpEngine(tester, shell, FillBlankEngine(config: config, random: Random(1), onFinished: (_, _) {}));
      await tester.tap(find.widgetWithText(GameTile, 'هِيَ'));
      await spin(tester, 900);
      final sentence = tester.widget<FillBlankSentence>(find.byType(FillBlankSentence));
      expect(sentence.filled, 'هُوَ');
      expect(sentence.state, GameTileState.hint);
      expect(shell.trace.single['a'], 'هِيَ', reason: 'the trace keeps what was picked');
    });

    testWidgets('outside a sacred game the wrong word still shows in the blank', (tester) async {
      final shell = GameShellController(total: 1);
      addTearDown(shell.dispose);
      await pumpEngine(tester, shell, FillBlankEngine(config: config, random: Random(1), onFinished: (_, _) {}));
      await tester.tap(find.widgetWithText(GameTile, 'هِيَ'));
      await spin(tester, 900);
      final sentence = tester.widget<FillBlankSentence>(find.byType(FillBlankSentence));
      expect(sentence.filled, 'هِيَ');
      expect(sentence.state, GameTileState.wrong);
    });

    testWidgets('memory: calm cards are never red, and the state is read out (G0-16)', (tester) async {
      Future<void> card({required bool calm, bool matched = false, bool wrong = false}) => tester.pumpWidget(
          layoutHost(SizedBox(width: 200, height: 160, child: MemoryCardTile(index: 0, label: 'Ayah', faceUp: true, matched: matched, wrong: wrong, calm: calm)), scale: 1));
      await card(calm: true, wrong: true);
      expect(find.byIcon(Icons.cancel_rounded), findsNothing);
      expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
      expect(find.bySemanticsLabel('Ayah, not a pair, try again'), findsOneWidget);
      await card(calm: false, wrong: true);
      expect(find.byIcon(Icons.cancel_rounded), findsOneWidget);
      expect(find.bySemanticsLabel('Ayah, not a pair'), findsOneWidget);
      await card(calm: false, matched: true);
      expect(find.bySemanticsLabel('Ayah, matched'), findsOneWidget);
      await expectNoLayoutErrors(
          tester, () => const SizedBox(width: 160, height: 120, child: MemoryCardTile(index: 3, label: 'A long face text that wraps', faceUp: true, wrong: true, calm: true)));
    });
  });

  group('G0-11 one sound per first try', () {
    testWidgets('constellation: a right first try is heard once', (tester) async {
      final heard = <GameSound>[];
      final s = GameSession(items: [cst.order(0)], settings: const GameSettings());
      await cst.pumpView(tester, s);
      GameFeedback.instance.haptic = heard.add;
      final v = tester.state<ConstellationViewState>(find.byType(ConstellationView));
      final r = v.round!;
      final right = [for (var k = 0; k < r.stars.length; k++) k].firstWhere((k) => r.stars[k].label != 'x');
      await cst.tapStar(tester, v, right);
      await spin(tester, 300);
      final answers = heard.where((x) => x == GameSound.correct || x == GameSound.wrong || x == GameSound.combo || x == GameSound.flip).toList();
      expect(s.trace, hasLength(1));
      expect(answers, hasLength(1), reason: 'the shell plays the first try; the template does not play it again');
    });
  });

  group('G0-14 quiz shuffle_options', () {
    Map<String, dynamic> quiz({bool? mix}) => {
          'shuffle_options': ?mix,
          'questions': [
            {'prompt_en': 'Q', 'prompt_ar': 'س', 'options': ['A', 'B', 'C', 'D'], 'answer': 0},
          ],
        };

    List<String> shown(WidgetTester tester) => [for (final t in tester.widgetList<GameTile>(find.byType(GameTile))) t.label];

    testWidgets('options are shuffled by default; the trace and the keys stay in config indices', (tester) async {
      final shell = GameShellController(total: 1);
      addTearDown(shell.dispose);
      await pumpEngine(tester, shell, QuizEngine(config: quiz(), random: Random(3), onFinished: (_, _) {}));
      expect(shown(tester), isNot(['A', 'B', 'C', 'D']));
      expect(shown(tester).toSet(), {'A', 'B', 'C', 'D'});
      expect(tester.widget<GameTile>(find.byKey(const ValueKey('learn.option.0'))).label, 'A');
      await tester.tap(find.byKey(const ValueKey('learn.option.0')));
      await spin(tester, 300);
      expect(shell.trace.single['a'], 0, reason: 'the server grades a == answer on the config');
      expect(shell.lastCorrect, isTrue);
    });

    testWidgets('shuffle_options: false keeps the authored order', (tester) async {
      final shell = GameShellController(total: 1);
      addTearDown(shell.dispose);
      await pumpEngine(tester, shell, QuizEngine(config: quiz(mix: false), random: Random(3), onFinished: (_, _) {}));
      expect(shown(tester), ['A', 'B', 'C', 'D']);
    });
  });

  group('G0-15 Fractions Farm', () {
    testWidgets('an operation item: Check waits for a stepper', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(430, 1000);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final s = farmSession([opItem(0)]);
      await tester.pumpWidget(layoutHost(FractionsFarmGame(session: s, silent: true), scaffold: false));
      await spin(tester, 800);
      FilledButton check() => tester.widget<FilledButton>(find.byKey(const ValueKey('ff-check')));
      expect(check().onPressed, isNull);
      await tester.tap(find.byKey(const ValueKey('ff-check')));
      await spin(tester, 200);
      expect(s.trace, isEmpty);
      await tester.ensureVisible(find.byKey(const ValueKey('ff-n-up')));
      await tester.tap(find.byKey(const ValueKey('ff-n-up')));
      await spin(tester, 200);
      expect(check().onPressed, isNotNull);
    });
  });

  group('admin grid', () {
    testWidgets('equal heights without intrinsic sizes, start side first in both directions', (tester) async {
      for (final rtl in [false, true]) {
        await tester.pumpWidget(Directionality(
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 410,
              child: GamesEqualRow(gap: 10, children: [
                // a LayoutBuilder could not answer IntrinsicHeight
                LayoutBuilder(builder: (_, _) => const SizedBox(key: ValueKey('a'), height: 40)),
                const SizedBox(key: ValueKey('b'), height: 90),
              ]),
            ),
          ),
        ));
        expect(tester.takeException(), isNull);
        final a = tester.getRect(find.byKey(const ValueKey('a')));
        final b = tester.getRect(find.byKey(const ValueKey('b')));
        expect(a.height, 90);
        expect(b.height, 90);
        expect(a.width, 200);
        expect(rtl ? a.left > b.left : a.left < b.left, isTrue);
      }
    });
  });
}
