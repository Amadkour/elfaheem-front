// lib/features/analytics/student/student_analytics_profile_screen.dart
// The analytics profile — ONE screen used by both sides, now part of the student analytics module:
//   • the student opens his own   (StudentAnalyticsProfileScreen.forStudent)  — from the hub / a course report
//   • the teacher opens a student (StudentAnalyticsProfileScreen.forTeacher)  — from the Data Lab sheet
// All courses or one: progress, attendance, exams, the marks the teacher published (each with the class average),
// "you vs the class", and the saved review / read flags.
// For the student every course leads to its full report (attendance list, exams, trend) and the flags open the banks.
//
// The old path lib/features/courses/student/details/student_analytics_profile_screen.dart re-exports this file,
// so existing imports keep working.
library;

import 'package:flutter_education_app/design/app_refresh.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'package:flutter_education_app/features/data_lab/data_lab_api.dart';
import 'package:flutter_education_app/features/data_lab/data_lab_models.dart';
import 'package:flutter_education_app/features/data_lab/data_lab_widgets.dart' show DlAvatar;
import 'package:flutter_education_app/features/analytics/student/flags/student_flags_screen.dart';
import 'package:flutter_education_app/features/analytics/student/student_analytics_provider.dart';
import 'package:flutter_education_app/features/analytics/student/student_analytics_widgets.dart';
import 'package:flutter_education_app/core/home/me_home.dart';
import 'package:flutter_education_app/features/analytics/analytics_summary.dart' show anSessionsWord;
import 'package:flutter_education_app/features/analytics/student/student_analytics_api.dart';
import 'package:flutter_education_app/features/analytics/student/student_course_analytics_screen.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/core/app_digits.dart';

class StudentAnalyticsProfileScreen extends StatefulWidget {
  const StudentAnalyticsProfileScreen._({this.studentId, this.studentName, this.courseId, required this.teacherMode, this.api, this.studentApi});

  /// The signed-in student's own profile. [courseId] opens it on one course.
  factory StudentAnalyticsProfileScreen.forStudent({int? courseId, DataLabApi? api, StudentAnalyticsApi? studentApi}) =>
      StudentAnalyticsProfileScreen._(courseId: courseId, teacherMode: false, api: api, studentApi: studentApi);

  /// A teacher looking at a student of his course.
  factory StudentAnalyticsProfileScreen.forTeacher({required int studentId, required String studentName, int? courseId}) =>
      StudentAnalyticsProfileScreen._(studentId: studentId, studentName: studentName, courseId: courseId, teacherMode: true);

  final int? studentId, courseId;
  final String? studentName;
  final bool teacherMode;

  /// Tests pass a fake; null = the real one.
  final DataLabApi? api;
  final StudentAnalyticsApi? studentApi;

  @override
  State<StudentAnalyticsProfileScreen> createState() => _State();
}

class _State extends State<StudentAnalyticsProfileScreen> {
  late final DataLabApi _api = widget.api ?? DataLabApi();
  DlProfile? _profile;
  bool _loading = true;
  String? _error;
  int? _scope; // course id, null = every course
  bool _allMine = false; // teacher: "all my courses" instead of this one

  /// The student's own view: course id → the enrolment's live progress, which wins over the profile's stored copy
  /// (N5: the profile said 100 % where every other screen said 89 %). Empty for a teacher.
  Map<int, double> _live = const {};

  @override
  void initState() {
    super.initState();
    _scope = widget.courseId;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final live = widget.teacherMode ? Future.value(const <int, double>{}) : _liveProgress();
      final p = widget.teacherMode
          ? await _api.studentProfile(widget.studentId!, courseId: _allMine ? null : widget.courseId, lang: AppConfig.lang)
          : await _api.myProfile(lang: AppConfig.lang);
      final l = await live;
      if (!mounted) return;
      setState(() {
        _profile = p;
        _live = l;
        if (_scope != null && !p.courses.any((b) => b.courseId == _scope)) _scope = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = apiErrorText(ApiException.from(e)));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// The enrolments' live progress (the hub's call); the cached `/me/home` figures when it fails, never an error.
  Future<Map<int, double>> _liveProgress() async {
    try {
      return anLiveProgress(await (widget.studentApi ?? StudentAnalyticsApi()).fetchMyEnrollments());
    } catch (_) {
      return {for (final c in MeHomeService.instance.home?.coursesProgress ?? const <MeCourseProgress>[]) c.courseId: c.progress};
    }
  }

  void _setScope(int? id) => setState(() => _scope = id);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget body;
    if (_loading && _profile == null) {
      body = const AppListSkeleton();
    } else if (_error != null && _profile == null) {
      body = AnErrorRetry(message: _error!, onRetry: _load);
    } else if (_profile == null || _profile!.courses.isEmpty) {
      body = AnEmpty(icon: Icons.insights_rounded, title: 'dl_profile_empty'.tr);
    } else {
      final p = _profile!;
      final blocks = _scope == null ? p.courses : p.courses.where((b) => b.courseId == _scope).toList();
      final single = blocks.length == 1;
      final prog = single
          ? anBlockProgress(blocks.first, _live)
          : anProfileProgress(blocks, _live, overall: _scope == null ? p.progress : null);
      final att = single ? blocks.first.attendance : p.attendance;
      final ex = single ? blocks.first.examAvg : p.examAvg;
      final scopes = <Widget>[
        if (widget.teacherMode && widget.courseId != null) ...[
          AppChip(label: 'dl_scope_this_course'.tr, onHero: true, selected: !_allMine, onTap: () {
            if (_allMine) {
              _allMine = false;
              _scope = widget.courseId;
              _load();
            }
          }),
          AppChip(label: 'dl_scope_all_mine'.tr, onHero: true, selected: _allMine, onTap: () {
            if (!_allMine) {
              _allMine = true;
              _scope = null;
              _load();
            }
          }),
        ],
        // Stu2Analysis: a two-option segmented control, this course | all my courses
        if (p.courses.length > 1)
          AppTabs(
            hug: true,
            index: _scope == null ? 1 : 0,
            onChanged: (i) => _setScope(i == 1 ? null : (_scope ?? p.courses.first.courseId)),
            items: [
              AppTabItem((p.courses.where((b) => b.courseId == (_scope ?? p.courses.first.courseId)).firstOrNull ?? p.courses.first).title),
              AppTabItem('dl_scope_all'.tr),
            ],
          ),
      ];
      body = AppRefresh(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: AppSpace.xl),
          children: [
            AppHeroOverlap(
              hero: _hero(p, prog, att, ex, scopes, blocks.fold<int>(0, (n, b) => n + b.reviewFlags)),
              body: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (single)
              _CourseDetail(block: blocks.first, progress: prog, teacherMode: widget.teacherMode)
            else
              for (final b in blocks)
                _CourseCompact(block: b, progress: anBlockProgress(b, _live), onTap: () => _setScope(b.courseId)),
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.sm),
              child: Text(widget.teacherMode ? 'dl_profile_teacher_note'.tr : 'dl_profile_student_note'.tr,
                  textAlign: TextAlign.center, style: AppType.meta(context).copyWith(color: c.textLight)),
            ),
                ]),
              ),
            ),
          ],
        ),
      );
    }
    final page = BasePage(
      key: const ValueKey('dl_profile'),
      width: AppWidth.content,
      appBar: AppHeader(title: widget.teacherMode ? 'dl_profile_title'.tr : 'sc_an_profile_title'.tr),
      child: body,
    );
    // the student's own file is the "me" area; a teacher looking at a student keeps the teacher's accent
    return widget.teacherMode ? AppAreaScope.role(role: AppRoleAccent.teacher, child: page) : AppAreaScope(area: AppArea.me, child: page);
  }

  Widget _hero(DlProfile p, double? prog, double? att, double? ex, List<Widget> scopes, int reviewCount) {
    final name = p.name.isEmpty ? (widget.studentName ?? '') : p.name;
    final overall = anOverall(progress: prog, attendance: att, exams: ex);
    return AppHero(
      wipe: false,
      statsOnPhone: true,
      stats: [
        if (prog != null) AppHeroStat(chip: true, icon: Icons.trending_up_rounded, value: appDigits('${prog.round()}%'), label: 'dl_progress'.tr),
        if (att != null) AppHeroStat(chip: true, icon: Icons.event_available_outlined, value: appDigits('${att.round()}%'), label: 'dl_attendance'.tr),
        if (ex != null) AppHeroStat(chip: true, icon: Icons.quiz_outlined, value: appDigits('${ex.round()}%'), label: 'dl_exams'.tr),
        if (reviewCount > 0) AppHeroStat(chip: true, icon: Icons.bookmark_border_rounded, value: appDigits('$reviewCount'), label: 'sc_an_for_review'.tr),
      ],
      leading: DlAvatar(name: name, url: p.imageUrl, size: AppDashSize.avatarSm),
      title: name,
      subtitle: overall == null ? anInsightSentence(prog, att, ex, mine: !widget.teacherMode) : '${anLevel(overall)}${(AppConfig.lang == 'ar' ? '، ' : ', ')}${anPct(overall)}',
      bottom: scopes.isEmpty
          ? null
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (var i = 0; i < scopes.length; i++) ...[if (i > 0) const SizedBox(width: AppSpace.xs), scopes[i]],
              ]),
            ),
    );
  }
}

class _CourseCompact extends StatelessWidget {
  const _CourseCompact({required this.block, required this.progress, required this.onTap});

  final DlCourseBlock block;

  /// The live progress (see [anBlockProgress]).
  final double? progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final attention = anNeedsAttention(attendance: block.attendance, exams: block.examAvg);
    Widget line(String label, double? v) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(children: [
        SizedBox(width: 84, child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: anText(11.5, c: c.textMedium))),
        Expanded(child: AnBar(value: v, height: 6)),
        SizedBox(
          width: 44,
          child: Text(anPct(v), textAlign: TextAlign.end, style: anText(12, w: FontWeight.w800, c: anScoreColor(context, v))),
        ),
      ]),
    );
    return AnCard(
      margin: const EdgeInsets.only(bottom: 10),
      borderColor: attention ? c.warning.withValues(alpha: 0.45) : null,
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(block.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: anText(14.5, w: FontWeight.w800, c: c.textDark))),
          if (attention) ...[AnTag(anTr('an_needs_attention', 'Needs attention'), c.warning), const SizedBox(width: 4)],
          Icon(Icons.chevron_right_rounded, color: c.textLight),
        ]),
        line('dl_progress'.tr, progress),
        line('dl_attendance'.tr, block.attendance),
        line('dl_exams'.tr, block.examAvg),
      ]),
    );
  }
}

class _CourseDetail extends StatelessWidget {
  const _CourseDetail({required this.block, required this.progress, required this.teacherMode});

  final DlCourseBlock block;

  /// The live progress (see [anBlockProgress]); the class average is laid on its scale ([anClassOnScale]).
  final double? progress;
  final bool teacherMode;

  double? _avg(String key) {
    for (final col in block.columns) {
      if (col.key == key) return col.classAvg;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final extra = block.extraColumns;
    final vsRows = <(String, double?, double?)>[
      ('dl_progress'.tr, progress, anClassOnScale(shown: progress, mine: block.progress, cls: _avg('progress'))),
      ('dl_attendance'.tr, block.attendance, _avg('attendance')),
      ('dl_exams'.tr, block.examAvg, _avg('exam_avg')),
    ];
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.desktop;
    final reached = AppCard(
      title: 'dl_exams'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (block.exams.isEmpty) Text('dl_not_attempted'.tr, style: AppType.meta(context).copyWith(color: c.textMedium)),
        for (final (i, e) in block.exams.indexed) ...[
          if (i > 0) Divider(height: AppSpace.md, thickness: AppBorder.hairline, color: c.kit.line),
          _ProfileBarRow(label: e.name, value: e.best, text: e.best == null ? 'dl_not_attempted'.tr : appDigits('${e.best!.round()}%')),
        ],
      ]),
    );
    final marks = extra.isEmpty
        ? null
        : AppCard(
            title: 'dl_profile_marks'.tr,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, m) in extra.indexed) ...[
                if (i > 0) Divider(height: AppSpace.md, thickness: AppBorder.hairline, color: c.kit.line),
                _ProfileBarRow(
                  label: m.label,
                  value: m.value is num && m.maxValue > 0 ? (m.value as num).toDouble() / m.maxValue * 100 : null,
                  text: m.value is num ? _markText((m.value as num).toDouble(), m.maxValue) : '–',
                ),
              ],
            ]),
          );
    final review = block.reviewFlags <= 0 || teacherMode
        ? null
        : AppCard(
            child: Row(children: [
              AppIconBox(icon: Icons.bookmark_border_rounded, tone: c.kit.warn),
              AppSpace.gapSm,
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text('${appDigits('${block.reviewFlags}')} ${'dl_review_flags'.tr}', style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
                  Text('dl_flags_sub'.tr, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
                ]),
              ),
              AppSpace.gapSm,
              AppButton.hot(label: 'sc_an_start_review'.tr, size: AppButtonSize.sm, onPressed: () => _openFlags(context, 0)),
            ]),
          );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (wide && marks != null)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: reached), AppSpace.gapMd, Expanded(child: marks)])
      else ...[reached, if (marks != null) ...[AppSpace.gapMd, marks]],
      AppSpace.gapMd,
      ?review,
      if (review != null) AppSpace.gapMd,
      // the student goes on to the full report of the course
      if (!teacherMode)
        AnCard(
          margin: const EdgeInsets.only(bottom: 12),
          borderColor: c.primary.withValues(alpha: 0.3),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => StudentCourseAnalyticsScreen(
                courseId: block.courseId,
                courseTitle: block.title,
                initialBlock: block,
                progress: progress,
              ),
            ),
          ),
          child: Row(children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: c.primaryFill.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(13)),
              child: Icon(Icons.assessment_rounded, color: c.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(anTr('an_open_report', 'Open the full course report'), style: anText(13.5, w: FontWeight.w800, c: c.textDark)),
                Text(anTr('an_open_report_sub', 'Every session, every exam and your progress over time'),
                    style: anText(11.5, c: c.textMedium, h: 1.4)),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: c.primary),
          ]),
        ),
      if (block.held > 0)
        AnCard(
          margin: const EdgeInsets.only(bottom: 12),
          child: Row(children: [
            Icon(Icons.event_available_rounded, color: c.success),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                  anFmt(teacherMode ? 'an2_attended_of' : 'an2_you_attended_of', {'a': block.attended, 'sessions': anSessionsWord(block.held)},
                      teacherMode ? 'Attended {a} of {sessions} so far' : 'You attended {a} of {sessions} so far'), // L2
                  style: anText(13, w: FontWeight.w700, c: c.textDark, h: 1.4)),
            ),
          ]),
        ),
      if (vsRows.any((r) => r.$2 != null && r.$3 != null)) ...[
        AnSectionTitle(anTr('an_vs_class', 'You and your class'), icon: Icons.groups_rounded),
        AnVsClassCard(rows: vsRows),
      ],
    ]);
  }

  void _openFlags(BuildContext context, int tab) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => StudentFlagsScreen(courseId: block.courseId, courseTitle: block.title, initialTab: tab)),
  );
}

class _ExamRow extends StatelessWidget {
  const _ExamRow({required this.exam});

  final DlExam exam;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(exam.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: anText(13.5, w: FontWeight.w700, c: c.textDark)),
          const SizedBox(height: 2),
          Text(exam.attempts == 0 ? 'dl_not_attempted'.tr : '${exam.attempts} ${'dl_attempts'.tr}', style: anText(11, c: c.textLight)),
        ]),
      ),
      if (exam.passed != null)
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 10),
          child: AnTag(exam.passed! ? 'dl_passed'.tr : 'dl_not_passed'.tr, exam.passed! ? c.success : c.danger),
        ),
      Text(exam.best == null ? '–' : '${dlFmt(exam.best)}%', style: anText(15, w: FontWeight.w800, c: anScoreColor(context, exam.best))),
    ]);
  }
}

String _markText(double v, double max) => AppConfig.lang == 'ar' ? '${appDigits(dlFmt(v))} من ${appDigits(dlFmt(max))}' : '${dlFmt(v)} of ${dlFmt(max)}';

/// One line of the profile cards (Stu2Analysis `.an-pr`): the name, a bar, the figure.
class _ProfileBarRow extends StatelessWidget {
  const _ProfileBarRow({required this.label, required this.value, required this.text});
  final String label, text;
  final double? value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppTouch.primary),
      child: Row(children: [
        Expanded(flex: 3, child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark))),
        AppSpace.gapSm,
        Expanded(flex: 3, child: AnBar(value: value, height: AppSpace.xs)),
        AppSpace.gapSm,
        Text(text, maxLines: 1, style: AppType.meta(context).copyWith(color: c.textMedium)),
      ]),
    );
  }
}
