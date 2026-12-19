// The ways into one exam's page (exams redesign P9), light enough for any caller: the page itself is a deferred part.
//
//   openExamWorkspace(context, examId: 7, row: row, course: 'الفيزياء', tab: WsTab.grading)
//       `reuse: true` goes back to that exam's page when it already sits below the open one (the end of a flow it
//       started) instead of stacking a second copy
//   examWorkspaceRoute(…)            the same as a route, for `pushReplacement` and a bare navigator (a push tap)
//   openExamInWorkspace(context, e)  from a row: false = this person sees today's page (the kill switch `exam.workspace`,
//                                    or only a linked course's teacher: the server gives them the results alone)
//   examWorkspacePath / examLinkTab  the page's address `/exams/<id>?tab=<tab>` and back
//   wsTabForStep(action)             the hub's step → the tab where it is done now; null = the step is its own page
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/core/routing/deferred_screens.dart' show deferredExamWorkspace;
import 'package:flutter_education_app/features/exams/exam_all.dart' show AllExam;
import 'package:flutter_education_app/features/exams/hub/hub_logic.dart' show HubAction;
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart' show WsTab;
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart' show examWorkspaceOn;

/// One open workspace, as [openExamWorkspace]'s `reuse` finds it.
abstract interface class OpenExamWorkspace {
  int get openExamId;
  Route<dynamic>? get openRoute;
  Future<void> show(WsTab? tab);
}

/// The workspaces on the stack, oldest first (each page adds and removes itself).
final List<OpenExamWorkspace> openExamWorkspaces = [];

/// The address of exam [examId]'s page under `/app/`.
String examWorkspacePath(int examId, {WsTab? tab, int? round}) {
  final q = [if (tab != null) 'tab=${tab.name}', if (round != null) 'round=$round'].join('&');
  return '/exams/$examId${q.isEmpty ? '' : '?$q'}';
}

/// The tab an address of [examWorkspacePath] names; null = the stage's own.
WsTab? examLinkTab(String? name) => WsTab.values.asNameMap()[Uri.tryParse(name ?? '')?.queryParameters['tab']];

/// The round it names; null = the current one.
int? examLinkRound(String? name) => int.tryParse(Uri.tryParse(name ?? '')?.queryParameters['round'] ?? '');

Route<void> examWorkspaceRoute({required int examId, AllExam? row, String? course, WsTab? tab, int? round}) => MaterialPageRoute<void>(
    settings: RouteSettings(name: examWorkspacePath(examId, tab: tab, round: round)),
    builder: (_) => deferredExamWorkspace(examId: examId, row: row, course: course, tab: tab, round: round));

Future<void> openExamWorkspace(BuildContext context, {required int examId, AllExam? row, String? course, WsTab? tab, int? round, bool reuse = false}) async {
  final nav = Navigator.of(context);
  if (reuse) {
    for (final w in openExamWorkspaces.reversed) {
      final route = w.openRoute;
      if (w.openExamId != examId || route == null || route.navigator != nav) continue;
      nav.popUntil((r) => r == route || r.isFirst);
      return w.show(tab);
    }
  }
  await nav.push<void>(examWorkspaceRoute(examId: examId, row: row, course: course, tab: tab, round: round));
}

/// May this person open [e] as a workspace?
bool examWorkspaceFor(AllExam e) => examWorkspaceOn() && e.canManage;

Future<bool> openExamInWorkspace(BuildContext context, AllExam e, {String? course, WsTab? tab}) async {
  if (!examWorkspaceFor(e)) return false;
  await openExamWorkspace(context, examId: e.id, row: e, course: course, tab: tab);
  return true;
}

WsTab? wsTabForStep(HubAction a) => switch (a) {
      HubAction.edit || HubAction.publish => WsTab.questions,
      HubAction.deliver => WsTab.students,
      HubAction.correct => WsTab.grading,
      HubAction.results || HubAction.getResult || HubAction.addDegrees || HubAction.sendKey => WsTab.results,
      _ => null,
    };
