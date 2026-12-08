// VISUAL review renders of Jump Runner (hubs E2): the start, the road, the signs, a combo, a stumble, a lesson and the
// end, at 390 and 1360 wide, the owl's frames and the other scenes, into test/visual/goldens/games_run_*.png. Not a CI
// suite; compared by eye.
//
//   flutter test test/visual/games_jump_runner_golden_test.dart --update-goldens --concurrency=1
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
import 'package:flutter_education_app/features/games/templates/jump_runner/jump_runner_art.dart';
import 'package:flutter_education_app/features/games/templates/jump_runner/jump_runner_game.dart';
import 'package:flutter_education_app/features/games/templates/jump_runner/jump_runner_round.dart';
import 'package:flutter_education_app/features/games/templates/jump_runner/jump_runner_view.dart';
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
  final mine = File('docs/hubs/strings/new_e2.json');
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
            {'key': 'raf', 'label': {'ar': 'مرفوع', 'en': 'nominative'}},
            {'key': 'nasb', 'label': {'ar': 'منصوب', 'en': 'accusative'}},
            {'key': 'jar', 'label': {'ar': 'مجرور', 'en': 'genitive'}},
          ],
          'tokens': [
            {'text': 'الطالبُ', 'bucket': 'raf'},
            {'text': 'الدرسَ', 'bucket': 'nasb'},
            {'text': 'الفصلِ', 'bucket': 'jar'},
          ],
        },
      ),
      GameItem(
        n: 4,
        type: ItemType.sequence,
        prompt: const GameText('رتّب كلمات الجملة', 'Put the words in order'),
        body: {
          'mode': 'order',
          'unit': 'word',
          'tokens': const ['ذهبَ', 'الولدُ', 'إلى', 'المدرسةِ', 'صباحًا'],
          'blanks': const [0, 1, 2, 3, 4],
          'eq': const [0, 1, 2, 3, 4],
          'extra': const ['الليل'],
          'show': const [2, 4, 0, 3, 5, 1],
        },
      ),
    ];

final _shot = GlobalKey();

void main() {
  setUpAll(_loadFonts);

  void sized(WidgetTester tester, Size size) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Future<JumpRunnerViewState> open(WidgetTester tester, Size size, GameSession session, {GameAge age = GameAge.kids, bool calm = false, bool touch = false, bool reduced = false}) async {
    sized(tester, size);
    await tester.pumpWidget(layoutHost(
        RepaintBoundary(
          key: _shot,
          child: MediaQuery(
            data: MediaQueryData(size: size, disableAnimations: reduced),
            child: Material(child: AgeThemeScope(theme: AgeTheme.build(age, calm: calm), child: JumpRunnerView(session: session, silent: true, touch: touch))),
          ),
        ),
        scale: 1,
        scaffold: false));
    session.start();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    return tester.state<JumpRunnerViewState>(find.byType(JumpRunnerView));
  }

  Future<void> frames(WidgetTester t, int n) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
  }

  /// Plays until [stop]: the owl runs to the [right] (or a wrong) sign by itself.
  Future<void> play(WidgetTester t, JumpRunnerGame g, bool Function() stop, {bool right = true}) async {
    for (var i = 0; i < 12000 && !stop(); i++) {
      if (g.hud.value.options.isNotEmpty) g.chase(g.hud.value.options.firstWhere((o) => o.correct == right).value);
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(stop(), isTrue);
  }

  Future<void> snap(String name) => expectLater(find.byKey(_shot), matchesGoldenFile('goldens/games_run_$name.png'));

  testWidgets('the owl', (tester) async {
    sized(tester, const Size(1320, 900));
    await tester.pumpWidget(layoutHost(
        RepaintBoundary(
          key: _shot,
          child: Builder(builder: (context) {
            final look = runLookOf(context, AgeTheme.build(GameAge.kids));
            return ColoredBox(color: look.far, child: SizedBox.expand(child: CustomPaint(painter: _Cells(look))));
          }),
        ),
        scale: 1,
        scaffold: false));
    await snap('owl');
  });

  for (final (name, size) in const [('390', Size(390, 844)), ('1360', Size(1360, 850))]) {
    testWidgets('run $name', (tester) async {
      AppConfig.lang = 'ar';
      final s = GameSession(items: _items(), settings: const GameSettings(speed: 3, timerS: 300), seed: 5);
      final v = await open(tester, size, s, touch: name == '390');
      final g = v.game;
      await play(tester, g, () => g.nextThing != null && g.nextThing!.$1 < size.width * 0.5);
      await snap('start_$name');
      await play(tester, g, () => g.gate?.state == RunGateState.hold);
      await frames(tester, 20);
      await snap('signs_$name');
      await play(tester, g, () => g.stepIndex == 1 && !g.grounded && g.nextThing != null && g.nextThing!.$1 < g.lane * 0.4);
      await snap('jump_$name');
      await play(tester, g, () => g.combo == 3);
      await frames(tester, 5);
      await snap('combo_$name');
      await play(tester, g, () => g.current?.mode == RunMode.sort && g.gate?.state == RunGateState.come && g.gate!.x < g.owlX + g.lane * 1.2);
      await snap('sort_$name');
      await play(tester, g, () => g.current?.mode == RunMode.word && g.current!.unit == 2 && g.gate?.state == RunGateState.hold);
      await frames(tester, 10);
      await snap('words_$name');
      await play(tester, g, () => g.phase == RunPhase.finale);
      await frames(tester, 150);
      await snap('finale_$name');
      await play(tester, g, () => g.phase == RunPhase.won);
      await frames(tester, 34);
      await snap('end_$name');
      await tester.pumpWidget(const SizedBox());
      s.dispose();
    });

    testWidgets('run miss $name', (tester) async {
      AppConfig.lang = 'ar';
      final s = GameSession(items: _items(), settings: const GameSettings(speed: 3), seed: 5);
      final v = await open(tester, size, s, age: GameAge.teen, touch: name == '390');
      await play(tester, v.game, () => v.game.phase == RunPhase.lesson, right: false);
      await frames(tester, 8);
      await snap('stumble_$name');
      await frames(tester, 46);
      await snap('lesson_$name');
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final (name, age, calm) in const [('garden', GameAge.adult, true), ('sand', GameAge.adult, false)]) {
    testWidgets('run $name', (tester) async {
      AppConfig.lang = 'en';
      final s = GameSession(items: _items(), settings: const GameSettings(speed: 3), seed: 2);
      final v = await open(tester, const Size(390, 844), s, age: age, calm: calm);
      final g = v.game;
      await play(tester, g, () => g.stepIndex == 2 && (g.nextThing?.$2.duck ?? false) && g.nextThing!.$1 < g.lane * 0.6);
      await snap(name);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('run phone on its side', (tester) async {
    AppConfig.lang = 'ar';
    final s = GameSession(items: _items(), settings: const GameSettings(speed: 3), seed: 2);
    final v = await open(tester, const Size(780, 360), s, touch: true);
    final g = v.game;
    await play(tester, g, () => g.gate?.state == RunGateState.hold);
    await frames(tester, 10);
    await snap('side');
    await play(tester, g, () => g.phase == RunPhase.lesson, right: false);
    await frames(tester, 40);
    await snap('side_lesson');
    await tester.pumpWidget(const SizedBox());
  });
}

/// Every frame of the owl and everything on the road, in a grid.
class _Cells extends CustomPainter {
  _Cells(this.look);
  final RunLook look;

  @override
  void paint(Canvas canvas, Size size) {
    var x = 0.0, y = 0.0, row = 0.0;
    for (final c in [...RunOwl.cells(look, 1), ...runPropCells(look, 160)]) {
      if (x + c.size.width > size.width) {
        x = 0;
        y += row;
        row = 0;
      }
      canvas.save();
      canvas.translate(x + c.size.width / 2, y + c.size.height / 2);
      c.draw(canvas);
      canvas.restore();
      x += c.size.width;
      if (c.size.height > row) row = c.size.height;
    }
  }

  @override
  bool shouldRepaint(_Cells old) => false;
}
