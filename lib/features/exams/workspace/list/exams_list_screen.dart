// T01, the teacher's exams tab (exams redesign P2): loads the list (ONE `GET /exam/exams/mine` + the teacher's
// courses, `loadAllExams`: 2 requests, the budget of test/perf/exams_tab_requests_test.dart), keeps the chip /
// course / search state and hands plain values to `ExamsListView`.
//
//   - «اختبار جديد» → `openExamCreateWizard` (the course filter picks the course); «تصحيح أوراق» → today's
//     `openGradePapers` sheet.
//     Its extra rows are the grading that starts from no exam: the mark recheck and the Grade Cam (the old hub's hero).
//   - A row or card opens the exam's page on the tab that fits its stage; a linked course's teacher, who may only read,
//     gets that course's results.
//   - Pushed from an organization ([ExamsListScreen.orgId]) it holds that organization's exams; from a course
//     ([ExamsListScreen.courseId]) it starts on that course. With a course picked, a quiet link leads to the course's
//     older exams and the live quiz (the classic page).
//   - The list is read again when a flow's page is back on top, and on pull-to-refresh.
library;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show deferredTeacherExamHub;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart' show MyAuthProvider;
import 'package:flutter_education_app/features/exams/exam_all.dart';
import 'package:flutter_education_app/features/exams/exam_all_screen.dart' show staffOrgs;
import 'package:flutter_education_app/features/exams/hub/create/exam_create_wizard.dart' show openExamCreateWizard;
import 'package:flutter_education_app/features/exams/exam_authoring_screen.dart' show QuestionBankScreen;
import 'package:flutter_education_app/features/exams/exam_results_screen.dart' show ExamResultsScreen;
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_entry.dart';
import 'package:flutter_education_app/features/exams/hub/grade/grade_papers_sheet.dart' show GradePapersExtra, openGradePapers;
import 'package:flutter_education_app/features/exams/hub/hub_logic.dart' show hubGradeKinds, hubGradePlaces, hubScoped, kHubRevisionKey;
import 'package:flutter_education_app/features/exams/hub/revision/exam_revision_flow.dart' show openExamRevision;
import 'package:flutter_education_app/features/exams/workspace/list/exams_list_parts.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_open.dart' show openExamInWorkspace;
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

class ExamsListScreen extends StatefulWidget {
  const ExamsListScreen({super.key, this.loader, this.now, this.orgId, this.orgName, this.courseId, this.courseTitle, this.courseOrgId, this.asTab = false});

  /// One organization's exams only; a new exam is made there.
  final int? orgId;
  final String? orgName;

  /// Opened from this course: the list starts on it. [courseOrgId]: its organization, when the caller knows it.
  final int? courseId, courseOrgId;
  final String? courseTitle;

  /// The teacher's tab: no way back on the web (a pushed list has one).
  final bool asTab;

  /// Tests: replaces [loadAllExams].
  final Future<AllExamsData> Function()? loader;

  /// Tests: the instant "now" is.
  final DateTime? now;

  @override
  State<ExamsListScreen> createState() => _ExamsListScreenState();
}

class _ExamsListScreenState extends State<ExamsListScreen> {
  final _search = TextEditingController();
  AllExamsData? _data;
  List<ExamsListRow> _rows = const [];
  Object? _error;
  var _chip = ExamsListChip.all;
  late int? _course = widget.courseId;
  var _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      if (widget.loader == null) {
        final mode = AppModeController.instance;
        if (!mode.loaded) await mode.ready();
      }
      final d = await (widget.loader?.call() ?? loadAllExams(orgs: {
            ...staffOrgs(),
            if (widget.orgId != null) widget.orgId!: widget.orgName ?? '',
            if (widget.courseOrgId != null && !staffOrgs().containsKey(widget.courseOrgId)) widget.courseOrgId!: '',
          }));
      if (!mounted) return;
      final scoped = hubScoped(d, widget.orgId);
      setState(() {
        _data = scoped;
        _rows = buildExamsListRows(scoped, now: widget.now);
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
    }
  }

  bool get _noCourse => _course == ExamsListView.kExamsNoCourse;
  int? get _courseId => _noCourse ? null : _course;

  Future<void> _flow(Future<void> Function() open) async {
    await open();
    if (mounted) await _load();
  }

  void _openRow(ExamsListRow r) {
    final e = r.exam;
    final course = _data?.courseName(e) ?? '';
    _flow(() async {
      if (await openExamInWorkspace(context, e, course: course, tab: r.tab) || !mounted) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ExamResultsScreen(examId: e.id, examTitle: e.displayTitle, courseId: _courseId ?? e.courseId)));
    });
  }

  void _new() {
    final c = _courseId;
    _flow(() => openExamCreateWizard(context, courseId: c, orgId: widget.orgId ?? (c == null ? null : _data?.courseOrgs[c] ?? widget.courseOrgId)));
  }

  /// The grading that starts from no exam, under the sheet's two kinds.
  List<GradePapersExtra> _gradeExtras() => [
        if (!AppConfig.disableList.contains(kHubRevisionKey))
          (id: 'recheck', icon: Icons.rule_rounded, label: xw('xw_p9_recheck'), line: xw('xw_p9_recheck_line'), open: (c) => openExamRevision(c, orgId: widget.orgId)),
        if (gradeCamAllowedFor(_role) && !AppConfig.disableList.contains(kGradeCamFeatureKey))
          for (final m in GcEntryMode.values)
            (id: 'gradecam.${m.name}', icon: gradeCamEntryIcon(m), label: gradeCamEntryTitle(m), line: '', open: (c) async => openGradeCam(c, m)),
      ];

  /// The signed-in account's role; null where there is no auth provider (a test pumping the list alone).
  String? get _role {
    try {
      return context.read<MyAuthProvider>().currentUser?.role;
    } catch (_) {
      return null;
    }
  }

  void _grade() {
    final d = _data;
    _flow(() => openGradePapers(context,
        courses: d == null ? const [] : hubGradePlaces(d), orgNames: staffOrgs(), initialCourseId: _courseId, extras: _gradeExtras()));
  }

  /// The course's exams made before the Exam Engine, its live quiz and its Excel exams.
  void _classic() {
    final c = _courseId!;
    final name = c == widget.courseId ? widget.courseTitle : null;
    _flow(() => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => deferredTeacherExamHub(courseId: c, courseTitle: name ?? _data?.courseNames[c] ?? '', orgId: _data?.courseOrgs[c] ?? widget.courseOrgId, classic: true))));
  }

  /// The courses of the filter: the opened course is there even before its first exam.
  List<(int, String)> _courses() {
    final all = _data?.coursesWithExams ?? const <(int, String)>[];
    final c = widget.courseId;
    return c == null || all.any((x) => x.$1 == c) ? all : [(c, widget.courseTitle ?? _data?.courseNames[c] ?? xwFill('xw_course_n', {'n': '$c'})), ...all];
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final shown = filterExamsListRows(_rows, chip: _chip, course: _courseId, noCourse: _noCourse, query: _query);
    final att = examsListAttention(_rows);
    return T2Scope(
      child: BasePage(
        key: const ValueKey('teacher_exams_tab'),
        width: AppWidth.wide,
        enableFooterWidget: false,
        appBar: ScreenAppBar(onRefresh: _load, title: xw('xw_p2_tab_title'), subtitle: widget.orgName, showBack: !widget.asTab || !kIsWeb),
        child: RefreshIndicator(
          onRefresh: _load,
          child: ExamsListView(
            rows: shown,
            attention: att.cards,
            attentionTotal: att.total,
            counts: examsListCounts(_rows, course: _courseId, noCourse: _noCourse, query: _query),
            chip: _chip,
            onChip: (c) => setState(() => _chip = c),
            courses: _courses(),
            course: _course,
            onCourse: (c) => setState(() => _course = c),
            searchController: _search,
            onQuery: (q) => setState(() => _query = q),
            onOpen: _openRow,
            onNew: _new,
            onGradePapers: hubGradeKinds().isEmpty && _gradeExtras().isEmpty ? null : _grade,
            onClassic: _courseId == null ? null : _classic,
            onBank: _courseId == null
                ? null
                : () => _flow(() => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => QuestionBankScreen(courseId: _courseId, orgId: _data?.courseOrgs[_courseId] ?? widget.courseOrgId)))),
            loading: d == null && _error == null,
            error: d == null && _error != null ? ApiException.from(_error!).message : null,
            onRetry: _load,
            empty: d != null && d.exams.isEmpty,
          ),
        ),
      ),
    );
  }
}
