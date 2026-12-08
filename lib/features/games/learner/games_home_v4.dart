// lib/features/games/learner/games_home_v4.dart — the learner's Games tab v4 (Games v4 T72, kill switch
// `games.templates_v4`): subjects → a level map per subject, a Review chip when spaced repetition has due items, the
// coins pill, the champions strip, and the settings sheet (reciter + age band + credits).
//
//   GamesHomeV4      the stateful body: ONE `GET /games/v4/home`, then `GET /games?v=4&game_subject_id=` for the
//                    subject on screen (cached per subject); asks the age band once (`needs_age`); a 403
//                    `feature_disabled` tells the tab ([onUnavailable]) to fall back to the classic list.
//   GamesHomeV4View  plain values (test/ui/games_home_v4_test.dart, the goldens): a phone is one column, a wide window
//                    puts the subjects on the left and the map on the right.
//   The hubs (Hubs U2, game_hubs.dart): one quiet `GET /games/hubs` next to the home while `games.hub_mix` is on; a link's
//   `requestedGameHub` is opened here once they came. With no subject yet, the empty card starts a mix or the quick games.
//   The champions strip comes from the classic list's `champions` block (the tab already loads it): no request here.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/kit_line_icons.dart' show KitLineIcon;
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/games/learner/games_kit.dart';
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
import 'package:flutter_education_app/features/games/learner/game_hubs.dart';
import 'package:flutter_education_app/features/games/learner/games_owl.dart';
import 'package:flutter_education_app/features/games/learner/games_settings_sheet.dart';
import 'package:flutter_education_app/features/games/learner/challenges.dart';
import 'package:flutter_education_app/features/games/learner/level_map.dart';
import 'package:flutter_education_app/features/games/learner/nickname_sheet.dart';
import 'package:flutter_education_app/features/games/learner/wardrobe.dart';
import 'package:flutter_education_app/features/games/paths/paths_api.dart' show gamesPathsOff;
import 'package:flutter_education_app/features/games/paths/paths_entry.dart';
import 'package:flutter_education_app/features/hubs/games_hub.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart' show QuranHubApi;
import 'package:flutter_education_app/features/nahw/nahw_api.dart' show nahwOff;
import 'package:flutter_education_app/features/games/learner/daily_challenge_card.dart'; // V5 G10 (E45 hook)

/// The Levels / Quick games pill of the levels card on a wide window (Stu2Games `.gm-seg`).
const double _kSwitchW = 280;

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
  const GamesHomeV4({super.key, this.api, this.champions, this.onChampions, this.onUnavailable, this.onProgress, this.viewSwitch, this.quickGames, this.heroHelp, this.onQuick, this.hubsApi, this.quranApi});

  final GamesV4Api? api;

  /// Tests: the hubs' calls and the Quran switch.
  final GamesHubApi? hubsApi;
  final QuranHubApi? quranApi;

  /// Shows the quick games (the empty card's way on when there is no mix either).
  final VoidCallback? onQuick;

  /// See [GamesHomeV4View.onProgress] / [GamesHomeV4View.viewSwitch] / [GamesHomeV4View.quickGames] /
  /// [GamesHomeV4View.heroHelp].
  final VoidCallback? onProgress;
  final Widget? viewSwitch, quickGames, heroHelp;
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

  late final GamesHubApi _hubsApi = widget.hubsApi ?? GamesHubApi();
  GameHubs? _hubs;
  bool _hubsError = false, _hubOpen = false, _asking = false;
  String? _switching;

  @override
  void initState() {
    super.initState();
    GamesBus.revision.addListener(_load);
    requestedGameHub.addListener(_openRequested);
    _load();
  }

  @override
  void dispose() {
    GamesBus.revision.removeListener(_load);
    requestedGameHub.removeListener(_openRequested);
    super.dispose();
  }

  /// The home never waits for the hubs: a failure is one compact card, a refusal draws nothing.
  Future<void> _loadHubs() async {
    if (gamesHubMixOff()) {
      requestedGameHub.value = null;
      if (_hubs != null || _hubsError) {
        setState(() {
          _hubs = null;
          _hubsError = false;
        });
      }
      return;
    }
    try {
      final h = await _hubsApi.hubs();
      if (!mounted) return;
      setState(() {
        _hubs = h;
        _hubsError = false;
      });
      _openRequested();
    } catch (e) {
      if (!mounted) return;
      final refused = e is ApiException && (e.statusCode == 403 || e.statusCode == 404);
      if (refused) requestedGameHub.value = null;
      setState(() {
        if (refused) _hubs = null;
        _hubsError = !refused && _hubs == null;
      });
    }
  }

  /// A link asked for a hub: open it as soon as the hubs are here and nothing else is being asked.
  void _openRequested() {
    final key = requestedGameHub.value, h = _hubs;
    if (key == null || h == null || _asking || _home == null || !mounted) return;
    requestedGameHub.value = null;
    final hub = h.hub(key);
    if (hub == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _openHub(hub);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _openHub(GameHub hub) async {
    final h = _hubs;
    if (h == null || _hubOpen) return;
    _hubOpen = true;
    try {
      final changed = await openGameHub(context, h, hub,
          api: _hubsApi,
          quran: widget.quranApi,
          equipped: _home?.profile.equipped ?? const {},
          onSwitching: (on) {
            if (mounted) setState(() => _switching = on ? hub.key : null);
          });
      if (changed && mounted) _loadHubs();
    } finally {
      _hubOpen = false;
    }
  }

  /// What the empty card starts: the first hub with questions, else the quick games.
  VoidCallback? get _playSomething {
    final hub = _hubs?.hubs.where((h) => h.total > 0 && !h.needsSwitch).firstOrNull;
    return hub == null ? null : () => _openHub(hub);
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
      _loadHubs();
      if (pick != null) _loadLevels(pick);
      if (h.profile.needsAge && !_asked) {
        _asked = _asking = true;
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!mounted) return;
          final p = await showAgeBandAsk(context, api: _api);
          _asking = false;
          if (!mounted) return;
          p != null ? _load() : _openRequested();
        });
      }
    } catch (e) {
      if (!mounted || seq != _seq) return;
      if (e is ApiException && (e.code == 'feature_disabled' || e.statusCode == 403)) {
        requestedGameHub.value = null;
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
        quickGames: widget.quickGames,
        heroHelp: widget.heroHelp,
        // V5 G10 (E45 hook): today's challenge, draws nothing without one (daily_challenge_card.dart)
        lead: const GamesDailyCard(),
        hubs: (_hubs?.hubs.isNotEmpty ?? false) || _hubsError
            ? GameHubsCard(hubs: _hubs, error: _hubsError, busy: _switching, onOpen: _openHub, onRetry: _loadHubs)
            : null,
        onPlaySomething: _playSomething,
        onQuick: widget.onQuick,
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
    this.quickGames,
    this.heroHelp,
    this.onQuranPath,
    this.onNahwPath,
    this.lead,
    this.hubs,
    this.onPlaySomething,
    this.onQuick,
  });

  /// The hubs' card, under "continue" and the review (null = nothing).
  final Widget? hubs;

  /// With no subject yet: starts a mix; [onQuick] shows the quick games when there is none.
  final VoidCallback? onPlaySomething, onQuick;

  /// The quick games (the tab's classic list, embedded): when set, the levels card shows them in place of the map
  /// (Stu2Games `view-classic`: the hub stays, only the card's body changes).
  final Widget? quickGames;

  /// The page's help button, drawn after the hero's settings on a wide window (the shell's bar has no room for it).
  final Widget? heroHelp;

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
        // Stu2Games `.gm-owl`: 120 x 132 on a wide window, 64 x 70 on a phone (the design's 760 px step)
        final phone = MediaQuery.sizeOf(context).width < Breakpoints.mobile;
        final owlW = phone ? 64.0 : 120.0;
        final bubble = wide ? _unlockHint(levels) : null;
        final hero = StuLearnHero(
          current: 'games',
          hero: AppHero(
          surface: false,
          title: t('العب وتعلّم', 'Play and learn'),
          leading: GamesOwl(equipped: p.equipped, width: owlW),
          leadingBox: Size(owlW, owlW * 132 / 120),
          wipe: false,
          aboveTitle: bubble == null ? null : _Bubble(text: bubble),
          // Stu2Games web: the forward button on the hero's end side
          trailing: wide && playable && onContinue != null
              ? Align(
                  alignment: AlignmentDirectional.bottomEnd,
                  child: AppButton.hot(
                    key: const ValueKey('games.v4.heroContinue'),
                    label: t('أكمل المستوى ${appNumber(cont.levelNo)}', 'Continue level ${cont.levelNo}'),
                    glyph: 'playtri',
                    onPressed: onContinue,
                  ),
                )
              : null,
          belowTitle: _HeroChips(
            coins: coins,
            stars: subjects.fold<int>(0, (a, s) => a + s.stars),
            streak: home.streakDays,
            onSettings: onSettings,
            onNickname: onNickname,
            help: heroHelp,
          ),
          ),
        );
        final contCard = !playable
            ? null
            : _ContinueCard(level: cont, subject: [for (final s in subjects) if (s.id == cont.subjectId) s].firstOrNull, onTap: onContinue);
        final reviewCard = reviewDue > 0 ? _ReviewCard(due: reviewDue, onTap: onReview) : null;
        final strip = champions == null ? null : _ChampionsBanner(data: champions!, onOpen: onChampions);
        final board = champions == null || champions!.top.isEmpty ? null : _TopBoard(data: champions!, onAll: onChampions);
        final map = _MapCard(subject: cur, levels: levels, loading: levelsLoading, home: home, onOpen: onOpen);
        final quick = quickGames;
        // Stu2Games: the subjects are one row of `.k-chip`s (the chosen one filled); the levels of the chosen one
        // below. The quick games do not follow the subjects, so their view draws no subject row.
        final chips = quick != null || subjects.isEmpty
            ? null
            : SingleChildScrollView(
                key: const ValueKey('games.v4.subjects'),
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final (i, s) in subjects.indexed) ...[
                    if (i > 0) const SizedBox(width: AppSpace.xs),
                    _SubjectChip(subject: s, selected: s.id == subjectId, onTap: () => onSubject?.call(s.id)),
                  ],
                ]),
              );
        final gap = wide ? StuHome.gapWide : StuHome.gapPhone;
        final Widget levelsBody;
        if (quick != null) {
          levelsBody = quick;
        } else if (subjects.isEmpty) {
          final mix = onPlaySomething, go = mix ?? onQuick;
          levelsBody = AppEmpty(
            key: const ValueKey('games.v4.empty'),
            icon: Icons.extension_rounded,
            title: 'hub_mix_empty_title'.tr,
            message: go == null ? null : (mix != null ? 'hub_mix_empty_sub' : 'hub_mix_empty_quick_sub').tr,
            actionLabel: go == null ? null : (mix != null ? 'hub_mix_empty_go' : 'hub_mix_empty_quick').tr,
            onAction: go,
            hot: true,
          );
        } else if (wide) {
          // `.k-side2`: the map on the start side, the week's board in the 340 column at the end
          levelsBody = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: map),
            if (board != null) ...[SizedBox(width: gap), SizedBox(width: StuHome.sideColumn, child: board)],
          ]);
        } else {
          levelsBody = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            map,
            if (board != null) ...[SizedBox(height: gap), board],
          ]);
        }
        // `.gm-ctl`: the Levels / Quick games pill on the start side, the subjects at the end (a phone stacks them)
        final cardHead = wide
            ? Row(children: [
                if (viewSwitch != null) SizedBox(width: _kSwitchW, child: viewSwitch!),
                const SizedBox(width: AppSpace.sm),
                Expanded(child: Align(alignment: AlignmentDirectional.centerEnd, child: chips ?? const SizedBox.shrink())),
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                ?viewSwitch,
                if (chips != null) ...[if (viewSwitch != null) const SizedBox(height: AppSpace.sm), chips],
              ]);
        final shortcuts = [
          if (onProgress != null)
            (key: 'games.v4.progress', glyph: 'chart', accent: AppAccent.sky, label: t('تقدّمي وشاراتي', 'My progress and badges'), sub: 'gm_progress_sub'.tr, onTap: onProgress!),
          if (coins != null && onWardrobe != null)
            (key: 'games.v4.wardrobe', glyph: 'shirt', accent: AppAccent.pink, label: t('خزانتي', 'Wardrobe'), sub: 'stu_games_dress'.tr, onTap: onWardrobe!),
          if (onChallenges != null)
            (key: 'games.v4.challenges', glyph: 'bolt', accent: AppAccent.sun, label: t('التحدّيات', 'Challenges'), sub: 'gm_challenges_sub'.tr, onTap: onChallenges!),
        ];
        final pairGap = wide ? StuHome.liveGapWide : AppSpace.xs + AppSpace.hair;
        return SdHeroList(hero: hero, width: AppWidth.wide, children: [
          ?lead,
          // `.gm-top`: "continue" and the review side by side on a wide window; a phone stacks them
          if (wide && contCard != null && reviewCard != null) ...[
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: contCard),
                SizedBox(width: pairGap),
                Expanded(child: reviewCard),
              ]),
            ),
            SizedBox(height: gap),
          ] else ...[
            if (contCard != null) ...[contCard, SizedBox(height: reviewCard != null ? pairGap : gap)],
            if (reviewCard != null) ...[reviewCard, SizedBox(height: gap)],
          ],
          if (hubs != null) ...[hubs!, SizedBox(height: gap)],
          if (strip != null) ...[strip, SizedBox(height: gap)],
          if (shortcuts.isNotEmpty) ...[
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (i, s) in shortcuts.indexed) ...[
                if (i > 0) SizedBox(width: wide ? StuHome.liveGapWide : AppSpace.xs),
                Expanded(
                  child: AppPop(
                    delay: Duration(milliseconds: 80 * i),
                    child: _ShortcutTile(key: ValueKey(s.key), glyph: s.glyph, accent: s.accent, label: s.label, sub: wide ? s.sub : null, onTap: s.onTap, row: wide),
                  ),
                ),
              ],
            ]),
            SizedBox(height: gap),
          ],
          AppCard(
            padding: EdgeInsets.all(wide ? AppSpace.ml : AppSpace.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              cardHead,
              SizedBox(height: wide ? AppSpace.ml : AppSpace.md),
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

/// The owl's speech bubble (Stu2Games `.gm-bub`): how many stars open the next locked level of the subject on screen,
/// from its unlock rule; null when nothing is locked or the rule is already met.
String? _unlockHint(List<V4Level>? levels) {
  if (levels == null || levels.isEmpty) return null;
  final nodes = levelNodes(levels);
  for (var i = 0; i < nodes.length; i++) {
    final n = nodes[i];
    if (!n.locked) continue;
    if (i == 0) return null;
    final need = n.unlockMinStars - nodes[i - 1].stars;
    if (need <= 0) return null;
    final no = appNumber(n.no);
    return countText(need,
        ar1: 'بقيت لك نجمة واحدة لتفتح المستوى $no!',
        ar2: 'بقيت لك نجمتان لتفتح المستوى $no!',
        arFew: 'بقيت لك {n} نجوم لتفتح المستوى $no!',
        arMany: 'بقيت لك {n} نجمة لتفتح المستوى $no!',
        en1: 'One more star opens level ${n.no}!',
        en: '{n} more stars open level ${n.no}!');
  }
  return null;
}

/// `.gm-bub`: a card-coloured bubble, radius 18, its tail on the owl's side (the start).
class _Bubble extends StatelessWidget {
  const _Bubble({required this.text});

  final String text;

  static const double _maxW = 240, _radius = 18, _tail = 8;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _maxW),
      child: CustomPaint(
        painter: _BubbleTailPainter(c.cardBg, Directionality.of(context)),
        child: Container(
          key: const ValueKey('games.v4.bubble'),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md - AppSpace.hair, vertical: AppSpace.sm - AppSpace.hair),
          decoration: BoxDecoration(
            color: c.cardBg,
            borderRadius: BorderRadius.circular(_radius),
            boxShadow: AppElevation.of(context, 2),
          ),
          child: Text(text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700, height: 1.6)),
        ),
      ),
    );
  }
}

class _BubbleTailPainter extends CustomPainter {
  _BubbleTailPainter(this.fill, this.dir);

  final Color fill;
  final TextDirection dir;

  @override
  void paint(Canvas canvas, Size size) {
    const t = _Bubble._tail;
    final y = size.height - AppSpace.sm - AppSpace.hair - t;
    final rtl = dir == TextDirection.rtl;
    final x = rtl ? size.width : 0.0;
    final out = rtl ? x + t : x - t;
    canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..lineTo(out, y + t)
          ..lineTo(x, y + 2 * t)
          ..close(),
        Paint()..color = fill);
  }

  @override
  bool shouldRepaint(_BubbleTailPainter o) => o.fill != fill || o.dir != dir;
}

/// `.gm-pill`: 38 high (34 on a phone), radius half of it, a 17 px glyph and the 14 px bold number in the tone's ink.
class _HeroPill extends StatelessWidget {
  const _HeroPill({super.key, required this.glyph, required this.tone, required this.child, required this.label, this.fill = false});

  final String glyph;
  final bool fill;
  final KitTone tone;
  final Widget child;
  final String label;

  static const double _h = 38, _hPhone = 34, _icon = 17;

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).width < Breakpoints.mobile ? _hPhone : _h;
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Container(
        constraints: BoxConstraints(minHeight: h),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm + AppSpace.hair),
        decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          KitLineIcon(glyph, color: tone.ink, size: _icon, stroke: 2, fill: fill),
          const SizedBox(width: AppSpace.xs - AppSpace.hair),
          DefaultTextStyle.merge(style: AppType.label(context).copyWith(color: tone.ink, fontWeight: FontWeight.w700), child: child),
        ]),
      ),
    );
  }
}

/// The hero's pills (Stu2Games `.gm-cnts`): the coins, the stars, then the round glass buttons (your name in games,
/// the settings, and the help on a wide window).
class _HeroChips extends StatelessWidget {
  const _HeroChips({this.coins, this.stars = 0, this.streak = 0, this.onSettings, this.onNickname, this.help});

  final int? coins;

  /// Every star earned across the subjects (the hero's second pill, Stu2Games).
  final int stars;

  /// Days played in a row (`streak_days`; 0 = no pill).
  final int streak;
  final VoidCallback? onSettings, onNickname;
  final Widget? help;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    final sun = kit.accent(AppAccent.sun);
    final style = AppType.label(context).copyWith(color: sun.ink, fontWeight: FontWeight.w700);
    return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
      if (coins != null)
        _HeroPill(
          key: const ValueKey('games.v4.coins'),
          glyph: 'coin',
          tone: sun,
          label: countText(coins!, ar1: 'عملة واحدة', ar2: 'عملتان', arFew: '{n} عملات', arMany: '{n} عملة', en1: '1 coin', en: '{n} coins'),
          child: AppOdometer(appNumber(coins!), memoryKey: 'games.coins', style: style),
        ),
      if (stars > 0)
        _HeroPill(
          key: const ValueKey('games.v4.stars'),
          glyph: 'star',
          fill: true,
          tone: kit.warmTone,
          label: countText(stars, ar1: 'نجمة واحدة', ar2: 'نجمتان', arFew: '{n} نجوم', arMany: '{n} نجمة', en1: '1 star', en: '{n} stars'),
          child: Text(appNumber(stars)),
        ),
      if (streak > 0)
        _HeroPill(
          key: const ValueKey('games.v4.streak'),
          glyph: 'flame',
          fill: true,
          tone: kit.error,
          label: t('تلعب منذ ${_days(streak)} متتالية', '${_days(streak)} in a row'),
          child: Text(_days(streak)),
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
        icon: Icons.light_mode_outlined,
        tooltip: t('إعدادات الألعاب', 'Games settings'),
        onHero: true,
        onPressed: onSettings,
      ),
      ?help,
    ]);
  }
}

String _days(int n) => countText(n, ar1: 'يوم واحد', ar2: 'يومان', arFew: '{n} أيام', arMany: '{n} يومًا', en1: '1 day', en: '{n} days');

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
      label: t('مراجعة، ${appNumber(due)} ينتظر', 'Review, $due due'),
      excludeSemantics: true,
      child: _WashCard(
        key: const ValueKey('games.v4.review'),
        wash: sun.tint,
        onTap: onTap,
        child: Row(children: [
          AppIconBox(glyph: 'repeat', tone: sun, solid: true),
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
                  style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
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
  const _ShortcutTile({super.key, required this.glyph, required this.accent, required this.label, required this.onTap, this.sub, this.row = false});

  final String glyph;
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
        // `.gm-link`: 14 all round on a wide window; a phone's column tile is 12 high and 6 at the sides
        padding: row
            ? const EdgeInsets.all(AppSpace.sm + AppSpace.hair)
            : const EdgeInsets.symmetric(horizontal: AppSpace.xs - AppSpace.hair, vertical: AppSpace.sm),
        child: row
            ? Row(children: [
                GmGlyphBox(glyph: glyph, tone: tone),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
                    if (sub != null) Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                  ]),
                ),
              ])
            : Column(mainAxisSize: MainAxisSize.min, children: [
                GmGlyphBox(glyph: glyph, tone: tone),
                const SizedBox(height: AppSpace.xs),
                Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppType.label(context).copyWith(color: context.colors.textDark, fontWeight: FontWeight.w700, fontSize: 13)),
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
              colors: [grape.color, grape.ink, Color.lerp(grape.ink, c.kit.accent(AppAccent.sky).color, .55)!],
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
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
                  // `.gm-contic`: the 42 px card-coloured disc with the play glyph
                  Container(
                    width: AppDashSize.glyph,
                    height: AppDashSize.glyph,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: c.cardBg),
                    alignment: Alignment.center,
                    child: KitLineIcon('playtri', color: grape.color, size: AppIconSize.md, fill: true),
                  ),
                  const SizedBox(width: AppSpace.sm + AppSpace.hair),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text('stu_games_pick_up'.tr, style: AppType.meta(context).copyWith(color: c.onHero.withValues(alpha: .8))),
                      Text(t('المستوى ${appNumber(level.levelNo)}: ${g.title}', 'Level ${level.levelNo}: ${g.title}'),
                          maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
                      if (subject != null)
                        Text(subjectName(subject!),
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHero.withValues(alpha: .8))),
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

/// A card washing from [wash] at its start into the card colour (Stu2Games' review card).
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
            stops: const [0, .6],
            colors: [wash, c.cardBg],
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

/// "أبطال اليوم": the champions strip of Stu2Games (`.gm-champ`), a filled band in the games colours with the trophy,
/// my place and the time left, the top three as overlapping avatars with a gold ring at its end (wide only; no
/// request of its own: GET /games' block).
class _ChampionsBanner extends StatelessWidget {
  const _ChampionsBanner({required this.data, this.onOpen});

  final ChampionsStripData data;
  final VoidCallback? onOpen;

  /// `.k-av.sm` with the 3 px gold ring, overlapping by 10.
  static const double _av = 34, _avOverlap = 10, _avRing = 3;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final grape = kit.accent(AppAccent.grape), pink = kit.accent(AppAccent.pink), sun = kit.accent(AppAccent.sun);
    final me = data.me;
    final end = data.periodEnd;
    final weekly = data.period == 'weekly';
    final title = weekly ? t('أبطال الأسبوع', 'This week\'s champions') : t('أبطال اليوم', 'Today\'s champions');
    final line = [
      if (me?.rank != null) t('ترتيبك ${appNumber(me!.rank!)}', 'You are number ${me.rank}'),
      if (end != null) championsCountdownText(end.difference(DateTime.now().toUtc())),
    ].join(t('، ', ', '));
    final sub = data.top.isEmpty ? t('العب ٣ ألعاب مختلفة لتدخل اللوحة', 'Play 3 different games to enter') : line;
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.mobile;
    final radius = BorderRadius.circular(StuHome.liveRadius);
    final tones = [kit.accent(AppAccent.sky), sun, pink];
    final icons = [Icons.bolt_rounded, Icons.star_outline_rounded, Icons.edit_outlined];
    final top = data.top.take(3).length;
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
                // `.gm-champ`: 14 18 (12 14 on a phone), 14 between (10)
                padding: phone
                    ? const EdgeInsets.symmetric(horizontal: AppSpace.sm + AppSpace.hair, vertical: AppSpace.sm)
                    : const EdgeInsets.symmetric(horizontal: AppSpace.md + AppSpace.hair, vertical: AppSpace.sm + AppSpace.hair),
                child: Row(children: [
                  // `.gm-champic`: the 42 px glass square, the trophy in gold
                  Container(
                    width: AppDashSize.glyph,
                    height: AppDashSize.glyph,
                    decoration: BoxDecoration(color: c.heroGlass, borderRadius: BorderRadius.circular(AppRadius.glyph)),
                    alignment: Alignment.center,
                    child: KitLineIcon('trophy', color: sun.color, size: AppIconSize.md),
                  ),
                  SizedBox(width: phone ? AppSpace.sm - AppSpace.hair : AppSpace.sm + AppSpace.hair),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.tileTitle(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
                      if (sub.isNotEmpty)
                        Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHero.withValues(alpha: .85))),
                    ]),
                  ),
                  if (top > 0 && !phone) ...[
                    const SizedBox(width: AppSpace.sm + AppSpace.hair),
                    SizedBox(
                      width: _av + (top - 1) * (_av - _avOverlap),
                      height: _av,
                      child: Stack(children: [
                        for (var i = top - 1; i >= 0; i--)
                          PositionedDirectional(
                            start: i * (_av - _avOverlap),
                            child: Container(
                              width: _av,
                              height: _av,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: tones[i].color,
                                border: Border.all(color: sun.color, width: _avRing),
                              ),
                              child: Icon(icons[i], color: c.onHero, size: AppIconSize.sm),
                            ),
                          ),
                      ]),
                    ),
                  ],
                  const SizedBox(width: AppSpace.sm + AppSpace.hair),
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

/// "متصدرين اليوم / الأسبوع": the side card of the levels (wide) or under the map (phone), `.k-card.flat`: the
/// board's top rows by nickname with their points (`.gm-lr`, mine washed in the games tint), "الكل" opens the Hall
/// of Champions.
class _TopBoard extends StatelessWidget {
  const _TopBoard({required this.data, this.onAll});

  final ChampionsStripData data;
  final VoidCallback? onAll;

  /// `.gm-rk` 30 wide; `.k-av.sm` 34.
  static const double _rank = 30, _av = 34;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final grape = kit.accent(AppAccent.grape);
    final weekly = data.period == 'weekly';
    final tones = [kit.accent(AppAccent.sun), kit.accent(AppAccent.sky), kit.accent(AppAccent.pink), grape, kit.accent(AppAccent.mint)];
    final icons = [Icons.star_outline_rounded, Icons.bolt_rounded, Icons.favorite_border_rounded, Icons.auto_awesome_outlined, Icons.eco_outlined];
    final rows = [...data.top];
    final me = data.me;
    if (me != null && !rows.any((r) => r.isMe)) rows.add(me);
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.mobile;
    final link = AppAreaScope.of(context).ink;
    return Container(
      key: const ValueKey('games.v4.board'),
      padding: EdgeInsets.all(phone ? AppSpace.md : AppSpace.ml),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.cardFor(MediaQuery.sizeOf(context).width)),
        border: Border.all(color: c.divider, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
            child: Text(weekly ? t('متصدرو الأسبوع', 'Top of the week') : t('متصدرو اليوم', 'Top of the day'),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
          ),
          if (onAll != null)
            Semantics(
              button: true,
              child: InkWell(
                key: const ValueKey('games.v4.board.all'),
                borderRadius: BorderRadius.circular(AppRadius.pill),
                onTap: onAll,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: AppTouch.min, minWidth: AppTouch.min),
                  child: Center(
                    widthFactor: 1,
                    child: Text(t('الكل', 'All'), style: AppType.label(context).copyWith(color: link, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ),
        ]),
        if (data.scope.name.isNotEmpty)
          Text(data.scope.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        const SizedBox(height: AppSpace.xs),
        for (final (i, r) in rows.indexed)
          Container(
            margin: const EdgeInsets.only(top: AppSpace.xxs),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm - AppSpace.hair),
            decoration: r.isMe
                ? BoxDecoration(
                    color: grape.tint,
                    borderRadius: BorderRadius.circular(AppRadius.nav),
                    border: Border.all(color: grape.color.withValues(alpha: .3), width: AppBorder.strong),
                  )
                : null,
            child: Row(children: [
              SizedBox(
                width: _rank,
                child: Text(r.rank == null ? '-' : appNumber(r.rank!),
                    textAlign: TextAlign.center, style: AppType.label(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: AppSpace.sm),
              Container(
                width: _av,
                height: _av,
                decoration: BoxDecoration(shape: BoxShape.circle, color: tones[i % tones.length].color),
                child: Icon(icons[i % icons.length], color: c.onHero, size: AppIconSize.sm),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text(r.isMe ? t('أنت', 'You') : (r.name.isEmpty ? t('لاعب', 'Player') : r.name),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
              ),
              Text(appNumber(r.points), style: AppType.meta(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w700)),
            ]),
          ),
      ]),
    );
  }
}

/// A subject as a `.k-chip` of the Stu2Games row (the chosen one filled).
class _SubjectChip extends StatelessWidget {
  const _SubjectChip({required this.subject, required this.selected, this.onTap});
  final V4Subject subject;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: '${subjectName(subject)}, ${appDigits('${subject.done}/${subject.levels}')}',
        excludeSemantics: true,
        child: AppChip(
          key: ValueKey('games.v4.subject.${subject.id}'),
          label: subjectName(subject),
          selected: selected,
          onTap: onTap,
        ),
      );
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
    // `.gm-map`: radius 24, no edge, grape -> pink -> sun washes top to bottom (the subject's colour stays the trail's)
    final kit = c.kit;
    final radius = BorderRadius.circular(AppRadius.cardFor(MediaQuery.sizeOf(context).width));
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [kit.accent(AppAccent.grape).tint, kit.accent(AppAccent.pink).tint, kit.accent(AppAccent.sun).tint],
        ),
      ),
      // the map runs edge to edge (its landscape fills the card); the title and the credit keep the side padding
      child: ClipRRect(
        borderRadius: radius,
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
                  child: Text(t('${appNumber(s.done)} من ${countText(s.levels, ar1: 'مستوى واحد', ar2: 'مستويين', arFew: '{n} مستويات', arMany: '{n} مستوى', en1: '1 level', en: '{n} levels')} · ${countText(s.stars, ar1: 'نجمة واحدة', ar2: 'نجمتان', arFew: '{n} نجوم', arMany: '{n} نجمة', en1: '1 star', en: '{n} stars')}', '${s.done} of ${s.levels} levels · ${s.stars} stars'),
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
