// The paper exam's الطلاب tab (T13): the roster of printed copies beside the side card «الطباعة والتسليم». It owns its
// loading (the print plan and the board, `AppListSkeleton` meanwhile, `AppErrorState` with «أعد المحاولة»), reads no
// provider, and sends everything the server could refuse through the frame (`ws.openSheet`). The registry mounts it for a paper
// exam; the now card and the side card are exported so the frame can place them (`PaperStageNow`, `PaperStageSide`).
//
// No pause / extend anywhere here: a paper exam has none (the guards say so), only the quiet note.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_versions.dart' show ExamVersionsApi, PrintPlan, PrintPlanItem, printPlanBody;
import 'package:flutter_education_app/features/exams/hub/deliver/exam_deliver_screen.dart' show openExamDeliver;
import 'package:flutter_education_app/features/exams/hub/deliver/identifier_plan_step.dart' show openIdentifierPlanSheet;
import 'package:flutter_education_app/features/exams/offline/offline_exam_teacher.dart' show OfflineExamPanel;
import 'package:flutter_education_app/features/exams/workspace/frame/ws_layout.dart' show WsTwoPane;
import 'package:flutter_education_app/features/exams/workspace/paper/paper_roster.dart';
import 'package:flutter_education_app/features/exams/workspace/paper/paper_stage_widgets.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_api.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';

/// Loads the roster rows of [examId]; tests inject their own.
typedef PaperRosterLoader = Future<List<PaperRosterRow>> Function(int examId);

Future<List<PaperRosterRow>> loadPaperRoster(int examId, {ExamVersionsApi? versions, ExamWsApi? board}) async {
  final vr = await (versions ?? ExamVersionsApi()).printPlan(examId, printPlanBody(named: true, pages: 1));
  final br = await (board ?? ExamWsApi()).board(examId);
  if (!vr.ok && !br.ok) throw StateError(vr.code ?? 'roster');
  final plan = vr.ok ? PrintPlan.fromJson(vr.map).items : const <PrintPlanItem>[];
  final rows = br.ok ? ExamBoard.fromJson(br.map).rows : const <BoardRow>[];
  return paperRosterRows(plan, rows);
}

class PaperStudentsTab extends WsTabBody {
  const PaperStudentsTab({this.loader, this.title = ''});
  final PaperRosterLoader? loader;
  final String title;

  @override
  WsTab get tab => WsTab.students;

  @override
  bool handles(ExamWsContext ws) => ws.paperMode;

  @override
  Widget? nowCard(BuildContext context, ExamWsContext ws) =>
      ws.stage == ExamStage.printing || ws.stage == ExamStage.sat ? PaperStageNow(ws: ws) : null;

  @override
  Widget build(BuildContext context, ExamWsContext ws) => _PaperStudents(ws: ws, loader: loader ?? loadPaperRoster, title: title);
}

class _PaperStudents extends StatefulWidget {
  const _PaperStudents({required this.ws, required this.loader, required this.title});
  final ExamWsContext ws;
  final PaperRosterLoader loader;
  final String title;

  @override
  State<_PaperStudents> createState() => _PaperStudentsState();
}

class _PaperStudentsState extends State<_PaperStudents> {
  List<PaperRosterRow>? _rows;
  bool _error = false;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _PaperStudents old) {
    super.didUpdateWidget(old);
    // a scan or print sheet that closes makes the frame read the exam again: its `sections` are then a new list
    final a = old.ws.facts.exam.raw['sections'], b = widget.ws.facts.exam.raw['sections'];
    if (a != null && !identical(a, b)) _load();
  }

  Future<void> _load() async {
    final seq = ++_seq;
    setState(() => _error = false);
    try {
      final r = await widget.loader(widget.ws.examId);
      if (mounted && seq == _seq) setState(() => _rows = r);
    } catch (_) {
      if (mounted && seq == _seq) setState(() => _error = true);
    }
  }

  Future<void> _setSeat() async {
    await openIdentifierPlanSheet(context, examId: widget.ws.examId, courseId: widget.ws.facts.exam.courseId);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    final Widget list;
    if (_error) {
      list = AppErrorState(message: xw('xw_p7_roster_error'), onRetry: _load);
    } else if (rows == null) {
      list = const AppListSkeleton(items: 4);
    } else {
      list = PaperRosterView(
          rows: rows,
          onSetSeat: widget.ws.facts.exam.canManage ? (_) => _setSeat() : null,
          onOpen: (r) => widget.ws.openStudent(r.attemptId!));
    }
    return WsTwoPane(
      main: list,
      side: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (widget.ws.facts.exam.canManage) ...[PaperStageSide(ws: widget.ws, title: widget.title), AppSpace.gapMd],
        const PaperNoPauseNote(),
      ]),
    );
  }
}

/// The now card of a paper exam, wired: print and scan go through the frame's sheets.
class PaperStageNow extends StatelessWidget {
  const PaperStageNow({super.key, required this.ws, this.now});
  final ExamWsContext ws;
  final DateTime? now;

  @override
  Widget build(BuildContext context) => PaperNowCard(
        // once it was sat, scanning is next whether or not the print was recorded
        spec: paperNowSpec(ws.facts, now: now ?? ws.now, sat: ws.stage == ExamStage.sat),
        onPrint: () => ws.openSheet(WsSheet.print),
        onScan: () => ws.openSheet(WsSheet.scan),
      );
}

/// The side card «الطباعة والتسليم», wired: print, versions, booklet, the Studio and the e-mail delivery are the
/// delivery page's; the offline package is the offline panel.
class PaperStageSide extends StatelessWidget {
  const PaperStageSide({super.key, required this.ws, this.title = '', this.printLine});
  final ExamWsContext ws;
  final String title;
  final String? printLine;

  @override
  Widget build(BuildContext context) {
    final e = ws.facts.exam;
    Future<void> deliver() async {
      await openExamDeliver(context, examId: ws.examId, title: title.isEmpty ? e.displayTitle : title, courseId: e.courseId);
      await ws.refresh();
    }

    return PaperSideCard(
      printLine: printLine,
      onPrint: deliver,
      onStudio: deliver,
      onMail: e.courseId == null ? null : deliver,
      onOffline: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => OfflineExamPanel(examId: ws.examId, title: e.displayTitle))),
    );
  }
}
