// lib/features/org/showcase/sc_highlights_editor.dart — the «الواجهة» tab of the curation board (SHOWCASE_PLAN §6.6): the
// curator picks a scope (faculty / department / year group) and an academic year, sees that shelf's highlights in
// order, drags them, removes them, and adds a published project with an award. A faculty shelf is capped by the
// organization's `max_featured`. The widgets that draw (`ScScopeBar`, `ScHighlightsList`, `ScAddHighlightSheet`) take
// plain values; `ScFrontTab` loads and acts.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../../core/plural.dart' show countText;
import '../../admin/admin_common.dart' show t, toast;
import '../org_page_kit.dart' show OrgSegmented;
import '../org_v3.dart' show OrgCall, orgCall, orgErrorText;
import 'sc_api.dart';
import 'sc_models.dart';
import 'sc_texts.dart';

/// The start year of the academic year that is running now (September start).
int scCurrentYear() {
  final n = DateTime.now();
  return n.month >= 9 ? n.year : n.year - 1;
}

/// Toasts a failed call: the showcase's own sentence for its code, else the organization's.
void scFail(OrgCall r) {
  final e = r.error;
  if (e == null) return;
  toast(scCodeTexts()[e.code ?? ''] ?? orgErrorText(e), error: true);
}

/// The awards a curator can give: the organization's list, else the seven defaults.
List<ScAward> scAwardChoices(ScSettings s) =>
    s.awards.isNotEmpty ? s.awards : [for (final k in scDefaultAwardLabels().keys) ScAward(key: k)];

String scScopeLabel(String scope) => switch (scope) {
      'program' => t('القسم', 'Department'),
      'level' => t('الفرقة', 'Year group'),
      _ => t('الكلية', 'Faculty'),
    };

// ═════════════════════════════════════════════════════════════════════════════
//  Plain-values views
// ═════════════════════════════════════════════════════════════════════════════

/// The scope and year pickers.
class ScScopeBar extends StatelessWidget {
  const ScScopeBar({
    super.key,
    required this.kind,
    required this.programs,
    required this.levels,
    required this.years,
    required this.programId,
    required this.levelKey,
    required this.year,
    required this.onKind,
    required this.onProgram,
    required this.onLevel,
    required this.onYear,
  });

  final String kind;
  final List<ScFacet> programs;
  final List<ScFacet> levels;
  final List<int> years;
  final int? programId;
  final String? levelKey;
  final int year;
  final ValueChanged<String> onKind;
  final ValueChanged<int?> onProgram;
  final ValueChanged<String?> onLevel;
  final ValueChanged<int> onYear;

  @override
  Widget build(BuildContext context) {
    final pickers = <Widget>[
      if (kind == 'program')
        AppDropdown<int>(
          key: const ValueKey('sc.scope.program'),
          value: programId,
          decoration: InputDecoration(labelText: t('القسم', 'Department')),
          items: [for (final p in programs) if (p.id != null) DropdownMenuItem(value: p.id!, child: Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis))],
          onChanged: onProgram,
        ),
      if (kind == 'level')
        AppDropdown<String>(
          key: const ValueKey('sc.scope.level'),
          value: levelKey,
          decoration: InputDecoration(labelText: t('الفرقة', 'Year group')),
          items: [for (final l in levels) DropdownMenuItem(value: l.key, child: Text(l.title.isEmpty ? l.key : l.title, maxLines: 1, overflow: TextOverflow.ellipsis))],
          onChanged: onLevel,
        ),
      AppDropdown<int>(
        key: const ValueKey('sc.scope.year'),
        value: years.contains(year) ? year : null,
        decoration: InputDecoration(labelText: t('العام الدراسي', 'Academic year')),
        items: [for (final y in years) DropdownMenuItem(value: y, child: Text(scYearLabel(y)))],
        onChanged: (v) {
          if (v != null) onYear(v);
        },
      ),
    ];
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 600;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        OrgSegmented<String>(
          value: kind,
          options: [for (final k in const ['org', 'program', 'level']) (k, scScopeLabel(k))],
          onChanged: onKind,
        ),
        AppSpace.gapSm,
        if (wide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (i, p) in pickers.indexed) ...[if (i > 0) AppSpace.gapSm, Expanded(child: p)],
          ])
        else
          for (final p in pickers) Padding(padding: const EdgeInsets.only(bottom: AppSpace.sm), child: p),
      ]);
    });
  }
}

/// One highlight in the list: a drag handle, the project, its award, remove.
class ScHighlightRow extends StatelessWidget {
  const ScHighlightRow({super.key, required this.index, required this.highlight, required this.onRemove});

  final int index;
  final ScHighlight highlight;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final card = highlight.card;
    final award = highlight.awardKey.isEmpty ? null : scAwardLabel(highlight.awardKey);
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.xs),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: c.divider, width: AppBorder.hairline),
      ),
      child: Row(children: [
        ReorderableDragStartListener(
          index: index,
          child: Semantics(
            label: t('اسحب لإعادة الترتيب', 'Drag to reorder'),
            child: SizedBox(width: AppTouch.min, height: AppTouch.min, child: Icon(Icons.drag_indicator_rounded, color: c.textMedium)),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${index + 1}. ${card.title}', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w600, color: c.textDark)),
              if (card.teamLine.isNotEmpty) Text(card.teamLine, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              if (award != null) ...[
                AppSpace.gapXs,
                AppBadgePill(award, color: c.warning, icon: Icons.workspace_premium_rounded),
              ],
            ]),
          ),
        ),
        IconButton(
          key: ValueKey('sc.highlight.remove.${highlight.id}'),
          tooltip: t('إزالة من الواجهة', 'Remove from the front'),
          constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
          onPressed: onRemove,
          icon: Icon(Icons.close_rounded, color: c.textMedium),
        ),
      ]),
    );
  }
}

/// The ordered highlights of one scope.
class ScHighlightsList extends StatelessWidget {
  const ScHighlightsList({
    super.key,
    required this.items,
    required this.onReorder,
    required this.onRemove,
    required this.onAdd,
    this.max,
  });

  final List<ScHighlight> items;
  final void Function(int oldIndex, int newIndex) onReorder;
  final ValueChanged<ScHighlight> onRemove;
  final VoidCallback onAdd;

  /// `max_featured` for the faculty shelf; null = no cap.
  final int? max;

  bool get full => max != null && items.length >= max!;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
          child: Text(
            max == null
                ? countText(items.length, ar1: 'مشروع واحد في الواجهة', ar2: 'مشروعان في الواجهة', arFew: '${items.length} مشاريع في الواجهة', arMany: '${items.length} مشروعًا في الواجهة', en1: '1 project on the front', en: '${items.length} projects on the front')
                : t('${items.length} من $max في الواجهة', '${items.length} of $max on the front'),
            style: AppType.label(context),
          ),
        ),
      ]),
      AppSpace.gapSm,
      if (items.isEmpty)
        AppEmpty(
          icon: Icons.collections_bookmark_outlined,
          title: t('للحين ما فيه مشاريع مميّزة هنا', 'No featured projects here yet'),
          message: t('اختر من المشاريع المنشورة اللي يستاهل الواجهة.', 'Pick what deserves the front from the published projects.'),
          actionLabel: t('أضف مشروعًا', 'Add a project'),
          onAction: onAdd,
        )
      else
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          itemCount: items.length,
          onReorderItem: onReorder,
          itemBuilder: (context, i) => KeyedSubtree(
            key: ValueKey('sc.highlight.${items[i].id}'),
            child: ScHighlightRow(index: i, highlight: items[i], onRemove: () => onRemove(items[i])),
          ),
        ),
      if (full)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: Text(
            t('وصلت الحد الأقصى للواجهة ($max). شيل مشروع عشان تضيف غيره.', 'The front is full ($max). Remove a project to add another.'),
            key: const ValueKey('sc.front.full'),
            style: AppType.meta(context).copyWith(color: c.warning),
          ),
        ),
    ]);
  }
}

/// What the add sheet returns.
class ScAddPick {
  const ScAddPick(this.card, this.awardKey, this.note);
  final ScCard card;
  final String? awardKey;
  final String note;
}

/// Pick a published project (or take [fixed]) and an optional award.
class ScAddHighlightSheet extends StatefulWidget {
  const ScAddHighlightSheet({super.key, required this.api, required this.year, required this.awards, this.excluded = const {}, this.fixed});

  final ScApi api;
  final int year;
  final List<ScAward> awards;
  final Set<int> excluded;

  /// The project is already chosen (from the board): only the award is asked.
  final ScCard? fixed;

  @override
  State<ScAddHighlightSheet> createState() => _ScAddHighlightSheetState();
}

class _ScAddHighlightSheetState extends State<ScAddHighlightSheet> {
  final _q = TextEditingController();
  final _note = TextEditingController();
  Timer? _debounce;
  List<ScCard> _items = const [];
  bool _loading = true;
  ScCard? _picked;
  String? _award;

  @override
  void initState() {
    super.initState();
    _picked = widget.fixed;
    if (widget.fixed == null) _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await orgCall(() => widget.api.projects(ScFilter(q: _q.text.trim(), year: widget.year), limit: 24), quiet: true);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _items = r.ok && r.data is ScPage ? [for (final c in (r.data as ScPage).items) if (!widget.excluded.contains(c.id)) c] : const [];
    });
    if (!r.ok) scFail(r);
  }

  void _typed(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _load);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final picked = _picked;
    return AppSheetContent(
      title: t('ميّز في الواجهة', 'Feature on the front'),
      icon: Icons.star_rounded,
      footer: AppButton(
        key: const ValueKey('sc.add.confirm'),
        label: t('ميّز في الواجهة', 'Feature on the front'),
        expand: true,
        onPressed: picked == null ? null : () => Navigator.pop(context, ScAddPick(picked, _award, _note.text.trim())),
      ),
      children: [
        if (widget.fixed == null) ...[
          AppField(controller: _q, label: t('ابحث في المشاريع المنشورة', 'Search published projects'), icon: Icons.search_rounded, onChanged: _typed, onSubmitted: (_) => _load()),
          AppSpace.gapSm,
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 280),
            child: _loading
                ? const AppListSkeleton(items: 3)
                : _items.isEmpty
                    ? Padding(padding: const EdgeInsets.all(AppSpace.md), child: Text(t('ما فيه مشاريع منشورة مطابقة', 'No matching published projects'), style: AppType.meta(context)))
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: _items.length,
                        itemBuilder: (context, i) {
                          final it = _items[i];
                          final on = picked?.id == it.id;
                          return InkWell(
                            key: ValueKey('sc.add.pick.${it.id}'),
                            borderRadius: BorderRadius.circular(AppRadius.card),
                            onTap: () => setState(() => _picked = it),
                            child: Container(
                              constraints: const BoxConstraints(minHeight: AppTouch.min),
                              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
                              decoration: BoxDecoration(color: on ? c.primaryWash : null, borderRadius: BorderRadius.circular(AppRadius.card)),
                              child: Row(children: [
                                Icon(on ? Icons.check_circle_rounded : Icons.circle_outlined, color: on ? c.primary : c.textMedium, size: 22),
                                AppSpace.gapSm,
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(it.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w600, color: c.textDark)),
                                    if (it.chips.isNotEmpty) Text(it.chips.join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                                  ]),
                                ),
                              ]),
                            ),
                          );
                        },
                      ),
          ),
        ] else
          Text(widget.fixed!.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
        AppSpace.gapMd,
        Text(t('التكريم (اختياري)', 'Award (optional)'), style: AppType.label(context)),
        AppSpace.gapXs,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppChoiceChip(key: const ValueKey('sc.add.award.none'), label: t('بدون تكريم', 'No award'), selected: _award == null, onTap: () => setState(() => _award = null)),
          for (final a in widget.awards)
            AppChoiceChip(key: ValueKey('sc.add.award.${a.key}'), label: a.label, selected: _award == a.key, onTap: () => setState(() => _award = a.key)),
        ]),
        AppSpace.gapMd,
        AppField(controller: _note, label: t('ملاحظة (اختياري)', 'Note (optional)'), maxLines: 2, maxLength: 200),
      ],
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Acting
// ═════════════════════════════════════════════════════════════════════════════

/// Features [projectId] in [scope]. A 409 `award_taken` asks whether to take the award from its holder and retries
/// with `replace`. True when the project is on the shelf.
Future<bool> scAddHighlight(BuildContext context, ScApi api, int projectId, ScScope scope, {String? awardKey, String note = ''}) async {
  var r = await orgCall(() => api.addHighlight(projectId, scope, awardKey: awardKey, note: note), quiet: true);
  if (!r.ok && r.code == 'award_taken' && context.mounted) {
    final yes = await appConfirm(
      context,
      message: t('هذا التكريم معطى لمشروع ثاني في نفس الفترة. تبي تنقله لهذا المشروع؟', 'This award belongs to another project in the same period. Move it to this project?'),
      confirmLabel: t('نقل التكريم', 'Move the award'),
    );
    if (!yes) return false;
    r = await orgCall(() => api.addHighlight(projectId, scope, awardKey: awardKey, note: note, replace: true), quiet: true);
  }
  if (!r.ok) {
    scFail(r);
    return false;
  }
  return true;
}

/// The «الواجهة» tab.
class ScFrontTab extends StatefulWidget {
  const ScFrontTab({super.key, required this.api, required this.home});

  final ScApi api;

  /// The facets (programs, year groups, years) and the settings (awards, `max_featured`).
  final ScHome home;

  @override
  State<ScFrontTab> createState() => ScFrontTabState();
}

class ScFrontTabState extends State<ScFrontTab> {
  String _kind = 'org';
  int? _programId;
  String? _levelKey;
  late int _year;
  List<ScHighlight> _items = const [];
  bool _loading = true;
  bool _failed = false;

  List<int> get _years {
    final ys = {...widget.home.years, scCurrentYear()}.toList()..sort();
    return ys.reversed.toList();
  }

  ScScope get scope => ScScope(scope: _kind, programId: _kind == 'program' ? _programId : null, levelKey: _kind == 'level' ? _levelKey : null, year: _year);

  /// A program / level shelf needs one chosen.
  bool get _ready => _kind == 'org' || (_kind == 'program' && _programId != null) || (_kind == 'level' && _levelKey != null);

  @override
  void initState() {
    super.initState();
    _year = _years.first;
    _load();
  }

  Future<void> _load() async {
    if (!_ready) {
      setState(() {
        _items = const [];
        _loading = false;
        _failed = false;
      });
      return;
    }
    setState(() => _loading = true);
    final r = await orgCall(() => widget.api.highlights(scope), quiet: true);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _failed = !r.ok;
      if (r.ok && r.data is List) _items = [for (final h in r.data as List) h as ScHighlight];
    });
    if (!r.ok) scFail(r);
  }

  void _pick({String? kind, int? programId, String? levelKey, int? year}) {
    setState(() {
      if (kind != null) _kind = kind;
      if (kind == 'program') _programId ??= widget.home.programs.where((p) => p.id != null).firstOrNull?.id;
      if (kind == 'level') _levelKey ??= widget.home.levels.firstOrNull?.key;
      if (programId != null) _programId = programId;
      if (levelKey != null) _levelKey = levelKey;
      if (year != null) _year = year;
    });
    _load();
  }

  Future<void> _reorder(int oldIndex, int newIndex) async {
    final list = [..._items];
    list.insert(newIndex, list.removeAt(oldIndex));
    setState(() => _items = list);
    final r = await orgCall(() => widget.api.orderHighlights(scope, [for (final h in list) h.id]), quiet: true);
    if (!r.ok) {
      scFail(r);
      await _load();
    }
  }

  Future<void> _remove(ScHighlight h) async {
    final yes = await appConfirm(context, message: t('تشيل «${h.card.title}» من الواجهة؟', 'Remove “${h.card.title}” from the front?'), danger: true, confirmLabel: t('إزالة', 'Remove'));
    if (!yes) return;
    final r = await orgCall(() => widget.api.removeHighlight(h.id), quiet: true);
    if (!r.ok) scFail(r);
    await _load();
  }

  /// The primary action of the page on this tab.
  Future<void> add() async {
    if (!_ready) return;
    final pick = await showAppSheet<ScAddPick>(
      context,
      (_) => ScAddHighlightSheet(api: widget.api, year: _year, awards: scAwardChoices(widget.home.settings), excluded: {for (final h in _items) h.card.id}),
    );
    if (pick == null || !mounted) return;
    final ok = await scAddHighlight(context, widget.api, pick.card.id, scope, awardKey: pick.awardKey, note: pick.note);
    if (ok) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final max = _kind == 'org' ? widget.home.settings.maxFeatured : null;
    final full = max != null && _items.length >= max;
    return ListView(padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.xxl), children: [
      ScScopeBar(
        kind: _kind,
        programs: widget.home.programs,
        levels: widget.home.levels,
        years: _years,
        programId: _programId,
        levelKey: _levelKey,
        year: _year,
        onKind: (k) => _pick(kind: k),
        onProgram: (v) => _pick(programId: v),
        onLevel: (v) => _pick(levelKey: v),
        onYear: (v) => _pick(year: v),
      ),
      if (_loading)
        const AppListSkeleton(items: 3)
      else if (!_ready)
        AppEmpty(icon: Icons.filter_alt_outlined, title: t('اختر النطاق أول', 'Choose a scope first'))
      else if (_failed && _items.isEmpty)
        AppEmpty(icon: Icons.cloud_off_rounded, title: t('ما قدرنا نحمّل الواجهة', 'Could not load the front'), actionLabel: t('إعادة المحاولة', 'Try again'), onAction: _load)
      else ...[
        ScHighlightsList(items: _items, max: max, onReorder: _reorder, onRemove: _remove, onAdd: add),
        if (_items.isNotEmpty) ...[
          AppSpace.gapMd,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(key: const ValueKey('sc.front.add'), label: t('أضف مشروعًا', 'Add a project'), icon: Icons.add_rounded, variant: AppButtonVariant.secondary, onPressed: full ? null : add),
          ),
        ],
      ],
    ]);
  }
}
