// VISUAL review renders of Catch Basket (hubs E1): the start, mid-wave with a combo, a miss and the end, at 390 and
// 1360 wide, plus the four scenes, into test/visual/goldens/games_catch_*.png. Not a CI suite; compared by eye.
//
//   flutter test test/visual/games_catch_basket_golden_test.dart --update-goldens --concurrency=1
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
import 'package:flutter_education_app/features/games/templates/catch_basket/catch_basket_game.dart';
import 'package:flutter_education_app/features/games/templates/catch_basket/catch_basket_view.dart';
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
  final mine = File('docs/hubs/strings/new_e1.json');
  if (mine.existsSync()) translation.addAll(jsonDecode(mine.readAsStringSync()) as Map<String, dynamic>);
}

GameItem _mcq(int n, String ar, String en, List<(String, String)> options, int answer, {GameText why = const GameText(null, null)}) => GameItem(
      n: n,
      type: ItemType.mcq,
      prompt: GameText(ar, en),
      explain: why,
      body: {
        'options': [for (final o in options) {'text': AppConfig.lang == 'ar' ? o.$1 : o.$2}],
        'answer': answer,
        'show': [for (var i = 0; i < options.length; i++) i],
      },
    );

List<GameItem> _items() => [
      _mcq(0, 'ما عاصمة مصر؟', 'What is the capital of Egypt?', const [('الإسكندرية', 'Alexandria'), ('القاهرة', 'Cairo'), ('الجيزة', 'Giza'), ('أسوان', 'Aswan')], 1,
          why: const GameText('القاهرة أكبر مدن مصر ومقر الحكومة.', 'Cairo is the largest city of Egypt and the seat of its government.')),
      _mcq(1, '٧ × ٨ = ؟', '7 × 8 = ?', const [('54', '54'), ('56', '56'), ('64', '64'), ('48', '48')], 1),
      GameItem(n: 2, type: ItemType.trueFalse, prompt: const GameText('الشمس نجم', 'The Sun is a star'), body: const {'answer': true}),
      GameItem(
        n: 3,
        type: ItemType.classify,
        prompt: const GameText('في جملة: كتبَ الطالبُ الدرسَ في الفصلِ', 'In: the student wrote the lesson in class'),
        body: const {
          'buckets': [
            {'key': 'raf', 'label': {'ar': 'الكلمات المرفوعة', 'en': 'nominative words'}},
            {'key': 'nasb', 'label': {'ar': 'الكلمات المنصوبة', 'en': 'accusative words'}},
          ],
          'tokens': [
            {'text': 'الطالبُ', 'bucket': 'raf'},
            {'text': 'الدرسَ', 'bucket': 'nasb'},
            {'text': 'المعلّمُ', 'bucket': 'raf'},
            {'text': 'الكتابَ', 'bucket': 'nasb'},
            {'text': 'الولدُ', 'bucket': 'raf'},
            {'text': 'الوردةَ', 'bucket': 'nasb'},
          ],
        },
      ),
    ];

final _shot = GlobalKey();

void main() {
  setUpAll(_loadFonts);

  Future<CatchBasketViewState> open(WidgetTester tester, Size size, GameSession session, {GameAge age = GameAge.kids, bool calm = false, bool touch = false, bool reduced = false}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(layoutHost(
        RepaintBoundary(
          key: _shot,
          child: MediaQuery(
            data: MediaQueryData(size: size, disableAnimations: reduced),
            child: Material(child: AgeThemeScope(theme: AgeTheme.build(age, calm: calm), child: CatchBasketView(session: session, silent: true, touch: touch))),
          ),
        ),
        scale: 1,
        scaffold: false));
    session.start();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    return tester.state<CatchBasketViewState>(find.byType(CatchBasketView));
  }

  Future<void> frames(WidgetTester t, int n) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
  }

  /// Plays until [stop]: goes under the [right] (or a wrong) fruit that is nearest to the rim and dodges the others.
  Future<void> play(WidgetTester t, CatchBasketGame g, bool Function() stop, {bool right = true}) async {
    for (var i = 0; i < 6000 && !stop(); i++) {
      CatchFruit? next;
      for (final f in g.fruits) {
        if (f.inAir && f.y < g.rimY && (next == null || f.y > next.y)) next = f;
      }
      if (g.phase == CatchPhase.play && next != null) {
        final away = next.x > g.field.center.dx ? g.field.left : g.field.right;
        final goal = next.correct == right ? next.x : away;
        g.moveTo(g.basketX + (goal - g.basketX).clamp(-16.0, 16.0));
      }
      await t.pump(const Duration(milliseconds: 16));
    }
  }

  Future<void> snap(String name) => expectLater(find.byKey(_shot), matchesGoldenFile('goldens/games_catch_$name.png'));

  for (final (name, size, lang) in const [('390', Size(390, 844), 'ar'), ('1360', Size(1360, 850), 'ar')]) {
    testWidgets('catch $name', (tester) async {
      AppConfig.lang = lang;
      final s = GameSession(items: _items(), settings: const GameSettings(speed: 3, timerS: 180), seed: 5);
      final v = await open(tester, size, s, touch: name == '390');
      final g = v.game;
      await frames(tester, 30);
      await snap('start_$name');
      // the last wave: the classify groups, with a combo behind them
      await play(tester, g, () => g.waveIndex == 3 && g.phase == CatchPhase.play && g.combo >= 4);
      await frames(tester, 5);
      await snap('combo_$name');
      await frames(tester, 40);
      await play(tester, g, () => g.phase == CatchPhase.play && g.fruits.where((f) => f.inAir && f.y > g.field.top + 60).length >= 2);
      await snap('wave_$name');
      await play(tester, g, () => g.phase == CatchPhase.outro);
      await frames(tester, 22);
      await snap('clear_$name');
      await play(tester, g, () => g.phase == CatchPhase.finale);
      await frames(tester, 100);
      await snap('finale_$name');
      await play(tester, g, () => g.phase == CatchPhase.won);
      await frames(tester, 34);
      await snap('end_$name');
      await tester.pumpWidget(const SizedBox());
      s.dispose();
    });

    testWidgets('catch miss $name', (tester) async {
      AppConfig.lang = lang;
      final s = GameSession(items: _items(), settings: const GameSettings(speed: 3), seed: 5);
      final v = await open(tester, size, s, age: GameAge.teen, touch: name == '390');
      await play(tester, v.game, () => v.game.phase == CatchPhase.lesson, right: false);
      await frames(tester, 14);
      await snap('wrong_$name');
      await frames(tester, 40);
      await snap('miss_$name');
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final (name, age, calm) in const [('garden', GameAge.adult, true), ('sand', GameAge.adult, false)]) {
    testWidgets('catch $name', (tester) async {
      AppConfig.lang = 'en';
      final s = GameSession(items: _items(), settings: const GameSettings(speed: 3), seed: 2);
      final v = await open(tester, const Size(390, 844), s, age: age, calm: calm);
      final g = v.game;
      await play(tester, g, () => g.waveIndex == 1 && g.phase == CatchPhase.play && g.fruits.where((f) => f.inAir && f.y > g.field.top + 60).length >= 2);
      await snap(name);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('catch phone on its side', (tester) async {
    AppConfig.lang = 'ar';
    final s = GameSession(items: _items(), settings: const GameSettings(speed: 3), seed: 2);
    final v = await open(tester, const Size(780, 360), s, touch: true);
    final g = v.game;
    await play(tester, g, () => g.phase == CatchPhase.play && g.fruits.where((f) => f.inAir && f.y > g.field.top + 30).length >= 2);
    await snap('side');
    await play(tester, g, () => g.phase == CatchPhase.lesson, right: false);
    await frames(tester, 40);
    await snap('side_miss');
    await tester.pumpWidget(const SizedBox());
  });
}
