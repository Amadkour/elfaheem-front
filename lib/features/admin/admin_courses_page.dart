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
import 'package:flutter_education_app/design/app_data_table.dart' show AppRowAction;
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/design/master_detail/entity_detail_view.dart'
    show EntityDetailPart, EntityDetailView, EntityPanelAction;
import 'package:flutter_education_app/design/master_detail/entity_panel.dart' show EntityPanelMode;
import 'package:flutter_education_app/design/master_detail/entity_panel_controller.dart';
import 'package:flutter_education_app/design/master_detail/entity_specs.dart'
    show EntityProgress, mdAgo, mdCourseStatusLabel, mdStateLabel, mdStateTone, mdStudents;
import 'package:flutter_education_app/design/master_detail/master_detail_scaffold.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/features/courses/course_price_tag.dart' show coursePriceLabel;
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart' show currencySymbolFor;
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrencyX;
import 'admin_common.dart';
import 'admin_filter_models.dart';
import 'admin_filters.dart';
import 'admin_labels.dart';
import 'admin_page.dart';
import 'governance/gov_api.dart' show GovApi, kPublishQueueKey;
import 'governance/publish_queue_page.dart' show AdminPublishQueuePage;
import 'adm_kit.dart';
import 'sup/sup_parts_g.dart' show AdmSheetHead;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/stu_home_tokens.dart' show StuHome;
import 'package:flutter_education_app/design/master_detail/entity_navigator.dart' show EntityNavigator;
import 'sup/sup_kit.dart';
import 'admin_table_export.dart' show adminCourseStudentsExport, adminCoursesExport, exportPagedList;
import 'admin_bulk.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_table_export.dart' show showAppExportSheet;
import 'admin_models.dart';
import 'admin_providers.dart';
import 'package:flutter_education_app/design/app_kit.dart'
    show AppAreaScope, AppCard, AppDashSize, AppEmpty, AppField, AppFieldLabel, AppHeroStat, AppListSkeleton, AppPicker, AppSearchField, AppTabItem, AppTabs, AppUnderlineTabs, AppWidth;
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
  final _layout = AdmTableLayout('admin_courses');

  /// The row drawn as selected: the panel's, kept here so the table redraws only when it changes.
  int? _selected;

  /// The panel stands open: the keyboard's row stays selected after it closes.
  bool _open = false;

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

  List<AdmBulkAction> _bulkActions(List<AdminCourse> rows) {
    final picked = _pickedRows(rows);
    return [
      AdmBulkAction(label: 'publish_exam'.tr, icon: Icons.visibility_outlined, onTap: () => _bulkPublish(picked, true)),
      AdmBulkAction(label: 'admin_unpublish'.tr, icon: Icons.lock_outline_rounded, onTap: () => _bulkPublish(picked, false)),
      AdmBulkAction(
          label: 'md_p5_export'.tr,
          icon: Icons.file_download_outlined,
          strong: true,
          onTap: () => showAppExportSheet(context, adminCoursesExport([for (final c in picked) c.j]))),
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
    if (id == _selected && _panel.isOpen == _open) return;
    void apply() {
      if (!mounted) return;
      setState(() {
        _selected = _panel.selectedId;
        _open = _panel.isOpen;
      });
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
    _layout.dispose();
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

  List<AdmCol<AdminCourse>> _columns() => [
        AdmCol(id: 'title', label: 'md_kind_course'.tr, sortable: true, flex: 5, cell: (ctx, c) => _TitleCell(c)),
        AdmCol(
          label: 'admin_teacher'.tr,
          id: 'teacher',
          flex: 3,
          whileOpen: false,
          beside: true,
          cell: (ctx, c) => _LinkCell(_teacherRef(c)),
        ),
        AdmCol(
          id: 'students',
          label: 'md_stat_students'.tr,
          sortable: true,
          width: 92,
          cell: (ctx, c) => Text(mdStudents(c.studentsCount), style: AppType.row(ctx)),
        ),
        AdmCol(
          id: 'completion',
          label: 'md_stat_completion'.tr,
          sortable: true,
          width: 136,
          phone: false,
          whileOpen: false,
          cell: (ctx, c) => _CompletionCell(c),
        ),
        AdmCol(
          id: 'rating',
          label: 'md_stat_rating'.tr,
          sortable: true,
          width: 104,
          phone: false,
          whileOpen: false,
          cell: (ctx, c) => _RatingCell(c),
        ),
        AdmCol(
          id: 'price',
          label: 'admin_price'.tr,
          sortable: true,
          width: 100,
          phone: false,
          whileOpen: false,
          cell: (ctx, c) => Text(appDigits(_priceOf(c)), style: AppType.row(ctx)),
        ),
        AdmCol(id: 'status', label: 'status'.tr, flex: 3, cell: (ctx, c) => _badges(c)),
        AdmCol(
          id: 'income',
          label: 'admin_income'.tr,
          width: 112,
          minTable: 1180,
          phone: false,
          whileOpen: false,
          cell: (ctx, c) => Text(appDigits(ltrIsolate(money(c.income, c.currency))), style: AppType.row(ctx)),
        ),
        AdmCol(
          id: 'created',
          label: 'admin_filter_created'.tr,
          sortable: true,
          width: 104,
          minTable: 1280,
          phone: false,
          whileOpen: false,
          cell: (ctx, c) => Text(shortDate(c.createdAt), style: AppType.row(ctx)),
        ),
        // everything the row can do without opening it
        AdmCol(
          label: '',
          width: AppTouch.min + AppSpace.md,
          phone: false,
          whileOpen: false,
          cell: (ctx, c) => AdmRowMenu(items: [
            for (final a in _rowActions(c)) AdmMenuItem(icon: a.icon, label: a.label, onTap: a.onTap),
          ]),
        ),
      ];

  /// The search, then the publishing segments, the filter sheet (category, teacher, status, dates, the sort …) and the
  /// three dots (export, rows per page, columns, density).
  Widget _toolbar(BuildContext context, AdminCoursesProvider p) {
    final published = p.published;
    return AdmToolbar(
      search: AppSearchField(hint: 'a2h2_search_course'.tr, controller: _search, onChanged: p.setSearch),
      trailing: [
        AppTabs(
          hug: true,
          items: [AppTabItem('a2h2_all'.tr), AppTabItem('a2h2_published'.tr), AppTabItem('a2h2_drafts'.tr)],
          index: published == null ? 0 : (published ? 1 : 2),
          onChanged: (i) => p.setPublished(i == 0 ? null : i == 1),
        ),
        AdmFiltersChip(
          key: const ValueKey('courses_filters'),
          label: 'a2h2_filters'.tr,
          count: activeFilterCount(p, _courseSpecs, const {'published'}),
          onTap: () => showAdminFilterSheet(context, host: p, specs: _courseSpecs, sort: _courseSort),
        ),
      ],
      menu: AdmTableMenu(
          layout: _layout,
          columns: [for (final x in _columns().skip(1)) if (x.id != null) (x.id!, x.label)],
          items: [
            AdmMenuItem(
              icon: Icons.ios_share_rounded,
              label: 'md_p5_export'.tr,
              onTap: p.rows.isEmpty ? null : () => exportPagedList(context, p, adminCoursesExport),
            ),
            for (final n in const [20, 50, 100])
              AdmMenuItem(
                icon: Icons.format_list_numbered_rounded,
                label: 'ad6_rows'.tr.replaceAll('{n}', appNumber(n)),
                checked: p.pageSize == n,
                onTap: () => p.setPageSize(n),
              ),
          ],
        ),
    );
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
    final Widget rows;
    if (p.error != null && p.rows.isEmpty) {
      rows = ErrorRetry(message: p.error!, onRetry: p.refresh);
    } else if (!p.loaded && p.isLoading) {
      rows = const AppListSkeleton(items: 6);
    } else if (courses.isEmpty) {
      rows = p.hasActiveQuery
          ? AppEmpty(
              icon: Icons.search_off_rounded,
              title: 'ds_no_results'.tr,
              message: 'ds_no_results_hint'.tr,
              actionLabel: 'ds_clear_filters'.tr,
              onAction: () => _clearAll(p),
            )
          : AppEmpty(icon: Icons.auto_stories_outlined, title: 'admin_no_courses_found'.tr);
    } else {
      rows = AdmTable<AdminCourse>(
        layout: _layout,
        rows: courses,
        rowId: (c) => c.id,
        columns: _columns(),
        open: _open && _beside,
        selected: (c) => c.id == _selected,
        picked: _picked,
        onPicked: (s) => setState(() => _picked
          ..clear()
          ..addAll(s)),
        onHover: (c) => EntitiesApi.instance.prefetch(_refOf(c)),
        sort: _sortColumn(p.sort),
        ascending: _sortOfColumn[_sortColumn(p.sort)]?.$1 == p.sort,
        onSort: (k, asc) => _onSort(p, k, asc),
        onTap: (c) => _panel.open(_refOf(c)),
      );
    }

    Widget card(String income) => AdmListCard(children: [
          _toolbar(context, p),
          if (p.loaded)
            AdmFilterLine(
              chips: AdminActiveFilterChips(host: p, specs: _courseSpecs, sort: _courseSort, quickKeys: const {'published'}),
              count: _totalText(p.total),
              tooltip: income.isEmpty ? null : '${'a2h2_income_after_discounts'.tr} $income',
            ),
          if (_picked.isNotEmpty)
            AdmBulkBar(count: _picked.length, onClear: () => setState(_picked.clear), actions: _bulkActions(courses)),
          rows,
          if (p.loaded && p.total > 0)
            AdmPager(page: p.page, pages: p.pages, total: p.total, size: p.pageSize, onPage: p.goToPage),
        ]);

    // redesign A1 (AdmCourses list): the role's hero with the count and the income after discounts, Add a course
    // redesign A2x (AdmCourses list, reference 021): the kicker, "N courses, M of them published", the four state
    // figures, Waiting to publish + Add a course on the hero; the table's toolbar holds the publish-state segments,
    // Filters and Export; the count (and what every course earned) over the table
    final all = _counts['published'] != null && _counts['draft'] != null
        ? _counts['published']! + _counts['draft']!
        : (p.hasActiveQuery ? null : p.total);
    final review = _counts['review'];
    final income = [for (final e in p.incomeByCurrency.entries) ltrIsolate(money(e.value, e.key))].join(' · ');
    Widget page(Widget? pane) => SupPage(
      role: admRole(context),
      ride: true,
      helpPageId: 'admin.courses',
      title: 'a1_courses'.tr,
      kicker: 'a1_courses'.tr,
      headline: all == null
          ? 'a1_courses'.tr
          : _counts['published'] == null
              ? _totalText(all)
              : '${_totalText(all)}، ${'a2h2_of_them_published'.tr.replaceAll('{n}', appNumber(_counts['published']!))}',
      line: 'a2h2_courses_line'.tr,
      showBack: !widget.embedded,
      width: AppWidth.full,
      onRefresh: _reload,
      stats: [
        if (_counts['published'] != null) AppHeroStat(value: appNumber(_counts['published']!), label: 'a2h2_published'.tr),
        if (_counts['draft'] != null) AppHeroStat(value: appNumber(_counts['draft']!), label: 'a2h2_draft'.tr),
        if (_counts['completed'] != null) AppHeroStat(value: appNumber(_counts['completed']!), label: 'a2h2_completed'.tr),
        if (review != null) AppHeroStat(value: appNumber(review), label: 'a2h2_waiting_publish'.tr),
      ],
      actions: [
        if (review != null)
          SupHeroButton(
            label: review > 0 ? '${'a2h2_waiting_publish'.tr} ${appNumber(review)}' : 'a2h2_waiting_publish'.tr,
            icon: Icons.fact_check_outlined,
            onTap: () async {
              await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AdminPublishQueuePage()));
              if (mounted) _reload();
            },
          ),
        SupHeroButton(
          key: const ValueKey('courses_add'),
          hot: true,
          label: 'a2h2_add_course'.tr,
          icon: Icons.add_rounded,
          onTap: () => _openCourseForm(context, p),
        ),
      ],
      body: AdmSplit(
        fill: true,
        pane: pane,
        children: (context, split) => [card(income)],
      ),
    );
    return LayoutBuilder(builder: (context, box) {
      _beside = MasterDetailScaffold.modeFor(box.maxWidth) == EntityPanelMode.inline;
      return MasterDetailScaffold(
        controller: _panel,
        pageBuilder: (context, pane) => page(pane),
        rootLabel: 'a2h2_course_details'.tr,
        deepLinks: widget.embedded,
        actions: _panelActions,
        detailBuilder: _detail,
      );
    });
  }

  /// The open course stands beside the list (its wide columns leave), not over it.
  bool _beside = true;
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
    final facts = _factsOf(course);
    return Padding(
      padding: EdgeInsets.zero,
      child: Row(children: [
        AdmBook(seed: course.id, url: course.imageUrl),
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
    return Semantics(
      link: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.chip),
        onTap: () => EntityNavigator.open(context, ref),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
          child: Text(ref.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: context.colors.textDark)),
        ),
      ),
    );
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
      label: '${'md_stat_rating'.tr} ${appNumber(r, decimals: 1)}, ${course.ratingCount}',
      excludeSemantics: true,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.star_rounded, size: AppIconSize.sm, color: context.colors.warning),
        const SizedBox(width: AppSpace.xxs),
        Flexible(
          child: Text('${appNumber(r, decimals: 1)} (${appNumber(course.ratingCount)})',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
        ),
      ]),
    );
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
    _studentsFull = PageStorage.maybeOf(context)?.readState(context, identifier: '$_tabId.full') == true;
    if (_tab == 1 && !_studentsFull && _students == null) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _loadStudents() : null);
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

  /// The panel's Students tab in its long form: search, sort, every state and each student's history.
  bool _studentsFull = false;

  void _showFull(bool v) {
    setState(() => _studentsFull = v);
    if (!v && _students == null) _loadStudents();
    if (_inPanel) PageStorage.maybeOf(context)?.writeState(context, v, identifier: '$_tabId.full');
  }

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
    if (_inPanel) PageStorage.maybeOf(context)?.writeState(context, i, identifier: _tabId);
    if (i == 1 && _students == null) _loadStudents();
  }

  /// The panel's tab bodies: Overview (the figures, then the standard insight, trend and reasons, then plans and
  /// payments) and Students (the standard students section: state chips, search, rows that open the student, the
  /// scroll kept across Back) are the standard detail's parts; Management is the sheet's.
  Widget _panelBody(AdminCourse co, AdminCoursesProvider p) {
    const pad = EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, AppSpace.lg);
    final ref = widget.entity ?? EntityRef(EntityKind.course, widget.id);
    switch (_tab) {
      case 1 when !_studentsFull:
        return ListView(key: PageStorageKey('md.course.students.list.${widget.id}'), padding: pad, children: _studentsTab(co));
      case 1:
        return EntityDetailView(
          key: ValueKey('md.course.students.${widget.id}'),
          entity: ref,
          controller: widget.panel,
          parts: const {EntityDetailPart.sections},
          scrollId: '.students',
          lead: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AdmLink(label: 'ad6_short_list'.tr, onTap: () => _showFull(false)),
            ),
          ],
          padding: pad,
        );
      case 2:
        return ListView(
          key: PageStorageKey('md.course.manage.${widget.id}'),
          padding: pad,
          children: _manageTab(co, p),
        );
      default:
        return EntityDetailView(
          key: ValueKey('md.course.overview.${widget.id}'),
          entity: ref,
          controller: widget.panel,
          parts: const {EntityDetailPart.insight, EntityDetailPart.blocks},
          lead: [..._overviewTab(co), const SizedBox(height: AppSpace.md)],
          tail: [const SizedBox(height: AppSpace.md), ..._overviewMore(co)],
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
      _ => [..._overviewTab(co), const SizedBox(height: AppSpace.md), ..._overviewMore(co)],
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

  /// The tinted head (the book, the name, the category and the teacher, previous / next / close), the state badges,
  /// Edit · Course page · Publish, then the three tabs.
  Widget _head(AdminCourse co, AdminCoursesProvider p) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final sub = [?_categoryRef(co)?.name, if (co.teacherName.isNotEmpty) co.teacherName].join('، ');
    final panel = widget.panel;
    final narrow = MediaQuery.sizeOf(context).width < AppWidth.strip;
    final buttons = [
      AppButton.primary(
        key: const ValueKey('course_manage_edit'),
        label: 'btn_edit'.tr,
        icon: Icons.edit_outlined,
        size: AppButtonSize.sm,
        expand: true,
        onPressed: () => _exit(_ManageExit.edit),
      ),
      AppButton.secondary(
        key: const ValueKey('course_manage_page'),
        label: 'ad6_course_page'.tr,
        icon: Icons.visibility_outlined,
        size: AppButtonSize.sm,
        expand: true,
        onPressed: () => EntityNavigator.openFullPage(context, widget.entity ?? _refOf(co)),
      ),
      AppButton.secondary(
        key: const ValueKey('course_manage_publish'),
        label: co.isPublished ? 'admin_unpublish'.tr : 'publish_exam'.tr,
        icon: co.isPublished ? Icons.lock_outline_rounded : Icons.visibility_rounded,
        size: AppButtonSize.sm,
        expand: true,
        onPressed: () async {
          final ok = await p.update(co.id, {'is_published': !co.isPublished});
          if (ok && mounted) _exit(_ManageExit.done); // the sheet: back to the list; the panel: read again
        },
      ),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Container(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.ml, AppSpace.md, AppSpace.sm, AppSpace.md),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.alphaBlend(set.tint.withValues(alpha: .5), c.cardBg), c.cardBg],
          ),
          border: Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline)),
        ),
        child: Row(children: [
          AdmBook(seed: co.id, url: co.imageUrl, height: AppTouch.min + AppSpace.xs),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(_nameOf(co), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
              if (sub.isNotEmpty) Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
          if (panel != null && panel.siblings.length > 1) ...[
            AdmSquare(
                key: const ValueKey('md.previous'),
                icon: Icons.keyboard_arrow_up_rounded,
                label: 'md_previous'.tr,
                onTap: panel.hasPrevious ? panel.previous : null),
            AdmSquare(
                key: const ValueKey('md.next'),
                icon: Icons.keyboard_arrow_down_rounded,
                label: 'md_next'.tr,
                onTap: panel.hasNext ? panel.next : null),
          ],
          if (panel == null || !narrow)
            AdmSquare(
              key: ValueKey(panel == null ? 'course_manage_close' : 'md.close'),
              icon: Icons.close_rounded,
              label: 'close'.tr,
              onTap: () => panel == null ? Navigator.pop(context, _ManageExit.done) : panel.close(),
            ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.ml, StuHome.cardInnerGap, AppSpace.ml, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
            for (final (label, tone) in _badgesOf(co)) AppStatusBadge(label: label, tone: tone, dense: true),
            if (_typeOf(co) != null) AppStatusBadge(label: _typeOf(co)!, dense: true),
          ]),
          const SizedBox(height: AppSpace.xs),
          LayoutBuilder(
            builder: (context, box) => box.maxWidth < AppWidth.control
                ? Column(children: [
                    Row(children: [Expanded(child: buttons[0]), AppSpace.gapXs, Expanded(child: buttons[1])]),
                    buttons[2],
                  ])
                : Row(children: [
                    Expanded(flex: 4, child: buttons[0]),
                    AppSpace.gapXs,
                    Expanded(flex: 5, child: buttons[1]),
                    AppSpace.gapXs,
                    Expanded(flex: 5, child: buttons[2]),
                  ]),
          ),
        ]),
      ),
      Container(
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline))),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
        child: AppUnderlineTabs(
          items: [AppTabItem('a2j_cd_overview'.tr), AppTabItem('a2j_cd_students'.tr), AppTabItem('a2j_cd_manage'.tr)],
          index: _tab,
          onChanged: _openTab,
        ),
      ),
    ]);
  }

  // ── Overview ──────────────────────────────────────────────────────────────
  /// The design's blocks: performance, plans and prices, the latest subscribers, the exams in figures. The parts of
  /// `performance` / `recent_students` / `exams_summary` a server does not send yet are left out (need_adm.md).
  List<Widget> _overviewTab(AdminCourse co) {
    final rating = co.ratingAvg;
    final perf = asMap(raw['performance']);
    final exams = asMap(raw['exams_summary']);
    final recent = [for (final r in (raw['recent_students'] as List? ?? const [])) asMap(r)];
    final active = perf['active'], lessons = perf['lessons'], live = perf['live_lessons'];
    final symbol = currencySymbolFor(co.currency);
    final plans = [
      for (final o in co.priceOptions)
        (asStr(o['plan']), money(asDouble(o['final_price']), symbol), asBool(o['discount_active']) ? money(asDouble(o['price'])) : null),
    ];
    final def = asStr(raw['default_plan'], const ['yearly', 'six_months', 'monthly'][co.defaultPricePlanIndex.clamp(0, 2)]);
    final c = context.colors;
    return [
      _CoursePerformance(recent: perf.isNotEmpty, tiles: [
        (
          'admin_students'.tr,
          [appNumber(co.studentsCount), if (active != null) 'ad6_active_n'.tr.replaceAll('{n}', appNumber(asInt(active)))].join('، '),
        ),
        ('a2j_cd_completion'.tr, appPercent(co.completionRate.round())),
        (
          'a2j_cd_rating'.tr,
          rating == null || co.ratingCount == 0
              ? '—'
              : '${appNumber(rating, decimals: 1)} (${appNumber(co.ratingCount)})',
        ),
        if (perf['finished'] != null)
          ('ad6_finished'.tr, appNumber(asInt(perf['finished'])))
        else
          ('a2j_cd_withdrawn'.tr, appNumber(co.withdrawnCount)),
        if (perf['new'] != null)
          ('ad6_new'.tr, ltrIsolate('+${appNumber(asInt(perf['new']))}'))
        else
          ('a2j_cd_progress'.tr, appPercent(co.avgProgress.round())),
        if (lessons != null)
          (
            'ad6_lessons'.tr,
            [appNumber(asInt(lessons)), if (live != null && asInt(live) > 0) 'ad6_live_n'.tr.replaceAll('{n}', appNumber(asInt(live)))].join('، '),
          )
        else
          ('a2j_cd_income'.tr, appDigits(money(co.income, co.currency))),
      ]),
      const SizedBox(height: AppSpace.md),
      AdmSecHeading(
        title: 'a2j_cd_plans'.tr,
        note: plans.isEmpty ? null : 'ad6_default_is'.tr.replaceAll('{x}', planLabel(def)),
        trailing: co.discountActive
            ? AppStatusBadge(
                label: ltrIsolate('-${appPercent(co.discountPercentage.round())}'), tone: AppTone.warning, dense: true)
            : null,
      ),
      const SizedBox(height: AppSpace.xs),
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (plans.isEmpty)
            Expanded(child: _PriceTile(label: 'admin_list_price'.tr, value: appDigits(money(co.finalPrice, symbol)), on: true)),
          for (var i = 0; i < plans.length; i++) ...[
            if (i > 0) AppSpace.gapXs,
            Expanded(
              child: _PriceTile(
                label: plans[i].$1 == def ? '${planLabel(plans[i].$1)}، ${'ad6_default'.tr}' : planLabel(plans[i].$1),
                value: appDigits(plans[i].$2),
                was: plans[i].$3 == null ? null : appDigits(plans[i].$3!),
                on: plans[i].$1 == def,
              ),
            ),
          ],
        ]),
      ),
      if (recent.isNotEmpty) ...[
        const SizedBox(height: AppSpace.md),
        AdmSecHeading(title: 'ad6_recent_students'.tr, trailing: AdmLink(label: 'ad6_all_students'.tr, onTap: () => _openTab(1))),
        for (var i = 0; i < recent.length && i < 3; i++)
          Container(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            decoration: BoxDecoration(
              border: i == recent.length - 1 || i == 2 ? null : Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline)),
            ),
            child: Row(children: [
              AdmAvatar(name: asStr(recent[i]['name']), url: asStrOrNull(recent[i]['image_url']), seed: asInt(recent[i]['id']), size: AppSpace.xl),
              AppSpace.gapSm,
              Expanded(child: Text(asStr(recent[i]['name']), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context))),
              if (asStrOrNull(recent[i]['plan']) != null) AppStatusBadge(label: planLabel(asStr(recent[i]['plan'])), dense: true),
              AppSpace.gapXs,
              Text(mdAgo(DateTime.tryParse('${recent[i]['at']}')), style: AppType.meta(context)),
            ]),
          ),
      ],
      if (exams.isNotEmpty) ...[
        const SizedBox(height: AppSpace.md),
        AdmSecHeading(title: 'ad6_exams'.tr),
        const SizedBox(height: AppSpace.xs),
        AdmFactGrid(facts: [
          AdmFact(label: 'ad6_exams_published'.tr, value: appNumber(asInt(exams['published']))),
          AdmFact(label: 'ad6_exams_average'.tr, value: exams['average'] == null ? '—' : appPercent(asDouble(exams['average']).round())),
        ]),
      ],
    ];
  }

  /// What the admin also sees here: the money, the payments, the course's exams with New exam.
  List<Widget> _overviewMore(AdminCourse co) {
    final c = context.colors;
    return [
      SupCard(
        title: 'a2j_cd_money'.tr,
        child: Column(children: [
          KeyValue('admin_income_after_discount'.tr, appDigits(money(co.income, co.currency))),
          KeyValue('admin_collected_from_students_incl_fees'.tr, appDigits(money(co.collected, co.currency))),
          KeyValue('admin_effective_platform_fee'.tr, appPercent(co.paymentSettings.effectiveFeePercent, decimals: 1)),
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
    final shown = switch (_studentFilter) {
      1 => rows.where((r) => !_ended(r.enrollment.state)).toList(),
      2 => rows.where((r) => _ended(r.enrollment.state)).toList(),
      _ => rows,
    };
    return [
      Row(children: [
        Expanded(
          child: AppTabs(
            expand: true,
            items: [
              AppTabItem('${'a2j_cd_all'.tr} ${appNumber(rows.length)}'),
              AppTabItem('a2j_cd_active'.tr),
              AppTabItem('a2j_cd_ended'.tr),
            ],
            index: _studentFilter,
            onChanged: (i) => setState(() => _studentFilter = i),
          ),
        ),
        AppSpace.gapXs,
        if (_inPanel)
          AdmSquare(
            key: const ValueKey('course_students_full'),
            icon: Icons.manage_search_rounded,
            label: 'ad6_search_history'.tr,
            onTap: () => _showFull(true),
          ),
        AdmSquare(
          icon: Icons.file_download_outlined,
          label: 'md_p5_export'.tr,
          onTap: rows.isEmpty ? null : () => showAppExportSheet(context, adminCourseStudentsExport(_nameOf(co), rows)),
        ),
      ]),
      const SizedBox(height: AppSpace.xxs),
      if (shown.isEmpty)
        AppEmpty(icon: Icons.groups_rounded, title: 'a2j_cd_no_students'.tr)
      else
        for (var i = 0; i < shown.length; i++) ...[
          _StudentRow(
            row: shown[i],
            last: i == shown.length - 1,
            onTap: () => widget.panel != null ? widget.panel!.push(shown[i].subject) : EntityNavigator.open(context, shown[i].subject),
          ),
        ],
    ];
  }

  // ── Management ────────────────────────────────────────────────────────────
  List<Widget> _manageTab(AdminCourse co, AdminCoursesProvider p) {
    final private = raw['is_private'] == true;
    final code = (raw['access_code'] ?? '').toString();
    Widget gap() => const SizedBox(height: StuHome.cardInnerGap);
    final completed = co.status == 'completed';
    return [
      AdmSecHeading(title: 'a2j_cd_code'.tr, note: 'a2j_cd_code_d'.tr),
      AppSwitchTile(
        dense: true,
        title: 'admin_private_course'.tr,
        value: private,
        onChanged: (v) async {
          if (await p.update(co.id, {'is_private': v})) await _load();
        },
      ),
      if (private)
        Wrap(
          spacing: AppSpace.sm,
          runSpacing: AppSpace.xs,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _CodeDigits(code: code),
            AppButton.secondary(
              key: const ValueKey('course_new_code'),
              label: 'a2j_cd_new_code'.tr,
              icon: Icons.autorenew_rounded,
              size: AppButtonSize.sm,
              onPressed: () => _changeCode(co.id),
            ),
          ],
        ),
      gap(),
      AdmSecHeading(title: 'a2j_cd_methods'.tr, note: 'a2j_cd_methods_d'.tr),
      AppSwitchTile(
        dense: true,
        title: 'admin_restrict_payment_methods'.tr,
        value: restrictMethods,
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
      const SizedBox(height: AppSpace.xs),
      Text('admin_instapay_is_only_shown_for_egp_courses'.tr, style: AppType.meta(context)),
      gap(),
      ChoiceRow<String?>(
        label: 'admin_card_gateway'.tr,
        options: {null: 'admin_system_default'.tr, 'moyasar': 'Moyasar', 'paymob': 'Paymob'},
        value: provider,
        onChanged: (v) => setState(() => provider = v),
      ),
      AppNumberField(controller: _fee, label: 'admin_platform_fee_empty_default'.tr, min: 0, max: 100, decimals: 2),
      const SizedBox(height: AppSpace.sm),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: AppButton.primary(
          key: const ValueKey('course_save_payment'),
          label: 'admin_save_payment_settings'.tr,
          icon: Icons.check_rounded,
          size: AppButtonSize.sm,
          busy: saving,
          onPressed: _savePayment,
        ),
      ),
      gap(),
      AppSwitchTile(
        key: const ValueKey('course_manage_state'),
        title: 'ad6_course_done'.tr,
        subtitle: 'ad6_course_done_d'.tr,
        value: completed,
        onChanged: (v) async {
          if (await p.update(co.id, {'status': v ? 'completed' : 'in_progress'})) await _afterChange();
        },
      ),
      AppSwitchTile(
        title: 'admin_allow_resubscribe'.tr,
        subtitle: 'admin_allow_resubscribe_hint'.tr,
        value: raw['allow_resubscribe'] != false,
        onChanged: (v) async {
          if (await p.update(co.id, {'allow_resubscribe': v})) await _load();
        },
      ),
      gap(),
      AdmDangerZone(title: 'course_move_to_trash'.tr, line: 'ad6_trash_d'.tr, actions: [
        AppButton.danger(
          label: 'course_move_to_trash'.tr,
          icon: Icons.delete_outline_rounded,
          size: AppButtonSize.sm,
          onPressed: () async {
            final ok = await confirm(context,
                message: 'course_trash_confirm'.tr, danger: true, confirmLabel: 'course_move_to_trash'.tr);
            if (!ok) return;
            if (await p.remove(co.id, force: true) && mounted) _exit(_ManageExit.trashed);
          },
        ),
      ]),
    ];
  }
}

/// The Overview's "Course performance" card on the forward gradient: six figures two to a row.
class _CoursePerformance extends StatelessWidget {
  const _CoursePerformance({required this.tiles, this.recent = false});

  final List<(String label, String value)> tiles;

  /// The figures of the last 30 days came with the course.
  final bool recent;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    final ink = kit.hotFg;
    final glass = context.colors.onHero.withValues(alpha: .28);
    Widget tile((String, String) t) => Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
          decoration: BoxDecoration(color: glass, borderRadius: BorderRadius.circular(AppRadius.control)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(t.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: ink)),
            Row(children: [
              if (t.$1 == 'a2j_cd_rating'.tr && t.$2 != '—') ...[Icon(Icons.star_rounded, size: AppIconSize.sm, color: ink), const SizedBox(width: AppSpace.hair)],
              Flexible(child: Text(t.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: ink))),
            ]),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(gradient: kit.hotButton, borderRadius: BorderRadius.circular(AppSpace.ml)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: Text('a2j_cd_perf'.tr, style: AppType.section(context).copyWith(color: ink))),
          if (recent)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs + AppSpace.hair, vertical: AppSpace.xxs),
              decoration: BoxDecoration(color: glass, borderRadius: BorderRadius.circular(AppRadius.pill)),
              child: Text('ad6_last_30'.tr, style: AppType.meta(context).copyWith(color: ink, fontWeight: FontWeight.w700)),
            ),
        ]),
        const SizedBox(height: AppSpace.sm),
        for (var i = 0; i < tiles.length; i += 2) ...[
          if (i > 0) const SizedBox(height: AppSpace.xs),
          Row(children: [
            Expanded(child: tile(tiles[i])),
            AppSpace.gapXs,
            Expanded(child: i + 1 < tiles.length ? tile(tiles[i + 1]) : const SizedBox.shrink()),
          ]),
        ],
      ]),
    );
  }
}

/// One plan of "Plans and prices": its name, the price, the price before a discount struck through.
class _PriceTile extends StatelessWidget {
  const _PriceTile({required this.label, required this.value, this.was, this.on = false});

  /// The default plan.
  final bool on;

  final String label, value;
  final String? was;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
      decoration: BoxDecoration(
        color: on ? Color.alphaBlend(AppAreaScope.of(context).tint.withValues(alpha: .4), c.cardBg) : c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: on ? AppAreaScope.of(context).mark : c.kit.line, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        Text(value, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700)),
        if (was != null)
          Text(was!,
              style: AppType.meta(context).copyWith(decoration: TextDecoration.lineThrough, color: c.textLight)),
      ]),
    );
  }
}

/// A student of the Students tab: the name over when they joined, how far they are, the state; a tap opens the student.
class _StudentRow extends StatelessWidget {
  const _StudentRow({required this.row, required this.last, required this.onTap});

  final EnrollmentRow row;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final e = row.enrollment;
    final name = row.subject.name;
    final plan = asStr(asMap(row.json['subscription'])['plan'], asStr(row.json['plan']));
    final line = [
      if (plan.isNotEmpty && plan != '—') planLabel(plan),
      if (e.enrolledAt != null) 'a2j_cd_joined'.tr.replaceAll('{d}', appDigits(AppTime.date(e.enrolledAt!))),
    ].join('، ');
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: AppTouch.min + AppSpace.sm),
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
        decoration: last ? null : BoxDecoration(border: Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline))),
        child: Row(children: [
          AdmAvatar(name: name, url: row.subject.imageUrl, seed: row.subject.id, size: AppTouch.min - AppSpace.md),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(name.isEmpty ? '#${appNumber(row.subject.id)}' : name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
              if (line.isNotEmpty) Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
          AppSpace.gapSm,
          SizedBox(
            width: AppTouch.min + AppSpace.md,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: LinearProgressIndicator(
                value: ((e.progress ?? 0) / 100).clamp(0, 1).toDouble(),
                minHeight: AppSpace.xxs + AppSpace.hair,
                backgroundColor: set.tint,
                color: set.mark,
              ),
            ),
          ),
          AppSpace.gapSm,
          AppStatusBadge(label: mdStateLabel(e.state), tone: mdStateTone(e.state), dense: true),
        ]),
      ),
    );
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
    text: widget.existing == null ? '' : widget.existing!.fees.toString(),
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

  /// Who the course is for; only on a server that keeps it (its rows then name it, need_adm.md).
  late final bool _hasAudience = widget.provider.courses.any((c) => c.j.containsKey('audience'));
  late String audience = asStr(widget.existing?.j['audience'], 'all');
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
        (_fees.text.trim().isNotEmpty && (num(_fees) ?? -1) < 0);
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
      if (_hasAudience) 'audience': audience,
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
    Widget price(TextEditingController ctl, String label) => AppField(
          controller: ctl,
          label: label,
          suffix: Padding(
            padding: const EdgeInsetsDirectional.only(start: AppSpace.xs, end: AppSpace.sm),
            child: Align(widthFactor: 1, heightFactor: 1, child: Text(cur, style: AppType.meta(context))),
          ),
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
          child: Container(
            padding: const EdgeInsets.all(AppSpace.md),
            decoration: BoxDecoration(
              color: context.colors.kit.well,
              borderRadius: BorderRadius.circular(AppRadius.tile),
              border: Border.all(color: context.colors.kit.line, width: AppBorder.hairline),
            ),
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
        AdmSheetHead(
            icon: Icons.menu_book_rounded,
            title: editing ? 'a2h2_edit_course'.tr : 'a2h2_new_course'.tr,
            onClose: () => Navigator.pop(context)),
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
                        if (_hasAudience)
                          segments<String>(
                            'ad6_audience'.tr,
                            {'all': 'ad6_audience_all'.tr, 'male': 'ad6_audience_male'.tr, 'female': 'ad6_audience_female'.tr},
                            audience,
                            (v) => setState(() => audience = v),
                          ),
                      ]),
                      section('a2h2_prices'.tr, [
                        LayoutBuilder(builder: (context, box) {
                          final fields = [
                            price(_monthly, 'a2h2_monthly'.tr),
                            price(_sixMonths, 'a2h2_six_months'.tr),
                            price(_fees, 'a2h2_yearly'.tr),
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
