// lib/features/analytics/teacher/course_analytics_panel.dart
// One course's analytics, shared by the teacher's Analytics hub (the course card and its tools sheet) and the course
// desk's Analytics tab (CourseAnalyticsPanel). The class numbers come from GET /data-lab/overview.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppPressScale;
import 'package:flutter_education_app/features/analytics/analytics_summary.dart';
import 'package:flutter_education_app/features/analytics/analytics_ui.dart';
import 'package:flutter_education_app/features/analytics/student/analytics_editorial.dart';
import 'package:flutter_education_app/features/analytics/student/student_analytics_profile_screen.dart';
import 'package:flutter_education_app/features/analytics/teacher/flags/teacher_read_flags_screen.dart';
import 'package:flutter_education_app/features/attendance/analysis/teacher/teacher_attendance_screen.dart';
import 'package:flutter_education_app/features/data_lab/data_lab_api.dart';
import 'package:flutter_education_app/features/data_lab/data_lab_models.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';

String anCourseTitle(TeacherCourse c) => (AppConfig.lang == 'ar' ? c.titleAr : c.titleEn) ?? c.titleAr ?? c.titleEn ?? '';

/// Class snapshot of one course (one item of GET /data-lab/overview).
class AnCourseSnapshot {
  AnCourseSnapshot(this.j);

  final Map<String, dynamic> j;

  bool get enabled => j['enabled'] != false;
  double? n(String k) => dlNum(j[k]);
  int get atRisk => (j['at_risk'] as num?)?.toInt() ?? 0;
  int get published => (j['published_columns'] as num?)?.toInt() ?? 0;
  List<Map<String, dynamic>> get risk => dlList(j['at_risk_preview']);
}

// ── Course card ──────────────────────────────────────────────────────────────

class CourseAnalyticsCard extends StatelessWidget {
  const CourseAnalyticsCard({super.key, required this.course, required this.snapshot, required this.loading});

  final TeacherCourse course;
  final AnCourseSnapshot? snapshot;
  final bool loading;

  /// The width of a metric's label column (the bars line up under each other).
  static const double _metricLabel = 104;

  /// The width of a metric's figure column.
  static const double _metricFigure = 48;

  /// The pass-rate ring beside the title.
  static const double _ring = 56;
  static const double _ringStroke = 5;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final title = anCourseTitle(course);
    final s = snapshot;
    final hasNumbers = s != null && s.enabled && (s.n('progress') != null || s.n('attendance') != null || s.n('exam_avg') != null);
    final risk = s?.atRisk ?? 0;

    Widget metric(String label, double? v, IconData icon) => Padding(
      padding: const EdgeInsets.only(top: AppSpace.xs),
      child: Row(children: [
        Icon(icon, size: AppIconSize.xs, color: c.textLight),
        const SizedBox(width: AppSpace.xs),
        SizedBox(
          width: _metricLabel,
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        ),
        Expanded(child: AnBar(value: v, height: AppSpace.xs - 2)),
        SizedBox(
          width: _metricFigure,
          child: Text(
            anPct(v),
            textAlign: TextAlign.end,
            style: AppType.row(context).copyWith(
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ]),
    );

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // ── title: the course's mark, its name, who is in it ──
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.md, AppSpace.md, AppSpace.sm, AppSpace.xs),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AnalyticsCourseMark(courseId: course.id),
            AppSpace.gapSm,
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
                const SizedBox(height: AppSpace.xxs),
                Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xxs, children: [
                  AnalyticsFact(icon: Icons.people_rounded, text: anStudentsWord(course.studentsCount)),
                  AnalyticsFact(icon: Icons.video_library_outlined, text: anSessionsWord(course.sessionsCount)),
                ]),
                if (risk > 0) ...[
                  const SizedBox(height: AppSpace.xs),
                  AppStatusBadge(
                    label: anFmt('ta_risk_n', {'n': risk}, '{n} need attention'),
                    tone: AppTone.warning,
                    icon: Icons.volunteer_activism_rounded,
                  ),
                ],
              ]),
            ),
            if (hasNumbers && s.n('exam_pass_rate') != null) ...[
              AppSpace.gapXs,
              Tooltip(
                message: anTr('ta_pass_rate', 'Students passing on exam average'),
                child: AnRing(value: s.n('exam_pass_rate'), size: _ring, stroke: _ringStroke),
              ),
            ],
          ]),
        ),
        // ── class snapshot ──
        if (loading)
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.xxs),
            child: AppShimmer(
              child: Column(children: [
                for (var i = 0; i < 3; i++)
                  const Padding(
                    padding: EdgeInsets.only(top: AppSpace.sm),
                    child: AppSkeletonBox(height: AppSpace.xs),
                  ),
              ]),
            ),
          )
        else if (hasNumbers)
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.xxs),
            child: Column(children: [
              metric(anTr('ta_class_progress', 'Class progress'), s.n('progress'), Icons.route_rounded),
              metric('attendance_rate'.tr, s.n('attendance'), Icons.event_available_rounded),
              metric('sa_avg_score'.tr, s.n('exam_avg'), Icons.bar_chart_rounded),
            ]),
          ),
        // ── the course's tools ──
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.sm, AppSpace.sm, AppSpace.sm),
          child: CourseTools(
            course: course,
            snapshot: s,
            open: (w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w)),
          ),
        ),
      ]),
    );
  }
}

/// The four shortcuts of a course: Data Lab (the primary one, solid emerald) and Attendance · Exams · Read flags as
/// quiet wells. [stacked] puts every row on its own line (the sheet); otherwise Attendance and Exams share one.
class CourseTools extends StatelessWidget {
  const CourseTools({super.key, required this.course, required this.snapshot, required this.open, this.stacked = false});

  final TeacherCourse course;
  final AnCourseSnapshot? snapshot;
  final ValueChanged<Widget> open;
  final bool stacked;

  /// From this width Attendance and Exams sit side by side.
  static const double _pairFrom = 480;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final title = anCourseTitle(course);
    final s = snapshot;
    final attendance = ParentComponent(
      featureKey: 'analytics_hub.attendance',
      child: _ToolRow(
        icon: Icons.fact_check_rounded,
        label: 'analytics_btn_attendance'.tr,
        sublabel: 'analytics_btn_attendance_sub'.tr,
        color: c.success,
        onTap: () => open(TeacherAttendanceScreen(courseId: course.id, courseTitle: title)),
      ),
    );
    final exams = ParentComponent(
      featureKey: 'analytics_hub.exams',
      child: _ToolRow(
        icon: Icons.quiz_rounded,
        label: 'analytics_btn_exams'.tr,
        sublabel: 'analytics_btn_exams_sub'.tr,
        color: c.primary,
        onTap: () => open(deferredTeacherExamHub(courseId: course.id, courseTitle: title, orgId: course.org?.id)),
      ),
    );
    // Attendance and Exams share a line only where both names fit (a phone stacks them)
    return LayoutBuilder(builder: (context, box) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (s == null || s.enabled) ...[
        ParentComponent(
          featureKey: 'analytics_hub.data_lab',
          child: _DataLabButton(
            published: s?.published ?? 0,
            onTap: () => open(deferredDataLab(courseId: course.id, courseTitle: title)),
          ),
        ),
        AppSpace.gapXs,
      ],
      if (stacked || box.maxWidth < _pairFrom) ...[
        attendance,
        AppSpace.gapXs,
        exams,
      ] else
        Row(children: [
          Expanded(child: attendance),
          AppSpace.gapXs,
          Expanded(child: exams),
        ]),
      AppSpace.gapXs,
      ParentComponent(
        featureKey: 'analytics_hub.read_flags',
        child: _ToolRow(
          icon: Icons.flag_rounded,
          label: 'tflag_btn'.tr,
          sublabel: 'tflag_btn_sub'.tr,
          color: c.danger,
          onTap: () => open(TeacherReadFlagsScreen(courseId: course.id, courseTitle: title)),
        ),
      ),
    ]));
  }
}

/// Data Lab, the course's primary tool: solid emerald with the on-hero ink (the primary action, never a gradient).
class _DataLabButton extends StatelessWidget {
  const _DataLabButton({required this.published, required this.onTap});

  final int published;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppPressScale(
      child: Material(
        color: c.primary,
        borderRadius: AppRadius.controlAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.primary),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.sm, AppSpace.xs, AppSpace.sm, AppSpace.xs),
              child: Row(children: [
                Container(
                  width: AppTouch.min - AppSpace.sm,
                  height: AppTouch.min - AppSpace.sm,
                  decoration: BoxDecoration(color: c.heroGlass, borderRadius: AppRadius.chipAll),
                  child: Icon(Icons.science_rounded, color: c.onHero, size: AppIconSize.md),
                ),
                AppSpace.gapSm,
                Expanded(
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('dl_title'.tr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.bodyStrong(context).copyWith(color: c.onHero)),
                    Text(
                      published > 0
                          ? anFmt('ta_dl_published', {'n': published}, '{n} columns shared with students')
                          : anTr('ta_dl_sub', 'Grades, formulas, imports and certificates — in one sheet'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.meta(context).copyWith(color: c.onHeroMuted),
                    ),
                  ]),
                ),
                AppSpace.gapXs,
                Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.onHeroMuted),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A secondary tool: a quiet well (the input tone, no border) with a tinted icon, the name in ink and one line.
class _ToolRow extends StatelessWidget {
  final IconData icon;
  final String label, sublabel;
  final Color color;
  final VoidCallback onTap;

  const _ToolRow({required this.icon, required this.label, required this.sublabel, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tint = appTintOn(context, color, surface: c.inputBg);
    return AppPressScale(
      child: Material(
        color: c.inputBg,
        borderRadius: AppRadius.controlAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.primary),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.sm, AppSpace.xs, AppSpace.xs, AppSpace.xs),
              child: Row(children: [
                Container(
                  width: AppTouch.min - AppSpace.sm,
                  height: AppTouch.min - AppSpace.sm,
                  decoration: BoxDecoration(color: tint, borderRadius: AppRadius.chipAll),
                  child: Icon(icon, color: appInkOn(context, color, tint), size: AppIconSize.md),
                ),
                AppSpace.gapSm,
                Expanded(
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
                    Text(sublabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textLight),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}


/// The course desk's Analytics tab: three large figures (progress, attendance, exam average), this course's students
/// who need follow-up and the four tools. Makes ONE overview call for the course when first built; a [snapshot] the
/// caller already holds skips it.
class CourseAnalyticsPanel extends StatefulWidget {
  const CourseAnalyticsPanel({super.key, required this.course, this.snapshot, this.api});

  final TeacherCourse course;
  final AnCourseSnapshot? snapshot;

  /// For tests.
  final DataLabApi? api;

  @override
  State<CourseAnalyticsPanel> createState() => _CourseAnalyticsPanelState();
}

class _CourseAnalyticsPanelState extends State<CourseAnalyticsPanel> {
  AnCourseSnapshot? _snap;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _snap = widget.snapshot;
    if (_snap == null) {
      _loading = true;
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final r = await (widget.api ?? DataLabApi()).overview(courseIds: [widget.course.id]);
      for (final x in dlList(r['items'])) {
        if ((x['course_id'] as num?)?.toInt() == widget.course.id) _snap = AnCourseSnapshot(x);
      }
    } catch (_) {
      // the panel still works: no figures, the tools stay
    }
    if (mounted) setState(() => _loading = false);
  }

  void _open(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    final course = widget.course;
    final s = _snap;
    final on = s != null && s.enabled;
    final figures = <(String, double?, IconData)>[
      (anTr('ta_class_progress', 'Class progress'), on ? s.n('progress') : null, Icons.route_rounded),
      ('attendance_rate'.tr, on ? s.n('attendance') : null, Icons.event_available_rounded),
      ('sa_avg_score'.tr, on ? s.n('exam_avg') : null, Icons.bar_chart_rounded),
    ];
    final risk = on ? s.risk : const <Map<String, dynamic>>[];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_loading)
        const AppLoadingState(shape: AppLoadingShape.cards, items: 2)
      else
        AppCard(
          child: LayoutBuilder(builder: (context, box) {
            final tiles = [for (final f in figures) _Figure(label: f.$1, value: f.$2, icon: f.$3)];
            if (box.maxWidth < 420) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var i = 0; i < tiles.length; i++) ...[if (i > 0) AppSpace.gapSm, tiles[i]],
              ]);
            }
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var i = 0; i < tiles.length; i++) ...[if (i > 0) AppSpace.gapSm, Expanded(child: tiles[i])],
            ]);
          }),
        ),
      if (risk.isNotEmpty) ...[
        AppSpace.gapSm,
        AppCard(
          title: 't2_an_attention'.tr,
          action: AppCountBadge(count: s!.atRisk, tone: AppTone.warning),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final p in risk.take(5))
              _RiskRow(
                name: '${p['name']}',
                attendance: dlNum(p['attendance']),
                exams: dlNum(p['exam_avg']),
                onTap: () => _open(StudentAnalyticsProfileScreen.forTeacher(
                  studentId: (p['student_id'] as num).toInt(),
                  studentName: '${p['name']}',
                  courseId: course.id,
                )),
              ),
          ]),
        ),
      ],
      AppSpace.gapSm,
      AppCard(child: CourseTools(course: course, snapshot: s, open: _open)),
    ]);
  }
}

/// One large figure: the number, its label and a bar.
class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value, required this.icon});

  final String label;
  final double? value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: '$label: ${anPct(value)}',
      child: ExcludeSemantics(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, size: AppIconSize.xs, color: c.textLight),
            AppSpace.gapXs,
            Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
          ]),
          AppSpace.gapXs,
          Text(anPct(value),
              textDirection: TextDirection.ltr,
              style: AppType.section(context).copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
          AppSpace.gapXs,
          AnBar(value: value, height: AppSpace.xs - 2),
        ]),
      ),
    );
  }
}

/// A student under the follow-up thresholds: the name and the low figures; opens their analytics profile.
class _RiskRow extends StatelessWidget {
  const _RiskRow({required this.name, this.attendance, this.exams, this.onTap});

  final String name;
  final double? attendance, exams;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tags = <Widget>[
      if (attendance != null && attendance! < kAnLowAttendance)
        AppStatusBadge(label: anFmt('t2_an_tag_att', {'pct': anIsolate(anPct(attendance))}), tone: AppTone.danger),
      if (exams != null && exams! < kAnLowExams)
        AppStatusBadge(label: anFmt('t2_an_tag_exams', {'pct': anIsolate(anPct(exams))}), tone: AppTone.warning),
    ];
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.controlAll,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.primary),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
          child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220),
              child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
            ),
            ...tags,
          ]),
        ),
      ),
    );
  }
}
