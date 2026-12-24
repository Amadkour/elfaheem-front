// What the results tab and the workspace's frame do with the results (exams redesign P6): one function per flow, so the
// now card, the tab and the ⋯ menu never open the same flow two ways.
//
//   openResultsSheet(context, ws, sheet)   the frame's dispatcher for P6's `WsSheet` values: publishResults, sendKey,
//                                          withdrawKey, reopen, export. true = it was one of them
//   ResultsNowCard(ws)                     the now card of the results stage: «انشر النتائج» (opens PublishResultsSheet)
//                                          and «أرسل نموذج الإجابة» beside it (T07). The frame shows it in place
//                                          of the plain card while `ws.stage == ExamStage.results`
//   publishResults / unpublishResults / exportResults / openResultsStudio   the flows themselves
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show loadDeferredShown;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/export_hub/export_flow.dart' deferred as export_flow;
import 'package:flutter_education_app/design/export_layout/layout_page.dart' deferred as export_layout;
import 'package:flutter_education_app/features/admin/admin_common.dart' show asMap;
import 'package:flutter_education_app/features/exams/exam_answer_key.dart' show ExamAnswerKeyApi;
import 'package:flutter_education_app/features/exams/exam_answer_key_send_sheet.dart' show runKeyWithdraw;
import 'package:flutter_education_app/features/exams/exam_grading.dart' show PublishOutcome, ReviewPending;
import 'package:flutter_education_app/features/exams/exam_grading_widgets.dart' show PublishBlockedSheet, PublishChoice;
import 'package:flutter_education_app/features/exams/hub/result/exam_result_data.dart';
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart' show SharedCourse;
import 'package:flutter_education_app/features/exams/workspace/sheets/key_send_sheet.dart';
import 'package:flutter_education_app/features/exams/workspace/sheets/reopen_sheet.dart';
import 'package:flutter_education_app/features/exams/workspace/sheets/ws_sheet_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/results_data.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';

/// Publishes the current round's results (or an earlier [round]'s); true = published. A 409 `review_pending` asks:
/// publish the graded ones, or go and grade ([onReview]).
Future<bool> publishResults(BuildContext context,
    {required int examId, bool notifyParents = false, bool gradedOnly = false, int? round, String? done, ResultsHubApi? api, VoidCallback? onReview}) async {
  final hub = api ?? ResultsHubApi();
  final r = await hub.publish(examId, gradedOnly: gradedOnly, notifyParents: notifyParents, round: round);
  if (!context.mounted) return r.ok;
  final pending = ReviewPending.from(r);
  if (pending != null && !gradedOnly) {
    final pick = await showWsSheet<PublishChoice>(context, (_) => PublishBlockedSheet(pending: pending));
    if (pick == null || !context.mounted) return false;
    if (pick == PublishChoice.publishReviewed) {
      return publishResults(context, examId: examId, notifyParents: notifyParents, gradedOnly: true, round: round, done: done, api: hub, onReview: onReview);
    }
    onReview?.call();
    return false;
  }
  if (!r.ok) {
    showAppNotice(resultErrorText(r), error: true);
    return false;
  }
  showAppNotice(done ?? PublishOutcome.fromJson(r.map).text);
  return true;
}

/// «إلغاء النشر»: students and parents stop seeing the marks at once (asked first). [name] = an earlier round's.
Future<bool> unpublishResults(BuildContext context, {required int examId, int? round, String name = '', ResultsHubApi? api}) async {
  final ok = await appConfirm(context,
      danger: true,
      message: round == null ? xw('xw_p6_unpublish_ask') : xwFill('xw_p6_unpublish_round_ask', {'round': name}),
      confirmLabel: xw('xw_p6_unpublish'));
  if (!ok || !context.mounted) return false;
  final r = await (api ?? ResultsHubApi()).unpublish(examId, round: round);
  showAppNotice(r.ok ? xw('xw_p6_unpublished') : resultErrorText(r), error: !r.ok);
  return r.ok;
}

/// The Export Studio over [board] (current round, or what the archive shows). The student data the server holds
/// (academic ID, section, e-mail, phone, a shared exam's course) is offered among the fields to tick (D-2890).
Future<void> exportResults(BuildContext context, ResultsBoard board, {ResultsHubApi? api, List<SharedCourse> courses = const []}) async {
  final students = await loadResultStudentData(board, api: api, courses: courses);
  if (!context.mounted) return;
  await showAppExportSheet(context, bilingualExport(() => examHubResultsExport(board, students: students)));
}

/// The studio's own page at its Design step (the older flow while `export.layout_v3` is off).
Future<void> openResultsStudio(BuildContext context, AppTableExport export) async {
  export.brandColor ??= (context.colors.primary.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();
  if (!await loadDeferredShown('export_flow', export_flow.loadLibrary)) return;
  if (!await loadDeferredShown('export_layout', export_layout.loadLibrary) || !context.mounted) return;
  if (export_layout.exportLayoutEnabled) {
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => export_layout.ExportLayoutPage(export: export, initialStep: 2)));
  } else {
    await showAppSheet<bool>(context, (_) => export_flow.ExportFlowSheet(export: export, initialStep: 3));
  }
}

/// The publish question: who sees it, and the parents' switch. Pops whether to tell the parents; null = not published.
class PublishResultsSheet extends StatefulWidget {
  const PublishResultsSheet({super.key, required this.title, this.openAnswers = 0, this.gradedOnly = false, this.withKey = false});
  final String title;

  /// Answers still waiting: those students' marks stay hidden until they are graded.
  final int openAnswers;

  /// Publishes the graded ones only, the rest stay hidden.
  final bool gradedOnly;

  /// The exam's results view is `answers_key`: publishing shows the correct answers too, so the question says it.
  final bool withKey;

  @override
  State<PublishResultsSheet> createState() => _PublishResultsSheetState();
}

class _PublishResultsSheetState extends State<PublishResultsSheet> {
  bool _parents = true;

  @override
  Widget build(BuildContext context) => AppSheetContent(
        icon: Icons.campaign_outlined,
        title: xw('xw_act_publish_results'),
        subtitle: widget.title,
        footer: AppButton.hot(
            key: const ValueKey('xw.publish.go'),
            label: xw(widget.gradedOnly ? 'xw_fix_publish_graded' : 'xw_act_publish_results'),
            icon: Icons.send_rounded,
            expand: true,
            onPressed: () => Navigator.of(context).pop(_parents)),
        children: [
          Text(xw(widget.gradedOnly ? 'xw_fix_publish_graded_line' : 'xw_p6_publish_line'), style: AppType.body(context)),
          if (widget.withKey) ...[AppSpace.gapXs, Text(xw('xw_p6_publish_key_line'), style: AppType.body(context))],
          if (widget.openAnswers > 0) ...[
            AppSpace.gapXs,
            Text(xwCount(widget.openAnswers, 'xw_n_answers_waiting'), style: AppType.meta(context)),
          ],
          AppSpace.gapSm,
          AppSwitchTile(title: xw('xw_p6_parents'), value: _parents, onChanged: (v) => setState(() => _parents = v)),
        ],
      );
}

/// Opens [sheet] when it is one of P6's; false = another package's. [gradedOnly]: publish the graded ones now. The
/// export writes [board], else the table the results tab has on screen, else the current round.
Future<bool> openResultsSheet(BuildContext context, ExamWsContext ws, WsSheet sheet,
    {ResultsBoard? board, bool gradedOnly = false, ResultsHubApi? hub, ExamAnswerKeyApi? keys}) async {
  final f = ws.facts;
  void review() => ws.openTab?.call(WsTab.grading);
  switch (sheet) {
    case WsSheet.publishResults:
      final parents = await showWsSheet<bool>(context, (_) => PublishResultsSheet(title: f.title, openAnswers: f.openAnswers, gradedOnly: gradedOnly, withKey: asMap(f.exam.raw['settings'])['results_view'] == 'answers_key'));
      if (parents == null || !context.mounted) return true;
      if (await publishResults(context, examId: f.id, notifyParents: parents, gradedOnly: gradedOnly, api: hub, onReview: review)) await ws.refresh();
    case WsSheet.sendKey:
      final g = ws.guards.canSendKey();
      if (!g.allowed) {
        showAppNotice(g.reason, error: true);
        return true;
      }
      final end = await openKeySend(context,
          examId: f.id, title: f.title, board: board, published: f.resultsVisible, examClosed: f.closed || f.ended(now: ws.now), hub: hub, api: keys);
      if (end == KeySendEnd.sent) await ws.refresh();
      if (end == KeySendEnd.review) review();
    case WsSheet.withdrawKey:
      if (await runKeyWithdraw(context, examId: f.id, api: keys ?? ExamAnswerKeyApi(), all: true)) await ws.refresh();
    case WsSheet.reopen:
      final g = ws.guards.canReopen();
      if (!g.allowed) {
        showAppNotice(g.reason, error: true);
        return true;
      }
      await openExamReopen(context, facts: f, onChanged: ws.refresh, now: ws.now);
    case WsSheet.export:
      try {
        final b = board ?? await ResultsOnScreen.of(f.id) ?? (await ResultsLoader(f.id, api: hub).load()).board();
        if (context.mounted) await exportResults(context, b, api: hub);
      } on ResultsFailure catch (e) {
        showAppNotice(e.message, error: true);
      }
    default:
      return false;
  }
  return true;
}

/// See the header. Publishing goes through the sheet, which says what will happen and asks about the parents.
class ResultsNowCard extends StatelessWidget {
  const ResultsNowCard({super.key, required this.ws});
  final ExamWsContext ws;

  @override
  Widget build(BuildContext context) {
    final primary = examPrimary(ws.facts, now: ws.now), secondary = examSecondary(ws.facts, now: ws.now);
    WsSheet sheetOf(WsAction a) => switch (a) {
          WsAction.publishResults => WsSheet.publishResults,
          WsAction.reopen => WsSheet.reopen,
          WsAction.export => WsSheet.export,
          _ => WsSheet.sendKey,
        };
    Guard guardOf(WsAction a) => switch (a) {
          WsAction.publishResults => ws.guards.canPublish(gradedOnly: ws.facts.openAnswers > 0),
          WsAction.sendKey => ws.guards.canSendKey(),
          WsAction.reopen => ws.guards.canReopen(),
          _ => const Guard.ok(),
        };
    return ExamNowCard(
      title: examNowText(ws.facts, now: ws.now),
      primaryLabel: primary == null ? null : wsActionLabel(primary),
      primaryIcon: primary == null ? null : (primary == WsAction.publishResults ? Icons.send_rounded : wsActionIcon(primary)),
      onPrimary: primary == null ? null : () => ws.openSheet(sheetOf(primary)),
      primaryGuard: primary == null ? null : guardOf(primary),
      secondaryLabel: secondary == null ? null : wsActionLabel(secondary),
      secondaryIcon: secondary == null ? null : wsActionIcon(secondary),
      onSecondary: secondary == null ? null : () => ws.openSheet(sheetOf(secondary)),
      secondaryGuard: secondary == null ? null : guardOf(secondary),
      extra: primary == WsAction.publishResults && secondary == WsAction.sendKey ? Text(xw('xw_p6_key_publishes_line'), style: AppType.meta(context)) : null,
    );
  }
}
