// What the workspace mounts (exams redesign P3). ►► P9 SWAPS THE REAL BODIES IN HERE ◄◄ and nowhere else.
//
//   wsTabBodies   tab → its bodies; the first whose `handles(ws)` says yes is drawn. Every `WsPlaceholderTab` below names
//                 the package that replaces it; until then it opens today's page of that job, so nothing is lost.
//   wsNowCards    stage → the petrol / live card above the tabs, for the stages that have their own (P4: live and paused,
//                 P6: results and finished when they need more than the shared sentence); any other stage gets `wsNowCard`.
//   wsSheets      WsSheet → what opens it. Mine: publish, settings, preview. The others run today's flows directly (never
//                 through `runHubStep`, which P9 points back at this page) until their package lands.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_paper_sheet.dart' show openExamPaper;
import 'package:flutter_education_app/features/exams/exam_preview_screen.dart' show openExamPreview;
import 'package:flutter_education_app/features/exams/exam_run_control.dart' show ExamRunInfo, runExamOpen, runExamResume, runExamStop;
import 'package:flutter_education_app/features/exams/hub/correct/exam_correct_flow.dart' show openExamCorrection;
import 'package:flutter_education_app/features/exams/hub/deliver/exam_deliver_screen.dart' show openExamDeliver;
import 'package:flutter_education_app/features/exams/hub/result/exam_get_result_screen.dart' show openExamGetResult;
import 'package:flutter_education_app/features/exams/proctor/proctor_report_screen.dart' show openProctorReport;
import 'package:flutter_education_app/features/exams/workspace/frame/publish_sheet.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/settings_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/settings_page.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/questions/questions_tab.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/scheduled_parts.dart' show WsScheduledNow;
import 'package:flutter_education_app/features/exams/workspace/tabs/students/scheduled_tab.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';

// ─────────────────────────────── the tabs ───────────────────────────────

const Map<WsTab, List<WsTabBody>> wsTabBodies = {
  WsTab.questions: [WsQuestionsTab()],
  WsTab.students: [
    WsScheduledTab(), // draft + scheduled (P3)
    WsPlaceholderTab(WsTab.students, owner: 'P4 live board + who sat, P7 paper'),
  ],
  WsTab.grading: [WsPlaceholderTab(WsTab.grading, owner: 'P5', sheet: WsSheet.gradeOtherWays)],
  WsTab.results: [WsPlaceholderTab(WsTab.results, owner: 'P6')],
};

WsTabBody wsBodyOf(WsTab t, ExamWsContext ws) => wsTabBodies[t]!.firstWhere((b) => b.handles(ws), orElse: () => wsTabBodies[t]!.last);

/// Stands in for a body another package owns: one line and the way to today's page.
class WsPlaceholderTab extends WsTabBody {
  const WsPlaceholderTab(this.tab, {required this.owner, this.sheet = WsSheet.export});

  @override
  final WsTab tab;

  /// Which package replaces this (read by people, never drawn).
  final String owner;

  /// The flow its button opens.
  final WsSheet sheet;

  @override
  Widget build(BuildContext context, ExamWsContext ws) => AppEmpty(
        icon: switch (tab) {
          WsTab.questions => Icons.quiz_outlined,
          WsTab.students => Icons.groups_2_outlined,
          WsTab.grading => Icons.fact_check_outlined,
          WsTab.results => Icons.bar_chart_rounded,
        },
        title: wsTabLabel(tab),
        message: xw('xw_ph_line'),
        actionLabel: xw('xw_ph_open'),
        onAction: () => ws.openSheet(sheet),
      );
}

// ─────────────────────────────── the now cards ───────────────────────────────

/// [run] does an action of the card (`runWsAction`); null = the stage draws no card.
typedef WsNowBuilder = Widget? Function(ExamWsContext ws, void Function(WsAction a) run);

Widget? _scheduledNow(ExamWsContext ws, void Function(WsAction a) run) =>
    WsScheduledNow(facts: ws.facts, board: ws.board, now: ws.now, onPreview: () => run(WsAction.preview));

const Map<ExamStage, WsNowBuilder> wsNowCards = {ExamStage.scheduled: _scheduledNow};

// ─────────────────────────────── the sheets ───────────────────────────────

typedef WsSheetOpener = Future<void> Function(BuildContext context, ExamWsContext ws);

final Map<WsSheet, WsSheetOpener> wsSheets = {
  // P3
  WsSheet.publish: (context, ws) async {
    final sent = await openWsPublish(context, ws);
    if (sent && ws.paperMode && context.mounted) await _print(context, ws);
  },
  WsSheet.settings: openWsSettings,
  WsSheet.preview: (context, ws) => openExamPreview(context, examId: ws.examId, title: ws.facts.title),
  // P4
  WsSheet.pause: _stop,
  WsSheet.end: _stop,
  WsSheet.resume: (context, ws) => runExamResume(context, _info(ws), onChanged: ws.refresh),
  WsSheet.extend: (context, ws) => openWsSettings(context, ws, section: WsSettingsSection.time),
  WsSheet.proctorReport: (context, ws) =>
      openProctorReport(context, examId: ws.examId, examTitle: ws.facts.title, currentRound: ws.facts.round),
  // P5 / P7
  WsSheet.scan: _correct,
  WsSheet.gradeOtherWays: _correct,
  WsSheet.print: _print,
  // P6
  WsSheet.publishResults: _results,
  WsSheet.sendKey: _results,
  WsSheet.withdrawKey: _results,
  WsSheet.export: _results,
  WsSheet.reopen: (context, ws) => runExamOpen(context, _info(ws), onChanged: ws.refresh),
};

ExamRunInfo _info(ExamWsContext ws) => ExamRunInfo.fromAllExam(ws.facts.exam);

Future<void> _stop(BuildContext context, ExamWsContext ws) => runExamStop(context, _info(ws), onChanged: ws.refresh);

Future<void> _results(BuildContext context, ExamWsContext ws) async {
  await openExamGetResult(context, examId: ws.examId, title: ws.facts.title, courseId: ws.facts.exam.courseId);
  await ws.refresh();
}

Future<void> _correct(BuildContext context, ExamWsContext ws) async {
  await openExamCorrection(context, examId: ws.examId, title: ws.facts.title, courseId: ws.facts.exam.courseId);
  await ws.refresh();
}

Future<void> _print(BuildContext context, ExamWsContext ws) async {
  if (ws.paperMode) {
    await openExamDeliver(context, examId: ws.examId, title: ws.facts.title, courseId: ws.facts.exam.courseId, course: ws.course ?? '');
  } else {
    await openExamPaper(context, examId: ws.examId, course: ws.course ?? '');
  }
  await ws.refresh();
}
