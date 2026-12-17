// lib/features/org/showcase/sc_browse_page.dart — every published project (SHOWCASE_PLAN §6.2):
//
//   ScBrowsePage     `GET …/projects` with ONE search, ONE filter button (a sheet: department, year group, year,
//                    award, featured only) and the sort chips; the grid pages on with AppInfiniteScroll (keyset
//                    cursor). From ScSplitView.splitFrom the open project sits next to the grid (ScSplitView); below,
//                    a tap pushes ScProjectPage.
//   ScBrowseGrid     plain values: the cards in rows of 1–4 (one row = one height, the cards keep two title lines)
//   ScFilterSheet    plain values: the facets as chips, «تطبيق» / «مسح»
//   ScSplitView      the list beside the detail (the detail's empty state until one is picked)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_infinite_scroll.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../../core/plural.dart';
import '../../admin/admin_common.dart' show t;
import 'sc_api.dart';
import 'sc_cards.dart';
import 'sc_models.dart';
import 'sc_project_page.dart';

/// The list beside the detail pane (wide windows only; the page decides).
class ScSplitView extends StatelessWidget {
  const ScSplitView({super.key, required this.list, required this.detail});

  /// From this width the browse page splits.
  static const double splitFrom = 1100;

  final Widget list;

  /// Null = nothing picked yet.
  final Widget? detail;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(flex: 5, child: list),
      VerticalDivider(width: AppBorder.hairline, thickness: AppBorder.hairline, color: c.divider),
      Expanded(
        flex: 6,
        child: detail ??
            Center(
              child: AppEmpty(
                icon: Icons.touch_app_rounded,
                tone: AppBlockTone.sky,
                title: t('اختر مشروعًا', 'Pick a project'),
                message: t('اضغط على أي مشروع عشان تقرأ تفاصيله هنا.', 'Tap any project to read it here.'),
              ),
            ),
      ),
    ]);
  }
}

/// The cards in rows; [columnsFor] picks how many per row from the grid's width.
class ScBrowseGrid extends StatelessWidget {
  const ScBrowseGrid({super.key, required this.items, this.onOpen, this.selectedId});

  final List<ScCard> items;
  final ValueChanged<ScCard>? onOpen;
  final int? selectedId;

  static int columnsFor(double width) => width >= AppWidth.content.max
      ? 4
      : width >= AppWidth.reading.max - AppSpace.xxl
          ? 3
          : width >= AppWidth.form.max - AppSpace.xxl * 2
              ? 2
              : 1;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final n = columnsFor(box.maxWidth);
        final rows = <List<ScCard>>[for (var i = 0; i < items.length; i += n) items.sublist(i, (i + n).clamp(0, items.length))];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var r = 0; r < rows.length; r++) ...[
            if (r > 0) const SizedBox(height: AppSpace.md),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var i = 0; i < n; i++) ...[
                if (i > 0) const SizedBox(width: AppSpace.md),
                Expanded(
                  child: i < rows[r].length
                      ? ScProjectCard(
                          key: ValueKey('sc.grid.${rows[r][i].id}'),
                          card: rows[r][i],
                          selected: rows[r][i].id == selectedId,
                          onTap: onOpen == null ? null : () => onOpen!(rows[r][i]),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ]),
          ],
        ]);
      });
}

/// The filter sheet's body (plain values): [onApply] gets the new filter (search and sort kept).
class ScFilterSheet extends StatefulWidget {
  const ScFilterSheet({super.key, required this.filter, required this.facets, required this.onApply});

  final ScFilter filter;
  final ScHome facets;
  final ValueChanged<ScFilter> onApply;

  @override
  State<ScFilterSheet> createState() => _ScFilterSheetState();
}

class _ScFilterSheetState extends State<ScFilterSheet> {
  late ScFilter _f = widget.filter;

  Widget _group(String title, List<Widget> chips) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: AppType.label(context)),
          const SizedBox(height: AppSpace.xs),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: chips),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final h = widget.facets;
    return AppSheetContent(
      title: t('تصفية المشاريع', 'Filter projects'),
      icon: Icons.tune_rounded,
      tone: AppTone.neutral,
      footer: AppButtonRow(
        primary: AppButton.primary(
          key: const ValueKey('sc.filter.apply'),
          label: t('تطبيق', 'Apply'),
          onPressed: () {
            Navigator.of(context).maybePop();
            widget.onApply(_f);
          },
        ),
        secondary: [
          AppButton.ghost(
            label: t('مسح الكل', 'Clear all'),
            onPressed: () => setState(() => _f = ScFilter(q: _f.q, sort: _f.sort)),
          ),
        ],
      ),
      children: [
        if (h.programs.isNotEmpty)
          _group(t('القسم', 'Department'), [
            for (final p in h.programs)
              AppChip(
                label: p.title,
                selected: _f.programId == p.id,
                onTap: () => setState(() => _f = _f.programId == p.id ? _f.copyWith(clear: {'program'}) : _f.copyWith(programId: p.id)),
              ),
          ]),
        if (h.levels.isNotEmpty)
          _group(t('الفرقة', 'Year group'), [
            for (final l in h.levels)
              AppChip(
                label: l.title,
                selected: _f.level == l.key,
                onTap: () => setState(() => _f = _f.level == l.key ? _f.copyWith(clear: {'level'}) : _f.copyWith(level: l.key)),
              ),
          ]),
        if (h.years.isNotEmpty)
          _group(t('العام الدراسي', 'Academic year'), [
            for (final y in h.years)
              AppChip(
                label: scYearLabel(y),
                selected: _f.year == y,
                onTap: () => setState(() => _f = _f.year == y ? _f.copyWith(clear: {'year'}) : _f.copyWith(year: y)),
              ),
          ]),
        if (h.awards.isNotEmpty)
          _group(t('التكريم', 'Award'), [
            for (final a in h.awards)
              AppChip(
                label: a.label,
                icon: Icons.workspace_premium_rounded,
                selected: _f.award == a.key,
                onTap: () => setState(() => _f = _f.award == a.key ? _f.copyWith(clear: {'award'}) : _f.copyWith(award: a.key)),
              ),
          ]),
        if (h.tags.isNotEmpty)
          _group(t('الوسوم', 'Tags'), [
            for (final tag in h.tags)
              AppChip(
                label: tag,
                selected: _f.tag == tag,
                onTap: () => setState(() => _f = _f.tag == tag ? _f.copyWith(clear: {'tag'}) : _f.copyWith(tag: tag)),
              ),
          ]),
        const SizedBox(height: AppSpace.md),
        AppSwitchTile(
          title: t('المميّزة فقط', 'Featured only'),
          icon: Icons.star_rounded,
          value: _f.featured,
          onChanged: (v) => setState(() => _f = _f.copyWith(featured: v)),
        ),
      ],
    );
  }
}

class ScBrowsePage extends StatefulWidget {
  const ScBrowsePage({
    super.key,
    required this.api,
    this.filter = const ScFilter(),
    this.facets = const ScHome(),
    this.title,
    this.orgId,
    this.onEdit,
  });

  final ScApi api;
  final ScFilter filter;

  /// The main page's facets (the filter sheet's choices; no request of its own).
  final ScHome facets;

  /// «قسم الحاسبات» when opened from a shelf's «عرض الكل»; default «كل المشاريع».
  final String? title;
  final int? orgId;
  final void Function(ScProject project)? onEdit;

  @override
  State<ScBrowsePage> createState() => _ScBrowsePageState();
}

class _ScBrowsePageState extends State<ScBrowsePage> {
  final _scroll = ScrollController();
  late ScFilter _filter = widget.filter;
  final List<ScCard> _items = [];
  String? _cursor;
  int _total = 0;
  bool _loading = false, _failed = false, _first = true;
  Object? _error;
  ScCard? _open;
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final gen = ++_gen;
    setState(() {
      _items.clear();
      _cursor = null;
      _first = true;
      _error = null;
      _failed = false;
    });
    await _page(gen);
  }

  Future<void> _more() => _page(_gen);

  Future<void> _page(int gen) async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final p = await widget.api.projects(_filter, cursor: _cursor);
      if (!mounted || gen != _gen) return;
      setState(() {
        _items.addAll(p.items);
        _cursor = p.hasMore ? p.nextCursor : null;
        _total = p.total;
        _first = false;
        _failed = false;
      });
    } catch (e) {
      if (!mounted || gen != _gen) return;
      setState(() {
        if (_first) _error = e;
        _failed = true;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _set(ScFilter f) {
    if (f == _filter) return;
    _filter = f;
    _reload();
  }

  void _openFilters() => showAppSheet<void>(
        context,
        (_) => ScFilterSheet(filter: _filter, facets: widget.facets, onApply: _set),
      );

  void _openCard(ScCard card, bool split) {
    if (split) {
      setState(() => _open = card);
      return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(
      settings: RouteSettings(name: '/showcase/project/${card.id}'),
      builder: (_) => ScProjectPage(api: widget.api, projectId: card.id, orgId: widget.orgId, initial: card, onEdit: widget.onEdit),
    ));
  }

  Widget _list(bool split) {
    final c = context.colors;
    final count = countText(_total,
        ar1: 'مشروع واحد', ar2: 'مشروعان', arFew: '{n} مشاريع', arMany: '{n} مشروعًا', en1: '1 project', en: '{n} projects');
    final Widget content;
    if (_error != null) {
      content = AppErrorState(message: appErrorMessage(_error), onRetry: _reload);
    } else if (_first) {
      content = const AppListSkeleton(items: 4, padding: EdgeInsets.zero);
    } else if (_items.isEmpty) {
      content = AppEmpty(
        icon: Icons.search_off_rounded,
        tone: AppBlockTone.sky,
        title: t('ما فيه مشاريع تطابق بحثك', 'No project matches'),
        message: t('جرّب كلمة ثانية أو امسح التصفية.', 'Try another word or clear the filter.'),
        actionLabel: _filter.isEmpty ? null : t('مسح التصفية', 'Clear the filter'),
        onAction: _filter.isEmpty ? null : () => _set(const ScFilter()),
      );
    } else {
      content = ScBrowseGrid(items: _items, selectedId: _open?.id, onOpen: (card) => _openCard(card, split));
    }
    return AppInfiniteScroll(
      controller: _scroll,
      hasMore: _cursor != null,
      loading: _loading,
      failed: _failed,
      onLoadMore: _more,
      child: CustomScrollView(controller: _scroll, slivers: [
        SliverToBoxAdapter(
          child: AppWidthBox(
            width: split ? AppWidth.full : AppWidth.wide,
            child: Padding(
              padding: const EdgeInsets.only(top: AppSpace.md, bottom: AppSpace.xxl),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const AppBackButton(),
                  const SizedBox(width: AppSpace.xs),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(widget.title ?? t('كل المشاريع', 'All projects'),
                          maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.pageTitle(context).copyWith(color: c.textDark)),
                      if (!_first && _error == null) Text(count, style: AppType.meta(context)),
                    ]),
                  ),
                ]),
                const SizedBox(height: AppSpace.md),
                Row(children: [
                  Expanded(
                    child: AppSearchField(
                      hint: t('ابحث باسم المشروع أو وسم', 'Search by project name or tag'),
                      controller: _searchCtrl,
                      onChanged: (q) => _set(_filter.copyWith(q: q)),
                    ),
                  ),
                  const SizedBox(width: AppSpace.xs),
                  _FilterButton(count: _filter.activeCount, onTap: _openFilters),
                ]),
                const SizedBox(height: AppSpace.sm),
                ScSortChips(sort: _filter.sort, onChanged: (s) => _set(_filter.copyWith(sort: s))),
                const SizedBox(height: AppSpace.md),
                content,
                if (_loading && !_first) ...[
                  const SizedBox(height: AppSpace.md),
                  Center(child: SizedBox.square(dimension: AppIconSize.lg, child: CircularProgressIndicator(strokeWidth: AppBorder.strong, color: c.primary))),
                ],
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  late final TextEditingController _searchCtrl = TextEditingController(text: widget.filter.q);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(builder: (context, box) {
          final split = box.maxWidth >= ScSplitView.splitFrom;
          if (!split) return _list(false);
          final open = _open;
          return ScSplitView(
            list: _list(true),
            detail: open == null
                ? null
                : ScProjectPage(
                    key: ValueKey('sc.split.${open.id}'),
                    api: widget.api,
                    projectId: open.id,
                    orgId: widget.orgId,
                    initial: open,
                    embedded: true,
                    onEdit: widget.onEdit,
                    onOpenProject: (card) => setState(() => _open = card),
                  ),
          );
        }),
      ),
    );
  }
}

/// «الأحدث · الأكثر إعجابًا · المميّزة».
class ScSortChips extends StatelessWidget {
  const ScSortChips({super.key, required this.sort, required this.onChanged});

  final String sort;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => AppHScroll(
        padding: EdgeInsets.zero,
        thumbVisibility: false,
        child: Row(children: [
          for (var i = 0; i < ScFilter.sorts.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpace.xs),
            AppChip(
              key: ValueKey('sc.sort.${ScFilter.sorts[i]}'),
              label: scSortLabel(ScFilter.sorts[i]),
              selected: sort == ScFilter.sorts[i],
              onTap: () => onChanged(ScFilter.sorts[i]),
            ),
          ],
        ]),
      );
}

/// The ONE filter button: tinted with a count while facets narrow the list.
class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppIconButton(
        key: const ValueKey('sc.filter'),
        icon: Icons.tune_rounded,
        tooltip: t('تصفية', 'Filter'),
        badge: count,
        variant: count > 0 ? AppIconButtonVariant.tonal : AppIconButtonVariant.standard,
        onPressed: onTap,
      );
}
