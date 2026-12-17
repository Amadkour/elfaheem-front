// lib/features/org/showcase/sc_vitrine_page.dart — «معرض المشاريع», the main page (SHOWCASE_PLAN §6.1, AppWidth.wide):
//
//   ScVitrinePage   ONE `GET …/home?year=` and nothing else; a year picked in the filter reloads it. Opens a project
//                   (ScProjectPage), a shelf's «عرض الكل» / the search / a sort chip (ScBrowsePage with the main
//                   page's facets, no second facets request). «أضف مشروعك» is [onAdd] (the submit wizard, wired by the
//                   integration package): a button in the hero on wide windows, a FAB on phones; shown only while the
//                   server says I may submit.
//   ScVitrineView   plain values: the sky hero block (logo, «معرض مشاريع {الكلية}», the count line, search), the
//                   featured display (wide: one large + two stacked; phone: a PageView with dots, no auto-advance,
//                   instant under Reduce motion), AppTabs «الأقسام | الفرق» with ONE OrgFilterButton (year) and the sort
//                   chips, then the shelves of the chosen tab; empty → «لا مشاريع منشورة بعد — كن أول من يضيف مشروعه».
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppEase;
import 'package:flutter_education_app/features/help/help_info_button.dart' show HelpInfoButton;
import 'package:flutter_education_app/utils/widget/app_network_image.dart';

import '../../../core/plural.dart';
import '../../admin/admin_common.dart' show t;
import '../org_page_kit.dart' show OrgFilterButton;
import 'sc_api.dart';
import 'sc_browse_page.dart';
import 'sc_cards.dart';
import 'sc_models.dart';
import 'sc_project_page.dart';

class ScVitrinePage extends StatefulWidget {
  const ScVitrinePage({
    super.key,
    required this.api,
    this.orgName = '',
    this.logoUrl,
    this.orgId,
    this.onAdd,
    this.onEdit,
    this.onMine,
    this.onCurate,
    this.reload,
    this.showBack,
  });

  final ScApi api;
  final String orgName;
  final String? logoUrl;
  final int? orgId;

  /// «أضف مشروعك» (the wizard); null hides it. A [Future] that completes when the wizard closes reloads the page.
  final Future<void> Function()? onAdd;
  final void Function(ScProject project)? onEdit;

  /// «مشاريعي» (consents, my projects, to endorse, saved) — wired by sc_wiring.dart.
  final Future<void> Function()? onMine;

  /// «تنظيم المعرض» — shown only while the server says I curate (`me.can_curate`).
  final Future<void> Function()? onCurate;

  /// Fires a reload from outside (the live event `showcase_updated`).
  final Listenable? reload;

  /// The back button above the hero; null = when the page was pushed (false inside the org dashboard's section).
  final bool? showBack;

  @override
  State<ScVitrinePage> createState() => _ScVitrinePageState();
}

class _ScVitrinePageState extends State<ScVitrinePage> {
  ScHome? _home;
  Object? _error;
  int? _year;
  int _tab = 0;
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    widget.reload?.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.reload?.removeListener(_load);
    super.dispose();
  }

  /// Runs a pushed page and reloads the main page when it closes (a submit, a consent, a curator's decision).
  Future<void> _thenReload(Future<void> Function()? open) async {
    if (open == null) return;
    await open();
    if (mounted) _load();
  }

  Future<void> _load() async {
    final gen = ++_gen;
    try {
      final h = await widget.api.home(year: _year);
      if (!mounted || gen != _gen) return;
      setState(() {
        _home = h;
        _error = null;
        // a tab with nothing on it never opens first
        if (_tab == 0 && h.shelvesOf('program').isEmpty && h.shelvesOf('level').isNotEmpty) _tab = 1;
      });
    } catch (e) {
      if (mounted && gen == _gen) setState(() => _error = e);
    }
  }

  /// The years stay those of the unfiltered answer (the server's `years` facet ignores `?year=`).
  List<int> _years = const [];

  void _setYear(int? y) {
    if (y == _year) return;
    setState(() => _year = y);
    _load();
  }

  void _open(ScCard card) => Navigator.of(context).push(MaterialPageRoute<void>(
        settings: RouteSettings(name: '/showcase/project/${card.id}'),
        builder: (_) => ScProjectPage(api: widget.api, projectId: card.id, orgId: widget.orgId, initial: card, onEdit: widget.onEdit),
      ));

  void _browse(ScFilter f, {String? title}) => Navigator.of(context).push(MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/showcase/browse'),
        builder: (_) => ScBrowsePage(
          api: widget.api,
          filter: _year == null || f.year != null ? f : f.copyWith(year: _year),
          facets: _home ?? const ScHome(),
          title: title,
          orgId: widget.orgId,
          onEdit: widget.onEdit,
        ),
      ));

  @override
  Widget build(BuildContext context) {
    final h = _home;
    if (h != null && h.years.isNotEmpty && _year == null) _years = h.years;
    final canAdd = widget.onAdd != null && h != null && h.me.canSubmit && h.settings.allowSubmit;
    final VoidCallback? add = canAdd ? () => _thenReload(widget.onAdd) : null;
    final Widget body;
    if (h != null) {
      body = ScVitrineView(
        home: h,
        orgName: widget.orgName,
        logoUrl: widget.logoUrl,
        tab: _tab,
        year: _year,
        years: _years.isNotEmpty ? _years : h.years,
        onTab: (i) => setState(() => _tab = i),
        onYear: _setYear,
        onOpen: _open,
        onBrowse: _browse,
        onAdd: add,
        onMine: widget.onMine == null ? null : () => _thenReload(widget.onMine),
        onCurate: widget.onCurate != null && h.me.canCurate ? () => _thenReload(widget.onCurate) : null,
        mineBadge: h.me.attention,
        showBack: widget.showBack ?? Navigator.of(context).canPop(),
        onRefresh: _load,
      );
    } else if (_error != null) {
      body = Center(child: AppErrorState(message: appErrorMessage(_error), onRetry: () {
        setState(() => _error = null);
        _load();
      }));
    } else {
      body = const ScVitrineSkeleton();
    }
    return LayoutBuilder(builder: (context, box) {
      final phone = box.maxWidth < AppWidth.phoneMax;
      return Scaffold(
        backgroundColor: context.colors.background,
        floatingActionButton: canAdd && phone
            ? FloatingActionButton.extended(
                key: const ValueKey('sc.add.fab'),
                onPressed: add,
                icon: const Icon(Icons.add_rounded),
                label: Text(t('أضف مشروعك', 'Add your project')),
              )
            : null,
        body: SafeArea(bottom: false, child: body),
      );
    });
  }
}

/// The main page while it loads.
class ScVitrineSkeleton extends StatelessWidget {
  const ScVitrineSkeleton({super.key});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        child: AppWidthBox(
          width: AppWidth.wide,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const AppSkeletonBox(height: AppTouch.primary * 3, radius: AppRadius.block),
              const SizedBox(height: AppSpace.lg),
              AspectRatio(aspectRatio: 21 / 9, child: AppSkeletonBox(height: double.infinity, radius: AppRadius.block)),
              const SizedBox(height: AppSpace.xl),
              const ScShelfSkeleton(),
              const SizedBox(height: AppSpace.xl),
              const ScShelfSkeleton(),
            ]),
          ),
        ),
      );
}

/// The main page, plain values.
class ScVitrineView extends StatelessWidget {
  const ScVitrineView({
    super.key,
    required this.home,
    this.orgName = '',
    this.logoUrl,
    this.tab = 0,
    this.year,
    this.years = const [],
    this.onTab,
    this.onYear,
    this.onOpen,
    this.onBrowse,
    this.onAdd,
    this.onMine,
    this.onCurate,
    this.mineBadge = 0,
    this.showBack = false,
    this.onRefresh,
  });

  final ScHome home;
  final String orgName;
  final String? logoUrl;

  /// 0 = «الأقسام» (program shelves), 1 = «الفرق» (year-group shelves).
  final int tab;
  final int? year;
  final List<int> years;
  final ValueChanged<int>? onTab;
  final ValueChanged<int?>? onYear;
  final ValueChanged<ScCard>? onOpen;
  final void Function(ScFilter filter, {String? title})? onBrowse;
  final VoidCallback? onAdd;
  final VoidCallback? onMine;
  final VoidCallback? onCurate;

  /// Consents and endorsements waiting for me (drawn on «مشاريعي»).
  final int mineBadge;

  /// A back button above the hero (the page was pushed).
  final bool showBack;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final list = SingleChildScrollView(
      key: const ValueKey('sc.vitrine.scroll'),
      physics: const AlwaysScrollableScrollPhysics(),
      child: AppWidthBox(
        width: AppWidth.wide,
        child: Padding(
          padding: const EdgeInsets.only(top: AppSpace.md, bottom: AppSpace.xxxl + AppSpace.xl),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              if (showBack) const AppBackButton(),
              const Spacer(),
              const HelpInfoButton(pageId: 'org.showcase'),
            ]),
            const SizedBox(height: AppSpace.xs),
            _hero(context),
            if (home.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.xxl),
                child: AppEmpty(
                  icon: Icons.emoji_objects_rounded,
                  tone: AppBlockTone.sky,
                  title: t('للحين ما فيه مشاريع منشورة', 'No published projects yet'),
                  message: t('كن أول واحد يضيف مشروعه لمعرض المؤسسة.', 'Be the first to add your project to the showcase.'),
                  actionLabel: onAdd == null ? null : t('أضف مشروعك', 'Add your project'),
                  actionIcon: Icons.add_rounded,
                  onAction: onAdd,
                ),
              )
            else ...[
              if (home.featured.isNotEmpty) ...[
                const SizedBox(height: AppSpace.xl),
                _sectionTitle(context, t('الواجهة', 'Featured'), Icons.workspace_premium_rounded),
                const SizedBox(height: AppSpace.sm),
                ScFeaturedRow(items: home.featured, onOpen: onOpen),
              ],
              const SizedBox(height: AppSpace.xl),
              _toolbar(context),
              ..._shelves(context),
            ],
          ]),
        ),
      ),
    );
    return onRefresh == null ? list : AppRefresh(onRefresh: onRefresh!, child: list);
  }

  Widget _sectionTitle(BuildContext context, String title, IconData icon) {
    final c = context.colors;
    return Row(children: [
      Icon(icon, size: AppIconSize.md, color: AppBlockColors.of(context, AppBlockTone.gold).accentInk(c.accent2)),
      const SizedBox(width: AppSpace.xs),
      Expanded(child: Text(title, style: AppType.section(context).copyWith(color: c.textDark))),
    ]);
  }

  Widget _hero(BuildContext context) {
    final count = countText(home.totalProjects,
        ar1: 'مشروع منشور', ar2: 'مشروعان منشوران', arFew: '{n} مشاريع منشورة', arMany: '{n} مشروعًا منشورًا',
        en1: '1 published project', en: '{n} published projects');
    final depts = home.totalPrograms <= 0
        ? ''
        : countText(home.totalPrograms,
            ar1: 'من قسم واحد', ar2: 'من قسمين', arFew: 'من {n} أقسام', arMany: 'من {n} قسمًا',
            en1: 'from 1 department', en: 'from {n} departments');
    final title = orgName.trim().isEmpty ? t('معرض المشاريع', 'Projects showcase') : t('معرض مشاريع $orgName', '$orgName projects showcase');
    final logo = logoUrl?.trim() ?? '';
    return AppBlock(
      tone: AppBlockTone.sky,
      hero: true,
      child: LayoutBuilder(builder: (context, box) {
        final b = AppBlock.colorsOf(context);
        final wide = box.maxWidth >= AppWidth.form.max;
        final search = _HeroSearch(onSearch: (q) => onBrowse?.call(ScFilter(q: q)));
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            if (logo.isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.card),
                child: SizedBox.square(
                  dimension: wide ? AppDashSize.avatar : AppDashSize.avatarSm,
                  child: AppNetworkImage(url: logo, fit: BoxFit.cover, fallback: const SizedBox.shrink()),
                ),
              ),
              const SizedBox(width: AppSpace.md),
            ],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(t('معرض المشاريع', 'Projects showcase'), style: AppType.overline(context).copyWith(color: b.muted)),
                const SizedBox(height: AppSpace.xxs),
                Text(title, maxLines: 3, overflow: TextOverflow.ellipsis,
                    style: (wide ? AppType.display(context) : AppType.headline(context)).copyWith(color: b.ink)),
                const SizedBox(height: AppSpace.xxs),
                Text([count, if (depts.isNotEmpty) depts].join(' '), style: AppType.body(context).copyWith(color: b.muted)),
              ]),
            ),
          ]),
          const SizedBox(height: AppSpace.lg),
          if (wide)
            Row(children: [
              Expanded(child: search),
              if (onAdd != null) ...[
                const SizedBox(width: AppSpace.sm),
                AppButton.primary(key: const ValueKey('sc.add'), label: t('أضف مشروعك', 'Add your project'), icon: Icons.add_rounded, onPressed: onAdd),
              ],
            ])
          else
            search,
          if (onMine != null || onCurate != null) ...[
            const SizedBox(height: AppSpace.sm),
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              if (onMine != null)
                AppButton.secondary(
                  key: const ValueKey('sc.mine'),
                  label: mineBadge > 0 ? '${t('مشاريعي', 'My projects')} ($mineBadge)' : t('مشاريعي', 'My projects'),
                  icon: Icons.folder_special_rounded,
                  size: AppButtonSize.sm,
                  onPressed: onMine,
                ),
              if (onCurate != null)
                AppButton.secondary(
                  key: const ValueKey('sc.curate'),
                  label: t('تنظيم المعرض', 'Organize the showcase'),
                  icon: Icons.fact_check_rounded,
                  size: AppButtonSize.sm,
                  onPressed: onCurate,
                ),
            ]),
          ],
        ]);
      }),
    );
  }

  Widget _toolbar(BuildContext context) {
    final yearOptions = <int?, String>{null: t('كل الأعوام', 'All years'), for (final y in years) y: scYearLabel(y)};
    final tabs = AppTabs(
      key: const ValueKey('sc.tabs'),
      narrow: true,
      items: [
        AppTabItem(t('الأقسام', 'Departments'), icon: Icons.account_tree_rounded),
        AppTabItem(t('الفرق', 'Year groups'), icon: Icons.school_rounded),
      ],
      index: tab,
      onChanged: (i) => onTab?.call(i),
    );
    final filter = years.isEmpty
        ? null
        : OrgFilterButton<int?>(
            key: const ValueKey('sc.year'),
            value: year,
            defaultValue: null,
            label: t('العام الدراسي', 'Academic year'),
            icon: Icons.event_rounded,
            options: yearOptions,
            onChanged: (y) => onYear?.call(y),
          );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: tabs),
        if (filter != null) ...[
          const SizedBox(width: AppSpace.xs),
          ConstrainedBox(constraints: const BoxConstraints(maxWidth: AppWidth.chip + AppSpace.xxl), child: filter),
        ],
      ]),
      const SizedBox(height: AppSpace.sm),
      Row(children: [
        Text(t('تصفّح:', 'Browse:'), style: AppType.meta(context)),
        const SizedBox(width: AppSpace.xs),
        Expanded(child: ScSortChips(sort: '', onChanged: (s) => onBrowse?.call(ScFilter(sort: s)))),
      ]),
    ]);
  }

  List<Widget> _shelves(BuildContext context) {
    final kind = tab == 0 ? 'program' : 'level';
    final shelves = [for (final s in home.shelvesOf(kind)) if (s.items.isNotEmpty) s];
    if (shelves.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xl),
          child: AppEmpty(
            icon: tab == 0 ? Icons.account_tree_rounded : Icons.school_rounded,
            tone: AppBlockTone.sky,
            title: tab == 0 ? t('للحين ما فيه رفوف للأقسام', 'No department shelves yet') : t('للحين ما فيه رفوف للفرق', 'No year-group shelves yet'),
            message: t('الرفوف تطلع أول ما تنتشر فيها مشاريع.', 'Shelves appear once projects are published on them.'),
            actionLabel: t('كل المشاريع', 'All projects'),
            onAction: onBrowse == null ? null : () => onBrowse!(const ScFilter()),
          ),
        ),
      ];
    }
    return [
      for (final s in shelves) ...[
        const SizedBox(height: AppSpace.xl),
        ScShelfView(
          key: ValueKey('sc.shelf.${s.kind}.${s.id ?? s.key}'),
          title: s.title,
          total: s.total,
          items: s.items,
          onOpen: onOpen,
          onSeeAll: onBrowse == null
              ? null
              : () => onBrowse!(s.kind == 'program' ? ScFilter(programId: s.id) : ScFilter(level: s.key), title: s.title),
        ),
      ],
    ];
  }
}

/// The hero's search box: a submitted (or debounced, ≥ 2 letters) word opens the browse page.
class _HeroSearch extends StatelessWidget {
  const _HeroSearch({required this.onSearch});

  final ValueChanged<String> onSearch;

  @override
  Widget build(BuildContext context) => AppSearchField(
        hint: t('ابحث عن مشروع، وسم أو فكرة', 'Search a project, a tag or an idea'),
        debounce: const Duration(days: 1),
        onChanged: (_) {},
        onSubmitted: (q) {
          if (q.trim().isNotEmpty) onSearch(q.trim());
        },
      );
}

/// The featured display: wide = one large + two stacked (more go on a shelf under them); phone = a PageView with
/// dots (no auto-advance).
class ScFeaturedRow extends StatefulWidget {
  const ScFeaturedRow({super.key, required this.items, this.onOpen});

  final List<ScCard> items;
  final ValueChanged<ScCard>? onOpen;

  @override
  State<ScFeaturedRow> createState() => _ScFeaturedRowState();
}

class _ScFeaturedRowState extends State<ScFeaturedRow> {
  final _pager = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  void _go(int i) {
    final d = AppMotion.of(context).slow;
    if (d == Duration.zero) {
      _pager.jumpToPage(i);
    } else {
      _pager.animateToPage(i, duration: d, curve: AppEase.out);
    }
  }

  void Function()? _tap(ScCard c) => widget.onOpen == null ? null : () => widget.onOpen!(c);

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth >= AppWidth.reading.max) {
        final rest = items.skip(3).toList();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              flex: 3,
              child: ScFeaturedCard(key: ValueKey('sc.featured.${items[0].id}'), card: items[0], large: true, aspect: 2, onTap: _tap(items[0])),
            ),
            if (items.length > 1) ...[
              const SizedBox(width: AppSpace.md),
              Expanded(
                flex: 2,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var i = 1; i < items.length && i < 3; i++) ...[
                    if (i > 1) const SizedBox(height: AppSpace.md),
                    ScFeaturedCard(key: ValueKey('sc.featured.${items[i].id}'), card: items[i], compact: true, onTap: _tap(items[i])),
                  ],
                ]),
              ),
            ],
          ]),
          if (rest.isNotEmpty) ...[
            const SizedBox(height: AppSpace.lg),
            ScShelfView(title: '', items: rest, onOpen: widget.onOpen),
          ],
        ]);
      }
      final w = box.maxWidth;
      final h = w * 9 / 16 + ScFeaturedCard.textHeight(context);
      final c = context.colors;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: h,
          child: PageView.builder(
            controller: _pager,
            itemCount: items.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, i) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
              child: ScFeaturedCard(key: ValueKey('sc.featured.${items[i].id}'), card: items[i], onTap: _tap(items[i])),
            ),
          ),
        ),
        if (items.length > 1) ...[
          const SizedBox(height: AppSpace.xs),
          Wrap(alignment: WrapAlignment.center, children: [
            for (var i = 0; i < items.length; i++)
              Semantics(
                button: true,
                selected: i == _page,
                label: t('المشروع ${i + 1} من ${items.length}', 'Project ${i + 1} of ${items.length}'),
                excludeSemantics: true,
                child: InkResponse(
                  onTap: () => _go(i),
                  radius: AppTouch.min / 2,
                  child: SizedBox.square(
                    dimension: AppTouch.min,
                    child: Center(
                      child: AnimatedContainer(
                        duration: AppMotion.of(context).fast,
                        width: i == _page ? AppSpace.lg : AppSpace.xs,
                        height: AppSpace.xs,
                        decoration: BoxDecoration(
                          color: i == _page ? c.primary : c.divider,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ],
      ]);
    });
  }
}
