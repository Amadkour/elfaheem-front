// lib/features/analytics/teacher/analytics_hub_screen.dart
// The instructor's analytics — the "Analysis" tab (kill switch teacher_tab_analysis). Same summary language as the
// student's (shared/analytics/analytics_summary*.dart):
//
//   • header: "Analytics" + one line, refresh for mouse users
//   • hero: class progress · attendance · exam average (averaged over the courses) as concentric rings, ONE sentence
//     ("6 students could use your attention this week.")
//   • four count tiles: courses · students · need attention · exam pass rate
//   • "For you": students at risk, weak attendance, a low pass rate, marks not shared yet, the strongest class
//   • "Your classes": one bar per course for Progress | Attendance | Exams (segmented); a bar opens the course's tools
//     (Data Lab · Attendance · Exams · Read flags); "All courses" = search + the full course cards
//   • "Needs your attention": students under 60 % attendance or 50 % in exams across every course, the first 3 +
//     Show all — tap one → their analytics profile (the same profile the student and the parent see)
// The class numbers come from GET /api/v1/data-lab/overview (one call for every course); when Data Lab is off for a
// course it simply has no figures and keeps its shortcuts.
library;

import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/features/analytics/analytics_summary.dart';
import 'package:flutter_education_app/features/analytics/analytics_summary_ui.dart';
import 'package:flutter_education_app/features/analytics/analytics_ui.dart';
import 'package:flutter_education_app/features/analytics/student/student_analytics_profile_screen.dart';
import 'package:flutter_education_app/features/analytics/student/student_analytics_provider.dart';
import 'package:flutter_education_app/features/courses/teacher/teacher_courses_provider.dart';
import 'package:flutter_education_app/features/data_lab/data_lab_api.dart';
import 'package:flutter_education_app/features/data_lab/data_lab_models.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart';
import 'package:flutter_education_app/features/attendance/analysis/teacher/teacher_attendance_screen.dart';
import 'package:flutter_education_app/features/analytics/teacher/flags/teacher_read_flags_screen.dart';
import 'package:flutter_education_app/design/app_contrast.dart' show ensureContrast;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/courses/course_list_card.dart' show courseSubjectIcon, courseSubjectKeyOf, courseToneKeyOf;
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppPressScale;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';
import 'package:flutter_education_app/features/rag/app_assistant.dart' show AppAssistant, appAssistantFeatureKey;

String _courseTitle(TeacherCourse c) => (AppConfig.lang == 'ar' ? c.titleAr : c.titleEn) ?? c.titleAr ?? c.titleEn ?? '';

/// Class snapshot of one course (from /data-lab/overview).
class _Snapshot {
  _Snapshot(this.j);

  final Map<String, dynamic> j;

  bool get enabled => j['enabled'] != false;
  double? n(String k) => dlNum(j[k]);
  int get atRisk => (j['at_risk'] as num?)?.toInt() ?? 0;
  int get published => (j['published_columns'] as num?)?.toInt() ?? 0;
  List<Map<String, dynamic>> get risk => dlList(j['at_risk_preview']);
}

class _OverviewStore extends ChangeNotifier {
  final _api = DataLabApi();
  Map<int, _Snapshot> byCourse = {};
  bool loading = false, failed = false;
  String _sig = '';

  /// True once a load for the current course list finished (well or not).
  bool get settled => !loading && _sig.isNotEmpty;

  Future<void> load(List<int> ids, {bool force = false}) async {
    final sig = ids.join(',');
    if (!force && sig == _sig) return;
    _sig = sig;
    if (ids.isEmpty) return;
    loading = true;
    notifyListeners();
    try {
      final r = await _api.overview(courseIds: ids);
      byCourse = {for (final x in dlList(r['items'])) (x['course_id'] as num).toInt(): _Snapshot(x)};
      failed = false;
    } catch (_) {
      failed = true; // the hub still works: the courses just have no figures
    } finally {
      loading = false;
      notifyListeners();
    }
  }
}

/// A course + its class snapshot as plain numbers for the summary.
AnCourseFacts _facts(TeacherCourse c, _Snapshot? s) {
  final on = s != null && s.enabled;
  return AnCourseFacts(
    id: c.id,
    title: _courseTitle(c),
    progress: on ? s.n('progress') : null,
    attendance: on ? s.n('attendance') : null,
    exams: on ? s.n('exam_avg') : null,
    lectures: c.sessionsCount,
    students: c.studentsCount,
    atRisk: on ? s.atRisk : 0,
    passRate: on ? s.n('exam_pass_rate') : null,
    sharedMarks: on ? s.published : null,
  );
}

class TeacherAnalyticsHubScreen extends StatefulWidget {
  const TeacherAnalyticsHubScreen({super.key});

  @override
  State<TeacherAnalyticsHubScreen> createState() => _TeacherAnalyticsHubScreenState();
}

class _TeacherAnalyticsHubScreenState extends State<TeacherAnalyticsHubScreen> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final _store = _OverviewStore();
  AnMetric _metric = AnMetric.progress;

  @override
  void initState() {
    super.initState();
    _store.addListener(_onStore);
    // The Courses tab may never have been opened (lazy tabs): load the list on demand, once.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<TeacherCoursesProvider>().ensureLoaded();
    });
  }

  void _onStore() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _store
      ..removeListener(_onStore)
      ..dispose();
    super.dispose();
  }

  void _push(Widget screen) => Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  /// Every exam across the courses (D-300).
  void _openAllExams() => _push(deferredExamsHome());

  TeacherCourse? _course(int? id) {
    for (final c in context.read<TeacherCoursesProvider>().allCourses) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// The course's tools in a sheet (the same four shortcuts as its full card).
  void _openTools(TeacherCourse course) {
    final title = _courseTitle(course);
    final s = _store.byCourse[course.id];
    showAppSheet<void>(context, (ctx) {
      void go(Widget w) {
        Navigator.pop(ctx);
        _push(w);
      }

      return AppSheetContent(
        title: title,
        children: [
          _CourseTools(
            course: course,
            snapshot: s,
            stacked: true,
            open: go,
          ),
        ],
      );
    });
  }

  VoidCallback? _insightAction(AnInsight i) {
    final course = _course(i.courseId);
    if (course == null) return null;
    final title = _courseTitle(course);
    return switch (i.target) {
      AnTarget.attendance => () => _push(TeacherAttendanceScreen(courseId: course.id, courseTitle: title)),
      AnTarget.exams => () => _push(deferredTeacherExamHub(courseId: course.id, courseTitle: title, orgId: course.org?.id)),
      AnTarget.dataLab => () => _push(deferredDataLab(courseId: course.id, courseTitle: title)),
      AnTarget.course || AnTarget.review => () => _openTools(course),
      AnTarget.none => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final prov = context.watch<TeacherCoursesProvider>();
    final all = prov.allCourses;
    // (re)load the class numbers whenever the course list changes
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !prov.isLoading) _store.load([for (final c in all) c.id]);
    });

    final loading = ((prov.isLoading || !prov.loadedOnce) && all.isEmpty) ||
        (all.isNotEmpty && !_store.settled && _store.byCourse.isEmpty);
    final facts = [for (final x in all) _facts(x, _store.byCourse[x.id])];

    final List<Widget> body;
    if (loading) {
      body = [const AppLoadingState(shape: AppLoadingShape.cards, items: 3)];
    } else if (all.isEmpty) {
      body = [
        AppCard(
          child: AppEmpty(icon: Icons.school_outlined, title: 'no_courses_yet'.tr, message: 'add_course_first_hint'.tr),
        ),
      ];
    } else {
      body = _summary(all, facts);
    }

    return T2HeroPage(
      pageKey: const ValueKey('analytics_hub'),
      onRefresh: () => _store.load([for (final c in all) c.id], force: true),
      hero: _hero(all, facts, loading: loading),
      children: body,
    );
  }

  /// The band: "your classes at a glance", the week's headline, the four counts and (wide) the class rings.
  Widget _hero(List<TeacherCourse> all, List<AnCourseFacts> facts, {required bool loading}) {
    final ready = !loading && all.isNotEmpty;
    final totals = anTotals(facts);
    final risk = facts.fold<int>(0, (s, f) => s + f.atRisk);
    final passRate = anMean(facts.map((f) => f.passRate));
    final examsOff = AppConfig.disableList.contains('exam.all_exams');
    return ParentComponent(
      featureKey: 'analytics_hub.header',
      child: AppHero(
        kicker: 't2_an_kicker'.tr,
        title: ready ? appDigits(anHeadlineText(teacherHeadline(facts))) : anTr('an2_title', 'Analytics'),
        subtitle: ready ? null : anTr('an2_sub_teacher', 'How your classes are doing'),
        stats: ready
            ? [
                AppHeroStat(value: appNumber(all.length), label: 't2_an_stat_courses'.tr),
                AppHeroStat(
                    value: appCompactNumber(all.fold<int>(0, (s, x) => s + x.studentsCount)),
                    label: 't2_an_stat_students'.tr),
                AppHeroStat(value: appNumber(risk), label: 't2_an_stat_follow'.tr),
                AppHeroStat(value: anPct(passRate), label: 't2_an_stat_pass'.tr, onTap: examsOff ? null : _openAllExams),
              ]
            : const [],
        trailing: ready && totals.overall != null ? _RingsCard(totals: totals) : null,
      ),
    );
  }

  List<Widget> _summary(List<TeacherCourse> all, List<AnCourseFacts> facts) {
    final metrics = anAvailableMetrics(facts);
    final metric = metrics.contains(_metric) ? _metric : (metrics.isEmpty ? AnMetric.progress : metrics.first);

    // "This week, for you": the nudges as tiles, each with its one link
    final insights = teacherInsights(facts, max: 5);
    final forYou = AppCard(
      title: 't2_an_for_you'.tr,
      action: AppButton.ghost(
        label: 't2_an_refresh'.tr,
        icon: Icons.history_rounded,
        size: AppButtonSize.sm,
        onPressed: () => _store.load([for (final c in all) c.id], force: true),
      ),
      child: insights.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
              child: Text(anHeadlineText(teacherHeadline(facts)), style: AppType.body(context)),
            )
          : T2TileGrid(maxColumns: 5, minTile: 180, children: [for (final i in insights) _insightTile(i)]),
    );

    final classes = metrics.isEmpty
        ? null
        : _ClassesCard(
            metric: metric,
            metrics: metrics,
            onMetric: (m) => setState(() => _metric = m),
            rows: [
              for (final f in anRankBy(facts, metric))
                (
                  title: f.title,
                  value: f.value(metric),
                  flag: f.atRisk > 0,
                  onTap: () {
                    final course = _course(f.id);
                    if (course != null) _openTools(course);
                  },
                ),
            ],
            footer: ParentComponent(
              featureKey: 'exam.all_exams',
              child: AppButton.ghost(
                key: const ValueKey('analytics_hub.all_exams'),
                label: anTr('an_all_exams', 'All exams'),
                icon: Icons.fact_check_outlined,
                size: AppButtonSize.sm,
                onPressed: _openAllExams,
              ),
            ),
          );

    // students who need attention, across every course — worst first
    final titles = {for (final x in all) x.id: _courseTitle(x)};
    final people = <(int, Map<String, dynamic>)>[
      for (final e in _store.byCourse.entries)
        for (final s in e.value.risk) (e.key, s),
    ]..sort((a, b) => (anAverage([dlNum(a.$2['attendance']), dlNum(a.$2['exam_avg'])]) ?? 100)
        .compareTo(anAverage([dlNum(b.$2['attendance']), dlNum(b.$2['exam_avg'])]) ?? 100));
    final attention = people.isEmpty
        ? null
        : _AttentionCard(
            rows: [
              for (final (courseId, s) in people.take(20))
                _PersonRow(
                  name: '${s['name']}',
                  course: titles[courseId] ?? '',
                  attendance: dlNum(s['attendance']),
                  exams: dlNum(s['exam_avg']),
                  onTap: () => _push(StudentAnalyticsProfileScreen.forTeacher(
                    studentId: (s['student_id'] as num).toInt(),
                    studentName: '${s['name']}',
                    courseId: courseId,
                  )),
                ),
            ],
          );

    return [
      forYou,
      T2Columns(
        startFlex: 2,
        endFlex: 1,
        start: [?classes, _AllCoursesCard(store: _store, courses: all)],
        end: [?attention, if (!AppConfig.disableList.contains(appAssistantFeatureKey)) const _AskCard()],
      ),
    ];
  }

  /// One nudge as the reference's tile: what, one line of figures, and where to act.
  Widget _insightTile(AnInsight i) {
    final kit = context.colors.kit;
    final pct = anIsolate(anPct(i.value));
    final (IconData icon, KitTone tone, String title, String? sub, String? link) = switch (i.kind) {
      AnInsightKind.studentsAtRisk => (
          Icons.warning_amber_rounded,
          kit.warmTone,
          anFmt('t2_an_risk_title', {'students': anStudentsWord(i.n)}),
          '${i.course}: ${'t2_an_risk_sub'.tr}',
          't2_an_risk_link'.tr,
        ),
      AnInsightKind.classLowAttendance => (
          Icons.people_alt_outlined,
          kit.primaryTone,
          anFmt('t2_an_att_title', {'course': i.course}),
          anFmt('t2_an_att_sub', {'pct': pct}),
          't2_an_att_link'.tr,
        ),
      AnInsightKind.lowPassRate => (
          Icons.fact_check_outlined,
          kit.live,
          anFmt('t2_an_pass_title', {'course': i.course}),
          anFmt('t2_an_pass_sub', {'pct': pct}),
          't2_an_pass_link'.tr,
        ),
      AnInsightKind.noSharedMarks => (
          Icons.visibility_outlined,
          kit.warn,
          't2_an_marks_title'.tr,
          i.course,
          't2_an_marks_link'.tr,
        ),
      AnInsightKind.strongestClass => (
          Icons.star_outline_rounded,
          kit.ok,
          anFmt('t2_an_best_title', {'course': i.course}),
          anFmt('t2_an_best_sub', {'pct': pct}),
          't2_an_best_link'.tr,
        ),
      _ => (Icons.check_circle_outline_rounded, kit.ok, anInsightText(i), null, null),
    };
    return T2InsightTile(icon: icon, tone: tone, title: appDigits(title), subtitle: sub == null ? null : appDigits(sub), link: link, onTap: _insightAction(i));
  }
}

/// The class rings on the hero's end side (wide only): progress · attendance · exams, with their figures.
class _RingsCard extends StatelessWidget {
  const _RingsCard({required this.totals});

  final AnTotals totals;

  static const double _ring = 96;
  static const double _step = 22;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final tones = [kit.accent(AppAccent.grape), kit.accent(AppAccent.sky), kit.accent(AppAccent.sun)];
    final metrics = AnMetric.values;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: c.heroGlass,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < metrics.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
                child: Row(children: [
                  Container(
                    width: AppSpace.xs,
                    height: AppSpace.xs,
                    decoration: BoxDecoration(color: tones[i].color, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: AppSpace.xs),
                  Text(appDigits(anPct(totals.value(metrics[i]))),
                      textDirection: TextDirection.ltr,
                      style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w600)),
                  const SizedBox(width: AppSpace.xs),
                  Flexible(
                    child: Text(anMetricLabel(metrics[i]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
                  ),
                ]),
              ),
          ]),
        ),
        const SizedBox(width: AppSpace.sm),
        SizedBox.square(
          dimension: _ring,
          child: Stack(alignment: Alignment.center, children: [
            for (var i = 0; i < metrics.length; i++)
              AppProgressRing(
                value: (totals.value(metrics[i]) ?? 0) / 100,
                size: _ring - i * _step,
                stroke: AppSpace.xs,
                tone: tones[i],
                showPercent: false,
              ),
          ]),
        ),
      ]),
    );
  }
}

typedef _ClassRow = ({String title, double? value, bool flag, VoidCallback onTap});

/// "Your classes": one bar per course for Progress | Attendance | Exams (the segmented pill).
class _ClassesCard extends StatelessWidget {
  const _ClassesCard({
    required this.metric,
    required this.metrics,
    required this.onMetric,
    required this.rows,
    required this.footer,
  });

  final AnMetric metric;
  final List<AnMetric> metrics;
  final ValueChanged<AnMetric> onMetric;
  final List<_ClassRow> rows;
  final Widget footer;

  static const int _max = 6;

  /// The figure column.
  static const double _figure = 48;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tabs = metrics.length > 1
        ? AppTabs(
            expand: true,
            items: [for (final m in metrics) AppTabItem(anMetricLabel(m))],
            index: metrics.indexOf(metric),
            onChanged: (i) => onMetric(metrics[i]),
          )
        : null;
    final narrow = MediaQuery.sizeOf(context).width < Breakpoints.mobile;
    final shown = rows.take(_max).toList();
    return AppCard(
      title: 't2_an_classes'.tr,
      action: tabs == null || narrow ? null : SizedBox(width: AppWidth.chip * 2, child: tabs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (tabs != null && narrow) ...[tabs, const SizedBox(height: AppSpace.sm)],
        for (final r in shown)
          Semantics(
            button: true,
            label: '${r.title}: ${anPct(r.value)}',
            child: ExcludeSemantics(
              child: InkWell(
                borderRadius: AppRadius.controlAll,
                onTap: r.onTap,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: AppTouch.min),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
                    child: LayoutBuilder(builder: (context, box) {
                      final label = Row(children: [
                        Expanded(child: Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w600))),
                      ]);
                      final figure = SizedBox(
                        width: _figure,
                        child: Text(appDigits(anPct(r.value)),
                            textAlign: TextAlign.end,
                            textDirection: TextDirection.ltr,
                            style: AppType.label(context).copyWith(fontWeight: FontWeight.w600)),
                      );
                      // a wide card: name · bar · figure on one line; a phone: the name above the bar
                      if (box.maxWidth >= 260 * MediaQuery.textScalerOf(context).scale(1)) {
                        return Row(children: [
                          Expanded(flex: 2, child: label),
                          const SizedBox(width: AppSpace.md),
                          Expanded(flex: 3, child: AppProgressBar(value: r.value, height: AppSpace.xs + AppSpace.xxs / 2, color: r.flag ? c.kit.accent(AppAccent.sun).color : null)),
                          const SizedBox(width: AppSpace.sm),
                          figure,
                        ]);
                      }
                      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [Expanded(child: label), figure]),
                        const SizedBox(height: AppSpace.xs),
                        AppProgressBar(value: r.value, height: AppSpace.xs, color: r.flag ? c.kit.accent(AppAccent.sun).color : null),
                      ]);
                    }),
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: AppSpace.xs),
        Align(alignment: AlignmentDirectional.centerStart, child: footer),
      ]),
    );
  }
}

/// "Need your attention": the count, one line of what that means, then the students (3 + show all).
class _AttentionCard extends StatefulWidget {
  const _AttentionCard({required this.rows});

  final List<Widget> rows;

  @override
  State<_AttentionCard> createState() => _AttentionCardState();
}

class _AttentionCardState extends State<_AttentionCard> {
  bool _open = false;

  static const int _visible = 3;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rows = _open ? widget.rows : widget.rows.take(_visible).toList();
    return AppCard(
      title: 't2_an_attention'.tr,
      action: AppCountBadge(count: widget.rows.length, tone: AppTone.warning),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(anTr('an2_attention_sub', 'Under 60 % attendance or 50 % in exams'), style: AppType.meta(context)),
        const SizedBox(height: AppSpace.xs),
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.kit.line),
          rows[i],
        ],
        if (widget.rows.length > _visible)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.sm),
            child: AppButton.secondary(
              size: AppButtonSize.sm,
              expand: true,
              label: _open ? anTr('an2_show_less', 'Show less') : appDigits(anFmt('an2_show_all', {'n': widget.rows.length}, 'Show all ({n})')),
              onPressed: () => setState(() => _open = !_open),
            ),
          ),
      ]),
    );
  }
}

/// One student: the initial, name and course, then the low figures as tags.
class _PersonRow extends StatelessWidget {
  const _PersonRow({required this.name, required this.course, this.attendance, this.exams, this.onTap});

  final String name, course;
  final double? attendance, exams;
  final VoidCallback? onTap;

  /// From this width the figures stand beside the name.
  static const double _sideBySide = 220;

  @override
  Widget build(BuildContext context) {
    final tags = <Widget>[
      if (attendance != null && attendance! < kAnLowAttendance)
        AppStatusBadge(label: appDigits(anFmt('t2_an_tag_att', {'pct': anIsolate(anPct(attendance))})), tone: AppTone.danger),
      if (exams != null && exams! < kAnLowExams)
        AppStatusBadge(label: appDigits(anFmt('t2_an_tag_exams', {'pct': anIsolate(anPct(exams))})), tone: AppTone.warning),
    ];
    return Semantics(
      button: onTap != null,
      label: '$name, $course. ${anMetricLabel(AnMetric.attendance)} ${anPct(attendance)}, '
          '${anMetricLabel(AnMetric.exams)} ${anPct(exams)}',
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.controlAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.primary),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
              child: Row(children: [
                AppAvatar(name: name, size: AppDashSize.ringSm - AppSpace.xxs),
                AppSpace.gapSm,
                Expanded(
                  child: LayoutBuilder(builder: (context, box) {
                    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w700)),
                      Text(course, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                    ]);
                    final wrap = Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, alignment: WrapAlignment.end, children: tags);
                    // a narrow card puts the figures under the name; a wide one beside it
                    if (tags.isEmpty) return text;
                    if (box.maxWidth < _sideBySide) {
                      return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        text,
                        const SizedBox(height: AppSpace.xxs),
                        wrap,
                      ]);
                    }
                    return Row(children: [
                      Expanded(child: text),
                      AppSpace.gapXs,
                      Flexible(child: Align(alignment: AlignmentDirectional.centerEnd, child: wrap)),
                    ]);
                  }),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ── All courses: search, then a card per course ─────────────────────────────

class _AllCoursesCard extends StatefulWidget {
  const _AllCoursesCard({required this.store, required this.courses});

  final _OverviewStore store;
  final List<TeacherCourse> courses;

  @override
  State<_AllCoursesCard> createState() => _AllCoursesCardState();
}

class _AllCoursesCardState extends State<_AllCoursesCard> {
  final _searchCtrl = TextEditingController();
  String _search = '';
  bool _attentionFirst = true, _open = false;

  /// The cards before "Show all".
  static const int _most = 6;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _matches(TeacherCourse c, String q) {
    final s = q.toLowerCase();
    return (c.titleAr?.toLowerCase().contains(s) ?? false) ||
        (c.titleEn?.toLowerCase().contains(s) ?? false) ||
        (c.descriptionEn?.toLowerCase().contains(s) ?? false) ||
        (c.descriptionAr?.toLowerCase().contains(s) ?? false);
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final list = _search.isEmpty ? List.of(widget.courses) : widget.courses.where((x) => _matches(x, _search)).toList();
    if (_attentionFirst) {
      list.sort((a, b) => (store.byCourse[b.id]?.atRisk ?? 0).compareTo(store.byCourse[a.id]?.atRisk ?? 0));
    }
    final shown = _open || _search.isNotEmpty ? list : list.take(_most).toList();
    return AppCard(
      title: anTr('an2_all_courses_title', 'All courses'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ParentComponent(
          featureKey: 'analytics_hub.search',
          child: LayoutBuilder(builder: (context, box) {
            final field = AppSearchField(
              controller: _searchCtrl,
              hint: 'search_course_hint'.tr,
              debounce: Duration.zero,
              onChanged: (v) => setState(() => _search = v),
            );
            final first = AppSwitchTile(
              title: AppConfig.lang == 'ar' ? 'ما يحتاج انتباهًا أولًا' : 'Those needing attention first',
              padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
              value: _attentionFirst,
              onChanged: (v) => setState(() => _attentionFirst = v),
            );
            return box.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= _pairFrom
                ? Row(children: [Expanded(flex: 3, child: field), AppSpace.gapMd, Expanded(flex: 2, child: first)])
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [field, first]);
          }),
        ),
        AppSpace.gapSm,
        if (list.isEmpty)
          AppEmpty(icon: Icons.search_off_rounded, title: 'no_search_results'.tr)
        else
          T2TileGrid(maxColumns: 2, minTile: 260, children: [
            for (final x in shown)
              _CourseAnalyticsCard(course: x, snapshot: store.byCourse[x.id], loading: store.loading && store.byCourse.isEmpty),
          ]),
        if (list.length > shown.length)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.sm),
            child: AppButton.secondary(
              size: AppButtonSize.sm,
              label: appDigits(anFmt('an2_all_courses', {'n': list.length}, 'All courses ({n})')),
              onPressed: () => setState(() => _open = true),
            ),
          ),
      ]),
    );
  }

  static const double _pairFrom = 480;
}

/// "Ask about your classes": the dark card that opens the app's assistant.
class _AskCard extends StatelessWidget {
  const _AskCard();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ar = AppConfig.lang == 'ar';
    return AppCard(
      variant: AppCardVariant.dark,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Container(
            width: AppTouch.min,
            height: AppTouch.min,
            decoration: BoxDecoration(color: c.heroGlass, borderRadius: AppRadius.chipAll),
            child: Icon(Icons.auto_awesome_outlined, color: c.onHero),
          ),
        ),
        AppSpace.gapSm,
        Text(ar ? 'اسأل عن فصولك' : 'Ask about your classes', style: AppType.section(context).copyWith(color: c.onHero)),
        AppSpace.gapXs,
        Text(ar ? 'مثلًا: «مَن الطلاب الذين تراجعوا بعد اختبار الدوال؟»' : 'For example: "Who fell behind after the functions quiz?"',
            style: AppType.label(context).copyWith(color: c.onHeroMuted)),
        AppSpace.gapSm,
        Material(
          color: c.heroGlass,
          shape: RoundedRectangleBorder(borderRadius: AppRadius.controlAll, side: BorderSide(color: c.heroGlassBorder, width: AppBorder.hairline)),
          child: InkWell(
            key: const ValueKey('analytics_hub.ask'),
            borderRadius: AppRadius.controlAll,
            onTap: AppAssistant.openPanel,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
                child: Text(ar ? 'اكتب سؤالك…' : 'Write your question…', style: AppType.body(context).copyWith(color: c.onHeroMuted)),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

// ── Course card ──────────────────────────────────────────────────────────────

/// One course (Tea2Analysis `.ta-course`): its subject's mark, the name and who is in it, the three figures, the four
/// tools two by two; a course with students to follow is edged warm.
class _CourseAnalyticsCard extends StatelessWidget {
  const _CourseAnalyticsCard({required this.course, required this.snapshot, required this.loading});

  final TeacherCourse course;
  final _Snapshot? snapshot;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final title = _courseTitle(course);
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
        _CourseTools(course: course, snapshot: s, open: (w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w))),
      ]),
    );
  }
}

/// The four shortcuts of a course two by two: Data Lab (the primary one, filled green), Attendance, Exams and the hard
/// questions. [stacked] puts every one on its own line (the sheet).
class _CourseTools extends StatelessWidget {
  const _CourseTools({required this.course, required this.snapshot, required this.open, this.stacked = false});

  final TeacherCourse course;
  final _Snapshot? snapshot;
  final ValueChanged<Widget> open;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final title = _courseTitle(course);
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
