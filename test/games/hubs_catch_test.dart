// Learning hubs E1: Catch Basket. The waves (pure), the sacred lock, the basket under a finger, a mouse and the keys, a
// right catch, a wrong one, the rim bounce, the second rain, the lesson, select_all and classify against the contract's
// grader, pause, Reduce motion, the screen reader's actions, the frame budget and the layout harness.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/game_grade.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/core/game_template.dart';
import 'package:flutter_education_app/features/games/templates/catch_basket/catch_basket.dart';
import 'package:flutter_education_app/features/games/templates/catch_basket/catch_basket_game.dart';
import 'package:flutter_education_app/features/games/templates/catch_basket/catch_basket_round.dart';
import 'package:flutter_education_app/features/games/templates/catch_basket/catch_basket_view.dart';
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

GameItem multi(int n) => GameItem(
      n: n,
      type: ItemType.selectAll,
      prompt: const GameText('أي الكواكب صخري؟', 'Which planets are rocky?'),
      body: {
        'options': [for (final o in const ['Mars', 'Jupiter', 'Earth', 'Saturn', 'Mercury']) {'text': o}],
        'answers': [0, 2, 4],
        'show': [4, 1, 2, 3, 0],
      },
    );

/// "Catch the words that are …": two groups; with [cases] the i'rab form.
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

GameItem renumber(GameItem i, int n) => GameItem(n: n, type: i.type, prompt: i.prompt, body: i.body, explain: i.explain);

void sizeView(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> pumpUntil(WidgetTester tester, bool Function() done, {int max = 3000, int ms = 25}) async {
  for (var i = 0; i < max && !done(); i++) {
    await tester.pump(Duration(milliseconds: ms));
  }
  expect(done(), isTrue, reason: 'the state was never reached');
}

Future<void> run(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 25) {
    await tester.pump(const Duration(milliseconds: 25));
  }
}

Future<CatchBasketViewState> open(WidgetTester tester, GameSession s, {Size size = const Size(390, 800), bool reduced = false, bool play = true}) async {
  sizeView(tester, size);
  Widget page = CatchBasketView(session: s, silent: true, touch: false);
  if (reduced) page = MediaQuery(data: MediaQueryData(size: size, disableAnimations: true), child: page);
  await tester.pumpWidget(layoutHost(page, scale: 1));
  s.start();
  await tester.pump();
  final v = tester.state<CatchBasketViewState>(find.byType(CatchBasketView));
  if (play) await pumpUntil(tester, () => v.game.phase == CatchPhase.play);
  return v;
}

/// The lowest fruit still over the rim.
CatchFruit? nextDown(CatchBasketGame g) {
  CatchFruit? next;
  for (final f in g.fruits) {
    if (f.inAir && f.y + f.h * 0.2 < g.rimY && (next == null || f.y > next.y)) next = f;
  }
  return next;
}

/// Plays until [stop]: under what [want] says, away from the rest.
Future<void> bot(WidgetTester tester, CatchBasketGame g, bool Function(CatchFruit f) want, bool Function() stop) async {
  await pumpUntil(tester, () {
    final f = g.phase == CatchPhase.play ? nextDown(g) : null;
    if (f != null) g.moveTo(want(f) ? f.x : (f.x > g.field.center.dx ? g.field.left : g.field.right));
    return stop();
  }, max: 8000);
}

void main() {
  setUpAll(() {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    translation.addAll(jsonDecode(File('docs/hubs/strings/new_e1.json').readAsStringSync()) as Map<String, dynamic>);
  });
  setUp(() => AppConfig.lang = 'en');

  List<CatchWave> plan(List<GameItem> items) => planCatchWaves(items, lang: 'en', yes: 'True', no: 'False');

  group('the template', () {
    test('plays the four item types, never sacred text', () {
      const t = CatchBasketTemplate();
      expect(t.key, 'catch_basket');
      expect(t.accepts, {ItemType.mcq, ItemType.trueFalse, ItemType.selectAll, ItemType.classify});
      expect(t.kinds, {MechanicKind.choose, MechanicKind.selectAll, MechanicKind.classify});
      expect(t.sacredAllowed, isFalse);
      expect(t.locks(GameSession(items: [mcq(0)])), isFalse);
      expect(t.locks(GameSession(items: [mcq(0)], sacred: true)), isTrue);
      expect(t.locks(GameSession(items: [mcq(0), mcq(1, source: 'quran')])), isTrue);
      expect(t.locks(GameSession(items: [mcq(0, source: 'hadith')])), isTrue);
      // and the planner never makes a wave of it, whoever calls it
      expect(plan([mcq(0, source: 'quran'), mcq(1, source: 'hadith'), mcq(2, sacred: true)]), isEmpty);
    });

    testWidgets('a sacred draw gets the lock; another draw loads the deferred game', (tester) async {
      sizeView(tester, const Size(390, 800));
      await tester.pumpWidget(layoutHost(const CatchBasketTemplate(silent: true).play(GameSession(items: [mcq(0, source: 'quran')]))));
      await tester.pump();
      expect(find.byType(SacredLocked), findsOneWidget);
      await tester.pumpWidget(layoutHost(const CatchBasketTemplate(silent: true).play(GameSession(items: [mcq(0)]))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(CatchBasketView), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    test('every string of the game has both languages', () {
      final mine = jsonDecode(File('docs/hubs/strings/new_e1.json').readAsStringSync()) as Map<String, dynamic>;
      final used = RegExp(r"'(hub_catch_\w+)'").allMatches(File('lib/features/games/templates/catch_basket/catch_basket_view.dart').readAsStringSync()).map((m) => m.group(1)!).toSet();
      expect(used.difference(mine.keys.toSet()), isEmpty);
      expect(mine.keys.toSet().difference(used), isEmpty);
      for (final e in mine.values) {
        expect((e as Map)['ar'], isNotEmpty);
        expect(e['en'], isNotEmpty);
      }
    });
  });

  group('the waves (pure)', () {
    test('a question keeps the draw\'s order; true / false reports 1 / 0; select_all the sorted picks', () {
      final w = plan([mcq(0), tf(1, answer: false), multi(2)]);
      expect([for (final x in w) x.mode], [CatchMode.one, CatchMode.one, CatchMode.many]);
      expect([for (final o in w[0].options) (o.value, o.correct)], [(0, false), (1, true), (2, false)]);
      expect([for (final o in w[1].options) (o.value, o.correct)], [(1, false), (0, true)]);
      expect([for (final o in w[2].options) o.value], [4, 1, 2, 3, 0]);
      expect(w[2].rightCount, 3);
      expect(w[2].picksAnswer([4, 0, 2, 0]), [0, 2, 4]);
    });

    test('classify asks for one group at a time, skips an empty one and drops the groups that are over', () {
      final w = plan([sort(0)]);
      expect([for (final x in w) (x.target, x.options.length, x.rightCount)], [('verb', 3, 1), ('noun', 2, 2)]);
      expect(w[0].answerOf(w[0].options[1]), [1, 0]);
      expect(w[0].options[1].note, 'noun');
    });

    test('i\'rab words are asked for by their case too, with the word\'s own bucket in the answer', () {
      final w = plan([sort(0, cases: true)]);
      expect([for (final x in w) (x.target, x.cases)], [('verb', false), ('noun', false), ('nominative', true), ('accusative', true)]);
      final raf = w[2];
      // the verb has no case: it never falls here
      expect([for (final o in raf.options) (o.value, o.correct)], [(1, true), (2, false)]);
      expect(raf.answerOf(raf.options.first), [1, 1, 0]);
    });

    test('a broken item is skipped, and a long one never loses its right answer', () {
      expect(catchPlays(mcq(0, answer: 7)), isFalse);
      expect(catchPlays(GameItem(n: 0, type: ItemType.classify, body: const {'tokens': [], 'buckets': []})), isFalse);
      expect(catchPlays(GameItem(n: 0, type: ItemType.pair, body: const {'pairs': []})), isFalse);
      final long = plan([
        GameItem(n: 0, type: ItemType.mcq, body: {
          'options': [for (var i = 0; i < 20; i++) {'text': 'o$i'}],
          'answer': 19,
        }),
      ]).single;
      expect(long.options, hasLength(kCatchMaxOptions));
      expect(long.options.where((o) => o.correct).single.value, 19);
    });

    test('the round gets faster and richer; Reduce motion is slower; a combo is worth up to five', () {
      for (var i = 0; i < 8; i++) {
        expect(catchPace(i + 1), greaterThan(catchPace(i)));
        expect(catchTier(i + 1), greaterThanOrEqualTo(catchTier(i)));
      }
      expect(catchTier(9), 3);
      expect(catchPace(0, speed: 5), greaterThan(catchPace(0, speed: 1)));
      expect(catchPace(0, slow: true), lessThan(catchPace(0)));
      expect([for (final c in [0, 1, 3, 9]) catchMultiplier(c)], [1, 1, 3, 5]);
    });
  });

  group('the basket', () {
    testWidgets('follows the mouse with a short lag and settles under it, inside the field', (tester) async {
      final v = await open(tester, GameSession(items: [mcq(0)]), play: false);
      final g = v.game;
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(200, 600));
      addTearDown(mouse.removePointer);
      await mouse.moveTo(const Offset(300, 600));
      await tester.pump(const Duration(milliseconds: 16));
      expect(g.basketX, greaterThan(195));
      expect(g.basketX, lessThan(290), reason: 'it has weight: not there in one frame');
      expect(g.lean, greaterThan(0));
      await run(tester, 500);
      expect(g.basketX, closeTo(300, 2));
      await mouse.moveTo(const Offset(389, 600));
      await run(tester, 600);
      expect(g.basketX + g.mouth / 2, lessThanOrEqualTo(g.field.right + 0.5));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('follows a finger, and stays where the finger left it', (tester) async {
      final v = await open(tester, GameSession(items: [mcq(0)]), play: false);
      final g = v.game;
      final finger = await tester.startGesture(const Offset(120, 650));
      await run(tester, 400);
      expect(g.basketX, closeTo(120, 2));
      await finger.moveTo(const Offset(260, 655));
      await run(tester, 400);
      expect(g.basketX, closeTo(260, 2));
      await finger.up();
      await run(tester, 200);
      expect(g.basketX, closeTo(260, 2));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the arrows push it up to speed and it glides to a stop', (tester) async {
      final v = await open(tester, GameSession(items: [mcq(0)]), play: false);
      final g = v.game;
      final x0 = g.basketX;
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump(const Duration(milliseconds: 16));
      final first = x0 - g.basketX;
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      final before = g.basketX;
      await tester.pump(const Duration(milliseconds: 16));
      expect(before - g.basketX, greaterThan(first), reason: 'it accelerates');
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
      final released = g.basketX;
      await run(tester, 600);
      expect(g.basketX, lessThan(released), reason: 'it glides');
      final rest = g.basketX;
      await run(tester, 200);
      expect(g.basketX, closeTo(rest, 0.5));
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('play', () {
    testWidgets('a right catch scores, the combo grows, the basket widens; the round ends done', (tester) async {
      GameSession? done;
      final s = GameSession(items: [for (var i = 0; i < 4; i++) mcq(i)], onFinished: (x) => done = x);
      final v = await open(tester, s);
      final g = v.game;
      final narrow = g.mouth;
      await bot(tester, g, (f) => f.correct, () => g.combo == 1);
      expect(g.points, kCatchPoints);
      await run(tester, 50);
      expect(g.particleCount, greaterThan(0));
      await bot(tester, g, (f) => f.correct, () => g.combo == 3);
      expect(g.points, greaterThanOrEqualTo(kCatchPoints * 6));
      await run(tester, 500);
      expect(g.mouth, greaterThan(narrow * 1.2));
      await bot(tester, g, (f) => f.correct, () => g.phase == CatchPhase.finale);
      // the graded time is over before the star rain
      final graded = s.trace.last['ms'];
      await pumpUntil(tester, () => done != null);
      expect(done!.endedBy, 'done');
      expect(done!.result!.score, 4);
      expect(done!.result!.durationMs, graded);
      expect(find.byType(CatchBasketOutro), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a wrong catch costs a life and shows the right answer and why, until a press', (tester) async {
      final s = GameSession(items: [mcq(0), mcq(1)], settings: const GameSettings(lives: 3, penalty: 'lives'));
      final v = await open(tester, s);
      final g = v.game;
      await bot(tester, g, (f) => !f.correct, () => g.phase == CatchPhase.lesson);
      expect(g.lives, 2);
      expect(s.lives, 2);
      expect(g.combo, 0);
      await run(tester, 600);
      expect(find.byType(CatchBasketLesson), findsOneWidget);
      expect(find.text('Cairo'), findsOneWidget);
      expect(find.text('The seat of the government'), findsOneWidget);
      expect(g.fruits.singleWhere((f) => f.correct).state, CatchFruitState.reveal);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await run(tester, 100);
      expect(g.waveIndex, 1);
      expect(find.byType(CatchBasketLesson), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a missed answer rains once more for free; the second time it costs a life and is shown', (tester) async {
      final s = GameSession(items: [mcq(0), mcq(1)]);
      final v = await open(tester, s);
      final g = v.game;
      await bot(tester, g, (_) => false, () => g.rain == 2);
      expect(g.lives, 3);
      expect(s.trace, isEmpty);
      await pumpUntil(tester, () => g.phase == CatchPhase.play);
      expect(g.fruits.where((f) => f.state == CatchFruitState.waiting || f.inAir), hasLength(3), reason: 'all of it falls again');
      await bot(tester, g, (_) => false, () => g.phase == CatchPhase.lesson);
      expect(g.lives, 2);
      expect(g.hud.value.message!.said, CatchSaid.missed);
      expect(g.hud.value.message!.answer, 'Cairo');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a fruit that clips the rim bounces off it and can still be caught', (tester) async {
      final s = GameSession(items: [mcq(0)]);
      final v = await open(tester, s);
      final g = v.game;
      CatchFruit? clipped;
      await pumpUntil(tester, () {
        final f = g.fruits.where((f) => f.correct).single;
        if (f.state == CatchFruitState.loose) {
          clipped = f;
          return true;
        }
        final n = nextDown(g);
        if (n != null) {
          final side = n.x > g.field.center.dx ? -1 : 1;
          g.moveTo(n.correct ? n.x + side * (g.mouth / 2 + n.w * 0.2) : (n.x > g.field.center.dx ? g.field.left : g.field.right));
        }
        return false;
      });
      expect(clipped!.bounced, isTrue);
      expect(s.trace, isEmpty);
      await pumpUntil(tester, () {
        if (clipped!.inAir) g.moveTo(clipped!.x);
        return clipped!.state != CatchFruitState.loose;
      });
      expect(clipped!.state, anyOf(CatchFruitState.caught, CatchFruitState.gone));
      expect(g.combo, 1);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('select_all: every right one, one answer of the picks', (tester) async {
      GameSession? done;
      final s = GameSession(items: [multi(0)], onFinished: (x) => done = x);
      final v = await open(tester, s);
      final g = v.game;
      await bot(tester, g, (f) => f.correct, () => g.hud.value.got == 1);
      expect(s.trace, isEmpty);
      await bot(tester, g, (f) => f.correct, () => done != null);
      expect([for (final e in s.trace) e['a']], [[0, 2, 4]]);
      expect(done!.result!.score, 3);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('select_all: the last life still sends what was picked', (tester) async {
      GameSession? done;
      final s = GameSession(items: [multi(0)], settings: const GameSettings(lives: 1, penalty: 'lives'), onFinished: (x) => done = x);
      final v = await open(tester, s);
      await bot(tester, v.game, (f) => !f.correct, () => v.game.phase == CatchPhase.lesson);
      expect(s.trace, hasLength(1));
      await pumpUntil(tester, () => done != null);
      expect(done!.endedBy, 'lives');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('classify with cases: a clean round is full marks by the contract\'s grader', (tester) async {
      GameSession? done;
      final item = sort(0, cases: true);
      final s = GameSession(items: [item, renumber(tf(1), 1)], onFinished: (x) => done = x);
      final v = await open(tester, s);
      await bot(tester, v.game, (f) => f.correct, () => done != null);
      expect(done!.result!.score, item.max + 1);
      expect(gradeTrace(s.items, s.trace).score, item.max + 1);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('classify: a word caught for the wrong group is named and falls no more', (tester) async {
      final s = GameSession(items: [sort(0)]);
      final v = await open(tester, s);
      final g = v.game;
      await bot(tester, g, (f) => !f.correct, () => s.trace.isNotEmpty);
      final tok = (s.trace.single['a'] as List).first as int;
      expect(g.hud.value.message!.said, CatchSaid.fix);
      expect(g.hud.value.message!.answer, 'noun');
      expect(g.phase, CatchPhase.play, reason: 'the wave goes on');
      await bot(tester, g, (f) => f.correct, () => g.waveIndex == 1);
      expect(g.fruits.map((f) => f.option.value), isNot(contains(tok)));
      expect(g.fruits, hasLength(1));
      await tester.pumpWidget(const SizedBox());
    });
  });

  testWidgets('pause holds everything; resume goes on from there', (tester) async {
    final s = GameSession(items: [mcq(0)]);
    final v = await open(tester, s);
    final g = v.game;
    await pumpUntil(tester, () => nextDown(g) != null && nextDown(g)!.y > g.field.top + 80);
    final f = nextDown(g)!;
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await run(tester, 500);
    expect(s.paused, isTrue);
    final y = f.y;
    await run(tester, 1000);
    expect(f.y, y);
    s.resume();
    await run(tester, 200);
    expect(f.y, greaterThan(y));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Reduce motion: a whole round with the keys alone, nothing decorative moves', (tester) async {
    GameSession? done;
    final s = GameSession(items: [mcq(0), multi(1)], onFinished: (x) => done = x);
    final v = await open(tester, s, reduced: true);
    final g = v.game;
    LogicalKeyboardKey? held;
    Future<void> hold(LogicalKeyboardKey? k) async {
      if (k == held) return;
      if (held != null) await tester.sendKeyUpEvent(held!);
      if (k != null) await tester.sendKeyDownEvent(k);
      held = k;
    }

    for (var i = 0; i < 9000 && done == null; i++) {
      final f = g.phase == CatchPhase.play ? nextDown(g) : null;
      if (f != null) {
        final goal = f.correct ? f.x : (f.x > g.field.center.dx ? g.field.left : g.field.right);
        final d = goal - g.basketX;
        await hold(d.abs() < 24 ? null : (d < 0 ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight));
      }
      await tester.pump(const Duration(milliseconds: 16));
      expect(g.particleCount, 0);
      expect(g.lean, 0);
      expect(g.phase, isNot(CatchPhase.finale));
    }
    await hold(null);
    expect(done!.endedBy, 'done');
    expect(done!.result!.score, 4);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a screen reader\'s choice: the basket waits for that one and lets the others by', (tester) async {
    final s = GameSession(items: [mcq(0)]);
    final v = await open(tester, s);
    final g = v.game;
    expect([for (final o in g.hud.value.options) o.text], ['Alexandria', 'Cairo', 'Giza']);
    g.chase(1);
    await pumpUntil(tester, () => s.trace.isNotEmpty);
    expect(s.trace.single['a'], 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the frame budget: 600 ticks of the richest wave', (tester) async {
    final s = GameSession(items: [for (var i = 0; i < 6; i++) mcq(i), multi(6)], settings: const GameSettings(speed: 5));
    final v = await open(tester, s);
    final g = v.game;
    await bot(tester, g, (f) => f.correct, () => g.waveIndex == 6 && g.phase == CatchPhase.play);
    expect(g.children.length, lessThanOrEqualTo(2), reason: 'Flame\'s own world and camera only');
    final clock = Stopwatch();
    var most = 0;
    for (var i = 0; i < 600; i++) {
      clock.start();
      g.update(1 / 60);
      clock.stop();
      if (g.liveEntities > most) most = g.liveEntities;
    }
    expect(most, lessThanOrEqualTo(60));
    expect(clock.elapsedMicroseconds / 600, lessThan(2000), reason: 'mean update time, µs');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('no layout errors: the round, a lesson, the end', (tester) async {
    CatchHud hud(CatchMode m, {CatchOutcome? outcome}) => CatchHud(
          lives: 2, points: 12450, combo: 5, bestCombo: 12, wave: 3, waves: 9, mode: m, got: 2, want: 5, hits: 9, tries: 11, outcome: outcome,
          target: 'الكلمات المرفوعة بالضمة الظاهرة',
          prompt: 'اقرأ الجملة ثم التقط كل ما يناسب المطلوب منها: كتبَ الطالبُ المجتهدُ الدرسَ الطويلَ في الفصلِ الواسعِ',
        );
    await expectNoLayoutErrors(tester, () => CatchBasketView(session: GameSession(items: [sort(0, cases: true), mcq(1)])..start(), silent: true, touch: true), frames: 30);
    for (final m in CatchMode.values) {
      await expectNoLayoutErrors(tester, () => Builder(builder: (context) {
            final look = catchLookOf(context, AgeTheme.build(GameAge.kids));
            return SingleChildScrollView(
              child: Column(children: [
                CatchBasketCard(hud: hud(m), look: look),
                CatchBasketLesson(
                    mode: m,
                    look: look,
                    message: const CatchMessage(CatchSaid.wrong,
                        word: 'المستشفيات الجامعية الكبرى', answer: 'الإسكندرية · القاهرة · الجيزة · أسوان · الأقصر', explain: 'شرح طويل يوضح لماذا هذه هي الإجابة الصحيحة ولماذا لا تصح الإجابات الأخرى في هذا السياق')),
                CatchBasketOutro(hud: hud(m, outcome: CatchOutcome.lost), look: look),
              ]),
            );
          }));
    }
  });
}
