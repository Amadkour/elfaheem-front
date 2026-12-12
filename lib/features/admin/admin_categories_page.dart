// lib/features/admin/admin_categories_page.dart
//
// D-290: the categories list on the master-detail pattern, like the students and teachers lists: a row opens the
// connected detail (its courses, teachers and students), Edit and Delete sit on the row and inside the detail
// ([AdminCategoryManage], on every host of the panel).
library;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter_education_app/core/entities/entities_api.dart';
import 'package:flutter_education_app/core/entities/entity_models.dart' show CourseRow, EntityListQuery, EntitySummary;
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/edu/edu_catalog.dart';
import 'package:flutter_education_app/core/edu/edu_countries.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/master_detail/entity_detail_view.dart' show EntityDetailPart, EntityDetailView;
import 'package:flutter_education_app/design/master_detail/entity_panel.dart' show EntityPanelMode;
import 'package:flutter_education_app/design/master_detail/entity_panel_controller.dart';
import 'package:flutter_education_app/features/courses/course_list_card.dart' show courseSubjectIcon, courseSubjectKeyOf, courseToneKeyOf;
import 'package:flutter_education_app/design/master_detail/entity_specs.dart' show EntityThumb;
import 'package:flutter_education_app/design/master_detail/master_detail_scaffold.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import 'admin_bulk.dart';
import 'admin_common.dart' show t, toast;
import 'admin_filter_models.dart';
import 'admin_filters.dart';
import 'admin_models.dart';
import 'admin_page.dart';
import 'adm_kit.dart';
import 'sup/sup_kit.dart' show SupHeroButton;
import 'admin_providers.dart';
import 'admin_table_export.dart' show adminCategoriesExport, exportPagedList;
import 'package:flutter_education_app/design/app_kit.dart';

class AdminCategoriesPage extends StatelessWidget {
  const AdminCategoriesPage({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => AdminCategoriesProvider()..refresh(),
    child: const _View(),
  );
}

// ── premium filters ─────────────────────────────────────────────────────────

const _categorySort = SortSpec({
  'oldest': 'admin_sort_oldest',
  'newest': 'admin_sort_newest',
  'name_asc': 'admin_sort_name_asc',
  'name_desc': 'admin_sort_name_desc',
  'most_courses': 'admin_sort_most_courses',
  'most_teachers': 'md_p6_sort_most_teachers',
  'most_students': 'md_p6_sort_most_students',
});

const _categorySpecs = <FilterSpec>[
  FilterSpec.tri('has_courses', 'admin_filter_has_courses'),
  FilterSpec.choice('level', 'admin_filter_level', {
    'root': 'admin_filter_level_root',
    'sub': 'admin_filter_level_sub',
  }),
];

String _coursesText(int n) => countText(n,
    ar0: 'لا دورات', ar1: 'دورة واحدة', ar2: 'دورتان', arFew: '{n} دورات', arMany: '{n} دورة', en0: 'no courses', en1: '1 course', en: '{n} courses');

String _totalText(int n) => countText(n,
    ar0: 'لا أقسام', ar1: 'قسم واحد', ar2: 'قسمان', arFew: '{n} أقسام', arMany: '{n} قسمًا', en1: '1 category', en: '{n} categories');

EntityRef _refOf(AdminCategory c) =>
    EntityRef(EntityKind.category, c.id, label: c.nameAr, labelEn: c.nameEn, imageUrl: c.imageUrl);

class _View extends StatefulWidget {
  const _View();

  @override
  State<_View> createState() => _ViewState();
}

class _ViewState extends State<_View> {
  DateTime? _loadedAt;

  /// The detail panel of the list (D-290).
  final _panel = EntityPanelController(rowKind: EntityKind.category);

  /// The row drawn as selected: the panel's, kept here so the table redraws only when it changes.
  int? _selected;

  /// The panel stands open: the keyboard's row stays selected after it closes.
  bool _open = false;

  /// The panel's revision this list has seen: a change made in the detail reloads the rows behind it.
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    _panel.addListener(_panelChanged);
  }

  void _panelChanged() {
    if (_panel.revision != _revision) {
      _revision = _panel.revision;
      context.read<AdminCategoriesProvider>().refresh();
    }
    final id = _panel.selectedId;
    if (id == _selected && _panel.isOpen == _open) return;
    void apply() {
      if (!mounted) return;
      setState(() {
        _selected = _panel.selectedId;
        _open = _panel.isOpen;
      });
    }
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => apply());
    } else {
      apply();
    }
  }

  @override
  void dispose() {
    _panel.removeListener(_panelChanged);
    _panel.dispose();
    _layout.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    AdminRefreshScope.register(context, context.read<AdminCategoriesProvider>().refresh);
  }

  Future<void> _reload(AdminCategoriesProvider p) async {
    await p.refresh();
    if (mounted) setState(() => _loadedAt = DateTime.now());
  }

  /// The server's sort value -> the table column it belongs to.
  String? _sortKey(String? s) => switch (s) {
        'name_asc' || 'name_desc' => 'name',
        'most_courses' => 'courses',
        'most_teachers' => 'teachers',
        'most_students' => 'students',
        _ => null,
      };

  void _onSort(AdminCategoriesProvider p, String key, bool asc) {
    p.setSort(switch (key) {
      'name' => asc ? 'name_asc' : 'name_desc',
      _ => 'most_$key',
    });
  }

  /// A row's Edit: the open detail shows the new text too.
  Future<void> _edit(BuildContext context, AdminCategoriesProvider p, AdminCategory cat) async {
    await _form(context, p, existing: cat);
    final ref = _refOf(cat);
    EntitiesApi.instance.invalidate(ref);
    if (mounted && _panel.current == ref) _panel.reload();
  }

  Future<void> _deleteRow(BuildContext context, AdminCategoriesProvider p, AdminCategory cat) async {
    final gone = await _delete(context, p, cat);
    if (gone && mounted && _panel.current == _refOf(cat)) _panel.close();
  }

  /// The rows ticked in the table (bulk actions, D-290 phase 8).
  final Set<Object> _picked = {};

  List<AdminCategory> _pickedRows(List<AdminCategory> rows) => [
        for (final cat in rows)
          if (_picked.contains(cat.id)) cat,
      ];

  /// Deletes the picked categories no course uses (the server refuses the others, as the row's Delete explains); a
  /// category with sub-categories is refused by the server and counted as failed.
  Future<void> _bulkDelete(AdminCategoriesProvider p, List<AdminCategory> rows) async {
    final free = [for (final cat in rows) if (cat.coursesCount == 0) cat];
    if (free.isEmpty) {
      showAppNotice(t('كل الأقسام المحددة فيها دورات، انقل الدورات أولًا.',
          'Every selected category holds courses. Move them first.'), error: true);
      return;
    }
    if (!await confirmAdminBulk(context, 'delete'.tr, free.length, danger: true) || !mounted) return;
    await runAdminBulk([for (final cat in free) cat.id], (id) => ApiClient.instance.delete('/api/v1/admin/categories/$id'),
        refresh: p.refresh);
    for (final cat in free) {
      EntitiesApi.instance.invalidate(_refOf(cat));
    }
    if (!mounted) return;
    if (free.any((cat) => _panel.current == _refOf(cat))) _panel.close();
    setState(_picked.clear);
  }

  List<AdmBulkAction> _bulkActions(AdminCategoriesProvider p, List<AdminCategory> rows) {
    final picked = _pickedRows(rows);
    return [
      AdmBulkAction(label: 'delete'.tr, icon: Icons.delete_outline_rounded, onTap: () => _bulkDelete(p, picked)),
      AdmBulkAction(
        label: 'md_p8_export_selected'.tr,
        icon: Icons.file_download_outlined,
        onTap: () => showAppExportSheet(context, adminCategoriesExport([for (final cat in picked) cat.j])),
      ),
    ];
  }

  final _layout = AdmTableLayout('admin_categories');
  final _search = TextEditingController();

  /// The open category stands beside the list, not over it.
  bool _beside = true;

  List<AdmCol<AdminCategory>> _columns(AdminCategoriesProvider p) {
    Widget figure(BuildContext context, int n) => Text(appNumber(n), style: AppType.row(context));
    return [
      AdmCol(id: 'name', label: 'ad6_cat'.tr, flex: 4, sortable: true, cell: (_, cat) => _NameCell(cat)),
      AdmCol(
        id: 'description',
        label: 'description'.tr,
        flex: 4,
        whileOpen: false,
        phone: false,
        cell: (context, cat) => Text(cat.description.isEmpty ? '—' : cat.description,
            maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: context.colors.textMedium)),
      ),
      AdmCol(
        id: 'courses',
        label: 'md_stat_courses'.tr,
        sortable: true,
        beside: true,
        cell: (context, cat) => Text.rich(
          TextSpan(text: appNumber(cat.coursesCount), style: AppType.bodyStrong(context), children: [
            TextSpan(text: ' ${'ad6_cat_course'.tr}', style: AppType.meta(context)),
          ]),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      AdmCol(id: 'teachers', label: 'md_stat_teachers'.tr, sortable: true, whileOpen: false, phone: false, cell: (c, cat) => figure(c, cat.teachersCount)),
      AdmCol(id: 'students', label: 'md_stat_students'.tr, sortable: true, whileOpen: false, phone: false, cell: (c, cat) => figure(c, cat.studentsCount)),
      AdmCol(
        label: '',
        width: AppTouch.min + AppSpace.md,
        phone: false,
        whileOpen: false,
        cell: (context, cat) => AdmRowMenu(items: [
          AdmMenuItem(icon: Icons.edit_rounded, label: 'btn_edit'.tr, onTap: () => _edit(this.context, p, cat)),
          AdmMenuItem(icon: Icons.delete_outline_rounded, label: 'delete'.tr, onTap: () => _deleteRow(this.context, p, cat)),
        ]),
      ),
    ];
  }

  /// The open category: its own edit form, its courses, teachers and students, and the danger zone. A link followed
  /// from it opens the standard detail.
  Widget? _detail(BuildContext context, EntityRef ref, ScrollController? scroll) {
    if (ref.kind != EntityKind.category || _panel.index != 0) return null;
    final p = this.context.read<AdminCategoriesProvider>();
    final cat = p.items.where((x) => x.id == ref.id).firstOrNull;
    if (cat == null) return null;
    return _CategoryPanel(
      key: ValueKey('md.category.panel.${cat.id}'),
      cat: cat,
      panel: _panel,
      scroll: scroll,
      provider: p,
      onDelete: () => _deleteRow(this.context, p, cat),
    );
  }

  @override
  Widget build(BuildContext context) {
    context.watch<LangProvider>();
    final p = context.watch<AdminCategoriesProvider>();
    final items = p.items;
    _panel.siblings = [for (final cat in items) _refOf(cat)]; // previous / next and the keyboard walk these rows

    final Widget rows;
    if (p.error != null && p.rows.isEmpty) {
      rows = AppErrorState(message: p.error, onRetry: p.refresh);
    } else if (!p.loaded) {
      rows = const AppListSkeleton(items: 6);
    } else if (items.isEmpty) {
      rows = p.hasActiveQuery
          ? AppEmpty(
              icon: Icons.search_off_rounded,
              title: 'admin_filter_no_results'.tr,
              actionLabel: 'ds_clear_filters'.tr,
              onAction: () {
                _search.clear();
                p.clearAll();
              },
            )
          : AppEmpty(icon: Icons.category_rounded, title: 'admin_no_categories_yet'.tr);
    } else {
      rows = AdmTable<AdminCategory>(
        layout: _layout,
        rows: items,
        rowId: (cat) => cat.id,
        columns: _columns(p),
        open: _open && _beside,
        selected: (cat) => cat.id == _selected,
        picked: _picked,
        onPicked: (s) => setState(() => _picked
          ..clear()
          ..addAll(s)),
        onHover: (cat) => EntitiesApi.instance.prefetch(_refOf(cat)),
        onTap: (cat) => _panel.open(_refOf(cat)),
        sort: _sortKey(p.sort),
        ascending: p.sort == 'name_asc',
        onSort: (k, asc) => _onSort(p, k, asc),
      );
    }

    final used = p.adv['has_courses'] == true;
    final card = AdmListCard(children: [
      AdmToolbar(
        search: AppSearchField(hint: 'admin_search_categories'.tr, controller: _search, onChanged: p.setSearch),
        trailing: [
          AdmFiltersChip(
            key: const ValueKey('categories_used'),
            label: 'a2k_cat_stat_used'.tr,
            count: used ? 1 : 0,
            onTap: () => p.setAdv('has_courses', used ? null : true),
          ),
          if (MediaQuery.sizeOf(context).width >= AppWidth.phoneMax)
            AdmFiltersChip(
              label: 'md_p5_export'.tr,
              count: 0,
              icon: Icons.file_download_outlined,
              onTap: () => p.rows.isEmpty ? null : exportPagedList(context, p, adminCategoriesExport),
            ),
        ],
        menu: AdmTableMenu(
          layout: _layout,
          columns: [for (final x in _columns(p).skip(1)) if (x.id != null) (x.id!, x.label)],
          items: [
            AdmMenuItem(
              icon: Icons.tune_rounded,
              label: 'a2h2_filters'.tr,
              onTap: () => showAdminFilterSheet(context, host: p, specs: _categorySpecs, sort: _categorySort),
            ),
            AdmMenuItem(
              icon: Icons.ios_share_rounded,
              label: 'md_p5_export'.tr,
              onTap: p.rows.isEmpty ? null : () => exportPagedList(context, p, adminCategoriesExport),
            ),
          ],
        ),
      ),
      AdminActiveFilterChips(host: p, specs: _categorySpecs, sort: _categorySort, quickKeys: const {'has_courses'}),
      if (_picked.isNotEmpty) AdmBulkBar(count: _picked.length, onClear: () => setState(_picked.clear), actions: _bulkActions(p, items)),
      rows,
      if (p.loaded && p.pages > 1) AdmPager(page: p.page, pages: p.pages, total: p.total, size: p.pageSize, onPage: p.goToPage),
    ]);

    // the whole list's figures: the server's `totals` when it sends them, else summed while every row is loaded
    final totals = p.extra['totals'] is Map ? p.extra['totals'] as Map : const {};
    final whole = p.allLoaded && !p.hasActiveQuery && items.isNotEmpty;
    int? total(String key, [int Function(AdminCategory c)? of]) =>
        (totals[key] as num?)?.toInt() ?? (whole && of != null ? items.fold<int>(0, (n, c) => n + of(c)) : null);
    final courses = total('courses', (c) => c.coursesCount);
    final withCourses = total('used', (c) => c.coursesCount > 0 ? 1 : 0);
    final teachers = total('teachers'), students = total('students');
    final count = (totals['categories'] as num?)?.toInt() ?? (p.hasActiveQuery ? null : p.total);

    Widget page(Widget? pane) => AdmPage(
          kicker: 'categories'.tr,
          title: 'categories'.tr,
          width: AppWidth.full,
          ride: true,
          headline: !p.loaded || count == null
              ? 'categories'.tr
              : courses == null
                  ? _totalText(count)
                  : 'ad6_cat_head'.tr.replaceAll('{a}', _totalText(count)).replaceAll('{b}', _coursesText(courses)),
          subtitle: 'a1_cats_line'.tr,
          stats: !p.loaded || count == null
              ? const []
              : [
                  AppHeroStat(value: appNumber(count), label: 'ad6_cat_n'.tr),
                  if (withCourses != null) AppHeroStat(value: appNumber(withCourses), label: 'a2k_cat_stat_used'.tr),
                  if (teachers != null)
                    AppHeroStat(value: appNumber(teachers), label: 'ad6_cat_teacher'.tr)
                  else if (courses != null)
                    AppHeroStat(value: appNumber(courses), label: 'a2k_cat_stat_courses'.tr),
                  if (students != null) AppHeroStat(value: appNumber(students), label: 'ad6_cat_student'.tr),
                ],
          icon: Icons.category_rounded,
          onRefresh: p.isLoading ? null : () => _reload(p),
          updatedAt: _loadedAt,
          actions: [SupHeroButton(hot: true, label: 'admin_add_category'.tr, icon: Icons.add_rounded, onTap: () => _form(context, p))],
          body: AdmSplit(fill: true, pane: pane, children: (context, split) => [card]),
        );
    // no `?open=`: this page is pushed from the services hub and has no URL of its own; a shared detail is `/view/…`
    return LayoutBuilder(builder: (context, box) {
      _beside = MasterDetailScaffold.modeFor(box.maxWidth) == EntityPanelMode.inline;
      return MasterDetailScaffold(
        controller: _panel,
        pageBuilder: (context, pane) => page(pane),
        rootLabel: 'categories'.tr,
        detailBuilder: _detail,
      );
    });
  }
}

/// A category's mark: its subject's glyph on its subject's tint.
class _CatGlyph extends StatelessWidget {
  const _CatGlyph(this.cat, {this.size = AppTouch.min - AppSpace.sm});

  final AdminCategory cat;
  final double size;

  @override
  Widget build(BuildContext context) {
    if ((cat.imageUrl ?? '').isNotEmpty) return EntityThumb(_refOf(cat), size: size);
    final key = courseSubjectKeyOf('${cat.nameAr} ${cat.nameEn}');
    return AdmGlyph(courseSubjectIcon(key), context.colors.kit.subject(courseToneKeyOf(key, seed: cat.nameAr + cat.nameEn)).tone, size: size);
  }
}

class _NameCell extends StatelessWidget {
  const _NameCell(this.cat);

  final AdminCategory cat;

  @override
  Widget build(BuildContext context) {
    // the name in the app language first, the other language under it, each in its own direction
    final english = AppConfig.lang == 'en';
    return Row(children: [
      _CatGlyph(cat),
      AppSpace.gapSm,
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(cat.display, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
          if (cat.nameEn.isNotEmpty && cat.nameAr.isNotEmpty)
            Text(english ? cat.nameAr : cat.nameEn,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: english ? TextDirection.rtl : TextDirection.ltr,
                style: AppType.meta(context)),
        ]),
      ),
    ]);
  }
}

/// The open category beside the list.
class _CategoryPanel extends StatefulWidget {
  const _CategoryPanel({super.key, required this.cat, required this.panel, required this.provider, required this.onDelete, this.scroll});

  final AdminCategory cat;
  final EntityPanelController panel;
  final AdminCategoriesProvider provider;
  final ScrollController? scroll;
  final VoidCallback onDelete;

  @override
  State<_CategoryPanel> createState() => _CategoryPanelState();
}

class _CategoryPanelState extends State<_CategoryPanel> {
  late final _ar = TextEditingController(text: widget.cat.nameAr);
  late final _en = TextEditingController(text: widget.cat.nameEn);
  late final _desc = TextEditingController(text: widget.cat.description);
  bool _busy = false;

  /// The courses with most students; null while they load.
  List<CourseRow>? _top;

  /// Every course, teacher and student of the category, with search and filters, instead of the short list.
  late bool _all = PageStorage.maybeOf(context)?.readState(context, identifier: _allId) == true;
  String get _allId => 'md.category.all.${widget.cat.id}';

  @override
  void initState() {
    super.initState();
    EntitiesApi.instance
        .page(_refOf(widget.cat), 'courses', query: const EntityListQuery(size: 4))
        .then<void>((p) => mounted ? setState(() => _top = [for (final r in p.items) if (r is CourseRow) r]) : null)
        .catchError((Object _) => mounted ? setState(() => _top = const []) : null);
  }

  void _showAll(bool v) {
    PageStorage.maybeOf(context)?.writeState(context, v, identifier: _allId);
    setState(() => _all = v);
  }

  Widget _courseLine(BuildContext context, CourseRow r, bool last) => InkWell(
        onTap: () => widget.panel.push(r.course.ref),
        child: AdmListLine(
          title: r.course.ref.name,
          line: [
            ?r.course.teacher?.name,
            countText(r.students, ar0: 'لا طلاب', ar1: 'طالب واحد', ar2: 'طالبان', arFew: '{n} طلاب', arMany: '{n} طالبًا', en0: 'no students', en1: '1 student', en: '{n} students'),
          ].join('، '),
          leading: AdmBook(seed: r.course.ref.id, url: r.course.ref.imageUrl, height: AppTouch.min - AppSpace.sm),
          last: last,
        ),
      );

  @override
  void dispose() {
    _ar.dispose();
    _en.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final body = _categoryBody(_ar, _en, _desc);
    if (_busy || body == null) return;
    setState(() => _busy = true);
    final ok = await widget.provider.save(id: widget.cat.id, body: body);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return;
    final ref = _refOf(widget.cat);
    EntitiesApi.instance.invalidate(ref);
    if (widget.panel.current == ref) widget.panel.reload();
  }

  @override
  Widget build(BuildContext context) {
    final cat = widget.cat;
    final panel = widget.panel;
    final used = cat.coursesCount > 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AdmPaneHead(
        leading: _CatGlyph(cat, size: AppDashSize.ringSm - AppSpace.xxs),
        title: cat.display,
        subtitle: [
          _coursesText(cat.coursesCount),
          countText(cat.teachersCount,
              ar0: 'لا معلمين', ar1: 'معلّم واحد', ar2: 'معلّمان', arFew: '{n} معلّمين', arMany: '{n} معلّمًا', en0: 'no teachers', en1: '1 teacher', en: '{n} teachers'),
          countText(cat.studentsCount,
              ar0: 'لا طلاب', ar1: 'طالب واحد', ar2: 'طالبان', arFew: '{n} طلاب', arMany: '{n} طالبًا', en0: 'no students', en1: '1 student', en: '{n} students'),
        ].join('، '),
        onPrevious: panel.hasPrevious ? panel.previous : null,
        onNext: panel.hasNext ? panel.next : null,
        onClose: panel.close,
        closeKey: const ValueKey('md.close'),
      ),
      Expanded(
        child: EntityDetailView(
          key: ValueKey('md.category.body.${cat.id}'),
          entity: _refOf(cat),
          controller: panel,
          scrollController: widget.scroll,
          parts: _all ? const {EntityDetailPart.sections} : const {},
          padding: const EdgeInsets.all(AppSpace.ml),
          lead: [
            AdmSecHeading(title: 'admin_edit_category'.tr),
            const SizedBox(height: AppSpace.sm),
            LayoutBuilder(builder: (context, box) {
              final ar = AppField(controller: _ar, label: 'admin_arabic_name'.tr);
              final en = AppField(controller: _en, label: 'admin_english_name'.tr, ltr: true);
              if (box.maxWidth < AppWidth.control) return Column(children: [ar, en]);
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: ar), AppSpace.gapSm, Expanded(child: en)]);
            }),
            AppField(controller: _desc, label: 'description'.tr, maxLines: 3),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.primary(
                key: const ValueKey('md.category_save'),
                label: 'ad6_save_edit'.tr,
                size: AppButtonSize.sm,
                busy: _busy,
                onPressed: _busy ? null : _save,
              ),
            ),
            const SizedBox(height: AppSpace.md),
            AdmSecHeading(title: 'ad6_cat_top'.tr, note: _coursesText(cat.coursesCount)),
            if (!_all) ...[
              if (_top == null)
                const AppListSkeleton(items: 2, padding: EdgeInsets.zero)
              else
                for (var i = 0; i < _top!.length; i++) _courseLine(context, _top![i], i == _top!.length - 1),
            ],
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AdmLink(key: const ValueKey('md.category_all'), label: (_all ? 'ad6_short_list' : 'ad6_cat_all').tr, onTap: () => _showAll(!_all)),
            ),
          ],
          tail: [
            const SizedBox(height: AppSpace.md),
            AdmDangerZone(
              title: 'ad6_cat_delete'.tr,
              line: used
                  ? 'ad6_cat_delete_used'.tr.replaceAll('{n}', _coursesText(cat.coursesCount))
                  : 'ad6_cat_delete_free'.tr,
              actions: [
                AppButton.danger(
                  key: const ValueKey('md.category_delete'),
                  dangerOutline: true,
                  label: 'delete'.tr,
                  icon: Icons.delete_outline_rounded,
                  size: AppButtonSize.sm,
                  onPressed: used ? null : widget.onDelete,
                ),
              ],
            ),
          ],
        ),
      ),
    ]);
  }
}

/// What a category's form sends; null (and a notice) without a name.
Map<String, dynamic>? _categoryBody(TextEditingController ar, TextEditingController en, TextEditingController desc) {
  String? v(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
  if (v(ar) == null && v(en) == null) {
    toast('admin_enter_a_category_name'.tr, error: true);
    return null;
  }
  return {'name_ar': v(ar), 'name_en': v(en), 'description': v(desc)};
}

/// Deletes [cat] after asking; true when it is gone. [subcategories]: known to the detail; the list only learns it from
/// the server's refusal.
Future<bool> _delete(BuildContext context, AdminCategoriesProvider p, AdminCategory cat, {int subcategories = 0}) async {
  final name = cat.display;
  if (cat.coursesCount > 0) {
    // the server refuses (409) while courses use the category: say why instead of a generic confirm
    showAppNotice(
      t('في «$name» ${_coursesText(cat.coursesCount)}، انقل الدورات إلى قسم آخر أولًا ثم احذفه.',
          '"$name" holds ${_coursesText(cat.coursesCount)}. Move them to another category first, then delete it.'),
      error: true,
    );
    return false;
  }
  if (subcategories > 0) {
    showAppNotice(
      t('في «$name» أقسام فرعية، انقلها أو احذفها أولًا.',
          '"$name" has sub-categories. Move or delete them first.'),
      error: true,
    );
    return false;
  }
  final ok = await appConfirm(
    context,
    message: t('حذف القسم «$name»؟', 'Delete the category "$name"?'),
    danger: true,
  );
  return ok && await p.remove(cat.id);
}

Future<void> _form(BuildContext context, AdminCategoriesProvider p, {AdminCategory? existing}) =>
    showAppSheet(context, (ctx) => _CategoryForm(provider: p, existing: existing));

/// The Edit and Delete of a category's detail for an admin.
class AdminCategoryManage extends StatefulWidget {
  const AdminCategoryManage({super.key, required this.summary, this.onChanged, this.onRemoved});

  final EntitySummary summary;
  final VoidCallback? onChanged;
  final VoidCallback? onRemoved;

  @override
  State<AdminCategoryManage> createState() => _AdminCategoryManageState();
}

class _AdminCategoryManageState extends State<AdminCategoryManage> {
  final _p = AdminCategoriesProvider(reloads: false);

  @override
  void dispose() {
    _p.dispose();
    super.dispose();
  }

  AdminCategory get _cat {
    final s = widget.summary;
    return AdminCategory({
      'id': s.id,
      'name_ar': s.text('name_ar'),
      'name_en': s.text('name_en'),
      'description': s.text('description'),
      'courses_count': s.stat('courses') ?? 0,
    });
  }

  Future<void> _edit() async {
    final saved = await showAppSheet<bool>(context, (ctx) => _CategoryForm(provider: _p, existing: _cat));
    if (saved == true) widget.onChanged?.call();
  }

  Future<void> _remove() async {
    if (await _delete(context, _p, _cat, subcategories: widget.summary.children.length)) widget.onRemoved?.call();
  }

  @override
  Widget build(BuildContext context) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        AppButton.tonal(
          key: const ValueKey('md.category_edit'),
          label: t('تعديل', 'Edit'),
          icon: Icons.edit_rounded,
          size: AppButtonSize.sm,
          onPressed: _edit,
        ),
        AppButton.danger(
          key: const ValueKey('md.category_delete'),
          dangerOutline: true,
          label: 'delete'.tr,
          icon: Icons.delete_outline_rounded,
          size: AppButtonSize.sm,
          onPressed: _remove,
        ),
      ]);
}

/// The sheet content owns its controllers, so they are disposed only when the
/// sheet is really removed from the tree (after the close animation) — not
/// while the TextFields are still on screen.
class _CategoryForm extends StatefulWidget {
  const _CategoryForm({required this.provider, this.existing});

  final AdminCategoriesProvider provider;
  final AdminCategory? existing;

  @override
  State<_CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends State<_CategoryForm> {
  late final ar = TextEditingController(text: widget.existing?.nameAr);
  late final en = TextEditingController(text: widget.existing?.nameEn);
  late final desc = TextEditingController(text: widget.existing?.description);
  bool busy = false;

  /// The stages this field is offered to at sign-up (D-2230); empty = every stage. The ids are the edu catalog's.
  late final Set<int> _stageIds = {
    for (final x in (widget.existing?.j['stage_ids'] is List ? widget.existing!.j['stage_ids'] as List : const []))
      if (x is num) x.toInt(),
  };
  List<({String country, List<EduStage> stages})> _catalog = const [];

  @override
  void initState() {
    super.initState();
    _loadStages();
  }

  Future<void> _loadStages() async {
    try {
      final out = <({String country, List<EduStage> stages})>[];
      for (final c in await EduCountries.load()) {
        final cat = await EduCatalog.instance.load(c.code);
        if (cat != null && cat.stages.isNotEmpty) out.add((country: c.name, stages: cat.stages));
      }
      if (mounted) setState(() => _catalog = out);
    } catch (_) {}
  }

  @override
  void dispose() {
    ar.dispose();
    en.dispose();
    desc.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final body = _categoryBody(ar, en, desc);
    if (busy || body == null) return;
    setState(() => busy = true);
    final ok = await widget.provider.save(id: widget.existing?.id, body: {
      ...body,
      // [] = offered at every stage; a list = only those
      'stage_ids': _stageIds.toList()..sort(),
    });
    if (mounted) {
      setState(() => busy = false);
      if (ok) Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext ctx) {
    final existing = widget.existing;
    return AppSheetContent(
      title: existing == null ? 'admin_add_category'.tr : 'admin_edit_category'.tr,
      children: [
        AppField(controller: ar, label: 'admin_arabic_name'.tr),
        AppField(controller: en, label: 'admin_english_name'.tr, ltr: true),
        AppField(controller: desc, label: 'description'.tr, maxLines: 3),
        if (_catalog.isNotEmpty) ...[
          AppFieldLabel('admin_cat_stages'.tr),
          Text('admin_cat_stages_hint'.tr, style: AppType.meta(ctx)),
          for (final g in _catalog) ...[
            if (_catalog.length > 1) Text(g.country, style: AppType.label(ctx)),
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              for (final st in g.stages)
                AppChip(
                  key: ValueKey('cat.stage.${st.id}'),
                  label: st.name,
                  selected: _stageIds.contains(st.id),
                  onTap: () => setState(() => _stageIds.contains(st.id) ? _stageIds.remove(st.id) : _stageIds.add(st.id)),
                ),
            ]),
          ],
        ],
        AppButton.primary(label: 'save'.tr, busy: busy, expand: true, onPressed: busy ? null : _save),
      ],
    );
  }
}
