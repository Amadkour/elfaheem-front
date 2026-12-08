// Learning hubs E2: Jump Runner. The steps and the road (pure), the sacred lock, the jump (tap, hold, double, coyote,
// buffer, duck, islands) by keys and by finger, a right sign, a wrong one, a sign run past, an obstacle, the lesson,
// classify and sequence against the contract's grader, the direction, pause, Reduce motion, the screen reader's round,
// the frame budget and the layout harness.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/game_grade.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/core/game_template.dart';
import 'package:flutter_education_app/features/games/templates/jump_runner/jump_runner.dart';
import 'package:flutter_education_app/features/games/templates/jump_runner/jump_runner_game.dart';
import 'package:flutter_education_app/features/games/templates/jump_runner/jump_runner_round.dart';
import 'package:flutter_education_app/features/games/templates/jump_runner/jump_runner_view.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

GameItem mcq(int n, {int answer = 1, int options = 3, bool sacred = false, String? source}) => GameItem(
      n: n,
      type: ItemType.mcq,
      sacred: sacred,
      sourceKind: source,
      prompt: const GameText('ما عاصمة مصر؟', 'Capital of Egypt?'),
      explain: const GameText('مقر الحكومة', 'The seat of the government'),
      body: {
        'options': [for (var i = 0; i < options; i++) {'text': const ['Alexandria', 'Cairo', 'Giza', 'Luxor', 'Aswan', 'Suez'][i]}],
        'answer': answer,
        'show': [for (var i = 0; i < options; i++) i],
      },
    );

GameItem tf(int n, {bool answer = true}) =>
    GameItem(n: n, type: ItemType.trueFalse, prompt: const GameText('الشمس نجم', 'The Sun is a star'), body: {'answer': answer});

GameItem sort(int n, {bool cases = false}) => GameItem(
      n: n,
      type: ItemType.classify,
      prompt: const GameText('كتبَ الطالبُ الدرسَ', 'The student wrote the lesson'),
      body: {
        'buckets': [
          {'key': 'verb', 'label': {'ar': 'فعل', 'en': 'verb'}},
          {'key': 'noun', 'label': {'ar': 'اسم', 'en': 'noun'}},
          {'key': 'particle', 'label': {'ar': 'حرف', 'en': 'particle'}},
        ],
        if (cases)
          'cases': [
            {'key': 'raf', 'label': {'ar': 'مرفوع', 'en': 'nominative'}},
            {'key': 'nasb', 'label': {'ar': 'منصوب', 'en': 'accusative'}},
          ],
        'tokens': [
          {'text': 'كتبَ', 'bucket': 'verb'},
          {'text': 'الطالبُ', 'bucket': 'noun', if (cases) 'case': 'raf'},
          {'text': 'الدرسَ', 'bucket': 'noun', if (cases) 'case': 'nasb'},
        ],
      },
    );

/// "in" is there twice: the two are interchangeable.
GameItem order(int n) => GameItem(
      n: n,
      type: ItemType.sequence,
      prompt: const GameText('رتّب الجملة', 'Put the sentence in order'),
      body: const {
        'mode': 'order',
        'unit': 'word',
        'tokens': ['in', 'the', 'house', 'in', 'town'],
        'blanks': [0, 1, 2, 3, 4],
        'eq': [0, 1, 2, 0, 4],
        'extra': ['sea'],
        'show': [5, 4, 3, 2, 1, 0],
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

Future<void> pumpUntil(WidgetTester tester, bool Function() done, {int max = 4000, int ms = 25}) async {
  for (var i = 0; i < max && !done(); i++) {
    await tester.pump(Duration(milliseconds: ms));
  }
  expect(done(), isTrue, reason: 'the state was never reached');
}

Future<void> run(WidgetTester tester, int ms, {int step = 10}) async {
  for (var t = 0; t < ms; t += step) {
    await tester.pump(Duration(milliseconds: step));
  }
}

Future<JumpRunnerViewState> open(WidgetTester tester, GameSession s, {Size size = const Size(390, 800), bool reduced = false, bool reader = false}) async {
  sizeView(tester, size);
  Widget page = JumpRunnerView(session: s, silent: true, touch: false);
  if (reduced || reader) page = MediaQuery(data: MediaQueryData(size: size, disableAnimations: reduced, accessibleNavigation: reader), child: page);
  await tester.pumpWidget(layoutHost(page, scale: 1));
  s.start();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));
  return tester.state<JumpRunnerViewState>(find.byType(JumpRunnerView));
}

/// Plays until [stop]: the owl runs to what [want] says, by itself.
Future<void> bot(WidgetTester tester, JumpRunnerGame g, bool Function(RunOption o) want, bool Function() stop, {int ms = 25}) => pumpUntil(tester, () {
      final o = g.hud.value.options;
      if (o.isNotEmpty) g.chase(o.where(want).firstOrNull?.value ?? -1);
      return stop();
    }, max: 12000, ms: ms);

/// The highest the feet get while [press] plays out.
Future<double> apex(WidgetTester tester, JumpRunnerGame g, Future<void> Function() press) async {
  await pumpUntil(tester, () => g.grounded && g.support == 0 && !g.stumbling);
  var top = 0.0;
  await press();
  for (var i = 0; i < 250; i++) {
    top = math.max(top, g.height);
    await tester.pump(const Duration(milliseconds: 8));
    if (g.grounded) break;
  }
  expect(g.grounded, isTrue);
  return top;
}

void main() {
  setUpAll(() {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    translation.addAll(jsonDecode(File('docs/hubs/strings/new_e2.json').readAsStringSync()) as Map<String, dynamic>);
  });
  setUp(() => AppConfig.lang = 'en');

  List<RunStep> plan(List<GameItem> items) => planRunSteps(items, lang: 'en', yes: 'True', no: 'False');

  group('the template', () {
    test('plays the four item types, never sacred text', () {
      const t = JumpRunnerTemplate();
      expect(t.key, 'jump_runner');
      expect(t.accepts, {ItemType.mcq, ItemType.trueFalse, ItemType.classify, ItemType.sequence});
      expect(t.kinds, {MechanicKind.choose, MechanicKind.classify, MechanicKind.sequence});
      expect(t.sacredAllowed, isFalse);
      expect(t.locks(GameSession(items: [mcq(0)])), isFalse);
      expect(t.locks(GameSession(items: [mcq(0)], sacred: true)), isTrue);
      expect(t.locks(GameSession(items: [mcq(0), mcq(1, source: 'quran')])), isTrue);
      expect(t.locks(GameSession(items: [mcq(0, source: 'hadith')])), isTrue);
      // and the planner never makes a step of it, whoever calls it
      expect(plan([mcq(0, source: 'quran'), mcq(1, source: 'hadith'), mcq(2, sacred: true)]), isEmpty);
    });

    testWidgets('a sacred draw gets the lock; another draw loads the deferred game', (tester) async {
      sizeView(tester, const Size(390, 800));
      await tester.pumpWidget(layoutHost(const JumpRunnerTemplate(silent: true).play(GameSession(items: [mcq(0, source: 'quran')]))));
      await tester.pump();
      expect(find.byType(SacredLocked), findsOneWidget);
      await tester.pumpWidget(layoutHost(const JumpRunnerTemplate(silent: true).play(GameSession(items: [mcq(0)]))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(JumpRunnerView), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    test('every string of the game has both languages', () {
      final mine = jsonDecode(File('docs/hubs/strings/new_e2.json').readAsStringSync()) as Map<String, dynamic>;
      final used = RegExp(r"'(hub_run_\w+)'").allMatches(File('lib/features/games/templates/jump_runner/jump_runner_view.dart').readAsStringSync()).map((m) => m.group(1)!).toSet();
      expect(used.difference(mine.keys.toSet()), isEmpty);
      expect(mine.keys.toSet().difference(used), isEmpty);
      for (final e in mine.values) {
        expect((e as Map)['ar'], isNotEmpty);
        expect(e['en'], isNotEmpty);
      }
    });
  });

  group('the steps (pure)', () {
    test('a question keeps its options; true / false reports 1 / 0', () {
      final w = plan([mcq(0), tf(1, answer: false)]);
      expect([for (final o in w[0].options) (o.value, o.correct)], [(0, false), (1, true), (2, false)]);
      expect([for (final o in w[1].options) (o.value, o.correct)], [(1, false), (0, true)]);
      expect(w[0].answerOf(w[0].right), 1);
      expect(w[0].first && w[0].last, isTrue);
    });

    test('classify asks for one word at a time, then for its case with the word\'s own bucket', () {
      final w = plan([sort(0, cases: true)]);
      expect([for (final x in w) (x.focus, x.right.text)],
          [('كتبَ', 'verb'), ('الطالبُ', 'noun'), ('الدرسَ', 'noun'), ('الطالبُ', 'nominative'), ('الدرسَ', 'accusative')]);
      expect(w[1].answerOf(w[1].right), [1, 1]);
      expect(w[3].answerOf(w[3].right), [1, 1, 0]);
      expect([for (final x in w) x.first], [true, false, false, false, false]);
      expect(w.last.last, isTrue);
    });

    test('more than three groups: the right one and two others', () {
      final w = plan([
        GameItem(n: 0, type: ItemType.classify, body: {
          'buckets': [for (var i = 0; i < 6; i++) {'key': 'k$i', 'label': {'ar': 'م$i', 'en': 'g$i'}}],
          'tokens': [for (var i = 0; i < 12; i++) {'text': 'w$i', 'bucket': 'k${i % 6}'}],
        }),
      ]);
      expect(w, hasLength(12));
      for (final x in w) {
        expect(x.options.map((o) => o.value).toSet(), hasLength(3));
        expect(x.options.where((o) => o.correct), hasLength(1));
        expect(x.right.text, 'g${x.unit % 6}');
      }
    });

    test('a sequence: one step per empty place, the next word against others, an equal word never as a wrong one', () {
      final w = plan([tf(0), order(1)]).skip(1).toList();
      expect(w, hasLength(5));
      for (var i = 0; i < 5; i++) {
        expect(w[i].unit, i);
        expect(w[i].options.where((o) => o.correct), hasLength(1));
        expect(w[i].options.length, greaterThanOrEqualTo(2));
        expect(w[i].options.map((o) => o.text).toSet(), hasLength(w[i].options.length), reason: 'no word twice');
        expect(w[i].answerOf(w[i].right), [i, i]);
        expect(w[i].blanks, {for (var k = i; k < 5; k++) k});
      }
    });

    test('only the empty places are asked for (next_word)', () {
      final w = plan([
        const GameItem(n: 0, type: ItemType.sequence, body: {
          'mode': 'next_word', 'tokens': ['a', 'b', 'c', 'd'], 'blanks': [2, 3], 'eq': [0, 1, 2, 3], 'extra': ['x', 'y'], 'show': [4, 3, 2, 5],
        }),
      ]);
      expect([for (final x in w) x.unit], [2, 3]);
      expect(w.first.options.map((o) => o.text), isNot(contains('a')));
    });

    test('a broken item is skipped, and a long one never loses its right answer', () {
      expect(runPlays(mcq(0, answer: 7)), isFalse);
      expect(runPlays(const GameItem(n: 0, type: ItemType.classify, body: {'tokens': [], 'buckets': []})), isFalse);
      expect(runPlays(const GameItem(n: 0, type: ItemType.sequence, body: {'tokens': ['a', 'b'], 'blanks': [5]})), isFalse);
      expect(runPlays(const GameItem(n: 0, type: ItemType.pair, body: {'pairs': []})), isFalse);
      final long = plan([
        GameItem(n: 0, type: ItemType.mcq, body: {
          'options': [for (var i = 0; i < 20; i++) {'text': 'o$i'}],
          'answer': 19,
        }),
      ]).single;
      expect(long.options, hasLength(kRunMaxOptions));
      expect(long.right.value, 19);
    });

    test('the gates: two signs while more are left, so a height is free', () {
      expect([for (var n = 1; n <= 6; n++) splitGates(n)], [[1], [2], [3], [2, 2], [2, 3], [2, 2, 2]]);
    });

    test('the round gets faster and richer; a combo raises the speed; Reduce motion is slower', () {
      for (var i = 0; i < 8; i++) {
        expect(runPace(i + 1), greaterThanOrEqualTo(runPace(i)));
        expect(runTier(i + 1), greaterThanOrEqualTo(runTier(i)));
      }
      expect(runPace(2, combo: 4), greaterThan(runPace(2)));
      expect(runPace(0, speed: 5), greaterThan(runPace(0, speed: 1)));
      expect(runPace(0, slow: true), lessThan(runPace(0)));
      expect(runPace(99, combo: 99, speed: 5), lessThanOrEqualTo(1.6));
      expect([for (final c in [0, 1, 3, 9]) runMultiplier(c)], [1, 1, 3, 5]);
      expect(runHold(const [RunOption(0, 'a long Arabic answer', correct: true)]), greaterThan(runHold(const [RunOption(0, 'a', correct: true)])));
    });

    test('the road is always fair: room for a jump, a landing and the next decision', () {
      final step = plan([mcq(0)]).single;
      final seen = <RunThing>{};
      for (var seed = 0; seed < 60; seed++) {
        for (var i = 0; i < 10; i++) {
          final p = planSection(i, step, math.Random(seed)).pieces;
          seen.addAll(p.map((x) => x.thing));
          for (var k = 1; k < p.length; k++) {
            expect(p[k].at - p[k - 1].at, greaterThanOrEqualTo(kRunGap));
          }
        }
      }
      expect(seen, RunThing.values.toSet());
    });
  });

  group('the jump', () {
    testWidgets('a tap just reaches the first island, a hold goes higher, two presses reach the second', (tester) async {
      final v = await open(tester, GameSession(items: [mcq(0)]));
      final g = v.game;
      final tap = await apex(tester, g, () => tester.sendKeyEvent(LogicalKeyboardKey.space));
      expect(tap, inInclusiveRange(1.0, 1.2));
      final held = await apex(tester, g, () => tester.sendKeyDownEvent(LogicalKeyboardKey.space));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      expect(held, inInclusiveRange(1.3, 1.45));
      final twice = await apex(tester, g, () async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
        await run(tester, 340);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
        expect(g.jumps, 2);
      });
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
      expect(twice, greaterThan(2.3));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a press just before the landing is kept; a third one in the air is not a jump', (tester) async {
      final v = await open(tester, GameSession(items: [mcq(0)]));
      final g = v.game;
      g
        ..jump()
        ..releaseJump();
      await run(tester, 150);
      g
        ..jump()
        ..releaseJump();
      await pumpUntil(tester, () => g.height > 1.4, ms: 5);
      await pumpUntil(tester, () => g.height < 0.45, ms: 5);
      g
        ..jump()
        ..releaseJump();
      expect(g.jumps, 2);
      var again = false;
      for (var i = 0; i < 20 && !again; i++) {
        await tester.pump(const Duration(milliseconds: 8));
        again = g.jumps == 1;
      }
      expect(again, isTrue, reason: 'the kept press jumps on the landing');
      await run(tester, 80);
      expect(g.height, greaterThan(0.3));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('coyote time: a press just after the edge of an island is still the first jump', (tester) async {
      final v = await open(tester, GameSession(items: [mcq(0), mcq(1)]));
      final g = v.game;
      await bot(tester, g, (o) => g.signs.any((x) => x.option == o && x.lane == 1), () => g.support == 1, ms: 8);
      await pumpUntil(tester, () => !g.grounded, ms: 8);
      if (g.phase == RunPhase.lesson) {
        fail('the sign of the first island was expected to be right with this seed');
      }
      g.jump();
      expect(g.jumps, 1, reason: 'the wings are still to come');
      expect(g.grounded, isFalse);
      g.releaseJump();
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('down ducks on the road, as long as it is held, and slams down from the air', (tester) async {
      final v = await open(tester, GameSession(items: [mcq(0)]));
      final g = v.game;
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
      await run(tester, 900);
      expect(g.ducking, isTrue);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
      await run(tester, 120);
      expect(g.ducking, isFalse);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await run(tester, 300);
      expect(g.height, greaterThan(1));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyS);
      await run(tester, 120);
      expect(g.grounded, isTrue);
      expect(g.ducking, isTrue);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a finger: a tap jumps, a swipe down ducks without a hop', (tester) async {
      final v = await open(tester, GameSession(items: [mcq(0)]));
      final g = v.game;
      await tester.tapAt(const Offset(200, 600));
      await run(tester, 60);
      expect(g.height, greaterThan(0.2));
      await pumpUntil(tester, () => g.grounded);
      final f = await tester.startGesture(const Offset(200, 500));
      await tester.pump(const Duration(milliseconds: 16));
      await f.moveBy(const Offset(0, 24));
      await tester.pump(const Duration(milliseconds: 16));
      expect(g.ducking, isTrue);
      expect(g.height, 0);
      await run(tester, 800);
      expect(g.ducking, isTrue, reason: 'held');
      await f.up();
      await run(tester, 120);
      expect(g.ducking, isFalse);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('play', () {
    testWidgets('a right sign scores, the combo grows and raises the speed; the round ends done', (tester) async {
      GameSession? done;
      final s = GameSession(items: [for (var i = 0; i < 4; i++) mcq(i, options: 3 + i % 2)], onFinished: (x) => done = x);
      final v = await open(tester, s);
      final g = v.game;
      final slow = g.cruise;
      await bot(tester, g, (o) => o.correct, () => g.combo == 1);
      expect(g.points, greaterThanOrEqualTo(kRunPoints));
      await run(tester, 100);
      expect(g.particleCount, greaterThan(0));
      await bot(tester, g, (o) => o.correct, () => g.combo == 3);
      expect(g.cruise, greaterThan(slow * 1.15));
      expect(g.hud.value.hot, isTrue);
      await bot(tester, g, (o) => o.correct, () => g.phase == RunPhase.finale);
      // the graded time is over before the coin rain
      final graded = s.trace.last['ms'];
      await pumpUntil(tester, () => done != null);
      expect(done!.endedBy, 'done');
      expect(done!.result!.score, 4);
      expect(done!.result!.durationMs, graded);
      expect(g.coins, greaterThan(0));
      expect(g.lives, 3);
      expect(find.byType(JumpRunnerOutro), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a wrong sign: a stumble that runs on, a life, and the right answer with why, until a press', (tester) async {
      final s = GameSession(items: [mcq(0), mcq(1)], settings: const GameSettings(lives: 3, penalty: 'lives'));
      final v = await open(tester, s);
      final g = v.game;
      await bot(tester, g, (o) => !o.correct, () => g.phase == RunPhase.lesson);
      expect(g.lives, 2);
      expect(s.lives, 2);
      expect(g.combo, 0);
      expect(g.stumbling, isTrue);
      var least = g.speed;
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        least = math.min(least, g.speed);
      }
      expect(least, greaterThan(0), reason: 'never a hard stop');
      expect(find.byType(JumpRunnerLesson), findsOneWidget);
      expect(find.text('Cairo'), findsOneWidget);
      expect(find.text('The seat of the government'), findsOneWidget);
      expect(g.signs.singleWhere((x) => x.option.correct).state, RunSignState.reveal);
      await pumpUntil(tester, () => g.grounded);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await run(tester, 60);
      expect(g.stepIndex, 1);
      expect(g.grounded, isTrue, reason: 'the press went on, it did not jump');
      expect(find.byType(JumpRunnerLesson), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a sign run past comes once more for free; the second time it costs a life and is shown', (tester) async {
      // four answers: two gates, each with a free height
      final s = GameSession(items: [mcq(0, options: 4), mcq(1)]);
      final v = await open(tester, s);
      final g = v.game;
      expect([for (final x in g.gates) x.signs.length], [2, 2]);
      await bot(tester, g, (_) => false, () => g.attempt == 2);
      expect(g.lives, 3);
      expect(s.trace, isEmpty);
      await bot(tester, g, (_) => false, () => g.phase == RunPhase.lesson);
      expect(g.lives, 2);
      expect(s.trace, isEmpty);
      expect(g.hud.value.message!.said, RunSaid.missed);
      expect(g.hud.value.message!.answer, 'Cairo');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('an obstacle costs the rhythm, not a life', (tester) async {
      final s = GameSession(items: [mcq(0), mcq(1)]);
      final v = await open(tester, s);
      final g = v.game;
      await pumpUntil(tester, () => g.stumbling);
      expect(g.phase, RunPhase.road);
      expect(g.lives, 3);
      expect(s.trace, isEmpty);
      await run(tester, 1200);
      expect(g.stumbling, isFalse);
      expect(g.speed, greaterThan(g.cruise * 0.8));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('classify with cases: a clean round is full marks by the contract\'s grader', (tester) async {
      GameSession? done;
      final item = sort(0, cases: true);
      final s = GameSession(items: [item, tf(1)], onFinished: (x) => done = x);
      final v = await open(tester, s);
      await bot(tester, v.game, (o) => o.correct, () => done != null);
      expect(done!.result!.score, item.max + 1);
      expect(gradeTrace(s.items, s.trace).score, item.max + 1);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('sequence: the words in order fill the card; a clean round is full marks', (tester) async {
      GameSession? done;
      final s = GameSession(items: [order(0)], onFinished: (x) => done = x);
      final v = await open(tester, s);
      final g = v.game;
      await bot(tester, g, (o) => o.correct, () => g.hud.value.place == 2);
      await tester.pump();
      expect(find.descendant(of: find.byType(JumpRunnerSentence), matching: find.byType(Text)), findsNWidgets(2));
      await bot(tester, g, (o) => o.correct, () => done != null);
      expect(done!.result!.score, 5);
      expect(gradeTrace(s.items, s.trace).score, 5);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('sequence: a wrong word does not stop the run; the right one is said and put in its place', (tester) async {
      final s = GameSession(items: [order(0)]);
      final v = await open(tester, s);
      final g = v.game;
      await bot(tester, g, (o) => !o.correct, () => s.trace.isNotEmpty);
      expect(g.phase, RunPhase.outro);
      expect(g.lives, 2);
      expect(g.hud.value.message!.said, RunSaid.fix);
      expect(g.hud.value.message!.answer, 'in');
      expect(g.hud.value.blanks, isNot(contains(0)));
      await pumpUntil(tester, () => g.stepIndex == 1);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the last life ends the round after its lesson', (tester) async {
      GameSession? done;
      final s = GameSession(items: [order(0)], settings: const GameSettings(lives: 1, penalty: 'lives'), onFinished: (x) => done = x);
      final v = await open(tester, s);
      await bot(tester, v.game, (o) => !o.correct, () => v.game.phase == RunPhase.lesson);
      await pumpUntil(tester, () => done != null);
      expect(done!.endedBy, 'lives');
      await tester.pumpWidget(const SizedBox());
    });
  });

  testWidgets('Arabic runs to the left, English to the right', (tester) async {
    for (final (lang, left) in const [('ar', true), ('en', false)]) {
      AppConfig.lang = lang;
      final v = await open(tester, GameSession(items: [mcq(0)]));
      final g = v.game;
      expect(g.rtl, left);
      final owl = g.sx(g.owlX), ahead = g.sx(g.owlX + 100);
      expect(ahead < owl, left);
      expect(owl > 195, left, reason: 'the open side is in front of it');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the signs wait in full view before they come', (tester) async {
    for (final size in const [Size(320, 640), Size(390, 844), Size(780, 360), Size(1360, 850)]) {
      final v = await open(tester, GameSession(items: [mcq(0)]), size: size);
      final g = v.game;
      await bot(tester, g, (o) => o.correct, () => g.gate?.state == RunGateState.hold);
      for (final s in g.gate!.signs) {
        expect(g.gate!.x + s.w, lessThanOrEqualTo(size.width), reason: '$size');
        expect(g.groundY - g.signBottom(s) - s.h, greaterThanOrEqualTo(g.field.top), reason: '$size');
      }
      expect(g.gate!.front, greaterThan(g.owlX), reason: 'the island is not over the owl yet');
      var held = 0;
      while (g.gate!.state == RunGateState.hold) {
        await tester.pump(const Duration(milliseconds: 20));
        held += 20;
      }
      expect(held, greaterThan(900), reason: '$size');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('pause holds everything; resume goes on from there', (tester) async {
    final s = GameSession(items: [mcq(0)]);
    final v = await open(tester, s);
    final g = v.game;
    await pumpUntil(tester, () => g.nextThing != null && g.nextThing!.$1 < 250);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await run(tester, 500);
    expect(s.paused, isTrue);
    final at = g.nextThing!.$1;
    await run(tester, 1000);
    expect(g.nextThing!.$1, at);
    s.resume();
    await run(tester, 100);
    expect(g.nextThing!.$1, lessThan(at));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Reduce motion: a whole round with the keys alone, nothing decorative moves', (tester) async {
    GameSession? done;
    final s = GameSession(items: [mcq(0), tf(1), order(2)], onFinished: (x) => done = x);
    final v = await open(tester, s, reduced: true);
    final g = v.game;
    var up = false;
    var down = 0;
    for (var i = 0; i < 12000 && done == null; i++) {
      // a player's hands: Space over what stands, the down arrow under what hangs, Space once or twice to the right sign
      final n = g.nextThing, gate = g.gate;
      var jump = false, low = false;
      if (n != null && n.$1 > 0) {
        if (n.$2.duck) {
          low = n.$1 < g.lane * 0.8 + g.speed * 0.12;
        } else {
          jump = g.grounded && n.$1 < g.lane * 0.36 + g.speed * 0.2;
        }
      }
      if (gate != null && gate.state == RunGateState.come) {
        final want = gate.signs.where((x) => x.option.correct).firstOrNull?.lane ?? gate.free ?? 0;
        final left = (gate.x - g.owlX) / g.speed;
        if (left > 0 && want > 0) {
          if (g.grounded && g.support < want) jump = left < (want == 2 && g.support == 0 ? 0.95 : 0.56);
          if (!g.grounded && want == 2 && g.jumps == 1 && g.height > 1.3) jump = true;
        }
      }
      if (up && (g.grounded || jump)) {
        await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
        up = false;
      }
      if (jump) {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
        up = true;
      }
      if (low && down == 0) {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
        down = 45;
      } else if (down > 0 && --down == 0) {
        await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
      }
      await tester.pump(const Duration(milliseconds: 16));
      expect(g.particleCount, 0);
      expect(g.squash, 0);
      expect(g.phase, isNot(RunPhase.finale));
    }
    expect(done!.endedBy, 'done');
    expect(done!.result!.score, 7);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a screen reader\'s round: the signs wait for the choice, the owl runs to it by itself', (tester) async {
    final s = GameSession(items: [mcq(0), tf(1)]);
    final v = await open(tester, s, reader: true);
    final g = v.game;
    expect([for (final o in g.hud.value.options) o.text], ['Alexandria', 'Cairo', 'Giza']);
    for (var i = 0; i < 300; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      expect(g.stumbling, isFalse);
    }
    expect(g.gate!.state, RunGateState.hold);
    expect(s.trace, isEmpty);
    g.chase(1);
    await pumpUntil(tester, () => s.trace.isNotEmpty);
    expect(s.trace.single['a'], 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a window that changes its size keeps the round', (tester) async {
    final s = GameSession(items: [mcq(0)]);
    final v = await open(tester, s);
    final g = v.game;
    await bot(tester, g, (o) => o.correct, () => g.gate?.state == RunGateState.hold);
    tester.view.physicalSize = const Size(800, 390);
    await run(tester, 100);
    expect(g.signs.every((x) => x.state == RunSignState.up), isTrue);
    await bot(tester, g, (o) => o.correct, () => s.trace.isNotEmpty);
    expect(s.trace.single['a'], 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the frame budget: 600 ticks of the richest road', (tester) async {
    final s = GameSession(items: [for (var i = 0; i < 12; i++) mcq(i, options: 4)], settings: const GameSettings(speed: 5));
    final v = await open(tester, s, size: const Size(1360, 850));
    final g = v.game;
    await bot(tester, g, (o) => o.correct, () => g.stepIndex == 7);
    expect(g.children.length, lessThanOrEqualTo(2), reason: 'Flame\'s own world and camera only');
    final clock = Stopwatch();
    var most = 0;
    for (var i = 0; i < 600; i++) {
      if (g.hud.value.options.isNotEmpty) g.chase(g.hud.value.options.firstWhere((o) => o.correct).value);
      clock.start();
      g.update(1 / 60);
      clock.stop();
      if (g.liveEntities > most) most = g.liveEntities;
    }
    debugPrint('mean update ${(clock.elapsedMicroseconds / 600).toStringAsFixed(0)} µs, most entities $most');
    expect(most, lessThanOrEqualTo(60));
    expect(clock.elapsedMicroseconds / 600, lessThan(2000), reason: 'mean update time, µs');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('no layout errors: the round, a lesson, the end', (tester) async {
    const sentence = ['كتبَ', 'الطالبُ', 'المجتهدُ', 'الدرسَ', 'الطويلَ', 'في', 'الفصلِ', 'الواسعِ', 'ثم', 'عادَ', 'إلى', 'البيتِ', 'مسرورًا'];
    RunHud hud(RunMode m, {RunOutcome? outcome}) => RunHud(
          lives: 2, points: 12450, coins: 128, combo: 5, bestCombo: 12, step: 3, steps: 9, mode: m, gate: 2, gates: 3, hits: 9, tries: 11, outcome: outcome,
          focus: 'المستشفياتُ', words: sentence, blanks: const {6, 7, 8, 9, 10, 11, 12}, place: 6,
          prompt: 'اقرأ الجملة ثم اعبر لافتة ما يناسب المطلوب منها: كتبَ الطالبُ المجتهدُ الدرسَ الطويلَ في الفصلِ الواسعِ',
        );
    await expectNoLayoutErrors(tester, () => JumpRunnerView(session: GameSession(items: [sort(0, cases: true), mcq(1)])..start(), silent: true, touch: true), frames: 60);
    for (final m in RunMode.values) {
      await expectNoLayoutErrors(tester, () => Builder(builder: (context) {
            final look = runLookOf(context, AgeTheme.build(GameAge.kids));
            return SingleChildScrollView(
              child: Column(children: [
                JumpRunnerCard(hud: hud(m), look: look),
                JumpRunnerCard(hud: hud(m), look: look, compact: true),
                JumpRunnerLesson(
                    look: look,
                    message: const RunMessage(RunSaid.wrong,
                        word: 'المستشفيات الجامعية الكبرى', answer: 'الإسكندرية عروس البحر المتوسط', explain: 'شرح طويل يوضح لماذا هذه هي الإجابة الصحيحة ولماذا لا تصح الإجابات الأخرى في هذا السياق')),
                JumpRunnerOutro(hud: hud(m, outcome: RunOutcome.lost), look: look),
              ]),
            );
          }));
    }
  });
}
