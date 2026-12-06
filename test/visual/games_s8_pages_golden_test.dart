// VISUAL review renders of the games sub-pages to Stu2Games (S8: progress 117, champions 118 / 119, challenges 122,
// wardrobe 123 / 124), wide and phone, ar, into test/visual/goldens/games_s8_*.png. Not a CI suite; compared by eye.
//
//   flutter test test/visual/games_s8_pages_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/games/champions/champions_models.dart';
import 'package:flutter_education_app/features/games/champions/champions_page.dart';
import 'package:flutter_education_app/features/games/content/games_v4_api.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/games_models.dart';
import 'package:flutter_education_app/features/games/games_progress.dart';
import 'package:flutter_education_app/features/games/learner/challenges.dart';
import 'package:flutter_education_app/features/games/learner/wardrobe.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/games_challenges_test.dart' show challengeOf;
import '../ui/layout_harness.dart';
import '../ui/wardrobe_test.dart' show itemsOf;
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
  final exe = File(Platform.resolvedExecutable).absolute.path.replaceAll(String.fromCharCode(92), '/');
  final sdk = '${root != null && root.isNotEmpty ? root : exe.substring(0, exe.indexOf('/bin/cache/'))}/bin/cache/artifacts/material_fonts';
  await load('Roboto', [for (final w in ['regular', 'medium', 'bold']) '$sdk/roboto-$w.ttf']);
  await load('MaterialIcons', ['$sdk/materialicons-regular.otf']);
}

final _shot = GlobalKey();

GamesReport _report() => GamesReport.fromJson({
      'games': [
        {'game_id': 1, 'best_score': 9, 'stars': 3, 'plays': 12, 'key': 'a', 'engine': 'quiz', 'title_ar': 'تحدي جدول الضرب', 'title_en': 'Times tables'},
        {'game_id': 2, 'best_score': 7, 'stars': 2, 'plays': 4, 'key': 'b', 'engine': 'order', 'title_ar': 'رتّب الكواكب', 'title_en': 'Order the planets'},
        {'game_id': 3, 'best_score': 5, 'stars': 1, 'plays': 2, 'key': 'c', 'engine': 'match', 'title_ar': 'طابق الكلمات', 'title_en': 'Match the words'},
      ],
      'badges': [
        for (final (k, ar, icon, earned) in [
          ('first_play', 'أول لعبة', 'play', true),
          ('star10', 'جامع النجوم', 'star', true),
          ('perfect', 'العلامة الكاملة', 'trophy', true),
          ('explorer', 'مستكشف', 'compass', false),
          ('streak', 'مثابر', 'fire', false),
          ('games5', 'متنوّع', 'puzzle', false),
        ])
          {'key': k, 'name_ar': ar, 'name_en': ar, 'icon': icon, 'rule': {'type': 'plays', 'count': 10}, 'earned_at': earned ? '2026-11-20T10:00:00' : null},
      ],
      'totals': {'plays': 18, 'stars': 6, 'games': 3, 'perfect': 1},
    });

ChampionRow _row(int rank, {bool me = false}) => ChampionRow(
      rank: rank,
      name: ['سارة م.', 'عمر خ.', 'ليان ع.', 'يوسف ح.', 'مريم س.', 'خالد ن.', 'نور أ.'][(rank - 1) % 7],
      points: 1450 - rank * 37,
      games: 20 - rank,
      isMe: me,
    );

ChampionStandings _standings({bool empty = false}) => ChampionStandings(
      period: 'daily',
      periodStart: DateTime.now().toUtc().subtract(const Duration(hours: 10)),
      periodEnd: DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 12)),
      items: empty ? const [] : [for (var i = 1; i <= 8; i++) _row(i)],
      me: const ChampionRow(rank: 12, name: 'أحمد ه.', points: 380, games: 4, isMe: true),
      total: 240,
      eligible: true,
      minGames: 3,
      minPlayers: 10,
    );

class _FakeApi extends GamesV4Api {
  @override
  Future<List<V4Challenge>> myChallenges() async => [challengeOf(), challengeOf(code: 'B2', players: 2), challengeOf(open: false, joined: false, code: 'Q4WZ8RTL')];
  @override
  Future<List<V4Level>> levels({int? subjectId, String? template}) async => [
        for (var i = 1; i <= 5; i++) V4Level({'id': i, 'level_no': i, 'locked': false}),
      ];
}

void main() {
  setUpAll(_loadFonts);

  Future<void> shoot(WidgetTester tester, Size size, Widget child, String name) async {
    AppConfig.lang = 'ar';
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(layoutHost(RepaintBoundary(key: _shot, child: SdArea(area: AppArea.games, child: child)), scale: 1));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/games_s8_$name.png'));
    await tester.pumpWidget(const SizedBox());
  }

  for (final (size, label) in [(const Size(1360, 1000), 'wide'), (const Size(390, 1400), 'phone')]) {
    testWidgets('progress $label', (tester) async {
      await shoot(tester, size, GamesProgressView(report: _report()), 'progress_$label');
    });
    testWidgets('champions $label', (tester) async {
      await shoot(tester, size,
          HallOfChampionsView(scopes: kDefaultChampionScopes, scope: ChampionScope.platform, tab: 0, now: DateTime.now().toUtc(), standings: _standings()), 'champions_$label');
    });
    testWidgets('champions empty $label', (tester) async {
      await shoot(
          tester,
          size,
          HallOfChampionsView(
              scopes: kDefaultChampionScopes, scope: ChampionScope.platform, tab: 0, now: DateTime.now().toUtc(), standings: _standings(empty: true), onPlay: () {}),
          'champions_empty_$label');
    });
    testWidgets('challenges $label', (tester) async {
      await shoot(tester, size, GamesChallengesPage(api: _FakeApi(), showClassBoard: false), 'challenges_$label');
    });
    testWidgets('wardrobe $label', (tester) async {
      final theme = AgeTheme.build(GameAge.teen);
      await shoot(
          tester,
          size,
          AgeThemeScope(
            theme: theme,
            child: WardrobeView(coins: 320, items: itemsOf(), equipped: const {'hat': 'hat_explorer'}, theme: theme, onTakeOffAll: () {}),
          ),
          'wardrobe_$label');
    });
  }
}
