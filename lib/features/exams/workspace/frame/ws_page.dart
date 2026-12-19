// THE page of one exam (exams redesign P3, DESIGN §1 – §2): header + stepper + the now card + the four tabs, for every
// stage. It paints from the list's row at once, then reads the exam; each tab's body comes from `ws_registry.dart`.
//
//   openExamWorkspace(context, examId: 7, row: row, course: 'الفيزياء')    the one way in; `reuse` goes back to the
//                            exam's page when it is already under the open one (the end of a flow it started)
//   ExamWorkspacePage        loads, follows the live events, owns the sheets
//   ExamWorkspaceView        the same page from plain values (layout tests, goldens)
//   wsMergeRow(exam, row)    what `GET /exams/{id}` does not say, kept from the list's row
//
// Requests on opening: the exam, then the roster (a draft and a scheduled exam) or the list's row (any later stage, for
// the marking counts): 2 with a row, 3 at most without one (test/perf/exams_tab_requests_test.dart).
library;

import 'dart:async';

import 'package:collection/collection.dart' show IterableExtension;
import 'package:flutter/material.dart';

import 'package:flutter_education_app/core/live/event_wait.dart' show EventOrPoll;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMap, asMapList;
import 'package:flutter_education_app/features/exams/exam_all.dart' show AllExam, AllExamType;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show ExamAuthoringApi, ExamView, authoringError;
import 'package:flutter_education_app/features/exams/exam_live_settings.dart' show kExamSettingsEventKind;
import 'package:flutter_education_app/features/exams/workspace/frame/ws_actions.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/ws_registry.dart';
import 'package:flutter_education_app/features/exams/workspace/results/student_paper_page.dart' show openStudentPaper;
import 'package:flutter_education_app/features/exams/workspace/tabs/questions/questions_logic.dart' show wsExamView, wsMissingAnswers;
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_board.dart' show LiveBoard;
import 'package:flutter_education_app/features/exams/workspace/ws_api.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';
import 'package:flutter_education_app/features/help/help_info_button.dart' show HelpInfoButton;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_education_app/utils/widget/base_page.dart';

const kExamWorkspaceHelpId = 'exam.workspace';

/// The address of exam [examId]'s page under `/app/`, on [tab] (`examLinkTab` reads it back).
String examWorkspacePath(int examId, {WsTab? tab, int? round}) {
  final q = [if (tab != null) 'tab=${tab.name}', if (round != null) 'round=$round'].join('&');
  return '/exams/$examId${q.isEmpty ? '' : '?$q'}';
}

/// Opens exam [examId]'s page. With [reuse], a page of the same exam already below the current one is shown again (the
/// flow's pages above it close) on [tab] instead of a second copy.
Future<void> openExamWorkspace(BuildContext context, {required int examId, AllExam? row, String? course, WsTab? tab, int? round, bool reuse = false}) async {
  final nav = Navigator.of(context);
  if (reuse) {
    final open = _ExamWorkspacePageState._open.lastWhereOrNull((s) => s.mounted && s.widget.examId == examId && s._route?.navigator == nav);
    if (open != null) {
      nav.popUntil((r) => r == open._route || r.isFirst);
      return open._show(tab);
    }
  }
  await nav.push<void>(MaterialPageRoute(
      settings: RouteSettings(name: examWorkspacePath(examId, tab: tab, round: round)),
      builder: (_) => ExamWorkspacePage(examId: examId, row: row, course: course, tab: tab, round: round)));
}

/// The engine's exam dict with what only the list's row carries.
Map<String, dynamic> wsMergeRow(Map<String, dynamic> exam, Map<String, dynamic>? row) => {
      for (final k in const ['attempts', 'grading', 'proctored', 'can_manage', 'question_count'])
        if (row != null && row.containsKey(k)) k: row[k],
      ...exam,
      if (exam['sections'] is List) 'question_count': ExamView.fromJson(exam).questionCount,
    };

class ExamWorkspacePage extends StatefulWidget {
  const ExamWorkspacePage({super.key, required this.examId, this.row, this.course, this.tab, this.round, this.api, this.wsApi});
  final int examId;

  /// The list's row: the page paints from it before the first answer.
  final AllExam? row;
  final String? course;
  final WsTab? tab;
  final int? round;
  final ExamAuthoringApi? api;
  final ExamWsApi? wsApi;

  @override
  State<ExamWorkspacePage> createState() => _ExamWorkspacePageState();
}

class _ExamWorkspacePageState extends State<ExamWorkspacePage> {
  /// The workspaces on the stack, oldest first ([openExamWorkspace]'s `reuse`).
  static final List<_ExamWorkspacePageState> _open = [];
  ModalRoute<dynamic>? _route;

  late final _api = widget.api ?? ExamAuthoringApi();
  late final _wsApi = widget.wsApi ?? ExamWsApi();
  late final _live = EventOrPoll(poll: _refresh, every: const Duration(minutes: 1), fallbackEvery: const Duration(minutes: 2), match: _mine);

  late Map<String, dynamic>? _row = widget.row?.raw;
  Map<String, dynamic>? _exam;
  ExamBoard? _board;
  String? _boardError, _error;
  late WsTab? _tab = widget.tab;
  Future<void>? _loading;

  @override
  void initState() {
    super.initState();
    _open.add(this);
    unawaited(_refresh());
    _live.start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  Future<void> _show(WsTab? tab) {
    if (tab != null) setState(() => _tab = tab);
    return _refresh();
  }

  /// While the exam runs, the board its bar and tab share (one request for all three) gives the tab its count.
  LiveBoard? _running;

  void _followBoard() {
    final f = _facts;
    final live = f != null && !f.paper && examStageRunning(examStageOf(f));
    if (live == (_running != null)) return;
    if (live) {
      _running = LiveBoard.hold(widget.examId, round: widget.round, api: _wsApi)..addListener(_boardMoved);
    } else {
      _dropBoard();
    }
  }

  void _boardMoved() {
    if (mounted) setState(() {});
  }

  void _dropBoard() {
    _running?.removeListener(_boardMoved);
    _running?.release();
    _running = null;
  }

  @override
  void dispose() {
    _open.remove(this);
    _live.stop();
    _dropBoard();
    super.dispose();
  }

  /// The exam's settings moved, or its roster did (while it runs the live board follows its own events).
  bool _mine(dynamic e) {
    final d = asMap(e.data);
    if (asInt(d['exam_id']) != widget.examId) return false;
    final kind = '${d['kind']}';
    final f = _facts;
    return kind == kExamSettingsEventKind || (kind == 'exam_board' && f != null && !examStageRunning(examStageOf(f)));
  }

  ExamWsFacts? get _facts {
    final exam = _exam;
    if (exam == null) return _row == null ? null : ExamWsFacts.fromJson(_row!);
    final view = exam['status'] == 'draft' ? wsExamView(exam) : null;
    return ExamWsFacts.fromJson(wsMergeRow(exam, _row), missingAnswers: view == null ? null : wsMissingAnswers(view));
  }

  Future<void> _refresh() => _loading ??= _load().whenComplete(() => _loading = null);

  Future<void> _load() async {
    final r = await _api.exam(widget.examId);
    if (!mounted) return;
    if (!r.ok) return setState(() => _error = authoringError(r));
    final firstBare = _row == null;
    setState(() {
      _exam = r.map;
      _error = null;
    });
    _followBoard();
    final stage = examStageOf(_facts!);
    final roster = stage == ExamStage.draft || stage == ExamStage.scheduled;
    await Future.wait([if (roster) _loadBoard(), if (!roster || firstBare) _loadRow()]);
  }

  Future<void> _loadBoard() async {
    final r = await _wsApi.board(widget.examId);
    if (!mounted) return;
    setState(() {
      if (r.ok) _board = ExamBoard.fromJson(r.map);
      _boardError = r.ok ? null : authoringError(r);
    });
  }

  /// The marking counts live in the list's row only.
  Future<void> _loadRow() async {
    final e = AllExam(_exam!);
    final r = await _api.myExams(orgIds: [?e.orgId], courseIds: [?e.courseId]);
    if (!mounted || !r.ok) return;
    final rows = asMapList(r.map['items']);
    for (final x in rows) {
      if (asInt(x['id']) == widget.examId) return setState(() => _row = x);
    }
  }

  ExamWsContext _context(BuildContext context, ExamWsFacts f) {
    late final ExamWsContext ws;
    return ws = ExamWsContext(
      facts: f,
      round: widget.round,
      board: _running == null ? _board : _running!.board,
      boardError: _boardError,
      course: widget.course,
      refresh: _refresh,
      openStudent: (aid) => unawaited(openStudentPaper(context, facts: f, attemptId: aid, onChanged: _refresh)),
      openSheet: (s) => wsSheets[s]!(context, ws),
      openTab: (t) => setState(() => _tab = t),
    );
  }

  @override
  Widget build(BuildContext context) => T2Scope(
        child: BasePage(
          key: const ValueKey('exam.workspace'),
          child: SafeArea(
            child: Builder(builder: (context) {
              final f = _facts;
              if (f == null) {
                return Padding(
                  padding: const EdgeInsets.all(AppSpace.md),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    AppBackButton(onPressed: () => Navigator.of(context).maybePop()),
                    AppSpace.gapMd,
                    Expanded(child: _error == null ? const AppListSkeleton(items: 5, withAvatar: false) : AppErrorState(message: _error, onRetry: _refresh)),
                  ]),
                );
              }
              final ws = _context(context, f);
              return AppRefresh(
                onRefresh: _refresh,
                child: ExamWorkspaceView(
                  ws: ws,
                  tab: _tab ?? examFirstTab(ws.stage),
                  onTab: (t) => setState(() => _tab = t),
                  onAction: (a) => unawaited(runWsAction(context, ws, a)),
                  onBack: () => Navigator.of(context).maybePop(),
                  error: _error,
                ),
              );
            }),
          ),
        ),
      );
}

/// «الدورة · النوع · المدة · المراقبة».
List<ExamWsChip> wsHeaderChips(ExamWsFacts f, {String? course}) {
  final e = f.exam;
  final more = e.courseCount - 1;
  final name = course ?? '';
  final hall = '${asMap(asMap(e.raw['proctoring'])['options'])['preset'] ?? ''}';
  return [
    if (name.isNotEmpty)
      ExamWsChip(Icons.menu_book_outlined, more > 0 ? '$name (${xwCount(e.courseCount, 'xw_n_courses')})' : name)
    else if (e.courseCount > 0)
      ExamWsChip(Icons.menu_book_outlined, xwCount(e.courseCount, 'xw_n_courses')),
    ExamWsChip(
        switch (e.type) {
          AllExamType.online => Icons.desktop_windows_outlined,
          AllExamType.paper => Icons.description_outlined,
          AllExamType.file => Icons.attach_file_rounded,
        },
        xw('xw_type_${e.type.name}')),
    if (e.durationMinutes != null) ExamWsChip(Icons.schedule_rounded, xwCount(e.durationMinutes!, 'xw_n_minutes_plain')),
    if (!f.paper && (e.proctored || const {'standard', 'strict'}.contains(hall)))
      ExamWsChip(Icons.verified_user_outlined, xw(const {'standard', 'strict'}.contains(hall) ? 'xw_proctor_$hall' : 'xw_proctor_on')),
  ];
}

/// The shared now card: where the exam stands in one sentence, and what to do about it.
Widget? wsNowCard(BuildContext context, ExamWsContext ws, void Function(WsAction a) run) {
  final f = ws.facts, now = ws.now;
  final own = wsStageCard(context, ws);
  if (own != null || !f.exam.canManage) return own;
  final p = examPrimary(f, now: now), s = examSecondary(f, now: now);
  final miss = f.missingAnswers ?? 0;
  final almost = ws.stage == ExamStage.draft && f.exam.questionCount > 0 && !f.paper;
  return ExamNowCard(
    icon: p == null ? Icons.info_outline_rounded : wsActionIcon(p),
    title: almost ? (miss > 0 ? xwCount(miss, 'xw_now_almost') : xw('xw_now_ready')) : examNowText(f, now: now),
    line: almost ? (miss > 0 ? xwCount(miss, 'xw_now_almost_line') : xw('xw_now_ready_line')) : null,
    primaryLabel: p == null ? null : wsActionLabel(p),
    primaryIcon: p == null ? null : wsActionIcon(p),
    primaryGuard: p == null ? null : wsActionGuard(p, ws.guards),
    onPrimary: p == null ? null : () => run(p),
    secondaryLabel: s == null ? null : wsActionLabel(s),
    secondaryIcon: s == null ? null : wsActionIcon(s),
    secondaryGuard: s == null ? null : wsActionGuard(s, ws.guards),
    onSecondary: s == null ? null : () => run(s),
  );
}

class ExamWorkspaceView extends StatelessWidget {
  const ExamWorkspaceView({super.key, required this.ws, required this.tab, required this.onTab, required this.onAction, this.onBack, this.error});
  final ExamWsContext ws;
  final WsTab tab;
  final ValueChanged<WsTab> onTab;
  final ValueChanged<WsAction> onAction;
  final VoidCallback? onBack;

  /// The exam could not be read again: what is drawn may be old.
  final String? error;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final phone = box.maxWidth < kWsPhoneBelow;
        final f = ws.facts;
        final now = wsNowCard(context, ws, onAction);
        final body = wsBodyOf(tab, ws);
        final hint = tab == WsTab.students || wsTabReady(tab, ws) ? null : examTabHint(tab, ws.stage);
        final gap = phone ? AppSpace.gapSm : AppSpace.gapMd;
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: AppWidth.content.max + AppSpace.gutter(box.maxWidth) * 2),
              child: Padding(
                padding: EdgeInsets.fromLTRB(AppSpace.gutter(box.maxWidth), AppSpace.sm, AppSpace.gutter(box.maxWidth), AppSpace.xxl),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (!phone) ...[
                    Row(children: [
                      if (onBack != null) ...[AppBackButton(onPressed: onBack), AppSpace.gapSm],
                      Expanded(
                          child: Align(alignment: AlignmentDirectional.centerStart, child: AppBreadcrumb(parts: [xw('xw_crumb_exams'), f.title]))),
                      const HelpInfoButton(pageId: kExamWorkspaceHelpId),
                    ]),
                    AppSpace.gapXs,
                  ],
                  ExamWsHeader(
                    title: f.title,
                    stage: ws.stage,
                    chips: wsHeaderChips(f, course: ws.course),
                    stateButton: examStateButton(ws.stage),
                    onState: () => onAction(examStateButton(ws.stage)!),
                    onSettings: f.exam.canManage ? () => ws.openSheet(WsSheet.settings) : null,
                    menu: [
                      if (f.exam.canManage)
                        for (final a in examMenu(f)) ExamWsMenuItem(a, guard: wsActionGuard(a, ws.guards)),
                    ],
                    onMenu: onAction,
                    onBack: phone ? onBack : null,
                  ),
                  gap,
                  ExamStepper(steps: examSteps(f, now: ws.now)),
                  if (error != null) ...[gap, AppErrorState(message: error, onRetry: ws.refresh)],
                  if (now != null) ...[gap, now],
                  gap,
                  AppUnderlineTabs(
                    items: [
                      for (final t in WsTab.values) AppTabItem(wsTabLabel(t), count: wsBodyOf(t, ws).badge(ws), dimmed: !wsTabReady(t, ws)),
                    ],
                    index: tab.index,
                    onChanged: (i) => onTab(WsTab.values[i]),
                  ),
                  AppSpace.gapMd,
                  KeyedSubtree(
                    key: ValueKey('xw.tab.${tab.name}'),
                    child: hint != null ? AppEmpty(icon: Icons.hourglass_empty_rounded, title: wsTabLabel(tab), message: hint) : body.build(context, ws),
                  ),
                ]),
              ),
            ),
          ),
        );
      });
}

