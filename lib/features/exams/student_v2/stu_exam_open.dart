// Opening an exam from a student's list (S01, the course's Exams tab): one way in for both.
//
//   openStudentExamItem   a sitting begun offline on this phone → the sitting (passcode, device check, consent, start)
//                         → the result → or the reason there is nothing to open. True: something was opened, so the
//                         list reloads.
//   checkStudentDevice    the hall's device check ahead of the exam; the server keeps the pass (`device_ready`).
//   ExamPasscodeSheet     the code the teacher gave.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show loadDeferredShown;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMapList, t;
import 'package:flutter_education_app/features/exams/exam_result_screen.dart' deferred as exam_result;
import 'package:flutter_education_app/features/exams/exam_taking.dart' show examStartBlockText;
import 'package:flutter_education_app/features/exams/exam_taking_screen.dart' deferred as exam_taking;
import 'package:flutter_education_app/features/exams/offline/offline_exam_screen.dart' show offlineSittingFor, openOfflineExam;
import 'package:flutter_education_app/features/exams/offline/offline_exam_service.dart' show OfflineExamStore, offlineExamsSupported;
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart' show ProctorBrief;

import 'stu_device_check.dart' deferred as device_check;
import 'stu_exams_logic.dart';

/// Opens [exam] (a raw item of `/student/exams`). [result]: its result page even when a new attempt could start (the
/// result card; the page's own button starts the attempt).
Future<bool> openStudentExamItem(BuildContext context, Map<String, dynamic> exam, {bool result = false}) async {
  final results = asMapList(exam['results']);
  if (exam['offline'] == true && !result) {
    final begun = await offlineSittingFor(asInt(exam['id'])); // begun offline on this phone: continue there
    if (!context.mounted) return false;
    if (begun != null) {
      await openOfflineExam(context, begun);
      return true;
    }
  }
  final canSit = exam['paper_only'] != true && (engineExamStartable(exam) || exam['open_attempt_id'] != null);
  if (canSit && !(result && results.isNotEmpty)) {
    String? passcode;
    if (exam['has_passcode'] == true && exam['open_attempt_id'] == null) {
      passcode = await showAppSheet<String>(context, (_) => const ExamPasscodeSheet());
      if (passcode == null || !context.mounted) return false;
    }
    if (!await loadDeferredShown('exam_taking', exam_taking.loadLibrary) || !context.mounted) return false;
    await exam_taking.openEngineExam(context, exam, passcode: passcode, onUnreachable: () => _openSaved(context, exam));
    return true;
  }
  if (results.isNotEmpty) {
    if (!await loadDeferredShown('exam_result', exam_result.loadLibrary) || !context.mounted) return false;
    final again = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (ctx) => exam_result.ExamResultScreen(
          result: results.last,
          examTitle: '${exam['title'] ?? ''}',
          onRetry: canSit ? () => Navigator.pop(ctx, true) : null,
        ),
      ),
    );
    if (again == true && context.mounted) await openStudentExamItem(context, exam);
    return true;
  }
  // nothing to open yet: say why (when it opens, no attempt left, ended), never a silent tap
  showAppNotice(examStartBlockText(exam) ?? t('هذا الاختبار مو متاح الحين', 'This exam is not available now'));
  return false;
}

/// The start did not reach the server: the copy kept on this phone, if there is one. An attempt already open online is
/// never sat a second time offline.
Future<bool> _openSaved(BuildContext context, Map<String, dynamic> exam) async {
  if (!offlineExamsSupported || exam['offline'] != true || exam['open_attempt_id'] != null) return false;
  final saved = await OfflineExamStore.instance.latestPackage(asInt(exam['id']));
  if (saved == null || !context.mounted) return false;
  await openOfflineExam(context, saved);
  return true;
}

/// True: the check passed.
Future<bool> checkStudentDevice(BuildContext context, {required int examId, required ProctorBrief brief}) async {
  if (!await loadDeferredShown('exam_device_check', device_check.loadLibrary) || !context.mounted) return false;
  return device_check.runStudentDeviceCheck(context, examId: examId, brief: brief);
}

/// The code the teacher gave for a protected exam. Pops the code, or null when it is closed.
class ExamPasscodeSheet extends StatefulWidget {
  const ExamPasscodeSheet({super.key});

  @override
  State<ExamPasscodeSheet> createState() => _ExamPasscodeSheetState();
}

class _ExamPasscodeSheetState extends State<ExamPasscodeSheet> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _done() {
    final v = _code.text.trim();
    if (v.isNotEmpty) Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) => AppSheetContent(title: t('رمز الدخول', 'Passcode'), children: [
        AppField(
          key: const ValueKey('exam.passcode'),
          controller: _code,
          autofocus: true,
          obscureText: true,
          label: t('اكتب الرمز اللي عطاك إياه المعلم', 'Enter the code your teacher gave'),
          onSubmitted: (_) => _done(),
        ),
        AppSpace.gapMd,
        ListenableBuilder(
          listenable: _code,
          builder: (_, _) => AppButton.primary(
              key: const ValueKey('exam.passcode.ok'), label: t('كمّل', 'Continue'), expand: true, onPressed: _code.text.trim().isEmpty ? null : _done),
        ),
      ]);
}
