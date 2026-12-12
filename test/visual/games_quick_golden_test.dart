// VISUAL review renders of the three quick games (hubs E3) at 390 and 1360 wide, into docs/hubs/proof/<template>/. Not a
// CI suite; looked at by eye.
//
//   flutter test test/visual/games_quick_golden_test.dart --update-goldens --concurrency=1
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/templates/memory_match/memory_match_game.dart';
import 'package:flutter_education_app/features/games/templates/memory_match/memory_match_view.dart';
import 'package:flutter_education_app/features/games/templates/quiz_rush/quiz_rush_game.dart';
import 'package:flutter_education_app/features/games/templates/quiz_rush/quiz_rush_view.dart';
import 'package:flutter_education_app/features/games/templates/tf_swipe/tf_swipe_game.dart';
import 'package:flutter_education_app/features/games/templates/tf_swipe/tf_swipe_view.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';
import 'home_screens_golden_test.dart' show pubspecFonts;

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final p in paths) {
      loader.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
    }
    await loader.load();
  }

  for (final (family, assets) in pubspecFonts(File('pubspec.yaml').readAsStringSync())) {
    await load(family, assets);
  }
  final root = Platform.environment['FLUTTER_ROOT'];
  final exe = File(Platform.resolvedExecutable).absolute.path.replaceAll('\\', '/');
  final sdk = '${root != null && root.isNotEmpty ? root : exe.substring(0, exe.indexOf('/bin/cache/'))}/bin/cache/artifacts/material_fonts';
  await load('Roboto', [for (final w in ['regular', 'medium', 'bold']) '$sdk/roboto-$w.ttf']);
  await load('MaterialIcons', ['$sdk/materialicons-regular.otf']);
  translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  // the task's strings, until they are folded in
  final mine = File('docs/hubs/strings/new_e3.json');
  if (mine.existsSync()) translation.addAll(jsonDecode(mine.readAsStringSync()) as Map<String, dynamic>);
}

/// Claims, questions and pairs of the real banks (data/games_seed/banks: general, science, nahw, culture_eg, fiqh).
GameItem _tf(int n, String ar, bool answer, {String why = '', bool sacred = false}) =>
    GameItem(n: n, type: ItemType.trueFalse, sacred: sacred, prompt: GameText(ar, ar), explain: GameText(why, why), body: {'answer': answer});

List<GameItem> _claims({bool sacred = false}) => [
      _tf(0, 'القاهرة تقع على نهر النيل.', true, sacred: sacred),
      _tf(1, 'الشمس نجم.', true, sacred: sacred),
      _tf(2, 'الاسم يدل على إنسان أو حيوان أو نبات أو جماد أو مكان.', true, sacred: sacred),
      _tf(3, 'علامة الرفع الأصلية هي الضمة.', true, sacred: sacred),
      _tf(4, 'يجري نهر النيل من الشمال إلى الجنوب.', false, why: 'ينبع النيل من الجنوب ويصب في البحر المتوسط شمالًا.', sacred: sacred),
      _tf(5, 'ينزل المطر من الغيوم.', true, sacred: sacred),
      _tf(6, 'تأتي الحال منصوبة.', true, sacred: sacred),
    ];

GameItem _mcq(int n, String q, List<String> o, int answer, {String why = '', bool sacred = false}) =>
    GameItem(n: n, type: ItemType.mcq, sacred: sacred, prompt: GameText(q, q), explain: GameText(why, why), body: {'options': [for (final x in o) {'text': x}], 'answer': answer});

List<GameItem> _questions({bool sacred = false}) => [
      for (var i = 0; i < 12; i++)
        switch (i % 4) {
          0 => _mcq(i, 'ما عاصمة مصر؟', const ['الإسكندرية', 'القاهرة', 'الجيزة', 'أسوان'], 1, why: 'القاهرة أكبر مدن مصر ومقر الحكومة.', sacred: sacred),
          1 => _mcq(i, 'أي كوكب يُعرف بالكوكب الأحمر؟', const ['المريخ', 'زحل', 'عطارد', 'الأرض'], 0, sacred: sacred),
          2 => _tf(i, 'الشمس نجم.', true, sacred: sacred),
          _ => _mcq(i, 'ما إعراب كلمة «الطالبُ» في جملة: كتبَ الطالبُ الدرسَ؟', const ['مفعول به منصوب', 'فاعل مرفوع بالضمة الظاهرة', 'مبتدأ مرفوع', 'مضاف إليه مجرور'], 1, sacred: sacred),
        },
    ];

GameItem _pairs(int n, String q, Map<String, String> p, {bool sacred = false}) => GameItem(
    n: n, type: ItemType.pair, sacred: sacred, prompt: GameText(q, q), body: {'pairs': [for (final e in p.entries) {'a': e.key, 'b': e.value}]});

GameItem _planets({bool sacred = false}) => _pairs(0, 'طابق الكوكب مع وصفه.',
    const {'الأرض': 'كوكب فيه حياة', 'المريخ': 'الكوكب الأحمر', 'زحل': 'صاحب الحلقات', 'عطارد': 'الأقرب إلى الشمس'}, sacred: sacred);

GameItem _eight() => _pairs(0, 'صل كل دولة بعاصمتها.', const {
      'مصر': 'القاهرة', 'السعودية': 'الرياض', 'المغرب': 'الرباط', 'الأردن': 'عمّان', 'العراق': 'بغداد', 'تونس': 'تونس العاصمة', 'الإمارات': 'أبو ظبي', 'الكويت': 'مدينة الكويت',
    });

final _shot = GlobalKey();

void main() {
  setUpAll(_loadFonts);
  setUp(() => AppConfig.lang = 'ar');

  Future<void> open(WidgetTester t, Size size, Widget view, GameSession s, {GameAge age = GameAge.kids}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    addTearDown(() {
      t.view.resetPhysicalSize();
      t.view.resetDevicePixelRatio();
    });
    await t.pumpWidget(layoutHost(
        RepaintBoundary(key: _shot, child: Material(child: AgeThemeScope(theme: AgeTheme.build(age), child: view))), scale: 1, scaffold: false));
    s.start();
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
  }

  Future<void> frames(WidgetTester t, int n) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
  }

  Future<void> until(WidgetTester t, bool Function() done) async {
    for (var i = 0; i < 6000 && !done(); i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(done(), isTrue);
  }

  Future<void> snap(String name) => expectLater(find.byKey(_shot), matchesGoldenFile('../../docs/hubs/proof/$name.png'));

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  }

  for (final (w, size) in const [('390', Size(390, 844)), ('1360', Size(1360, 850))]) {
    testWidgets('tf_swipe $w', (t) async {
      final s = GameSession(items: _claims());
      await open(t, size, TfSwipeView(session: s, silent: true), s);
      final g = t.state<TfSwipeViewState>(find.byType(TfSwipeView)).game;
      await snap('tf_swipe/start_$w');
      final finger = await t.startGesture(t.getCenter(find.byKey(const ValueKey('swipe.top'))));
      for (var i = 0; i < 7; i++) {
        await finger.moveBy(Offset(g.card.width * 0.04, -3));
        await t.pump(const Duration(milliseconds: 16));
      }
      await snap('tf_swipe/lean_$w');
      await finger.moveBy(Offset(g.card.width * 0.2, 0));
      await finger.up();
      await frames(t, 60);
      for (var i = 0; i < 2; i++) {
        await t.tap(find.byKey(const ValueKey('swipe.yes')));
        await frames(t, 50);
      }
      await t.fling(find.byKey(const ValueKey('swipe.top')), const Offset(140, -20), 1300);
      await frames(t, 7);
      await snap('tf_swipe/throw_$w');
      await frames(t, 60);
      await t.tap(find.byKey(const ValueKey('swipe.yes')));
      await until(t, () => g.turn > 0.72);
      await snap('tf_swipe/turn_$w');
      await until(t, () => g.phase == SwipePhase.lesson);
      await frames(t, 40);
      await snap('tf_swipe/lesson_$w');
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      while (g.phase != SwipePhase.ending && g.phase != SwipePhase.outro) {
        await frames(t, 40);
        if (g.top == null) break;
        await t.tap(find.byKey(ValueKey(g.truthOf(g.top!) ? 'swipe.yes' : 'swipe.no')));
        await frames(t, 20);
      }
      await until(t, () => g.phase == SwipePhase.outro);
      await frames(t, 30);
      await snap('tf_swipe/end_$w');
      await close(t);
    });

    testWidgets('tf_swipe calm $w', (t) async {
      final s = GameSession(items: _claims(sacred: true), sacred: true, settings: const GameSettings(calm: true));
      await open(t, size, TfSwipeView(session: s, silent: true), s);
      await t.tap(find.byKey(const ValueKey('swipe.yes')));
      await frames(t, 11);
      await snap('tf_swipe/calm_$w');
      await close(t);
    });

    testWidgets('quiz_rush $w', (t) async {
      final s = GameSession(items: _questions(), settings: const GameSettings(timerS: 60));
      await open(t, size, QuizRushView(session: s, silent: true), s, age: GameAge.teen);
      final g = t.state<QuizRushViewState>(find.byType(QuizRushView)).game;
      Future<void> answer({bool right = true}) async {
        await until(t, () => g.open);
        final finger = await t.startGesture(t.getCenter(find.text(g.options.firstWhere((o) => o.right == right).text, findRichText: true).last));
        await t.pump(const Duration(milliseconds: 16));
        await finger.up();
      }

      await snap('quiz_rush/start_$w');
      for (var i = 0; i < 4; i++) {
        await answer();
        await frames(t, 60);
      }
      await answer();
      await frames(t, 13);
      await snap('quiz_rush/level_$w');
      await frames(t, 70);
      await snap('quiz_rush/true_false_$w');
      await answer(right: false);
      await frames(t, 12);
      await snap('quiz_rush/miss_$w');
      await until(t, () => g.phase == RushPhase.lesson);
      await frames(t, 30);
      await snap('quiz_rush/lesson_$w');
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await until(t, () => g.seconds.value < 4.1 && g.phase == RushPhase.ask);
      await snap('quiz_rush/last_seconds_$w');
      await until(t, () => g.phase == RushPhase.outro);
      await frames(t, 30);
      await snap('quiz_rush/end_$w');
      await close(t);
    });

    testWidgets('quiz_rush calm $w', (t) async {
      final s = GameSession(items: _questions(sacred: true), sacred: true, settings: const GameSettings(timerS: 60, calm: true));
      await open(t, size, QuizRushView(session: s, silent: true), s);
      await snap('quiz_rush/calm_$w');
      await close(t);
    });

    testWidgets('memory_match $w', (t) async {
      final s = GameSession(items: [_planets()], seed: 3);
      await open(t, size, MemoryMatchView(session: s, silent: true), s);
      final g = t.state<MemoryMatchViewState>(find.byType(MemoryMatchView)).game;
      Future<void> tap(int pair, bool a) => t.tap(find.byKey(ValueKey('memo.${g.board}.${g.cards.indexWhere((c) => c.pair == pair && c.first == a)}')));
      await until(t, () => g.phase == MemoPhase.deal || g.phase == MemoPhase.peek);
      await snap('memory_match/deal_$w');
      await until(t, () => g.phase == MemoPhase.peek && g.cards.every((c) => c.face == 1));
      await snap('memory_match/peek_$w');
      await until(t, () => g.phase == MemoPhase.play && g.cards.every((c) => c.face == 0));
      await tap(0, true);
      await frames(t, 9);
      await snap('memory_match/flip_$w');
      await frames(t, 20);
      await tap(0, false);
      await frames(t, 30);
      await snap('memory_match/pair_$w');
      await frames(t, 60);
      // b1 and b2 become known, then a known miss
      for (final (a, b) in [(1, 2), (3, 1)]) {
        await tap(a, true);
        await frames(t, 30);
        await tap(b, false);
        await until(t, () => g.phase == MemoPhase.play && g.cards.every((c) => c.found || c.face == 0));
      }
      await tap(1, true);
      await frames(t, 30);
      await tap(2, false);
      await frames(t, 30);
      await snap('memory_match/known_miss_$w');
      await until(t, () => g.phase == MemoPhase.play);
      for (final p in [1, 2, 3]) {
        await frames(t, 40);
        await tap(p, true);
        await frames(t, 30);
        await tap(p, false);
        await frames(t, 70);
      }
      await until(t, () => g.phase == MemoPhase.outro);
      await frames(t, 30);
      await snap('memory_match/end_$w');
      await close(t);
    });

    testWidgets('memory_match sixteen $w', (t) async {
      final s = GameSession(items: [_eight()], seed: 5);
      await open(t, size, MemoryMatchView(session: s, silent: true), s, age: GameAge.teen);
      final g = t.state<MemoryMatchViewState>(find.byType(MemoryMatchView)).game;
      await until(t, () => g.phase == MemoPhase.peek && g.cards.every((c) => c.face == 1));
      await snap('memory_match/sixteen_$w');
      await close(t);
    });
  }
}
