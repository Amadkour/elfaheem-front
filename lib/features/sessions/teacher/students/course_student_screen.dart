// course_student_screen.dart
//
// The students of one course, for its staff (D-870 – D-874; Warm Editorial, D-610 – D-629; master-detail, D-290).
// ─────────────────────────────────────────────────────────────────────────────
// What a teacher needs, in reading order:
//   • the page header (title, the course as its subtitle, Back) with Export and "Send a certificate to everyone";
//   • four figures for the whole course: enrolled, active this week, average progress, at risk (a tap shows them);
//   • when someone needs a nudge: ONE calm amber card, "5 students need a nudge · 3 have a linked parent", Nudge all;
//   • one search, one filter (All / Active / Low progress / Inactive / Completed, with counts) and the sort;
//   • the students: cards on phones, two columns on wide lists, each with its progress bar (the class average as the
//     marker), last activity (AppTime-free relative words), lessons done, the exam average, and only what needs
//     saying — the server's low-progress reason ("No activity for 12 days") and "Nudged 3 h ago". The bell nudges an
//     at-risk student; a long press selects several (a bar at the bottom nudges them together);
//   • a tapped card opens the student's connected detail in the shared panel (D-290), with Nudge and Certificates.
// The RULE behind "low progress" is the server's (services/course_students_service.py `classify`, D-871).
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/entities/entity_models.dart' show EntitySummary;
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/master_detail/entity_detail_view.dart' show EntityPanelAction;
import 'package:flutter_education_app/design/master_detail/entity_navigator.dart';
import 'package:flutter_education_app/design/master_detail/entity_panel_controller.dart';
import 'package:flutter_education_app/design/master_detail/entity_viewer_actions.dart';
import 'package:flutter_education_app/design/master_detail/master_detail_scaffold.dart';
import 'package:provider/provider.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart';
import 'package:flutter_education_app/features/sessions/teacher/students/course_student_card.dart';
import 'package:flutter_education_app/features/sessions/teacher/students/course_student_provider.dart';
import 'package:flutter_education_app/features/sessions/teacher/students/course_students_nudge.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/courses/course_profile/t1_class_parts.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_education_app/config/theme/kit_palette.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/profile/student_open.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppCountUp, AppFill, AppReveal;

class EnrolledStudentsScreen extends StatefulWidget {
  final TeacherCourse course;

  const EnrolledStudentsScreen({super.key, required this.course});

  @override
  State<EnrolledStudentsScreen> createState() => _EnrolledStudentsScreenState();
}

class _EnrolledStudentsScreenState extends State<EnrolledStudentsScreen> {
  final _search = TextEditingController();
  // A student card opens that student's connected detail (their courses with me, history, Message) in the shared panel
  // (D-290); the nudge and the certificates of this course stay one action away.
  final _panel = EntityPanelController(rowKind: EntityKind.student);

  String get _courseName => _nameOf(widget.course);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() => _loadStudents(context.read<EnrolledStudentsProvider>(), widget.course);

  @override
  void dispose() {
    _search.dispose();
    _panel.dispose();
    super.dispose();
  }

  bool _onScrollNotification(ScrollNotification n) {
    // Fire loadMore a little before the true end, so the next page is
    // already in flight by the time the user reaches the bottom.
    if (n.metrics.pixels >= n.metrics.maxScrollExtent - 300) {
      context.read<EnrolledStudentsProvider>().loadMore();
    }
    return false;
  }

  void _nudge(List<EnrolledStudent> targets, {bool allLow = false}) {
    final p = context.read<EnrolledStudentsProvider>();
    openNudgeSheet(context, p, courseName: _courseName, targets: targets, allLow: allLow);
  }

  List<EntityPanelAction> _actions(BuildContext context, EntityRef ref, EntitySummary? s) {
    final p = context.read<EnrolledStudentsProvider>();
    final st = ref.kind == EntityKind.student ? p.students.where((x) => x.id == ref.id).firstOrNull : null;
    return [
      ...entityViewerActions(context, ref, s, controller: _panel),
      if (st != null && p.nudgeEnabled)
        EntityPanelAction(
          key: const ValueKey('md.course_student.nudge'),
          icon: Icons.notifications_active_outlined,
          label: st.canNudge ? t('تذكير', 'Nudge') : t('تم التذكير', 'Nudged'),
          onPressed: () => _nudge([st]),
        ),
      if (st != null && widget.course.certificates.isNotEmpty)
        EntityPanelAction(
          key: const ValueKey('md.course_student.certificates'),
          icon: Icons.workspace_premium_rounded,
          label: 'certificates'.tr,
          onPressed: () => _showStudentDialog(context, st, widget.course, _progressColorOf(context, st)),
        ),
    ];
  }

  Future<void> _export() => _exportStudents(context, context.read<EnrolledStudentsProvider>(), _courseName);

  Future<void> _sendCertificateToAll() => _certificateToAll(context, context.read<EnrolledStudentsProvider>(), widget.course);

  @override
  Widget build(BuildContext context) {
    final p = context.watch<EnrolledStudentsProvider>();
    final course = widget.course;
    return BasePage(
      useWebCard: true,
      width: AppWidth.wide,
      child: T2Scope(
        child: SafeArea(
        child: MasterDetailScaffold(
          controller: _panel,
          rootLabel: 'students'.tr,
          actions: (ref, s) => _actions(context, ref, s),
          list: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppPageHeader(
                title: 'enrolled_students_title'.tr,
                subtitle: _courseName,
                onBack: () => Navigator.maybePop(context),
                actions: [
                  AppIconButton(
                    key: const ValueKey('course_students.export'),
                    icon: Icons.ios_share_rounded,
                    tooltip: t('تصدير', 'Export'),
                    onPressed: p.summary.enrolled == 0 ? null : _export,
                  ),
                  if (course.certificates.isNotEmpty)
                    AppIconButton(
                      key: const ValueKey('course_students.certificate_all'),
                      icon: Icons.workspace_premium_rounded,
                      tooltip: 'send_to_all_students_btn'.tr,
                      busy: p.isBulkSending,
                      onPressed: p.summary.enrolled == 0 || p.isBulkSending ? null : _sendCertificateToAll,
                    ),
                ],
              ),
              Expanded(
                child: AppRefresh(
                  onRefresh: _load,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: _onScrollNotification,
                    child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, 0),
                          sliver: SliverToBoxAdapter(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              p.loadedOnce
                                  ? CourseStudentsSummaryGrid(
                                      summary: p.summary,
                                      onAtRisk: () => p.setFilter(StudentFilter.low),
                                    )
                                  : const _SummarySkeleton(),
                              if (p.nudgeEnabled && p.summary.lowNudgeable > 0 && !p.selecting) ...[
                                AppSpace.gapSm,
                                CourseStudentsNudgeBanner(
                                  students: p.summary.lowNudgeable,
                                  withParent: p.summary.lowWithParent,
                                  onNudgeAll: () => _nudge(const [], allLow: true),
                                ),
                              ],
                              AppSpace.gapMd,
                              CourseStudentsToolbar(
                                search: _search,
                                filter: p.filter,
                                sort: p.sort,
                                countOf: p.countOf,
                                onQuery: p.setQuery,
                                onFilter: p.setFilter,
                                onSort: p.setSort,
                              ),
                            ]),
                          ),
                        ),
                        _StudentsSliver(onRetry: _load, onNudge: (s) => _nudge([s])),
                      ],
                    ),
                  ),
                ),
              ),
              if (p.selecting)
                CourseStudentsSelectionBar(
                  count: p.selected.length,
                  canNudge: p.nudgeEnabled,
                  onClear: p.clearSelection,
                  onNudge: () => _nudge(p.selectedStudents),
                ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

/// The course page's Students tab (Tea1Class.dc.html?screen=students): the same figures, nudge card and list as the
/// pushed page, in the page's own scroll. The selection's dark bar floats over the page while students are ticked.
class CourseStudentsTab extends StatefulWidget {
  const CourseStudentsTab({super.key, required this.course});

  final TeacherCourse course;

  @override
  State<CourseStudentsTab> createState() => _CourseStudentsTabState();
}

class _CourseStudentsTabState extends State<CourseStudentsTab> {
  final _search = TextEditingController();
  final _bar = OverlayPortalController();

  late final EnrolledStudentsProvider _provider = context.read<EnrolledStudentsProvider>();

  String get _courseName => _nameOf(widget.course);

  @override
  void initState() {
    super.initState();
    _search.text = _provider.query;
    _bar.show();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_loadStudents(_provider, widget.course));
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _nudge(List<EnrolledStudent> targets, {bool allLow = false}) =>
      openNudgeSheet(context, _provider, courseName: _courseName, targets: targets, allLow: allLow);

  Widget _list(BuildContext context, EnrolledStudentsProvider p) {
    if (p.isLoading && p.students.isEmpty) return const AppListSkeleton(items: 4);
    if (p.students.isEmpty && p.hasError) {
      return AppErrorState(message: p.errorMessage ?? 'failed_to_load'.tr, onRetry: () => _loadStudents(_provider, widget.course));
    }
    if (p.students.isEmpty) return _noStudents(p);
    final now = DateTime.now().toUtc();
    Widget tile(int i) => _StudentTile(
          student: p.students[i],
          now: now,
          onNudge: (s) => _nudge([s]),
          onOpen: (s) => openStudentProfile(context, s.id, name: s.name, imageUrl: s.imageUrl, courseId: widget.course.id),
          onMore: (s) => _showStudentDialog(context, s, widget.course, _progressColorOf(context, s), profile: true),
        );
    return LayoutBuilder(builder: (context, box) {
      final two = box.maxWidth >= 680;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < p.students.length; i += two ? 2 : 1) ...[
          if (i > 0) AppSpace.gapSm,
          if (two)
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: tile(i)),
                AppSpace.gapSm,
                Expanded(child: i + 1 < p.students.length ? tile(i + 1) : const SizedBox.shrink()),
              ]),
            )
          else
            tile(i),
        ],
        if (p.hasMore) ...[
          AppSpace.gapSm,
          Center(
            child: AppButton.secondary(
              key: const ValueKey('course_students.more'),
              size: AppButtonSize.sm,
              label: t('عرض المزيد', 'Show more'),
              busy: p.isLoadingMore,
              onPressed: p.isLoadingMore ? null : p.loadMore,
            ),
          ),
        ],
        if (p.summary.enrolled > 1) ...[
          AppSpace.gapSm,
          Row(children: [
            SizedBox(width: AppBorder.focus, height: AppSpace.sm, child: ColoredBox(color: context.colors.textDark)),
            AppSpace.gapXs,
            Expanded(
              child: Text(
                t('الخط على الشريط هو متوسط الصف (${appPercent(p.summary.avgProgress.round())})',
                    'The line on a bar is the class average (${p.summary.avgProgress.round()}%)'),
                style: AppType.meta(context).copyWith(color: context.colors.textLight),
              ),
            ),
          ]),
        ],
      ]);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<EnrolledStudentsProvider>();
    final gap = clGap(context);
    final enrolled = p.summary.enrolled > 0;
    return OverlayPortal(
      controller: _bar,
      overlayChildBuilder: (context) => !p.selecting
          ? const SizedBox.shrink()
          : Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                child: T2Scope(
                  child: CourseStudentsSelectionBar(
                    count: p.selected.length,
                    canNudge: p.nudgeEnabled,
                    onClear: p.clearSelection,
                    onNudge: () => _nudge(p.selectedStudents),
                  ),
                ),
              ),
            ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        p.loadedOnce ? CourseStudentsSummaryGrid(summary: p.summary, onAtRisk: () => p.setFilter(StudentFilter.low)) : const _SummarySkeleton(),
        if (p.nudgeEnabled && p.summary.lowNudgeable > 0) ...[
          SizedBox(height: gap),
          CourseStudentsNudgeBanner(
            students: p.summary.lowNudgeable,
            withParent: p.summary.lowWithParent,
            onNudgeAll: () => _nudge(const [], allLow: true),
          ),
        ],
        SizedBox(height: gap),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            CourseStudentsToolbar(
              search: _search,
              filter: p.filter,
              sort: p.sort,
              countOf: p.countOf,
              onQuery: p.setQuery,
              onFilter: p.setFilter,
              onSort: p.setSort,
              onExport: enrolled ? () => _exportStudents(context, _provider, _courseName) : null,
              onCertificate: enrolled && widget.course.certificates.isNotEmpty ? () => _certificateToAll(context, _provider, widget.course) : null,
              certificateBusy: p.isBulkSending,
            ),
            AppSpace.gapSm,
            _list(context, p),
          ]),
        ),
      ]),
    );
  }
}

String _nameOf(TeacherCourse c) => (AppConfig.lang == 'ar' ? c.titleAr : c.titleEn) ?? c.titleAr ?? c.titleEn ?? '';

/// Page 1 of the students, then which of them already have the course's certificates.
Future<void> _loadStudents(EnrolledStudentsProvider provider, TeacherCourse course) async {
  await provider.fetch(course.id);
  if (course.certificates.isEmpty) return;
  await provider.loadIssuedForCertificates(course.certificates.map((c) => c.id).toList());
}

Future<void> _exportStudents(BuildContext context, EnrolledStudentsProvider p, String courseName) async {
  final all = await p.fetchAll();
  if (!context.mounted) return;
  if (all == null) {
    showAppNotice(t('تعذّر تحميل الطلاب للتصدير', 'Could not load the students to export'), error: true);
    return;
  }
  await showAppExportSheet(context, courseStudentsExport(all, courseName: courseName, filter: p.filter, query: p.query));
}

Future<void> _certificateToAll(BuildContext context, EnrolledStudentsProvider provider, TeacherCourse course) async {
  final cert = await _pickCertificate(context, course.certificates);
  if (cert == null || !context.mounted) return;
  final students = countText(provider.summary.enrolled,
      ar1: 'طالب واحد', ar2: 'طالبان', arFew: '{n} طلاب', arMany: '{n} طالبًا', en1: '1 student', en: '{n} students');
  final ok = await appConfirm(context, message: '${'send_to_all_confirm'.tr}\n\n${cert.title}${t('، ', ', ')}$students', confirmLabel: 'send_btn'.tr);
  if (!ok || !context.mounted) return;
  final sent = await provider.sendCertificateToAll(cert.id);
  if (!context.mounted) return;
  _showResultSnack(context, sent >= 0, '${'send_to_all_success'.tr} (${appNumber(sent)})');
}

/// Nobody to show: a filter or a search that found nobody, or a course without students.
Widget _noStudents(EnrolledStudentsProvider p) {
  if (p.summary.enrolled == 0 && p.query.isEmpty) {
    return AppEmpty(icon: Icons.people_outline_rounded, title: 'no_students'.tr, message: 'no_students_hint'.tr);
  }
  final low = p.filter == StudentFilter.low && p.query.isEmpty;
  return AppEmpty(
    icon: low ? Icons.verified_rounded : Icons.search_off_rounded,
    title: low ? t('لا أحد متأخر', 'Nobody is behind') : t('لا يوجد طلاب هنا', 'No students here'),
    message: low ? t('كل الطلاب على المسار. أحسنت!', 'Every student is on track. Nice work!') : t('جرّب بحثًا آخر أو تصفية أخرى.', 'Try another search or filter.'),
    actionLabel: p.filter != StudentFilter.all ? t('عرض الكل', 'Show all') : null,
    onAction: p.filter != StudentFilter.all ? () => p.setFilter(StudentFilter.all) : null,
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// The export (Export Studio): every student of the current search / filter / sort
// ─────────────────────────────────────────────────────────────────────────────

/// The Export Studio table of [students] (both languages' headers, D-130).
AppTableExport courseStudentsExport(List<EnrolledStudent> students,
    {required String courseName, StudentFilter filter = StudentFilter.all, String query = ''}) {
  return bilingualExport(() => AppTableExport(
        id: 'course.students',
        title: t('طلاب المقرر', 'Course students'),
        subtitle: courseName,
        filters: {
          if (filter != StudentFilter.all) t('التصفية', 'Filter'): filter.label,
          if (query.trim().isNotEmpty) t('بحث', 'Search'): query.trim(),
        },
        columns: [
          AppExportColumn('name', t('الطالب', 'Student'), locked: true),
          AppExportColumn('username', t('اسم المستخدم', 'Username'), visible: false),
          AppExportColumn('email', t('البريد', 'E-mail')),
          AppExportColumn('progress', t('التقدم', 'Progress'), type: AppColType.percent, total: AppTotal.average),
          AppExportColumn('lessons', t('الدروس المنجزة', 'Lessons done'), type: AppColType.integer),
          AppExportColumn('lessons_total', t('كل الدروس', 'All lessons'), type: AppColType.integer, visible: false),
          AppExportColumn('exam_avg', t('متوسط الاختبارات', 'Exam average'), type: AppColType.percent),
          AppExportColumn('last_active', t('آخر نشاط', 'Last active'), type: AppColType.dateTime),
          AppExportColumn('state', t('الحالة', 'Status'), type: AppColType.status, statusLabels: {
            'completed': t('أكمل', 'Completed'),
            'active': t('نشط', 'Active'),
            'low': t('تقدّم منخفض', 'Low progress'),
            'inactive': t('غير نشط', 'Inactive'),
            'new': t('جديد', 'New'),
          }, statusTones: const {
            'completed': AppStatusTone.good,
            'active': AppStatusTone.info,
            'low': AppStatusTone.warn,
            'inactive': AppStatusTone.bad,
            'new': AppStatusTone.neutral,
          }),
          AppExportColumn('reason', t('السبب', 'Reason')),
          AppExportColumn('parents', t('أولياء الأمور', 'Parents'), type: AppColType.integer, visible: false),
          AppExportColumn('nudged', t('آخر تذكير', 'Last nudge'), type: AppColType.dateTime, visible: false),
          AppExportColumn('enrolled', t('تاريخ التسجيل', 'Enrolled'), type: AppColType.dateTime, visible: false),
        ],
        rows: [
          for (final s in students)
            {
              'name': s.name,
              'username': s.username == null ? '' : '@${s.username}',
              'email': s.gmail,
              'progress': s.progressPercentage,
              'lessons': s.lessonsDone,
              'lessons_total': s.lessonsTotal,
              'exam_avg': s.examAvg,
              'last_active': s.lastActiveAt,
              'state': s.state,
              'reason': s.atRisk && s.risk != null ? riskText(s.risk!) : '',
              'parents': s.parentCount,
              'nudged': s.lastNudgedAt,
              'enrolled': parseServerUtc(s.enrolledAt),
            },
        ],
      ));
}

// ─────────────────────────────────────────────────────────────────────────────
// The figures, the nudge card, the toolbar, the selection bar (plain values: the layout harness pumps them)
// ─────────────────────────────────────────────────────────────────────────────

/// Enrolled · active this week · average progress · at risk (a tap filters to them).
class CourseStudentsSummaryGrid extends StatelessWidget {
  const CourseStudentsSummaryGrid({super.key, required this.summary, this.onAtRisk});

  final CourseStudentsSummary summary;
  final VoidCallback? onAtRisk;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final share = s.enrolled == 0 ? 0 : (s.activeWeek / s.enrolled * 100).round();
    final cards = [
      _Figure(
        icon: Icons.group_outlined,
        value: appNumber(s.enrolled),
        label: t('المسجّلون', 'Enrolled'),
        footer: countText(s.completed,
            ar0: 'لم يُتمّها أحد بعد', ar1: 'أتمّها طالب واحد', ar2: 'أتمّها طالبان', arFew: 'أتمّها {n} طلاب', arMany: 'أتمّها {n} طالبًا',
            en0: 'None completed yet', en1: '1 completed', en: '{n} completed'),
      ),
      _Figure(
        icon: Icons.bolt_outlined,
        value: appNumber(s.activeWeek),
        label: t('النشطون هذا الأسبوع', 'Active this week'),
        footer: t('${appPercent(share)} من الطلاب', '$share% of the class'),
      ),
      _Figure(
        icon: Icons.bar_chart_rounded,
        value: appPercent(s.avgProgress.round()),
        label: t('متوسط التقدّم', 'Average progress'),
        footer: t('من دروس الدورة', 'of the course lessons'),
      ),
      _Figure(
        key: const ValueKey('course_students.at_risk'),
        icon: Icons.warning_amber_rounded,
        value: appNumber(s.atRisk),
        label: t('يحتاجون متابعة', 'At risk'),
        warm: s.atRisk > 0,
        footer: s.atRisk == 0 ? t('الجميع على المسار', 'Everyone is on track') : t('اضغط للتصفية', 'Tap to filter'),
        onTap: s.atRisk == 0 ? null : onAtRisk,
      ),
    ];
    return LayoutBuilder(builder: (context, box) {
      final per = box.maxWidth >= 720 ? 4 : 2;
      final gap = clGap(context);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < cards.length; i += per) ...[
          if (i > 0) SizedBox(height: gap),
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (j, w) in cards.skip(i).take(per).indexed) ...[if (j > 0) SizedBox(width: gap), Expanded(child: w)],
            ]),
          ),
        ],
      ]);
    });
  }
}

/// One figure: its name and icon, the number, one quiet line. [warm]: the amber one that asks for a look.
class _Figure extends StatelessWidget {
  const _Figure({super.key, required this.icon, required this.value, required this.label, required this.footer, this.warm = false, this.onTap});

  final IconData icon;
  final String value, label, footer;
  final bool warm;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sun = c.kit.accent(AppAccent.sun);
    final quiet = AppType.meta(context).copyWith(color: c.textLight);
    final radius = BorderRadius.circular(AppRadius.cardFor(MediaQuery.sizeOf(context).width));
    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        color: warm ? Color.alphaBlend(sun.tint.withValues(alpha: .4), c.cardBg) : c.cardBg,
        border: Border.all(color: warm ? Color.lerp(sun.tint, sun.color, .45)! : c.cardBg, width: AppBorder.strong),
        boxShadow: AppElevation.of(context, 1),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: AppIconSize.sm, color: c.textMedium),
                const SizedBox(width: AppSpace.xs),
                Flexible(child: Text(label, maxLines: 2, style: quiet)),
              ]),
              AppSpace.gapXs,
              Text(value, maxLines: 1, style: AppType.figureLarge(context).copyWith(color: c.textDark)),
              AppSpace.gapXs,
              Text(footer, maxLines: 2, style: quiet),
            ]),
          ),
        ),
      ),
    );
  }
}

class _SummarySkeleton extends StatelessWidget {
  const _SummarySkeleton();

  @override
  Widget build(BuildContext context) => AppShimmer(
        child: AppKpiGrid(maxColumns: 4, children: [
          for (var i = 0; i < 4; i++) const AppSkeletonBox(height: 96, radius: AppSpace.md),
        ]),
      );
}

/// "5 students need a nudge · 3 have a linked parent" with Nudge all — the page's one call to action.
class CourseStudentsNudgeBanner extends StatelessWidget {
  const CourseStudentsNudgeBanner({super.key, required this.students, required this.withParent, required this.onNudgeAll});

  final int students;
  final int withParent;
  final VoidCallback onNudgeAll;

  /// From this width the button stands beside the text.
  static const double _row = 560;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final title = countText(students,
        ar1: 'طالب واحد متأخر عن المسار', ar2: 'طالبان متأخران عن المسار', arFew: '{n} طلاب متأخرون عن المسار', arMany: '{n} طالبًا متأخرون عن المسار',
        en1: '1 student needs a nudge', en: '{n} students need a nudge');
    final sub = withParent == 0
        ? t('تذكير ودود يعيدهم إلى المسار.', 'A friendly reminder gets them back on track.')
        : t('تذكير ودود يعيدهم إلى المسار، و${appNumber(withParent)} منهم مرتبطون بولي أمر.', '$withParent of them have a linked parent you can tell too.');
    final button = ClSunPill(
      key: const ValueKey('course_students.nudge_all'),
      label: t('تذكير الكل', 'Nudge all'),
      icon: Icons.notifications_none_rounded,
      onPressed: onNudgeAll,
    );
    final sun = c.kit.accent(AppAccent.sun);
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: c.cardBg,
        gradient: LinearGradient(
          begin: AlignmentDirectional.centerStart,
          end: AlignmentDirectional.centerEnd,
          colors: [Color.alphaBlend(sun.tint.withValues(alpha: .7), c.cardBg), c.cardBg],
        ),
        borderRadius: BorderRadius.circular(AppRadius.cardFor(MediaQuery.sizeOf(context).width)),
        border: Border.all(color: Color.lerp(sun.tint, sun.color, .45)!, width: AppBorder.strong),
        boxShadow: AppElevation.of(context, 1),
      ),
      child: LayoutBuilder(builder: (context, box) {
        final text = Row(children: [
          ClLead(icon: Icons.notifications_none_rounded, tone: sun),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppType.tileTitle(context)),
              Text(sub, style: AppType.meta(context).copyWith(color: c.textLight)),
            ]),
          ),
        ]);
        if (box.maxWidth >= _row) {
          return Row(children: [Expanded(child: text), const SizedBox(width: AppSpace.sm), button]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          text,
          AppSpace.gapSm,
          Align(alignment: AlignmentDirectional.centerStart, child: button),
        ]);
      }),
    );
  }
}

/// One search, one filter (with counts), the sort.
class CourseStudentsToolbar extends StatelessWidget {
  const CourseStudentsToolbar({
    super.key,
    required this.search,
    required this.filter,
    required this.sort,
    required this.countOf,
    required this.onQuery,
    required this.onFilter,
    required this.onSort,
    this.onExport,
    this.onCertificate,
    this.certificateBusy = false,
  });

  /// Beside the sort on the course page's own tab; null (the pushed page has them in its header): not drawn.
  final VoidCallback? onExport, onCertificate;
  final bool certificateBusy;
  final TextEditingController search;
  final StudentFilter filter;
  final StudentSort sort;
  final int Function(StudentFilter) countOf;
  final ValueChanged<String> onQuery;
  final ValueChanged<StudentFilter> onFilter;
  final ValueChanged<StudentSort> onSort;

  /// From this width the sort shows its label beside the search.
  static const double _labelled = 560;

  Future<void> _pickSort(BuildContext context) async {
    final picked = await showAppSheet<StudentSort>(
      context,
      (ctx) => AppSheetContent(
        title: t('ترتيب الطلاب', 'Sort students'),
        icon: Icons.sort_rounded,
        children: [
          for (final s in StudentSort.values)
            InkWell(
              key: ValueKey('course_students.sort.${s.wire}'),
              borderRadius: AppRadius.controlAll,
              onTap: () => Navigator.pop(ctx, s),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppTouch.min),
                child: Row(children: [
                  Icon(s == sort ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                      size: AppIconSize.md, color: s == sort ? AppAreaScope.of(ctx).mark : ctx.colors.textLight),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(child: Text(s.label, style: AppType.row(ctx))),
                ]),
              ),
            ),
        ],
      ),
    );
    if (picked != null) onSort(picked);
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LayoutBuilder(builder: (context, box) {
        final labelled = box.maxWidth >= _labelled;
        Widget act(String key, IconData icon, String label, VoidCallback? onTap, {bool busy = false}) => labelled
            ? AppButton.secondary(key: ValueKey(key), size: AppButtonSize.sm, icon: icon, label: label, busy: busy, onPressed: busy ? null : onTap)
            : AppIconButton(key: ValueKey(key), icon: icon, tooltip: label, busy: busy, onPressed: busy ? null : onTap);
        return Row(children: [
          Expanded(child: AppSearchField(controller: search, hint: 'search_student_by_name_email'.tr, onChanged: onQuery)),
          const SizedBox(width: AppSpace.xs),
          labelled
              ? ClFilterChip(
                  key: const ValueKey('course_students.sort'),
                  icon: Icons.swap_vert_rounded,
                  label: sort.label,
                  selected: false,
                  onTap: () => _pickSort(context),
                )
              : AppIconButton(
                  key: const ValueKey('course_students.sort'),
                  icon: Icons.swap_vert_rounded,
                  tooltip: '${t('ترتيب', 'Sort')}: ${sort.label}',
                  onPressed: () => _pickSort(context),
                ),
          if (onExport != null) ...[
            const SizedBox(width: AppSpace.xs),
            act('course_students.export', Icons.file_download_outlined, t('تصدير', 'Export'), onExport),
          ],
          if (onCertificate != null) ...[
            const SizedBox(width: AppSpace.xs),
            act('course_students.certificate_all', Icons.workspace_premium_outlined, t('شهادة للجميع', 'Certificate to all'), onCertificate, busy: certificateBusy),
          ],
        ]);
      }),
      const SizedBox(height: AppSpace.xxs),
      AppHScroll(
        key: const ValueKey('course_students.filter'),
        thumbVisibility: false,
        child: Row(children: [
          for (final (i, f) in StudentFilter.values.indexed) ...[
            if (i > 0) const SizedBox(width: AppSpace.xs),
            ClFilterChip(label: f.label, count: countOf(f), selected: f == filter, onTap: () => onFilter(f)),
          ],
        ]),
      ),
    ]);
  }
}

/// The selection's bar at the bottom: how many, Clear, Nudge.
class CourseStudentsSelectionBar extends StatelessWidget {
  const CourseStudentsSelectionBar({super.key, required this.count, required this.onClear, required this.onNudge, this.canNudge = true});

  final int count;
  final bool canNudge;
  final VoidCallback onClear;
  final VoidCallback onNudge;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    return Center(
      heightFactor: 1,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.sm),
        child: Material(
          color: set.heroStops.last,
          elevation: AppSpace.xs,
          borderRadius: BorderRadius.circular(AppRadius.cardWide),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.md, AppSpace.xs, AppSpace.xs, AppSpace.xs),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(
                child: Text(
                  countText(count, ar1: 'طالب واحد محدد', ar2: 'طالبان محددان', arFew: '{n} طلاب محددون', arMany: '{n} طالبًا محددًا',
                      en1: '1 selected', en: '{n} selected'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.bodyStrong(context).copyWith(color: c.onHero),
                ),
              ),
              if (canNudge) ...[
                AppSpace.gapSm,
                ClSunPill(
                  key: const ValueKey('course_students.selection.nudge'),
                  label: t('تذكيرهم', 'Nudge'),
                  icon: Icons.notifications_none_rounded,
                  onPressed: onNudge,
                ),
              ],
              IconButton(
                key: const ValueKey('course_students.selection.clear'),
                icon: Icon(Icons.close_rounded, color: c.onHero),
                tooltip: t('إلغاء التحديد', 'Clear selection'),
                onPressed: onClear,
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Body — cards on phones, two columns once there is room.
// ─────────────────────────────────────────────────────────────────────────────

class _StudentsSliver extends StatelessWidget {
  final VoidCallback onRetry;
  final ValueChanged<EnrolledStudent> onNudge;

  const _StudentsSliver({required this.onRetry, required this.onNudge});

  /// From this list width the cards sit in two columns.
  static const double _twoColumns = 900;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<EnrolledStudentsProvider>();

    if (p.isLoading && p.students.isEmpty) {
      return const SliverPadding(
        padding: EdgeInsets.only(top: AppSpace.sm),
        sliver: SliverToBoxAdapter(child: AppListSkeleton()),
      );
    }

    // A failed first load used to show "no students yet": say it failed and offer a retry.
    if (p.students.isEmpty && p.hasError) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: AppErrorState(message: p.errorMessage ?? 'failed_to_load'.tr, onRetry: onRetry),
      );
    }

    if (p.students.isEmpty) {
      return SliverFillRemaining(hasScrollBody: false, child: _noStudents(p));
    }

    // The list's own width: with the detail panel open beside it the list is narrower than the window.
    MasterDetailScope.maybeOf(context)?.controller.siblings = [
      for (final s in p.students) EntityRef(EntityKind.student, s.id, label: s.name, imageUrl: s.imageUrl),
    ];
    final now = DateTime.now().toUtc();
    return SliverLayoutBuilder(builder: (context, box) {
      final columns = box.crossAxisExtent >= _twoColumns ? 2 : 1;
      Widget card(int i) => AppReveal(
            index: i,
            group: 'course_students',
            child: _StudentTile(student: p.students[i], now: now, onNudge: onNudge),
          );
      final rows = (p.students.length / columns).ceil();
      return SliverPadding(
        padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xl),
        sliver: SliverMainAxisGroup(slivers: [
          SliverList.separated(
            itemCount: rows,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpace.xs),
            itemBuilder: (_, r) {
              if (columns == 1) return card(r);
              final a = r * 2, b = a + 1;
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: card(a)),
                const SizedBox(width: AppSpace.xs),
                Expanded(child: b < p.students.length ? card(b) : const SizedBox.shrink()),
              ]);
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: AppSpace.md)),
          SliverToBoxAdapter(child: _LoadMoreFooter(provider: p)),
        ]),
      );
    });
  }
}

/// A card wired to the provider and the panel: tap opens the student (or toggles while selecting), long press selects.
class _StudentTile extends StatelessWidget {
  const _StudentTile({required this.student, required this.now, required this.onNudge, this.onOpen, this.onMore});

  /// The card's ⋮ (the details dialog: progress, certificates, nudge).
  final ValueChanged<EnrolledStudent>? onMore;

  /// Opens the student where there is no detail panel (the course page's tab).
  final ValueChanged<EnrolledStudent>? onOpen;

  final EnrolledStudent student;
  final DateTime now;
  final ValueChanged<EnrolledStudent> onNudge;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<EnrolledStudentsProvider>();
    final panel = MasterDetailScope.maybeOf(context)?.controller;
    final ref = EntityRef(EntityKind.student, student.id, label: student.name, imageUrl: student.imageUrl);
    Widget build(bool open) => CourseStudentCard(
          student: student,
          now: now,
          classAverage: p.summary.enrolled > 1 ? p.summary.avgProgress : null,
          selected: open,
          selecting: p.selecting,
          checked: p.selected.contains(student.id),
          showNudge: p.nudgeEnabled && student.atRisk && student.canNudge,
          onTap: p.selecting ? () => p.toggleSelected(student.id) : () => onOpen != null ? onOpen!(student) : EntityNavigator.open(context, ref),
          onLongPress: p.nudgeEnabled ? () => p.toggleSelected(student.id) : null,
          onCheck: p.nudgeEnabled ? () => p.toggleSelected(student.id) : null,
          onNudge: () => onNudge(student),
          onMore: onMore == null ? null : () => onMore!(student),
        );
    if (panel == null) return build(false);
    return ListenableBuilder(listenable: panel, builder: (context, _) => build(panel.selectedId == student.id));
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Small footer under the list — a spinner while the next page loads, or a
// quiet "you've reached the end" once the server has nothing more to give.
// ─────────────────────────────────────────────────────────────────────────────

class _LoadMoreFooter extends StatelessWidget {
  final EnrolledStudentsProvider provider;

  const _LoadMoreFooter({required this.provider});

  @override
  Widget build(BuildContext context) {
    if (provider.isLoadingMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        child: Center(
          child: SizedBox(
            width: AppIconSize.md,
            height: AppIconSize.md,
            child: CircularProgressIndicator(strokeWidth: AppBorder.focus, color: context.colors.primary),
          ),
        ),
      );
    }
    if (!provider.hasMore && provider.students.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        child: Center(child: Text('end_of_list'.tr, style: AppType.meta(context))),
      );
    }
    return const SizedBox.shrink();
  }
}

/// "3 Nov 2026" through AppTime (platform / organization timezone), or the raw text when unreadable.
String _formatDate(String raw) {
  final d = parseServerUtc(raw);
  return d == null ? raw : AppTime.date(d);
}

// ─────────────────────────────────────────────────────────────────────────────
// Certificates — the picker, the student's certificates dialog (the panel's Certificates action).
// ─────────────────────────────────────────────────────────────────────────────

class _RingAvatar extends StatelessWidget {
  final EnrolledStudent student;
  final Color color;

  const _RingAvatar({required this.student, required this.color});

  /// The ring's side and stroke; the photo sits [_gap] inside it.
  static const double _side = 52;
  static const double _stroke = 3;
  static const double _gap = 5;
  static const double _photo = _side - 2 * _gap;

  // One stable colour per student, from the theme's roles.
  Color _avatarColor(BuildContext context) {
    final c = context.colors;
    final palette = [c.primary, c.success, c.warning, c.accent2, c.purple];
    return palette[student.id % palette.length];
  }

  @override
  Widget build(BuildContext context) {
    final url = student.imageUrl;
    return SizedBox(
      width: _side,
      height: _side,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: AppFill(
              value: student.progressPercentage.clamp(0, 100) / 100,
              builder: (context, v) => CircularProgressIndicator(
                value: v,
                strokeWidth: _stroke,
                strokeCap: StrokeCap.round,
                backgroundColor: context.colors.divider,
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
          ),
          ClipOval(
            child: (url != null && url.isNotEmpty)
                ? Image.network(
                    url,
                    width: _photo,
                    height: _photo,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => _initials(context),
                  )
                : _initials(context),
          ),
        ],
      ),
    );
  }

  Widget _initials(BuildContext context) {
    final tone = _avatarColor(context);
    return Container(
      width: _photo,
      height: _photo,
      color: appTintOn(context, tone),
      alignment: Alignment.center,
      child: Text(
        student.initials,
        style: AppType.bodyStrong(context).copyWith(color: appInk(context, tone)),
      ),
    );
  }
}

/// The certificate picker's rows (a sheet): one 48 px row per certificate, the gold glyph, the title.
class _CertificatePicker extends StatelessWidget {
  final List<CourseCertificate> certificates;

  const _CertificatePicker({required this.certificates});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppSheetContent(
      title: 'choose_certificate_title'.tr,
      children: [
        for (final cert in certificates)
          InkWell(
            borderRadius: AppRadius.controlAll,
            onTap: () => Navigator.pop(context, cert),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
                child: Row(children: [
                  Icon(Icons.workspace_premium_rounded, size: AppIconSize.md, color: c.accent2),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(child: Text(cert.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context))),
                  Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textLight),
                ]),
              ),
            ),
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Shared helpers
// ─────────────────────────────────────────────────────────────────────────────

/// Returns the only certificate directly, or lets the teacher pick one.
Future<CourseCertificate?> _pickCertificate(
    BuildContext context, List<CourseCertificate> certs) async {
  if (certs.isEmpty) {
    showAppNotice('no_certificate_for_course'.tr, error: true);
    return null;
  }
  if (certs.length == 1) return certs.first;
  return showAppSheet<CourseCertificate>(context, (_) => _CertificatePicker(certificates: certs));
}

void _showResultSnack(BuildContext context, bool success, String okMessage) {
  showAppNotice(success ? okMessage : 'certificate_send_failed'.tr, error: !success);
}

// ─────────────────────────────────────────────────────────────────────────────
// Student's certificates — the kit's dialog, opened from the detail panel's
// Certificates action. The dialog lives on the root navigator, so the
// provider is re-supplied.
// ─────────────────────────────────────────────────────────────────────────────

Color _progressColorOf(BuildContext context, EnrolledStudent student) {
  if (student.progressPercentage >= 80) return context.colors.success;
  if (student.progressPercentage >= 40) return context.colors.primary;
  return context.colors.warning;
}

void _showStudentDialog(
    BuildContext context, EnrolledStudent student, TeacherCourse course, Color color, {bool profile = false}) {
  final provider = context.read<EnrolledStudentsProvider>();
  showAppDialog<void>(
    context,
    title: student.name,
    body: ChangeNotifierProvider.value(
      value: provider,
      child: _StudentDetailsBody(student: student, course: course, color: color),
    ),
    actions: [
      Builder(builder: (ctx) => AppButton.ghost(label: 'close'.tr, onPressed: () => Navigator.pop(ctx))),
      if (profile)
        Builder(
          builder: (ctx) => AppButton.primary(
            key: const ValueKey('course_student.profile'),
            label: t('ملف الطالب', 'Student profile'),
            onPressed: () {
              Navigator.pop(ctx);
              EntityNavigator.openFullPage(context, EntityRef(EntityKind.student, student.id, label: student.name, imageUrl: student.imageUrl));
            },
          ),
        ),
    ],
  );
}

class _StudentDetailsBody extends StatelessWidget {
  final EnrolledStudent student;
  final TeacherCourse course;
  final Color color;

  const _StudentDetailsBody({
    required this.student,
    required this.course,
    required this.color,
  });

  /// The progress bar's thickness.
  static const double _bar = 6;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final provider = context.watch<EnrolledStudentsProvider>();
    final pct = student.progressPercentage.clamp(0, 100).toDouble();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          _RingAvatar(student: student, color: color),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                'stat_avg_progress'.tr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.label(context),
              ),
              const SizedBox(height: AppSpace.xxs),
              AppCountUp(
                appPercent(pct.round()),
                style: AppType.figureLarge(context).copyWith(color: appInk(context, color)),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: AppSpace.sm),
        AppFill(
          value: pct / 100,
          builder: (context, v) => ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: v,
              minHeight: _bar,
              backgroundColor: c.inputBg,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.md),
        _InfoRow(icon: Icons.email_outlined, label: 'email'.tr, value: student.gmail),
        _InfoRow(icon: Icons.event_available_outlined, label: 'joined'.tr, value: _formatDate(student.enrolledAt)),
        _InfoRow(icon: Icons.flag_outlined, label: 'status'.tr, value: student.status),
        const SizedBox(height: AppSpace.lg),
        Text('certificates'.tr, style: AppType.section(context)),
        const SizedBox(height: AppSpace.xs),
        if (course.certificates.isEmpty)
          Text('no_certificate_for_course'.tr, style: AppType.meta(context))
        else
          for (final cert in course.certificates)
            _CertificateRow(cert: cert, student: student, provider: provider),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: Row(
        children: [
          Icon(icon, size: AppIconSize.sm, color: c.textMedium),
          const SizedBox(width: AppSpace.sm),
          Text(label, style: AppType.meta(context)),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.row(context),
            ),
          ),
        ],
      ),
    );
  }
}

/// One certificate inside the dialog: title, "sent N×" info, and a
/// send / resend button (always enabled, so it can be sent again).
class _CertificateRow extends StatelessWidget {
  final CourseCertificate cert;
  final EnrolledStudent student;
  final EnrolledStudentsProvider provider;

  const _CertificateRow({
    required this.cert,
    required this.student,
    required this.provider,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final count = provider.issuedCount(cert.id, student.id);
    final sending = provider.isSendingCertificate(cert.id, student.id);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: Row(
        children: [
          Icon(Icons.workspace_premium_rounded, size: AppIconSize.md, color: c.accent2),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(cert.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
                if (count > 0)
                  Text(
                    '${'certificate_sent_label'.tr} · $count×',
                    style: AppType.meta(context).copyWith(color: appInk(context, c.success)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.xs),
          Flexible(
            child: AppButton.ghost(
              label: count > 0 ? 'resend_certificate_btn'.tr : 'send_certificate_btn'.tr,
              icon: count > 0 ? Icons.replay_rounded : Icons.send_rounded,
              size: AppButtonSize.sm,
              busy: sending,
              onPressed: provider.isBulkSending
                  ? null
                  : () async {
                      final ok = await provider.sendCertificate(cert.id, student.id);
                      if (!context.mounted) return;
                      _showResultSnack(context, ok, 'certificate_sent_success'.tr);
                    },
            ),
          ),
        ],
      ),
    );
  }
}
