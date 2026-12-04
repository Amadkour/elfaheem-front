// lib/features/admin/admin_users_page.dart — students & teachers (list, detail, control).
//
// D-290: a row opens the connected detail panel (MasterDetailScaffold: the student's / teacher's courses, history,
// payments …, every related entity a link). A student and a teacher are managed inside that detail
// (admin_student_manage.dart, AdminTeacherManage), on every host of the panel.
library;

import 'dart:async';
import 'dart:math' show Random;

import 'package:flutter_education_app/features/profile/study_profile/study_profile_model.dart' show StudyProfile;
import 'admin_study_profile_settings_page.dart' show StudyProfileSection;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_number_field.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:provider/provider.dart';

import '../../utils/widget/phone_field.dart';
import 'admin_common.dart';
import 'admin_filter_models.dart';
import 'admin_filters.dart';
import 'admin_page.dart';
import 'adm_kit.dart' show admRole;
import 'sup/sup_kit.dart';
import 'admin_table_export.dart' show adminUsersExport, exportPagedList;
import 'admin_bulk.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_table_export.dart' show showAppExportSheet;
import 'package:flutter_education_app/design/master_detail/entity_viewer_actions.dart' show showEntityMessageManySheet;
import 'admin_models.dart';
import 'admin_providers.dart';
import 'admin_view_as_page.dart' show startViewAs;
import 'admin_mfa_page.dart' show confirmResetUserMfa, mfaResetLabel;
import '../auth/auth_provider.dart' show MyAuthProvider;
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter_education_app/design/master_detail/entity_navigator.dart';
import 'package:flutter_education_app/core/entities/entities_api.dart';
import 'package:flutter_education_app/core/entities/entity_models.dart' show EntitySummary;
import 'admin_send_message_page.dart' show AdminSendMessagePage;
import 'admin_account_fee_widgets.dart' show accountFeeRoles, accountFeeStatus, accountFeeStatusLabel;
import 'admin_account_approval.dart' show AdminPendingAccountsPage, approvalStatus, decideAccount;
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/design/master_detail/entity_detail_view.dart' show EntityPanelAction;
import 'package:flutter_education_app/design/master_detail/entity_panel_controller.dart';
import 'package:flutter_education_app/design/master_detail/master_detail_scaffold.dart';
import 'package:flutter_education_app/design/app_badges.dart';
import 'package:flutter_education_app/design/app_buttons.dart';
import 'package:flutter_education_app/design/app_data_table.dart';
import 'package:flutter_education_app/design/app_inputs.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppEmpty, AppHeroStat, AppListSkeleton, AppTabItem, AppTabs, AppWidth, showAppNotice;
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/attention/attention_service.dart';
import 'package:flutter_education_app/design/master_detail/entity_specs.dart' show mdAgo;
import 'package:flutter_education_app/features/teachers/teacher_review_admin.dart' show TeacherReviewPage;
import 'sup/sup_parts_g.dart';
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/design/app_username.dart' show usernameFrom;
import '../auth/username.dart' show UsernameError;
import '../auth/username_field.dart' show UsernameStatus;
import 'admin_username_field.dart';
import 'package:flutter_education_app/design/app_side_sheet.dart' show AppSheetMode;

class AdminUsersPage extends StatelessWidget {
  const AdminUsersPage({super.key, required this.role, this.embedded = false, this.autoAdd = false});

  /// Opens the new-account form as the page opens (the home's "Add a student" shortcut).
  final bool autoAdd;

  /// 'student' | 'teacher'
  final String role;

  /// true when shown as a tab inside the dashboard shell (no Back).
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AdminUsersProvider(role)..refresh(),
      child: _UsersView(role: role, embedded: embedded, autoAdd: autoAdd),
    );
  }
}

class _UsersView extends StatefulWidget {
  const _UsersView({required this.role, required this.embedded, this.autoAdd = false});

  final String role;
  final bool embedded;
  final bool autoAdd;

  @override
  State<_UsersView> createState() => _UsersViewState();
}

class _UsersViewState extends State<_UsersView> {
  bool get isStudent => widget.role == 'student';

  EntityKind get _kind => isStudent ? EntityKind.student : EntityKind.teacher;

  /// The detail panel of the list (D-290).
  late final EntityPanelController _panel = EntityPanelController(rowKind: _kind);

  EntityRef _refOf(AdminUser u) => EntityRef(_kind, u.id, label: u.name, imageUrl: u.imageUrl);

  /// The rows ticked in the table (bulk actions, D-290 phase 8).
  final Set<Object> _picked = {};

  List<AdminUser> _pickedRows(List<AdminUser> rows) => [
        for (final u in rows)
          if (_picked.contains(u.id)) u,
      ];

  Future<void> _bulkActive(List<AdminUser> rows, bool active) async {
    final label = (active ? 'admin_activate_account' : 'admin_deactivate_account').tr;
    if (!await confirmAdminBulk(context, label, rows.length, danger: !active) || !mounted) return;
    final p = context.read<AdminUsersProvider>();
    await runAdminBulk([for (final u in rows) u.id], (id) => ApiClient.instance.put('/api/v1/admin/users/$id', body: {'is_active': active}),
        refresh: p.refresh);
    if (mounted) setState(_picked.clear);
  }

  List<Widget> _bulkActions(List<AdminUser> rows) {
    final picked = _pickedRows(rows);
    // the reference's order: Activate, Deactivate, Message, Export selected
    return [
      adminBulkButton('a2g_bulk_activate'.tr, Icons.check_rounded, () => _bulkActive(picked, true)),
      adminBulkButton('a2g_bulk_deactivate'.tr, Icons.lock_outline_rounded, () => _bulkActive(picked, false)),
      if (isStudent)
        adminBulkButton('a2g_bulk_message'.tr, Icons.send_rounded,
            () => showEntityMessageManySheet(context, [for (final u in picked) _refOf(u)])),
      adminBulkButton('a2g_bulk_export'.tr, Icons.download_rounded,
          () => showAppExportSheet(context, adminUsersExport(widget.role, [for (final u in picked) u.j]))),
    ];
  }

  /// The row drawn as selected: the panel's, kept here so the table redraws only when it changes.
  int? _selected;

  /// The panel's revision this list has seen: a change made in the detail reloads the rows behind it.
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    _panel.addListener(_panelChanged);
    if (widget.autoAdd) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openForm(context, context.read<AdminUsersProvider>());
      });
    }
  }

  void _panelChanged() {
    if (_panel.revision != _revision) {
      _revision = _panel.revision;
      context.read<AdminUsersProvider>().refresh();
    }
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
  void dispose() {
    _counts.dispose();
    _panel.removeListener(_panelChanged);
    _panel.dispose();
    super.dispose();
  }

  /// The panel's quick action: View as (super admins). Management is part of each detail.
  List<EntityPanelAction> _panelActions(
      BuildContext context, AdminUsersProvider p, bool canViewAs, EntityRef ref, EntitySummary? s) {
    if (!ref.isPerson) return const [];
    // a managed student's detail brings its own View as (StudentManage): offering it here too drew it twice
    final managed = ref.kind == EntityKind.student && (s?.can.manage ?? false);
    return [
      if (canViewAs && !managed)
        EntityPanelAction(
          icon: Icons.visibility_rounded,
          label: 'view_as_user'.tr,
          onPressed: () => startViewAs(Navigator.of(context, rootNavigator: true),
              id: ref.id, name: ref.name, role: ref.kind.name),
        ),
    ];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // the shell's Refresh reloads the list in place: filters, search text and scroll stay
    AdminRefreshScope.register(context, _reload);
  }

  /// The hero's figures (redesign: the reference's four counts).
  late final AdmUserCounts _counts = AdmUserCounts(widget.role)..load();

  Future<void> _reload() async {
    unawaited(_counts.load());
    await context.read<AdminUsersProvider>().refresh();
  }

  /// The server's sort value -> the table column it belongs to.
  String? _sortKey(String? s) {
    if (s == null) return null;
    if (s.startsWith('name')) return 'name';
    if (s == 'newest' || s == 'oldest') return 'joined';
    if (s == 'last_login') return 'last_login';
    return null;
  }

  void _onSort(AdminUsersProvider p, String key, bool asc) {
    p.setSort(switch (key) {
      'name' => asc ? 'name_asc' : 'name_desc',
      'joined' => asc ? 'oldest' : 'newest',
      _ => 'last_login',
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminUsersProvider>();
    final specs = _userSpecs(isStudent);
    final canViewAs = isSuperNow(context);
    final users = [for (final r in p.rows) AdminUser(r)];
    _panel.siblings = [for (final u in users) _refOf(u)]; // previous / next and the keyboard walk these rows
    _panel.onEntityChanged = p.refresh;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    // the grade column only when the rows carry a study profile
    final grades = isStudent && users.any((u) => _gradeOf(u).isNotEmpty);

    final state = p.error != null && p.rows.isEmpty
        ? AppTableState.error
        : (!p.loaded && p.isLoading ? AppTableState.loading : AppTableState.ready);

    final table = AppDataTable<AdminUser>(
      state: state,
      errorText: p.error,
      onRetry: p.refresh,
      rows: users,
      rowId: (u) => u.id,
      tableId: isStudent ? 'admin_students' : 'admin_teachers',
      columnMenu: true,
      selectedRowId: _selected,
      selectable: true,
      selected: _picked,
      onSelectionChanged: (s) => setState(() => _picked
        ..clear()
        ..addAll(s)),
      bulkActions: (_) => _bulkActions(users),
      onRowHover: (u) => EntitiesApi.instance.prefetch(_refOf(u)),
      searchHint: 'a2g_search_people'.tr,
      onSearch: p.setSearch,
      toolbarTrailing: _controls(context, p, specs, wide),
      maxInlineActions: 0,
      columns: [
        AppTableColumn<AdminUser>(
          key: 'name',
          label: isStudent ? 'a2g_col_student'.tr : 'a2g_col_teacher'.tr,
          primary: true,
          sortable: true,
          flex: 4,
          cell: (ctx, u) => _NameCell(u),
        ),
        AppTableColumn<AdminUser>(
          key: 'status',
          label: 'status'.tr,
          flex: 3,
          cell: (ctx, u) => _StatusCell(u, isStudent: isStudent),
        ),
        if (grades)
          AppTableColumn<AdminUser>.text(
            key: 'grade',
            label: 'a2g_col_grade'.tr,
            flex: 2,
            showOnPhone: false,
            text: _gradeOf,
          ),
        AppTableColumn<AdminUser>(
          key: 'courses',
          label: 'a2g_col_courses'.tr,
          flex: 2,
          cell: (ctx, u) => Text(
            isStudent ? '${u.enrolledCourses.length}' : _coursesText(u.coursesCount),
            style: AppType.bodyStrong(ctx),
          ),
        ),
        AppTableColumn<AdminUser>.text(
          key: 'joined',
          label: 'a2g_col_joined'.tr,
          sortable: true,
          flex: 2,
          showOnPhone: false,
          text: (u) => _dayText(u.createdAt),
        ),
        AppTableColumn<AdminUser>.text(
          key: 'last_login',
          label: 'a2g_col_last_login'.tr,
          sortable: true,
          flex: 2,
          text: (u) => _agoText(u.lastLogin),
        ),
      ],
      sortKey: _sortKey(p.sort),
      sortAscending: p.sort == 'name_asc' || p.sort == 'oldest',
      onSort: (k, asc) => _onSort(p, k, asc),
      onRowTap: (u) => _panel.open(_refOf(u)),
      rowActions: (u) => [
        AppRowAction<AdminUser>(
          icon: Icons.open_in_new_rounded,
          label: t('فتح', 'Open'),
          onTap: () => _panel.open(_refOf(u)),
        ),
        if (canViewAs && (u.role == 'student' || u.role == 'teacher'))
          AppRowAction<AdminUser>(
            icon: Icons.visibility_rounded,
            label: 'view_as_user'.tr,
            onTap: () => startViewAs(Navigator.of(context, rootNavigator: true), id: u.id, name: u.name, role: u.role),
          ),
      ],
      empty: p.hasActiveQuery
          ? AppEmpty(
              icon: Icons.search_off_rounded,
              title: 'ds_no_results'.tr,
              message: 'ds_no_results_hint'.tr,
              actionLabel: 'ds_clear_filters'.tr,
              onAction: p.clearAll,
            )
          : AppEmpty(
              icon: Icons.inbox_outlined,
              title: isStudent ? 'admin_no_students_found'.tr : 'admin_no_teachers_found'.tr,
            ),
      onClearFilters: p.clearAll,
      onLoadMore: p.loadMore,
      hasMore: p.hasMore,
      loadingMore: p.loadingMore,
    );

    final reviewOn = !isStudent && !AppConfig.disableList.contains('teacher_onboarding');
    // redesign (AdmStudents / AdmTeachers list): the kicker, "N students, M subscribed now", the line, Export and
    // Add (teachers: Review files and Add), the four figures; the pending-accounts banner; then the table
    final page = ListenableBuilder(
      listenable: _counts,
      builder: (context, _) => SupPage(
        role: admRole(context),
        helpPageId: 'admin.users',
        title: isStudent ? 'admin_students'.tr : 'admin_teachers'.tr,
        kicker: isStudent ? 'admin_students'.tr : 'admin_teachers'.tr,
        headline: p.loaded ? _headline(p.total) : (isStudent ? 'admin_students'.tr : 'admin_teachers'.tr),
        line: isStudent ? 'a1_students_line'.tr : 'a2g_teachers_line'.tr,
        showBack: !widget.embedded,
        width: AppWidth.full,
        onRefresh: _reload,
        actions: [
          if (isStudent)
            SupHeroButton(
              label: t('تصدير', 'Export'),
              icon: Icons.download_rounded,
              onTap: p.rows.isEmpty ? null : () => exportPagedList(context, p, (rows) => adminUsersExport(widget.role, rows)),
            )
          else if (reviewOn)
            SupHeroButton(
              label: 'a2g_review_files'.tr,
              icon: Icons.fact_check_outlined,
              onTap: _openReview,
            ),
          AppButton.hot(
            key: const ValueKey('users_add'),
            label: isStudent ? 'admin_add_student'.tr : 'admin_add_teacher'.tr,
            icon: Icons.add_rounded,
            onPressed: () => _openForm(context, p),
          ),
        ],
        stats: _stats(p),
        body: Padding(
          padding: SupPage.bodyPadding(context),
          child: LayoutBuilder(builder: (context, box) {
            final head = [
              if (isStudent) const _PendingBanner(), // D-1121: new accounts waiting for approval (hidden at 0)
              _ChipsLine(host: p, specs: specs, total: p.loaded ? p.total : null, isStudent: isStudent),
            ];
            // a short window (a phone at large text): the banner and the chips scroll away above a table of the
            // window's height instead of squeezing it
            if (box.maxHeight < AppWidth.strip) {
              return ListView(primary: false, padding: EdgeInsets.zero, children: [
                ...head,
                SizedBox(height: box.maxHeight, child: table),
              ]);
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...head, Expanded(child: table)]);
          }),
        ),
      ),
    );
    return MasterDetailScaffold(
      controller: _panel,
      list: page,
      rootLabel: isStudent ? 'admin_students'.tr : 'admin_teachers'.tr,
      deepLinks: widget.embedded,
      actions: (ref, s) => _panelActions(context, p, canViewAs, ref, s),
    );
  }

  void _openReview() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const TeacherReviewPage()));

  /// "24,810 students, 8,430 subscribed now" / "318 teachers, 14 waiting for your decision".
  String _headline(int n) {
    final total = _totalText(n);
    if (isStudent) {
      final s = _counts.subscribed;
      return s == null ? total : 'a2g_students_head'.tr.replaceAll('{total}', total).replaceAll('{n}', money(s));
    }
    final w = _counts.pendingReview;
    return w == null || w == 0 ? total : 'a2g_teachers_head'.tr.replaceAll('{total}', total).replaceAll('{n}', money(w));
  }

  List<AppHeroStat> _stats(AdminUsersProvider p) {
    final c = _counts;
    String v(int? n) => n == null ? '—' : money(n);
    if (isStudent) {
      return [
        AppHeroStat(value: v(c.active), label: 'a2g_stat_active'.tr, onTap: () => p.setStatus('active')),
        AppHeroStat(value: v(c.joinedThisMonth), label: 'a2g_stat_joined_month'.tr),
        AppHeroStat(
          value: v(c.pendingSubscriptions),
          label: 'a2g_stat_pending_subs'.tr,
          onTap: () => p.setAdv('subscription_status', 'pending'),
        ),
        AppHeroStat(value: v(c.pendingDeletion), label: 'a2g_stat_pending_deletion'.tr, onTap: () => p.setStatus('pending_deletion')),
      ];
    }
    return [
      AppHeroStat(value: v(c.active), label: 'a2g_stat_active'.tr, onTap: () => p.setStatus('active')),
      AppHeroStat(value: v(c.pendingReview), label: 'a2g_stat_waiting_approval'.tr, onTap: _openReview),
      AppHeroStat(value: v(c.verified), label: 'a2g_stat_verified'.tr, onTap: () => p.setAdv('verified', true)),
      AppHeroStat(value: v(c.joinedThisMonth), label: 'a2g_stat_joined_month'.tr),
    ];
  }

  String _totalText(int n) {
    final x = money(n);
    return isStudent
        ? countText(n,
            ar1: 'طالب واحد', ar2: 'طالبان', arFew: '$x طلاب', arMany: '$x طالب', en1: '1 student', en: '$x students')
        : countText(n,
            ar1: 'معلم واحد', ar2: 'معلمان', arFew: '$x معلمين', arMany: '$x معلم', en1: '1 teacher', en: '$x teachers');
  }

  /// The search lives in the table toolbar; this is the rest of the reference's toolbar: the status segments (a
  /// row of their own on a phone), the Filters pill with its count, and (teachers) Export.
  Widget _controls(BuildContext context, AdminUsersProvider p, List<FilterSpec> specs, bool wide) {
    const statuses = ['all', 'active', 'inactive', 'pending_deletion'];
    final labels = ['filter_all'.tr, 'exam_status_active'.tr, 'admin_inactive'.tr, 'a2g_pending_deletion'.tr];
    final seg = AppTabs(
      hug: wide,
      expand: !wide,
      items: [for (final l in labels) AppTabItem(l)],
      index: statuses.indexOf(p.status ?? 'all').clamp(0, statuses.length - 1),
      onChanged: (i) => p.setStatus(i == 0 ? null : statuses[i]),
    );
    final filters = AdmFiltersChip(
      label: 'a2g_filters'.tr,
      count: activeFilterCount(p, specs, const {'status'}),
      onTap: () => showAdminFilterSheet(context,
          host: p, specs: specs, sort: _userSort, title: isStudent ? 'a2g_filter_students'.tr : 'a2g_filter_teachers'.tr),
    );
    final export = isStudent
        ? null
        : AdmFiltersChip(
            label: t('تصدير', 'Export'),
            icon: Icons.download_rounded,
            count: 0,
            onTap: () {
              if (p.rows.isNotEmpty) exportPagedList(context, p, (rows) => adminUsersExport(widget.role, rows));
            },
          );
    if (wide) {
      return Row(mainAxisSize: MainAxisSize.min, children: [
        seg,
        AppSpace.gapXs,
        filters,
        if (export != null) ...[AppSpace.gapXs, export],
      ]);
    }
    return SizedBox(
      width: double.infinity,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Wrap(spacing: AppSpace.xs, children: [filters, ?export]),
        ),
        AppSpace.gapXs,
        seg,
      ]),
    );
  }
}

/// The grade from the row's study profile (empty when the list does not send it).
String _gradeOf(AdminUser u) {
  final sp = u.j['study_profile'];
  if (sp is! Map) return '';
  return asStr(sp['grade_name'] ?? sp['grade']);
}

/// "5 September 2025" on the platform's calendar.
String _dayText(String? iso) {
  final d = iso == null ? null : DateTime.tryParse(iso);
  if (d == null) return '—';
  return AppTime.date(d.isUtc ? d : d.toUtc(), pattern: 'd MMMM y');
}

/// "2 hours ago"; a date after a week.
String _agoText(String? iso) {
  final d = iso == null ? null : DateTime.tryParse(iso);
  return d == null ? '—' : mdAgo(d.toUtc());
}

/// "3 courses" / "ثلاث دورات" (the number is part of the text).
String _coursesText(int n) => countText(
      n,
      ar0: '0 دورات',
      ar1: 'دورة واحدة',
      ar2: 'دورتان',
      arFew: '{n} دورات',
      arMany: '{n} دورة',
      en0: '0 courses',
      en1: '1 course',
      en: '{n} courses',
    );

/// New accounts waiting for approval (D-1121), the reference's blue banner; hidden at 0.
class _PendingBanner extends StatelessWidget {
  const _PendingBanner();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: AttentionService.instance,
        builder: (context, _) {
          final n = AttentionService.instance.count(AttentionTabs.adminUsers);
          if (n <= 0) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: AdmNoticeBanner(
              key: const ValueKey('pending_accounts.banner'),
              icon: Icons.group_outlined,
              text: countText(n,
                  ar1: 'حساب جديد ينتظر الموافقة',
                  ar2: 'حسابان جديدان ينتظران الموافقة',
                  arFew: '{n} حسابات جديدة تنتظر الموافقة',
                  arMany: '{n} حساب جديد ينتظر الموافقة',
                  en1: '1 new account is waiting for approval',
                  en: '{n} new accounts are waiting for approval'),
              link: 'a2g_review_them'.tr,
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => const AdminPendingAccountsPage())),
            ),
          );
        },
      );
}

/// The removable chips of the active filters, "Clear all", and the result count at the end.
class _ChipsLine extends StatelessWidget {
  const _ChipsLine({required this.host, required this.specs, required this.total, required this.isStudent});

  final AdminUsersProvider host;
  final List<FilterSpec> specs;
  final int? total;
  final bool isStudent;

  @override
  Widget build(BuildContext context) {
    final n = total;
    final count = n == null
        ? null
        : Text(
            isStudent
                ? 'a2g_results'.tr.replaceAll('{n}', money(n))
                : countText(n, ar1: 'معلم واحد', ar2: 'معلمان', arFew: '{n} معلمين', arMany: '{n} معلم', en1: '1 teacher', en: '{n} teachers')
                    .replaceAll('$n', money(n)),
            style: AppType.label(context).copyWith(color: context.colors.textMedium, fontWeight: FontWeight.w600),
          );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: Row(children: [
        Expanded(child: AdminActiveFilterChips(host: host, specs: specs, sort: _userSort, quickKeys: const {'status'})),
        ?count,
      ]),
    );
  }
}

class _NameCell extends StatelessWidget {
  const _NameCell(this.u);

  final AdminUser u;

  @override
  Widget build(BuildContext context) {
    final uname = usernameFrom(u.j);
    final line = u.gmail.isNotEmpty ? u.gmail : (uname != null ? '@$uname' : u.phone);
    return AdmPersonCell(name: u.name, line: line, url: u.imageUrl, seed: u.id, lineLtr: true);
  }
}

class _StatusCell extends StatelessWidget {
  const _StatusCell(this.u, {required this.isStudent});

  final AdminUser u;
  final bool isStudent;

  @override
  Widget build(BuildContext context) {
    final sub = u.subscription;
    final st = sub?.status;
    return Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
      if (u.pendingDeletion)
        AppStatusBadge(label: 'a2g_pending_deletion'.tr, tone: AppTone.danger, dense: true)
      else
        AppStatusBadge(
          label: u.isActive ? 'exam_status_active'.tr : 'admin_inactive'.tr,
          tone: u.isActive ? AppTone.success : AppTone.neutral,
          dense: true,
        ),
      if (isStudent)
        AppStatusBadge(
          label: switch (st) {
            'active' when u.hasActiveSubscription => 'admin_subscribed'.tr,
            'pending' => 'a2g_sub_pending'.tr,
            'expired' => 'admin_expired'.tr,
            _ => 'a2g_sub_none'.tr,
          },
          tone: switch (st) {
            'active' when u.hasActiveSubscription => AppTone.info,
            'pending' => AppTone.warning,
            'expired' => AppTone.gold,
            _ => AppTone.neutral,
          },
          dense: true,
        )
      else if (u.isVerified)
        AppStatusBadge(label: 'a2g_verified'.tr, tone: AppTone.info, icon: Icons.check_rounded, dense: true),
    ]);
  }
}

// ── premium filters ─────────────────────────────────────────────────────────

const _userSort = SortSpec({
  'newest': 'admin_sort_newest',
  'oldest': 'admin_sort_oldest',
  'name_asc': 'admin_sort_name_asc',
  'name_desc': 'admin_sort_name_desc',
  'last_login': 'admin_sort_last_login',
  'most_logins': 'admin_sort_most_logins',
});

// the reference's order: status, subscription state, the course, the yes / no rows, last sign-in, joined, country
// and registration step
List<FilterSpec> _userSpecs(bool isStudent) => [
  const FilterSpec.choice('status', 'admin_filter_status', {
    'active': 'exam_status_active',
    'inactive': 'admin_inactive',
    'pending_deletion': 'admin_pending_deletion',
  }),
  if (isStudent) ...[
    const FilterSpec.choice(
      'subscription_status',
      'admin_filter_subscription_status',
      {
        'pending': 'admin_pending_4',
        'active': 'admin_active',
        'expired': 'admin_expired',
        'rejected': 'admin_rejected',
        'cancelled': 'admin_cancelled_2',
      },
    ),
    const FilterSpec.lookup('course_id', 'admin_filter_enrolled_in', 'courses'),
    const FilterSpec.tri(
      'subscribed',
      'admin_filter_subscription',
      yesKey: 'admin_subscribed',
      noKey: 'admin_not_subscribed',
    ),
    const FilterSpec.tri('has_enrollments', 'admin_filter_has_enrollments'),
  ] else ...[
    const FilterSpec.lookup('course_id', 'admin_filter_teaches', 'courses'),
    const FilterSpec.tri('has_courses', 'admin_filter_has_courses'),
  ],
  const FilterSpec.tri('verified', 'admin_filter_verified'),
  const FilterSpec.tri('email_verified', 'admin_filter_email_verified'),
  const FilterSpec.tri('phone_verified', 'admin_filter_phone_verified'),
  const FilterSpec.tri('has_phone', 'admin_filter_has_phone'),
  const FilterSpec.choice('last_login', 'admin_filter_last_login', {
    'today': 'admin_filter_today',
    '7d': 'admin_filter_last_7_days',
    '30d': 'admin_filter_last_30_days',
    '90d': 'admin_filter_last_90_days',
    'inactive_30d': 'admin_filter_inactive_30d',
    'never': 'admin_filter_never_logged_in',
  }),
  const FilterSpec.dateRange(
    'created_from',
    'created_to',
    'admin_filter_joined',
  ),
  const FilterSpec.lookup('country', 'admin_filter_country', 'countries'),
  const FilterSpec.remoteChoice(
    'registration_step',
    'admin_filter_registration_step',
    'registration_steps',
  ),
];

/// The users filter sheet (the students page's own copy of its specs, for the review renders).
List<FilterSpec> adminUserFilterSpecs(String role) => _userSpecs(role == 'student');

/// The users sort options.
SortSpec get adminUserSort => _userSort;

// ═════════════════════════════════════════════════════════════════════════════
//  Detail / control sheet
// ═════════════════════════════════════════════════════════════════════════════

/// Opens the detail / control sheet of ONE user by id. [role] is the list the user belongs to ('student' | 'teacher' |
/// 'admin'); the sheet loads the user itself, like a row tap does. A student has no sheet: their detail manages them.
Future<void> showAdminUserDetail(BuildContext context, {required int userId, required String role}) async {
  if (role == 'student') {
    await EntityNavigator.openFullPage(context, EntityRef(EntityKind.student, userId));
    return;
  }
  // not disposed on purpose: a request of the sheet may still be in flight when it closes, and a provider with no
  // timer and no listener left is simply garbage collected
  await _openDetail(context, AdminUsersProvider(role), userId);
}

String _experienceText(Object? years) {
  final n = years is num ? years.toInt() : int.tryParse('${years ?? ''}');
  if (n == null) return '—';
  return countText(n,
      ar0: 'أقل من سنة',
      ar1: 'سنة واحدة',
      ar2: 'سنتان',
      arFew: '{n} سنوات',
      arMany: '{n} سنة',
      en0: 'Less than a year',
      en1: '1 year',
      en: '{n} years');
}

String _teachingLabel(String v) => switch (v) {
      'live' => t('مباشر', 'Live'),
      'recorded' => t('مسجّل', 'Recorded'),
      'both' => t('مباشر ومسجّل', 'Live and recorded'),
      '' => '—',
      _ => v,
    };

String _paymentLabel(String v) => switch (v) {
      'free' => t('مجاني', 'Free'),
      'paid' => t('مدفوع', 'Paid'),
      'both' => t('مجاني ومدفوع', 'Free and paid'),
      '' => '—',
      _ => v,
    };

Future<void> _openDetail(
  BuildContext context,
  AdminUsersProvider p,
  int id,
) async {
  await showAdminSheet(
    context,
    (ctx) => ChangeNotifierProvider.value(
      value: p,
      child: _UserDetailSheet(userId: id),
    ),
  );
}

/// The actions of a teacher's detail for an admin: Message, View as (super admins) and Manage, which unfolds the same
/// profile and controls as the management sheet ([_UserDetailSheet], embedded) under them.
class AdminTeacherManage extends StatefulWidget {
  const AdminTeacherManage({super.key, required this.summary, this.onChanged, this.onRemoved});

  final EntitySummary summary;
  final VoidCallback? onChanged;
  final VoidCallback? onRemoved;

  @override
  State<AdminTeacherManage> createState() => _AdminTeacherManageState();
}

class _AdminTeacherManageState extends State<AdminTeacherManage> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.summary;
    final name = s.ref.name;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        if (s.can.message)
          AppButton.tonal(
            key: const ValueKey('md.message'),
            label: 'md_p6_message'.tr,
            icon: Icons.mail_outline_rounded,
            size: AppButtonSize.sm,
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => AdminSendMessagePage(teacher: {'id': s.id, 'name': name}))),
          ),
        if (isSuperNow(context))
          AppButton.tonal(
            key: const ValueKey('md.view_as'),
            label: 'view_as_user'.tr,
            icon: Icons.visibility_rounded,
            size: AppButtonSize.sm,
            onPressed: () => startViewAs(Navigator.of(context, rootNavigator: true), id: s.id, name: name, role: 'teacher'),
          ),
        AppButton.tonal(
          key: const ValueKey('md.manage'),
          label: 'md_manage'.tr,
          icon: _open ? Icons.expand_less_rounded : Icons.manage_accounts_rounded,
          size: AppButtonSize.sm,
          onPressed: () => setState(() => _open = !_open),
        ),
      ]),
      if (_open) ...[
        const SizedBox(height: AppSpace.sm),
        ChangeNotifierProvider(
          create: (_) => AdminUsersProvider('teacher'),
          child: _UserDetailSheet(
            userId: s.id,
            embedded: true,
            onChanged: widget.onChanged,
            onRemoved: widget.onRemoved,
          ),
        ),
      ],
    ]);
  }
}

class _UserDetailSheet extends StatefulWidget {
  const _UserDetailSheet({required this.userId, this.embedded = false, this.onChanged, this.onRemoved});

  final int userId;

  /// Inside a detail ([AdminTeacherManage]): no header, no scroll of its own, no View as (the detail's actions have it).
  final bool embedded;

  /// After a change was saved / after the user was deleted (embedded; the sheet just reloads / closes).
  final VoidCallback? onChanged;
  final VoidCallback? onRemoved;

  @override
  State<_UserDetailSheet> createState() => _UserDetailSheetState();
}

class _UserDetailSheetState extends State<_UserDetailSheet> {
  UserDetail? d;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// [spinner] = true for the first load / the Retry button; false for silent refreshes after an action
  /// (so the sheet does not flash a spinner and lose its scroll position).
  Future<void> _load({bool spinner = false}) async {
    // the sheet may have been closed while an action was running (Edit, Deactivate …): nothing to redraw
    if (!mounted) return;
    if (spinner && !loading) setState(() => loading = true);
    final provider = context.read<AdminUsersProvider>();
    final r = await provider.detail(widget.userId);
    if (!mounted) return;
    final reloaded = d != null;
    setState(() {
      d = r;
      loading = false;
    });
    if (reloaded) widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.read<AdminUsersProvider>();

    if (loading) {
      return const SizedBox(
        height: 260,
        child: AppListSkeleton(items: 3),
      );
    }
    if (d == null) {
      return SizedBox(
        height: 260,
        child: ErrorRetry(
          message: 'admin_could_not_load_data'.tr,
          onRetry: () => _load(spinner: true),
        ),
      );
    }
    final u = d!.user;

    final sections = <Widget>[
              Section(
                title: 'admin_profile_2'.tr,
                child: Column(
                  children: [
                    KeyValue('admin_email_2'.tr, u.gmail),
                    KeyValue('admin_phone'.tr, u.phone),
                    KeyValue('country'.tr, u.country),
                    KeyValue('admin_birth_date'.tr, shortDate(u.dob)),
                    KeyValue(
                      'status'.tr,
                      u.pendingDeletion
                          ? 'admin_pending_deletion'.tr
                          : (u.isActive
                                ? 'exam_status_active'.tr
                                : 'admin_inactive'.tr),
                    ),
                    KeyValue('admin_joined'.tr, shortDate(u.createdAt)),
                    KeyValue('admin_last_login'.tr, shortDateTime(u.lastLogin)),
                    KeyValue('admin_logins'.tr, '${u.loginTimes}'),
                  ],
                ),
              ),
              // a student's study data (D-795): stage / grade / track, school, governorate, parent phone
              if (d!.j['study_profile'] is Map)
                StudyProfileSection(profile: StudyProfile.fromJson(asMap(d!.j['study_profile']))),
              if (d!.j['teacher_profile'] is Map)
                Section(
                  title: 'admin_teacher_profile'.tr,
                  child: Column(
                    children: [
                      KeyValue('admin_experience'.tr, _experienceText(asMap(d!.j['teacher_profile'])['experience_years'])),
                      KeyValue(t('الدورات', 'Courses'), _coursesText(u.coursesCount)),
                      KeyValue(
                        'admin_teaching'.tr,
                        _teachingLabel(asStr(asMap(d!.j['teacher_profile'])['teaching_type'])),
                      ),
                      KeyValue(
                        'admin_payment'.tr,
                        _paymentLabel(asStr(asMap(d!.j['teacher_profile'])['payment_type'])),
                      ),
                    ],
                  ),
                ),
              Section(
                title: 'admin_controls'.tr,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // primary row: View as, Edit
                    Wrap(
                      spacing: AppSpace.sm,
                      runSpacing: AppSpace.xs,
                      children: [
                        if (isSuperNow(context) && !widget.embedded && (u.role == 'student' || u.role == 'teacher'))
                          AppButton.tonal(
                            key: const ValueKey('admin.user_view_as'),
                            label: 'view_as_user'.tr,
                            icon: Icons.visibility_rounded,
                            onPressed: () {
                              final nav = Navigator.of(context, rootNavigator: true);
                              Navigator.pop(context); // close the sheet first
                              startViewAs(nav, id: u.id, name: u.name, role: u.role);
                            },
                          ),
                        AppButton.secondary(
                          key: const ValueKey('admin.user_edit'),
                          label: 'btn_edit'.tr,
                          icon: Icons.edit_rounded,
                          onPressed: () async {
                            await _openForm(context, p, existing: u);
                            if (mounted) await _load();
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpace.sm),
                    // account state: verify / unverify, Activate (not a danger action), a lost authenticator
                    Wrap(
                      spacing: AppSpace.sm,
                      runSpacing: AppSpace.xs,
                      children: [
                        if (!u.isActive)
                          AppButton.tonal(
                            key: const ValueKey('admin.user_activate'),
                            label: 'admin_activate_account'.tr,
                            icon: Icons.check_circle_rounded,
                            onPressed: () async {
                              final ok = await confirm(context, message: 'admin_activate_this_account'.tr);
                              if (!ok || !mounted) return;
                              if (await p.setActive(u.id, true) && mounted) await _load();
                            },
                          ),
                        AppButton.secondary(
                          key: const ValueKey('admin.user_verify'),
                          // an ACTION label ("Remove verification" / "Verify"), not the current state
                          label: u.isVerified ? 'admin_unverify_account'.tr : 'admin_verify_account'.tr,
                          icon: u.isVerified ? Icons.gpp_bad_rounded : Icons.verified_rounded,
                          onPressed: () async {
                            final ok = await confirm(
                              context,
                              message: u.isVerified
                                  ? 'admin_unverified_this_account'.tr
                                  : 'admin_verified_this_account'.tr,
                              danger: u.isVerified,
                            );
                            if (!ok || !mounted) return;
                            if (await p.setVerified(u.id, !u.isVerified) && mounted) await _load();
                          },
                        ),
                        // super admin: a user who lost both the phone and the recovery codes (the server answers
                        // mfa_not_enabled when there is nothing to remove)
                        if (isSuperNow(context) && context.read<MyAuthProvider>().currentUser?.id != u.id)
                          AppButton.ghost(
                            key: const ValueKey('admin.user_mfa_reset'),
                            label: mfaResetLabel(),
                            icon: Icons.phonelink_erase_rounded,
                            onPressed: () => confirmResetUserMfa(context, userId: u.id, name: u.name),
                          ),
                      ],
                    ),
                    if (approvalStatus(d!.j) case final waiting?) ...[
                      const SizedBox(height: AppSpace.sm),
                      _ApprovalControls(
                        rejected: waiting == 'rejected',
                        reason: d!.j['rejection_reason'] as String?,
                        onDecide: (approve) async {
                          if (await decideAccount(context, u.id, u.name, approve) && mounted) await _load();
                        },
                      ),
                    ],
                    if (_feeStatus(context, d!.j) case final fee?) ...[
                      const SizedBox(height: AppSpace.sm),
                      _AccountFeeControls(
                        status: fee,
                        onAction: (action) async {
                          if (await _setAccountFee(u.id, action) && mounted) await _load();
                        },
                      ),
                    ],
                    // danger zone: only Deactivate and Delete are red
                    const SizedBox(height: AppSpace.md),
                    Divider(color: context.colors.divider, height: 1),
                    const SizedBox(height: AppSpace.md),
                    Text(t('منطقة الخطر', 'Danger zone'), style: AppType.label(context).copyWith(color: context.colors.danger)),
                    const SizedBox(height: AppSpace.xs),
                    Wrap(
                      spacing: AppSpace.sm,
                      runSpacing: AppSpace.xs,
                      children: [
                        if (u.isActive)
                          AppButton.danger(
                            key: const ValueKey('admin.user_deactivate'),
                            dangerOutline: true,
                            label: 'admin_deactivate_account'.tr,
                            icon: Icons.block_rounded,
                            onPressed: () async {
                              final ok = await confirm(
                                context,
                                message: '${u.name}\n${'admin_deactivate_this_account'.tr}',
                                danger: true,
                              );
                              if (!ok || !mounted) return;
                              if (await p.setActive(u.id, false) && mounted) await _load();
                            },
                          ),
                        AppButton.danger(
                          key: const ValueKey('admin.user_delete'),
                          dangerOutline: true,
                          label: 'delete'.tr,
                          icon: Icons.delete_outline_rounded,
                          onPressed: () async {
                            final ok = await confirm(
                              context,
                              message: '${u.name}\n${'admin_permanently_delete_this_user_this'.tr}',
                              danger: true,
                            );
                            if (!ok || !mounted) return;
                            if (await p.remove(u.id) && context.mounted) {
                              if (widget.embedded) {
                                widget.onRemoved?.call();
                              } else {
                                Navigator.pop(context);
                              }
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
    ];
    if (widget.embedded) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: sections);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(u.name),
        Flexible(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.lg),
            shrinkWrap: true,
            children: sections,
          ),
        ),
      ],
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Account fee (D-1120)
// ═════════════════════════════════════════════════════════════════════════════

Map<String, dynamic>? _roleFee(BuildContext context, String role) {
  try {
    return context.read<ThemeConfigProvider>().accountFee(role);
  } on ProviderNotFoundException {
    return null;
  }
}

bool _feeOn(BuildContext context, String role) => _roleFee(context, role) != null;

String _feeLabel(BuildContext context, String role) {
  final f = _roleFee(context, role);
  if (f == null) return '';
  final v = f['amount'] as num;
  return '${v == v.roundToDouble() ? v.toInt() : v.toStringAsFixed(2)} ${f['currency']}';
}

/// The fee status of a teacher / parent row, or null (another role, or never asked).
String? _feeStatus(BuildContext context, Map<String, dynamic> j) {
  final role = '${j['role'] ?? ''}';
  if (!accountFeeRoles.contains(role)) return null;
  return accountFeeStatus(j, feeOn: _feeOn(context, role));
}

/// D-1121: a new account waiting for (or refused) approval — the badge, then approve / reject.
class _ApprovalControls extends StatelessWidget {
  final bool rejected;
  final String? reason;
  final ValueChanged<bool> onDecide;

  const _ApprovalControls({required this.rejected, required this.reason, required this.onDecide});

  @override
  Widget build(BuildContext context) {
    final why = (reason ?? '').trim();
    return Wrap(
      spacing: AppSpace.sm,
      runSpacing: AppSpace.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        AppStatusBadge(
          key: const ValueKey('admin.user_approval_status'),
          label: rejected
              ? (why.isEmpty ? t('مرفوض', 'Rejected') : t('مرفوض: $why', 'Rejected: $why'))
              : t('ينتظر الموافقة', 'Waiting for approval'),
          tone: rejected ? AppTone.danger : AppTone.warning,
        ),
        AppButton.tonal(
          key: const ValueKey('admin.user_approve'),
          label: t('موافقة على الحساب', 'Approve the account'),
          icon: Icons.how_to_reg_rounded,
          onPressed: () => onDecide(true),
        ),
        if (!rejected)
          AppButton.ghost(
            key: const ValueKey('admin.user_reject'),
            label: t('رفض', 'Reject'),
            icon: Icons.person_off_rounded,
            onPressed: () => onDecide(false),
          ),
      ],
    );
  }
}

Future<bool> _setAccountFee(int userId, String action) async {
  try {
    await ApiClient().post('/api/v1/admin/users/$userId/account-fee', body: {'action': action});
    showAppNotice(action == 'waived' ? t('تم الإعفاء من الرسوم', 'Fee waived') : t('سُجّلت الرسوم مدفوعة', 'Fee marked as paid'));
    return true;
  } catch (e) {
    showAppNotice(ApiException.from(e).message, error: true);
    return false;
  }
}

class _AccountFeeControls extends StatelessWidget {
  final String status;
  final ValueChanged<String> onAction;

  const _AccountFeeControls({required this.status, required this.onAction});

  @override
  Widget build(BuildContext context) {
    final due = status == 'due';
    return Wrap(
      spacing: AppSpace.sm,
      runSpacing: AppSpace.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        AppStatusBadge(
          key: const ValueKey('admin.user_fee_status'),
          label: accountFeeStatusLabel(status),
          tone: due ? AppTone.warning : AppTone.success,
        ),
        if (due) ...[
          AppButton.tonal(
            key: const ValueKey('admin.user_fee_paid'),
            label: t('سجّل الرسوم مدفوعة', 'Mark fee paid'),
            icon: Icons.payments_rounded,
            onPressed: () => onAction('paid'),
          ),
          AppButton.ghost(
            key: const ValueKey('admin.user_fee_waive'),
            label: t('إعفاء من الرسوم', 'Waive the fee'),
            icon: Icons.money_off_rounded,
            onPressed: () => onAction('waived'),
          ),
        ],
      ],
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Create / edit form
// ═════════════════════════════════════════════════════════════════════════════

/// The form that edits a user (the student detail opens it too).
Future<void> openAdminUserForm(BuildContext context, AdminUsersProvider p, {required AdminUser existing}) =>
    _openForm(context, p, existing: existing);

Future<void> _openForm(
  BuildContext context,
  AdminUsersProvider p, {
  AdminUser? existing,
}) {
  return showAdminSheet(
    context, mode: AppSheetMode.side,
    (ctx) => AdminUserFormSheet(provider: p, existing: existing),
  );
}

/// The new-account / edit-account sheet (opened by [openAdminUserForm] and the list's Add).
class AdminUserFormSheet extends StatefulWidget {
  const AdminUserFormSheet({super.key, required this.provider, this.existing});

  final AdminUsersProvider provider;
  final AdminUser? existing;

  @override
  State<AdminUserFormSheet> createState() => _UserFormState();
}

class _UserFormState extends State<AdminUserFormSheet> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _email = TextEditingController(text: widget.existing?.gmail);
  late final _phone = TextEditingController(text: widget.existing?.phone);
  final _password = TextEditingController();
  final _years = TextEditingController(text: '0');
  // a new account's role (the students list also creates parents) and, while that role's account fee is on,
  // what the admin decided about it (D-1120)
  late String _role = widget.provider.role;
  String _fee = 'paid';
  // the row's @username: an admin may set, change or remove it (D-071, admin edit)
  late final String? _currentUsername = usernameFrom(widget.existing?.j);
  late final _username = TextEditingController(text: _currentUsername ?? '');
  UsernameError? _usernameError;
  UsernameStatus _usernameStatus = UsernameStatus.current;
  bool busy = false;

  bool get editing => widget.existing != null;

  String get role => widget.provider.role;

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _password, _years, _username]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final uname = editing
        ? adminUsernameBody(current: _currentUsername, text: _username.text, enabled: adminUsernameOn)
        : const <String, Object?>{};
    final hold = adminUsernameHold(uname, _usernameStatus);
    if (hold != null) {
      toast(hold, error: _usernameStatus != UsernameStatus.checking);
      return;
    }
    setState(() => busy = true);
    bool ok;

    if (editing) {
      ok = await widget.provider.update(widget.existing!.id, {
        'name': _name.text.trim(),
        'phone': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        'gmail': _email.text.trim().isEmpty ? null : _email.text.trim(),
        // no known dial code (or no phone): leave the stored country alone instead of throwing
        if (kPhoneCountries.where((e) => _phone.text.contains(e.dial)).firstOrNull case final pc?) 'country': pc.flag,
        if (_password.text.isNotEmpty) 'password': _password.text,
        ...uname,
      }, onError: (e) {
        final err = UsernameError.from(e, submitted: _username.text);
        if (err != null && mounted) setState(() => _usernameError = err);
      });
    } else {
      ok = await widget.provider.create({
        'name': _name.text.trim(),
        'gmail': _email.text.trim(),
        'password': _password.text,
        'role': _role,
        if (_feeOn(context, _role)) 'account_fee': _fee,
        'phone': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        // no known dial code (or no phone): leave the stored country alone instead of throwing
        if (kPhoneCountries.where((e) => _phone.text.contains(e.dial)).firstOrNull case final pc?) 'country': pc.flag,
        if (_role == 'teacher')
          'experience_years': int.tryParse(_years.text.trim()) ?? 0,
      });
    }
    if (!mounted) return;
    setState(() => busy = false);
    if (ok) Navigator.pop(context);
  }

  /// "Generate a strong password": 14 letters, digits and signs, shown so the admin can pass it on.
  void _generatePassword() {
    const pool = 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789!@#%*?';
    final r = Random.secure();
    setState(() => _password.text = String.fromCharCodes([for (var i = 0; i < 14; i++) pool.codeUnitAt(r.nextInt(pool.length))]));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // the reference's `حساب جديد` sheet: the header with its warm glyph box, Student / Parent, the fields, the account
    // fee as radio cards, then the pinned footer
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdmSheetHead(
          icon: editing ? Icons.edit_outlined : Icons.add_rounded,
          tone: c.kit.warmTone,
          title: editing
              ? 'admin_edit_user'.tr
              : (role == 'teacher' ? 'admin_add_teacher'.tr : 'a1_new_account'.tr),
        ),
        Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.divider),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, AppSpace.md),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // the students list also creates parent accounts: the design's segmented Student / Parent
                  if (!editing && role == 'student')
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.md),
                      child: AppTabs(
                        key: const ValueKey('admin.user_role'),
                        expand: true,
                        items: [
                          AppTabItem(t('طالب', 'Student')),
                          AppTabItem(t('ولي أمر', 'Parent')),
                        ],
                        index: _role == 'parent' ? 1 : 0,
                        onChanged: (i) => setState(() => _role = i == 1 ? 'parent' : 'student'),
                      ),
                    ),
                  Field(
                    controller: _name,
                    label: editing ? 'name_label'.tr : 'a2g_full_name'.tr,
                    validator: (v) => (v == null || v.trim().length < 2)
                        ? 'admin_name_is_required'.tr
                        : null,
                  ),
                  AppEmailField(controller: _email, label: 'a2g_email'.tr),
                  PhoneInputField(controller: _phone, label: 'a2g_phone'.tr),
                  if (editing)
                    AdminUsernameField(
                      controller: _username,
                      currentUsername: _currentUsername,
                      error: _usernameError,
                      onStatusChanged: (s) => setState(() => _usernameStatus = s),
                    ),
                  if (!editing && _role == 'teacher')
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.sm),
                      child: AppNumberField(controller: _years, label: 'admin_experience_years'.tr, min: 0),
                    ),
                  AppPasswordField(
                    controller: _password,
                    label: editing ? 'admin_new_password_optional'.tr : 'password'.tr,
                    required: !editing,
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: AppButton.ghost(
                      key: const ValueKey('admin.user_gen_password'),
                      label: 'a2g_gen_password'.tr,
                      icon: Icons.auto_awesome_outlined,
                      size: AppButtonSize.sm,
                      onPressed: _generatePassword,
                    ),
                  ),
                  if (!editing && _feeOn(context, _role)) ...[
                    AppSpace.gapSm,
                    Text('${'a2g_account_fee'.tr} · ${_feeLabel(context, _role)}',
                        style: AppType.label(context).copyWith(fontWeight: FontWeight.w700)),
                    AppSpace.gapXs,
                    for (final (k, title, line) in [
                      ('paid', 'a2g_fee_paid'.tr, 'a2g_fee_paid_line'.tr),
                      ('waived', 'a2g_fee_waived'.tr, 'a2g_fee_waived_line'.tr),
                      ('pay_later', 'a2g_fee_later'.tr, 'a2g_fee_later_line'.tr),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpace.xs),
                        child: AdmOption(
                          key: ValueKey('account_fee_choice.$k'),
                          title: title,
                          line: line,
                          selected: _fee == k,
                          onTap: () => setState(() => _fee = k),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
        // the design's footer: the one filled button, Cancel beside it
        DecoratedBox(
          decoration: BoxDecoration(border: Border(top: BorderSide(color: c.divider, width: AppBorder.hairline))),
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Row(children: [
              Expanded(
                child: AppButton.primary(
                  key: const ValueKey('admin.user_save'),
                  label: editing ? 'save'.tr : 'a1_create_account'.tr,
                  busy: busy,
                  expand: true,
                  onPressed: _submit,
                ),
              ),
              AppSpace.gapSm,
              AppButton.secondary(label: 'cancel'.tr, onPressed: () => Navigator.pop(context)),
            ]),
          ),
        ),
      ],
    );
  }
}
