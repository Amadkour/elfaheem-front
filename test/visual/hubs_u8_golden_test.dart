// VISUAL review renders of Hubs U8 at 390 and 1360 wide: where the keyboard is (a question, a drag board, the stars), the two
// sound switches (settings and pause) and the plus of the result card. ar light, ar dark, en light. Not a CI suite; looked at by
// eye (docs/hubs/proof/keys/).
//
//   flutter test test/visual/hubs_u8_golden_test.dart --update-goldens --concurrency=1
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/learner/games_settings_sheet.dart';
import 'package:flutter_education_app/features/games/shell/game_pause.dart';
import 'package:flutter_education_app/features/games/shell/game_result.dart';
import 'package:flutter_education_app/features/games/templates/challenge_quiz/challenge_quiz.dart';
import 'package:flutter_education_app/features/games/templates/constellation/constellation.dart';
import 'package:flutter_education_app/features/games/templates/drag_place/drag_place.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_test/flutter_test.dart';

import '../games/v4_constellation_test.dart' as sky;
import '../games/v4_drag_place_test.dart' as place;
import '../games/v4_stage_test.dart' show mcq;
import '../support/hubs_u2_demo.dart';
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
  loadU2Strings();
  final f = File('docs/hubs/strings/new_u8.json');
  if (f.existsSync()) translation.addAll(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
}

final _shot = GlobalKey();
final _prodColors = jsonDecode(File('test/visual/fixtures/theme_production.json').readAsStringSync()) as Map<String, dynamic>;

GameSession _round(String key) => GameSession(
    items: switch (key) { 'constellation' => [sky.pairItem(0)], 'drag_place' => [place.pair(0)], _ => [mcq(0), mcq(1)] },
    templateKey: key)
  ..start();

void main() {
  setUpAll(_loadFonts);

  const down = LogicalKeyboardKey.arrowDown, one = LogicalKeyboardKey.digit1;
  final pages = <String, (List<LogicalKeyboardKey>, Widget Function(BuildContext))>{
    'question': (const [down, down], (_) => ChallengeQuizGame(session: _round('challenge_quiz'), silent: true)),
    'board': (const [one, down], (_) => DragPlaceGame(session: _round('drag_place'), silent: true)),
    'stars': (const [down, down], (_) => ConstellationView(session: _round('constellation'), silent: true)),
    'settings': (
      const [],
      (c) => Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Material(color: c.colors.cardBg, borderRadius: BorderRadius.circular(AppRadius.hero), child: const SingleChildScrollView(padding: EdgeInsets.all(AppSpace.lg), child: GamesSettingsBody(reciters: [], selectedReciter: null))))),
    ),
    'pause': (const [], (_) => const Center(child: SizedBox(width: 390, child: GamePauseSheet(canHide: true, canRestart: true, score: 3, progress: '4 / 6')))),
    'result': (const [], (_) => const Center(child: SingleChildScrollView(padding: EdgeInsets.all(AppSpace.xxl), child: GameFinishView(score: 3, max: 3, points: 30)))),
  };

  for (final (w, size) in const [('390', Size(390, 844)), ('1360', Size(1360, 850))]) {
    for (final (mode, lang, dark) in const [('ar', 'ar', false), ('ar_dark', 'ar', true), ('en', 'en', false)]) {
      for (final p in pages.entries) {
        testWidgets('${p.key} $w $mode', (t) async {
          AppConfig.lang = lang;
          t.view.devicePixelRatio = 1;
          t.view.physicalSize = size;
          addTearDown(t.view.reset);
          final theme = ThemeConfigProvider(api: ApiClient())..debugUseColors(_prodColors);
          Widget? page; // one session for the whole test
          await t.pumpWidget(ThemeConfigScope(
            provider: theme,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: theme.materialTheme(dark: false),
              darkTheme: theme.materialTheme(dark: true),
              themeMode: dark ? ThemeMode.dark : ThemeMode.light,
              builder: (context, child) => Directionality(textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr, child: child!),
              home: RepaintBoundary(key: _shot, child: SdArea(area: AppArea.games, child: Scaffold(body: Builder(builder: (c) => page ??= p.value.$2(c))))),
            ),
          ));
          for (var i = 0; i < 20; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
          for (final k in p.value.$1) {
            await t.sendKeyEvent(k);
            await t.pump(const Duration(milliseconds: 300));
          }
          await expectLater(find.byKey(_shot), matchesGoldenFile('../../docs/hubs/proof/keys/${p.key}_${w}_$mode.png'));
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 2));
        });
      }
    }
  }
}
