// Exam notices (D-247): the core turns the engine's `exam.notify` into an in-app notification, an FCM push and the live
// event `exam_notice` (LiveEvents.examNotice). A tap lands here through AppNavigator (module `exam_notice`, or a push
// whose data has `type: exam_notice`). Kinds: appeal_created (→ the exam's managers: the appeals queue),
// appeal_decided, results_published and answer_key_sent (D-2785, the model answer → the student: their result), batch_done (scan batch finished) and
// mark_session_done (a grade-review session finished) — those two are hooks the agents who own those screens fill —
// and attempt_locked (module `exam_proctor`, → the exam's managers: the exam hall locked a sitting; opens the exam's
// proctoring list with that attempt's report on top, PROCTOR_PLAN BZ).
import 'dart:async' show unawaited;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_notice.dart' show showAppNotice;
import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMap, t;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart';
import 'package:flutter_education_app/features/exams/exam_insights_screen.dart' show ExamAppealsScreen;
import 'package:flutter_education_app/features/exams/exam_result_screen.dart' show ExamResultScreen;
import 'package:flutter_education_app/features/exams/exam_results_screen.dart' show ExamResultsScreen;
import 'package:flutter_education_app/features/exams/exam_review_screen.dart' show loadExamStudentNames;
import 'package:flutter_education_app/features/exams/proctor/proctor_report_screen.dart' show ProctorAttemptsScreen, ProctorReportScreen;
import 'package:flutter_education_app/features/exams/marks/review/grade_review_entry.dart' show openMarkSessionFromNotice;
import 'package:flutter_education_app/features/exams/paper/scan/omr_batch_notice.dart' as batch_notice;
import 'package:flutter_education_app/features/exams/workspace/proctor/ws_proctor_page.dart' show WsProctorPage, showProctorAttempt;
import 'package:flutter_education_app/features/exams/workspace/ws_open.dart' show examWorkspaceRoute;
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart' show WsTab;
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart' show examWorkspaceOn;

/// What an `exam_notice` (push data, live event fields or a notification target) points at.
class ExamNotice {
  ExamNotice({required this.kind, this.examId, this.attemptId, this.studentId, this.sessionId, this.batchId, this.courseId, this.orgId, this.title = ''});
  final String kind;
  final int? examId;
  final int? attemptId;
  final int? studentId;
  final int? sessionId;
  final int? batchId;
  final int? courseId;
  final int? orgId;
  final String title;

  /// Reads the fields flat or under `data` (the contract nests the ids in `data: {module, …ids}`).
  factory ExamNotice.parse(Map<String, dynamic> raw, {String? module}) {
    final inner = raw['data'] is Map ? asMap(raw['data']) : const <String, dynamic>{};
    dynamic pick(String k) => raw[k] ?? inner[k];
    int? n(String k) {
      final v = pick(k);
      return v == null ? null : int.tryParse('$v');
    }

    final mod = '${module ?? pick('module') ?? ''}';
    final kind = '${pick('kind') ?? ''}'.isNotEmpty
        ? '${pick('kind')}'
        : switch (mod) {
            'exam_appeal' || 'exam_appeals' => 'appeal',
            'exam_result' || 'exam_results' => 'results_published',
            'exam_batch' || 'omr_batch' => 'batch_done',
            'exam_mark_session' || 'mark_session' => 'mark_session_done',
            'exam_proctor' => 'attempt_locked',
            _ => '',
          };
    return ExamNotice(
      kind: kind,
      examId: n('exam_id') ?? n('target_id'),
      attemptId: n('attempt_id'),
      studentId: n('student_id'),
      sessionId: n('session_id'),
      batchId: n('batch_id'),
      courseId: n('course_id'),
      orgId: n('org_id'),
      title: '${pick('exam_title') ?? pick('title') ?? ''}',
    );
  }
}

/// Where a notice leads, as a name the tests can check.
enum ExamNoticeTarget { appeals, studentResult, batchDone, markSession, proctorReport, none }

/// [teacher]: the legacy kind `appeal` (no created / decided) goes to the queue for a manager, the result for a student.
ExamNoticeTarget examNoticeTarget(ExamNotice n, {bool teacher = false}) {
  if (n.examId == null && n.kind != 'mark_session_done') return ExamNoticeTarget.none;
  return switch (n.kind) {
    'appeal_created' => ExamNoticeTarget.appeals,
    'appeal' => teacher ? ExamNoticeTarget.appeals : ExamNoticeTarget.studentResult,
    'appeal_decided' || 'results_published' || 'answer_key_sent' => ExamNoticeTarget.studentResult,
    'batch_done' => ExamNoticeTarget.batchDone,
    'mark_session_done' => ExamNoticeTarget.markSession,
    'attempt_locked' || 'exam_proctor' => ExamNoticeTarget.proctorReport,
    _ => ExamNoticeTarget.none,
  };
}

/// The scan batch finished → the exam's scanned pages, where the batch and its issues list are.
Future<void> examNoticeBatchDone(NavigatorState nav, ExamNotice n) async => examWorkspaceOn()
    ? nav.push(examWorkspaceRoute(examId: n.examId!, tab: WsTab.grading))
    : batch_notice.examNoticeBatchDone(nav.context, {'exam_id': n.examId, 'title': n.title, if (n.batchId != null) 'batch_id': n.batchId});

/// A grade-review session finished → that session's three lists.
Future<void> examNoticeMarkSession(NavigatorState nav, ExamNotice n) async {
  if (n.sessionId != null) return openMarkSessionFromNotice(n.sessionId!);
  if (n.examId != null) return _openResults(nav, n);
  await nav.pushNamed('/notifications');
}

Future<void> _openResults(NavigatorState nav, ExamNotice n) async {
  if (examWorkspaceOn()) {
    await nav.push(examWorkspaceRoute(examId: n.examId!, tab: WsTab.results));
    return;
  }
  await nav.push(MaterialPageRoute(
      settings: const RouteSettings(name: '/exam-results'),
      builder: (_) => ExamResultsScreen(examId: n.examId!, examTitle: n.title.isEmpty ? t('الاختبار', 'Exam') : n.title, courseId: n.courseId)));
}

/// A sitting was locked in the exam hall → the exam's proctoring list, with that attempt's report on top.
Future<void> _openProctor(NavigatorState nav, ExamNotice n) async {
  final title = n.title.isEmpty ? t('الاختبار', 'Exam') : n.title;
  final ws = examWorkspaceOn();
  final list = nav.push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/exam-proctoring'),
      builder: (_) => ws ? WsProctorPage(examId: n.examId!, examTitle: title) : ProctorAttemptsScreen(examId: n.examId!, examTitle: title)));
  if (n.attemptId == null) return list;
  unawaited(list);
  final names = <int, String>{};
  if (n.studentId != null) await loadExamStudentNames(n.examId!, {n.studentId!}, names);
  final name = names[n.studentId] ?? t('الطالب', 'The student');
  if (ws) {
    if (nav.mounted) await showProctorAttempt(nav.context, attemptId: n.attemptId!, name: name);
    return;
  }
  await nav.push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/exam-proctoring-report'),
      builder: (_) => ProctorReportScreen(attemptId: n.attemptId!, studentName: name)));
}

/// The student's result link of the «answer key sent» e-mail (`/exams/<id>/result`): their result pushed on [nav].
/// False when nothing about it is visible yet (held or unpublished), and nothing was pushed.
Future<bool> openStudentResultLink(NavigatorState nav, int examId, {int? attemptId, ExamEngineApi? api}) =>
    _openStudentResult(nav, ExamNotice(kind: 'answer_key_sent', examId: examId, attemptId: attemptId), api ?? ExamEngineApi());

/// The student's own result: by attempt when the notice names it, else the exam in their list (its latest result).
/// False when there is nothing visible to open.
Future<bool> _openStudentResult(NavigatorState nav, ExamNotice n, ExamEngineApi api) async {
  Map<String, dynamic>? result;
  var title = n.title;
  if (n.attemptId != null) {
    final r = await api.result(n.attemptId!);
    if (r.ok) result = r.map;
  }
  if (result == null) {
    // neither a course nor an organization is named in a link or a push: ask for the one exam
    final r = await api.studentExams(courseId: n.courseId, orgId: n.orgId, examId: n.courseId == null && n.orgId == null ? n.examId : null);
    final list = r.ok ? (r.map['items'] ?? r.map['value'] ?? r.map['exams']) : null;
    for (final e in list is List ? list : const []) {
      if (e is Map && asInt(e['id']) == n.examId && e['results'] is List && (e['results'] as List).isNotEmpty) {
        result = asMap((e['results'] as List).last);
        if (title.isEmpty) title = '${e['title'] ?? ''}';
        break;
      }
    }
  }
  if (result == null) return false; // nothing visible (held or unpublished): stay where the tap came from
  await nav.push(MaterialPageRoute(
      settings: const RouteSettings(name: '/exam-result'), builder: (_) => ExamResultScreen(result: result!, examTitle: title.isEmpty ? t('نتيجة الاختبار', 'Exam result') : title)));
  return true;
}

/// Opens the screen a notice points at. Returns false when it names nothing this app can open (the caller falls back).
Future<bool> openExamNotice(NavigatorState nav, ExamNotice n, {bool teacher = false, ExamEngineApi? api}) async {
  switch (examNoticeTarget(n, teacher: teacher)) {
    case ExamNoticeTarget.appeals when examWorkspaceOn():
      await nav.push(examWorkspaceRoute(examId: n.examId!, tab: WsTab.grading));
    case ExamNoticeTarget.appeals:
      await nav.push(MaterialPageRoute(
          settings: const RouteSettings(name: '/exam-appeals'),
          builder: (_) => ExamAppealsScreen(examId: n.examId!, examTitle: n.title.isEmpty ? t('الاختبار', 'Exam') : n.title)));
    case ExamNoticeTarget.studentResult:
      if (!await _openStudentResult(nav, n, api ?? ExamEngineApi())) showAppNotice(t('النتيجة ما طلعت للحين', 'The result is not out yet'));
    case ExamNoticeTarget.batchDone:
      await examNoticeBatchDone(nav, n);
    case ExamNoticeTarget.markSession:
      await examNoticeMarkSession(nav, n);
    case ExamNoticeTarget.proctorReport:
      if (AppConfig.disableList.contains('exam.proctor.report')) return false;
      await _openProctor(nav, n);
    case ExamNoticeTarget.none:
      return false;
  }
  return true;
}
