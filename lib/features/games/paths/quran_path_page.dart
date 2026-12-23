// lib/features/games/paths/quran_path_page.dart — the learning paths' map (v5 G7). A DEFERRED library: only
// paths_entry.dart imports it, so the web fetches the path pages the first time a learner opens them.
//
//   LearningPathsPage   the stateful page: `GET /games/paths?kind=quran` (and `kind=nahw` the first time that tab
//                       is opened), opens a stage and reloads when the learner comes back
//   QuranPathView       plain values: the summary, the reviews due (spaced repetition), then the passages by juz
//                       (juz 30 first), each a card with its four stages on a rail and a ring of its stars
//   NahwPathView        plain values: the Nahw lessons with their three stages; a card opens the Nahw lesson page
//
// A stage: memorize → MemorizeStagePage, recite → ReciteStagePage, complete / mastery → the level's own play page
// (`GamePlayPage`, a normal draw and play). A locked stage only says what to finish first.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/games/game_play_page.dart';
import 'package:flutter_education_app/features/games/games_models.dart';
import 'package:flutter_education_app/features/games/paths/memorize_stage.dart';
import 'package:flutter_education_app/features/games/paths/path_kit.dart';
import 'package:flutter_education_app/features/games/paths/paths_api.dart';
import 'package:flutter_education_app/features/games/paths/recite_stage.dart';
import 'package:flutter_education_app/features/nahw/nahw_api.dart' show nahwOff;
import 'package:flutter_education_app/features/nahw/nahw_lesson_page.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

String _n(String key, Object n) => translate(key).replaceAll('{n}', appDigits('$n'));

String passagesText(int n) => countText(n,
    ar1: 'مقطع واحد', ar2: 'مقطعان', arFew: '{n} مقاطع', arMany: '{n} مقطعًا', en1: '1 passage', en: '{n} passages');

class LearningPathsPage extends StatefulWidget {
  const LearningPathsPage({super.key, this.api, this.initialKind = 'quran', this.showNahw});

  final PathsApi? api;

  /// `quran` or `nahw`: the tab to open on.
  final String initialKind;

  /// Null = while the Nahw tab's own kill switch is on.
  final bool? showNahw;

  @override
  State<LearningPathsPage> createState() => _LearningPathsPageState();
}

class _LearningPathsPageState extends State<LearningPathsPage> {
  late final PathsApi _api = widget.api ?? PathsApi();
  late final bool _nahwOn = widget.showNahw ?? !nahwOff();
  late String _kind = widget.initialKind == 'nahw' && _nahwOn ? 'nahw' : 'quran';
  final Map<String, PathList> _data = {};
  final Map<String, String> _error = {};
  bool _off = false;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _load(_kind);
  }

  Future<void> _load(String kind) async {
    final seq = ++_seq;
    if (_error.remove(kind) != null) setState(() {});
    try {
      final got = await _api.list(kind: kind);
      if (!mounted) return;
      setState(() => _data[kind] = got);
    } catch (e) {
      if (!mounted) return;
      if (pathsDisabled(e)) {
        setState(() => _off = true);
      } else if (seq == _seq || _data[kind] == null) {
        setState(() => _error[kind] = pathsErrorText(e));
      }
    }
  }

  void _tab(int i) {
    final kind = i == 1 ? 'nahw' : 'quran';
    if (kind == _kind) return;
    setState(() => _kind = kind);
    if (_data[kind] == null) _load(kind);
  }

  Future<void> _push(String name, Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute<Object?>(settings: RouteSettings(name: name), builder: (_) => page));
    if (mounted) _load(_kind);
  }

  void _openStage(LearnPath p, PathStage s) {
    if (s.locked) {
      showAppNotice(translate('v5_path_locked'));
      return;
    }
    switch (s.key) {
      case 'memorize':
        _push('/games/paths/${p.id}/memorize', MemorizeStagePage(pathId: p.id, stage: s.stage, title: p.title, api: _api));
      case 'recite':
        _push('/games/paths/${p.id}/recite', ReciteStagePage(pathId: p.id, stage: s.stage, title: p.title, api: _api));
      default:
        final id = s.gameId;
        if (id == null) return;
        _push('/games/$id', GamePlayPage(game: GameSummary(id: id, key: '', engine: '', titleAr: p.titleAr, titleEn: p.titleEn)));
    }
  }

  /// A review: the recitation again (the mastery level when a path has no recite stage).
  void _review(LearnPath p) {
    final s = p.stageOf('recite') ?? p.stageOf('mastery') ?? p.nextStage;
    if (s != null) _openStage(p, s);
  }

  void _openLesson(LearnPath p) {
    final id = p.lessonId;
    if (id == null) return;
    _push('/nahw/lessons/$id', NahwLessonPage(lessonId: id, title: p.title));
  }

  @override
  Widget build(BuildContext context) {
    final data = _data[_kind];
    final error = _error[_kind];
    final Widget body;
    if (_off) {
      body = AppEmpty(icon: Icons.menu_book_rounded, title: translate('v5_path_off'));
    } else if (data == null) {
      body = error != null
          ? AppErrorState(message: error, onRetry: () => _load(_kind))
          : const Padding(padding: EdgeInsets.all(AppSpace.md), child: AppListSkeleton(items: 5, padding: EdgeInsets.zero));
    } else {
      body = AppRefresh(
        onRefresh: () => _load(_kind),
        child: _kind == 'nahw'
            ? NahwPathView(key: const ValueKey('v5.path.nahw'), data: data, onOpen: _openLesson)
            : QuranPathView(key: const ValueKey('v5.path.quran'), data: data, onStage: _openStage, onReview: _review),
      );
    }
    return SdArea(
      area: AppArea.games,
      child: BasePage(
        width: AppWidth.wide,
        appBar: ScreenAppBar(onRefresh: () => _load(_kind), title: translate('v5_path_title')),
        child: SdHeroColumn(
         title: translate('v5_path_title'),
         subtitle: translate(_kind == 'nahw' ? 'v5_path_card_nahw_hint' : 'v5_path_card_quran_hint'),
         child: SafeArea(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_nahwOn && !_off)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.xs),
                child: AppTabs(
                  expand: true,
                  index: _kind == 'nahw' ? 1 : 0,
                  onChanged: _tab,
                  items: [
                    AppTabItem(translate('v5_path_tab_quran'), icon: Icons.menu_book_rounded),
                    AppTabItem(translate('v5_path_tab_nahw'), icon: Icons.spellcheck_rounded),
                  ],
                ),
              ),
            Expanded(child: body),
          ]),
         ),
        ),
      ),
    );
  }
}

int _columns(double width) => width >= 1100 ? 3 : (width >= 680 ? 2 : 1);

/// [cards] in rows of [columns], each row's cards the same width.
List<Widget> _rows(List<Widget> cards, int columns) => [
      for (var i = 0; i < cards.length; i += columns)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm),
          child: columns == 1
              ? cards[i]
              : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (var k = 0; k < columns; k++) ...[
                    if (k > 0) const SizedBox(width: AppSpace.sm),
                    Expanded(child: i + k < cards.length ? cards[i + k] : const SizedBox.shrink()),
                  ],
                ]),
        ),
    ];

class QuranPathView extends StatelessWidget {
  const QuranPathView({super.key, required this.data, this.onStage, this.onReview});

  final PathList data;
  final void Function(LearnPath path, PathStage stage)? onStage;
  final ValueChanged<LearnPath>? onReview;

  @override
  Widget build(BuildContext context) {
    if (data.items.isEmpty) {
      return ListView(children: [
        AppEmpty(icon: Icons.menu_book_rounded, title: translate('v5_path_empty'), message: translate('v5_path_empty_hint')),
      ]);
    }
    return LayoutBuilder(builder: (context, box) {
      final columns = _columns(box.maxWidth);
      final due = [for (final p in data.items) if (p.reviewDue) p];
      // juz 30 first: the short surahs a learner starts with
      final juz = [...data.juz]..sort((a, b) => b.juz.compareTo(a.juz));
      final rows = <Widget>[
        _Summary(data: data),
        const SizedBox(height: AppSpace.sm),
        if (due.isNotEmpty) ...[_ReviewDue(paths: due, onReview: onReview), const SizedBox(height: AppSpace.sm)],
        for (final j in juz) ...[
          _JuzHeader(juz: j),
          ..._rows([
            for (final p in data.items)
              if (p.juz == j.juz)
                _PathCard(key: ValueKey('v5.path.card.${p.id}'), path: p, onStage: onStage == null ? null : (s) => onStage!(p, s)),
          ], columns),
        ],
        // a path the server filed under no juz still shows
        ..._rows([
          for (final p in data.items)
            if (p.juz == null || !juz.any((j) => j.juz == p.juz))
              _PathCard(key: ValueKey('v5.path.card.${p.id}'), path: p, onStage: onStage == null ? null : (s) => onStage!(p, s)),
        ], columns),
      ];
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.xl),
        itemCount: rows.length,
        itemBuilder: (_, i) => rows[i],
      );
    });
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.data});
  final PathList data;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final total = data.items.length;
    final done = data.items.where((p) => p.done).length;
    final stars = data.items.fold(0, (a, p) => a + p.stars);
    final max = data.items.fold(0, (a, p) => a + p.starsMax);
    return AppCard(
      child: Row(children: [
        AppProgressRing(
          value: max == 0 ? 0 : stars / max,
          size: AppDashSize.ring,
          tone: appKitTone(context, AppTone.brand),
          semanticLabel: translate('v5_path_progress'),
        ),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(translate('v5_path_summary'), style: AppType.section(context)),
            const SizedBox(height: AppSpace.xxs),
            Text(
              translate('v5_path_done_of').replaceAll('{n}', appDigits('$done')).replaceAll('{m}', passagesText(total)),
              style: AppType.body(context).copyWith(color: c.textMedium),
            ),
            const SizedBox(height: AppSpace.xxs),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.star_rounded, size: AppIconSize.sm, color: appKitTone(context, AppTone.gold).color),
              const SizedBox(width: AppSpace.xxs),
              Flexible(
                child: Text(appDigits('$stars / $max'),
                    textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context)),
              ),
            ]),
          ]),
        ),
      ]),
    );
  }
}

/// Spaced repetition: the finished passages whose review day came.
class _ReviewDue extends StatelessWidget {
  const _ReviewDue({required this.paths, this.onReview});
  final List<LearnPath> paths;
  final ValueChanged<LearnPath>? onReview;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      key: const ValueKey('v5.path.review'),
      highlight: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.event_repeat_rounded, size: AppIconSize.lg, color: appKitTone(context, AppTone.brand).ink),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text(translate('v5_path_review_title'), style: AppType.section(context))),
          AppStatusBadge(label: appDigits('${paths.length}'), tone: AppTone.brand, dense: true),
        ]),
        const SizedBox(height: AppSpace.xxs),
        Text(translate('v5_path_review_hint'), style: AppType.meta(context).copyWith(color: c.textMedium)),
        for (final p in paths) ...[
          const SizedBox(height: AppSpace.xs),
          Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.divider),
          const SizedBox(height: AppSpace.xs),
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
                if (p.reviewDueAt != null)
                  Text(translate('v5_path_review_since').replaceAll('{d}', AppTime.date(p.reviewDueAt!)),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
              ]),
            ),
            const SizedBox(width: AppSpace.xs),
            AppButton.tonal(
              key: ValueKey('v5.path.review.${p.id}'),
              label: translate('v5_path_review_go'),
              size: AppButtonSize.sm,
              onPressed: onReview == null ? null : () => onReview!(p),
            ),
          ]),
        ],
      ]),
    );
  }
}

class _JuzHeader extends StatelessWidget {
  const _JuzHeader({required this.juz});
  final JuzRollup juz;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final brand = appKitTone(context, AppTone.brand);
    final title = _n('v5_path_juz', juz.juz);
    final done = translate('v5_path_juz_done').replaceAll('{n}', appDigits('${juz.done}')).replaceAll('{m}', appDigits('${juz.total}'));
    return Semantics(
      container: true,
      header: true,
      label: '$title, $done, ${translate('v5_path_stars_of').replaceAll('{n}', '${juz.stars}').replaceAll('{m}', '${juz.starsMax}')}',
      excludeSemantics: true,
      child: Padding(
        key: ValueKey('v5.path.juz.${juz.juz}'),
        padding: const EdgeInsets.only(top: AppSpace.md, bottom: AppSpace.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context))),
            const SizedBox(width: AppSpace.xs),
            Icon(Icons.star_rounded, size: AppIconSize.sm, color: appKitTone(context, AppTone.gold).color),
            const SizedBox(width: AppSpace.xxs),
            Text(appDigits('${juz.stars} / ${juz.starsMax}'), textDirection: TextDirection.ltr, style: AppType.label(context)),
          ]),
          const SizedBox(height: AppSpace.xxs),
          Text(done, style: AppType.meta(context).copyWith(color: c.textMedium)),
          const SizedBox(height: AppSpace.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: SizedBox(
              height: AppSpace.xxs,
              child: Stack(fit: StackFit.expand, children: [
                ColoredBox(color: brand.tint),
                FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: juz.progress,
                  child: ColoredBox(color: brand.color),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

class _PathCard extends StatelessWidget {
  const _PathCard({super.key, required this.path, this.onStage});
  final LearnPath path;
  final ValueChanged<PathStage>? onStage;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = path;
    final next = p.reviewDueAt;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          AppProgressRing(
            value: p.progress,
            tone: appKitTone(context, p.done ? AppTone.success : AppTone.brand),
            label: p.surah > 0 ? appDigits('${p.surah}') : null,
            showPercent: false,
            semanticLabel: translate('v5_path_progress'),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
              Text(
                '${ayatCountText(p.ayat)} · ${translate('v5_path_stars_of').replaceAll('{n}', appDigits('${p.stars}')).replaceAll('{m}', appDigits('${p.starsMax}'))}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppType.meta(context).copyWith(color: c.textMedium),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: AppSpace.xs),
        // one status line on every card, so a row of cards keeps one height
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (p.done) ...[
            AppStatusBadge(label: translate('v5_path_completed'), tone: AppTone.success, icon: Icons.check_rounded, dense: true),
            if (next != null && !p.reviewDue)
              Text(translate('v5_path_next_review').replaceAll('{d}', AppTime.date(next)),
                  style: AppType.meta(context).copyWith(color: c.textMedium)),
            if (p.reviewDue) AppStatusBadge(label: translate('v5_path_review_title'), tone: AppTone.brand, dense: true),
          ] else
            AppStatusBadge(
              label: '${translate('v5_path_next')}: ${pathStageName(p.nextStage?.key ?? '')}',
              tone: p.stageReached > 0 ? AppTone.brand : AppTone.neutral,
              dense: true,
            ),
        ]),
        const SizedBox(height: AppSpace.sm),
        PathStageRail(stages: p.stages, onStage: onStage),
      ]),
    );
  }
}

class NahwPathView extends StatelessWidget {
  const NahwPathView({super.key, required this.data, this.onOpen});

  final PathList data;
  final ValueChanged<LearnPath>? onOpen;

  @override
  Widget build(BuildContext context) {
    if (data.items.isEmpty) {
      return ListView(children: [AppEmpty(icon: Icons.spellcheck_rounded, title: translate('v5_path_nahw_empty'))]);
    }
    return LayoutBuilder(builder: (context, box) {
      final rows = _rows([
        for (final p in data.items) _NahwCard(key: ValueKey('v5.path.nahw.${p.id}'), path: p, onTap: onOpen == null ? null : () => onOpen!(p)),
      ], _columns(box.maxWidth));
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.xl),
        itemCount: rows.length + 1,
        itemBuilder: (context, i) => i == 0
            ? Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: Text(translate('v5_path_nahw_hint'), style: AppType.body(context).copyWith(color: context.colors.textMedium)),
              )
            : rows[i - 1],
      );
    });
  }
}

class _NahwCard extends StatelessWidget {
  const _NahwCard({super.key, required this.path, this.onTap});
  final LearnPath path;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = path;
    final next = p.nextStage;
    return AppCard(
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
              Text(
                p.done
                    ? translate('v5_path_completed')
                    : next == null
                        ? ''
                        : '${translate('v5_path_next')}: ${pathStageName(next.key)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.meta(context).copyWith(color: c.textMedium),
              ),
            ]),
          ),
          const SizedBox(width: AppSpace.xs),
          PathStars(stars: p.stars, size: AppIconSize.sm),
          const SizedBox(width: AppSpace.xs),
          Icon(Icons.chevron_right_rounded, color: c.textLight),
        ]),
        const SizedBox(height: AppSpace.sm),
        // the lesson page walks its own stages: the rail here only shows where the learner is
        ExcludeSemantics(child: IgnorePointer(child: PathStageRail(stages: p.stages))),
      ]),
    );
  }
}
