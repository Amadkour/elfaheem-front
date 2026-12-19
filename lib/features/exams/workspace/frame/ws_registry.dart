// What the workspace mounts (exams redesign): the bodies of its tabs, the card above them and what each sheet opens.
//
//   wsTabBodies   tab → its bodies; the first whose `handles(ws)` says yes is drawn
//   wsStageCard   the card of the stages that own more than a sentence: a paper exam's print / scan card, the live
//                 control bar, the grading and the results cards. null = the shared sentence (`wsNowCard`, ws_page.dart)
//   wsSheets      WsSheet → what opens it. Flows are opened directly, never through `runHubStep`: it leads back here
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/features/exams/exam_paper_sheet.dart' show openExamPaper;
import 'package:flutter_education_app/features/exams/exam_preview_screen.dart' show openExamPreview;
import 'package:flutter_education_app/features/exams/hub/deliver/exam_deliver_screen.dart' show openExamDeliver;
import 'package:flutter_education_app/features/exams/workspace/frame/publish_sheet.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/settings_page.dart';
import 'package:flutter_education_app/features/exams/workspace/paper/paper_students_tab.dart';
import 'package:flutter_education_app/features/exams/workspace/sheets/results_actions.dart' show openResultsSheet;
import 'package:flutter_education_app/features/exams/workspace/tabs/grading/grading_tab.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/questions/questions_tab.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/results_tab.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_actions.dart' show openLiveSheet;
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_tab.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/scheduled_tab.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';

// ─────────────────────────────── the tabs ───────────────────────────────

const Map<WsTab, List<WsTabBody>> wsTabBodies = {
  WsTab.questions: [WsQuestionsTab()],
  WsTab.students: [
    WsScheduledTab(), // draft + scheduled
    PaperStudentsTab(), // a paper exam from printing on
    LiveStudentsTab(), // the live board, then who sat
  ],
  WsTab.grading: [GradingTab()],
  WsTab.results: [ResultsTab()],
};

WsTabBody wsBodyOf(WsTab t, ExamWsContext ws) => wsTabBodies[t]!.firstWhere((b) => b.handles(ws), orElse: () => wsTabBodies[t]!.last);

/// The tab has something to show although its stage has not come: marks come in while an exam is still open, and a paper
/// exam's marks may be typed before anything is scanned.
bool wsTabReady(WsTab t, ExamWsContext ws) =>
    !examTabDimmed(t, ws.stage) ||
    switch (t) {
      WsTab.questions || WsTab.students => false,
      WsTab.grading => ws.facts.unsure || ws.stage == ExamStage.printing || ws.facts.submitted > 0 || ws.facts.openAnswers > 0,
      WsTab.results => ws.facts.submitted > 0,
    };

/// The stage's own card; null = the shared sentence. The live bar and the grading card also serve who may grade but not
/// manage (they hide what that person may not do).
Widget? wsStageCard(BuildContext context, ExamWsContext ws) {
  final manage = ws.facts.exam.canManage;
  if (ws.stage == ExamStage.draft) return null;
  if (!manage && ws.stage != ExamStage.grading && !examStageRunning(ws.stage)) return null;
  return wsBodyOf(examFirstTab(ws.stage), ws).nowCard(context, ws);
}

// ─────────────────────────────── the sheets ───────────────────────────────

typedef WsSheetOpener = Future<void> Function(BuildContext context, ExamWsContext ws);

final Map<WsSheet, WsSheetOpener> wsSheets = {
  WsSheet.publish: (context, ws) async {
    final sent = await openWsPublish(context, ws);
    if (sent && ws.paperMode && context.mounted) await _print(context, ws);
  },
  WsSheet.settings: openWsSettings,
  WsSheet.preview: (context, ws) => openExamPreview(context, examId: ws.examId, title: ws.facts.title),
  for (final s in const [WsSheet.pause, WsSheet.resume, WsSheet.end, WsSheet.extend, WsSheet.proctorReport])
    s: (context, ws) => openLiveSheet(context, ws, s),
  WsSheet.scan: (context, ws) async {
    await openGradingScan(context, ws);
    await ws.refresh();
  },
  WsSheet.gradeOtherWays: showGradeWaysSheet,
  WsSheet.print: _print,
  for (final s in const [WsSheet.publishResults, WsSheet.sendKey, WsSheet.withdrawKey, WsSheet.reopen, WsSheet.export])
    s: (context, ws) => openResultsSheet(context, ws, s),
};

Future<void> _print(BuildContext context, ExamWsContext ws) async {
  if (ws.paperMode) {
    await openExamDeliver(context, examId: ws.examId, title: ws.facts.title, courseId: ws.facts.exam.courseId, course: ws.course ?? '');
  } else {
    await openExamPaper(context, examId: ws.examId, course: ws.course ?? '');
  }
  await ws.refresh();
}
