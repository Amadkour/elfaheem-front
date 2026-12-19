// What the results tab and the workspace's frame do with the results (exams redesign P6): one function per flow, so the
// now card, the tab and the ⋯ menu never open the same flow two ways.
//
//   openResultsSheet(context, ws, sheet)   the frame's dispatcher for P6's `WsSheet` values: publishResults, sendKey,
//                                          withdrawKey, reopen, export. true = it was one of them
//   ResultsNowCard(ws)                     the now card of the results stage: «انشر النتائج» with «أبلِغ أولياء الأمور
//                                          أيضًا», and «أرسل نموذج الإجابة» beside it (T07). The frame shows it in place
//                                          of the plain card while `ws.stage == ExamStage.results`
//   publishResults / unpublishResults / exportResults / openResultsStudio   the flows themselves
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show loadDeferredShown;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/export_hub/export_flow.dart' deferred as export_flow;
import 'package:flutter_education_app/design/export_layout/layout_page.dart' deferred as export_layout;
import 'package:flutter_education_app/features/exams/exam_answer_key.dart' show ExamAnswerKeyApi;
import 'package:flutter_education_app/features/exams/exam_answer_key_send_sheet.dart' show runKeyWithdraw;
import 'package:flutter_education_app/features/exams/exam_grading.dart' show PublishOutcome, ReviewPending;
import 'package:flutter_education_app/features/exams/exam_grading_widgets.dart' show PublishBlockedSheet, PublishChoice;
import 'package:flutter_education_app/features/exams/hub/result/exam_result_data.dart';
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

/// The Export Studio over [board] (current round, or what the archive shows).
Future<void> exportResults(BuildContext context, ResultsBoard board) =>
    showAppExportSheet(context, bilingualExport(() => examHubResultsExport(board)));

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

/// The publish question from a menu: who sees it, and the parents' switch.
class PublishResultsSheet extends StatefulWidget {
  const PublishResultsSheet({super.key, required this.title, this.openAnswers = 0});
  final String title;

  /// Answers still waiting: those students' marks stay hidden until they are graded.
  final int openAnswers;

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
            label: xw('xw_act_publish_results'),
            icon: Icons.send_rounded,
            expand: true,
            onPressed: () => Navigator.of(context).pop(_parents)),
        children: [
          Text(xw('xw_p6_publish_line'), style: AppType.body(context)),
          if (widget.openAnswers > 0) ...[
            AppSpace.gapXs,
            Text(xwCount(widget.openAnswers, 'xw_n_answers_waiting'), style: AppType.meta(context)),
          ],
          AppSpace.gapSm,
          AppSwitchTile(title: xw('xw_p6_parents'), value: _parents, onChanged: (v) => setState(() => _parents = v)),
        ],
      );
}

/// Opens [sheet] when it is one of P6's; false = another package's.
Future<bool> openResultsSheet(BuildContext context, ExamWsContext ws, WsSheet sheet, {ResultsBoard? board, ResultsHubApi? hub, ExamAnswerKeyApi? keys}) async {
  final f = ws.facts;
  void review() => ws.openTab?.call(WsTab.grading);
  switch (sheet) {
    case WsSheet.publishResults:
      final parents = await showWsSheet<bool>(context, (_) => PublishResultsSheet(title: f.title, openAnswers: f.openAnswers));
      if (parents == null || !context.mounted) return true;
      if (await publishResults(context, examId: f.id, notifyParents: parents, api: hub, onReview: review)) await ws.refresh();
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
        final b = board ?? (await ResultsLoader(f.id, api: hub).load()).board();
        if (context.mounted) await exportResults(context, b);
      } on ResultsFailure catch (e) {
        showAppNotice(e.message, error: true);
      }
    default:
      return false;
  }
  return true;
}

/// See the header.
class ResultsNowCard extends StatefulWidget {
  const ResultsNowCard({super.key, required this.ws, this.hub});
  final ExamWsContext ws;
  final ResultsHubApi? hub;

  @override
  State<ResultsNowCard> createState() => _ResultsNowCardState();
}

class _ResultsNowCardState extends State<ResultsNowCard> {
  bool _parents = true, _busy = false;

  Future<void> _publish() async {
    final ws = widget.ws;
    setState(() => _busy = true);
    final done = await publishResults(context,
        examId: ws.examId, notifyParents: _parents, api: widget.hub, onReview: () => ws.openTab?.call(WsTab.grading));
    if (mounted) setState(() => _busy = false);
    if (done) await ws.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final ws = widget.ws;
    final primary = examPrimary(ws.facts, now: ws.now), secondary = examSecondary(ws.facts, now: ws.now);
    final publish = primary == WsAction.publishResults;
    WsSheet sheetOf(WsAction a) => switch (a) { WsAction.reopen => WsSheet.reopen, WsAction.export => WsSheet.export, _ => WsSheet.sendKey };
    Guard guardOf(WsAction a) => switch (a) {
          WsAction.publishResults => ws.guards.canPublish(gradedOnly: ws.facts.openAnswers > 0),
          WsAction.sendKey => ws.guards.canSendKey(),
          WsAction.reopen => ws.guards.canReopen(),
          _ => const Guard.ok(),
        };
    return ExamNowCard(
      title: examNowText(ws.facts, now: ws.now),
      primaryLabel: primary == null ? null : wsActionLabel(primary),
      primaryIcon: publish ? Icons.send_rounded : (primary == null ? null : wsActionIcon(primary)),
      onPrimary: primary == null ? null : (publish ? _publish : () => ws.openSheet(sheetOf(primary))),
      primaryGuard: primary == null ? null : guardOf(primary),
      secondaryLabel: secondary == null ? null : wsActionLabel(secondary),
      secondaryIcon: secondary == null ? null : wsActionIcon(secondary),
      onSecondary: secondary == null ? null : () => ws.openSheet(sheetOf(secondary)),
      secondaryGuard: secondary == null ? null : guardOf(secondary),
      busy: _busy,
      extra: !publish
          ? null
          : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                AppSwitch(
                    key: const ValueKey('xw.now.parents'),
                    value: _parents,
                    semanticLabel: xw('xw_p6_parents'),
                    onChanged: _busy ? null : (v) => setState(() => _parents = v)),
                AppSpace.gapXs,
                Flexible(child: Text(xw('xw_p6_parents'), style: AppType.body(context))),
              ]),
              if (secondary == WsAction.sendKey) Text(xw('xw_p6_key_publishes_line'), style: AppType.meta(context)),
            ]),
    );
  }
}
