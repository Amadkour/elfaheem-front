// T01, the teacher's exams tab (exams redesign P2): loads the list (ONE `GET /exam/exams/mine` + the teacher's
// courses, `loadAllExams`: 2 requests, the budget of test/perf/exams_tab_requests_test.dart), keeps the chip /
// course / search state and hands plain values to `ExamsListView`.
//
//   - «اختبار جديد» → `openExamCreateWizard` (the course filter picks the course); «تصحيح أوراق» → today's
//     `openGradePapers` sheet.
//   - A row or card opens the workspace on the tab that fits its stage: through [examsListOpenWorkspace] (P9 sets it to
//     `ExamWorkspacePage`); until then the legacy hub opens, so nothing is a dead end.
//   - The list is read again when a flow's page is back on top, and on pull-to-refresh.
library;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_all.dart';
import 'package:flutter_education_app/features/exams/exam_all_screen.dart' show staffOrgs;
import 'package:flutter_education_app/features/exams/hub/create/exam_create_wizard.dart' show openExamCreateWizard;
import 'package:flutter_education_app/features/exams/hub/exam_hub_screen.dart' show ExamHubScreen;
import 'package:flutter_education_app/features/exams/hub/grade/grade_papers_sheet.dart' show openGradePapers;
import 'package:flutter_education_app/features/exams/hub/hub_logic.dart' show hubGradeKinds, hubGradePlaces;
import 'package:flutter_education_app/features/exams/workspace/list/exams_list_parts.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

/// Opens exam [examId] on [tab]; null = the legacy hub (P9 sets it to the workspace page).
Future<void> Function(BuildContext context, int examId, WsTab tab)? examsListOpenWorkspace;

class ExamsListScreen extends StatefulWidget {
  const ExamsListScreen({super.key, this.loader, this.now});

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
  int? _course;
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
      final d = await (widget.loader?.call() ?? loadAllExams(orgs: staffOrgs()));
      if (!mounted) return;
      setState(() {
        _data = d;
        _rows = buildExamsListRows(d, now: widget.now);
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
    final open = examsListOpenWorkspace;
    _flow(() => open != null
        ? open(context, r.id, r.tab)
        : Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ExamHubScreen())));
  }

  void _new() {
    final c = _courseId;
    _flow(() => openExamCreateWizard(context, courseId: c, orgId: c == null ? null : _data?.courseOrgs[c]));
  }

  void _grade() {
    final d = _data;
    _flow(() => openGradePapers(context, courses: d == null ? const [] : hubGradePlaces(d), orgNames: staffOrgs(), initialCourseId: _courseId));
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
        appBar: ScreenAppBar(title: xw('xw_p2_tab_title'), showBack: !kIsWeb),
        child: RefreshIndicator(
          onRefresh: _load,
          child: ExamsListView(
            rows: shown,
            attention: att.cards,
            attentionTotal: att.total,
            counts: examsListCounts(_rows, course: _courseId, noCourse: _noCourse, query: _query),
            chip: _chip,
            onChip: (c) => setState(() => _chip = c),
            courses: d?.coursesWithExams ?? const [],
            course: _course,
            onCourse: (c) => setState(() => _course = c),
            searchController: _search,
            onQuery: (q) => setState(() => _query = q),
            onOpen: _openRow,
            onNew: _new,
            onGradePapers: hubGradeKinds().isEmpty ? null : _grade,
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
