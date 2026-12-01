// Games v5 G4: Soldier. The rounds (pure), the walk cycle in four directions, the controls (arrows, WASD, the
// stick, the mouse's aim, Space / Enter / a click / the fire button), the word boards that come and go on their
// timer, a right hit, a wrong hit, a round that runs out, the levels, the boss (select_all), the sacred lock,
// Reduce motion, the trace against the contract's grader and the layout harness.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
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
import 'package:flutter_education_app/features/games/templates/soldier/soldier.dart';
import 'package:flutter_education_app/features/games/templates/soldier/soldier_art.dart';
import 'package:flutter_education_app/features/games/templates/soldier/soldier_game.dart';
import 'package:flutter_education_app/features/games/templates/soldier/soldier_round.dart';
import 'package:flutter_education_app/features/games/templates/soldier/soldier_view.dart';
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

Future<void> pumpUntil(WidgetTester tester, bool Function() done, {int max = 1600, int ms = 25}) async {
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

/// Opens the view on a started round and waits for the first round to be in play.
Future<SoldierViewState> open(WidgetTester tester, GameSession s,
    {Size size = const Size(390, 800), bool touch = false, bool reduced = false, bool play = true}) async {
  sizeView(tester, size);
  Widget page = SoldierView(session: s, silent: true, touch: touch);
  if (reduced) page = MediaQuery(data: MediaQueryData(size: size, disableAnimations: true), child: page);
  await tester.pumpWidget(layoutHost(page, scale: 1));
  s.start();
  await tester.pump();
  final v = tester.state<SoldierViewState>(find.byType(SoldierView));
  if (play) await pumpUntil(tester, () => v.game.phase == SoldierPhase.play);
  return v;
}

/// Walks the cadet under a right (or wrong) board that is up and paints it.
Future<SoldierTarget> shoot(WidgetTester tester, SoldierViewState v, {bool right = true}) async {
  final g = v.game;
  bool ok(SoldierTarget t) => t.correct == right && !t.picked && t.state == SoldierTargetState.live && t.life > 0.6;
  await pumpUntil(tester, () => g.phase == SoldierPhase.play && g.targets.any(ok));
  final target = g.targets.firstWhere(ok);
  for (var i = 0; i < 20 && target.state == SoldierTargetState.live && !target.picked; i++) {
    // right under the board: nothing stands between the nozzle and the word
    g.placeSoldier(target.x, target.y);
    g.aimAt(target.x, target.top - 200);
    v.input.tap(GameAction.fire);
    await run(tester, 75);
  }
  expect(target.state, isNot(SoldierTargetState.live));
  return target;
}

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() => AppConfig.lang = 'en');

  group('the template', () {
    test('registered once, plays choose and select_all items, never sacred text', () {
      final t = kReadyTemplates.where((e) => e.key == 'soldier').toList();
      expect(t, hasLength(1));
      expect(t.single.accepts, {ItemType.mcq, ItemType.trueFalse, ItemType.selectAll});
      expect(t.single.kinds, {MechanicKind.choose, MechanicKind.selectAll});
      expect(t.single.sacredAllowed, isFalse);
    });

    testWidgets('a sacred draw or a Quran / Hadith item is refused in code', (tester) async {
      const t = SoldierTemplate(silent: true);
      expect(t.locks(GameSession(items: [mcq(0)])), isFalse);
      expect(t.locks(GameSession(items: [mcq(0)], sacred: true)), isTrue);
      expect(t.locks(GameSession(items: [mcq(0), mcq(1, sacred: true)])), isTrue);
      expect(t.locks(GameSession(items: [mcq(0, source: 'quran')])), isTrue);
      expect(t.locks(GameSession(items: [mcq(0, source: 'hadith')])), isTrue);
      final s = GameSession(items: [mcq(0, source: 'quran')]);
      await tester.pumpWidget(layoutHost(t.play(s)));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(SacredLocked), findsOneWidget);
      expect(find.byType(SoldierView), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the game is a deferred part: the loader builds the view once it is loaded', (tester) async {
      sizeView(tester, const Size(390, 800));
      final s = GameSession(items: [mcq(0)]);
      await tester.pumpWidget(layoutHost(const SoldierTemplate(silent: true, touch: false).play(s)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(SoldierView), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('the rounds (pure)', () {
    List<SoldierRound> plan(List<GameItem> items, {int bossEvery = kSoldierBossEvery}) =>
        planSoldierRounds(items, lang: 'en', yes: 'True', no: 'False', bossEvery: bossEvery);

    test('a question is a round of its options in the draw\'s order; true / false reports 1 / 0', () {
      final w = plan([
        GameItem(n: 0, type: ItemType.mcq, body: {
          'options': [{'text': 'a'}, {'text': 'b'}, {'text': 'c'}],
          'answer': 2,
          'show': [2, 0, 1],
        }),
        tf(1, answer: false),
      ]);
      expect([for (final o in w[0].options) o.text], ['c', 'a', 'b']);
      expect([for (final o in w[0].options) o.value], [2, 0, 1]);
      expect([for (final o in w[0].options) o.correct], [true, false, false]);
      expect(w[0].boss, isFalse);
      expect([for (final o in w[1].options) (o.value, o.text, o.correct)], [(1, 'True', false), (0, 'False', true)]);
      expect(w[1].item, 1);
    });

    test('a boss round is a select_all item: every right option a drone, one answer of the picks', () {
      final w = plan([multi(0)]).single;
      expect(w.boss && w.multi, isTrue);
      expect(w.rightCount, 3);
      expect(w.multiAnswer([4, 0, 4, 2]), [0, 2, 4]);
    });

    test('every fifth round is a boss; without a select_all left it is a question of three or more options', () {
      final rounds = plan([for (var i = 0; i < 6; i++) mcq(i), multi(6), tf(7), tf(8), tf(9), tf(10)]);
      expect(rounds, hasLength(11));
      expect([for (final r in rounds) r.boss], [false, false, false, false, true, false, false, false, false, false, false]);
      expect(rounds[4].multi, isTrue);
      expect(rounds[4].item, 6);
      // the tenth round is a true / false: two words are no boss
      final only = plan([for (var i = 0; i < 5; i++) mcq(i)]);
      expect(only[4].boss, isTrue);
      expect(only[4].multi, isFalse);
      expect(plan([for (var i = 0; i < 5; i++) mcq(i)], bossEvery: 0).any((r) => r.boss), isFalse);
      // a select_all with no boss turn left is still played, as a boss, at the end
      expect(plan([mcq(0), multi(1)]).last.multi, isTrue);
    });

    test('three right answers are a level; a level is faster, its words stay shorter, its clock is shorter', () {
      expect([for (final n in [0, 2, 3, 5, 6, 100]) soldierLevel(n)], [1, 1, 2, 2, 3, kSoldierMaxLevel]);
      expect(soldierPace(2), greaterThan(soldierPace(1)));
      expect(soldierPace(1, speed: 5), greaterThan(soldierPace(1, speed: 1)));
      expect(soldierWordLife(3), lessThan(soldierWordLife(1)));
      expect(soldierWordLife(1, speed: 5), lessThan(soldierWordLife(1, speed: 1)));
      expect(soldierWordLife(kSoldierMaxLevel, speed: 5), greaterThanOrEqualTo(2.4));
      expect(soldierRoundTime(4), lessThan(soldierRoundTime(1)));
      expect(soldierRoundTime(1, boss: true), greaterThan(soldierRoundTime(1)));
      // Reduce motion: slower, longer
      expect(soldierPace(1, slow: true), lessThan(soldierPace(1)));
      expect(soldierWordLife(1, slow: true), greaterThan(soldierWordLife(1)));
      expect(soldierRoundTime(1, slow: true), greaterThan(soldierRoundTime(1)));
      expect([for (final c in [0, 1, 3, 9]) soldierMultiplier(c)], [1, 1, 3, 5]);
    });

    test('the side shown follows the direction and does not flicker on a diagonal; the walk has eight frames', () {
      expect(soldierFacingOf(1, 0), SoldierFacing.right);
      expect(soldierFacingOf(-1, 0.2), SoldierFacing.left);
      expect(soldierFacingOf(0.1, -1), SoldierFacing.up);
      expect(soldierFacingOf(0, 1), SoldierFacing.down);
      expect(soldierFacingOf(0, 0, SoldierFacing.left), SoldierFacing.left);
      expect(soldierFacingOf(0.7, 0.72, SoldierFacing.right), SoldierFacing.right);
      expect(soldierFacingOf(0.7, 0.72, SoldierFacing.down), SoldierFacing.down);
      expect({for (var i = 0; i < 80; i++) soldierWalkFrame(i / 80)}, {0, 1, 2, 3, 4, 5, 6, 7});
      expect(soldierWalkFrame(0.999), kSoldierWalkFrames - 1);
    });
  });

  group('the cadet', () {
    testWidgets('the walk cycle runs through its frames in each of the four directions', (tester) async {
      final s = GameSession(items: [mcq(0)], settings: const GameSettings(speed: 1));
      final v = await open(tester, s, size: const Size(1000, 800));
      final g = v.game;
      expect(g.walking, isFalse);
      expect(g.walkFrame, 0);
      for (final (action, facing, dx, dy) in const [
        (GameAction.left, SoldierFacing.left, -1, 0),
        (GameAction.up, SoldierFacing.up, 0, -1),
        (GameAction.right, SoldierFacing.right, 1, 0),
        (GameAction.down, SoldierFacing.down, 0, 1),
      ]) {
        // the tiles round the cadet's start are always free: walk across them
        g.placeSoldier(g.field.center.dx - dx * g.cell * 0.8, g.field.bottom - g.cell * (dy < 0 ? 0.3 : (dy > 0 ? 1.9 : 1.0)));
        final x0 = g.soldierX, y0 = g.soldierY;
        final frames = <int>{};
        var walked = false;
        v.input.press(action);
        for (var i = 0; i < 14; i++) {
          await tester.pump(const Duration(milliseconds: 25));
          frames.add(g.walkFrame);
          walked = walked || g.walking;
        }
        v.input.release(action);
        expect(g.facing, facing, reason: '$action');
        expect(walked, isTrue, reason: '$action');
        // a real cycle: most of the eight frames in a third of a second
        expect(frames.length, greaterThanOrEqualTo(5), reason: '$action walked through $frames');
        expect((g.soldierX - x0).sign, dx, reason: '$action');
        expect((g.soldierY - y0).sign, dy, reason: '$action');
        // standing again: the idle pose
        await run(tester, 400);
        expect(g.walking, isFalse);
        expect(g.walkFrame, 0);
      }
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('arrows and WASD walk; the cadet stays inside the fence', (tester) async {
      final s = GameSession(items: [mcq(0)], settings: const GameSettings(speed: 1));
      final v = await open(tester, s, size: const Size(1000, 800));
      final g = v.game;
      Future<Offset> hold(LogicalKeyboardKey key, [int ms = 150]) async {
        final from = Offset(g.soldierX, g.soldierY);
        await tester.sendKeyDownEvent(key);
        await run(tester, ms);
        await tester.sendKeyUpEvent(key);
        await run(tester, 150);
        return Offset(g.soldierX, g.soldierY) - from;
      }

      g.placeSoldier(g.field.center.dx, g.field.center.dy);
      // an obstacle may stand in one of the ways: try from a free tile
      expect((await hold(LogicalKeyboardKey.arrowUp)).dy, lessThan(-5));
      expect((await hold(LogicalKeyboardKey.arrowDown)).dy, greaterThan(5));
      g.placeSoldier(g.field.center.dx, g.field.bottom - g.cell * 0.5);
      expect((await hold(LogicalKeyboardKey.arrowLeft)).dx, lessThan(-5));
      expect((await hold(LogicalKeyboardKey.arrowRight)).dx, greaterThan(5));
      expect((await hold(LogicalKeyboardKey.keyA)).dx, lessThan(-5));
      expect((await hold(LogicalKeyboardKey.keyD)).dx, greaterThan(5));
      expect((await hold(LogicalKeyboardKey.keyW)).dy, lessThan(-5));
      expect((await hold(LogicalKeyboardKey.keyS)).dy, greaterThan(5));
      // a released key stops the cadet
      await run(tester, 400);
      final still = Offset(g.soldierX, g.soldierY);
      await run(tester, 200);
      expect((Offset(g.soldierX, g.soldierY) - still).distance, lessThan(0.5));
      // held against the fence for three seconds: still inside
      for (final a in [GameAction.left, GameAction.down, GameAction.right, GameAction.up]) {
        v.input.press(a);
        await run(tester, 3000);
        v.input.release(a);
        expect(g.field.contains(Offset(g.soldierX, g.soldierY - 1)), isTrue, reason: '$a');
      }
      expect(s.trace, isEmpty);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('on a phone the stick walks and aims; it stands at the start side, the fire button at the end side', (tester) async {
      for (final lang in ['en', 'ar']) {
        AppConfig.lang = lang;
        final s = GameSession(items: [tf(0)], settings: const GameSettings(speed: 1));
        final v = await open(tester, s, touch: true);
        final g = v.game;
        final stick = find.byType(VirtualJoystick), button = find.byType(FireButton);
        expect(stick, findsOneWidget);
        expect(button, findsOneWidget);
        final at = tester.getCenter(stick);
        expect(at.dx, lang == 'ar' ? greaterThan(195) : lessThan(195));
        expect(tester.getCenter(button).dx, lang == 'ar' ? lessThan(195) : greaterThan(195));
        // the controls stand under the yard, never on it
        expect(g.field.bottom, lessThan(tester.getTopLeft(stick).dy));
        expect(g.field.bottom, lessThan(tester.getTopLeft(button).dy));
        g.placeSoldier(g.field.center.dx, g.field.bottom - g.cell * 0.5);
        final x0 = g.soldierX;
        final finger = await tester.startGesture(at);
        await finger.moveBy(const Offset(-40, 0));
        await run(tester, 250);
        expect(g.soldierX, lessThan(x0 - 5));
        expect(g.facing, SoldierFacing.left);
        expect(math.cos(g.aim), closeTo(-1, 0.05));
        await finger.moveBy(const Offset(80, 0));
        await run(tester, 400);
        expect(g.soldierX, greaterThan(x0 - 5));
        expect(g.facing, SoldierFacing.right);
        await finger.up();
        await run(tester, 100);
        // the blaster keeps pointing where the cadet walked
        expect(math.cos(g.aim), closeTo(1, 0.05));
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a moved mouse aims; with a mouse at rest the blaster points where the cadet walks', (tester) async {
      final s = GameSession(items: [mcq(0)], settings: const GameSettings(speed: 1));
      final v = await open(tester, s, size: const Size(1000, 800));
      final g = v.game;
      g.placeSoldier(g.field.center.dx, g.field.bottom - g.cell * 0.5);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset(g.soldierX + 300, g.soldierY - 40));
      await mouse.moveTo(Offset(g.soldierX + 300, g.soldierY - 38));
      await run(tester, 50);
      // where the mouse comes in is not an order
      expect(g.facing, SoldierFacing.up);
      await mouse.moveTo(Offset(g.soldierX + 300, g.soldierY - 30));
      await run(tester, 50);
      expect(g.facing, SoldierFacing.right);
      await mouse.moveTo(Offset(g.soldierX - 300, g.soldierY - 30));
      await run(tester, 50);
      expect(g.facing, SoldierFacing.left);
      await mouse.moveTo(Offset(g.soldierX, g.soldierY - 300));
      await run(tester, 50);
      expect(g.facing, SoldierFacing.up);
      expect(math.sin(g.aim), closeTo(-1, 0.1));
      // walking right while the mouse aims up: the cadet still looks up (it walks sideways)
      v.input.press(GameAction.right);
      await run(tester, 200);
      expect(g.facing, SoldierFacing.up);
      // the mouse rests for two seconds: the keys take the aim back
      await run(tester, 1700);
      v.input.release(GameAction.right);
      expect(g.facing, SoldierFacing.right);
      await mouse.removePointer();
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('the blaster', () {
    testWidgets('Space, Enter and a click shoot; a held key keeps shooting; a click shoots where it points', (tester) async {
      final s = GameSession(items: [tf(0)], settings: const GameSettings(speed: 1));
      final v = await open(tester, s, size: const Size(1000, 800), play: false);
      final g = v.game;
      final cues = <SoldierCue>[];
      final was = g.onCue;
      g.onCue = (c) {
        cues.add(c);
        was?.call(c);
      };
      int shots() => cues.where((c) => c == SoldierCue.shot).length;
      // shoot down at the near fence: nothing to hit there
      g.placeSoldier(g.field.center.dx, g.field.bottom - g.cell * 0.5);
      g.aimAt(g.soldierX, g.soldierY + 400);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await run(tester, 50);
      expect(shots(), 1);
      expect(g.ballCount, 1);
      expect(g.flash, greaterThan(0));
      await run(tester, 300);
      expect(g.flash, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await run(tester, 50);
      expect(shots(), 2);
      await run(tester, 300);
      // no fire button on this screen: a click on the yard shoots, and the blaster turns to it first
      expect(find.byType(FireButton), findsNothing);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      final at = Offset(g.soldierX - 250, g.soldierY + 20);
      await mouse.addPointer(location: at);
      await mouse.down(at);
      await run(tester, 50);
      await mouse.up();
      expect(shots(), 3);
      expect(g.facing, SoldierFacing.left);
      await mouse.removePointer();
      await run(tester, 300);
      // two quick presses between two frames are two shots, one after the other
      g.aimAt(g.soldierX, g.soldierY + 400);
      v.input.tap(GameAction.fire);
      await run(tester, 25);
      expect(shots(), 4);
      await run(tester, 400);
      final before = shots();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await run(tester, 1000);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      expect(shots() - before, greaterThanOrEqualTo(3));
      final held = shots();
      await run(tester, 500);
      expect(shots(), held);
      // the pool: never more paint balls than it holds
      expect(g.ballCount, lessThanOrEqualTo(14));
      expect(s.trace, isEmpty);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('on a phone the fire button shoots, and so does a tap on the yard', (tester) async {
      final s = GameSession(items: [tf(0)], settings: const GameSettings(speed: 1));
      final v = await open(tester, s, touch: true, play: false);
      final g = v.game;
      final cues = <SoldierCue>[];
      g.onCue = cues.add;
      g.placeSoldier(g.field.center.dx, g.field.bottom - g.cell * 0.5);
      g.aimAt(g.soldierX, g.soldierY + 400);
      final finger = await tester.startGesture(tester.getCenter(find.byType(FireButton)));
      await run(tester, 50);
      await finger.up();
      await run(tester, 50);
      expect(cues.where((c) => c == SoldierCue.shot), hasLength(1));
      await run(tester, 300);
      // a tap on the yard: the cadet turns to it and paints it
      await tester.tapAt(Offset(g.soldierX + 120, g.soldierY - 10));
      await run(tester, 50);
      expect(cues.where((c) => c == SoldierCue.shot), hasLength(2));
      expect(g.facing, SoldierFacing.right);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a paused round reads no input', (tester) async {
      final s = GameSession(items: [mcq(0)], settings: const GameSettings(speed: 1));
      final v = await open(tester, s);
      final g = v.game;
      final x = g.soldierX;
      s.pause();
      await tester.pump(const Duration(milliseconds: 30));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
      expect(g.soldierX, x);
      expect(g.ballCount, 0);
      s.resume();
      await tester.pump(const Duration(milliseconds: 60));
      expect(g.ballCount, 0);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('the round', () {
    testWidgets('the words come up one by one, stay their time, go and come back somewhere else', (tester) async {
      final s = GameSession(items: [mcq(0)], settings: const GameSettings(speed: 1));
      final v = await open(tester, s, size: const Size(1000, 800));
      final g = v.game;
      // out of the way, so no board has to keep off the cadet
      g.placeSoldier(g.field.left, g.field.bottom);
      await pumpUntil(tester, () => g.targets.every((t) => t.state == SoldierTargetState.live));
      expect(g.targets, hasLength(3));
      final t = g.targets.first;
      final was = Offset(t.x, t.y);
      expect(t.lifeMax, closeTo(g.wordLife, g.wordLife * 0.16));
      expect(t.life, lessThanOrEqualTo(t.lifeMax));
      // it stays about its time, then it is gone
      final left = t.life;
      await run(tester, ((left - 0.3) * 1000).round());
      expect(t.state, SoldierTargetState.live);
      await pumpUntil(tester, () => t.state == SoldierTargetState.hidden, max: 60);
      expect(t.state, SoldierTargetState.hidden);
      expect(t.shootable, isFalse);
      // and it comes back at another free spot
      await pumpUntil(tester, () => t.state == SoldierTargetState.live, max: 200);
      expect(t.state, SoldierTargetState.live);
      expect((Offset(t.x, t.y) - was).distance, greaterThan(1));
      // the boards keep off each other and inside the field
      for (final a in g.targets.where((x) => x.shown)) {
        expect(a.left, greaterThanOrEqualTo(g.field.left));
        expect(a.right, lessThanOrEqualTo(g.field.right));
        expect(a.y, lessThanOrEqualTo(g.field.bottom));
        for (final b in g.targets.where((x) => x.shown && !identical(x, a))) {
          expect(a.left < b.right && a.right > b.left && a.top < b.bottom && a.bottom > b.top, isFalse);
        }
      }
      expect(s.trace, isEmpty);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a right hit scores, a second one is a combo', (tester) async {
      final s = GameSession(items: [mcq(0), mcq(1, answer: 2)], settings: const GameSettings(speed: 1, lives: 3));
      final v = await open(tester, s);
      final g = v.game;
      final t = await shoot(tester, v);
      expect(t.state, SoldierTargetState.hit);
      expect(s.trace.single['i'], 0);
      expect(s.trace.single['a'], 1);
      expect(s.score, 1);
      expect(g.points, kSoldierHitPoints);
      expect(g.combo, 1);
      expect(g.lives, 3);
      expect(g.particleCount, greaterThan(0));
      await pumpUntil(tester, () => g.roundIndex == 1 && g.phase == SoldierPhase.play);
      await shoot(tester, v);
      expect(s.score, 2);
      expect(g.combo, 2);
      expect(g.points, kSoldierHitPoints + kSoldierHitPoints * 2);
      expect(g.hud.value.bestCombo, 2);
      // the last round: the cadet cheers, then the round is done
      await pumpUntil(tester, () => g.phase == SoldierPhase.won);
      expect(g.hud.value.outcome, SoldierOutcome.won);
      expect(s.finished, isFalse);
      await pumpUntil(tester, () => s.finished);
      expect(s.endedBy, 'done');
      expect(g.cheer, greaterThan(0.5));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(SoldierOutro), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a wrong hit costs a life, is the answer of the item and shows the right word', (tester) async {
      final s = GameSession(items: [mcq(0), mcq(1)], settings: const GameSettings(speed: 1, lives: 3));
      final v = await open(tester, s);
      final g = v.game;
      final t = await shoot(tester, v, right: false);
      expect(t.state, SoldierTargetState.dud);
      expect(s.trace.single['a'], t.option.value);
      expect(s.score, 0);
      expect(g.lives, 2);
      expect(g.combo, 0);
      expect(g.points, 0);
      expect(g.targets.singleWhere((x) => x.correct).state, SoldierTargetState.reveal);
      expect(g.hud.value.lives, 2);
      // the next question comes by itself
      await pumpUntil(tester, () => g.roundIndex == 1);
      expect(s.finished, isFalse);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a round that runs out costs a life and answers nothing', (tester) async {
      final s = GameSession(items: [mcq(0), mcq(1)], settings: const GameSettings(speed: 5, lives: 2));
      final v = await open(tester, s);
      final g = v.game;
      g.placeSoldier(g.field.left, g.field.bottom);
      expect(g.roundTime, closeTo(soldierRoundTime(1, speed: 5), 0.001));
      final cues = <SoldierCue>[];
      g.onCue = cues.add;
      await pumpUntil(tester, () => g.roundIndex == 1);
      expect(cues, contains(SoldierCue.timeout));
      expect(s.trace, isEmpty);
      expect(g.lives, 1);
      expect(g.hud.value.misses, 1);
      // the second one too: the last heart ends the round with `lives`
      await pumpUntil(tester, () => s.finished);
      expect(s.endedBy, 'lives');
      expect(g.lives, 0);
      expect(g.phase, SoldierPhase.lost);
      expect(g.hud.value.outcome, SoldierOutcome.lost);
      expect(s.trace.single, containsPair('a', 'lives'));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('no hearts set: a miss costs nothing and the round goes on', (tester) async {
      final s = GameSession(items: [mcq(0), mcq(1)], settings: const GameSettings(speed: 1));
      final v = await open(tester, s);
      final g = v.game;
      await shoot(tester, v, right: false);
      await pumpUntil(tester, () => g.roundIndex == 1 && g.phase == SoldierPhase.play);
      await shoot(tester, v, right: false);
      await pumpUntil(tester, () => s.finished);
      expect(s.endedBy, 'done');
      expect(g.hud.value.maxLives, 0);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('three right answers: the next level, its words stay a shorter time', (tester) async {
      final s = GameSession(items: [for (var i = 0; i < 4; i++) mcq(i)], settings: const GameSettings(speed: 3, lives: 3));
      final v = await open(tester, s);
      final g = v.game;
      final life1 = g.wordLife, pace1 = g.pace, time1 = g.roundTime;
      expect(g.level, 1);
      for (var i = 0; i < 3; i++) {
        await pumpUntil(tester, () => g.roundIndex == i && g.phase == SoldierPhase.play);
        await shoot(tester, v);
      }
      expect(g.level, 2);
      expect(g.hud.value.level, 2);
      await pumpUntil(tester, () => g.roundIndex == 3 && g.phase == SoldierPhase.play);
      expect(g.wordLife, lessThan(life1));
      expect(g.pace, greaterThan(pace1));
      expect(g.roundTime, lessThan(time1));
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('the boss', () {
    testWidgets('a select_all item is a boss: every right drone, then ONE answer of the picks', (tester) async {
      final s = GameSession(items: [multi(0)], settings: const GameSettings(speed: 1, lives: 3));
      final v = await open(tester, s, size: const Size(1000, 800));
      final g = v.game;
      expect(g.round!.boss && g.round!.multi, isTrue);
      expect(g.hud.value.boss && g.hud.value.multi, isTrue);
      expect(g.bossHp, 3);
      expect(g.targets.every((t) => t.flying), isTrue);
      expect(find.text('Several words are right: paint them all'), findsOneWidget);
      await shoot(tester, v);
      expect(g.bossHp, 2);
      // nothing is sent before the last right drone
      expect(s.trace, isEmpty);
      expect(g.phase, SoldierPhase.play);
      await shoot(tester, v);
      await shoot(tester, v);
      expect(g.bossHp, 0);
      expect(s.trace.single['a'], [0, 2, 4]);
      expect(s.score, 3);
      expect(g.points, kSoldierBossPoints * (1 + 2 + 3) + kSoldierBossBonus);
      await pumpUntil(tester, () => s.finished);
      expect(s.endedBy, 'done');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a wrong drone costs a life and counts against the answer', (tester) async {
      final s = GameSession(items: [multi(0)], settings: const GameSettings(speed: 1, lives: 3));
      final v = await open(tester, s, size: const Size(1000, 800));
      final g = v.game;
      final wrong = await shoot(tester, v, right: false);
      expect(wrong.state, SoldierTargetState.dud);
      expect(g.lives, 2);
      expect(s.trace, isEmpty);
      for (var i = 0; i < 3; i++) {
        await shoot(tester, v);
      }
      expect(s.trace.single['a'], ([0, 2, 4, wrong.option.value]..sort()));
      // max(0, hits - wrong) = 2 of 3
      expect(s.score, 2);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a boss whose clock runs out sends what was picked and costs a life', (tester) async {
      final s = GameSession(items: [multi(0), multi(1)], settings: const GameSettings(speed: 5, lives: 3));
      final v = await open(tester, s, size: const Size(1000, 800));
      final g = v.game;
      await shoot(tester, v);
      g.placeSoldier(g.field.left, g.field.bottom);
      await pumpUntil(tester, () => g.roundIndex == 1);
      expect(s.trace.single['a'], hasLength(1));
      expect(s.score, 1);
      expect(g.lives, 2);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the fifth question is a boss too: its words fly, one is right', (tester) async {
      final s = GameSession(items: [for (var i = 0; i < 5; i++) mcq(i)], settings: const GameSettings(speed: 1));
      final v = await open(tester, s);
      final g = v.game;
      for (var i = 0; i < 4; i++) {
        await pumpUntil(tester, () => g.roundIndex == i && g.phase == SoldierPhase.play);
        expect(g.round!.boss, isFalse);
        expect(g.targets.any((t) => t.flying), isFalse);
        await shoot(tester, v);
      }
      await pumpUntil(tester, () => g.roundIndex == 4 && g.phase == SoldierPhase.play);
      expect(g.round!.boss, isTrue);
      expect(g.round!.multi, isFalse);
      expect(g.bossHp, 1);
      await pumpUntil(tester, () => g.targets.any((t) => t.state == SoldierTargetState.live));
      // a drone moves while it is up
      final d = g.targets.firstWhere((t) => t.state == SoldierTargetState.live);
      final was = Offset(d.x, d.y);
      await run(tester, 300);
      expect((Offset(d.x, d.y) - was).distance, greaterThan(2));
      await shoot(tester, v);
      expect(g.bossHp, 0);
      expect(s.trace.last['a'], 1);
      expect(s.score, 5);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('the whole round', () {
    testWidgets('Reduce motion: no particles, no shake, boards appear at once, everything slower', (tester) async {
      final s = GameSession(items: [mcq(0), mcq(1)], settings: const GameSettings(speed: 3, lives: 3));
      final v = await open(tester, s, reduced: true);
      final g = v.game;
      expect(g.reduced, isTrue);
      expect(g.pace, closeTo(soldierPace(1, slow: true), 1e-9));
      expect(g.wordLife, closeTo(soldierWordLife(1, slow: true), 1e-9));
      expect(g.roundTime, closeTo(soldierRoundTime(1, slow: true), 1e-9));
      var rising = false;
      for (var i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 25));
        rising = rising || g.targets.any((t) => t.state == SoldierTargetState.rising || t.state == SoldierTargetState.sinking);
      }
      expect(rising, isFalse);
      await shoot(tester, v);
      expect(g.particleCount, 0);
      await pumpUntil(tester, () => g.roundIndex == 1 && g.phase == SoldierPhase.play);
      await shoot(tester, v, right: false);
      expect(g.particleCount, 0);
      expect(g.shake, 0);
      expect(g.lives, 2);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('v5 fix 17 + 18: a calm round never shakes; the game lets its painters go when it closes', (tester) async {
      final s = GameSession(items: [mcq(0), mcq(1)], settings: const GameSettings(speed: 3, lives: 3, calm: true));
      final v = await open(tester, s);
      final g = v.game;
      expect(g.quiet, isTrue);
      await shoot(tester, v, right: false);
      expect(g.lives, 2);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 25));
        expect(g.shake, 0);
      }
      // the shell's calm retry line goes away on its own
      await tester.pump(const Duration(seconds: 2));
      // the view closes the game, then Flame removes it: closing twice is safe
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
      g.close();
    });

    testWidgets('the trace is the contract\'s, the grader takes it', (tester) async {
      final items = [mcq(0), tf(1, answer: false), mcq(2, answer: 0), mcq(3), multi(4)];
      final s = GameSession(items: items, settings: const GameSettings(speed: 1, lives: 3));
      final v = await open(tester, s, size: const Size(1000, 800));
      final g = v.game;
      // right, right, wrong, right, then the boss with every right drone
      for (final (i, right, n) in const [(0, true, 1), (1, true, 1), (2, false, 1), (3, true, 1), (4, true, 3)]) {
        await pumpUntil(tester, () => g.roundIndex == i && g.phase == SoldierPhase.play);
        for (var k = 0; k < n; k++) {
          await shoot(tester, v, right: right);
        }
      }
      await pumpUntil(tester, () => s.finished);
      expect(s.endedBy, 'done');
      final trace = s.trace;
      expect([for (final e in trace) e['i']], [0, 1, 2, 3, 4]);
      expect(trace[1]['a'], 0);
      expect(trace[4]['a'], [0, 2, 4]);
      final r = gradeTrace(items, trace);
      expect(r.score, 6);
      expect(r.maxScore, 7);
      expect(s.result!.score, 6);
      expect(g.hud.value.accuracy, (6 * 100 / 7).round());
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the timer or a quit ends it from outside: the game stops and answers nothing more', (tester) async {
      final s = GameSession(items: [mcq(0), mcq(1)], settings: const GameSettings(speed: 1, lives: 3));
      final v = await open(tester, s);
      final g = v.game;
      s.finish('quit');
      await run(tester, 100);
      expect(g.phase, SoldierPhase.lost);
      expect(g.hud.value.outcome, SoldierOutcome.lost);
      final n = s.trace.length;
      v.input.tap(GameAction.fire);
      await run(tester, 200);
      expect(g.ballCount, 0);
      expect(s.trace, hasLength(n));
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('layout', () {
    testWidgets('the round with its stick and fire button fits a phone and a desktop, ar / en, large text', (tester) async {
      await expectNoLayoutErrors(tester, () {
        final s = GameSession(items: [mcq(0, options: 6), multi(1)], settings: const GameSettings(lives: 9))..start();
        return SoldierView(session: s, silent: true, touch: true);
      }, frames: 8);
      await expectNoLayoutErrors(tester, () {
        final s = GameSession(items: [multi(0)], settings: const GameSettings(lives: 3))..start();
        return SoldierView(session: s, silent: true, touch: false);
      }, frames: 8);
    });

    testWidgets('a phone on its side: the stick and the button stand beside the yard', (tester) async {
      for (final lang in ['en', 'ar']) {
        AppConfig.lang = lang;
        final s = GameSession(items: [mcq(0, options: 4)], settings: const GameSettings(lives: 3));
        final v = await open(tester, s, size: const Size(760, 360), touch: true);
        final g = v.game;
        expect(tester.takeException(), isNull);
        final stick = tester.getRect(find.byType(VirtualJoystick)), fire = tester.getRect(find.byType(FireButton));
        expect(stick.overlaps(g.field), isFalse);
        expect(fire.overlaps(g.field), isFalse);
        expect(g.rows, greaterThanOrEqualTo(3));
        expect(g.cols, greaterThanOrEqualTo(4));
        expect(g.field.left, greaterThanOrEqualTo(0));
        expect(g.field.bottom, lessThanOrEqualTo(360));
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('the panel and the end card: long text, every state', (tester) async {
      final look = SoldierLook.from(AgeTheme.build(GameAge.kids).palette,
          primary: const Color(0xFF13707E), danger: const Color(0xFFC0392B), success: const Color(0xFF2E9E5B));
      const long = 'ما الكلمة التي تكمل الجملة التالية إكمالاً صحيحاً من بين الكلمات التي تظهر في ساحة التدريب أمامك الآن؟';
      for (final hud in const [
        SoldierHud(lives: 9, maxLives: 9, points: 1234500, combo: 5, bestCombo: 12, round: 12, rounds: 30, level: 9, boss: true, multi: true, prompt: long),
        SoldierHud(lives: 1, maxLives: 3, round: 1, rounds: 1, prompt: 'x'),
        SoldierHud(round: 1, rounds: 8, prompt: long, hits: 3, misses: 1, outcome: SoldierOutcome.won),
        SoldierHud(lives: 0, maxLives: 3, points: 99999, bestCombo: 30, hits: 1, misses: 7, outcome: SoldierOutcome.lost),
      ]) {
        await expectNoLayoutErrors(tester, () => Column(children: [SoldierPanel(hud: hud, look: look), SoldierPanel(hud: hud, look: look, compact: true)]));
        await expectNoLayoutErrors(tester, () => SoldierOutro(hud: hud, look: look));
      }
    });

    testWidgets('boards stay inside the field at every size, eight options included', (tester) async {
      for (final size in const [Size(320, 640), Size(360, 760), Size(760, 360), Size(820, 1180), Size(1400, 900)]) {
        final s = GameSession(items: [multi(0), mcq(1, options: 6)], settings: const GameSettings(speed: 5));
        final v = await open(tester, s, size: size, touch: size.shortestSide < 800);
        final g = v.game;
        expect(g.field.width, greaterThan(150), reason: '$size');
        expect(g.field.height, greaterThan(110), reason: '$size');
        expect(Offset.zero & size, predicate<Rect>((r) => r.contains(g.field.topLeft) && r.contains(g.field.bottomRight - const Offset(1, 1))),
            reason: '$size');
        for (var i = 0; i < 160; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          for (final t in g.targets.where((t) => t.shown)) {
            expect(t.left, greaterThanOrEqualTo(g.field.left - 1), reason: '$size ${t.option.text}');
            expect(t.right, lessThanOrEqualTo(g.field.right + 1), reason: '$size ${t.option.text}');
            expect(t.y, lessThanOrEqualTo(g.field.bottom + 1), reason: '$size ${t.option.text}');
            expect(t.top, greaterThanOrEqualTo(0), reason: '$size ${t.option.text}');
          }
        }
        expect(tester.takeException(), isNull, reason: '$size');
        await tester.pumpWidget(const SizedBox());
      }
    });
  });
}
