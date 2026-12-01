// VISUAL review renders of Rocket Shooter (v5 G3): a wave, an explosion, a boss, the end cards, a phone on its
// side and Reduce motion, into test/visual/goldens/games_shooter_*.png. Not a CI suite; compared by eye.
//
//   flutter test test/visual/games_rocket_shooter_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/game_input.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/templates/rocket_shooter/rocket_shooter_game.dart';
import 'package:flutter_education_app/features/games/templates/rocket_shooter/rocket_shooter_view.dart';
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
}

GameItem _mcq(int n, String ar, String en, List<(String, String)> options, int answer) => GameItem(
      n: n,
      type: ItemType.mcq,
      prompt: GameText(ar, en),
      body: {
        'options': [for (final o in options) {'text': AppConfig.lang == 'ar' ? o.$1 : o.$2}],
        'answer': answer,
        'show': [for (var i = 0; i < options.length; i++) (i + 1) % options.length],
      },
    );

GameItem _multi(int n) => GameItem(
      n: n,
      type: ItemType.selectAll,
      prompt: const GameText('أيّ هذه الكواكب صخري؟', 'Which of these planets are rocky?'),
      body: {
        'options': [
          for (final o in AppConfig.lang == 'ar' ? ['المريخ', 'المشتري', 'الأرض', 'زحل', 'عطارد'] : ['Mars', 'Jupiter', 'Earth', 'Saturn', 'Mercury']) {'text': o},
        ],
        'answers': [0, 2, 4],
        'show': [0, 1, 2, 3, 4],
      },
    );

List<GameItem> _items() => [
      _mcq(0, 'ما عاصمة مصر؟', 'What is the capital of Egypt?', const [('القاهرة', 'Cairo'), ('الإسكندرية', 'Alexandria'), ('الجيزة', 'Giza')], 0),
      _mcq(1, 'كم يساوي ٧ × ٨؟', 'What is 7 × 8?', const [('54', '54'), ('56', '56'), ('64', '64'), ('48', '48')], 1),
      _mcq(2, 'ما أكبر كواكب المجموعة الشمسية؟', 'Which is the largest planet of the solar system?',
          const [('المشتري', 'Jupiter'), ('زحل', 'Saturn'), ('الأرض', 'Earth'), ('نبتون', 'Neptune')], 0),
      GameItem(n: 3, type: ItemType.trueFalse, prompt: const GameText('الشمس نجم.', 'The Sun is a star.'), body: const {'answer': true}),
      _multi(4),
    ];

final _shot = GlobalKey();

void main() {
  setUpAll(_loadFonts);

  Future<RocketShooterViewState> open(WidgetTester tester, Size size, GameSession session,
      {String lang = 'ar', GameAge age = GameAge.teen, bool touch = false, bool reduced = false}) async {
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
            child: Material(child: AgeThemeScope(theme: AgeTheme.build(age), child: RocketShooterView(session: session, silent: true, touch: touch))),
          ),
        ),
        scale: 1,
        scaffold: false));
    session.start();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    return tester.state<RocketShooterViewState>(find.byType(RocketShooterView));
  }

  Future<void> until(WidgetTester t, bool Function() ok, {int ms = 16}) async {
    for (var i = 0; i < 2000 && !ok(); i++) {
      await t.pump(Duration(milliseconds: ms));
    }
  }

  Future<void> frames(WidgetTester t, int n) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
  }

  Future<void> snap(WidgetTester tester, String name) async {
    await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/games_shooter_$name.png'));
  }

  /// Flies under the target that is right (or wrong) and shoots it.
  Future<void> shoot(WidgetTester t, RocketShooterViewState v, {bool right = true, int settle = 0}) async {
    final g = v.game;
    await until(t, () => g.phase == ShooterPhase.play && g.targets.any((x) => x.correct == right && x.state == ShooterTargetState.live && x.alpha > 0.9 && x.y > g.escapeY * 0.42));
    final target = g.targets.firstWhere((x) => x.correct == right && x.state == ShooterTargetState.live && x.alpha > 0.9);
    // a boss slides: shoot again until the shot lands
    for (var i = 0; i < 30 && target.state == ShooterTargetState.live; i++) {
      g.moveTo(target.x);
      v.input.tap(GameAction.fire);
      await frames(t, 3);
      for (var k = 0; k < 60 && target.state == ShooterTargetState.live && g.bulletCount > 0; k++) {
        await frames(t, 1);
      }
    }
    await frames(t, settle);
  }

  const sizes = {'phone': Size(390, 800), 'desktop': Size(1280, 800)};

  for (final e in sizes.entries) {
    final lang = e.key == 'phone' ? 'ar' : 'en';
    testWidgets('shooter gameplay ${e.key}', (tester) async {
      AppConfig.lang = lang;
      final s = GameSession(items: _items(), settings: const GameSettings(speed: 3, timerS: 90));
      final v = await open(tester, e.value, s, lang: lang, touch: e.key == 'phone');
      // two right hits first, so the combo shows, then the third wave with a shot on its way
      await shoot(tester, v, settle: 70);
      await shoot(tester, v, settle: 70);
      final g = v.game;
      await until(tester, () => g.phase == ShooterPhase.play && g.targets.first.y > g.escapeY * 0.5);
      g.moveTo(g.targets.firstWhere((x) => x.correct).x - 6);
      v.input.tap(GameAction.fire);
      await frames(tester, 5);
      await snap(tester, 'play_${e.key}');
      await tester.pumpWidget(const SizedBox());
      s.dispose();
    });

    testWidgets('shooter explosion ${e.key}', (tester) async {
      AppConfig.lang = lang;
      final s = GameSession(items: _items(), settings: const GameSettings(speed: 3));
      final v = await open(tester, e.value, s, lang: lang, touch: e.key == 'phone');
      await shoot(tester, v, settle: 6);
      await snap(tester, 'boom_${e.key}');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('shooter boss ${e.key}', (tester) async {
      AppConfig.lang = lang;
      final s = GameSession(items: [_multi(0), ..._items().take(2).map((i) => GameItem(n: i.n + 1, type: i.type, prompt: i.prompt, body: i.body))], settings: const GameSettings(speed: 3));
      final v = await open(tester, e.value, s, lang: lang, touch: e.key == 'phone');
      final g = v.game;
      // the boss is the only select_all: play up to it
      while (!(g.wave?.boss ?? false)) {
        await shoot(tester, v, settle: 80);
        await until(tester, () => g.phase == ShooterPhase.play || g.phase == ShooterPhase.intro);
        await frames(tester, 2);
      }
      await until(tester, () => g.phase == ShooterPhase.intro && g.wave!.boss);
      await frames(tester, 34);
      await snap(tester, 'boss_intro_${e.key}');
      await shoot(tester, v, settle: 5);
      await snap(tester, 'boss_${e.key}');
      await shoot(tester, v, right: false, settle: 30);
      await snap(tester, 'boss_wrong_${e.key}');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('shooter results ${e.key}', (tester) async {
      AppConfig.lang = lang;
      GameSession? done;
      final s = GameSession(items: _items().take(3).toList(), settings: const GameSettings(speed: 3), onFinished: (x) => done = x);
      final v = await open(tester, e.value, s, lang: lang, touch: e.key == 'phone');
      for (var i = 0; i < 3; i++) {
        await shoot(tester, v, settle: 70);
      }
      await until(tester, () => v.game.phase == ShooterPhase.won);
      await frames(tester, 40);
      await snap(tester, 'won_${e.key}');
      await until(tester, () => done != null);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('shooter wrong hit and lost, phone', (tester) async {
    AppConfig.lang = 'ar';
    final s = GameSession(items: _items(), settings: const GameSettings(speed: 3));
    final v = await open(tester, sizes['phone']!, s, touch: true);
    await shoot(tester, v, right: false, settle: 16);
    await snap(tester, 'wrong_phone');
    await shoot(tester, v, right: false, settle: 60);
    await shoot(tester, v, right: false, settle: 30);
    await snap(tester, 'lost_phone');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('shooter phone on its side, kids', (tester) async {
    AppConfig.lang = 'en';
    final s = GameSession(items: _items(), settings: const GameSettings(speed: 3));
    final v = await open(tester, const Size(780, 360), s, lang: 'en', age: GameAge.kids, touch: true);
    final g = v.game;
    await until(tester, () => g.phase == ShooterPhase.play && g.targets.first.y > g.escapeY * 0.55);
    await snap(tester, 'side_kids');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('shooter adult tablet, six options', (tester) async {
    AppConfig.lang = 'ar';
    final six = _mcq(0, 'أيّ هذه الكلمات فعل ماضٍ؟', 'Which word is a past verb?',
        const [('كتبَ', 'wrote'), ('يكتبُ', 'writes'), ('اكتبْ', 'write'), ('كاتب', 'writer'), ('مكتوب', 'written'), ('كتابة', 'writing')], 0);
    final s = GameSession(items: [six], settings: const GameSettings(speed: 3));
    final v = await open(tester, const Size(360, 720), s, age: GameAge.adult, touch: true);
    final g = v.game;
    await until(tester, () => g.phase == ShooterPhase.play && g.targets.first.y > g.escapeY * 0.6);
    await snap(tester, 'six_adult');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('shooter reduce motion', (tester) async {
    AppConfig.lang = 'en';
    final s = GameSession(items: _items(), settings: const GameSettings(speed: 3));
    final v = await open(tester, sizes['phone']!, s, lang: 'en', reduced: true);
    await shoot(tester, v, settle: 6);
    expect(v.game.particleCount, 0);
    await snap(tester, 'reduced_phone');
    await tester.pumpWidget(const SizedBox());
  });
}
