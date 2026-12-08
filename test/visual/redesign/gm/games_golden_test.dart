// Review renders of the learner's games pages (Stu2Games) with demo data, 390x844 and 1360x900, next to
// D:/platform/redesign-ref/ref/student/105_* … 123_*. The play stage and the round's end are in
// test/visual/games_stage_golden_test.dart. Not a CI suite.
//
//   flutter test test/visual/redesign/gm/games_golden_test.dart --update-goldens [--plain-name champions]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/course_filters.dart';
import 'package:flutter_education_app/features/games/champions/champions_models.dart';
import 'package:flutter_education_app/features/games/champions/champions_page.dart';
import 'package:flutter_education_app/features/games/content/games_v4_api.dart';
import 'package:flutter_education_app/features/games/core/game_audio.dart';
import 'package:flutter_education_app/features/games/games_models.dart';
import 'package:flutter_education_app/features/games/games_tab.dart';
import 'package:flutter_education_app/features/games/learner/challenges.dart';
import 'package:flutter_education_app/features/games/learner/games_home_v4.dart';
import 'package:flutter_education_app/features/games/learner/games_settings_sheet.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_test/flutter_test.dart';

import '../kit_golden_harness.dart';

const _names = ['جدول الجمع', 'الطرح', 'جدول الضرب', 'الضرب السريع', 'القسمة', 'الكسور', 'الكسور العشرية', 'النسبة', 'تحدي الفصل'];

Map<String, dynamic> _level(int no) => {
      'id': no,
      'key': 'm$no',
      'engine': 'quiz',
      'title_ar': _names[no - 1],
      'title_en': 'Level $no',
      'template': 'balloon_pop',
      'game_subject_id': 1,
      'level_no': no,
      'unlock': {'mode': 'prev', 'min_stars': 1},
      'locked': no > 5,
      'sacred': false,
      'progress': no < 5 ? {'game_id': no, 'best_score': 8, 'stars': const [3, 3, 2, 1][no - 1], 'plays': 1, 'attempts': 1} : null,
    };

V4Home _home() => V4Home({
      'profile': {'age_band': '14-17', 'age_source': 'asked', 'needs_age': false, 'coins': 320, 'equipped': {}, 'sky': [], 'reciter_effective': 'alafasy', 'can_review': false},
      'subjects': [
        for (final (i, k, n) in [(1, 'math', 'الرياضيات'), (2, 'arabic', 'اللغة العربية'), (3, 'quran', 'القرآن'), (4, 'science', 'العلوم'), (5, 'english', 'الإنجليزية')])
          {'id': i, 'key': k, 'name_ar': n, 'name_en': k, 'icon': 'calculate', 'sacred': k == 'quran', 'levels': 9, 'done': i == 1 ? 4 : 0, 'stars': i == 1 ? 84 : 0},
      ],
      'templates': [],
      'continue': _level(5),
      'review_due': 6,
      'review_levels': [{'game_id': 2, 'due': 6}],
      'flags': {'cosmetics': true},
    });

const _people = ['سارة م.', 'عمر خ.', 'ليان ع.', 'يوسف ح.', 'مريم س.', 'خالد ن.', 'نور أ.', 'هدى ك.'];

ChampionRow _row(int i) => ChampionRow(rank: i, name: _people[i - 1], points: 3500 - i * 160, games: 18 - i);

ChampionsStripData _strip() => ChampionsStripData(
      periodEnd: DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 12)),
      top: [for (var i = 1; i <= 3; i++) _row(i)],
      me: const ChampionRow(rank: 12, name: 'أحمد ه.', points: 1840, isMe: true),
    );

GameSummary _game(int id, String engine, String ar, String difficulty, int stars) => GameSummary(
      id: id,
      key: 'g$id',
      engine: engine,
      titleAr: ar,
      titleEn: ar,
      difficulty: difficulty,
      pointsReward: 20,
      progress: stars == 0 ? null : GameProgress(gameId: id, bestScore: 5, stars: stars, plays: 2),
      config: const {},
    );

Widget _homePage({bool quick = false}) => SdArea(
      area: AppArea.games,
      child: GamesHomeV4View(
        home: _home(),
        levels: [for (var i = 1; i <= 9; i++) V4Level(_level(i))],
        subjectId: 1,
        showCoins: true,
        champions: _strip(),
        onChampions: () {},
        onContinue: () {},
        onReview: () {},
        onSettings: () {},
        onProgress: () {},
        onWardrobe: () {},
        onChallenges: () {},
        viewSwitch: AppTabs(expand: true, items: [AppTabItem('المستويات'), AppTabItem('ألعاب سريعة')], index: quick ? 1 : 0, onChanged: (_) {}),
        quickGames: !quick
            ? null
            : GamesBrowseView(filters: CourseFilters.empty, onFilters: (_) {}, onDifficulty: (_) {}, items: [
                _game(1, 'quiz', 'سباق الجداول', 'easy', 3),
                _game(2, 'match', 'صيد الإعراب', 'medium', 2),
                _game(3, 'memory', 'ذاكرة العناصر', 'medium', 0),
                _game(4, 'order', 'رتّب الآيات', 'easy', 3),
                _game(5, 'quiz', 'صاروخ الكسور', 'hard', 1),
                _game(6, 'match', 'قطار الكلمات', 'easy', 2),
              ]).embed(),
      ),
    );

ChampionHistory _past() {
  final day = DateTime.now().toUtc();
  return ChampionHistory(items: [
    for (final (i, n) in ['ليان ع.', 'عمر خ.', '', 'نور أ.'].indexed)
      ChampionPeriod.fromJson({
        'id': i,
        'kind': i == 1 ? 'weekly' : 'daily',
        'period_kind': i == 1 ? 'weekly' : 'daily',
        'status': n.isEmpty ? 'empty' : 'computed',
        'period_start': day.subtract(Duration(days: i + 1)).toIso8601String(),
        'period_end': day.subtract(Duration(days: i)).toIso8601String(),
        'winners': [if (n.isNotEmpty) {'rank': 1, 'name': n, 'first_name': n, 'points': 3100}],
      }),
  ]);
}

Widget _champions({bool empty = false}) => SdArea(
      area: AppArea.games,
      child: HallOfChampionsView(
        scopes: const [],
        scope: ChampionScope.platform,
        tab: 0,
        now: DateTime.now().toUtc(),
        onPlay: () {},
        history: _past(),
        standings: ChampionStandings(
          period: 'daily',
          periodEnd: DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 12)),
          items: empty ? const [] : [for (var i = 1; i <= 8; i++) _row(i)],
          me: empty ? null : const ChampionRow(rank: 12, name: 'أحمد ه.', points: 1840, games: 4, isMe: true),
          total: 240,
          eligible: true,
          minGames: 3,
          minPlayers: 20,
        ),
      ),
    );

class _Api extends GamesV4Api {
  Map<String, dynamic> _ch(String code, int no, String owner, List<(String, int, bool)> rows, {bool open = true}) => {
        'code': code,
        'status': open ? 'open' : 'closed',
        'open': open,
        'owner': owner,
        'joined': false,
        'expires_at': DateTime.now().toUtc().add(const Duration(days: 2)).toIso8601String(),
        'game': _level(no),
        'board': [for (final (i, r) in rows.indexed) {'rank': i + 1, 'name': r.$1, 'score': r.$2, 'max_score': 10, 'is_me': r.$3}],
      };

  @override
  Future<List<V4Challenge>> myChallenges() async => [
        V4Challenge(_ch('7Q2KAA', 4, 'أنت', [('عمر خ.', 10, false), ('أنت', 9, true), ('ليان ع.', 7, false)])),
        V4Challenge(_ch('7Q2KAB', 3, 'نور أ.', const [])),
        V4Challenge(_ch('7Q2KAC', 2, 'سارة م.', [('أنت', 9, true), ('سارة م.', 8, false)], open: false)),
      ];

  @override
  Future<List<V4Level>> levels({int? subjectId, String? template}) async => [for (var i = 1; i <= 5; i++) V4Level(_level(i))];
}

/// A sheet as it stands on a phone, or a 560 dialog on the web.
Widget _sheet(String title, Widget body) => SdArea(
      area: AppArea.games,
      child: Center(child: SizedBox(width: 560, child: AppSheetContent(title: title, children: [body]))),
    );

void main() {
  late StorageService storage;
  setUpAll(() async => storage = await kitGoldenSetUp());

  Future<void> render(WidgetTester t, String name, Widget Function() build, {Future<void> Function(WidgetTester)? act}) =>
      kitRender(t, name, build, storage: storage, modes: const [false], langs: const ['ar'], act: act);

  testWidgets('home', (t) => render(t, 'gm_home', _homePage));
  testWidgets('home quick', (t) => render(t, 'gm_home_quick', () => _homePage(quick: true)));
  testWidgets('age', (t) => render(t, 'gm_age', () => _sheet('كم عمرك؟', AgeAskBody(value: '14-17', onChanged: (_) {}))));
  testWidgets(
      'settings',
      (t) => render(
          t,
          'gm_settings',
          () => _sheet(
              'إعدادات الألعاب',
              GamesSettingsBody(
                reciters: [GameReciter(key: 'alafasy', nameAr: 'مشاري العفاسي', nameEn: 'Mishary Alafasy', sample: const RecitationSegment(url: 'https://x/a.mp3'))],
                selectedReciter: 'alafasy',
                onReciter: (_) {},
                onSample: (_) {},
                ageBand: '14-17',
                ageEditable: true,
                onAge: (_) {},
              ))));
  testWidgets('champions', (t) => render(t, 'gm_champions', _champions));
  testWidgets('champions empty', (t) => render(t, 'gm_champions_empty', () => _champions(empty: true)));
  testWidgets('challenges', (t) => render(t, 'gm_challenges', () => SdArea(area: AppArea.games, child: GamesChallengesPage(api: _Api(), showClassBoard: false))));
}
