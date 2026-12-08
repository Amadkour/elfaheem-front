// VISUAL review renders of Hubs U2 at 390 and 1360 wide: the hubs on the Games home (with levels, and with no subject yet), the
// level sheet, the step between two rounds, the summary of a mix, the pause sheet with "hide this question". ar light, ar
// dark, en light. Not a CI suite; looked at by eye (docs/hubs/proof/mix/).
//
//   flutter test test/visual/hubs_u2_golden_test.dart --update-goldens --concurrency=1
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
import 'package:flutter_education_app/features/games/content/games_v4_api.dart';
import 'package:flutter_education_app/features/games/game_play_page.dart' show gameLevelName;
import 'package:flutter_education_app/features/games/learner/game_hubs.dart';
import 'package:flutter_education_app/features/games/learner/games_home_v4.dart';
import 'package:flutter_education_app/features/games/learner/hub_mix_page.dart';
import 'package:flutter_education_app/features/games/shell/game_pause.dart';
import 'package:flutter_education_app/features/games/shell/game_result.dart';
import 'package:flutter_education_app/features/games/templates/register_all.dart';
import 'package:flutter_education_app/features/hubs/games_hub.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/hubs_u2_demo.dart';
import '../ui/games_home_v4_test.dart' show homeOf, levelsOf;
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
  registerGameTemplates();
}

final _shot = GlobalKey();
final _prodColors = jsonDecode(File('test/visual/fixtures/theme_production.json').readAsStringSync()) as Map<String, dynamic>;

const _rows = <HubRoundRow>[
  (template: 'challenge_quiz', state: HubRoundState.done, score: 5, max: 6),
  (template: 'rocket_shooter', state: HubRoundState.done, score: 6, max: 6),
  (template: 'memory_match', state: HubRoundState.done, score: 4, max: 5),
  (template: 'jump_runner', state: HubRoundState.skipped, score: 0, max: 0),
];

List<GameMissed> _missed(String lang) => lang == 'ar'
    ? const [
        GameMissed(prompt: 'ما عاصمة مصر؟', yours: 'الإسكندرية', right: 'القاهرة', explain: 'القاهرة أكبر مدن مصر ومقر الحكومة.', ref: QuestionRef('game_item', '1')),
        GameMissed(prompt: 'كم يساوي ٧ × ٨؟', yours: '54', right: '56', ref: QuestionRef('game_item', '4')),
      ]
    : const [
        GameMissed(prompt: 'What is the capital of Egypt?', yours: 'Alexandria', right: 'Cairo', explain: 'Cairo is the largest city of Egypt and the seat of its government.', ref: QuestionRef('game_item', '1')),
        GameMissed(prompt: 'What is 7 × 8?', yours: '54', right: '56', ref: QuestionRef('game_item', '4')),
      ];

void main() {
  setUpAll(_loadFonts);

  final hubs = GameHubs.fromJson(hubsJson());
  final none = V4Home({...homeOf().raw, 'subjects': const [], 'continue': null, 'review_levels': const []});

  Widget sheet(BuildContext context, String title, Widget footer, Widget body) => Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Material(color: context.colors.cardBg, borderRadius: BorderRadius.circular(AppRadius.hero), child: AppSheetContent(title: title, footer: footer, children: [body]))));

  final pages = <String, Widget Function(BuildContext)>{
    'home': (_) => GamesHomeV4View(home: homeOf(), levels: levelsOf(), subjectId: 1, showCoins: true, onContinue: () {}, onReview: () {}, onProgress: () {}, onChallenges: () {}, hubs: GameHubsCard(hubs: hubs, onOpen: (_) {})),
    'home_empty': (_) => GamesHomeV4View(home: none, levels: null, subjectId: null, showCoins: true, onProgress: () {}, onChallenges: () {}, hubs: GameHubsCard(hubs: hubs, onOpen: (_) {}), onPlaySomething: () {}),
    'levels': (c) => sheet(c, hubs.hubs.first.name.text, AppButton.hot(label: 'hub_mix_start'.tr, expand: true, onPressed: () {}), HubLevelBody(hubs: hubs, hub: hubs.hubs.first, value: 'medium', onChanged: (_) {})),
    'step': (_) => HubMixStepView(last: _rows.first, next: 'rocket_shooter', number: 2, total: 5, onStart: () {}, onSkip: () {}, onStop: () {}),
    'summary': (_) => HubMixSummaryView(
        title: hubs.hubs.first.name.text, rows: _rows, points: 40, coins: 12, levelUp: 'hub_level_up'.tr.replaceAll('{l}', gameLevelName('hard')), //
        missed: _missed(AppConfig.lang), canHide: true, onMore: () {}, onDone: () {}),
    'pause': (_) => const Center(child: SizedBox(width: 390, child: GamePauseSheet(canHide: true, canRestart: true, score: 3, progress: '4 / 6'))),
  };

  for (final (w, size) in const [('390', Size(390, 844)), ('1360', Size(1360, 850))]) {
    for (final (mode, lang, dark) in const [('ar', 'ar', false), ('ar_dark', 'ar', true), ('en', 'en', false)]) {
      for (final p in pages.entries) {
        testWidgets('${p.key} $w $mode', (t) async {
          AppConfig.lang = lang;
          // the home is taller than a screen: the whole of it
          final box = p.key.startsWith('home') ? Size(size.width, 1500) : (p.key == 'summary' ? Size(size.width, 1150) : size);
          t.view.devicePixelRatio = 1;
          t.view.physicalSize = box;
          addTearDown(t.view.reset);
          final theme = ThemeConfigProvider(api: ApiClient())..debugUseColors(_prodColors);
          await t.pumpWidget(ThemeConfigScope(
            provider: theme,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: theme.materialTheme(dark: false),
              darkTheme: theme.materialTheme(dark: true),
              themeMode: dark ? ThemeMode.dark : ThemeMode.light,
              builder: (context, child) => Directionality(textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr, child: child!),
              home: RepaintBoundary(key: _shot, child: SdArea(area: AppArea.games, child: Scaffold(body: Builder(builder: p.value)))),
            ),
          ));
          for (var i = 0; i < 20; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
          await expectLater(find.byKey(_shot), matchesGoldenFile('../../docs/hubs/proof/mix/${p.key}_${w}_$mode.png'));
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 2));
        });
      }
    }
  }
}
