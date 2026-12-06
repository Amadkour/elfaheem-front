// lib/features/analytics/student/student_course_analytics_screen.dart
// One course, everything about it — the student's (and the parent's) report:
//   Overview   overall score, KPIs, a kind summary, you vs the class, exam trend, attendance timeline
//   Attendance every session, searchable and filterable
//   Exams      every exam with its result
//   My marks   what the teacher published from the Data Lab (with the class average), progress and saved flags
// Open on a given tab with [initialTab] (0 overview · 1 attendance · 2 exams · 3 marks).
//
// Warm Editorial (system.md): the course's name on the canvas as the page title, then ONE hero block (the course's
// own tone) holding the overall score — its ring fills and the figure rolls (the page's one orchestrated entrance) —
// and the three figures that open the tabs; the tabs are the kit's pill track; everything under it is paper.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:provider/provider.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppFlipIn;
import 'package:flutter_education_app/design/chrome_button.dart' show ChromeIconButton;
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/features/attendance/analysis/teacher/attendance_model.dart';
import 'package:flutter_education_app/features/data_lab/data_lab_models.dart';
import 'package:flutter_education_app/features/analytics/student/analytics_editorial.dart';
import 'package:flutter_education_app/features/attendance/analysis/student/student_attendance_model.dart';
import 'package:flutter_education_app/features/analytics/student/student_analytics_api.dart' show StudentAnalyticsApi;
import 'package:flutter_education_app/features/analytics/student/student_analytics_provider.dart';
import 'package:flutter_education_app/features/analytics/student/student_analytics_profile_screen.dart';
import 'package:flutter_education_app/features/analytics/student/student_analytics_widgets.dart';
import 'package:flutter_education_app/features/analytics/analytics_summary.dart' show anExamsWord, anSessionsWord;
import 'package:flutter_education_app/features/analytics/student/flags/student_flags_screen.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_list_screen.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_provider.dart';

String _level(double v) => anLevel(v);

String _fmt(String key, Map<String, Object?> params) => anFmt(key, params);

bool _isPresent(FullAttendance r) => anIsPresent(r);

// ══════════════════════════════════════════════════════════════════════════════
// Entry
// ══════════════════════════════════════════════════════════════════════════════

class StudentCourseAnalyticsScreen extends StatelessWidget {
  final int courseId;
  final String courseTitle;

  /// 0 overview · 1 attendance · 2 exams · 3 my marks
  final int initialTab;

  /// The course's analytics block when the caller already has it (the hub does): it shows at once.
  final DlCourseBlock? initialBlock;

  const StudentCourseAnalyticsScreen({
    super.key,
    required this.courseId,
    required this.courseTitle,
    this.initialTab = 0,
    this.initialBlock,
    this.progress,
    this.api,
  });

  /// Tests pass a fake; null = the real one.
  final StudentAnalyticsApi? api;

  /// The enrolment's live progress (the hub has it): the figure the home and the course list show.
  final double? progress;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => StudentCourseAnalyticsProvider(courseId: courseId, api: api, initialBlock: initialBlock, enrolledProgress: progress)..loadAll(),
    child: _CourseAnalyticsView(courseId: courseId, courseTitle: courseTitle, initialTab: initialTab),
  );
}

class _CourseAnalyticsView extends StatefulWidget {
  final int courseId;
  final String courseTitle;
  final int initialTab;
  const _CourseAnalyticsView({required this.courseId, required this.courseTitle, required this.initialTab});

  @override
  State<_CourseAnalyticsView> createState() => _CourseAnalyticsViewState();
}

class _CourseAnalyticsViewState extends State<_CourseAnalyticsView>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 4, vsync: this, initialIndex: widget.initialTab.clamp(0, 3));
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<StudentCourseAnalyticsProvider>();

    return Directionality(
      textDirection: pageDirection, // follows the app language (it was forced to RTL)
      child: AppAreaScope(area: AppArea.me, child: BasePage(
        width: AppWidth.wide,
        appBar: AppHeader(
          title: widget.courseTitle,
          actions: [ChromeIconButton(icon: Icons.refresh_rounded, label: 'refresh'.tr, onTap: prov.loadAll)],
        ),
        child: NestedScrollView(
          headerSliverBuilder: (ctx, _) => [
            SliverToBoxAdapter(
              child: _Hero(
                courseId: widget.courseId,
                title: widget.courseTitle,
                prov: prov,
                onOpenTab: (i) => _tab.animateTo(i),
              ),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _TabsDelegate(controller: _tab, background: ctx.colors.pinnedBackground),
            ),
          ],
          body: TabBarView(
            controller: _tab,
            children: [
              _OverviewTab(prov: prov, onOpenTab: (i) => _tab.animateTo(i)),
              _AttendanceTab(prov: prov),
              _ExamsTab(prov: prov),
              _MarksTab(prov: prov, courseId: widget.courseId, courseTitle: widget.courseTitle),
            ],
          ),
        ),
      )),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Hero: the course's name on the canvas, the score on the course's block
// ══════════════════════════════════════════════════════════════════════════════

class _Hero extends StatelessWidget {
  final int courseId;
  final String title;
  final StudentCourseAnalyticsProvider prov;
  final ValueChanged<int> onOpenTab;
  const _Hero({required this.courseId, required this.title, required this.prov, required this.onOpenTab});


  @override
  Widget build(BuildContext context) {
    final overall = prov.overall ?? 0;
    final loading = prov.loadingAtt && prov.loadingExams;
    return AppHero(
      overlap: false,
      kicker: 'sa_report_title'.tr,
      title: title,
      subtitle: loading ? null : _level(overall),
      stats: [
        AppHeroStat(chip: true, icon: Icons.event_available_outlined, value: appDigits('${prov.attendanceRate.toStringAsFixed(0)}%'), label: 'attendance_rate'.tr, onTap: () => onOpenTab(1)),
        AppHeroStat(chip: true, icon: Icons.verified_outlined, value: appDigits('${prov.passedCount}/${prov.attemptedCount}'), label: 'sa_passed_exams'.tr, onTap: () => onOpenTab(2)),
        AppHeroStat(chip: true, icon: Icons.bar_chart_rounded, value: appDigits('${prov.avgScore.toStringAsFixed(0)}%'), label: 'sa_avg_score'.tr, onTap: () => onOpenTab(2)),
      ],
    );
  }
}

/// One figure of a course's overview (plain values): a tinted tile with the figure's ring drawn in (M2) and its
/// name under it.
class ScRingTile extends StatelessWidget {
  const ScRingTile({super.key, required this.label, required this.value, required this.tone, this.onTap});
  final String label;
  final double? value;
  final KitTone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: tone.tint,
      borderRadius: BorderRadius.circular(AppRadius.cardWide),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.md, horizontal: AppSpace.xs),
          child: Column(children: [
            AppProgressRing(value: ((value ?? 0) / 100).clamp(0.0, 1.0), size: AppDashSize.ring, stroke: AppSpace.xs, tone: tone,
                label: value == null ? '–' : appDigits('${value!.round()}%')),
            const SizedBox(height: AppSpace.xs),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: tone.ink, fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Pinned tab bar: the kit's pill track on the canvas
// ══════════════════════════════════════════════════════════════════════════════

class _TabsDelegate extends SliverPersistentHeaderDelegate {
  final TabController controller;
  final Color background;
  _TabsDelegate({required this.controller, required this.background});

  static const double _extent = AppTouch.min + AppSpace.sm + AppSpace.xs;

  @override
  double get minExtent => _extent;
  @override
  double get maxExtent => _extent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    return Container(
    color: background,
    alignment: AlignmentDirectional.centerStart,
    padding: EdgeInsetsDirectional.fromSTEB(
      AppSpace.gutter(MediaQuery.sizeOf(context).width),
      AppSpace.sm,
      AppSpace.gutter(MediaQuery.sizeOf(context).width),
      AppSpace.xs,
    ),
    child: ListenableBuilder(
      // the TabController drives the page; the track follows it (a swipe moves the pill too)
      listenable: controller,
      // Stu2Analysis: the four names only, no icons
      builder: (context, _) => AppTabs(
        expand: true,
        index: controller.index,
        onChanged: controller.animateTo,
        items: [
          AppTabItem('sc_an_tab_overview'.tr),
          AppTabItem('sc_an_tab_attendance'.tr),
          AppTabItem('sc_an_tab_exams'.tr),
          AppTabItem('sc_an_tab_marks'.tr),
        ],
      ),
    ),
    );
  }

  @override
  bool shouldRebuild(covariant _TabsDelegate old) => old.controller != controller || old.background != background;
}

// ══════════════════════════════════════════════════════════════════════════════
// Tab 1 — Overview (parent-friendly summary)
// ══════════════════════════════════════════════════════════════════════════════

/// The list padding of every tab: the page gutter on the sides, room to breathe at the end.
EdgeInsets _tabPadding(BuildContext context) {
  final g = AppSpace.gutter(MediaQuery.sizeOf(context).width);
  return EdgeInsets.fromLTRB(g, AppSpace.xs, g, AppSpace.xl);
}

class _OverviewTab extends StatelessWidget {
  final StudentCourseAnalyticsProvider prov;
  final ValueChanged<int> onOpenTab;
  const _OverviewTab({required this.prov, required this.onOpenTab});

  List<_Insight> _insights(BuildContext context) {
    final list = <_Insight>[];
    final success = context.colors.success;

    if (prov.totalSessions > 0) {
      final absent = prov.totalSessions - prov.presentCount;
      final rate = prov.attendanceRate.toDouble();
      if (rate >= 85) {
        list.add(_Insight(Icons.verified_rounded, success,
            _fmt('sa_ins_att_excellent', {'present': prov.presentCount, 'sessions': anSessionsWord(prov.totalSessions)})));
      } else if (rate >= 60) {
        list.add(_Insight(Icons.info_rounded, context.colors.warning,
            _fmt('sa_ins_att_fair', {'sessions': anSessionsWord(absent)})));
      } else {
        list.add(_Insight(Icons.warning_amber_rounded, context.colors.danger,
            _fmt('sa_ins_att_low', {'sessions': anSessionsWord(absent)})));
      }
    }

    if (prov.attemptedCount > 0) {
      final failed = prov.attemptedCount - prov.passedCount;
      list.add(_Insight(
        failed == 0 ? Icons.emoji_events_rounded : Icons.school_rounded,
        failed == 0 ? success : context.colors.warning,
        failed == 0
            ? _fmt('sa_ins_exam_all_passed', {'n': prov.passedCount})
            : _fmt('sa_ins_exam_some', {'passed': prov.passedCount, 'exams': anExamsWord(prov.attemptedCount), 'failed': failed}),
      ));

      final done = prov.exams
          .where((e) => e.attempted && e.percentage != null)
          .toList();
      if (done.isNotEmpty) {
        done.sort((a, b) => b.percentage!.compareTo(a.percentage!));
        list.add(_Insight(Icons.star_rounded, context.colors.accent2,
            _fmt('sa_ins_best', {'name': done.first.examName, 'pct': done.first.percentage!.toStringAsFixed(0)})));
      }
    }

    final tr = prov.trend;
    if (tr != null && tr.abs() >= 5) {
      list.add(_Insight(
        tr > 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
        tr > 0 ? success : context.colors.warning,
        tr > 0
            ? anFmt('sa_ins_trend_up', {'n': tr.round()}, 'Your last exam is {n} points above your earlier average — keep it up!')
            : anFmt('sa_ins_trend_down', {'n': (-tr).round()}, 'Your last exam is {n} points below your earlier average — a quick review can help.'),
      ));
    }

    final b = prov.block;
    if (prov.progress != null) {
      final p = prov.progress!;
      list.add(_Insight(
        Icons.route_rounded,
        p >= 75 ? success : (p >= 40 ? context.colors.primary : context.colors.warning),
        p >= 100
            ? anTr('sa_ins_progress_done', 'You completed every lesson of the course 🎉')
            : anFmt('sa_ins_progress', {'n': p.round()}, 'You have completed {n}% of the course content.'),
      ));
    }
    if (b != null && b.reviewFlags > 0) {
      list.add(_Insight(Icons.bookmark_rounded, context.colors.warning,
          anFmt('sa_ins_review', {'n': b.reviewFlags}, '{n} saved questions are waiting in your review bank.')));
    }

    final pending = prov.exams.where((e) => !e.attempted).length;
    if (pending > 0) {
      list.add(_Insight(Icons.pending_actions_rounded, context.colors.primary,
          _fmt('sa_ins_pending', {'n': pending})));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    if (prov.loadingAtt && prov.loadingExams) {
      return const AppListSkeleton();
    }
    final insights = _insights(context);

    return AppRefresh(
      onRefresh: prov.loadAll,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: _tabPadding(context),
        children: [
          Builder(builder: (context) {
            final k = context.colors.kit;
            final att = prov.totalSessions == 0 ? prov.block?.attendance : prov.attendanceRate.toDouble();
            final ex = prov.attemptedCount == 0 ? prov.block?.examAvg : prov.avgScore;
            final tiles = [
              if (prov.progress != null) ScRingTile(label: 'sc_an_your_progress'.tr, value: prov.progress, tone: k.subject('math').tone),
              ScRingTile(label: 'sc_an_your_attendance'.tr, value: att, tone: k.ok, onTap: () => onOpenTab(1)),
              ScRingTile(label: 'sc_an_your_exams'.tr, value: ex, tone: k.accent(AppAccent.grape), onTap: () => onOpenTab(2)),
            ];
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var i = 0; i < tiles.length; i++) ...[if (i > 0) const SizedBox(width: AppSpace.sm), Expanded(child: AppFlipIn(index: i, group: 'sc.an.rings', child: tiles[i]))],
            ]);
          }),
          AppSpace.gapMd,
          if (insights.isNotEmpty)
            ParentComponent(
              featureKey: 'student_analytics.insights',
              child: _Section(
                title: 'sc_an_what_now'.tr,
                child: Column(children: [
                  for (var i = 0; i < insights.length; i++) ...[
                    if (i > 0) AppSpace.gapSm,
                    insights[i],
                  ],
                ]),
              ),
            ),

          // You vs the class (only what the teacher shares a class average for)
          if (prov.block != null)
            Builder(builder: (context) {
              // N5: "you" is the figure shown everywhere else, the class on the same scale (a cohort of one is level)
              final att = prov.totalSessions == 0 ? prov.block!.attendance : prov.attendanceRate;
              final ex = prov.attemptedCount == 0 ? prov.block!.examAvg : prov.avgScore;
              final rows = <(String, double?, double?)>[
                (anTr('an_course_progress', 'Course progress'), prov.progress, prov.classFor('progress', prov.progress)),
                ('attendance_rate'.tr, att, prov.classFor('attendance', att)),
                ('sa_avg_score'.tr, ex, prov.classFor('exam_avg', ex)),
              ];
              if (!rows.any((r) => r.$2 != null && r.$3 != null)) return const SizedBox.shrink();
              return _Section(
                title: anTr('an_vs_class', 'You and your class'),
                child: AnVsClassCard(rows: rows, bare: true),
              );
            }),

        ],
      ),
    );
  }
}

class _Insight extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  const _Insight(this.icon, this.color, this.text);

  @override
  Widget build(BuildContext context) {
    final tint = appTintOn(context, color);
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: context.colors.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: context.colors.kit.line, width: AppBorder.hairline),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Container(
        width: AppTouch.min - AppSpace.sm,
        height: AppTouch.min - AppSpace.sm,
        decoration: BoxDecoration(color: tint, borderRadius: AppRadius.chipAll),
        child: Icon(icon, color: appInkOn(context, color, tint), size: AppIconSize.sm),
      ),
      AppSpace.gapSm,
      Expanded(
        child: Padding(
          padding: const EdgeInsets.only(top: AppSpace.xxs),
          child: Text(text, style: AppType.body(context).copyWith(color: context.colors.textDark)),
        ),
      ),
    ]),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Tab 2 — Attendance
// ══════════════════════════════════════════════════════════════════════════════

class _AttendanceTab extends StatefulWidget {
  final StudentCourseAnalyticsProvider prov;
  const _AttendanceTab({required this.prov});

  @override
  State<_AttendanceTab> createState() => _AttendanceTabState();
}

class _AttendanceTabState extends State<_AttendanceTab> {
  @override
  Widget build(BuildContext context) {
    final prov = widget.prov;
    if (prov.loadingAtt) return const AppListSkeleton();
    if (prov.attError != null) {
      return AppErrorState(message: prov.attError!, onRetry: prov.loadAttendance);
    }
    if (prov.attendance.isEmpty) {
      return AppEmpty(icon: Icons.event_note_rounded, title: 'sa_no_sessions_yet'.tr, tone: AppBlockTone.sky);
    }

    return AppRefresh(
      onRefresh: prov.loadAttendance,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: _tabPadding(context),
        children: [
          // Stu2Analysis `.an-att`: the counts as tags, then one tile per session (name, mark, word)
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            AppStatusBadge(label: '${'attending'.tr} ${appDigits('${prov.presentCount}')}', tone: AppTone.success),
            if (prov.totalSessions - prov.presentCount > 0)
              AppStatusBadge(label: '${'did_not_attend'.tr} ${appDigits('${prov.totalSessions - prov.presentCount}')}', tone: AppTone.danger),
          ]),
          AppSpace.gapMd,
          LayoutBuilder(builder: (context, box) {
            final cols = box.maxWidth >= AppWidth.phoneMax ? 8 : 4;
            final w = (box.maxWidth - AppSpace.xs * (cols - 1)) / cols;
            return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              for (final r in prov.attendance) SizedBox(width: w, child: _SessionTile(record: r)),
            ]);
          }),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Tab 3 — Exams
// ══════════════════════════════════════════════════════════════════════════════

class _ExamsTab extends StatefulWidget {
  final StudentCourseAnalyticsProvider prov;
  const _ExamsTab({required this.prov});

  @override
  State<_ExamsTab> createState() => _ExamsTabState();
}

class _ExamsTabState extends State<_ExamsTab> {
  @override
  Widget build(BuildContext context) {
    final prov = widget.prov;
    final c = context.colors;
    if (prov.loadingExams) return const AppListSkeleton();
    if (prov.examsError != null) {
      return AppErrorState(message: prov.examsError!, onRetry: prov.loadExams);
    }
    if (prov.exams.isEmpty) {
      return AppEmpty(icon: Icons.quiz_outlined, title: 'no_exams_yet'.tr);
    }

    return AppRefresh(
      onRefresh: prov.loadExams,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: _tabPadding(context),
        children: [
          // Taking / retrying an exam happens in the exam list — one tap away.
          ParentComponent(
            featureKey: 'analytics.exams_chip',
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.md),
              child: AppCard(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChangeNotifierProvider(
                      create: (_) => StudentExamProvider()..loadMyExams(),
                      child: const StudentExamListScreen(),
                    ),
                  ),
                ),
                child: Row(children: [
                  Icon(Icons.play_circle_rounded, color: c.primary, size: AppIconSize.lg),
                  AppSpace.gapSm,
                  Expanded(
                    child: Text(
                      prov.pendingCount > 0
                          ? anFmt('an_exams_waiting', {'n': prov.pendingCount}, '{n} exams are waiting for you — open my exams')
                          : anTr('an_open_exams', 'Open my exams'),
                      style: AppType.bodyStrong(context),
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: c.textLight),
                ]),
              ),
            ),
          ),
          // Stu2Analysis `.an-ex`: one card of rows, the exam, its bar, the verdict and the figure
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, e) in prov.exams.indexed) ...[
                if (i > 0) Divider(height: AppSpace.md, thickness: AppBorder.hairline, color: c.kit.line),
                _ExamBarRow(exam: e),
              ],
            ]),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Tab 4 — My marks (Data Lab: what the teacher published, progress, saved flags)
// ══════════════════════════════════════════════════════════════════════════════

class _MarksTab extends StatelessWidget {
  final StudentCourseAnalyticsProvider prov;
  final int courseId;
  final String courseTitle;
  const _MarksTab({required this.prov, required this.courseId, required this.courseTitle});

  void _flags(BuildContext context, int tab) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => StudentFlagsScreen(courseId: courseId, courseTitle: courseTitle, initialTab: tab)),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final b = prov.block;
    if (b == null && prov.loadingBlock) return const AppListSkeleton();
    if (b == null) {
      return AppRefresh(
        onRefresh: prov.loadBlock,
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
          AppEmpty(
            icon: Icons.workspace_premium_outlined,
            title: anTr('sa_marks_unavailable', 'No marks shared yet'),
            message: anTr('sa_marks_unavailable_sub', 'When your teacher shares results for this course, they will appear here with the class average.'),
          ),
        ]),
      );
    }
    final marks = b.extraColumns;
    return AppRefresh(
      onRefresh: prov.loadBlock,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: _tabPadding(context),
        children: [
          // progress + attendance at a glance
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.lg, horizontal: AppSpace.xs),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              Flexible(child: AnRing(value: prov.progress, label: anTr('an_course_progress', 'Course progress'))),
              Flexible(child: AnRing(value: b.attendance, label: 'attendance_rate'.tr)),
              Flexible(child: AnRing(value: b.examAvg, label: 'sa_avg_score'.tr)),
            ]),
          ),
          if (b.held > 0)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.sm),
              child: AnalyticsFact(
                icon: Icons.event_available_rounded,
                text: anFmt('an2_you_attended_of', {'a': b.attended, 'sessions': anSessionsWord(b.held)}, 'You attended {a} of {sessions} so far'), // L2
              ),
            ),
          AppSection(
            title: 'dl_profile_marks'.tr,
            subtitle: 'dl_profile_marks_sub'.tr,
            child: marks.isEmpty
                ? AppCard(
                    child: Row(children: [
                      Icon(Icons.hourglass_empty_rounded, color: c.textLight, size: AppIconSize.md),
                      AppSpace.gapSm,
                      Expanded(
                        child: Text(anTr('sa_marks_none', 'Your teacher has not published any marks for this course yet.'),
                            style: AppType.body(context)),
                      ),
                    ]),
                  )
                : AppCard(
                    child: Column(children: [
                      for (var i = 0; i < marks.length; i++) ...[
                        if (i > 0) Divider(color: c.divider, height: AppSpace.lg, thickness: AppBorder.hairline),
                        AnMarkRow(col: marks[i]),
                      ],
                    ]),
                  ),
          ),
          AppSection(
            title: 'dl_flags_title'.tr,
            subtitle: 'dl_flags_sub'.tr,
            child: Row(children: [
              Expanded(
                child: ParentComponent(
                  featureKey: 'analytics.review_chip',
                  child: AnFlagTile(
                    icon: Icons.bookmark_rounded,
                    color: c.warning,
                    value: b.reviewFlags,
                    label: 'dl_review_flags'.tr,
                    onTap: () => _flags(context, 0),
                  ),
                ),
              ),
              AppSpace.gapSm,
              Expanded(
                child: ParentComponent(
                  featureKey: 'analytics.read_flags_chip',
                  child: AnFlagTile(
                    icon: Icons.menu_book_rounded,
                    color: c.danger,
                    value: b.readFlags,
                    label: 'dl_read_flags'.tr,
                    onTap: () => _flags(context, 1),
                  ),
                ),
              ),
            ]),
          ),
          AppSpace.gapLg,
          ParentComponent(
            featureKey: 'data_lab.my_profile',
            child: AppButton.secondary(
              label: anTr('an_full_profile', 'My full analytics profile'),
              icon: Icons.insights_rounded,
              expand: true,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => StudentAnalyticsProfileScreen.forStudent(courseId: courseId)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Shared widgets
// ══════════════════════════════════════════════════════════════════════════════

/// A section of the overview: the editorial heading on the canvas (its own 32 / 12 rhythm), the content on paper.
class _Section extends StatelessWidget {
  final String title;
  final Widget child;
  const _Section({required this.title, required this.child});

  @override
  Widget build(BuildContext context) => AppSection(
    title: title,
    child: AppCard(child: child),
  );
}

/// One session of the attendance grid (Stu2Analysis `.an-att`): its name, the mark and the word, tinted by the status.
class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.record});
  final FullAttendance record;

  @override
  Widget build(BuildContext context) {
    final k = context.colors.kit;
    final ok = _isPresent(record);
    final tone = ok ? k.ok : k.error;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm, horizontal: AppSpace.xxs),
      decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(record.sessions.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: tone.ink)),
        const SizedBox(height: AppSpace.xxs),
        Icon(ok ? Icons.check_rounded : Icons.close_rounded, size: AppIconSize.sm, color: tone.ink),
        const SizedBox(height: AppSpace.xxs),
        Text(ok ? 'attending'.tr : 'did_not_attend'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: tone.ink)),
      ]),
    );
  }
}

/// One exam of the exams card (Stu2Analysis `.an-ex`): name, bar, the verdict and the percentage.
class _ExamBarRow extends StatelessWidget {
  const _ExamBarRow({required this.exam});
  final StudentExamSummary exam;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final done = exam.attempted && exam.percentage != null;
    final tone = exam.passed == false ? k.error : k.ok;
    final text = !done
        ? 'not_attempted'.tr
        : '${exam.passed == false ? 'failed'.tr : 'sa_passed_label'.tr} ${appDigits('${exam.percentage!.round()}%')}';
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppTouch.primary),
      child: Row(children: [
        Expanded(flex: 3, child: Text(exam.examName, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark))),
        AppSpace.gapSm,
        Expanded(flex: 4, child: AnBar(value: done ? exam.percentage : null, height: AppSpace.xs)),
        AppSpace.gapSm,
        Flexible(flex: 2, child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end, style: AppType.label(context).copyWith(color: done ? tone.ink : c.textMedium, fontWeight: FontWeight.w700))),
      ]),
    );
  }
}
