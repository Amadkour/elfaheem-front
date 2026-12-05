// lib/features/games/learner/games_home_v4.dart — the learner's Games tab v4 (Games v4 T72, kill switch
// `games.templates_v4`): subjects → a level map per subject, a Review chip when spaced repetition has due items, the
// coins pill, the champions strip, and the settings sheet (reciter + age band + credits).
//
//   GamesHomeV4      the stateful body: ONE `GET /games/v4/home`, then `GET /games?v=4&game_subject_id=` for the
//                    subject on screen (cached per subject); asks the age band once (`needs_age`); a 403
//                    `feature_disabled` tells the tab ([onUnavailable]) to fall back to the classic list.
//   GamesHomeV4View  plain values (test/ui/games_home_v4_test.dart, the goldens): a phone is one column, a wide window
//                    puts the subjects on the left and the map on the right.
//   The champions strip comes from the classic list's `champions` block (the tab already loads it): no request here.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/games/champions/champions_models.dart';
import 'package:flutter_education_app/features/games/champions/champions_page.dart' show championsCountdownText;
import 'package:flutter_education_app/features/home/student/stu_learn_switch.dart';
import 'package:flutter_education_app/features/games/content/games_v4_api.dart';
import 'package:flutter_education_app/features/games/core/age_theme.dart';
import 'package:flutter_education_app/features/games/core/game_template.dart' show kGameTemplates;
import 'package:flutter_education_app/features/games/game_play_page.dart';
import 'package:flutter_education_app/features/games/games_api.dart' show gamesErrorText;
import 'package:flutter_education_app/features/games/games_models.dart';
import 'package:flutter_education_app/features/games/learner/games_settings_sheet.dart';
import 'package:flutter_education_app/features/games/learner/challenges.dart';
import 'package:flutter_education_app/features/games/learner/level_map.dart';
import 'package:flutter_education_app/features/games/learner/nickname_sheet.dart';
import 'package:flutter_education_app/features/games/learner/wardrobe.dart';
import 'package:flutter_education_app/features/games/paths/paths_api.dart' show gamesPathsOff;
import 'package:flutter_education_app/features/games/paths/paths_entry.dart';
import 'package:flutter_education_app/features/nahw/nahw_api.dart' show nahwOff;
import 'package:flutter_education_app/features/games/learner/daily_challenge_card.dart'; // V5 G10 (E45 hook)

/// The side column of the wide home (the rail and the strip) and the compact progress tile.
const double _kRailW = 300;
const double _kRailTileW = 132;

const kGamesTemplatesV4Key = 'games.templates_v4';
bool gamesV4Off() => AppConfig.disableList.contains(kGamesTemplatesV4Key);

/// A subject's glyph (the server sends a Material icon name); anything unknown is a puzzle piece.
IconData subjectIcon(String? name) => switch (name) {
      'menu_book' => Icons.menu_book_rounded,
      'calculate' || 'functions' => Icons.calculate_rounded,
      'science' => Icons.science_rounded,
      'translate' || 'language' => Icons.translate_rounded,
      'history_edu' => Icons.history_edu_rounded,
      'public' || 'map' => Icons.public_rounded,
      'format_quote' => Icons.format_quote_rounded,
      'code' => Icons.code_rounded,
      'palette' => Icons.palette_rounded,
      'mosque' => Icons.mosque_rounded,
      _ => Icons.extension_rounded,
    };

Color? parseHexColor(String? hex) {
  if (hex == null) return null;
  final h = hex.replaceFirst('#', '');
  if (h.length != 6) return null;
  final v = int.tryParse(h, radix: 16);
  return v == null ? null : Color(0xFF000000 | v);
}

String subjectName(V4Subject s) => t(s.nameAr.isEmpty ? s.nameEn : s.nameAr, s.nameEn.isEmpty ? s.nameAr : s.nameEn);

/// A node's label: the template's name (the number is on the node), else the level's own title.
String _templateTitle(V4Level l) {
  final tp = kGameTemplates[l.template];
  if (tp != null && tp.nameAr != tp.key) return t(tp.nameAr, tp.nameEn);
  return GameSummary.fromJson(l.raw).title;
}

/// A subject's levels as map nodes, in play order.
List<LevelNode> levelNodes(List<V4Level> levels) {
  final sorted = [...levels]..sort((a, b) => a.levelNo != b.levelNo ? a.levelNo.compareTo(b.levelNo) : a.id.compareTo(b.id));
  return [
    for (var i = 0; i < sorted.length; i++)
      LevelNode(
        id: sorted[i].id,
        no: sorted[i].levelNo,
        title: _templateTitle(sorted[i]),
        icon: kGameTemplates[sorted[i].template]?.icon,
        stars: GameSummary.fromJson(sorted[i].raw).progress?.stars ?? 0,
        locked: sorted[i].locked,
        sacred: sorted[i].sacred,
        unlockMinStars: sorted[i].unlock['min_stars'] is num ? (sorted[i].unlock['min_stars'] as num).toInt() : 1,
        previousNo: i > 0 ? sorted[i - 1].levelNo : null,
      ),
  ];
}

class GamesHomeV4 extends StatefulWidget {
  const GamesHomeV4({super.key, this.api, this.champions, this.onChampions, this.onUnavailable, this.onProgress, this.viewSwitch});

  final GamesV4Api? api;

  /// See [GamesHomeV4View.onProgress] / [GamesHomeV4View.viewSwitch].
  final VoidCallback? onProgress;
  final Widget? viewSwitch;
  final ChampionsStripData? champions;
  final VoidCallback? onChampions;

  /// The v4 home is refused (kill switch / feature off): the tab shows the classic list instead.
  final VoidCallback? onUnavailable;

  @override
  State<GamesHomeV4> createState() => _GamesHomeV4State();
}

class _GamesHomeV4State extends State<GamesHomeV4> {
  late final GamesV4Api _api = widget.api ?? GamesV4Api();
  V4Home? _home;
  int? _subjectId;
  final Map<int, List<V4Level>> _levels = {};
  bool _loading = true, _levelsLoading = false, _asked = false;
  String? _error;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    GamesBus.revision.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    GamesBus.revision.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final seq = ++_seq;
    if (_home == null) setState(() => _loading = true);
    try {
      final h = await _api.home();
      if (!mounted || seq != _seq) return;
      final ids = {for (final s in h.subjects) s.id};
      final pick = ids.contains(_subjectId) ? _subjectId : (h.continueLevel?.subjectId ?? (h.subjects.isEmpty ? null : h.subjects.first.id));
      setState(() {
        _home = h;
        _loading = false;
        _error = null;
        _levels.clear();
        _subjectId = pick;
      });
      if (pick != null) _loadLevels(pick);
      if (h.profile.needsAge && !_asked) {
        _asked = true;
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!mounted) return;
          final p = await showAgeBandAsk(context, api: _api);
          if (p != null && mounted) _load();
        });
      }
    } catch (e) {
      if (!mounted || seq != _seq) return;
      if (e is ApiException && (e.code == 'feature_disabled' || e.statusCode == 403)) {
        widget.onUnavailable?.call();
        return;
      }
      setState(() {
        _loading = false;
        _error = gamesErrorText(e);
      });
    }
  }

  Future<void> _loadLevels(int id) async {
    if (_levels.containsKey(id)) return;
    setState(() => _levelsLoading = true);
    try {
      final l = await _api.levels(subjectId: id);
      if (!mounted) return;
      setState(() {
        _levels[id] = l;
        _levelsLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _levelsLoading = false);
      showAppNotice(gamesErrorText(e), error: true);
    }
  }

  void _subject(int id) {
    setState(() => _subjectId = id);
    _loadLevels(id);
  }

  void _play(V4Level l, {bool review = false}) => Navigator.of(context).push(MaterialPageRoute<void>(
        settings: RouteSettings(name: '/games/${l.id}'),
        builder: (_) => GamePlayPage(game: GameSummary.fromJson(l.raw), v4: _api, review: review),
      ));

  /// The review round: the level with the most items due.
  Future<void> _review() async {
    final h = _home;
    if (h == null) return;
    if (h.reviewLevels.isEmpty) {
      showAppNotice(t('لا توجد مراجعة الآن', 'Nothing to review right now'));
      return;
    }
    final due = [...h.reviewLevels.entries]..sort((a, b) => b.value.compareTo(a.value));
    try {
      final all = await _api.levels();
      if (!mounted) return;
      for (final e in due) {
        final hit = all.where((l) => l.id == e.key);
        if (hit.isNotEmpty) return _play(hit.first, review: true);
      }
      showAppNotice(t('لا توجد مراجعة الآن', 'Nothing to review right now'));
    } catch (e) {
      if (mounted) showAppNotice(gamesErrorText(e), error: true);
    }
  }

  Future<void> _settings() async {
    final h = _home;
    if (h == null) return;
    await showGamesSettingsSheet(context, profile: h.profile, api: _api);
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final h = _home;
    if (h == null) {
      final state = _loading
          ? const AppListSkeleton(items: 4, padding: EdgeInsets.zero)
          : AppErrorState(message: _error, onRetry: _load);
      return Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (widget.viewSwitch != null) ...[widget.viewSwitch!, const SizedBox(height: AppSpace.md)],
          Expanded(child: state),
        ]),
      );
    }
    final id = _subjectId;
    final cont = h.continueLevel;
    return AppRefresh(
      onRefresh: _load,
      child: GamesHomeV4View(
        home: h,
        levels: id == null ? null : _levels[id],
        levelsLoading: _levelsLoading,
        subjectId: id,
        onSubject: _subject,
        onOpen: _play,
        onContinue: cont == null || cont.locked ? null : () => _play(cont),
        onReview: _review,
        onSettings: _settings,
        onNickname: () => showNicknameSheet(context),
        onChallenges: gamesChallengesOff() ? null : () => Navigator.of(context).push(MaterialPageRoute<void>(settings: const RouteSettings(name: '/games/challenges'), builder: (_) => GamesChallengesPage(api: _api, ageBand: h.profile.ageBand))),
        onWardrobe: () => showWardrobe(context, api: _api, ageBand: h.profile.ageBand).then((_) { if (mounted) _load(); }),
        champions: widget.champions,
        onChampions: widget.onChampions,
        onProgress: widget.onProgress,
        viewSwitch: widget.viewSwitch,
        // V5 G10 (E45 hook): today's challenge, draws nothing without one (daily_challenge_card.dart)
        lead: const GamesDailyCard(),
        // v5 G7: the learning paths, while `games.paths` is on (the Nahw one also needs the Nahw tab's switch)
        onQuranPath: gamesPathsOff() ? null : () => openLearningPaths(context).then((_) { if (mounted) _load(); }),
        onNahwPath: gamesPathsOff() || nahwOff() ? null : () => openLearningPaths(context, kind: 'nahw'),
      ),
    );
  }
}

/// The body with plain values.
class GamesHomeV4View extends StatelessWidget {
  const GamesHomeV4View({
    super.key,
    required this.home,
    required this.levels,
    required this.subjectId,
    this.levelsLoading = false,
    this.onSubject,
    this.onOpen,
    this.onContinue,
    this.onReview,
    this.onSettings,
    this.onNickname,
    this.onWardrobe,
    this.champions,
    this.onChampions,
    this.showCoins,
    this.onChallenges,
    this.onProgress,
    this.viewSwitch,
    this.onQuranPath,
    this.onNahwPath,
    this.lead,
  });

  /// Drawn first under the hero (the page passes today's challenge card; null = nothing).
  final Widget? lead;

  /// Open the Quran / the Nahw learning path (v5 G7); null hides that card.
  final VoidCallback? onQuranPath, onNahwPath;

  final V4Home home;

  /// The levels of [subjectId] (null = not loaded yet).
  final List<V4Level>? levels;
  final int? subjectId;
  final bool levelsLoading;
  final ValueChanged<int>? onSubject;
  final ValueChanged<V4Level>? onOpen;
  final VoidCallback? onContinue, onReview, onSettings, onChampions;

  /// Opens "your name in games" (the nickname and picture other players see, WP4); null hides the chip.
  final VoidCallback? onNickname;

  /// Opens the wardrobe (T73); shown beside the coins while `games.cosmetics` is on.
  final VoidCallback? onWardrobe;
  final ChampionsStripData? champions;

  /// Null = follow the `games.cosmetics` kill switch.
  final bool? showCoins;

  /// Opens the challenges page (T76); the chip shows while `games.challenges` is on.
  final VoidCallback? onChallenges;

  /// Opens "تقدّمي وشاراتي" (the progress and badges page); null hides its tile.
  final VoidCallback? onProgress;

  /// The Levels / Quick games pill of the tab, drawn at the top of the levels card.
  final Widget? viewSwitch;

  @override
  Widget build(BuildContext context) {
    final p = home.profile;
    final theme = AgeTheme.of(context, band: p.ageBand);
    return AgeThemeScope(
      theme: theme,
      child: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 900;
        final subjects = [for (final s in home.subjects) if (s.levels > 0) s];
        V4Subject? cur;
        for (final s in subjects) {
          if (s.id == subjectId) cur = s;
        }
        final coins = (showCoins ?? !AppConfig.disableList.contains('games.cosmetics')) ? p.coins : null;
        // the review counts only what its tap can open (the levels with items due), so it is never a dead tap
        final reviewDue = home.reviewLevels.values.fold(0, (a, b) => a + b);
        final cont = home.continueLevel;
        final playable = cont != null && !cont.locked;
        final hero = StuLearnHero(
          current: 'games',
          hero: AppHero(
          surface: false,
          title: t('العب وتعلّم', 'Play and learn'),
          leading: const _Mascot(),
          wipe: false,
          // Stu2Games web: the forward button on the hero's end side
          trailing: wide && playable && onContinue != null
              ? Align(
                  alignment: AlignmentDirectional.bottomEnd,
                  child: AppButton.hot(
                    key: const ValueKey('games.v4.heroContinue'),
                    label: t('كمّل المستوى ${cont.levelNo}', 'Continue level ${cont.levelNo}'),
                    icon: Icons.play_arrow_rounded,
                    onPressed: onContinue,
                  ),
                )
              : null,
          actions: [
            _HeroChips(
            coins: coins,
            stars: subjects.fold<int>(0, (a, s) => a + s.stars),
            onSettings: onSettings,
            onNickname: onNickname,
          ),
          ],
          ),
        );
        final contCard = !playable
            ? null
            : _ContinueCard(level: cont, subject: [for (final s in subjects) if (s.id == cont.subjectId) s].firstOrNull, onTap: onContinue);
        final reviewCard = reviewDue > 0 ? _ReviewCard(due: reviewDue, onTap: onReview) : null;
        final strip = champions == null ? null : _ChampionsBanner(data: champions!, onOpen: onChampions);
        final board = champions == null || champions!.top.isEmpty ? null : _TopBoard(data: champions!, onAll: onChampions);
        final map = _MapCard(subject: cur, levels: levels, loading: levelsLoading, home: home, onOpen: onOpen);
        // Stu2Games: the subjects are one row of chips (the chosen one filled); the levels of the chosen one below
        final chips = SingleChildScrollView(
          key: const ValueKey('games.v4.subjects'),
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final (i, s) in subjects.indexed) ...[
              if (i > 0) const SizedBox(width: AppSpace.xs),
              _SubjectChip(subject: s, selected: s.id == subjectId, onTap: () => onSubject?.call(s.id)),
            ],
          ]),
        );
        final Widget levelsBody;
        if (subjects.isEmpty) {
          levelsBody = AppEmpty(key: const ValueKey('games.v4.empty'), icon: Icons.extension_rounded, title: t('لا توجد مواد بعد', 'No subjects yet'));
        } else if (wide) {
          levelsBody = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (board != null) ...[SizedBox(width: _kRailW, child: board), const SizedBox(width: AppSpace.md)],
            Expanded(child: map),
          ]);
        } else {
          levelsBody = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            map,
            if (board != null) ...[const SizedBox(height: AppSpace.md), board],
          ]);
        }
        final cardHead = wide
            ? Row(children: [
                if (viewSwitch != null) ...[SizedBox(width: _kRailW + _kRailTileW, child: viewSwitch!), const SizedBox(width: AppSpace.md)],
                Expanded(child: Align(alignment: AlignmentDirectional.centerEnd, child: chips)),
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (viewSwitch != null) ...[viewSwitch!, const SizedBox(height: AppSpace.md)],
                chips,
              ]);
        final shortcuts = [
          if (onProgress != null)
            (key: 'games.v4.progress', icon: Icons.bar_chart_rounded, accent: AppAccent.sky, label: t('تقدّمي وشاراتي', 'My progress and badges'), sub: null, onTap: onProgress!),
          if (coins != null && onWardrobe != null)
            (key: 'games.v4.wardrobe', icon: Icons.checkroom_rounded, accent: AppAccent.pink, label: t('خزانتي', 'Wardrobe'), sub: 'stu_games_dress'.tr, onTap: onWardrobe!),
          if (onChallenges != null)
            (key: 'games.v4.challenges', icon: Icons.bolt_rounded, accent: AppAccent.sun, label: t('التحدّيات', 'Challenges'), sub: null, onTap: onChallenges!),
        ];
        return SdHeroList(hero: hero, width: AppWidth.wide, children: [
          ?lead,
          // wide (Stu2Games web): "continue" and the review side by side; a phone stacks them
          if (wide && contCard != null && reviewCard != null) ...[
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: contCard),
                const SizedBox(width: AppSpace.sm),
                Expanded(child: reviewCard),
              ]),
            ),
            const SizedBox(height: AppSpace.sm),
          ] else ...[
            if (contCard != null) ...[contCard, const SizedBox(height: AppSpace.sm)],
            if (reviewCard != null) ...[reviewCard, const SizedBox(height: AppSpace.sm)],
          ],
          if (strip != null) ...[strip, const SizedBox(height: AppSpace.sm)],
          if (shortcuts.isNotEmpty)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (i, s) in shortcuts.indexed) ...[
                if (i > 0) const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: AppPop(
                    delay: Duration(milliseconds: 80 * i),
                    child: _ShortcutTile(key: ValueKey(s.key), icon: s.icon, accent: s.accent, label: s.label, sub: wide ? s.sub : null, onTap: s.onTap, row: wide),
                  ),
                ),
              ],
            ]),
          const SizedBox(height: AppSpace.md),
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (subjects.isEmpty) ...[
                if (viewSwitch != null) ...[viewSwitch!, const SizedBox(height: AppSpace.md)],
              ] else ...[cardHead, const SizedBox(height: AppSpace.md)],
              levelsBody,
            ]),
          ),
          // the learning paths (v5 G7) are kept under the levels (the design's switch opens the Quran / Nahw tabs)
          if (onQuranPath != null || onNahwPath != null) ...[
            const SizedBox(height: AppSpace.md),
            PathEntryCards(onQuran: onQuranPath, onNahw: onNahwPath),
          ],
        ]);
      }),
    );
  }
}

/// The games' mascot on the hero: a drawn glyph in a glass square (no picture of a living being on Quran screens;
/// here it is a plain game pad).
class _Mascot extends StatelessWidget {
  const _Mascot();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ExcludeSemantics(
      child: AppWobble(
        child: Container(
          decoration: BoxDecoration(
            color: c.heroGlass,
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
          ),
          child: Icon(Icons.sports_esports_rounded, color: c.onHero, size: AppIconSize.xl),
        ),
      ),
    );
  }
}

/// The hero's chips: the coins (sun) and the settings button.
class _HeroChips extends StatelessWidget {
  const _HeroChips({this.coins, this.stars = 0, this.onSettings, this.onNickname});

  final int? coins;

  /// Every star earned across the subjects (the hero's second pill, Stu2Games).
  final int stars;
  final VoidCallback? onSettings, onNickname;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    final sun = kit.accent(AppAccent.sun);
    return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
      if (coins != null)
        Semantics(
          label: countText(coins!, ar1: 'عملة واحدة', ar2: 'عملتان', arFew: '{n} عملات', arMany: '{n} عملة', en1: '1 coin', en: '{n} coins'),
          excludeSemantics: true,
          child: Container(
            key: const ValueKey('games.v4.coins'),
            constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.xs),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
            decoration: BoxDecoration(color: sun.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.toll_rounded, color: sun.ink, size: AppIconSize.md),
              const SizedBox(width: AppSpace.xs),
              AppOdometer('$coins', memoryKey: 'games.coins', style: AppType.figure(context).copyWith(color: sun.ink)),
            ]),
          ),
        ),
      if (stars > 0)
        Semantics(
          label: countText(stars, ar1: 'نجمة واحدة', ar2: 'نجمتان', arFew: '{n} نجوم', arMany: '{n} نجمة', en1: '1 star', en: '{n} stars'),
          excludeSemantics: true,
          child: Container(
            key: const ValueKey('games.v4.stars'),
            constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.xs),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
            decoration: BoxDecoration(color: kit.warmTone.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.star_rounded, color: kit.warmTone.ink, size: AppIconSize.md),
              const SizedBox(width: AppSpace.xs),
              Text('$stars', style: AppType.figure(context).copyWith(color: kit.warmTone.ink)),
            ]),
          ),
        ),
      // Stu2Games draws only the pills and the settings: "your name in games" stays, as a quiet round button
      if (onNickname != null)
        AppIconButton(
          key: const ValueKey('games.v4.nickname'),
          icon: Icons.badge_outlined,
          tooltip: 'sd_nick_chip'.tr,
          onHero: true,
          onPressed: onNickname,
        ),
      AppIconButton(
        key: const ValueKey('games.v4.settings'),
        icon: Icons.tune_rounded,
        tooltip: t('إعدادات الألعاب', 'Games settings'),
        onHero: true,
        onPressed: onSettings,
      ),
    ]);
  }
}

/// "مراجعة: ٦ أسئلة تنتظرك": the questions you missed, back on time.
class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.due, this.onTap});

  final int due;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final sun = context.colors.kit.accent(AppAccent.sun);
    return Semantics(
      button: true,
      label: t('مراجعة، $due ينتظر', 'Review, $due due'),
      excludeSemantics: true,
      child: _WashCard(
        key: const ValueKey('games.v4.review'),
        wash: sun.tint,
        onTap: onTap,
        child: Row(children: [
          AppIconBox(icon: Icons.sync_rounded, tone: sun, solid: true),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(
                  countText(due,
                      ar1: 'مراجعة: سؤال واحد ينتظرك',
                      ar2: 'مراجعة: سؤالان ينتظرانك',
                      arFew: 'مراجعة: {n} أسئلة تنتظرك',
                      arMany: 'مراجعة: {n} سؤالًا ينتظرك',
                      en1: 'Review: 1 question is waiting',
                      en: 'Review: {n} questions are waiting'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.tileTitle(context)),
              Text('sd_games_review_sub'.tr, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// One of the three shortcut tiles under the cards (progress, wardrobe, challenges).
class _ShortcutTile extends StatelessWidget {
  const _ShortcutTile({super.key, required this.icon, required this.accent, required this.label, required this.onTap, this.sub, this.row = false});

  final IconData icon;
  final AppAccent accent;
  final String label;

  /// Wide only: one quiet line under the label.
  final String? sub;
  final VoidCallback onTap;

  /// Wide (Stu2Games web): the icon beside the label instead of over it.
  final bool row;

  @override
  Widget build(BuildContext context) {
    final tone = context.colors.kit.accent(accent);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: AppCard(
        onTap: onTap,
        padding: EdgeInsets.symmetric(horizontal: row ? AppSpace.md : AppSpace.xs, vertical: AppSpace.md),
        child: row
            ? Row(children: [
                AppIconBox(icon: icon, tone: tone, solid: true),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
                    if (sub != null) Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                  ]),
                ),
              ])
            : Column(mainAxisSize: MainAxisSize.min, children: [
                AppIconBox(icon: icon, tone: tone, solid: true),
                const SizedBox(height: AppSpace.xs),
                Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppType.tileTitle(context)),
              ]),
      ),
    );
  }
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.level, this.subject, this.onTap});
  final V4Level level;
  final V4Subject? subject;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final grape = c.kit.accent(AppAccent.grape);
    final g = GameSummary.fromJson(level.raw);
    final radius = BorderRadius.circular(AppRadius.cardFor(MediaQuery.sizeOf(context).width));
    // Stu2Games: a filled card in the play colours, the white play disc on the start side
    return Semantics(
      button: true,
      label: '${t('تابع', 'Continue')}, ${g.title}',
      excludeSemantics: true,
      child: AppPressScale(
        enabled: onTap != null,
        child: Container(
          key: const ValueKey('games.v4.continue'),
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              colors: [grape.color, grape.ink],
              begin: AlignmentDirectional.topEnd,
              end: AlignmentDirectional.bottomStart,
            ),
            boxShadow: AppElevation.of(context, 2),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: radius,
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.md),
                child: Row(children: [
                  Container(
                    width: AppTouch.primary,
                    height: AppTouch.primary,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: c.cardBg),
                    child: Icon(Icons.play_arrow_rounded, color: grape.ink, size: AppIconSize.xl),
                  ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('stu_games_pick_up'.tr, style: AppType.meta(context).copyWith(color: c.onHero)),
                      const SizedBox(height: AppSpace.xxs),
                      Text(t('المستوى ${level.levelNo}: ${g.title}', 'Level ${level.levelNo}: ${g.title}'),
                          maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.onHero)),
                      if (subject != null)
                        Text(subjectName(subject!),
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHero)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A white card washing into [wash] at its end (Stu2Games' review card).
class _WashCard extends StatelessWidget {
  const _WashCard({super.key, required this.wash, required this.child, this.onTap});

  final Color wash;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.cardFor(MediaQuery.sizeOf(context).width));
    return AppPressScale(
      enabled: onTap != null,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: AlignmentDirectional.centerStart,
            end: AlignmentDirectional.centerEnd,
            colors: [c.cardBg, wash],
          ),
          boxShadow: AppElevation.of(context, 1),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(padding: const EdgeInsets.all(AppSpace.md), child: child),
          ),
        ),
      ),
    );
  }
}

/// "أبطال اليوم": the champions strip of Stu2Games, a filled band in the games colours with the trophy, my place
/// and the time left, the top three as small discs at its end (no request of its own: GET /games' block).
class _ChampionsBanner extends StatelessWidget {
  const _ChampionsBanner({required this.data, this.onOpen});

  final ChampionsStripData data;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final grape = kit.accent(AppAccent.grape), pink = kit.accent(AppAccent.pink);
    final me = data.me;
    final end = data.periodEnd;
    final weekly = data.period == 'weekly';
    final title = weekly ? t('أبطال الأسبوع', 'This week\'s champions') : t('أبطال اليوم', 'Today\'s champions');
    final line = [
      if (me?.rank != null) t('ترتيبك ${me!.rank}', 'You are number ${me.rank}'),
      if (end != null) championsCountdownText(end.difference(DateTime.now().toUtc())),
    ].join(t('، ', ', '));
    final sub = data.top.isEmpty ? t('العب ٣ ألعاب مختلفة لتدخل اللوحة', 'Play 3 different games to enter') : line;
    final radius = BorderRadius.circular(AppRadius.cardFor(MediaQuery.sizeOf(context).width));
    final tones = [kit.accent(AppAccent.sky), kit.accent(AppAccent.sun), kit.accent(AppAccent.pink)];
    final icons = [Icons.bolt_rounded, Icons.star_rounded, Icons.edit_rounded];
    return Semantics(
      button: true,
      label: [title, for (final r in data.top) '${r.rank ?? ''} ${r.name}', sub].join(', '),
      excludeSemantics: true,
      child: AppPressScale(
        enabled: onOpen != null,
        child: Container(
          key: const ValueKey('games.champions.strip'),
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: AlignmentDirectional.centerStart,
              end: AlignmentDirectional.centerEnd,
              colors: [grape.color, pink.color],
            ),
            boxShadow: AppElevation.of(context, 2),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: radius,
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.md),
                child: Row(children: [
                  Container(
                    width: AppTouch.primary,
                    height: AppTouch.primary,
                    decoration: BoxDecoration(
                      color: c.heroGlass,
                      borderRadius: BorderRadius.circular(AppRadius.tile),
                      border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
                    ),
                    child: Icon(Icons.emoji_events_outlined, color: kit.accent(AppAccent.sun).color, size: AppIconSize.lg),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.onHero)),
                      if (sub.isNotEmpty)
                        Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHero)),
                    ]),
                  ),
                  if (data.top.isNotEmpty && MediaQuery.sizeOf(context).width >= Breakpoints.mobile) ...[
                    const SizedBox(width: AppSpace.xs),
                    // the top three as discs, overlapping like the design's stack
                    SizedBox(
                      width: AppIconSize.xl + (data.top.take(3).length - 1) * AppIconSize.md,
                      height: AppIconSize.xl,
                      child: Stack(children: [
                        for (var i = 0; i < data.top.take(3).length; i++)
                          PositionedDirectional(
                            end: i * AppIconSize.md,
                            child: Container(
                              width: AppIconSize.xl,
                              height: AppIconSize.xl,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: tones[i].color,
                                border: Border.all(color: c.onHero, width: AppBorder.line),
                              ),
                              child: Icon(icons[i], color: c.onHero, size: AppIconSize.sm),
                            ),
                          ),
                      ]),
                    ),
                  ],
                  const SizedBox(width: AppSpace.xs),
                  Icon(Icons.chevron_right_rounded, color: c.onHero),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "متصدرين اليوم / الأسبوع": the side card of the levels (wide) or under the map (phone): the board's top rows by
/// nickname with their points, "الكل" opens the Hall of Champions.
class _TopBoard extends StatelessWidget {
  const _TopBoard({required this.data, this.onAll});

  final ChampionsStripData data;
  final VoidCallback? onAll;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final weekly = data.period == 'weekly';
    final tones = [kit.accent(AppAccent.sun), kit.accent(AppAccent.sky), kit.accent(AppAccent.pink), kit.accent(AppAccent.grape), kit.accent(AppAccent.mint)];
    final icons = [Icons.star_rounded, Icons.bolt_rounded, Icons.favorite_rounded, Icons.auto_awesome_rounded, Icons.eco_rounded];
    final rows = [...data.top];
    final me = data.me;
    if (me != null && !rows.any((r) => r.isMe)) rows.add(me);
    return Container(
      key: const ValueKey('games.v4.board'),
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: AppRadius.blockAll,
        border: Border.all(color: c.divider, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(weekly ? t('متصدرين الأسبوع', 'Top of the week') : t('متصدرين اليوم', 'Top of the day'),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
              if (data.scope.name.isNotEmpty)
                Text(data.scope.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
          if (onAll != null) AppButton.ghost(label: t('الكل', 'All'), size: AppButtonSize.sm, onPressed: onAll),
        ]),
        const SizedBox(height: AppSpace.sm),
        for (final (i, r) in rows.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
            child: Row(children: [
              SizedBox(
                width: AppIconSize.lg,
                child: Text('${r.rank ?? '-'}', style: AppType.meta(context).copyWith(color: c.textMedium)),
              ),
              Container(
                width: AppIconSize.xl,
                height: AppIconSize.xl,
                decoration: BoxDecoration(shape: BoxShape.circle, color: tones[i % tones.length].color),
                child: Icon(icons[i % icons.length], color: c.onHero, size: AppIconSize.sm),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text(r.isMe ? t('أنت', 'You') : (r.name.isEmpty ? t('لاعب', 'Player') : r.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.row(context).copyWith(fontWeight: r.isMe ? FontWeight.w800 : null)),
              ),
              Text('${r.points}', style: AppType.meta(context).copyWith(color: c.textMedium)),
            ]),
          ),
      ]),
    );
  }
}

/// A subject as a chip of the Stu2Games row: the chosen one filled in the games ink.
class _SubjectChip extends StatelessWidget {
  const _SubjectChip({required this.subject, required this.selected, this.onTap});
  final V4Subject subject;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = c.kit.accent(AppAccent.grape).ink;
    final shape = BorderRadius.circular(AppRadius.pill);
    return Semantics(
      button: true,
      selected: selected,
      label: '${subjectName(subject)}, ${subject.done}/${subject.levels}',
      excludeSemantics: true,
      child: Material(
        color: selected ? ink : c.cardBg,
        shape: RoundedRectangleBorder(borderRadius: shape, side: BorderSide(color: selected ? ink : c.divider, width: AppBorder.hairline)),
        child: InkWell(
          key: ValueKey('games.v4.subject.${subject.id}'),
          borderRadius: shape,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
              child: Center(
                widthFactor: 1,
                child: Text(subjectName(subject),
                    maxLines: 1,
                    style: AppType.label(context).copyWith(color: selected ? c.onHero : c.textDark, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MapCard extends StatelessWidget {
  const _MapCard({required this.subject, required this.levels, required this.loading, required this.home, this.onOpen});
  final V4Subject? subject;
  final List<V4Level>? levels;
  final bool loading;
  final V4Home home;
  final ValueChanged<V4Level>? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final age = AgeThemeScope.of(context);
    final s = subject;
    final tint = parseHexColor(s?.color) ?? age.palette.accent;
    final ls = levels;
    final nodes = ls == null ? const <LevelNode>[] : levelNodes(ls);
    final cont = home.continueLevel?.id;
    final Widget content;
    if (ls == null || (loading && ls.isEmpty)) {
      content = const AppListSkeleton(items: 3, padding: EdgeInsets.zero);
    } else if (ls.isEmpty) {
      content = AppEmpty(key: const ValueKey('games.v4.noLevels'), icon: Icons.hourglass_empty_rounded, title: t('لا مستويات لك هنا بعد', 'No levels for you here yet'));
    } else {
      content = LevelMap(
        key: ValueKey('games.v4.map.${s?.id}'),
        nodes: nodes,
        currentId: currentNodeId(nodes, preferred: cont),
        tint: tint,
        equipped: home.profile.equipped,
        onOpen: (n) => onOpen?.call(ls.firstWhere((l) => l.id == n.id)),
        onLocked: (n) => showAppNotice(n.unlockText),
      );
    }
    final quran = s != null && (s.key.contains('quran') || (ls?.any((l) => (l.topic ?? '').startsWith('juz') || (l.topic ?? '').startsWith('surah')) ?? false));
    final bleed = content is LevelMap;
    final side = bleed ? 0.0 : AppSpace.md;
    Widget pad(Widget w) => bleed ? Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.md), child: w) : w;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: AppRadius.blockAll,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.alphaBlend(tint.withValues(alpha: age.age == GameAge.kids ? 0.16 : 0.08), c.cardBg), c.cardBg],
        ),
        border: Border.all(color: c.divider, width: AppBorder.hairline),
      ),
      // the map runs edge to edge (its landscape fills the card); the title and the credit keep the side padding
      child: ClipRRect(
        borderRadius: AppRadius.blockAll,
        child: Padding(
          padding: EdgeInsets.fromLTRB(side, AppSpace.md, side, bleed && !quran ? 0 : AppSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (s != null) ...[
              pad(Text(subjectName(s), style: AppType.pageTitle(context))),
              const SizedBox(height: AppSpace.xxs),
              pad(Row(children: [
                Icon(Icons.star_rounded, size: AppIconSize.sm, color: age.palette.gold),
                const SizedBox(width: AppSpace.xs),
                Expanded(
                  child: Text(t('${s.done} من ${s.levels} مستوى · ${s.stars} نجمة', '${s.done} of ${s.levels} levels · ${s.stars} stars'),
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                ),
              ])),
              const SizedBox(height: AppSpace.md),
            ],
            content,
            if (quran) ...[const SizedBox(height: AppSpace.xs), pad(const TanzilCredit())],
          ]),
        ),
      ),
    );
  }
}
