// lib/features/admin/admin_courses_page.dart — all courses: the table, the connected detail, full control.
//
// D-290: the list is a MasterDetailScaffold over AppDataTable (server-side search, filters, sort and numbered pages; a
// card per course on a phone). A row opens the course's detail panel; its category and teacher are links. The panel's
// quick actions and the row's menu are every action the old sheet had: Edit, Publish, Mark completed and Move to
// trash directly; Manage opens the sheet below for what needs a form (per-course payment provider, allowed methods
// and platform fee, private access code, resubscribe, the plans and income in full, recent payments, exams).
library;

import 'dart:math' show Random;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_number_field.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter_education_app/design/app_switch.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/entities/entities_api.dart';
import 'package:flutter_education_app/core/entities/entity_models.dart' show EntitySummary, EnrollmentRow, EntityListQuery;
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_badges.dart';
import 'package:flutter_education_app/design/app_bidi.dart' show ltrIsolate;
import 'package:flutter_education_app/design/app_buttons.dart';
import 'package:flutter_education_app/design/app_data_table.dart';
import 'package:flutter_education_app/design/app_pagination.dart';
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/design/master_detail/entity_chip.dart';
import 'package:flutter_education_app/design/master_detail/entity_detail_view.dart'
    show EntityDetailPart, EntityDetailView, EntityPanelAction;
import 'package:flutter_education_app/design/master_detail/entity_panel_controller.dart';
import 'package:flutter_education_app/design/master_detail/entity_specs.dart'
    show EntityProgress, EntityThumb, mdCourseStatusLabel, mdPercent, mdStudents;
import 'package:flutter_education_app/design/master_detail/master_detail_scaffold.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/features/courses/course_price_tag.dart' show coursePriceLabel;
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrencyX;
import 'admin_common.dart';
import 'admin_filter_models.dart';
import 'admin_filters.dart';
import 'admin_labels.dart';
import 'admin_page.dart';
import 'governance/gov_api.dart' show GovApi, kPublishQueueKey;
import 'governance/publish_queue_page.dart' show AdminPublishQueuePage;
import 'adm_kit.dart' show admRole;
import 'sup/sup_kit.dart';
import 'admin_table_export.dart' show adminCoursesExport, exportPagedList;
import 'admin_bulk.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_table_export.dart' show showAppExportSheet;
import 'admin_models.dart';
import 'admin_providers.dart';
import 'package:flutter_education_app/design/app_kit.dart'
    show AppCard, AppDashSize, AppEmpty, AppField, AppFieldLabel, AppHeroStat, AppListSkeleton, AppPicker, AppTabItem, AppTabs, AppUnderlineTabs, AppWidth;
import 'package:flutter_education_app/features/exams/exam_review_screen.dart' show EngineReviewSection;
import 'package:flutter_education_app/core/display/app_fonts.dart';
import 'package:flutter_education_app/design/app_side_sheet.dart' show AppSheetMode;

class AdminCoursesPage extends StatelessWidget {
  const AdminCoursesPage({super.key, this.embedded = false, this.autoAdd = false});

  final bool embedded;

  /// Opens the new-course form as the page opens (the home's "Add a course" shortcut).
  final bool autoAdd;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => AdminCoursesProvider()..refresh(),
    child: _CoursesView(embedded: embedded, autoAdd: autoAdd),
  );
}

// ── premium filters ─────────────────────────────────────────────────────────

const _courseSort = SortSpec({
  'newest': 'admin_sort_newest',
  'oldest': 'admin_sort_oldest',
  'name_asc': 'admin_sort_name_asc',
  'name_desc': 'admin_sort_name_desc',
  'price_asc': 'admin_sort_price_asc',
  'price_desc': 'admin_sort_price_desc',
  'students_desc': 'md_sort_students_desc',
  'students_asc': 'md_p5_sort_students_asc',
  'rating_desc': 'md_sort_rating_desc',
  'rating_asc': 'md_p5_sort_rating_asc',
  'completion_desc': 'md_p5_sort_completion_desc',
  'completion_asc': 'md_p5_sort_completion_asc',
});

const _courseSpecs = <FilterSpec>[
  FilterSpec.tri('published', 'admin_filter_publish_state', yesKey: 'published', noKey: 'status_draft'),
  FilterSpec.choice('status', 'admin_filter_status', {
    'in_progress': 'admin_in_progress',
    'completed': 'completed',
  }),
  FilterSpec.lookup('teacher_id', 'admin_filter_teacher', 'teachers'),
  FilterSpec.lookup('category_id', 'admin_filter_category', 'categories'),
  FilterSpec.remoteChoice('type', 'admin_filter_course_type', 'course_types'),
  FilterSpec.remoteChoice('currency', 'admin_filter_currency', 'currencies'),
  FilterSpec.numberRange('price_min', 'price_max', 'admin_filter_price'),
  FilterSpec.tri('is_private', 'admin_filter_private'),
  FilterSpec.tri('discount_active', 'admin_filter_discount'),
  FilterSpec.tri('has_students', 'admin_filter_has_students'),
  FilterSpec.tri('has_pending_payments', 'admin_filter_pending_payments'),
  FilterSpec.dateRange('created_from', 'created_to', 'admin_filter_created'),
];

/// The table column of the server's sort value, and back.
const _sortOfColumn = {
  'title': ('name_asc', 'name_desc'),
  'students': ('students_asc', 'students_desc'),
  'completion': ('completion_asc', 'completion_desc'),
  'rating': ('rating_asc', 'rating_desc'),
  'price': ('price_asc', 'price_desc'),
  'created': ('oldest', 'newest'),
};

/// Columns whose first tap shows the largest first (the question is "which course leads?").
const _largestFirst = {'students', 'completion', 'rating', 'created'};

EntityRef _refOf(AdminCourse c) => EntityRef(EntityKind.course, c.id,
    label: asStrOrNull(c.j['name_ar']), labelEn: asStrOrNull(c.j['name_en']) ?? c.name, imageUrl: c.imageUrl);

/// The course's name in the app language.
String _nameOf(AdminCourse c) {
  final n = _refOf(c).name;
  return n.isEmpty ? '#${c.id}' : n;
}


String _priceOf(AdminCourse c) => coursePriceLabel(AppCurrencyX.fromCode(c.currency), c.finalPrice);

String? _typeOf(AdminCourse c) => switch (c.type.toLowerCase()) {
      'recorded' => 'session_type_recorded'.tr,
      'live' => 'session_type_live'.tr,
      'both' => 'session_type_both'.tr,
      _ => null,
    };


/// The line under a course's name: its type and what deserves a look.
String _factsOf(AdminCourse c) => [
      ?_categoryRef(c)?.name,
      ?_typeOf(c),
      if (c.discountActive) ltrIsolate('-${c.discountPercentage.toStringAsFixed(0)}%'),
    ].join('، ');

/// The badges of a row (the reference's status column): the state, then private, pending payments and finished.
List<(String, AppTone)> _badgesOf(AdminCourse c) => [
      if (c.archived)
        (mdCourseStatusLabel('archived'), AppTone.danger)
      else if (!c.isPublished)
        (mdCourseStatusLabel('draft'), AppTone.neutral)
      else
        (mdCourseStatusLabel('published'), AppTone.success),
      if (c.isPrivate) ('a2h2_private'.tr, AppTone.brand),
      if (c.pendingPayments > 0) (_pendingText(c.pendingPayments), AppTone.warning),
      if (c.status == 'completed') ('a2h2_completed'.tr, AppTone.neutral),
    ];

/// How many payments wait (the badge keeps the count the old status line carried).
String _pendingText(int n) => countText(n,
    ar1: 'دفعة معلقة', ar2: 'دفعتان معلقتان', arFew: '{n} دفعات معلقة', arMany: '{n} دفعة معلقة',
    en1: '1 pending payment', en: '{n} pending payments');

/// The badges in a wrap.
Widget _badges(AdminCourse c) => Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
      for (final (label, tone) in _badgesOf(c)) AppStatusBadge(label: label, tone: tone, dense: true),
    ]);

class _CoursesView extends StatefulWidget {
  const _CoursesView({required this.embedded, this.autoAdd = false});

  final bool embedded;
  final bool autoAdd;

  @override
  State<_CoursesView> createState() => _CoursesViewState();
}

class _CoursesViewState extends State<_CoursesView> {
  /// The detail panel of the list (D-290).
  final EntityPanelController _panel = EntityPanelController(rowKind: EntityKind.course);
  final TextEditingController _search = TextEditingController();

  /// The row drawn as selected: the panel's, kept here so the table redraws only when it changes.
  int? _selected;

  /// The rows ticked in the table (bulk actions, D-290 phase 8).
  final Set<Object> _picked = {};

  /// The hero's figures (published, drafts, finished, waiting to publish): each a one-row count of the list.
  final Map<String, int> _counts = {};

  Future<void> _loadCounts() async {
    Future<int?> total(Map<String, dynamic> q) async {
      try {
        final r = await ApiClient.instance.get('/api/v1/admin/courses', queryParams: {...q, 'page': 1, 'size': 1});
        return r is Map ? asInt(r['total']) : null;
      } catch (_) {
        return null;
      }
    }

    final queue = !AppConfig.disableList.contains(kPublishQueueKey);
    final got = await Future.wait([
      total({'published': true}),
      total({'published': false}),
      total({'status': 'completed'}),
      if (queue)
        GovApi().queue(size: 1).then<int?>((p) => p.total).catchError((_) => null),
    ]);
    if (!mounted) return;
    setState(() {
      const keys = ['published', 'draft', 'completed', 'review'];
      for (var i = 0; i < got.length; i++) {
        final v = got[i];
        if (v != null) _counts[keys[i]] = v;
      }
    });
  }

  Future<void> _reload() async {
    await Future.wait([_p.reloadPage(), _loadCounts()]);
  }

  List<AdminCourse> _pickedRows(List<AdminCourse> rows) => [
        for (final c in rows)
          if (_picked.contains(c.id)) c,
      ];

  Future<void> _bulkPublish(List<AdminCourse> rows, bool published) async {
    final label = (published ? 'publish_exam' : 'admin_unpublish').tr;
    if (!await confirmAdminBulk(context, label, rows.length, danger: !published) || !mounted) return;
    await runAdminBulk([for (final c in rows) c.id],
        (id) => ApiClient.instance.put('/api/v1/admin/courses/$id', body: {'is_published': published}),
        refresh: _p.reloadPage);
    for (final c in rows) {
      EntitiesApi.instance.invalidate(_refOf(c));
    }
    if (mounted) setState(_picked.clear);
  }

  List<Widget> _bulkActions(List<AdminCourse> rows) {
    final picked = _pickedRows(rows);
    return [
      adminBulkButton('publish_exam'.tr, Icons.visibility_rounded, () => _bulkPublish(picked, true)),
      adminBulkButton('admin_unpublish'.tr, Icons.visibility_off_rounded, () => _bulkPublish(picked, false)),
      adminBulkButton('md_p8_export_selected'.tr, Icons.file_download_outlined,
          () => showAppExportSheet(context, adminCoursesExport([for (final c in picked) c.j]))),
    ];
  }

  AdminCoursesProvider get _p => context.read<AdminCoursesProvider>();

  @override
  void initState() {
    super.initState();
    _panel.addListener(_panelChanged);
    _loadCounts();
    if (widget.autoAdd) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openCourseForm(context, context.read<AdminCoursesProvider>());
      });
    }
  }

  void _panelChanged() {
    final id = _panel.selectedId;
    if (id == _selected) return;
    void apply() {
      if (mounted) setState(() => _selected = _panel.selectedId);
    }
    // `?open=` opens the panel while the list is being built: redraw after that frame.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => apply());
    } else {
      apply();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // the shell's Refresh reloads the page on screen: filters, search text and the page stay
    AdminRefreshScope.register(context, context.read<AdminCoursesProvider>().reloadPage);
  }

  @override
  void dispose() {
    _panel.removeListener(_panelChanged);
    _panel.dispose();
    _search.dispose();
    super.dispose();
  }

  // ── actions (the row's menu, the panel's quick actions and the Manage sheet share them) ─────────────────────────

  /// A course changed: the detail shows it again.
  void _changed(int id) {
    final ref = EntityRef(EntityKind.course, id);
    EntitiesApi.instance.invalidate(ref);
    if (mounted && _panel.current == ref) _panel.reload();
  }

  Future<void> _manage(int id) async {
    final p = _p;
    final exit = await showAdminSheet<_ManageExit>(
      context,
      (ctx) => ChangeNotifierProvider.value(value: p, child: _CourseDetail(id: id)),
    );
    _changed(id);
    if (!mounted) return;
    switch (exit) {
      case _ManageExit.edit:
        await _edit(id);
      case _ManageExit.trashed:
        _closeIfOpen(id);
      case _ManageExit.done:
      case null:
        break;
    }
  }

  Future<void> _edit(int id) async {
    final p = _p;
    final course = await p.detail(id);
    if (course == null || !mounted) return;
    await _openCourseForm(context, p, existing: course);
    _changed(id);
  }

  Future<void> _setPublished(int id, bool published) async {
    if (await _p.update(id, {'is_published': published})) _changed(id);
  }

  Future<void> _setCompleted(int id, bool completed) async {
    if (await _p.update(id, {'status': completed ? 'completed' : 'in_progress'})) _changed(id);
  }

  Future<void> _trash(int id) async {
    final p = _p;
    final ok = await confirm(
      context,
      message: 'course_trash_confirm'.tr,
      danger: true,
      confirmLabel: 'course_move_to_trash'.tr,
    );
    if (!ok) return;
    if (await p.remove(id, force: true)) _closeIfOpen(id);
  }

  /// The side panel's course (the Manage sheet's content) closed or changed something.
  Future<void> _panelExit(int id, _ManageExit exit) async {
    switch (exit) {
      case _ManageExit.edit:
        await _edit(id);
      case _ManageExit.trashed:
        _closeIfOpen(id);
      case _ManageExit.done:
        _changed(id);
    }
  }

  /// Wide screens draw the course's own detail in the side panel / overlay (reference AdmCourses 022 – 024: the head,
  /// Edit and Publish, then Overview · Students · Management); a course reached from another entity keeps the
  /// standard detail, and so does the phone's sheet.
  Widget? _detail(BuildContext context, EntityRef ref, ScrollController? scroll) {
    if (ref.kind != EntityKind.course || _panel.index != 0) return null;
    return ChangeNotifierProvider.value(
      value: _p,
      child: _CourseDetail(
        key: ValueKey('md.course.panel.${ref.id}'),
        id: ref.id,
        entity: ref,
        panel: _panel,
        revision: _panel.revision,
        onExit: (e) => _panelExit(ref.id, e),
      ),
    );
  }

  void _closeIfOpen(int id) {
    EntitiesApi.instance.invalidate(EntityRef(EntityKind.course, id));
    if (mounted && _panel.root == EntityRef(EntityKind.course, id)) _panel.close();
  }

  /// The panel's quick actions on a course this admin manages; a link inside the panel opens other kinds, which have
  /// their own lists.
  List<EntityPanelAction> _panelActions(EntityRef ref, EntitySummary? s) {
    if (ref.kind != EntityKind.course || s?.can.manage != true) return const [];
    final inTrash = s!.time('archived_at') != null;
    final published = s.flag('is_published') == true;
    final completed = s.text('status') == 'completed';
    return [
      EntityPanelAction(
        key: const ValueKey('md.course.manage'),
        icon: Icons.tune_rounded,
        label: 'md_manage'.tr,
        onPressed: () => _manage(ref.id),
      ),
      EntityPanelAction(
        key: const ValueKey('md.course.edit'),
        icon: Icons.edit_rounded,
        label: 'btn_edit'.tr,
        onPressed: () => _edit(ref.id),
      ),
      if (!inTrash) ...[
        EntityPanelAction(
          key: const ValueKey('md.course.publish'),
          icon: published ? Icons.visibility_off_rounded : Icons.visibility_rounded,
          label: published ? 'admin_unpublish'.tr : 'publish_exam'.tr,
          onPressed: () => _setPublished(ref.id, !published),
        ),
        EntityPanelAction(
          key: const ValueKey('md.course.complete'),
          icon: completed ? Icons.replay_rounded : Icons.flag_rounded,
          label: completed ? 'admin_reopen'.tr : 'admin_mark_completed'.tr,
          onPressed: () => _setCompleted(ref.id, !completed),
        ),
      ],
    ];
  }

  List<AppRowAction<AdminCourse>> _rowActions(AdminCourse c) => [
        AppRowAction(icon: Icons.open_in_new_rounded, label: 'md_p5_open'.tr, onTap: () => _panel.open(_refOf(c))),
        AppRowAction(icon: Icons.edit_rounded, label: 'btn_edit'.tr, onTap: () => _edit(c.id)),
        if (!c.archived) ...[
          AppRowAction(
            icon: c.isPublished ? Icons.visibility_off_rounded : Icons.visibility_rounded,
            label: c.isPublished ? 'admin_unpublish'.tr : 'publish_exam'.tr,
            onTap: () => _setPublished(c.id, !c.isPublished),
          ),
          AppRowAction(
            icon: c.status == 'completed' ? Icons.replay_rounded : Icons.flag_rounded,
            label: c.status == 'completed' ? 'admin_reopen'.tr : 'admin_mark_completed'.tr,
            onTap: () => _setCompleted(c.id, c.status != 'completed'),
          ),
        ],
        AppRowAction(icon: Icons.tune_rounded, label: 'md_manage'.tr, onTap: () => _manage(c.id)),
        if (!c.archived)
          AppRowAction(
            icon: Icons.delete_outline_rounded,
            label: 'course_move_to_trash'.tr,
            danger: true,
            onTap: () => _trash(c.id),
          ),
      ];

  // ── the table ─────────────────────────────────────────────────────────────────────────────────────────────────

  String? _sortColumn(String? sort) {
    for (final e in _sortOfColumn.entries) {
      if (e.value.$1 == sort || e.value.$2 == sort) return e.key;
    }
    return null;
  }

  void _onSort(AdminCoursesProvider p, String key, bool asc) {
    final pair = _sortOfColumn[key];
    if (pair == null) return;
    final fresh = _sortColumn(p.sort) != key;
    p.setSort(fresh && _largestFirst.contains(key) || !asc ? pair.$2 : pair.$1);
  }

  List<AppTableColumn<AdminCourse>> _columns() => [
        AppTableColumn(
          key: 'title',
          label: 'md_kind_course'.tr,
          primary: true,
          sortable: true,
          flex: 5,
          cell: (ctx, c) => _TitleCell(c),
        ),
        AppTableColumn(
          key: 'category',
          label: 'category_label'.tr,
          flex: 3,
          hideBelow: 1400, // the title's line names it (the reference has no column)
          cell: (ctx, c) => _LinkCell(_categoryRef(c)),
        ),
        AppTableColumn(
          key: 'teacher',
          label: 'admin_teacher'.tr,
          flex: 3,
          cell: (ctx, c) => _LinkCell(_teacherRef(c)),
        ),
        AppTableColumn.text(
          key: 'students',
          label: 'md_stat_students'.tr,
          sortable: true,
          numeric: true,
          width: 104,
          text: (c) => mdStudents(c.studentsCount),
        ),
        AppTableColumn(
          key: 'completion',
          label: 'md_stat_completion'.tr,
          sortable: true,
          width: 128,
          hideBelow: 800,
          cell: (ctx, c) => _CompletionCell(c),
        ),
        AppTableColumn(
          key: 'rating',
          label: 'md_stat_rating'.tr,
          sortable: true,
          numeric: true,
          width: 112,
          hideBelow: 900,
          cell: (ctx, c) => _RatingCell(c),
        ),
        AppTableColumn.text(
          key: 'price',
          label: 'admin_price'.tr,
          sortable: true,
          numeric: true,
          width: 100,
          text: _priceOf,
        ),
        AppTableColumn(
          key: 'status',
          label: 'status'.tr,
          width: 184,
          cell: (ctx, c) => _badges(c),
        ),
        AppTableColumn.text(
          key: 'income',
          label: 'admin_income'.tr,
          numeric: true,
          width: 112,
          hideBelow: 1320,
          text: (c) => ltrIsolate(money(c.income, c.currency)),
        ),
        AppTableColumn.text(
          key: 'created',
          label: 'admin_filter_created'.tr,
          sortable: true,
          width: 104,
          hideBelow: 1240,
          text: (c) => shortDate(c.createdAt),
        ),
      ];

  /// The search lives in the table toolbar; this is the rest of the ONE row of controls: publishing, the filter sheet
  /// (category, teacher, status, dates, the sort …) and Export.
  Widget _controls(BuildContext context, AdminCoursesProvider p) {
    final published = p.published;
    final n = activeFilterCount(p, _courseSpecs, const {'published'});
    return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
      AppTabs(
        hug: true,
        items: [AppTabItem('a2h2_all'.tr), AppTabItem('a2h2_published'.tr), AppTabItem('a2h2_drafts'.tr)],
        index: published == null ? 0 : (published ? 1 : 2),
        onChanged: (i) => p.setPublished(i == 0 ? null : i == 1),
      ),
      AppButton.secondary(
        key: const ValueKey('courses_filters'),
        label: n > 0 ? '${'a2h2_filters'.tr} ${ltrIsolate('($n)')}' : 'a2h2_filters'.tr,
        icon: Icons.filter_alt_outlined,
        size: AppButtonSize.sm,
        onPressed: () => showAdminFilterSheet(context, host: p, specs: _courseSpecs, sort: _courseSort),
      ),
      AppIconButton(
        icon: Icons.ios_share_rounded,
        tooltip: 'md_p5_export'.tr,
        onPressed: p.rows.isEmpty ? null : () => exportPagedList(context, p, adminCoursesExport),
      ),
    ]);
  }

  void _clearAll(AdminCoursesProvider p) {
    _search.clear();
    p.clearAll();
  }

  String _totalText(int n) => countText(n,
      ar0: 'لا دورات', ar1: 'دورة واحدة', ar2: 'دورتان', arFew: '{n} دورات', arMany: '{n} دورة',
      en0: 'No courses', en1: '1 course', en: '{n} courses');

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminCoursesProvider>();
    final courses = p.courses;
    _panel.siblings = [for (final c in courses) _refOf(c)]; // previous / next and the keyboard walk these rows
    final wide = MediaQuery.sizeOf(context).width >= 600;

    final state = p.error != null && p.rows.isEmpty
        ? AppTableState.error
        : (!p.loaded && p.isLoading ? AppTableState.loading : AppTableState.ready);

    final table = AppDataTable<AdminCourse>(
      state: state,
      errorText: p.error,
      onRetry: p.refresh,
      rows: courses,
      rowId: (c) => c.id,
      tableId: 'admin_courses',
      columnMenu: true,
      columnResize: true,
      maxInlineActions: 0,
      selectedRowId: _selected,
      selectable: true,
      selected: _picked,
      onSelectionChanged: (s) => setState(() => _picked
        ..clear()
        ..addAll(s)),
      bulkActions: (_) => _bulkActions(courses),
      onRowHover: (c) => EntitiesApi.instance.prefetch(_refOf(c)),
      searchHint: 'a2h2_search_course'.tr,
      searchController: _search,
      onSearch: p.setSearch,
      toolbarTrailing: _controls(context, p),
      columns: _columns(),
      mobileCard: (ctx, c) => _CourseCard(c),
      sortKey: _sortColumn(p.sort),
      sortAscending: _sortOfColumn[_sortColumn(p.sort)]?.$1 == p.sort,
      onSort: (k, asc) => _onSort(p, k, asc),
      onRowTap: (c) => _panel.open(_refOf(c)),
      rowActions: _rowActions,
      empty: p.hasActiveQuery
          ? AppEmpty(
              icon: Icons.search_off_rounded,
              title: 'ds_no_results'.tr,
              message: 'ds_no_results_hint'.tr,
              actionLabel: 'ds_clear_filters'.tr,
              onAction: () => _clearAll(p),
            )
          : AppEmpty(icon: Icons.auto_stories_outlined, title: 'admin_no_courses_found'.tr),
      onClearFilters: () => _clearAll(p),
      pagination: p.loaded && p.total > 0
          ? AppPagination(
              page: p.page,
              pageCount: p.pages,
              total: p.total,
              pageSize: p.pageSize,
              onPage: p.goToPage,
              onPageSize: wide ? p.setPageSize : null, // a phone keeps its one line of paging
            )
          : null,
    );

    // redesign A1 (AdmCourses list): the role's hero with the count and the income after discounts, Add a course
    // redesign A2x (AdmCourses list, reference 021): the kicker, "N courses, M of them published", the four state
    // figures, Waiting to publish + Add a course on the hero; the table's toolbar holds the publish-state segments,
    // Filters and Export; the count (and what every course earned) over the table
    final all = _counts['published'] != null && _counts['draft'] != null
        ? _counts['published']! + _counts['draft']!
        : (p.hasActiveQuery ? null : p.total);
    final review = _counts['review'];
    final income = [for (final e in p.incomeByCurrency.entries) ltrIsolate(money(e.value, e.key))].join(' · ');
    final page = SupPage(
      role: admRole(context),
      helpPageId: 'admin.courses',
      title: 'a1_courses'.tr,
      kicker: 'a1_courses'.tr,
      headline: all == null
          ? 'a1_courses'.tr
          : _counts['published'] == null
              ? _totalText(all)
              : '${_totalText(all)}، ${'a2h2_of_them_published'.tr.replaceAll('{n}', '${_counts['published']}')}',
      line: 'a2h2_courses_line'.tr,
      showBack: !widget.embedded,
      width: AppWidth.full,
      onRefresh: _reload,
      stats: [
        if (_counts['published'] != null) AppHeroStat(value: '${_counts['published']}', label: 'a2h2_published'.tr),
        if (_counts['draft'] != null) AppHeroStat(value: '${_counts['draft']}', label: 'a2h2_draft'.tr),
        if (_counts['completed'] != null) AppHeroStat(value: '${_counts['completed']}', label: 'a2h2_completed'.tr),
        if (review != null) AppHeroStat(value: '$review', label: 'a2h2_waiting_publish'.tr),
      ],
      actions: [
        if (review != null)
          SupHeroButton(
            label: review > 0 ? '${'a2h2_waiting_publish'.tr} $review' : 'a2h2_waiting_publish'.tr,
            icon: Icons.fact_check_outlined,
            onTap: () async {
              await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AdminPublishQueuePage()));
              if (mounted) _reload();
            },
          ),
        AppButton.hot(
          key: const ValueKey('courses_add'),
          label: 'a2h2_add_course'.tr,
          icon: Icons.add_rounded,
          onPressed: () => _openCourseForm(context, p),
        ),
      ],
      body: Padding(
        padding: SupPage.bodyPadding(context),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AdminActiveFilterChips(host: p, specs: _courseSpecs, sort: _courseSort, quickKeys: const {'published'}),
          if (p.loaded)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.xs),
              child: Text(
                [_totalText(p.total), if (income.isNotEmpty) '${'a2h2_income_after_discounts'.tr} $income'].join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppType.meta(context),
              ),
            ),
          Expanded(child: table),
        ]),
      ),
    );
    return MasterDetailScaffold(
      controller: _panel,
      list: page,
      rootLabel: 'courses'.tr,
      deepLinks: widget.embedded,
      actions: _panelActions,
      detailBuilder: _detail,
    );
  }
}

EntityRef? _categoryRef(AdminCourse c) {
  final j = asMap(c.j['category']);
  if (j.isEmpty) return null;
  return EntityRef(EntityKind.category, asInt(j['id']), label: asStrOrNull(j['name_ar']), labelEn: asStrOrNull(j['name_en']));
}

EntityRef? _teacherRef(AdminCourse c) {
  final j = asMap(c.j['teacher']);
  if (j.isNotEmpty) {
    return EntityRef(EntityKind.teacher, asInt(j['id']), label: asStrOrNull(j['name']), imageUrl: asStrOrNull(j['image_url']));
  }
  return c.teacherId == 0 ? null : EntityRef(EntityKind.teacher, c.teacherId, label: c.teacherName);
}

/// What every course earned after discounts, one figure per currency (the table's pages show one course at a time).
/// The cover, the name and the line under it (the name alone in compact rows).
class _TitleCell extends StatelessWidget {
  const _TitleCell(this.course);

  final AdminCourse course;

  @override
  Widget build(BuildContext context) {
    final compact = AppDataTable.compactOf(context);
    final facts = compact ? '' : _factsOf(course);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? AppSpace.xxs : AppSpace.xs),
      child: Row(children: [
        EntityThumb(_refOf(course), size: compact ? AppSpace.lg + AppSpace.xxs : AppSpace.xl + AppSpace.xs),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(_nameOf(course), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
            if (facts.isNotEmpty)
              Text(facts, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
        ),
      ]),
    );
  }
}

/// A category or teacher as a link; "—" when the course has none.
class _LinkCell extends StatelessWidget {
  const _LinkCell(this.entity);

  final EntityRef? entity;

  @override
  Widget build(BuildContext context) {
    final ref = entity;
    if (ref == null) return Text('—', style: AppType.meta(context));
    return EntityChip(ref,
        avatar: false,
        showIcon: false,
        minHeight: AppDataTable.compactOf(context) ? AppSpace.xl : AppTouch.min);
  }
}

/// The share of students who finished, as a small bar; "—" before anyone counts.
class _CompletionCell extends StatelessWidget {
  const _CompletionCell(this.course);

  final AdminCourse course;

  @override
  Widget build(BuildContext context) {
    if (course.studentsCount == 0 && course.completionRate == 0) return Text('—', style: AppType.meta(context));
    return EntityProgress(course.completionRate, tone: context.colors.primary);
  }
}

class _RatingCell extends StatelessWidget {
  const _RatingCell(this.course);

  final AdminCourse course;

  @override
  Widget build(BuildContext context) {
    final r = course.ratingAvg;
    if (r == null) return Text('—', style: AppType.meta(context));
    return Semantics(
      label: '${'md_stat_rating'.tr} ${r.toStringAsFixed(1)}, ${course.ratingCount}',
      excludeSemantics: true,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.star_rounded, size: AppIconSize.sm, color: context.colors.warning),
        const SizedBox(width: AppSpace.xxs),
        Flexible(
          child: Text('${r.toStringAsFixed(1)} ${ltrIsolate('(${course.ratingCount})')}',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
        ),
      ]),
    );
  }
}

/// A course on a phone (and in a list a panel left narrow): the same facts as the table's row, in the same order.
class _CourseCard extends StatelessWidget {
  const _CourseCard(this.course);

  final AdminCourse course;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final facts = _factsOf(course);
    final category = _categoryRef(course), teacher = _teacherRef(course);
    final rating = course.ratingAvg;
    final meta = AppType.meta(context);
    Widget fact(IconData icon, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: AppIconSize.sm, color: c.textMedium),
          const SizedBox(width: AppSpace.xxs),
          Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: meta)),
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        EntityThumb(_refOf(course), size: AppSpace.xxl),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(_nameOf(course), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
            if (facts.isNotEmpty) Text(facts, maxLines: 1, overflow: TextOverflow.ellipsis, style: meta),
            const SizedBox(height: AppSpace.xxs),
            _badges(course),
          ]),
        ),
      ]),
      if (category != null || teacher != null)
        Wrap(spacing: AppSpace.xs, children: [
          if (category != null) EntityChip(category, showIcon: false, maxWidth: 160),
          if (teacher != null) EntityChip(teacher, avatar: true, showIcon: false, maxWidth: 180),
        ]),
      Wrap(
        spacing: AppSpace.md,
        runSpacing: AppSpace.xxs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          fact(Icons.groups_rounded, mdStudents(course.studentsCount)),
          if (rating != null) fact(Icons.star_rounded, rating.toStringAsFixed(1)),
          fact(Icons.sell_outlined, _priceOf(course)),
          if (course.studentsCount > 0)
            fact(Icons.workspace_premium_outlined, '${'md_stat_completion'.tr} ${mdPercent(course.completionRate)}'),
        ],
      ),
    ]);
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Manage: the forms behind the panel (payment settings, access, plans, exams)
// ═════════════════════════════════════════════════════════════════════════════

/// How the Manage sheet closed.
enum _ManageExit { done, edit, trashed }

class _CourseDetail extends StatefulWidget {
  const _CourseDetail({super.key, required this.id, this.entity, this.panel, this.revision = 0, this.onExit});

  final int id;

  /// The side panel's course (with its row's name and picture) and the panel itself: set, the detail is drawn in the
  /// panel (no close of its own, the tabs fill the panel, the overview and students tabs carry the standard detail's
  /// insight, trend, reasons and state chips). Null: the Manage sheet.
  final EntityRef? entity;
  final EntityPanelController? panel;

  /// The panel's revision: a change elsewhere (publish from a row's menu …) reads the course again.
  final int revision;

  /// How the panel hears of Edit / a change / Move to trash (the sheet pops with the same answer instead).
  final ValueChanged<_ManageExit>? onExit;

  @override
  State<_CourseDetail> createState() => _CourseDetailState();
}

class _CourseDetailState extends State<_CourseDetail> {
  AdminCourse? course;
  Map<String, dynamic> raw = {};
  bool loading = true;

  // payment-settings form
  String? provider; // null = default
  bool restrictMethods = false;
  final Set<String> methods = {'card', 'bank_transfer', 'instapay'};
  final _fee = TextEditingController();
  bool saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _fee.dispose();
    super.dispose();
  }

  bool get _inPanel => widget.panel != null;

  /// The tab survives a student opened from it and Back (the panel's page storage).
  String get _tabId => 'md.course.tab.${widget.id}';
  bool _tabRead = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_tabRead || !_inPanel) return;
    _tabRead = true;
    final t = PageStorage.maybeOf(context)?.readState(context, identifier: _tabId);
    if (t is int) _tab = t;
  }

  @override
  void didUpdateWidget(covariant _CourseDetail old) {
    super.didUpdateWidget(old);
    if (old.revision != widget.revision) _load();
  }

  /// Closes the sheet with [exit], or tells the panel.
  void _exit(_ManageExit exit) {
    final cb = widget.onExit;
    if (cb != null) {
      cb(exit);
    } else {
      Navigator.pop(context, exit);
    }
  }

  /// A change the list should hear of: the panel reloads (and this detail with it); the sheet reads the course again.
  Future<void> _afterChange() async {
    if (_inPanel) {
      _exit(_ManageExit.done);
    } else {
      await _load();
    }
  }

  Future<void> _load() async {
    final p = context.read<AdminCoursesProvider>();
    final r = await p.detail(widget.id);
    final rawMap = await p.detailRaw(widget.id);
    if (!mounted) return;
    setState(() {
      course = r;
      raw = rawMap ?? {};
      loading = false;
      if (r != null) {
        provider = r.paymentSettings.provider;
        final allowed = r.paymentSettings.allowedMethods;
        restrictMethods = allowed != null;
        methods
          ..clear()
          ..addAll(allowed ?? const ['card', 'bank_transfer', 'instapay']);
        _fee.text = r.paymentSettings.feePercent?.toString() ?? '';
      }
    });
  }

  String _randomCode() {
    final r = Random.secure();
    return List.generate(6, (_) => r.nextInt(10)).join();
  }

  Future<void> _changeCode(int id) async {
    final ctrl = TextEditingController(text: (raw['access_code'] ?? '').toString());
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Directionality(
          textDirection: dir,
          child: AlertDialog(
            scrollable: true,
            title: Text('admin_change_access_code'.tr,
                style: TextStyle(fontFamily: AppFonts.family)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Field(
                  controller: ctrl,
                  label: 'admin_access_code_hint'.tr,
                  keyboard: TextInputType.number,
                ),
                TextButton.icon(
                  onPressed: () => setS(() => ctrl.text = _randomCode()),
                  icon: const Icon(Icons.casino_rounded, size: 18),
                  label: Text('admin_generate_code'.tr),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text('exam_cancel'.tr),
              ),
              TextButton(
                onPressed: () {
                  if (!RegExp(r'^\d{6}$').hasMatch(ctrl.text.trim())) {
                    toast('admin_code_6_digits'.tr, error: true);
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
                child: Text('save'.tr),
              ),
            ],
          ),
        ),
      ),
    );
    final code = ctrl.text.trim();
    disposeAfterRoute([ctrl]);
    if (ok == true && mounted) {
      if (await context.read<AdminCoursesProvider>().update(id, {'access_code': code})) {
        await _load();
      }
    }
  }

  Future<void> _savePayment() async {
    final feeText = _fee.text.trim();
    double? fee;
    if (feeText.isNotEmpty) {
      fee = double.tryParse(feeText);
      if (fee == null || fee < 0 || fee > 100) {
        toast('admin_fee_must_be_between_0_and_100'.tr, error: true);
        return;
      }
    }
    if (restrictMethods && methods.isEmpty) {
      toast('admin_pick_at_least_one_payment_method'.tr, error: true);
      return;
    }
    setState(() => saving = true);
    // Every key is sent on purpose: null RESETS the field to the system default.
    final ok = await context.read<AdminCoursesProvider>().savePaymentSettings(
      widget.id,
      {
        'payment_provider': provider,
        'allowed_methods': restrictMethods ? (methods.toList()..sort()) : null,
        'platform_fee_percent': fee,
      },
    );
    if (!mounted) return;
    setState(() => saving = false);
    if (ok) await _load();
  }

  // ── tabs (reference AdmCourses detail 022 – 024) ───────────────────────────
  int _tab = 0;

  /// The course's students (the Students tab), loaded the first time the tab opens.
  List<EnrollmentRow>? _students;
  bool _studentsFailed = false;
  int _studentFilter = 0; // 0 all · 1 active · 2 ended

  Future<void> _loadStudents() async {
    setState(() => _studentsFailed = false);
    try {
      final page = await EntitiesApi.instance
          .page(EntityRef(EntityKind.course, widget.id), 'students', query: const EntityListQuery(size: 100));
      if (!mounted) return;
      setState(() => _students = [for (final r in page.items) if (r is EnrollmentRow) r]);
    } catch (_) {
      if (mounted) setState(() => _studentsFailed = true);
    }
  }

  void _openTab(int i) {
    setState(() => _tab = i);
    if (_inPanel) {
      PageStorage.maybeOf(context)?.writeState(context, i, identifier: _tabId);
    } else if (i == 1 && _students == null) {
      _loadStudents();
    }
  }

  /// The panel's tab bodies: Overview (the figures, then the standard insight, trend and reasons, then plans and
  /// payments) and Students (the standard students section: state chips, search, rows that open the student, the
  /// scroll kept across Back) are the standard detail's parts; Management is the sheet's.
  Widget _panelBody(AdminCourse co, AdminCoursesProvider p) {
    const pad = EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, AppSpace.lg);
    final ref = widget.entity ?? EntityRef(EntityKind.course, widget.id);
    switch (_tab) {
      case 1:
        return EntityDetailView(
          key: ValueKey('md.course.students.${widget.id}'),
          entity: ref,
          controller: widget.panel,
          parts: const {EntityDetailPart.sections},
          scrollId: '.students',
          padding: pad,
        );
      case 2:
        return ListView(
          key: PageStorageKey('md.course.manage.${widget.id}'),
          padding: pad,
          children: _manageTab(co, p),
        );
      default:
        final overview = _overviewTab(co);
        return EntityDetailView(
          key: ValueKey('md.course.overview.${widget.id}'),
          entity: ref,
          controller: widget.panel,
          parts: const {EntityDetailPart.insight, EntityDetailPart.blocks},
          lead: overview.take(1).toList(),
          tail: [const SizedBox(height: AppSpace.md), ...overview.skip(2)],
          scrollId: '.overview',
          padding: pad,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.read<AdminCoursesProvider>();
    if (loading) {
      return const SizedBox(height: AppDashSize.courseTile, child: AppListSkeleton(items: 3));
    }
    final co = course;
    if (co == null) {
      return SizedBox(
        height: AppDashSize.courseTile,
        child: ErrorRetry(message: 'admin_could_not_load_data'.tr, onRetry: _load),
      );
    }

    if (_inPanel) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _head(co, p),
        Expanded(child: _panelBody(co, p)),
      ]);
    }
    final body = switch (_tab) {
      1 => _studentsTab(co),
      2 => _manageTab(co, p),
      _ => _overviewTab(co),
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _head(co, p),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, AppSpace.lg),
            children: body,
          ),
        ),
      ],
    );
  }

  /// The cover, the name, the category and the teacher, the state badges, Edit / Publish, then the three tabs.
  Widget _head(AdminCourse co, AdminCoursesProvider p) {
    final c = context.colors;
    final sub = [?_categoryRef(co)?.name, if (co.teacherName.isNotEmpty) co.teacherName].join('، ');
    return Container(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline))),
      padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          EntityThumb(_refOf(co), size: AppTouch.min + AppSpace.xs),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(_nameOf(co), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
              if (sub.isNotEmpty)
                Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
          // the panel's own bar holds close, previous and next
          if (!_inPanel)
            IconButton(
              tooltip: 'close'.tr,
              onPressed: () => Navigator.pop(context, _ManageExit.done),
              icon: Icon(Icons.close_rounded, size: AppIconSize.md, color: c.textMedium),
            ),
        ]),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
          for (final (label, tone) in _badgesOf(co)) AppStatusBadge(label: label, tone: tone, dense: true),
          if (_typeOf(co) != null) AppStatusBadge(label: _typeOf(co)!, dense: true),
        ]),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppButton.primary(
            key: const ValueKey('course_manage_edit'),
            label: 'btn_edit'.tr,
            icon: Icons.edit_rounded,
            onPressed: () => _exit(_ManageExit.edit),
          ),
          AppButton.secondary(
            key: const ValueKey('course_manage_publish'),
            label: co.isPublished ? 'admin_unpublish'.tr : 'publish_exam'.tr,
            icon: co.isPublished ? Icons.lock_outline_rounded : Icons.visibility_rounded,
            onPressed: () async {
              final ok = await p.update(co.id, {'is_published': !co.isPublished});
              if (ok && mounted) _exit(_ManageExit.done); // the sheet: back to the list; the panel: read again
            },
          ),
        ]),
        const SizedBox(height: AppSpace.xs),
        AppUnderlineTabs(
          items: [
            AppTabItem('a2j_cd_overview'.tr),
            AppTabItem('a2j_cd_students'.tr, count: co.studentsCount == 0 ? null : co.studentsCount),
            AppTabItem('a2j_cd_manage'.tr),
          ],
          index: _tab,
          onChanged: _openTab,
        ),
      ]),
    );
  }

  // ── Overview ──────────────────────────────────────────────────────────────
  List<Widget> _overviewTab(AdminCourse co) {
    final c = context.colors;
    final rating = co.ratingAvg;
    return [
      _CoursePerformance(tiles: [
        ('admin_students'.tr, '${co.studentsCount}', 'a2j_cd_paid_n'.tr.replaceAll('{n}', '${co.paidCount}')),
        ('a2j_cd_completion'.tr, '${co.completionRate.round()}%', null),
        (
          'a2j_cd_rating'.tr,
          rating == null || co.ratingCount == 0 ? '—' : '${rating.toStringAsFixed(1)} / 5',
          co.ratingCount == 0 ? null : '(${co.ratingCount})',
        ),
        ('a2j_cd_withdrawn'.tr, '${co.withdrawnCount}', null),
        ('a2j_cd_progress'.tr, '${co.avgProgress.round()}%', null),
        ('a2j_cd_income'.tr, money(co.income, co.currency), null),
      ]),
      const SizedBox(height: AppSpace.md),
      SupCard(
        title: 'a2j_cd_plans'.tr,
        trailing: co.discountActive
            ? AppStatusBadge(
                label: ltrIsolate('-${co.discountPercentage.toStringAsFixed(0)}%'), tone: AppTone.warning, dense: true)
            : null,
        child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          _PriceTile(label: 'admin_list_price'.tr, value: money(co.listPrice, co.currency)),
          for (final o in co.priceOptions)
            _PriceTile(
              label: planLabel(asStr(o['plan'])),
              value: money(asDouble(o['final_price']), co.currency),
              was: asBool(o['discount_active']) ? money(asDouble(o['price'])) : null,
            ),
          if (co.discountActive)
            _PriceTile(label: 'admin_price_after_discount'.tr, value: money(co.finalPrice, co.currency)),
        ]),
      ),
      const SizedBox(height: AppSpace.md),
      SupCard(
        title: 'a2j_cd_money'.tr,
        child: Column(children: [
          KeyValue('admin_income_after_discount'.tr, money(co.income, co.currency)),
          KeyValue('admin_collected_from_students_incl_fees'.tr, money(co.collected, co.currency)),
          KeyValue('admin_effective_platform_fee'.tr, '${co.paymentSettings.effectiveFeePercent}%'),
        ]),
      ),
      if (co.recentPayments.isNotEmpty) ...[
        const SizedBox(height: AppSpace.md),
        SupCard(
          title: 'admin_recent_payments'.tr,
          child: Column(children: [
            for (final pay in co.recentPayments.take(8))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
                child: Row(children: [
                  Expanded(
                    child: Text(
                      '#${pay['id']} • ${asStr(pay['method'], '—')} • ${shortDate(asStrOrNull(pay['created_at']))}',
                      style: AppType.meta(context).copyWith(color: c.textMedium),
                    ),
                  ),
                  Text(money(asDouble(pay['price_paid'], asDouble(pay['amount']))),
                      style: AppType.label(context).copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(width: AppSpace.xs),
                  StatusChip(
                    asStr(pay['status']),
                    asStr(pay['status']) == 'completed'
                        ? c.success
                        : (asStr(pay['status']) == 'pending' ? c.warning : c.danger),
                  ),
                ]),
              ),
          ]),
        ),
      ],
      const SizedBox(height: AppSpace.md),
      // the course's exams: the list, New exam and the question bank a teacher has (the engine lets a platform
      // admin manage any course's exams; it decides the organization scope itself)
      AppCard(child: EngineReviewSection(courseId: co.id, showEmpty: true)),
    ];
  }

  // ── Students ──────────────────────────────────────────────────────────────
  static bool _ended(String state) => state == 'completed' || state == 'withdrawn' || state == 'expired';

  List<Widget> _studentsTab(AdminCourse co) {
    final rows = _students;
    if (rows == null) {
      return [
        if (_studentsFailed)
          ErrorRetry(message: 'a2j_cd_students_failed'.tr, onRetry: _loadStudents)
        else
          const SizedBox(height: AppDashSize.courseTile, child: AppListSkeleton(items: 4)),
      ];
    }
    final active = rows.where((r) => !_ended(r.enrollment.state)).length;
    final shown = switch (_studentFilter) {
      1 => rows.where((r) => !_ended(r.enrollment.state)).toList(),
      2 => rows.where((r) => _ended(r.enrollment.state)).toList(),
      _ => rows,
    };
    return [
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: AppTabs(
          hug: true,
          items: [
            AppTabItem('a2j_cd_all'.tr, count: rows.length),
            AppTabItem('a2j_cd_active'.tr, count: active == 0 ? null : active),
            AppTabItem('a2j_cd_ended'.tr, count: rows.length - active == 0 ? null : rows.length - active),
          ],
          index: _studentFilter,
          onChanged: (i) => setState(() => _studentFilter = i),
        ),
      ),
      const SizedBox(height: AppSpace.sm),
      if (shown.isEmpty)
        AppEmpty(icon: Icons.groups_rounded, title: 'a2j_cd_no_students'.tr)
      else
        for (var i = 0; i < shown.length; i++) ...[
          if (i > 0) Divider(height: AppSpace.md, color: context.colors.divider),
          _StudentRow(row: shown[i], ended: _ended(shown[i].enrollment.state)),
        ],
    ];
  }

  // ── Management ────────────────────────────────────────────────────────────
  List<Widget> _manageTab(AdminCourse co, AdminCoursesProvider p) {
    final c = context.colors;
    final private = raw['is_private'] == true;
    final code = (raw['access_code'] ?? '').toString();
    return [
      SupCard(
        title: 'a2j_cd_code'.tr,
        trailing: Text('a2j_cd_code_d'.tr, style: AppType.meta(context)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppSwitchTile(
            dense: true,
            title: 'admin_private_course'.tr,
            value: private,
            activeColor: c.primary,
            onChanged: (v) async {
              if (await p.update(co.id, {'is_private': v})) await _load();
            },
          ),
          if (private) ...[
            const SizedBox(height: AppSpace.xs),
            Wrap(
              spacing: AppSpace.sm,
              runSpacing: AppSpace.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _CodeDigits(code: code),
                AppButton.secondary(
                  key: const ValueKey('course_new_code'),
                  label: 'a2j_cd_new_code'.tr,
                  icon: Icons.autorenew_rounded,
                  onPressed: () => _changeCode(co.id),
                ),
              ],
            ),
          ],
          AppSwitchTile(
            dense: true,
            title: 'admin_allow_resubscribe'.tr,
            subtitle: 'admin_allow_resubscribe_hint'.tr,
            value: raw['allow_resubscribe'] != false,
            activeColor: c.primary,
            onChanged: (v) async {
              if (await p.update(co.id, {'allow_resubscribe': v})) await _load();
            },
          ),
        ]),
      ),
      const SizedBox(height: AppSpace.md),
      SupCard(
        title: 'a2j_cd_methods'.tr,
        trailing: Text('a2j_cd_methods_d'.tr, style: AppType.meta(context)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppSwitchTile(
            dense: true,
            title: 'admin_restrict_payment_methods'.tr,
            value: restrictMethods,
            activeColor: c.primary,
            onChanged: (v) => setState(() => restrictMethods = v),
          ),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final m in {
              'card': 'a2j_cd_cards'.tr,
              'bank_transfer': 'admin_bank_transfer'.tr,
              'instapay': 'InstaPay',
            }.entries)
              _MethodChip(
                label: m.value,
                on: !restrictMethods || methods.contains(m.key),
                onTap: restrictMethods
                    ? () => setState(() => methods.contains(m.key) ? methods.remove(m.key) : methods.add(m.key))
                    : null,
              ),
          ]),
          const SizedBox(height: AppSpace.sm),
          ChoiceRow<String?>(
            label: 'admin_card_gateway'.tr,
            options: {null: 'admin_system_default'.tr, 'moyasar': 'Moyasar', 'paymob': 'Paymob'},
            value: provider,
            onChanged: (v) => setState(() => provider = v),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: AppNumberField(
              controller: _fee,
              label: 'admin_platform_fee_empty_default'.tr,
              min: 0,
              max: 100,
              decimals: 2,
            ),
          ),
          Text('admin_instapay_is_only_shown_for_egp_courses'.tr,
              style: AppType.overline(context).copyWith(color: c.textLight)),
          const SizedBox(height: AppSpace.sm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.primary(
              key: const ValueKey('course_save_payment'),
              label: 'admin_save_payment_settings'.tr,
              icon: Icons.check_rounded,
              busy: saving,
              onPressed: _savePayment,
            ),
          ),
        ]),
      ),
      const SizedBox(height: AppSpace.md),
      SupCard(
        title: 'a2j_cd_state'.tr,
        child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppButton.secondary(
            key: const ValueKey('course_manage_state'),
            label: co.status == 'completed' ? 'admin_reopen'.tr : 'admin_mark_completed'.tr,
            icon: co.status == 'completed' ? Icons.replay_rounded : Icons.flag_rounded,
            onPressed: () async {
              final next = co.status == 'completed' ? 'in_progress' : 'completed';
              if (await p.update(co.id, {'status': next})) await _afterChange();
            },
          ),
          AppButton.danger(
            label: 'delete'.tr,
            icon: Icons.delete_outline_rounded,
            onPressed: () async {
              final ok = await confirm(context,
                  message: 'course_trash_confirm'.tr, danger: true, confirmLabel: 'course_move_to_trash'.tr);
              if (!ok) return;
              if (await p.remove(co.id, force: true) && mounted) _exit(_ManageExit.trashed);
            },
          ),
        ]),
      ),
    ];
  }
}

/// The Overview's "Course performance" card: the role's tint, six figures two to a row.
class _CoursePerformance extends StatelessWidget {
  const _CoursePerformance({required this.tiles});

  /// (label, value, an optional note after the value).
  final List<(String, String, String?)> tiles;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = c.kit.role(admRole(context));
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(color: tone.tint, borderRadius: AppRadius.cardAll),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text('a2j_cd_perf'.tr, style: AppType.section(context).copyWith(color: tone.ink)),
        const SizedBox(height: AppSpace.sm),
        for (var i = 0; i < tiles.length; i += 2) ...[
          if (i > 0) const SizedBox(height: AppSpace.xs),
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var j = i; j < i + 2; j++) ...[
                if (j > i) const SizedBox(width: AppSpace.xs),
                Expanded(child: j < tiles.length ? _tile(context, tiles[j]) : const SizedBox.shrink()),
              ],
            ]),
          ),
        ],
      ]),
    );
  }

  Widget _tile(BuildContext context, (String, String, String?) t) {
    final c = context.colors;
    final (label, value, note) = t;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
      decoration: BoxDecoration(color: c.cardBg, borderRadius: BorderRadius.circular(AppRadius.control)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        Text.rich(
          TextSpan(children: [
            TextSpan(text: value, style: AppType.label(context).copyWith(fontWeight: FontWeight.w800)),
            if (note != null) TextSpan(text: '  $note', style: AppType.meta(context)),
          ]),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ]),
    );
  }
}

/// One plan of "Plans and prices": its name, the price, the price before a discount struck through.
class _PriceTile extends StatelessWidget {
  const _PriceTile({required this.label, required this.value, this.was});

  final String label, value;
  final String? was;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      constraints: const BoxConstraints(minWidth: AppTouch.min * 3),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: c.divider, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(label, style: AppType.meta(context)),
        Text(value, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700)),
        if (was != null)
          Text(was!,
              style: AppType.meta(context).copyWith(decoration: TextDecoration.lineThrough, color: c.textLight)),
      ]),
    );
  }
}

/// A student of the Students tab: the initial, the name, when they joined, the progress and the state.
class _StudentRow extends StatelessWidget {
  const _StudentRow({required this.row, required this.ended});

  final EnrollmentRow row;
  final bool ended;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = row.enrollment;
    final name = row.subject.name;
    final joined = e.enrolledAt;
    return Row(children: [
      EntityThumb(row.subject, size: AppTouch.min - AppSpace.xs),
      const SizedBox(width: AppSpace.sm),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(name.isEmpty ? '#${row.subject.id}' : name,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context)),
          if (joined != null)
            Text('a2j_cd_joined'.tr.replaceAll('{d}', AppTime.date(joined)),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        ]),
      ),
      const SizedBox(width: AppSpace.sm),
      SizedBox(
        width: AppTouch.min * 2,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: LinearProgressIndicator(
            value: ((e.progress ?? 0) / 100).clamp(0, 1).toDouble(),
            minHeight: AppSpace.xxs,
            backgroundColor: c.divider,
            color: c.primary,
          ),
        ),
      ),
      const SizedBox(width: AppSpace.sm),
      AppStatusBadge(
        label: ended ? 'a2j_cd_ended'.tr : 'a2j_cd_active'.tr,
        tone: ended ? AppTone.neutral : AppTone.success,
        dense: true,
      ),
    ]);
  }
}

/// The access code, one box per digit (LTR whatever the language).
class _CodeDigits extends StatelessWidget {
  const _CodeDigits({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final digits = code.isEmpty ? '——————'.split('') : code.split('');
    return Semantics(
      label: '${'a2j_cd_code'.tr} $code',
      excludeSemantics: true,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < digits.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpace.xxs),
            Container(
              width: AppTouch.min - AppSpace.sm,
              height: AppTouch.min,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.inputBg,
                borderRadius: BorderRadius.circular(AppRadius.control),
                border: Border.all(color: c.fieldEdge, width: AppBorder.hairline),
              ),
              child: Text(digits[i], style: AppType.section(context).copyWith(color: c.primary)),
            ),
          ],
        ]),
      ),
    );
  }
}

/// A payment method chip: a check when it is allowed; a tap switches it while the methods are restricted.
class _MethodChip extends StatelessWidget {
  const _MethodChip({required this.label, required this.on, this.onTap});

  final String label;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = appKitTone(context, on ? AppTone.success : AppTone.neutral);
    return Semantics(
      button: onTap != null,
      checked: on,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: on ? tone.tint : c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          side: BorderSide(color: on ? tone.color : c.divider, width: AppBorder.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(on ? Icons.check_rounded : Icons.remove_rounded, size: AppIconSize.sm, color: on ? tone.ink : c.textLight),
                const SizedBox(width: AppSpace.xxs),
                Text(label, style: AppType.label(context).copyWith(color: on ? tone.ink : c.textMedium)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Create / edit course
// ═════════════════════════════════════════════════════════════════════════════

Future<void> _openCourseForm(
    BuildContext context,
    AdminCoursesProvider p, {
      AdminCourse? existing,
    }) {
  return showAdminSheet(
    context, mode: AppSheetMode.side,
        (ctx) => _CourseForm(provider: p, existing: existing),
  );
}

class _CourseForm extends StatefulWidget {
  const _CourseForm({required this.provider, this.existing});

  final AdminCoursesProvider provider;
  final AdminCourse? existing;

  @override
  State<_CourseForm> createState() => _CourseFormState();
}

class _CourseFormState extends State<_CourseForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _desc = TextEditingController(text: widget.existing?.description);
  late final _fees = TextEditingController(
    text: widget.existing == null ? '0' : widget.existing!.fees.toString(),
  );
  late final _max = TextEditingController(
    text: widget.existing?.maxStudents?.toString() ?? '',
  );

  // optional shorter plans; `fees` above is the YEARLY price
  late final _monthly = TextEditingController(
    text: widget.existing?.priceMonthly?.toString() ?? '',
  );
  late final _sixMonths = TextEditingController(
    text: widget.existing?.priceSixMonths?.toString() ?? '',
  );

  late String currency = widget.existing?.currency ?? 'EGP';
  late int defaultPlan =
      widget.existing?.defaultPricePlanIndex ??
          0; // 0 yearly · 1 six months · 2 monthly
  late String type = (widget.existing?.type ?? 'recorded').toLowerCase();
  int? teacherId;
  int? categoryId;
  bool published = false;
  bool isPrivate = false;
  bool allowResub = true;
  final _code = TextEditingController();

  List<AdminUser> teachers = [];
  List<AdminCategory> categories = [];
  bool busy = false;
  bool ready = false;

  bool get editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    teacherId = widget.existing?.teacherId;
    categoryId = widget.existing?.categoryId;
    published = widget.existing?.isPublished ?? false;
    _loadChoices();
  }

  Future<void> _loadChoices() async {
    final tch = await widget.provider.teacherChoices();
    final cat = await widget.provider.categoryChoices();
    Map<String, dynamic>? raw;
    if (widget.existing != null) {
      raw = await widget.provider.detailRaw(widget.existing!.id);
    }
    if (!mounted) return;
    setState(() {
      teachers = tch;
      categories = cat;
      if (raw != null) {
        isPrivate = raw['is_private'] == true;
        allowResub = raw['allow_resubscribe'] != false;
        _code.text = (raw['access_code'] ?? '').toString();
      }
      ready = true;
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _desc, _fees, _max, _monthly, _sixMonths, _code]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _nameError, _codeError, _priceError;

  Future<void> _submit({bool? publish}) async {
    final code = _code.text.trim();
    double? num(TextEditingController c) => c.text.trim().isEmpty ? null : double.tryParse(c.text.trim());
    final badPrice = [_monthly, _sixMonths].any((c) => c.text.trim().isNotEmpty && num(c) == null) ||
        (num(_fees) ?? -1) < 0;
    setState(() {
      _nameError = _name.text.trim().length < 2 ? 'admin_name_is_required'.tr : null;
      _codeError = isPrivate && code.isNotEmpty && !RegExp(r'^\d{6}$').hasMatch(code) ? 'admin_code_6_digits'.tr : null;
      _priceError = badPrice ? 'a2h2_price_invalid'.tr : null;
    });
    if (!_form.currentState!.validate() || _nameError != null || _codeError != null || _priceError != null) return;
    if (teacherId == null) {
      toast('admin_choose_a_teacher'.tr, error: true);
      return;
    }
    if (publish != null) published = publish;
    setState(() => busy = true);
    final body = <String, dynamic>{
      'name': _name.text.trim(),
      'description': _desc.text.trim().isEmpty ? null : _desc.text.trim(),
      'fees': double.tryParse(_fees.text.trim()) ?? 0, // YEARLY price
      // empty = the plan is not offered (null clears it on edit)
      'price_monthly': double.tryParse(_monthly.text.trim()),
      'price_six_months': double.tryParse(_sixMonths.text.trim()),
      'default_price_plan_index': defaultPlan,
      'currency': currency,
      'type': type,
      'teacher_id': teacherId,
      'category_id': categoryId,
      'max_students': int.tryParse(_max.text.trim()),
      'is_published': published,
      'is_private': isPrivate,
      'allow_resubscribe': allowResub,
      if (isPrivate && _code.text.trim().isNotEmpty)
        'access_code': _code.text.trim(),
    };
    final ok = editing
        ? await widget.provider.update(widget.existing!.id, body)
        : await widget.provider.create(body);
    if (!mounted) return;
    setState(() => busy = false);
    if (ok) Navigator.pop(context);
  }


  @override
  Widget build(BuildContext context) {
    final cur = currency;
    // the reference's course drawer (025): an icon header, the Basics / Prices / Access sections as cards, and
    // Save + Save and publish pinned at the bottom
    Widget pair(Widget a, Widget b) => LayoutBuilder(builder: (context, box) {
          if (box.maxWidth < AppWidth.control) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, b]);
          }
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: a),
            AppSpace.gapSm,
            Expanded(child: b),
          ]);
        });
    Widget price(TextEditingController ctl, String label, {bool required = false}) => AppField(
          controller: ctl,
          label: '$label ($cur)',
          required: required,
          keyboard: const TextInputType.numberWithOptions(decimal: true),
          ltr: true,
        );
    Widget segments<T>(String label, Map<T, String> options, T value, ValueChanged<T> onChanged) {
      final keys = options.keys.toList();
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          AppFieldLabel(label),
          AppTabs(
            expand: true,
            items: [for (final k in keys) AppTabItem(options[k]!)],
            index: keys.indexOf(value).clamp(0, keys.length - 1),
            onChanged: (i) => onChanged(keys[i]),
          ),
        ]),
      );
    }

    Widget section(String title, List<Widget> children) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.md),
          child: AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: AppType.section(context)),
              const SizedBox(height: AppSpace.sm),
              ...children,
            ]),
          ),
        );

    final teacherOptions = <int, String>{
      for (final u in teachers) u.id: u.name,
      if (editing && teacherId != null && !teachers.any((u) => u.id == teacherId))
        teacherId!: widget.existing!.teacherName,
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(editing ? 'a2h2_edit_course'.tr : 'a2h2_new_course'.tr, icon: Icons.menu_book_rounded),
        Flexible(
          child: !ready
              ? const SizedBox(height: AppSpace.xxxl * 3, child: AppListSkeleton(items: 3))
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.sm),
                  child: Form(
                    key: _form,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      section('a2h2_basics'.tr, [
                        AppField(
                          controller: _name,
                          label: 'a2h2_course_name'.tr,
                          required: true,
                          errorText: _nameError,
                          onChanged: (_) {
                            if (_nameError != null) setState(() => _nameError = null);
                          },
                        ),
                        AppField(controller: _desc, label: 'description'.tr, maxLines: 3),
                        pair(
                          AppPicker<int>(
                            label: '${'a2h2_teacher'.tr} *',
                            value: teacherId,
                            options: teacherOptions,
                            icon: Icons.school_outlined,
                            hint: 'admin_choose_teacher'.tr,
                            onChanged: (v) => setState(() => teacherId = v),
                          ),
                          AppPicker<int?>(
                            label: 'a2h2_category'.tr,
                            value: categoryId,
                            allowNone: true,
                            noneLabel: 'admin_none'.tr,
                            options: {for (final cat in categories) cat.id: cat.display},
                            onChanged: (v) => setState(() => categoryId = v),
                          ),
                        ),
                        const SizedBox(height: AppSpace.sm),
                        pair(
                          segments<String>(
                            'a2h2_type'.tr,
                            {
                              'live': 'session_type_live'.tr,
                              'recorded': 'session_type_recorded'.tr,
                              'both': 'a2h2_type_both'.tr,
                            },
                            type,
                            (v) => setState(() => type = v),
                          ),
                          AppNumberField(controller: _max, label: 'admin_max_students'.tr, min: 0),
                        ),
                      ]),
                      section('a2h2_prices'.tr, [
                        LayoutBuilder(builder: (context, box) {
                          final fields = [
                            price(_monthly, 'a2h2_monthly'.tr),
                            price(_sixMonths, 'a2h2_six_months'.tr),
                            price(_fees, 'a2h2_yearly'.tr, required: true),
                          ];
                          if (box.maxWidth < AppWidth.control) {
                            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: fields);
                          }
                          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            for (var i = 0; i < fields.length; i++) ...[
                              if (i > 0) AppSpace.gapSm,
                              Expanded(child: fields[i]),
                            ],
                          ]);
                        }),
                        if (_priceError != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpace.sm),
                            child: Text(_priceError!, style: AppType.meta(context).copyWith(color: context.colors.danger)),
                          ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpace.sm),
                          child: Text('price_plans_hint'.tr, style: AppType.meta(context)),
                        ),
                        segments<int>(
                          'a2h2_default_plan'.tr,
                          {2: 'a2h2_monthly'.tr, 1: 'a2h2_six_months'.tr, 0: 'a2h2_yearly'.tr},
                          defaultPlan,
                          (v) => setState(() => defaultPlan = v),
                        ),
                        segments<String>(
                          'currency_label'.tr,
                          const {'EGP': 'EGP', 'SAR': 'SAR', 'USD': 'USD'},
                          currency,
                          (v) => setState(() => currency = v),
                        ),
                      ]),
                      section('a2h2_access'.tr, [
                        AppSwitchTile(
                          title: 'a2h2_private_course'.tr,
                          subtitle: 'a2h2_private_course_d'.tr,
                          value: isPrivate,
                          onChanged: (v) => setState(() => isPrivate = v),
                        ),
                        if (isPrivate)
                          AppField(
                            controller: _code,
                            label: 'a2h2_access_code'.tr,
                            keyboard: TextInputType.number,
                            ltr: true,
                            maxLength: 6,
                            errorText: _codeError,
                            onChanged: (_) {
                              if (_codeError != null) setState(() => _codeError = null);
                            },
                          ),
                        AppSwitchTile(
                          title: 'admin_allow_resubscribe'.tr,
                          subtitle: 'admin_allow_resubscribe_hint'.tr,
                          value: allowResub,
                          onChanged: (v) => setState(() => allowResub = v),
                        ),
                      ]),
                    ]),
                  ),
                ),
        ),
        Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: context.colors.divider),
        Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Row(children: [
            Expanded(
              child: AppButton.primary(
                key: const ValueKey('course_form.save'),
                expand: true,
                label: 'a2h2_save'.tr,
                busy: busy,
                onPressed: !ready || busy ? null : () => _submit(),
              ),
            ),
            AppSpace.gapSm,
            AppButton.secondary(
              key: const ValueKey('course_form.save_publish'),
              label: published ? 'a2h2_save_draft'.tr : 'a2h2_save_publish'.tr,
              onPressed: !ready || busy ? null : () => _submit(publish: !published),
            ),
          ]),
        ),
      ],
    );
  }
}
