// Learning hubs E3: the three quick games. True or False (the stack's weight, the swipe, the buttons, the keys, a miss that
// comes back, the calm way out of a sacred card), Quiz Rush (the clock that is given back, the last seconds, the lesson, the
// session on its own clock), Memory Match (the fair grading, the two backs, the peek), and for all three: pause, Reduce
// motion, the screen reader, the lives, the frame budget and the layout harness.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/game_grade.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/core/game_template.dart';
import 'package:flutter_education_app/features/games/templates/memory_match/memory_match.dart';
import 'package:flutter_education_app/features/games/templates/memory_match/memory_match_game.dart';
import 'package:flutter_education_app/features/games/templates/memory_match/memory_match_view.dart';
import 'package:flutter_education_app/features/games/templates/quick_kit/quick_kit.dart';
import 'package:flutter_education_app/features/games/templates/quiz_rush/quiz_rush.dart';
import 'package:flutter_education_app/features/games/templates/quiz_rush/quiz_rush_game.dart';
import 'package:flutter_education_app/features/games/templates/quiz_rush/quiz_rush_view.dart';
import 'package:flutter_education_app/features/games/templates/tf_swipe/tf_swipe.dart';
import 'package:flutter_education_app/features/games/templates/tf_swipe/tf_swipe_game.dart';
import 'package:flutter_education_app/features/games/templates/tf_swipe/tf_swipe_view.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

const String _longAr = 'يتأثر وصول الضوء إلى سطح الأرض بزاوية سقوط الأشعة وبطول النهار، ولذلك تختلف الفصول بين نصفي الكرة الأرضية';

GameItem tf(int n, {bool answer = true, bool sacred = false, String? source, String ar = 'الشمس نجم', String en = 'The Sun is a star'}) => GameItem(
    n: n, type: ItemType.trueFalse, sacred: sacred, sourceKind: source, prompt: GameText(ar, en), explain: const GameText('لأنها تُنتج ضوءها', 'It makes its own light'), body: {'answer': answer});

GameItem mcq(int n, {int answer = 1, int options = 4, bool sacred = false, Map<String, dynamic> more = const {}}) => GameItem(
      n: n,
      type: ItemType.mcq,
      sacred: sacred,
      prompt: GameText('ما عاصمة مصر؟ $n', 'Capital of Egypt? $n'),
      explain: const GameText('مقر الحكومة', 'The seat of the government'),
      body: {
        'options': [for (var i = 0; i < options; i++) {'text': const ['Alexandria', 'Cairo', 'Giza', 'Luxor', 'Aswan', 'Suez'][i]}],
        'answer': answer,
        'show': [for (var i = options - 1; i >= 0; i--) i],
        ...more,
      },
    );

GameItem pair(int n, {int pairs = 3, bool sacred = false, bool explain = false, String tail = ''}) => GameItem(
      n: n,
      type: ItemType.pair,
      sacred: sacred,
      prompt: const GameText('صل كل دولة بعاصمتها', 'Match the country and its capital'),
      explain: explain ? const GameText('لكل دولة عاصمة', 'Every country has a capital') : const GameText(null, null),
      body: {
        'pairs': [for (var i = 0; i < pairs; i++) {'a': 'a$i$tail', 'b': 'b$i$tail'}],
        'show_a': [for (var i = 0; i < pairs; i++) i],
        'show_b': [for (var i = 0; i < pairs; i++) i],
      },
    );

const _timed = GameSettings(timerS: 60);
const _hearts = GameSettings(lives: 1, penalty: 'lives');

Future<void> run(WidgetTester t, int ms, {int step = 25}) async {
  for (var i = 0; i < ms; i += step) {
    await t.pump(Duration(milliseconds: step));
  }
}

Future<void> until(WidgetTester t, bool Function() done, {int max = 1200}) async {
  for (var i = 0; i < max && !done(); i++) {
    await t.pump(const Duration(milliseconds: 25));
  }
  expect(done(), isTrue, reason: 'the state was never reached');
}

Future<void> open(WidgetTester t, Widget view, GameSession s, {Size size = const Size(390, 844), bool reduced = false, bool reader = false}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(() {
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
  });
  Widget page = view;
  if (reduced || reader) page = MediaQuery(data: MediaQueryData(size: size, disableAnimations: reduced, accessibleNavigation: reader), child: view);
  await t.pumpWidget(layoutHost(page, scale: 1));
  s.start();
  await run(t, 300);
}

Future<TfSwipeGame> swipe(WidgetTester t, GameSession s, {bool reduced = false, bool reader = false, Size size = const Size(390, 844)}) async {
  await open(t, TfSwipeView(session: s, silent: true), s, reduced: reduced, reader: reader, size: size);
  return t.state<TfSwipeViewState>(find.byType(TfSwipeView)).game;
}

Future<QuizRushGame> rush(WidgetTester t, GameSession s, {bool reduced = false, bool reader = false}) async {
  await open(t, QuizRushView(session: s, silent: true), s, reduced: reduced, reader: reader);
  return t.state<QuizRushViewState>(find.byType(QuizRushView)).game;
}

Future<MemoryMatchGame> memory(WidgetTester t, GameSession s, {bool reduced = false, bool reader = false, bool play = true}) async {
  await open(t, MemoryMatchView(session: s, silent: true), s, reduced: reduced, reader: reader);
  final g = t.state<MemoryMatchViewState>(find.byType(MemoryMatchView)).game;
  if (play) await until(t, () => g.phase == MemoPhase.play && g.cards.every((c) => c.face == 0));
  return g;
}

/// The place of side a (or b) of [pair].
int at(MemoryMatchGame g, int pair, {required bool a}) => g.cards.indexWhere((c) => c.pair == pair && c.first == a);

Finder card(MemoryMatchGame g, int i) => find.byKey(ValueKey('memo.${g.board}.$i'));

void main() {
  setUpAll(() {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    translation.addAll(jsonDecode(File('docs/hubs/strings/new_e3.json').readAsStringSync()) as Map<String, dynamic>);
  });
  setUp(() => AppConfig.lang = 'en');

  group('the templates', () {
    test('keys, types and kinds as the server\'s HUB_TEMPLATES', () {
      const all = <GameTemplate>[TfSwipeTemplate(), QuizRushTemplate(), MemoryMatchTemplate()];
      expect([for (final t in all) t.key], ['tf_swipe', 'quiz_rush', 'memory_match']);
      expect(all[0].accepts, {ItemType.trueFalse});
      expect(all[1].accepts, {ItemType.mcq, ItemType.trueFalse});
      expect(all[2].accepts, {ItemType.pair});
      expect(all[0].kinds.union(all[1].kinds), {MechanicKind.choose});
      expect(all[2].kinds, {MechanicKind.pair});
      for (final t in all) {
        expect(t.sacredAllowed, isTrue);
        expect(t.locks(GameSession(items: [tf(0, sacred: true)], sacred: true)), isFalse);
      }
    });

    testWidgets('each loads its deferred half and starts', (t) async {
      for (final (template, item, type) in [
        (const TfSwipeTemplate(silent: true), tf(0), TfSwipeView),
        (const QuizRushTemplate(silent: true), mcq(0), QuizRushView),
        (const MemoryMatchTemplate(silent: true), pair(0), MemoryMatchView),
      ]) {
        final s = GameSession(items: [item], settings: _timed)..start();
        await t.pumpWidget(layoutHost(template.play(s)));
        await run(t, 200);
        expect(find.byType(type), findsOneWidget);
        await t.pumpWidget(const SizedBox());
        s.dispose();
      }
    });

    test('every string is used and has both languages', () {
      final mine = jsonDecode(File('docs/hubs/strings/new_e3.json').readAsStringSync()) as Map<String, dynamic>;
      final used = <String>{};
      for (final d in ['quick_kit', 'tf_swipe', 'quiz_rush', 'memory_match']) {
        for (final f in Directory('lib/features/games/templates/$d').listSync().whereType<File>()) {
          used.addAll(RegExp(r"'(hub_(?:quick|swipe|rush|memo)_\w+)'").allMatches(f.readAsStringSync()).map((m) => m.group(1)!));
        }
      }
      expect(used.difference(mine.keys.toSet()), isEmpty);
      expect(mine.keys.toSet().difference(used), isEmpty);
      for (final e in mine.values) {
        expect((e as Map)['ar'], isNotEmpty);
        expect(e['en'], isNotEmpty);
      }
    });
  });

  group('the shared rules', () {
    test('what may hold sacred text', () {
      expect(quickSacred(tf(0)), isFalse);
      expect(quickSacred(tf(0, sacred: true)), isTrue);
      expect(quickSacred(tf(0, source: 'quran')), isTrue);
      expect(quickSacred(tf(0, source: 'hadith')), isTrue);
      expect(quickSacred(tf(0, ar: 'في قوله ﴿…﴾ مفعول به')), isTrue, reason: 'a nahw card that quotes an ayah');
      expect(quickSacred(mcq(0, more: {'quote': {'text': '…'}})), isTrue);
    });

    test('a missed question comes back once, after others', () {
      final d = QuickDeck([0, 1, 2, 3], gap: 2);
      final first = d.next()!;
      expect(d.miss(first), isTrue);
      expect([for (var i = 0; i < d.length; i++) d.peek(i)!.item], [1, 2, 0, 3]);
      d
        ..next()
        ..next();
      final again = d.next()!;
      expect((again.item, again.again), (0, true));
      expect(d.miss(again), isFalse);
      expect(d.length, 1);
    });

    test('the multiplier, the grid and the rush\'s reward', () {
      expect([for (final n in [0, 1, 2, 4, 20]) quickTimes(n)], [1, 1, 2, 3, 5]);
      for (var l = 1; l < 8; l++) {
        expect(rushShare(l + 1, 3), lessThanOrEqualTo(rushShare(l, 3)));
      }
      expect(rushShare(1, 5), lessThan(rushShare(1, 1)));
      for (final room in const [Size(358, 560), Size(1000, 600), Size(700, 220), Size(288, 400)]) {
        for (var n = 4; n <= 16; n += 2) {
          final g = memoGrid(n, room);
          final rows = (n / g.cols).ceil();
          expect(g.cols * g.card.width + (g.cols - 1) * 10, lessThanOrEqualTo(room.width + 0.01));
          expect(rows * g.card.height + (rows - 1) * 10, lessThanOrEqualTo(room.height + 0.01));
          expect(g.card.shortestSide, greaterThanOrEqualTo(40), reason: '$n cards in $room');
        }
      }
    });
  });

  group('True or False', () {
    testWidgets('the card follows the finger, leans and springs back when let go early', (t) async {
      final s = GameSession(items: [tf(0), tf(1)]);
      final g = await swipe(t, s);
      final finger = await t.startGesture(t.getCenter(find.byKey(const ValueKey('swipe.top'))));
      await finger.moveBy(const Offset(30, 0));
      await finger.moveBy(const Offset(30, 0));
      await t.pump();
      expect(g.x.value, greaterThan(25));
      expect(g.angle, greaterThan(0));
      expect(g.lean, greaterThan(0));
      await t.pump(const Duration(milliseconds: 300));
      await finger.moveBy(Offset.zero);
      await finger.up();
      await run(t, 1200);
      expect(g.x.value, 0);
      expect(s.trace, isEmpty);
      expect(t.state<TfSwipeViewState>(find.byType(TfSwipeView)).looping, isFalse, reason: 'nothing moves, nothing runs');
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('a throw answers: right is true, left is false; a run pays more; the round ends done', (t) async {
      GameSession? done;
      final s = GameSession(items: [tf(0), tf(1, answer: false), tf(2)], onFinished: (x) => done = x);
      final g = await swipe(t, s);
      await t.fling(find.byKey(const ValueKey('swipe.top')), const Offset(160, 0), 1400);
      await t.pump(const Duration(milliseconds: 30));
      expect(s.trace.single['a'], 1);
      expect(g.gone, isNotNull);
      expect(g.leave, SwipeLeave.fly);
      await run(t, 80);
      expect(g.gr, greaterThan(0), reason: 'it spins as it goes');
      await run(t, 700);
      expect(g.gone, isNull);
      await t.fling(find.byKey(const ValueKey('swipe.top')), const Offset(-160, 0), 1400);
      await run(t, 800);
      await t.fling(find.byKey(const ValueKey('swipe.top')), const Offset(160, 0), 1400);
      expect([for (final e in s.trace) e['a']], [1, 0, 1]);
      expect(g.points, kQuickPoints * 5);
      await until(t, () => g.phase == SwipePhase.outro);
      await t.pump();
      expect(find.byType(QuickOutro), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('quick.go')));
      await t.pump();
      expect((done!.endedBy, done!.result!.score), ('done', 3));
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('a miss comes back, turns over and says why; the card returns once and is not reported twice', (t) async {
      GameSession? done;
      final s = GameSession(items: [tf(0, answer: false), tf(1)], onFinished: (x) => done = x);
      final g = await swipe(t, s);
      await t.tap(find.byKey(const ValueKey('swipe.yes')));
      await run(t, 200);
      expect(g.phase, SwipePhase.wrong);
      await until(t, () => g.phase == SwipePhase.lesson);
      await run(t, 600);
      expect(g.x.value, closeTo(0, 1));
      expect(find.text('The statement is false'), findsOneWidget);
      expect(find.textContaining('It makes its own light', findRichText: true), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await run(t, 500);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await run(t, 900);
      expect(g.top!.again, isTrue);
      expect(find.text('A second chance'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await until(t, () => done != null);
      expect([for (final e in s.trace) (e['i'], e['a'])], [(0, 1), (1, 1)]);
      expect(done!.result!.score, 1);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('sacred: no tilt, no throw, no turning over; the card slides and fades', (t) async {
      final s = GameSession(items: [tf(0, sacred: true), tf(1, sacred: true), tf(2, sacred: true)], sacred: true, settings: const GameSettings(calm: true));
      final g = await swipe(t, s);
      final view = t.state<TfSwipeViewState>(find.byType(TfSwipeView));
      final finger = await t.startGesture(t.getCenter(find.byKey(const ValueKey('swipe.top'))));
      await finger.moveBy(const Offset(40, 0));
      await finger.moveBy(const Offset(60, 20));
      expect(g.angle, 0);
      expect(g.y.value, 0);
      await finger.moveBy(const Offset(160, 0));
      await finger.up();
      await run(t, 60);
      expect(s.trace, hasLength(1));
      expect(g.leave, SwipeLeave.slide);
      expect(t.state<TfSwipeViewState>(find.byType(TfSwipeView)).burst.live, 0);
      expect(g.gr, 0);
      expect(view.burst.live, 0, reason: 'nothing is drawn over the card');
      await run(t, 600);
      await t.tap(find.byKey(const ValueKey('swipe.no')));
      await t.pump();
      expect(g.phase, SwipePhase.lesson, reason: 'at once: nothing swings');
      expect(g.x.value, 0);
      // the shell's quiet "try again" line
      await run(t, 1700);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('a nahw card with an ayah leaves calmly in an ordinary round', (t) async {
      final g = await swipe(t, GameSession(items: [tf(0, ar: '﴿…﴾ جملة اسمية'), tf(1)]));
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await run(t, 50);
      expect(g.leave, SwipeLeave.slide);
      expect(t.state<TfSwipeViewState>(find.byType(TfSwipeView)).burst.live, 0);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('the multiplier cools while a card waits, never with a screen reader', (t) async {
      for (final reader in [false, true]) {
        final s = GameSession(items: [for (var i = 0; i < 5; i++) tf(i)]);
        final g = await swipe(t, s, reader: reader);
        for (var i = 0; i < 2; i++) {
          await t.tap(find.byKey(const ValueKey('swipe.yes')));
          await run(t, 900);
        }
        expect(g.times, 2);
        await run(t, 8000, step: 50);
        expect(g.times, reader ? 2 : 1);
        await t.pumpWidget(const SizedBox());
      }
    });

    testWidgets('the last heart: the lesson first, then the end', (t) async {
      GameSession? done;
      final s = GameSession(items: [tf(0, answer: false), tf(1)], settings: _hearts, onFinished: (x) => done = x);
      final g = await swipe(t, s);
      await t.tap(find.byKey(const ValueKey('swipe.yes')));
      await until(t, () => g.phase == SwipePhase.lesson);
      expect(done, isNull);
      await t.pump();
      await t.tap(find.byKey(const ValueKey('quick.go')));
      await until(t, () => done != null);
      expect(done!.endedBy, 'lives');
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('Reduce motion: a whole round with the keys, nothing flies and nothing loops', (t) async {
      GameSession? done;
      final s = GameSession(items: [tf(0), tf(1, answer: false), tf(2)], onFinished: (x) => done = x);
      final g = await swipe(t, s, reduced: true);
      final view = t.state<TfSwipeViewState>(find.byType(TfSwipeView));
      for (final k in [LogicalKeyboardKey.arrowRight, LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.arrowRight]) {
        await t.sendKeyEvent(k);
        await t.pump();
        expect(g.gone, isNull);
        expect(view.burst.live, 0);
        await run(t, 300);
      }
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pump();
      expect(done!.result!.score, 3);
      await t.pumpWidget(const SizedBox());
    });
  });

  group('Quiz Rush', () {
    int place(QuizRushGame g, {bool right = true}) => g.options.indexWhere((o) => o.right == right);

    testWidgets('starts with half the tank; a right answer gives seconds back', (t) async {
      final s = GameSession(items: [for (var i = 0; i < 4; i++) mcq(i)], settings: _timed);
      final g = await rush(t, s);
      expect(g.seconds.value, inInclusiveRange(29, 30));
      await run(t, 2000);
      final before = g.seconds.value;
      expect(before, closeTo(27.7, 0.5));
      expect(g.options.first.value, 3, reason: 'the draw\'s own order');
      await t.tap(find.text('Cairo', findRichText: true));
      await t.pump();
      expect(g.phase, RushPhase.right);
      expect(g.time, greaterThanOrEqualTo(2));
      expect(g.seconds.value, closeTo(before + g.time, 0.1));
      expect(g.session.trace.single['a'], 1);
      await run(t, 800);
      expect(g.turn!.item, 1);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('a miss costs three seconds, teaches while the clock stands, and comes back unreported', (t) async {
      GameSession? done;
      final s = GameSession(items: [mcq(0), mcq(1)], settings: _timed, onFinished: (x) => done = x);
      final g = await rush(t, s);
      final before = g.seconds.value;
      await t.sendKeyEvent(LogicalKeyboardKey.digit1);
      await t.pump();
      expect(g.seconds.value, closeTo(before - 3, 0.1));
      await until(t, () => g.phase == RushPhase.lesson);
      await run(t, 400);
      expect(find.textContaining('The seat of the government', findRichText: true), findsOneWidget);
      final held = g.seconds.value;
      await run(t, 3000);
      expect(g.seconds.value, held);
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await run(t, 400);
      for (var i = 0; i < 2; i++) {
        g.choose(place(g));
        await run(t, 900);
      }
      await until(t, () => done != null);
      expect([for (final e in done!.trace) e['i']], [0, 1]);
      expect((done!.endedBy, done!.result!.score), ('done', 1));
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('outlives the host\'s own countdown, then the tank runs dry: the round ends by its timer, once', (t) async {
      final ends = <GameSession>[];
      final s = GameSession(items: [for (var i = 0; i < 30; i++) mcq(i)], settings: const GameSettings(timerS: 20), onFinished: ends.add);
      final g = await rush(t, s);
      for (var i = 0; i < 10; i++) {
        await run(t, 2500, step: 50);
        g.choose(place(g));
        await run(t, 600, step: 50);
      }
      expect(ends, isEmpty, reason: '31 seconds played on a tank of 20');
      expect(g.level, 3);
      await until(t, () => g.urgent);
      await until(t, () => g.phase == RushPhase.outro);
      await t.pump();
      expect(find.text('Time is up!'), findsOneWidget);
      await until(t, () => ends.isNotEmpty);
      await run(t, 500);
      expect(ends, hasLength(1));
      expect(ends.single.endedBy, 'timer');
      expect(gradeTrace(s.items, ends.single.trace).score, 10);
      expect(ends.single.trace.last['a'], 'timer');
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('a save in the last three seconds pays more', (t) async {
      final s = GameSession(items: [for (var i = 0; i < 4; i++) mcq(i)], settings: const GameSettings(timerS: 10));
      final g = await rush(t, s);
      await until(t, () => g.seconds.value < 2.5);
      g.choose(place(g));
      expect(g.gained, 2 * kQuickPoints);
      await run(t, 100);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('no clock for sacred text, for a screen reader, or for a level without one', (t) async {
      for (final (s, reader) in [
        (GameSession(items: [mcq(0, sacred: true), mcq(1, sacred: true)], sacred: true, settings: const GameSettings(timerS: 60, calm: true)), false),
        (GameSession(items: [mcq(0)], settings: _timed), true),
        (GameSession(items: [mcq(0)]), false),
      ]) {
        final g = await rush(t, s, reader: reader);
        final had = g.seconds.value;
        expect(g.timed, isFalse);
        expect(find.byType(RushFuse), findsNothing);
        await run(t, 4000, step: 50);
        expect(g.seconds.value, had);
        expect(t.state<QuizRushViewState>(find.byType(QuizRushView)).looping, isFalse);
        await t.pumpWidget(const SizedBox());
      }
    });

    testWidgets('the keys: arrows and Enter, left and right for true / false', (t) async {
      final s = GameSession(items: [mcq(0), tf(1, answer: false)], settings: _timed);
      final g = await rush(t, s);
      for (var i = 0; i < 3; i++) {
        await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      }
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(g.session.trace.single['a'], 1);
      await run(t, 900);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      expect(g.session.trace.last['a'], 0);
      expect(g.hits, 2);
      await run(t, 100);
      await t.pumpWidget(const SizedBox());
    });
  });

  group('Memory Match', () {
    Future<void> turn(WidgetTester t, MemoryMatchGame g, int i) async {
      await t.tap(card(g, i));
      await run(t, 400);
    }

    testWidgets('a board: dealt, shown, turned down; two that belong stay up', (t) async {
      GameSession? done;
      final s = GameSession(items: [pair(0)], onFinished: (x) => done = x);
      final g = await memory(t, s, play: false);
      await until(t, () => g.phase == MemoPhase.peek);
      await until(t, () => g.cards.every((c) => c.face == 1));
      await until(t, () => g.phase == MemoPhase.play);
      for (var p = 0; p < 3; p++) {
        await turn(t, g, at(g, p, a: p.isEven));
        await turn(t, g, at(g, p, a: p.isOdd));
        expect(g.found, p + 1);
      }
      expect(g.points, kQuickPoints * 5);
      await until(t, () => done != null);
      expect([for (final e in s.trace) e['a']], [[0, 0], [1, 1], [2, 2]]);
      expect(done!.result!.score, 3);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('looking is free: a miss is reported only when both cards were known', (t) async {
      final s = GameSession(items: [pair(0, pairs: 4)]);
      final g = await memory(t, s);
      await turn(t, g, at(g, 0, a: true));
      await turn(t, g, at(g, 1, a: false));
      expect(g.phase, MemoPhase.miss);
      expect(g.knew, isFalse);
      expect(s.trace, isEmpty);
      await until(t, () => g.phase == MemoPhase.play && g.cards.every((c) => c.face == 0));
      await turn(t, g, at(g, 2, a: true));
      await turn(t, g, at(g, 0, a: false));
      await until(t, () => g.phase == MemoPhase.play && g.cards.every((c) => c.face == 0));
      expect(s.trace, isEmpty);
      // now b0 and b1 are both known: choosing b1 for a0 is a mistake, and the truth is shown
      await turn(t, g, at(g, 0, a: true));
      await turn(t, g, at(g, 1, a: false));
      expect(g.knew, isTrue);
      expect(s.trace.single['a'], [0, 1]);
      expect(find.text('The right pair'), findsOneWidget);
      await until(t, () => g.phase == MemoPhase.play);
      // found later: it stays up, and the first try is what counts
      await turn(t, g, at(g, 0, a: true));
      await turn(t, g, at(g, 0, a: false));
      expect(g.found, 1);
      expect(s.trace, hasLength(1));
      await run(t, 900);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('a second card of the same back is refused', (t) async {
      final g = await memory(t, GameSession(items: [pair(0)]));
      await turn(t, g, at(g, 0, a: true));
      await turn(t, g, at(g, 1, a: true));
      expect((g.two, g.turns, g.refused), (-1, 0, at(g, 1, a: true)));
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('small boards first; the explanation waits for a press; the hint shows the board once', (t) async {
      final s = GameSession(items: [pair(0, pairs: 5), pair(1, pairs: 2, explain: true)]);
      final g = await memory(t, s);
      expect(g.boards, [1, 0]);
      for (var p = 0; p < 2; p++) {
        await turn(t, g, at(g, p, a: true));
        await turn(t, g, at(g, p, a: false));
      }
      await until(t, () => g.phase == MemoPhase.explain);
      await run(t, 400);
      expect(find.textContaining('Every country has a capital', findRichText: true), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('quick.go')));
      await until(t, () => g.board == 1 && g.phase == MemoPhase.play);
      expect(s.trace.every((e) => e['i'] == 1), isTrue);
      g.hint();
      expect(g.phase, MemoPhase.peek);
      expect(g.canPeek, isFalse);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('the keys alone, with Reduce motion: a whole round', (t) async {
      GameSession? done;
      final s = GameSession(items: [pair(0)], onFinished: (x) => done = x);
      final g = await memory(t, s, reduced: true);
      final view = t.state<MemoryMatchViewState>(find.byType(MemoryMatchView));
      var mark = -1;
      final cols = memoGrid(6, const Size(358, 560), gap: 12).cols;
      Future<void> key(LogicalKeyboardKey k) async {
        await t.sendKeyEvent(k);
        await t.pump(const Duration(milliseconds: 25));
      }

      Future<void> goTo(int i) async {
        if (mark < 0) {
          await key(LogicalKeyboardKey.arrowRight);
          mark = 0;
        }
        while (mark != i) {
          await key(i > mark ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft);
          mark += i > mark ? 1 : -1;
        }
        await key(LogicalKeyboardKey.space);
      }

      expect(cols, greaterThanOrEqualTo(2));
      for (var p = 0; p < 3; p++) {
        await goTo(at(g, p, a: true));
        await goTo(at(g, p, a: false));
        expect(view.burst.live, 0);
        await run(t, 1000);
      }
      await until(t, () => done != null);
      expect(done!.result!.score, 3);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('a screen reader: each card says what it is, and nothing turns back by itself', (t) async {
      final handle = t.ensureSemantics();
      final g = await memory(t, GameSession(items: [pair(0)]), reader: true, play: false);
      await until(t, () => g.phase == MemoPhase.peek);
      await run(t, 6000, step: 50);
      expect(g.phase, MemoPhase.peek);
      await t.tap(card(g, 0));
      await run(t, 800);
      expect(find.bySemanticsLabel(RegExp('^Card 1, (star|moon), face down')), findsOneWidget);
      await turn(t, g, at(g, 0, a: true));
      await turn(t, g, at(g, 1, a: false));
      await run(t, 8000, step: 50);
      expect(g.phase, MemoPhase.miss);
      expect(find.bySemanticsLabel('a0'), findsWidgets);
      await t.pumpWidget(const SizedBox());
      handle.dispose();
    });

    testWidgets('sacred: no sparks and no hop', (t) async {
      final s = GameSession(items: [pair(0, sacred: true)], sacred: true, settings: const GameSettings(calm: true));
      final g = await memory(t, s);
      final view = t.state<MemoryMatchViewState>(find.byType(MemoryMatchView));
      await turn(t, g, at(g, 0, a: true));
      await t.tap(card(g, at(g, 0, a: false)));
      for (var i = 0; i < 40; i++) {
        await t.pump(const Duration(milliseconds: 25));
        expect(view.burst.live, 0);
        expect(g.cards.every((c) => c.hop == 1), isTrue);
      }
      await t.pumpWidget(const SizedBox());
    });
  });

  testWidgets('pause holds every game; resume goes on from there', (t) async {
    final a = GameSession(items: [tf(0, answer: false), tf(1)]);
    final g = await swipe(t, a);
    await t.tap(find.byKey(const ValueKey('swipe.yes')));
    await run(t, 250);
    a.pause();
    await run(t, 50);
    final x = g.x.value;
    await run(t, 800);
    expect(g.x.value, x);
    a.resume();
    await until(t, () => g.phase == SwipePhase.lesson);
    await t.pumpWidget(const SizedBox());

    final b = GameSession(items: [mcq(0)], settings: _timed);
    final r = await rush(t, b);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await run(t, 400);
    expect(r.session.paused, isTrue);
    final left = r.seconds.value;
    await run(t, 2000);
    expect(r.seconds.value, left);
    await t.sendKeyEvent(LogicalKeyboardKey.digit1);
    expect(r.session.trace, isEmpty);
    await t.pumpWidget(const SizedBox());

    final c = GameSession(items: [pair(0)]);
    final m = await memory(t, c, play: false);
    await until(t, () => m.phase == MemoPhase.peek);
    c.pause();
    await run(t, 5000, step: 50);
    expect(m.phase, MemoPhase.peek);
    c.resume();
    await until(t, () => m.phase == MemoPhase.play);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the frame budget: 600 ticks at the busiest moment of each game', (t) async {
    void measure(String name, QuickBurst b, int bodies, bool Function(double) step, VoidCallback busy) {
      final clock = Stopwatch();
      var most = 0;
      for (var i = 0; i < 600; i++) {
        if (i % 30 == 0) busy();
        clock.start();
        step(1 / 60);
        clock.stop();
        if (b.live + bodies > most) most = b.live + bodies;
      }
      expect(most, lessThanOrEqualTo(kBudget), reason: name);
      expect(clock.elapsedMicroseconds / 600, lessThan(2000), reason: '$name: mean step, µs');
    }

    void sparks(QuickBurst b) {
      for (var i = 0; i < 3; i++) {
        b
          ..ring(const Offset(100, 100), Colors.white)
          ..sparks(const Offset(100, 100), const [Colors.white], n: 22)
          ..say(const Offset(100, 100), '+500', color: Colors.white, edge: Colors.black);
      }
    }

    final s1 = GameSession(items: [for (var i = 0; i < 6; i++) tf(i)]);
    await swipe(t, s1);
    final v1 = t.state<TfSwipeViewState>(find.byType(TfSwipeView));
    measure('tf_swipe', v1.burst, 4, v1.step, () => sparks(v1.burst));
    await t.pumpWidget(const SizedBox());

    final s2 = GameSession(items: [for (var i = 0; i < 6; i++) mcq(i, options: 6)], settings: const GameSettings(timerS: 900));
    await rush(t, s2);
    final v2 = t.state<QuizRushViewState>(find.byType(QuizRushView));
    measure('quiz_rush', v2.burst, 8, v2.step, () => sparks(v2.burst));
    await t.pumpWidget(const SizedBox());

    final s3 = GameSession(items: [pair(0, pairs: 8)]);
    await memory(t, s3);
    final v3 = t.state<MemoryMatchViewState>(find.byType(MemoryMatchView));
    measure('memory_match', v3.burst, 16, v3.step, () => sparks(v3.burst));
    await t.pumpWidget(const SizedBox());
  });

  group('no layout errors', () {
    testWidgets('True or False', (t) async {
      await expectNoLayoutErrors(t, () => TfSwipeView(session: GameSession(items: [tf(0, ar: _longAr, en: _longAr), tf(1)])..start(), silent: true), frames: 5,
          act: (t) async {
        await t.tap(find.byKey(const ValueKey('swipe.no')));
        await run(t, 1500);
      });
    });

    testWidgets('Quiz Rush', (t) async {
      await expectNoLayoutErrors(
          t,
          () => QuizRushView(
              silent: true,
              session: GameSession(settings: _timed, items: [
                GameItem(n: 0, type: ItemType.mcq, prompt: const GameText(_longAr, _longAr), explain: const GameText(_longAr, _longAr), body: {
                  'options': [for (var i = 0; i < 6; i++) {'text': 'مضاف إليه مجرور وعلامة جره الكسرة الظاهرة $i'}],
                  'answer': 0,
                }),
              ])..start()),
          frames: 5, act: (t) async {
        t.state<QuizRushViewState>(find.byType(QuizRushView)).game.choose(1);
        await run(t, 1500);
      });
    });

    testWidgets('Memory Match', (t) async {
      for (final n in [3, 8]) {
        await expectNoLayoutErrors(t, () => MemoryMatchView(session: GameSession(items: [pair(0, pairs: n, tail: ' واجب النصب على الاستثناء')])..start(), silent: true), frames: 24,
            act: (t) async {
          final g = t.state<MemoryMatchViewState>(find.byType(MemoryMatchView)).game;
          await until(t, () => g.phase == MemoPhase.play);
          g
            ..press(at(g, 0, a: true))
            ..press(at(g, 0, a: false));
        });
      }
    });

    testWidgets('a phone on its side, and the parts on their own', (t) async {
      for (final (view, session) in [
        (TfSwipeView.new, GameSession(items: [tf(0, ar: _longAr, en: _longAr), tf(1)])),
        (QuizRushView.new, GameSession(items: [mcq(0)], settings: _timed)),
        (MemoryMatchView.new, GameSession(items: [pair(0, pairs: 6)])),
      ]) {
        await open(t, view(session: session, silent: true), session, size: const Size(740, 340));
        await run(t, 1500);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      }
      await expectNoLayoutErrors(
          t,
          () => Builder(builder: (context) {
                final look = QuickLook.of(context, AgeTheme.build(GameAge.kids));
                return QuickOutro(
                  look: look,
                  title: 'أنهيت البطاقات كلها!',
                  icon: Icons.style_rounded,
                  stats: [for (final l in ['النقاط', 'إجابات صحيحة', 'أطول سلسلة']) (icon: Icons.bolt_rounded, value: '123,450', label: l)],
                );
              }));
    });
  });
}

/// HUBS_PLAN §4: at most 60 live components (here the cards, the tiles and the pooled sparks together; the pools cap at 40).
const int kBudget = 60;
