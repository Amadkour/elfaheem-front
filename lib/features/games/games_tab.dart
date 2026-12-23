// lib/features/games/games_tab.dart — the student's Games tab (Learning Hub Phase 6, D-1346; kill switch
// `student_tab_games`): short educational games (quiz, match, order) for the student's level and subject.
//
//   GamesTab         the tab: GET /api/v1/games with THE course filter bar (CourseFilters / CourseFilterBar, stage →
//                    grade and subject only, remembered with the courses' filters) and an engine row; the header's
//                    "My progress" opens the stars and badges page (signed in). Loads nothing until the tab opens
//                    (LazyTabStack), so the student home's requests do not change. GET /api/v1/module-settings/games
//                    tells whether a play can earn points (shown on the cards only when it can).
//   GamesBrowseView  the tab's body with plain values (test/ui/games_layout_test.dart)
//                    Learning Hub v2 (D-1588): a category and a difficulty filter (server side, `?category&difficulty`)
//                    Games v3 (D-1771): the champions strip on top (the list call's `champions` block, no request of
//                    its own) and the app bar's Hall of Champions (kill switch `games.champions`)
//   GameCard         one game: its cover (decoded small, only when drawn) or the engine's glyph, the title, the
//                    difficulty, the stars so far (or "New"), the points it can earn
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/help/help_info_button.dart' show HelpInfoButton;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_bidi.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppPressScale;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/courses/course_filters.dart';
import 'package:flutter_education_app/features/games/champions/champions_models.dart';
import 'package:flutter_education_app/features/games/champions/champions_page.dart' show HallOfChampionsPage;
import 'package:flutter_education_app/features/games/champions/champions_strip.dart';
import 'package:flutter_education_app/features/games/engines/game_engine.dart';
import 'package:flutter_education_app/features/hubs/games_hub.dart' show gamesHubMixOff;
import 'package:flutter_education_app/features/games/game_play_page.dart';
import 'package:flutter_education_app/features/hubs/open_learning.dart' show LearningPushed;
import 'package:flutter_education_app/features/games/games_api.dart';
import 'package:flutter_education_app/features/games/games_models.dart';
import 'package:flutter_education_app/features/games/games_progress.dart';
import 'package:flutter_education_app/features/games/learner/games_home_v4.dart';
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/home/student/stu_learn_switch.dart' show StuLearnHero;
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/learn_kit/learn_kit.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';

String gamesCountText(int n) => countText(n,
    ar1: 'لعبة واحدة',
    ar2: 'لعبتان',
    arFew: '$n ألعاب',
    arMany: '$n لعبة',
    en1: '1 game',
    en: '$n games',
    ar0: 'لا توجد ألعاب',
    en0: 'No games');

/// Whether a play can earn points here: the module setting `games.points_rewards` (GET /module-settings/games) and
/// the `games.rewards` switch. The server decides what it pays; this only says whether to show the reward.
Future<bool> gamesRewardsOn([ApiClient? api]) async {
  if (AppConfig.disableList.contains('games.rewards')) return false;
  try {
    final r = await (api ?? ApiClient()).get('/api/v1/module-settings/games');
    final v = r is Map ? r['values'] : null;
    return v is Map && v['points_rewards'] == true;
  } catch (_) {
    return false;
  }
}

class GamesTab extends StatefulWidget {
  const GamesTab({super.key, this.api});

  final GamesApi? api;

  @override
  State<GamesTab> createState() => _GamesTabState();
}

class _GamesTabState extends State<GamesTab> {
  late final GamesApi _api = widget.api ?? GamesApi();

  CourseFilters _filters = CourseFilters.empty;
  CourseFilterEdu? _edu;
  String _user = 'guest';
  String? _engine;
  String? _category, _difficulty;
  bool _rewards = false;

  /// Games v4 (T72): the levels home is the tab's first view unless the kill switch `games.templates_v4` hides it (or
  /// the server refuses it); the classic list stays one tap away.
  bool _classic = false, _v4Refused = false;

  List<GameSummary> _items = const [];
  ChampionsStripData? _champions;
  bool _loading = true;
  String? _error;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    GamesBus.revision.addListener(_reload);
    _start();
    gamesRewardsOn().then((on) {
      if (mounted && on) setState(() => _rewards = true);
    });
  }

  @override
  void dispose() {
    GamesBus.revision.removeListener(_reload);
    super.dispose();
  }

  void _reload() => _load();

  /// The courses' remembered filters (level + subject) are the games' start too: one set of choices per person.
  Future<void> _start() async {
    final u = await CourseFilterStore.user();
    var f = courseFiltersOff() ? CourseFilters.empty : await CourseFilterStore.initial(u.id);
    f = CourseFilters(country: f.country, stageId: f.stageId, gradeId: f.gradeId, subjectId: f.subjectId);
    if (!mounted) return;
    setState(() {
      _user = u.id;
      _filters = f;
    });
    _load();
    CourseFilterEdu.load(f.country, storedOnly: true).then((e) {
      if (mounted && e != null) setState(() => _edu = e);
    });
  }

  Future<CourseFilterEdu?> _loadEdu() async {
    final edu = await CourseFilterEdu.load(_filters.country);
    if (mounted && edu != null) setState(() => _edu = edu);
    return edu;
  }

  Future<void> _load() async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
    });
    final off = courseFiltersOff();
    try {
      final r = await _api.games(
        country: _filters.country,
        stageId: off ? null : _filters.stageId,
        gradeId: off ? null : _filters.gradeId,
        subjectId: off ? null : _filters.subjectId,
        category: _category,
        difficulty: _difficulty,
      );
      if (!mounted || seq != _seq) return;
      setState(() {
        _items = r.items;
        _champions = ChampionsStripData.maybe(r.champions);
        _loading = false;
      });
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _loading = false;
        _error = gamesErrorText(e);
      });
    }
  }

  void _onFilters(CourseFilters f) {
    setState(() => _filters = f);
    // the courses keep their own delivery / area: only the level and the subject come from here
    CourseFilterStore.initial(_user).then((saved) => CourseFilterStore.save(
        _user,
        CourseFilters(
            country: f.country ?? saved.country,
            stageId: f.stageId,
            gradeId: f.gradeId,
            subjectId: f.subjectId,
            delivery: saved.delivery,
            areaId: saved.areaId,
            areaAr: saved.areaAr,
            areaEn: saved.areaEn)));
    _load();
  }

  void _open(GameSummary g) => Navigator.of(context).push(MaterialPageRoute<void>(
        settings: RouteSettings(name: '/games/${g.id}'),
        builder: (_) => GamePlayPage(game: g, api: _api),
      ));

  /// The Hall of Champions (Games v3), on the strip's board.
  void _openHall([ChampionScope? scope]) => Navigator.of(context).push(MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/games/champions'),
        builder: (_) => HallOfChampionsPage(scope: scope),
      ));

  void _openProgress() => GuestGuard.run(
      context,
      () => Navigator.of(context).push(MaterialPageRoute<void>(
            settings: const RouteSettings(name: '/games/progress'),
            builder: (_) => GamesProgressPage(api: _api),
          )));

  @override
  Widget build(BuildContext context) {
    final v4 = !GuestState.active && !gamesV4Off() && !_v4Refused;
    final classic = GamesBrowseView(
        filters: _filters,
        edu: _edu,
        loadEdu: _loadEdu,
        onFilters: _onFilters,
        engine: _engine,
        onEngine: (e) => setState(() => _engine = e),
        category: _category,
        difficulty: _difficulty,
        onCategory: (v) {
          setState(() => _category = v);
          _load();
        },
        onDifficulty: (v) {
          setState(() => _difficulty = v);
          _load();
        },
        // next to the hubs a retired engine is not offered (their memory cards are the memory_match template)
        items: v4 && !gamesHubMixOff() ? [for (final g in _items) if (!kRetiredEngines.contains(g.engine)) g] : _items,
        champions: GuestState.active || championsOff() ? null : _champions,
        onChampions: () => _openHall(_champions?.scope),
        loading: _loading,
        error: _error,
        rewards: _rewards,
        onOpen: _open,
        onRetry: _load,
        onRefresh: _load,
        // the classic list (a guest, the hub off or refused) opens on the same hero as the hub (D-2860)
        hero: gamesClassicHero(guest: GuestState.active),
      );
    // the Levels / Quick games pill (M13): on top of the levels card, or of the quick games list
    final viewSwitch = AppTabs(
      key: const ValueKey('games.view'),
      expand: true,
      items: [AppTabItem(t('المستويات', 'Levels')), AppTabItem('sd_games_quick'.tr)],
      index: _classic ? 1 : 0,
      onChanged: (i) => setState(() => _classic = i == 1),
    );
    final pushed = LearningPushed.of(context); // a teacher opened the section from More: Back, no shell tools
    final phoneBar = !pushed && MediaQuery.sizeOf(context).width < Breakpoints.mobile;
    final guest = GuestState.active;
    // the hall stays reachable from the champions band, so its icon shows only while there is no band (the classic
    // list without the hub keeps it); the hub has its progress tile, the classic list keeps the icon
    final band = v4 && _champions != null && !championsOff();
    final hall = !guest && !band
        ? ParentComponent(
            featureKey: kGamesChampionsKey,
            child: IconButton(
              key: const ValueKey('games.hall'),
              tooltip: t('لوحة الأبطال', 'Hall of Champions'),
              icon: const Icon(Icons.military_tech_rounded),
              onPressed: () => _openHall(_champions?.scope),
            ),
          )
        : null;
    final progress = !guest && !v4
        ? IconButton(
            key: const ValueKey('games.progress'),
            tooltip: t('تقدّمي وشاراتي', 'My progress and badges'),
            icon: const Icon(Icons.emoji_events_rounded),
            onPressed: _openProgress,
          )
        : null;
    return SdArea(area: AppArea.games, child: BasePage(
      width: AppWidth.wide,
      appBar: ScreenAppBar(onRefresh: _load, 
        title: t('الألعاب', 'Games'),
        // Stu2Games: on a wide window the shell's bar holds the title and the hub's hero the help, so the page adds
        // no band of its own; the phone bar has the shell's student tools (messages, the bell, the menu with help)
        helpPageId: phoneBar || v4 ? null : 'games.home',
        showBack: pushed,
        actions: [
          ?hall,
          ?progress,
          if (phoneBar) guest ? const HelpInfoButton(pageId: 'games.home') : const ShellPhoneTools(helpPageId: 'games.home'),
        ],
      ),
      child: SafeArea(
        child: !v4
            ? classic
            // Stu2Games `view-classic`: the hub stays, the levels card shows the quick games
            : GamesHomeV4(
                champions: guest || championsOff() ? null : _champions,
                onChampions: () => _openHall(_champions?.scope),
                onUnavailable: () => setState(() => _v4Refused = true),
                onProgress: _openProgress,
                onQuick: () => setState(() => _classic = true),
                viewSwitch: viewSwitch,
                quickGames: _classic ? classic.embed() : null,
                heroHelp: phoneBar
                    ? null
                    : const HelpInfoButton(pageId: 'games.home', onHero: true),
              ),
      ),
    ));
  }
}

/// The classic list's hero (a guest, the hub off or refused): the hub's title under the Learn switch, so the tab opens
/// on the home's hero like every student tab (D-2860).
Widget gamesClassicHero({required bool guest}) => StuLearnHero(
      current: 'games',
      hero: AppHero(
        surface: false,
        overlap: false,
        wipe: false,
        title: t('العب وتعلّم', 'Play and learn'),
        subtitle: guest
            ? t('جرّب الألعاب الحين، وسجّل دخولك عشان تنحفظ نجومك', 'Try the games now; sign in to keep your stars')
            : t('ألعاب قصيرة تتعلّم منها', 'Short games to learn with'),
      ),
    );

/// The browse body with plain values. [engine] filters the list on the device (null = every engine).
class GamesBrowseView extends StatelessWidget {
  const GamesBrowseView({
    super.key,
    required this.filters,
    required this.onFilters,
    required this.items,
    this.edu,
    this.loadEdu,
    this.engine,
    this.onEngine,
    this.category,
    this.difficulty,
    this.onCategory,
    this.onDifficulty,
    this.loading = false,
    this.error,
    this.rewards = false,
    this.onOpen,
    this.onRetry,
    this.onRefresh,
    this.champions,
    this.onChampions,
    this.embedded = false,
    this.hero,
  });

  /// The page's full-bleed hero over the list (the tab passes it; null = the bare list, e.g. a test).
  final Widget? hero;

  /// Inside the games hub's levels card (Stu2Games `view-classic`): no scroll view, no champions strip (the hub has
  /// its band), the difficulty as a row of chips and the games as cover tiles ([GameTile]) in a grid.
  final bool embedded;

  /// This view as the hub's card body ([embedded]).
  GamesBrowseView embed() => GamesBrowseView(
        filters: filters,
        onFilters: onFilters,
        items: items,
        edu: edu,
        loadEdu: loadEdu,
        engine: engine,
        onEngine: onEngine,
        category: category,
        difficulty: difficulty,
        onCategory: onCategory,
        onDifficulty: onDifficulty,
        loading: loading,
        error: error,
        rewards: rewards,
        onOpen: onOpen,
        onRetry: onRetry,
        embedded: true,
      );

  /// Games v3: today's top 3 of my board (the `champions` block of GET /games); null = no strip.
  final ChampionsStripData? champions;
  final VoidCallback? onChampions;

  final CourseFilters filters;
  final ValueChanged<CourseFilters> onFilters;
  final CourseFilterEdu? edu;
  final Future<CourseFilterEdu?> Function()? loadEdu;
  final String? engine;
  final ValueChanged<String?>? onEngine;

  /// The server-side filters (null = every category / difficulty).
  final String? category, difficulty;
  final ValueChanged<String?>? onCategory, onDifficulty;
  final List<GameSummary> items;
  final bool loading;
  final String? error;
  final bool rewards;
  final ValueChanged<GameSummary>? onOpen;
  final VoidCallback? onRetry;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    if (embedded) return _embedded(context);
    final engines = {for (final g in items) g.engine}.toList();
    final shown = engine == null ? items : [for (final g in items) if (g.engine == engine) g];
    final head = <Widget>[
      if (champions != null) ...[
        ChampionsStrip(data: champions!, onOpen: onChampions),
        const SizedBox(height: AppSpace.sm),
      ],
      ParentComponent(
        featureKey: kCourseFiltersKey,
        child: CourseFilterBar(
          value: filters,
          edu: edu,
          loadEdu: loadEdu,
          resultCount: loading ? null : shown.length,
          withPlace: false,
          countLabel: gamesCountText,
          sheetTitle: t('تصفية الألعاب', 'Filter the games'),
          applyLabel: t('عرض الألعاب', 'Show games'),
          onChanged: onFilters,
        ),
      ),
      if (onCategory != null || onDifficulty != null) ...[
        const SizedBox(height: AppSpace.sm),
        Row(key: const ValueKey('games.filters'), children: [
          if (onCategory != null)
            Expanded(
              child: AppDropdown<String>(
                key: const ValueKey('games.filter.category'),
                decoration: InputDecoration(labelText: t('التصنيف', 'Category')),
                value: category ?? '',
                items: [
                  DropdownMenuItem(value: '', child: Text(t('كل التصنيفات', 'Every category'), overflow: TextOverflow.ellipsis)),
                  for (final k in kGameCategories)
                    DropdownMenuItem(value: k, child: Text(gameCategoryName(k), overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => onCategory!(v == null || v.isEmpty ? null : v),
              ),
            ),
          if (onCategory != null && onDifficulty != null) const SizedBox(width: AppSpace.sm),
          if (onDifficulty != null)
            Expanded(
              child: AppDropdown<String>(
                key: const ValueKey('games.filter.difficulty'),
                decoration: InputDecoration(labelText: t('الصعوبة', 'Difficulty')),
                value: difficulty ?? '',
                items: [
                  DropdownMenuItem(value: '', child: Text(t('كل المستويات', 'Any difficulty'), overflow: TextOverflow.ellipsis)),
                  for (final k in kGameDifficulties)
                    DropdownMenuItem(value: k, child: Text(gameDifficultyName(k), overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => onDifficulty!(v == null || v.isEmpty ? null : v),
              ),
            ),
        ]),
      ],
      if (engines.length > 1) ...[
        const SizedBox(height: AppSpace.sm),
        SingleChildScrollView(
          key: const ValueKey('games.engines'),
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            AppChoiceChip(label: t('كل الألعاب', 'All games'), selected: engine == null, onTap: () => onEngine?.call(null)),
            for (final e in engines) ...[
              const SizedBox(width: AppSpace.xs),
              AppChoiceChip(
                key: ValueKey('games.engine.$e'),
                icon: gameEngineIcon(e),
                label: gameEngineName(e),
                selected: e == engine,
                onTap: () => onEngine?.call(e == engine ? null : e),
              ),
            ],
          ]),
        ),
      ],
      const SizedBox(height: AppSpace.md),
    ];
    final Widget body;
    if (loading && items.isEmpty) {
      body = const AppListSkeleton(items: 4, padding: EdgeInsets.zero);
    } else if (error != null) {
      body = AppErrorState(message: error, onRetry: onRetry);
    } else if (shown.isEmpty) {
      body = AppEmpty(
        key: const ValueKey('games.empty'),
        icon: Icons.extension_rounded,
        title: filters.hasLevel
            ? t('لا توجد ألعاب لهذه الاختيارات بعد', 'No games for these choices yet')
            : t('لا توجد ألعاب بعد', 'No games yet'),
        message: filters.hasLevel ? t('غيّر الاختيارات أو امسح التصفية.', 'Change the choices or clear the filters.') : null,
        actionLabel: filters.hasLevel ? t('اعرض كل المستويات', 'Show every level') : null,
        onAction: filters.hasLevel ? () => onFilters(filters.withLevel(null, null)) : null,
      );
    } else {
      body = AppGrid(
        minTile: 280,
        padding: EdgeInsets.zero,
        children: [for (final g in shown) GameCard(game: g, rewards: rewards, onTap: () => onOpen?.call(g))],
      );
    }
    final content = [...head, body, const SizedBox(height: AppSpace.lg)];
    final top = hero;
    final list = top == null
        ? ListView(padding: const EdgeInsets.all(AppSpace.md), children: content)
        : LayoutBuilder(
            builder: (context, box) => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                top,
                Padding(
                  padding: EdgeInsets.fromLTRB(AppSpace.gutter(box.maxWidth), AppSpace.md, AppSpace.gutter(box.maxWidth), 0),
                  child: AppWidthBox(
                    width: AppWidth.wide,
                    gutters: false,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: content),
                  ),
                ),
              ],
            ),
          );
    return onRefresh == null ? list : AppRefresh(onRefresh: onRefresh!, child: list);
  }

  /// The hub's card body (see [embedded]): the difficulty chips, the level / subject filter with the category, the
  /// engines when there are several, then the tiles (4 across on a wide card, 2 on a phone).
  Widget _embedded(BuildContext context) {
    final engines = {for (final g in items) g.engine}.toList();
    final shown = engine == null ? items : [for (final g in items) if (g.engine == engine) g];
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.mobile;
    Widget chipRow(Key key, List<Widget> chips) => SingleChildScrollView(
          key: key,
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final (i, w) in chips.indexed) ...[if (i > 0) const SizedBox(width: AppSpace.xs), w],
          ]),
        );
    final bar = CourseFilterBar(
      value: filters,
      edu: edu,
      loadEdu: loadEdu,
      withPlace: false,
      countLabel: gamesCountText,
      sheetTitle: t('تصفية الألعاب', 'Filter the games'),
      applyLabel: t('عرض الألعاب', 'Show games'),
      onChanged: onFilters,
    );
    // no filter picked: the button alone, at the end of the difficulty row; else the bar with its chips on a row
    final filterButton = ParentComponent(
      featureKey: kCourseFiltersKey,
      child: Builder(
        builder: (context) => AppButton.ghost(
          key: const ValueKey('games.filter.open'),
          label: t('تصفية', 'Filters'),
          glyph: 'sliders',
          size: AppButtonSize.sm,
          onPressed: () => bar.openSheet(context),
        ),
      ),
    );
    final Widget body;
    if (loading && items.isEmpty) {
      body = const AppListSkeleton(items: 4, padding: EdgeInsets.zero);
    } else if (error != null) {
      body = AppErrorState(message: error, onRetry: onRetry);
    } else if (shown.isEmpty) {
      body = AppEmpty(
        key: const ValueKey('games.empty'),
        icon: Icons.extension_rounded,
        title: filters.hasLevel || difficulty != null || category != null
            ? t('لا توجد ألعاب لهذه الاختيارات بعد', 'No games for these choices yet')
            : t('لا توجد ألعاب بعد', 'No games yet'),
        actionLabel: filters.hasLevel ? t('اعرض كل المستويات', 'Show every level') : null,
        onAction: filters.hasLevel ? () => onFilters(filters.withLevel(null, null)) : null,
      );
    } else {
      body = LayoutBuilder(builder: (context, box) {
        // `.gm-ggrid`: 4 columns, 14 apart (2 on a phone, 10 apart)
        final cols = phone ? 2 : (box.maxWidth >= 720 ? 4 : 3);
        final gap = phone ? AppSpace.sm - AppSpace.hair : AppSpace.sm + AppSpace.hair;
        final w = (box.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final g in shown) SizedBox(width: w, child: GameTile(game: g, rewards: rewards, onTap: () => onOpen?.call(g))),
        ]);
      });
    }
    // nothing published at all: no filters over an empty list
    if (!loading && error == null && items.isEmpty && filters.isEmpty && difficulty == null && category == null) return body;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Expanded(
          child: onDifficulty == null ? const SizedBox.shrink() : chipRow(const ValueKey('games.filter.difficulty'), [
          AppChip(label: t('كل المستويات', 'Any difficulty'), selected: difficulty == null, onTap: () => onDifficulty!(null)),
          for (final k in kGameDifficulties)
            AppChip(
              key: ValueKey('games.difficulty.$k'),
              label: gameDifficultyName(k),
              selected: difficulty == k,
              onTap: () => onDifficulty!(difficulty == k ? null : k),
            ),
        ]),
        ),
        if (filters.isEmpty) ...[const SizedBox(width: AppSpace.xs), filterButton],
      ]),
      if (!filters.isEmpty) ...[
        const SizedBox(height: AppSpace.sm),
        ParentComponent(featureKey: kCourseFiltersKey, child: bar),
      ],
      if (onCategory != null) ...[
        const SizedBox(height: AppSpace.sm),
        chipRow(const ValueKey('games.filter.category'), [
          AppChip(label: t('كل التصنيفات', 'Every category'), selected: category == null, onTap: () => onCategory!(null)),
          for (final k in kGameCategories)
            AppChip(label: gameCategoryName(k), selected: category == k, onTap: () => onCategory!(category == k ? null : k)),
        ]),
      ],
      if (engines.length > 1) ...[
        const SizedBox(height: AppSpace.sm),
        chipRow(const ValueKey('games.engines'), [
          AppChip(label: t('كل الألعاب', 'All games'), selected: engine == null, onTap: () => onEngine?.call(null)),
          for (final e in engines)
            AppChip(
              key: ValueKey('games.engine.$e'),
              icon: gameEngineIcon(e),
              label: gameEngineName(e),
              selected: e == engine,
              onTap: () => onEngine?.call(e == engine ? null : e),
            ),
        ]),
      ],
      SizedBox(height: phone ? AppSpace.md : AppSpace.ml),
      body,
    ]);
  }
}

/// One game as a cover tile (Stu2Games `.gm-gcard`): a 120 px cover in the game's colours with its glyph (or its
/// picture), then the title, the difficulty tag with the stars so far, and the points a play can earn.
class GameTile extends StatelessWidget {
  const GameTile({super.key, required this.game, this.rewards = false, this.onTap});

  final GameSummary game;
  final bool rewards;
  final VoidCallback? onTap;

  static const double _cover = 120, _glyph = 46, _radius = 22, _coverRadius = 16;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final p = game.progress;
    final tone = kit.accent(AppAccent.values[game.engine.codeUnits.fold(0, (a, b) => a + b) % AppAccent.values.length]);
    final url = game.coverUrl;
    final glyph = Icon(gameEngineIcon(game.engine), color: c.onHero, size: _glyph);
    final tag = switch (game.difficulty) {
      'easy' => AppAccent.mint,
      'hard' => AppAccent.pink,
      _ => AppAccent.sun,
    };
    final radius = BorderRadius.circular(_radius);
    return Semantics(
      button: true,
      label: [
        game.title,
        if (game.difficulty.isNotEmpty) gameDifficultyName(game.difficulty),
        if (p == null || p.plays == 0) t('جديدة', 'new') else t('${appNumber(p.stars)} من ٣ نجوم', '${p.stars} of 3 stars'),
      ].join(', '),
      excludeSemantics: true,
      child: AppPressScale(
        enabled: onTap != null,
        child: Material(
          key: ValueKey('games.card.${game.id}'),
          color: c.cardBg,
          shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.divider, width: AppBorder.strong)),
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.sm - AppSpace.hair),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(_coverRadius),
                  child: SizedBox(
                    height: _cover,
                    child: Stack(fit: StackFit.expand, children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: AlignmentDirectional.topStart,
                            end: AlignmentDirectional.bottomEnd,
                            colors: [tone.color, Color.lerp(tone.color, tone.ink, .55)!],
                          ),
                        ),
                      ),
                      // `.gm-gcov::before / ::after`: two soft discs
                      PositionedDirectional(
                        top: -30,
                        end: -20,
                        child: _Disc(size: 90, color: c.onHero.withValues(alpha: .15)),
                      ),
                      PositionedDirectional(
                        bottom: -20,
                        start: 14,
                        child: _Disc(size: 60, color: c.onHero.withValues(alpha: .12)),
                      ),
                      if (url == null)
                        Center(child: glyph)
                      else
                        Image.network(
                          url,
                          fit: BoxFit.cover,
                          cacheHeight: (_cover * MediaQuery.devicePixelRatioOf(context)).round(),
                          excludeFromSemantics: true,
                          frameBuilder: (context, child, frame, sync) => frame == null && !sync ? Center(child: glyph) : child,
                          errorBuilder: (context, error, stack) => Center(child: glyph),
                        ),
                    ]),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.xxs, AppSpace.sm - AppSpace.hair, AppSpace.xxs, AppSpace.xxs),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    AutoDirText(game.title,
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                    const SizedBox(height: AppSpace.xxs),
                    Wrap(spacing: AppSpace.xs - AppSpace.hair, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      if (game.difficulty.isNotEmpty) AppStatusBadge(label: gameDifficultyName(game.difficulty), accent: tag),
                      if (p == null || p.plays == 0)
                        AppStatusBadge(label: t('جديدة', 'New'), accent: AppAccent.sky)
                      else
                        LearnStars(stars: p.stars, size: AppIconSize.sm),
                    ]),
                    const SizedBox(height: AppSpace.xxs),
                    Text(
                      [
                        gameEngineName(game.engine),
                        if (rewards && game.pointsReward > 0)
                          countText(game.pointsReward,
                              ar1: '+نقطة واحدة', ar2: '+نقطتان', arFew: '+{n} نقاط', arMany: '+{n} نقطة', en1: '+1 point', en: '+{n} points'),
                      ].join(t('، ', ', ')),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.meta(context),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Disc extends StatelessWidget {
  const _Disc({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      Container(width: size, height: size, decoration: BoxDecoration(shape: BoxShape.circle, color: color));
}

/// One game: the engine's glyph in a tinted well, the title, the engine's name, the stars so far (or "New") and the
/// points a play can earn (only when [rewards]).
class GameCard extends StatelessWidget {
  const GameCard({super.key, required this.game, this.rewards = false, this.onTap});

  final GameSummary game;
  final bool rewards;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = game.progress;
    final well = AppBlockColors.of(context, AppBlockTone.forKey(game.engine, among: AppBlockTone.coverTones));
    return Semantics(
      button: true,
      label: [
        game.title,
        gameEngineName(game.engine),
        if (p == null || p.plays == 0) t('جديدة', 'new') else t('${p.stars} من 3 نجوم', '${p.stars} of 3 stars'),
      ].join(', '),
      excludeSemantics: true,
      child: AppCard(
        key: ValueKey('games.card.${game.id}'),
        onTap: onTap,
        child: Row(children: [
          GameCover(game: game, well: well),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              AutoDirText(game.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
              const SizedBox(height: AppSpace.xxs),
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(gameEngineName(game.engine), style: AppType.meta(context)),
                if (game.difficulty.isNotEmpty) Text('· ${gameDifficultyName(game.difficulty)}', style: AppType.meta(context)),
                if (p == null || p.plays == 0)
                  AppStatusBadge(label: t('جديدة', 'New'), tone: AppTone.brand, dense: true)
                else
                  LearnStars(stars: p.stars, size: AppIconSize.sm),
                if (rewards && game.pointsReward > 0)
                  AppStatusBadge(
                      label: countText(game.pointsReward,
                          ar1: '+1 نقطة', ar2: '+نقطتان', arFew: '+${game.pointsReward} نقاط', arMany: '+${game.pointsReward} نقطة',
                          en1: '+1 point', en: '+${game.pointsReward} points'),
                      tone: AppTone.gold,
                      dense: true),
              ]),
            ]),
          ),
          const SizedBox(width: AppSpace.xs),
          Icon(Icons.chevron_right_rounded, color: c.textLight),
        ]),
      ),
    );
  }
}

/// A game's cover in the card's well: the image decoded at the well's size (lazy: only when the card is drawn), the
/// engine's glyph while it loads, when it fails and when there is none.
class GameCover extends StatelessWidget {
  const GameCover({super.key, required this.game, required this.well});

  final GameSummary game;
  final AppBlockColors well;

  @override
  Widget build(BuildContext context) {
    final glyph = Container(
      width: AppTouch.primary,
      height: AppTouch.primary,
      decoration: BoxDecoration(color: well.surface, borderRadius: AppRadius.cardAll),
      child: Icon(gameEngineIcon(game.engine), color: well.ink, size: AppIconSize.lg),
    );
    final url = game.coverUrl;
    if (url == null) return glyph;
    final px = (AppTouch.primary * MediaQuery.devicePixelRatioOf(context)).round();
    return ClipRRect(
      borderRadius: AppRadius.cardAll,
      child: Image.network(
        url,
        width: AppTouch.primary,
        height: AppTouch.primary,
        fit: BoxFit.cover,
        cacheWidth: px,
        excludeFromSemantics: true,
        frameBuilder: (context, child, frame, sync) => frame == null && !sync ? glyph : child,
        errorBuilder: (context, error, stack) => glyph,
      ),
    );
  }
}
