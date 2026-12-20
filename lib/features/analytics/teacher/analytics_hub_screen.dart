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
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';
import 'package:flutter_education_app/features/analytics/teacher/course_analytics_panel.dart';


class _OverviewStore extends ChangeNotifier {
  final _api = DataLabApi();
  Map<int, AnCourseSnapshot> byCourse = {};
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
      byCourse = {for (final x in dlList(r['items'])) (x['course_id'] as num).toInt(): AnCourseSnapshot(x)};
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
AnCourseFacts _facts(TeacherCourse c, AnCourseSnapshot? s) {
  final on = s != null && s.enabled;
  return AnCourseFacts(
    id: c.id,
    title: anCourseTitle(c),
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
  final _scopeCtrl = TextEditingController();
  String _scope = '';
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
    _scopeCtrl.dispose();
    super.dispose();
  }

  bool _inScope(TeacherCourse c) {
    final q = _scope.trim().toLowerCase();
    if (q.isEmpty) return true;
    return [c.titleAr, c.titleEn, c.descriptionAr, c.descriptionEn].any((t) => t?.toLowerCase().contains(q) ?? false);
  }

  /// The course-scope search under the hero: it narrows the week's insights, the class bars, the people who need
  /// follow-up and the course cards to the courses that match; the hero's totals stay global.
  Widget _scopeCard(int shown, int total) {
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppSearchField(
          key: const ValueKey('analytics_hub.scope'),
          controller: _scopeCtrl,
          hint: 'r2_an_scope_hint'.tr,
          debounce: Duration.zero,
          onChanged: (v) => setState(() => _scope = v),
        ),
        if (_scope.trim().isNotEmpty) ...[
          AppSpace.gapXs,
          Row(children: [
            Expanded(
              child: Text(
                appDigits(anFmt('r2_an_scope_showing', {'n': shown, 'total': total}, 'Showing {n} of {total} courses')),
                style: AppType.meta(context),
              ),
            ),
            AppButton.ghost(
              label: 'r2_an_scope_all'.tr,
              size: AppButtonSize.sm,
              onPressed: () => setState(() {
                _scope = '';
                _scopeCtrl.clear();
              }),
            ),
          ]),
        ],
      ]),
    );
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
    final title = anCourseTitle(course);
    final s = _store.byCourse[course.id];
    showAppSheet<void>(context, (ctx) {
      void go(Widget w) {
        Navigator.pop(ctx);
        _push(w);
      }

      return AppSheetContent(
        title: title,
        children: [
          CourseTools(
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
    final title = anCourseTitle(course);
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

  List<Widget> _summary(List<TeacherCourse> allCourses, List<AnCourseFacts> allFacts) {
    // the course-scope search narrows everything below the hero
    final all = [for (final x in allCourses) if (_inScope(x)) x];
    final ids = {for (final x in all) x.id};
    final facts = [for (final x in allFacts) if (ids.contains(x.id)) x];
    final scopeCard = ParentComponent(featureKey: 'analytics_hub.scope', child: _scopeCard(all.length, allCourses.length));
    if (all.isEmpty) {
      return [scopeCard, AppCard(child: AppEmpty(icon: Icons.search_off_rounded, title: 'no_search_results'.tr))];
    }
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
        onPressed: () => _store.load([for (final c in allCourses) c.id], force: true),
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
    final titles = {for (final x in all) x.id: anCourseTitle(x)};
    final people = <(int, Map<String, dynamic>)>[
      for (final e in _store.byCourse.entries)
        if (ids.contains(e.key))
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
      scopeCard,
      forYou,
      T2Columns(
        startFlex: 2,
        endFlex: 1,
        start: [?classes],
        end: [?attention],
      ),
      // the courses under both columns, at their full width
      _AllCoursesCard(store: _store, courses: all),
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
  bool _attentionFirst = true, _open = false;

  /// The cards before "Show all".
  static const int _most = 6;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    // the courses arrive already narrowed by the hub's course-scope search
    final list = List.of(widget.courses);
    if (_attentionFirst) {
      list.sort((a, b) => (store.byCourse[b.id]?.atRisk ?? 0).compareTo(store.byCourse[a.id]?.atRisk ?? 0));
    }
    final shown = _open ? list : list.take(_most).toList();
    return AppCard(
      title: anTr('an2_all_courses_title', 'All courses'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppSwitchTile(
          title: AppConfig.lang == 'ar' ? 'ما يحتاج انتباهًا أولًا' : 'Those needing attention first',
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
          value: _attentionFirst,
          onChanged: (v) => setState(() => _attentionFirst = v),
        ),
        AppSpace.gapSm,
        if (list.isEmpty)
          AppEmpty(icon: Icons.search_off_rounded, title: 'no_search_results'.tr)
        else
          T2TileGrid(maxColumns: 3, minTile: 260, children: [
            for (final x in shown)
              CourseAnalyticsCard(course: x, snapshot: store.byCourse[x.id], loading: store.loading && store.byCourse.isEmpty),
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
}


