// What a tap on the header, the now card or ⋯ does (exams redesign P3). One function, so an action never opens two ways.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show ExamAction, ExamAuthoringApi, authoringError;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show ExamEngineApi, engineCall;
import 'package:flutter_education_app/features/exams/exam_paper_sheet.dart' show openExamPaper;
import 'package:flutter_education_app/features/exams/hub/hub_duplicate.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/ws_page.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/questions/questions_actions.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';

/// Where this exam opens for a student (the app's own address, under `/app/`).
String wsExamLink(int examId) => '${Uri.parse(AppConfig.baseUrl).origin}/app/exams/$examId';

/// The guard of an action the now card or ⋯ offers; null = nothing on the server refuses it.
Guard? wsActionGuard(WsAction a, ExamWsGuards g) => switch (a) {
      WsAction.publishResults => g.canPublish(),
      WsAction.sendKey => g.canSendKey(),
      WsAction.reopen => g.canReopen(),
      WsAction.resume => g.canResume(),
      WsAction.delete => g.canDelete(),
      WsAction.end => g.canEnd(),
      // the server archives a closed exam only; one whose window is over is closed on the way (`_archive`)
      WsAction.archive => g.f.closed || (g.f.published && g.f.ended(now: g.now) && !g.f.paused) ? const Guard.ok() : Guard.fromCode('exam_published'),
      _ => null,
    };

Future<void> runWsAction(BuildContext context, ExamWsContext ws, WsAction a) async {
  // refused only because the exam is still open: offer to end it (its own confirm), then the page reads it again
  final guard = wsActionGuard(a, ws.guards);
  if (guard != null && !guard.allowed && guard.fix == WsFix.endExam) return ws.openSheet(WsSheet.end);
  switch (a) {
    case WsAction.addQuestions:
      ws.openTab?.call(WsTab.questions);
      await WsQuestionActions(ws).addNew(context);
    case WsAction.publish || WsAction.preparePrint:
      await ws.openSheet(WsSheet.publish);
    case WsAction.preview:
      await ws.openSheet(WsSheet.preview);
    case WsAction.copyLink:
      await Clipboard.setData(ClipboardData(text: wsExamLink(ws.examId)));
      showAppNotice(xw('xw_link_copied'));
    case WsAction.print:
      await ws.openSheet(WsSheet.print);
    case WsAction.printPaper:
      await openExamPaper(context, examId: ws.examId, course: ws.course ?? '');
    case WsAction.scanPapers:
      await ws.openSheet(WsSheet.scan);
    case WsAction.reviewAnswers:
      ws.openTab?.call(WsTab.grading);
    case WsAction.resume:
      await ws.openSheet(WsSheet.resume);
    case WsAction.publishResults:
      await ws.openSheet(WsSheet.publishResults);
    case WsAction.sendKey:
      await ws.openSheet(WsSheet.sendKey);
    case WsAction.reopen:
      await ws.openSheet(WsSheet.reopen);
    case WsAction.export:
      await ws.openSheet(WsSheet.export);
    case WsAction.duplicate:
      await _duplicate(context, ws);
    case WsAction.end:
      await ws.openSheet(WsSheet.end);
    case WsAction.archive:
      await _archive(context, ws);
    case WsAction.delete:
      await _delete(context, ws);
  }
}

Future<void> _duplicate(BuildContext context, ExamWsContext ws) async {
  final r = await ExamDuplicateApi().duplicate(ws.examId);
  final id = duplicatedExamId(r);
  if (id == null) {
    showAppNotice(r.ok ? xw('xw_copy_failed') : duplicateErrorText(r), error: true);
    return;
  }
  showAppNotice(xw('xw_copied'));
  if (context.mounted) await openExamWorkspace(context, examId: id, course: ws.course);
}

Future<void> _archive(BuildContext context, ExamWsContext ws) async {
  final ok = await appConfirm(context, message: xw('xw_archive_ask'), confirmLabel: xw('xw_act_archive'));
  if (!ok) return;
  if (!ws.facts.closed) {
    final c = await ExamAuthoringApi().lifecycle(ws.examId, ExamAction.close);
    if (!c.ok) {
      showAppNotice(Guard.fromCode(c.code)?.reason ?? authoringError(c), error: true);
      return ws.refresh();
    }
  }
  final r = await engineCall(() => ApiClient().post('${ExamEngineApi.base}/exams/${ws.examId}/archive'));
  showAppNotice(r.ok ? xw('xw_archived') : Guard.fromCode(r.code)?.reason ?? authoringError(r), error: !r.ok);
  await ws.refresh();
}

Future<void> _delete(BuildContext context, ExamWsContext ws) async {
  final ok = await appConfirm(context, message: xwFill('xw_delete_ask', {'title': ws.facts.title}), confirmLabel: xw('xw_act_delete'), danger: true);
  if (!ok) return;
  final r = await engineCall(() => ApiClient().delete('${ExamEngineApi.base}/exams/${ws.examId}'));
  if (!r.ok) {
    showAppNotice(Guard.fromCode(r.code)?.reason ?? authoringError(r), error: true);
    return ws.refresh();
  }
  showAppNotice(xw('xw_deleted'));
  if (context.mounted) await Navigator.of(context).maybePop();
}
