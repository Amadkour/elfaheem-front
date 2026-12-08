// VISUAL review renders of Hubs U1 at 390 and 1360 wide: the shooter's three guns, the moment a gun is earned, the
// bubbles, a held shield with slow time, Reduce motion and the end card (docs/hubs/proof/rocket_shooter/), and the
// result page with "what you missed", ar / en, light / dark (docs/hubs/proof/result/). Not a CI suite; looked at by eye.
//
//   flutter test test/visual/hubs_u1_golden_test.dart --update-goldens --concurrency=1
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/game_input.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/shell/game_result.dart';
import 'package:flutter_education_app/features/games/shell/game_scene.dart';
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
  // the task's strings, until they are folded in
  final mine = File('docs/hubs/strings/new_u1.json');
  if (mine.existsSync()) translation.addAll(jsonDecode(mine.readAsStringSync()) as Map<String, dynamic>);
}

/// Questions of the real banks (data/games_seed/banks: general, science, nahw).
GameItem _mcq(int n, String q, List<String> o, int answer, {String why = ''}) => GameItem(
    n: n, id: n + 1, type: ItemType.mcq, prompt: GameText(q, q), explain: GameText(why, why), body: {'options': [for (final x in o) {'text': x}], 'answer': answer});

List<GameItem> _questions() => [
      for (var i = 0; i < 12; i++)
        switch (i % 4) {
          0 => _mcq(i, 'ما عاصمة مصر؟', const ['الإسكندرية', 'القاهرة', 'الجيزة'], 1),
          1 => _mcq(i, 'أي كوكب يُعرف بالكوكب الأحمر؟', const ['المريخ', 'زحل', 'عطارد'], 0),
          2 => _mcq(i, 'كم يساوي ٧ × ٨؟', const ['54', '56', '64'], 1),
          _ => _mcq(i, 'ما علامة الرفع الأصلية؟', const ['الفتحة', 'الكسرة', 'الضمة'], 2),
        },
    ];

List<GameMissed> _missed(String lang) => lang == 'ar'
    ? const [
        GameMissed(prompt: 'ما عاصمة مصر؟', yours: 'الإسكندرية', right: 'القاهرة', explain: 'القاهرة أكبر مدن مصر ومقر الحكومة.', ref: QuestionRef('game_item', '1')),
        GameMissed(prompt: 'أي الكلمات الآتية مرفوعة؟', yours: 'الطالبُ، الدرسَ', right: 'الطالبُ، المعلمُ، العلمُ', ref: QuestionRef('game_item', '2')),
        GameMissed(prompt: 'يجري نهر النيل من الشمال إلى الجنوب.', unanswered: true, right: 'خطأ', explain: 'ينبع النيل من الجنوب ويصب في البحر المتوسط شمالًا.', ref: QuestionRef('game_item', '3')),
        GameMissed(prompt: 'كم يساوي ٧ × ٨؟', yours: '54', right: '56', ref: QuestionRef('game_item', '4')),
      ]
    : const [
        GameMissed(prompt: 'What is the capital of Egypt?', yours: 'Alexandria', right: 'Cairo', explain: 'Cairo is the largest city of Egypt and the seat of its government.', ref: QuestionRef('game_item', '1')),
        GameMissed(prompt: 'Which of these planets are rocky?', yours: 'Mars, Jupiter', right: 'Mars, Earth, Mercury', ref: QuestionRef('game_item', '2')),
        GameMissed(prompt: 'The Nile flows from north to south.', unanswered: true, right: 'False', explain: 'The Nile rises in the south and reaches the Mediterranean in the north.', ref: QuestionRef('game_item', '3')),
        GameMissed(prompt: 'What is 7 × 8?', yours: '54', right: '56', ref: QuestionRef('game_item', '4')),
      ];

final _shot = GlobalKey();
final _prodColors = jsonDecode(File('test/visual/fixtures/theme_production.json').readAsStringSync()) as Map<String, dynamic>;

void main() {
  setUpAll(_loadFonts);
  setUp(() => AppConfig.lang = 'ar');

  void sized(WidgetTester t, Size size) {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    addTearDown(() {
      t.view.resetPhysicalSize();
      t.view.resetDevicePixelRatio();
    });
  }

  Future<RocketShooterViewState> open(WidgetTester t, Size size, GameSession s, {int gun = 1, bool reduced = false}) async {
    sized(t, size);
    await t.pumpWidget(layoutHost(
        RepaintBoundary(
          key: _shot,
          child: MediaQuery(
            data: MediaQueryData(size: size, disableAnimations: reduced),
            child: Material(
                child: AgeThemeScope(
                    theme: AgeTheme.build(GameAge.teen), child: RocketShooterView(session: s, silent: true, touch: size.width < 600, gun: gun))),
          ),
        ),
        scale: 1,
        scaffold: false));
    s.start();
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    return t.state<RocketShooterViewState>(find.byType(RocketShooterView));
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

  /// Flies under the right (or a wrong) capsule and shoots it.
  Future<void> shoot(WidgetTester t, RocketShooterViewState v, {bool right = true, int settle = 0}) async {
    final g = v.game;
    bool ok(ShooterTarget x) => x.correct == right && x.state == ShooterTargetState.live && x.alpha > 0.9 && x.y > g.escapeY * 0.4;
    await until(t, () => g.phase == ShooterPhase.play && g.targets.any(ok));
    final target = g.targets.firstWhere(ok);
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

  /// Under the bubble until a bolt takes it (the volley ends there: nothing above it is answered).
  Future<void> takeBubble(WidgetTester t, RocketShooterViewState v) async {
    final g = v.game;
    for (var i = 0; i < 300 && g.bubble != null; i++) {
      g.moveTo(g.bubbleAt.dx);
      v.input.tap(GameAction.fire);
      await frames(t, 3);
    }
  }

  for (final (w, size) in const [('390', Size(390, 844)), ('1360', Size(1360, 850))]) {
    for (final gun in const [1, 2, 3]) {
      testWidgets('shooter gun $gun $w', (t) async {
        final s = GameSession(items: _questions(), settings: const GameSettings(speed: 3, bossEvery: 0));
        final v = await open(t, size, s, gun: gun);
        final g = v.game;
        await until(t, () => g.phase == ShooterPhase.play && g.targets.first.y > g.escapeY * 0.45);
        // the volley on its way to the right capsule
        final right = g.targets.firstWhere((x) => x.correct);
        g.moveTo(right.x);
        v.input.tap(GameAction.fire);
        await frames(t, 2);
        await snap('rocket_shooter/gun${gun}_$w');
        await close(t);
      });
    }

    testWidgets('shooter gun earned, bubble, shield + slow, end $w', (t) async {
      final s = GameSession(items: _questions(), settings: const GameSettings(speed: 2, bossEvery: 0));
      final v = await open(t, size, s);
      final g = v.game;
      // one miss first, so the bubble of the second question is the shield
      await shoot(t, v, right: false, settle: 90);
      await until(t, () => g.waveIndex == 1 && g.phase == ShooterPhase.play && g.bubble != null);
      await until(t, () => (g.bubbleAt.dx - size.width / 2).abs() < size.width * 0.3);
      await snap('rocket_shooter/bubble_$w');
      await takeBubble(t, v);
      await frames(t, 12);
      await snap('rocket_shooter/shield_$w');
      // five right in a row: the twin guns
      var slow = false;
      for (var k = 0; k < 4; k++) {
        final wave = g.waveIndex;
        await shoot(t, v, settle: 20);
        await until(t, () => g.waveIndex == wave + 1 && g.phase == ShooterPhase.play);
        // the shield is held, so the next bubble is slow time
        if (g.bubble != null) {
          await takeBubble(t, v);
          if (g.slowed && !slow) {
            slow = true;
            await frames(t, 10);
            await snap('rocket_shooter/slow_$w');
          }
        }
      }
      expect(slow, isTrue);
      await shoot(t, v, settle: 9);
      expect(g.gun, 2);
      await snap('rocket_shooter/gun_earned_$w');
      await frames(t, 90);
      for (var k = g.waveIndex; k < g.waves.length; k++) {
        await shoot(t, v, settle: 80);
      }
      await until(t, () => g.phase == ShooterPhase.won);
      await frames(t, 50);
      await snap('rocket_shooter/end_$w');
      await close(t);
    });

    testWidgets('shooter Reduce motion: gun 3 with a shield $w', (t) async {
      final s = GameSession(items: _questions(), settings: const GameSettings(speed: 2, bossEvery: 0));
      final v = await open(t, size, s, gun: 3, reduced: true);
      final g = v.game;
      await shoot(t, v, right: false, settle: 90);
      await until(t, () => g.waveIndex == 1 && g.phase == ShooterPhase.play && g.bubble != null);
      await takeBubble(t, v);
      await until(t, () => g.targets.first.y > g.escapeY * 0.45);
      g.moveTo(g.targets.firstWhere((x) => x.correct).x);
      v.input.tap(GameAction.fire);
      await frames(t, 2);
      await snap('rocket_shooter/reduced_$w');
      await close(t);
    });

    for (final lang in const ['ar', 'en']) {
      for (final dark in const [false, true]) {
        testWidgets('result with what you missed $w $lang ${dark ? 'dark' : 'light'}', (t) async {
          AppConfig.lang = lang;
          // tall enough for the whole page: the card, then the missed questions
          sized(t, Size(size.width, 1500));
          final theme = ThemeConfigProvider(api: ApiClient())..debugUseColors(_prodColors);
          await t.pumpWidget(ThemeConfigScope(
            provider: theme,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: theme.materialTheme(dark: false),
              darkTheme: theme.materialTheme(dark: true),
              themeMode: dark ? ThemeMode.dark : ThemeMode.light,
              builder: (context, w) => Directionality(textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr, child: w!),
              home: RepaintBoundary(
                key: _shot,
                child: Scaffold(
                  body: GameSceneBackdrop(
                    theme: gameSceneTheme('night', dark: dark),
                    child: SizedBox.expand(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxl + AppSpace.md, AppSpace.md, AppSpace.xl),
                        child: Center(
                          child: GameFinishView(
                            score: 8,
                            max: 12,
                            stars: 2,
                            theme: 'night',
                            gameTitle: lang == 'ar' ? 'رامي الصواريخ' : 'Rocket shooter',
                            points: 30,
                            coins: 2,
                            rankToday: 4,
                            upgrade: (icon: Icons.rocket_launch_rounded, label: 'hub_shooter_kept_2'.tr),
                            missed: _missed(lang),
                            canHide: true,
                            onHide: (_) async => false,
                            onReplay: () {},
                            onDone: () {},
                            onBoard: () {},
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ));
          await frames(t, 120);
          await snap('result/missed_${w}_${lang}_${dark ? 'dark' : 'light'}');
          await close(t);
        });
      }
    }
  }
}
