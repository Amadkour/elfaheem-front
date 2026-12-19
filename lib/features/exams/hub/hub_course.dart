// lib/features/exams/hub/hub_course.dart
//
// The Exam Hub's decisions for ONE course (the teacher's course page, Tea1Course "الاختبارات"): the course's exams from
// the hub's one list call (`GET /api/v1/exam/exams/mine?course_ids=<id>[&org_ids=<org>]`), each with the hub's one
// sentence and ONE next step (`hub_logic.dart`), and [runHubStep], which runs that step the way the hub does (the
// editor, send / publish, print, grade, results, grades). Everything else stays in the hub ("مركز الاختبارات").
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asMapList, t;
import 'package:flutter_education_app/features/exams/exam_all.dart';
import 'package:flutter_education_app/features/exams/exam_authoring.dart';
import 'package:flutter_education_app/features/exams/exam_authoring_screen.dart' show ExamEditorScreen;
import 'package:flutter_education_app/features/exams/exam_preview_screen.dart' show openExamPreview;
import 'package:flutter_education_app/features/exams/exam_paper_sheet.dart' show openExamPaper;
import 'package:flutter_education_app/features/exams/exam_results_screen.dart';
import 'package:flutter_education_app/features/exams/exam_run_control.dart' show ExamRunInfo, runExamResume, runExamStop;
import 'package:flutter_education_app/features/exams/hub/correct/exam_correct_flow.dart' show openExamCorrection;
import 'package:flutter_education_app/features/exams/hub/deliver/exam_deliver_screen.dart' show openExamDeliver;
import 'package:flutter_education_app/features/exams/hub/grade/essay_run_screen.dart' show openEssayRunScreen;
import 'package:flutter_education_app/features/exams/hub/hub_degrees_import_sheet.dart' show openHubDegreesImport;
import 'package:flutter_education_app/features/exams/hub/exam_hub_screen.dart' show hubReopen, openHubExamSettings;
import 'package:flutter_education_app/features/exams/hub/hub_duplicate.dart';
import 'package:flutter_education_app/features/exams/hub/hub_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_open.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart' show examWorkspaceOn;
import 'package:flutter_education_app/features/exams/hub/hub_widgets.dart' show HubNoDegreesBody, HubNotEndedBody, hubSendKeyGate;
import 'package:flutter_education_app/features/exams/hub/result/exam_get_result_screen.dart' show openExamGetResult;
import 'package:flutter_education_app/features/exams/hub/revision/exam_revision_flow.dart' show openExamRevision;

/// The course's exams (archived ones left out), what needs the teacher first. Null when the list could not be read:
/// the course page then keeps its summary card.
Future<List<AllExam>?> loadCourseExams(int courseId, {int? orgId, ExamAuthoringApi? api}) async {
  final r = await (api ?? ExamAuthoringApi()).myExams(courseIds: [courseId], orgIds: [?orgId]);
  if (!r.ok) return null;
  final exams = [
    for (final x in asMapList(r.map['items']))
      if (AllExam(x) case final e when e.inCourse(courseId) && e.status != 'archived') e,
  ];
  final order = {for (final s in const [HubStage.finished, HubStage.running, HubStage.drafts]) s: s.index};
  exams.sort((a, b) {
    final ua = hubCourseUrgent(a) ? 0 : 1, ub = hubCourseUrgent(b) ? 0 : 1;
    if (ua != ub) return ua.compareTo(ub);
    final sa = order[hubStageOf(a)]!, sb = order[hubStageOf(b)]!;
    if (sa != sb) return sb.compareTo(sa);
    return b.id.compareTo(a.id);
  });
  return exams;
}

/// The teacher owes it now (answers or papers to grade): the row's button is the filled one and it comes first.
bool hubCourseUrgent(AllExam e) => hubStageOf(e) == HubStage.finished && hubMoodOf(e) == HubMood.todo;

/// Runs [a] on [e] as the Exam Hub does; [onDone] after the flow (the page reads its list again).
Future<void> runHubStep(BuildContext context, AllExam e, HubAction a, {String course = '', VoidCallback? onDone}) async {
  final nav = Navigator.of(context);
  Future<void> flow(Future<void> Function() open) async {
    await open();
    onDone?.call();
  }

  // the step is done on the exam's own page now (exams redesign); a linked course's teacher keeps the results page
  final tab = wsTabForStep(a);
  if (tab != null && examWorkspaceFor(e)) return flow(() => openExamWorkspace(context, examId: e.id, row: e, course: course, tab: tab));

  switch (a) {
    case HubAction.edit:
      await flow(() => nav.push(MaterialPageRoute(builder: (_) => ExamEditorScreen(examId: e.id, courseId: e.courseId, orgId: e.orgId))));
    case HubAction.results:
      await flow(() => nav.push(MaterialPageRoute(builder: (_) => ExamResultsScreen(examId: e.id, examTitle: e.displayTitle, courseId: e.courseId))));
    case HubAction.paper:
      await flow(() => openExamPaper(context, examId: e.id, course: course));
    case HubAction.publish:
      await _publish(context, e, onDone);
    case HubAction.deliver:
      await flow(() => openExamDeliver(context, examId: e.id, title: e.displayTitle, courseId: e.courseId, course: course));
    case HubAction.correct:
      if (hubCorrectionOf(e) == HubCorrection.notEnded) {
        final anyway = await showAppSheet<bool>(
            context,
            (ctx) => AppSheetContent(tone: AppTone.warning, icon: Icons.warning_amber_rounded, title: t('لم ينتهِ هذا الاختبار بعد', 'This exam has not ended yet'), children: [
                  HubNotEndedBody(text: hubNotEndedText(e), onWait: () => Navigator.pop(ctx, false), onCorrectAnyway: () => Navigator.pop(ctx, true)),
                ]));
        if (anyway != true || !context.mounted) return;
      }
      if (e.grading?.run == 'essay') return flow(() => openEssayRunScreen(context, examId: e.id));
      await flow(() => openExamCorrection(context, examId: e.id, title: e.displayTitle, courseId: e.courseId));
    case HubAction.getResult:
      await flow(() => openExamGetResult(context, examId: e.id, title: e.displayTitle, courseId: e.courseId, manages: e.canManage));
    case HubAction.addDegrees:
      final pick = await showAppSheet<HubAction>(
          context,
          (ctx) => AppSheetContent(tone: AppTone.warning, icon: Icons.warning_amber_rounded, title: t('لا درجات لهذا الاختبار بعد', 'This exam has no grades yet'), children: [
                HubNoDegreesBody(
                  canImport: hubCanImport(e),
                  importRecommended: hubImportRecommended(e),
                  noCourse: e.courseId == null,
                  onImport: () => Navigator.pop(ctx, HubAction.importDegrees),
                  onCorrect: () => Navigator.pop(ctx, HubAction.correct),
                ),
              ]));
      if (pick != null && context.mounted) await runHubStep(context, e, pick, course: course, onDone: onDone);
    case HubAction.importDegrees:
      if (await openHubDegreesImport(context, examId: e.id, title: e.displayTitle)) onDone?.call();
    case HubAction.revision:
      await flow(() => openExamRevision(context, examId: e.id, courseId: e.courseId, orgId: e.orgId, title: e.displayTitle));
    case HubAction.settings:
      await flow(() => openHubExamSettings(context, e, course: course, onSaved: onDone));
    case HubAction.preview:
      await flow(() => openExamPreview(context, examId: e.id, title: e.displayTitle));
    case HubAction.sendKey:
      if (!await hubSendKeyGate(context, e, onCorrect: () => runHubStep(context, e, HubAction.correct, course: course, onDone: onDone))) return;
      await flow(() => openExamGetResult(context, examId: e.id, title: e.displayTitle, courseId: e.courseId, manages: e.canManage));
    case HubAction.stop:
      await runExamStop(context, ExamRunInfo.fromAllExam(e), onChanged: onDone);
    case HubAction.resume:
      await runExamResume(context, ExamRunInfo.fromAllExam(e), onChanged: onDone);
    case HubAction.reopen:
      await hubReopen(context, e, onDone: onDone);
    case HubAction.duplicate:
      final r = await ExamDuplicateApi().duplicate(e.id);
      final id = duplicatedExamId(r);
      if (id == null) {
        showAppNotice(r.ok ? t('تعذر فتح النسخة', 'The copy could not be opened') : duplicateErrorText(r), error: true);
        if (r.ok) onDone?.call();
        return;
      }
      await flow(() => examWorkspaceOn()
          ? openExamWorkspace(context, examId: id, course: course)
          : nav.push(MaterialPageRoute(builder: (_) => ExamEditorScreen(examId: id, courseId: e.courseId, orgId: e.orgId))));
  }
}

Future<void> _publish(BuildContext context, AllExam e, VoidCallback? onDone) async {
  if (e.questionCount == 0) {
    showAppNotice(t('أضف أسئلة قبل النشر، افتح الاختبار في المحرر', 'Add questions before publishing: open the exam in the editor'), error: true);
    return;
  }
  final online = e.type == AllExamType.online;
  final ok = await appConfirm(context,
      message: online
          ? t('إرسال «${e.displayTitle}» للطلاب؟ يرونه ويمكنهم أداؤه في موعده.', 'Send "${e.displayTitle}" to students? They will see it and can take it when it opens.')
          : t('نشر «${e.displayTitle}»؟ يصبح جاهزاً للطباعة والتسليم.', 'Publish "${e.displayTitle}"? It becomes ready to print and hand out.'),
      confirmLabel: online ? t('أرسل', 'Send') : t('نشر', 'Publish'));
  if (!ok) return;
  final r = await ExamAuthoringApi().lifecycle(e.id, ExamAction.publish);
  showAppNotice(r.ok ? (online ? t('أُرسل الاختبار للطلاب', 'The exam is sent to students') : t('نُشر الاختبار', 'The exam is published')) : authoringError(r),
      error: !r.ok);
  if (r.ok) onDone?.call();
}
