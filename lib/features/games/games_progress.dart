// lib/features/games/games_progress.dart — stars, badges and games played (D-1346), for the student and for a parent.
//
//   GamesProgressPage      the student's page: GET /api/v1/me/games/progress (reloads after a saved play)
//   ParentChildGamesPage   a parent's view of one linked child: GET /api/v1/parent/children/{id}/games (the light
//                          summary, CONTRACT §8: time and games finished for 7 / 30 days; no game list, no badges)
//   GamesProgressView      the student's body with plain values (test/ui/games_layout_test.dart): totals, every badge
//                          (earned in gold, the rest locked with what earns them), and each game's best score and stars
//   ParentGamesSummaryView the parent's body with plain values (test/ui/games_layout_test.dart)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/games/learner/games_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/games/engines/game_engine.dart';
import 'package:flutter_education_app/features/games/game_play_page.dart';
import 'package:flutter_education_app/features/games/games_api.dart';
import 'package:flutter_education_app/features/games/content/games_v4_api.dart';
import 'package:flutter_education_app/features/games/games_models.dart';
import 'package:flutter_education_app/features/learn_kit/learn_kit.dart';
import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/features/parent/parent_consent.dart' show ParentConsentRequired, isConsentRequired;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

/// What earns [b] ("Play 10 rounds"), from its rule `{type: plays | stars | perfect | games, count}`.
String gameBadgeRuleText(GameBadge b) {
  final n = (b.rule['count'] is num) ? (b.rule['count'] as num).toInt() : 1;
  return switch ('${b.rule['type']}') {
    'plays' => countText(n,
        ar1: 'العب جولة واحدة', ar2: 'العب جولتين', arFew: 'العب $n جولات', arMany: 'العب $n جولة', en1: 'Play 1 round', en: 'Play $n rounds'),
    'stars' => countText(n,
        ar1: 'اجمع نجمة واحدة', ar2: 'اجمع نجمتين', arFew: 'اجمع $n نجوم', arMany: 'اجمع $n نجمة', en1: 'Collect 1 star', en: 'Collect $n stars'),
    'perfect' => countText(n,
        ar1: 'جولة كاملة العلامة', ar2: 'جولتان كاملتا العلامة', arFew: '$n جولات كاملة العلامة', arMany: '$n جولة كاملة العلامة',
        en1: '1 perfect round', en: '$n perfect rounds'),
    'games' => countText(n,
        ar1: 'العب لعبة واحدة', ar2: 'العب لعبتين مختلفتين', arFew: 'العب $n ألعاب مختلفة', arMany: 'العب $n لعبة مختلفة',
        en1: 'Play 1 game', en: 'Play $n different games'),
    _ => '',
  };
}

class GamesProgressPage extends StatefulWidget {
  const GamesProgressPage({super.key, this.api});

  final GamesApi? api;

  @override
  State<GamesProgressPage> createState() => _GamesProgressPageState();
}

class _GamesProgressPageState extends State<GamesProgressPage> {
  late final GamesApi _api = widget.api ?? GamesApi();
  GamesReport? _report;
  String? _error;
  bool _loading = true;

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
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await _api.myProgress();
      if (!mounted) return;
      setState(() {
        _report = r;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = gamesErrorText(e);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => SdArea(area: AppArea.games, child: BasePage(
        width: AppWidth.wide,
        appBar: ScreenAppBar(title: t('تقدّمي في الألعاب', 'My games progress')),
        child: SafeArea(
          top: false,
          child: GamesProgressView(report: _report, loading: _loading, error: _error, onRetry: _load, onRefresh: _load),
        ),
      ));
}

/// A parent's view of one linked child's games: the light summary only (CONTRACT §8). A 403 (the kill switch or the
/// `parent_summary` setting off) hides the section; a minor without consent gets the consent state.
class ParentChildGamesPage extends StatefulWidget {
  const ParentChildGamesPage({super.key, required this.studentId, required this.studentName, this.api});

  final int studentId;
  final String studentName;
  final GamesV4Api? api;

  @override
  State<ParentChildGamesPage> createState() => _ParentChildGamesPageState();
}

class _ParentChildGamesPageState extends State<ParentChildGamesPage> {
  late final GamesV4Api _api = widget.api ?? GamesV4Api();
  V4ParentGames? _summary;
  String? _error;
  bool _loading = true;

  /// 403 without `consent_required`: the summary is switched off, so the section is not drawn at all.
  bool _hidden = false;

  /// 403 `consent_required`: a minor whose parent has not consented yet (D-1371).
  bool _consent = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _consent = false;
      _hidden = false;
    });
    try {
      final r = await _api.parentGames(widget.studentId);
      if (!mounted) return;
      setState(() {
        _summary = r;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _consent = isConsentRequired(e);
        _hidden = !_consent && e is ApiException && e.statusCode == 403;
        _error = _hidden ? null : gamesErrorText(e);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => SdArea(area: AppArea.games, child: BasePage(
        width: AppWidth.content,
        // the short tab name as the title, the child under it: "ألعاب <a long name>" wrapped and was clipped at 360
        appBar: ScreenAppBar(
          title: gamesLabel(),
          subtitle: widget.studentName.isEmpty ? null : widget.studentName,
        ),
        child: SafeArea(
          child: _consent
              ? ParentConsentRequired(studentId: widget.studentId, childName: widget.studentName, onGranted: _load)
              : _hidden
                  ? const SizedBox.shrink()
                  : ParentGamesSummaryView(summary: _summary, loading: _loading, error: _error, onRetry: _load, onRefresh: _load),
        ),
      ));
}

/// The parent's light summary with plain values: time played and games finished, for the last 7 or 30 days.
class ParentGamesSummaryView extends StatefulWidget {
  const ParentGamesSummaryView({super.key, this.summary, this.loading = false, this.error, this.onRetry, this.onRefresh});

  final V4ParentGames? summary;
  final bool loading;
  final String? error;
  final VoidCallback? onRetry;
  final Future<void> Function()? onRefresh;

  @override
  State<ParentGamesSummaryView> createState() => _ParentGamesSummaryViewState();
}

class _ParentGamesSummaryViewState extends State<ParentGamesSummaryView> {
  /// 0 = the last 7 days, 1 = the last 30 days.
  int _range = 0;

  @override
  Widget build(BuildContext context) {
    final s = widget.summary;
    final Widget body;
    if (widget.loading && s == null) {
      body = const AppListSkeleton(items: 2, padding: EdgeInsets.zero);
    } else if (widget.error != null && s == null) {
      body = AppErrorState(message: widget.error, onRetry: widget.onRetry);
    } else if (s == null) {
      body = AppEmpty(
        key: const ValueKey('games.summary.empty'),
        icon: Icons.emoji_events_rounded,
        title: t('لم يلعب أي لعبة بعد', 'No games played yet'),
        message: t('تظهر هنا مدة اللعب والألعاب المنجزة.', 'Time played and games finished show here.'),
      );
    } else {
      final long = _range == 1;
      final minutes = long ? s.minutes30d : s.minutes7d;
      final finished = long ? s.finished30d : s.finished7d;
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppTabs(
          key: const ValueKey('games.summary.range'),
          items: [AppTabItem(t('آخر ${appNumber(7)} أيام', 'Last 7 days')), AppTabItem(t('آخر ${appNumber(30)} يومًا', 'Last 30 days'))],
          index: _range,
          onChanged: (i) => setState(() => _range = i),
          expand: true,
        ),
        const SizedBox(height: AppSpace.sm),
        AppGrid(
          minTile: 150,
          padding: EdgeInsets.zero,
          children: [
            AppStatTile(
              key: const ValueKey('games.summary.time'),
              icon: Icons.timer_rounded,
              label: t('وقت اللعب', 'Time played'),
              value: gamesMinutesText(minutes),
            ),
            AppStatTile(
              key: const ValueKey('games.summary.finished'),
              icon: Icons.extension_rounded,
              label: t('ألعاب منجزة', 'Games finished'),
              value: finished,
            ),
          ],
        ),
      ]);
    }
    final list = ListView(
      padding: const EdgeInsets.all(AppSpace.md),
      children: [body, const SizedBox(height: AppSpace.lg)],
    );
    return widget.onRefresh == null ? list : AppRefresh(onRefresh: widget.onRefresh!, child: list);
  }
}

/// A play time in words: "50 min" · "2 h" · "1 h 20 min" (Arabic plural forms through countText).
String gamesMinutesText(int minutes) {
  final h = minutes ~/ 60, m = minutes % 60;
  if (h == 0) {
    return countText(m, ar1: 'دقيقة', ar2: 'دقيقتان', arFew: '{n} دقائق', arMany: '{n} دقيقة', en1: '1 min', en: '$m min');
  }
  if (m == 0) {
    return countText(h, ar1: 'ساعة', ar2: 'ساعتان', arFew: '{n} ساعات', arMany: '{n} ساعة', en1: '1 h', en: '$h h');
  }
  return t('${appNumber(h)} س ${appNumber(m)} د', '$h h $m min');
}

/// The progress body with plain values (Stu2Games "تقدّمي وشاراتي"): the hero with the four totals (glass tiles on a
/// wide window, tags on a phone), my best results with their stars, then every badge as a medal (earned in gold, the
/// rest locked with what earns them).
class GamesProgressView extends StatelessWidget {
  const GamesProgressView({
    super.key,
    this.report,
    this.loading = false,
    this.error,
    this.onRetry,
    this.onRefresh,
  });

  final GamesReport? report;
  final bool loading;
  final String? error;
  final VoidCallback? onRetry;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final r = report;
    final phone = gmPhone(context);
    final kit = context.colors.kit;
    final stats = r == null || r.empty
        ? const <(int, String)>[]
        : [
            (r.plays, t('جولات', 'Rounds')),
            (r.stars, t('نجوم', 'Stars')),
            (r.gamesPlayed, t('ألعاب', 'Games')),
            (r.perfect, t('علامة كاملة', 'Perfect')),
          ];
    final hero = AppHero(
      title: t('تقدّمي وشاراتي', 'My progress and badges'),
      subtitle: t('كم لعبت، وأفضل نتائجك، وشاراتك.', 'How much you played, your best results and your badges.'),
      wipe: false,
      stats: [for (final s in stats) AppHeroStat(value: appNumber(s.$1), label: s.$2)],
      // Stu2Games phone: the totals as a row of tags under the title
      belowTitle: !phone || stats.isEmpty
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                for (final s in stats) GmTag(text: '${appNumber(s.$1)} ${s.$2}', tone: kit.accent(AppAccent.grape)),
              ]),
            ),
    );
    final gap = phone ? StuHome.gapPhone : StuHome.gapWide;
    final List<Widget> body;
    if (loading && r == null) {
      body = [const AppListSkeleton(items: 4, padding: EdgeInsets.zero)];
    } else if (error != null && r == null) {
      body = [AppErrorState(message: error, onRetry: onRetry)];
    } else if (r == null || r.empty) {
      body = [
        GmCard(
          child: AppEmpty(
            key: const ValueKey('games.progress.empty'),
            icon: Icons.emoji_events_rounded,
            title: t('لم تلعب أي لعبة بعد', 'You have not played a game yet'),
            message: t('العب لعبة من تبويب الألعاب لتجمع النجوم والشارات.', 'Play a game from the Games tab to collect stars and badges.'),
          ),
        ),
        if (r != null && r.badges.isNotEmpty) ...[SizedBox(height: gap), _Badges(badges: r.badges)],
      ];
    } else {
      final chart = r.minutes.any((d) => d.$2 > 0);
      final wide = MediaQuery.sizeOf(context).width >= 900;
      body = [
        if (chart && r.games.isNotEmpty && wide)
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: _Minutes(days: r.minutes)),
              SizedBox(width: gap),
              Expanded(child: _BestResults(games: r.games)),
            ]),
          )
        else ...[
          if (chart) _Minutes(days: r.minutes),
          if (chart && r.games.isNotEmpty) SizedBox(height: gap),
          if (r.games.isNotEmpty) _BestResults(games: r.games),
        ],
        if (r.badges.isNotEmpty) ...[if (chart || r.games.isNotEmpty) SizedBox(height: gap), _Badges(badges: r.badges)],
      ];
    }
    final list = SdHeroList(hero: hero, width: AppWidth.wide, children: body);
    return onRefresh == null ? list : AppRefresh(onRefresh: onRefresh!, child: list);
  }
}

/// "أفضل نتائجي": one row per game (`.gm-best`): a 38 tinted box with the game's glyph, the title, the best result
/// and the rounds, the stars at the end.
class _BestResults extends StatelessWidget {
  const _BestResults({required this.games});

  final List<GameProgressRow> games;

  @override
  Widget build(BuildContext context) {
    final tones = gmAvatarTones(context);
    return GmCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        GmCardHead(title: t('أفضل نتائجي', 'My best results'), trailing: Text(t('لكل لعبة', 'Per game'), style: AppType.meta(context))),
        for (final (i, g) in games.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpace.lg),
          _GameRow(row: g, tone: tones[i % tones.length]),
        ],
      ]),
    );
  }
}

/// "دقائق اللعب" (`.gm-chart`): a bar a day, the most played day in pink, the minutes over it.
class _Minutes extends StatelessWidget {
  const _Minutes({required this.days});

  final List<(DateTime, int)> days;

  static const double _bars = 120;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final last = days.length > 7 ? days.sublist(days.length - 7) : days;
    final top = last.fold<int>(1, (a, d) => d.$2 > a ? d.$2 : a);
    final small = AppType.meta(context).copyWith(fontSize: 11.5);
    return GmCard(
      key: const ValueKey('games.progress.minutes'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        GmCardHead(title: t('دقائق اللعب', 'Minutes played'), trailing: Text(t('آخر ${appNumber(7)} أيام', 'Last 7 days'), style: AppType.meta(context))),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (i, d) in last.indexed) ...[
            if (i > 0) const SizedBox(width: AppSpace.xs),
            Expanded(
              child: Semantics(
                label: '${AppTime.wall(d.$1, pattern: 'EEEE')}, ${gamesMinutesText(d.$2)}',
                excludeSemantics: true,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  FittedBox(fit: BoxFit.scaleDown, child: Text(t('${appNumber(d.$2)} د', '${d.$2} m'), style: small)),
                  const SizedBox(height: AppSpace.xxs),
                  Container(
                    height: (_bars * d.$2 / top).clamp(AppSpace.xxs, _bars),
                    decoration: BoxDecoration(
                      gradient: gmGradient(context, c.kit.accent(d.$2 == top ? AppAccent.pink : AppAccent.grape)),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.control), bottom: Radius.circular(AppSpace.xxs)),
                    ),
                  ),
                  const SizedBox(height: AppSpace.xs),
                  FittedBox(fit: BoxFit.scaleDown, child: Text(AppTime.wall(d.$1, pattern: 'EEEE'), style: small.copyWith(fontWeight: FontWeight.w700))),
                ]),
              ),
            ),
          ],
        ]),
      ]),
    );
  }
}

class _Badges extends StatelessWidget {
  const _Badges({required this.badges});

  final List<GameBadge> badges;

  /// `.gm-bgrid`: auto-fill columns, 10 apart (three on a phone).
  static const double _tile = 100, _gap = AppSpace.xs + AppSpace.hair;

  @override
  Widget build(BuildContext context) {
    final earned = badges.where((b) => b.earned).length;
    final y = context.colors.kit.accent(AppAccent.sun);
    return GmCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        GmCardHead(
          title: t('الشارات', 'Badges'),
          trailing: GmTag(text: t('${appNumber(earned)} من ${appNumber(badges.length)}', '$earned of ${badges.length}'), tone: y),
        ),
        LayoutBuilder(builder: (context, box) {
          final cols = ((box.maxWidth + _gap) / (_tile + _gap)).floor().clamp(1, 12);
          final w = (box.maxWidth - _gap * (cols - 1)) / cols;
          return Wrap(spacing: _gap, runSpacing: _gap, children: [
            for (final (i, b) in badges.indexed)
              SizedBox(width: w, child: _BadgeTile(key: ValueKey('games.badge.${b.key}'), badge: b, tone: gmAvatarTones(context)[(i + 4) % 5])),
          ]);
        }),
      ]),
    );
  }
}

/// `.gm-bdg`: the medal, the name, and the date earned or what earns it.
class _BadgeTile extends StatelessWidget {
  const _BadgeTile({super.key, required this.badge, required this.tone});

  final KitTone tone;

  final GameBadge badge;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final b = badge;
    final caption = b.earned ? AppTime.date(b.earnedAt!) : gameBadgeRuleText(b);
    return Semantics(
      label: '${b.name}. ${b.earned ? t('حصلت عليها', 'Earned') : t('مقفلة', 'Locked')}. $caption',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs + AppSpace.hair, vertical: AppSpace.sm),
        decoration: BoxDecoration(
          color: c.kit.well,
          borderRadius: BorderRadius.circular(AppRadius.tile),
          border: Border.all(color: c.divider, width: AppBorder.strong),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          GmMedal(icon: b.iconData, earned: b.earned, tone: tone),
          const SizedBox(height: AppSpace.xs),
          Text(b.name,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: AppType.label(context).copyWith(color: b.earned ? c.textDark : c.textMedium, fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpace.hair),
          Text(caption, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        ]),
      ),
    );
  }
}

class _GameRow extends StatelessWidget {
  const _GameRow({required this.row, required this.tone});

  final GameProgressRow row;
  final KitTone tone;

  @override
  Widget build(BuildContext context) {
    final p = row.progress;
    final c = context.colors;
    final rounds = countText(p.plays, ar1: 'مرة واحدة', ar2: 'مرتان', arFew: '{n} مرات', arMany: '{n} مرة', en1: 'once', en: '{n} times');
    return Row(children: [
      Container(
        width: AppDashSize.glyph - AppSpace.xxs,
        height: AppDashSize.glyph - AppSpace.xxs,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.control),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(tone.color, c.cardBg, 0.25)!, tone.color]),
        ),
        child: Icon(gameEngineIcon(row.engine), color: c.onHero, size: AppIconSize.md),
      ),
      const SizedBox(width: AppSpace.sm),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(row.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
          Text(
            t('أفضل نتيجة ${appNumber(p.bestScore)}، $rounds', 'Best ${p.bestScore}, $rounds'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppType.meta(context),
          ),
        ]),
      ),
      const SizedBox(width: AppSpace.xs),
      LearnStars(stars: p.stars, size: AppIconSize.sm),
    ]);
  }
}
