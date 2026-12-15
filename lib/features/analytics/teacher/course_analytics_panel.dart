// lib/features/analytics/teacher/course_analytics_panel.dart
// One course's analytics, shared by the teacher's Analytics hub (the course card and its tools sheet) and the course
// desk's Analytics tab (CourseAnalyticsPanel). The class numbers come from GET /data-lab/overview.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart';
import 'package:flutter_education_app/design/app_contrast.dart' show ensureContrast;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppPressScale;
import 'package:flutter_education_app/features/analytics/analytics_summary.dart';
import 'package:flutter_education_app/features/analytics/analytics_summary_ui.dart';
import 'package:flutter_education_app/features/analytics/analytics_ui.dart';
import 'package:flutter_education_app/features/analytics/student/student_analytics_profile_screen.dart';
import 'package:flutter_education_app/features/analytics/teacher/flags/teacher_read_flags_screen.dart';
import 'package:flutter_education_app/features/attendance/analysis/teacher/teacher_attendance_screen.dart';
import 'package:flutter_education_app/features/courses/course_list_card.dart' show courseSubjectIcon, courseSubjectKeyOf, courseToneKeyOf;
import 'package:flutter_education_app/features/data_lab/data_lab_api.dart';
import 'package:flutter_education_app/features/data_lab/data_lab_models.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';

String anCourseTitle(TeacherCourse c) => (AppConfig.lang == 'ar' ? c.titleAr : c.titleEn) ?? c.titleAr ?? c.titleEn ?? '';

/// Class snapshot of one course (from /data-lab/overview).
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

/// One course (Tea2Analysis `.ta-course`): its subject's mark, the name and who is in it, the three figures, the four
/// tools two by two; a course with students to follow is edged warm.
class CourseAnalyticsCard extends StatelessWidget {
  const CourseAnalyticsCard({super.key, required this.course, required this.snapshot, required this.loading});

  final TeacherCourse course;
  final AnCourseSnapshot? snapshot;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final title = anCourseTitle(course);
    final s = snapshot;
    final on = s != null && s.enabled;
    final risk = s?.atRisk ?? 0;
    final subject = courseSubjectKeyOf(title, subject: course.category?.nameEn);
    final tone = kit.subject(courseToneKeyOf(subject, seed: title)).tone;
    Widget figure(String label, double? v) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
            decoration: BoxDecoration(color: kit.well, borderRadius: AppRadius.chipAll),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(appDigits(anPct(v)), maxLines: 1, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        gradient: risk > 0
            ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.alphaBlend(kit.warn.tint.withValues(alpha: .4), c.cardBg), c.cardBg])
            : null,
        color: risk > 0 ? null : c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: risk > 0 ? Color.lerp(kit.line, kit.warn.color, .5)! : kit.line, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: AppTouch.min - AppSpace.xxs,
            height: AppTouch.min - AppSpace.xxs,
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: AlignmentDirectional.topEnd, end: AlignmentDirectional.bottomStart, colors: [tone.color, Color.lerp(tone.color, tone.ink, .35)!]),
              borderRadius: AppRadius.chipAll,
            ),
            child: Icon(courseSubjectIcon(subject), color: c.onHero, size: AppIconSize.md),
          ),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
              Text(appDigits([anStudentsWord(course.studentsCount), anSessionsWord(course.sessionsCount)].join(AppConfig.lang == 'ar' ? '، ' : ', ')),
                  style: AppType.meta(context)),
              if (risk > 0) ...[
                const SizedBox(height: AppSpace.xxs),
                AppStatusBadge(label: appDigits(anFmt('ta_risk_n', {'n': risk}, '{n} need attention')), tone: AppTone.warning),
              ],
            ]),
          ),
        ]),
        AppSpace.gapSm,
        if (loading)
          const AppShimmer(child: AppSkeletonBox(height: AppSpace.xxl))
        else if (on)
          Row(children: [
            figure(anMetricLabel(AnMetric.progress), s.n('progress')),
            AppSpace.gapXs,
            figure(anMetricLabel(AnMetric.attendance), s.n('attendance')),
            AppSpace.gapXs,
            figure(anMetricLabel(AnMetric.exams), s.n('exam_avg')),
          ]),
        AppSpace.gapSm,
        CourseTools(course: course, snapshot: s, open: (w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w))),
      ]),
    );
  }
}

/// The four shortcuts of a course two by two: Data Lab (the primary one, filled green), Attendance, Exams and the hard
/// questions. [stacked] puts every one on its own line (the sheet).
class CourseTools extends StatelessWidget {
  const CourseTools({super.key, required this.course, required this.snapshot, required this.open, this.stacked = false});

  final TeacherCourse course;
  final AnCourseSnapshot? snapshot;
  final ValueChanged<Widget> open;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final title = anCourseTitle(course);
    final s = snapshot;
    final off = AppConfig.disableList;
    final tools = <Widget>[
      if ((s == null || s.enabled) && !off.contains('analytics_hub.data_lab'))
        _Tool(
          icon: Icons.table_chart_outlined,
          label: 'dl_title'.tr,
          sub: (s?.published ?? 0) > 0
              ? appDigits(anFmt('ta_dl_published', {'n': s!.published}, '{n} columns shared with students'))
              : (AppConfig.lang == 'ar' ? 'كل درجات الطلاب' : 'Every mark'),
          primary: true,
          onTap: () => open(deferredDataLab(courseId: course.id, courseTitle: title)),
        ),
      if (!off.contains('analytics_hub.attendance'))
        _Tool(
          icon: Icons.check_rounded,
          label: 'analytics_btn_attendance'.tr,
          sub: 'analytics_btn_attendance_sub'.tr,
          onTap: () => open(TeacherAttendanceScreen(courseId: course.id, courseTitle: title)),
        ),
      if (!off.contains('analytics_hub.exams'))
        _Tool(
          icon: Icons.fact_check_outlined,
          label: 'analytics_btn_exams'.tr,
          sub: 'analytics_btn_exams_sub'.tr,
          onTap: () => open(deferredTeacherExamHub(courseId: course.id, courseTitle: title, orgId: course.org?.id)),
        ),
      if (!off.contains('analytics_hub.read_flags'))
        _Tool(
          icon: Icons.flag_outlined,
          label: 'tflag_btn'.tr,
          sub: 'tflag_btn_sub'.tr,
          onTap: () => open(TeacherReadFlagsScreen(courseId: course.id, courseTitle: title)),
        ),
    ];
    if (stacked) return T2TileGrid(maxColumns: 1, children: tools);
    // plain rows of two: the card itself sits in a grid that measures it (no LayoutBuilder here)
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < tools.length; i += 2) ...[
        if (i > 0) const SizedBox(height: AppSpace.xs),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: tools[i]),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: i + 1 < tools.length ? tools[i + 1] : const SizedBox.shrink()),
        ]),
      ],
    ]);
  }
}

class _Tool extends StatelessWidget {
  const _Tool({required this.icon, required this.label, required this.sub, required this.onTap, this.primary = false});

  final IconData icon;
  final String label, sub;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ok = ensureContrast(c.kit.ok.color, [c.onHero]);
    return AppPressScale(
      child: Material(
        color: primary ? ok : c.cardBg,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.chipAll, side: BorderSide(color: primary ? ok : c.kit.line, width: AppBorder.strong)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.xs),
              child: Row(children: [
                Icon(icon, size: AppIconSize.sm, color: primary ? c.onHero : c.textMedium),
                const SizedBox(width: AppSpace.xs),
                Expanded(
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: primary ? c.onHero : null)),
                    Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: primary ? c.onHero : null)),
                  ]),
                ),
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
