// student_exam_result_screen.dart: the result of a course exam (the older exams), drawn by the Exam Engine's result page
// (Stu2Exams?screen=result). Opens right after the submit; "Try again" starts a new attempt while one is left.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/analytics/student/flags/student_flags_screen.dart' show StudentFlagsScreen;
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/exams/exam_result_screen.dart' show ExamResultBody;
import 'package:flutter_education_app/features/exams/legacy/student/exam_tr.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_provider.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_quiz_screen.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:provider/provider.dart';

class StudentExamResultScreen extends StatefulWidget {
  final QuizSession session;
  final VoidCallback onExit;

  const StudentExamResultScreen({
    super.key,
    required this.session,
    required this.onExit,
  });

  @override
  State<StudentExamResultScreen> createState() =>
      _StudentExamResultScreenState();
}

class _StudentExamResultScreenState extends State<StudentExamResultScreen> {
  // Kept so dispose() can reach the provider without a BuildContext.
  late final StudentExamProvider _examProv;
  // True while this screen is replaced by a new attempt (retry): the exam
  // flow is NOT finished then, so the "after exam" hook must not fire.
  bool _retrying = false;

  @override
  void initState() {
    super.initState();
    _examProv = context.read<StudentExamProvider>();
  }

  @override
  void dispose() {
    // Result screen closed (exit button or system back) → exam flow is over.
    if (!_retrying) _examProv.finishFlow();
    super.dispose();
  }

  Future<void> _retry() async {
    final nav = Navigator.of(context);
    final ok = await _examProv.retryExam();
    if (!mounted) return;
    if (!ok) {
      // never a silent tap: why the new attempt did not start
      showAppNotice(_examProv.questionsError ?? tx('exam_load_questions_failed'), error: true);
      return;
    }
    _retrying = true; // new attempt → flow continues
    // retryExam created a fresh session: open the quiz again.
    nav.pushReplacement(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: _examProv,
          child: const StudentExamQuizScreen(),
        ),
      ),
    );
  }

  String? _firstName(BuildContext context) {
    final name = Provider.of<MyAuthProvider?>(context, listen: false)?.currentUser?.name.trim() ?? '';
    return name.isEmpty ? null : name.split(RegExp(r'\s+')).first;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    return BasePage(
      appBar: AppHeader(title: tx('exam_result_title')),
      child: ExamResultBody(
        result: legacyResultMap(s),
        examTitle: s.exam.name,
        firstName: _firstName(context),
        warning: s.submitError == null ? null : tx('exam_result_submit_warning', {'error': s.submitError}),
        notes: [
          t('أجبتَ عن ${s.answeredCount} من ${s.questions.length}', '${s.answeredCount} of ${s.questions.length} answered'),
          if ((s.result?.submissionCount ?? 1) > 1 && s.isCurrentBest) t('أفضل درجة لك', 'Your best mark'),
        ],
        canRetry: s.canRetry,
        onRetry: s.canRetry ? _retry : null,
        onDone: widget.onExit,
        doneLabel: t('العودة إلى الدورة', 'Back to the course'),
        // the questions got wrong wait on the review page while the platform keeps them (read flags)
        onReview: _examProv.flagSettings.allowRead
            ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StudentFlagsScreen(initialTab: 1)))
            : null,
      ),
    );
  }
}

/// The finished [s] in the shape the result page reads. The server's result stands; without it (the request failed) the
/// marks of the answers sent are added up.
Map<String, dynamic> legacyResultMap(QuizSession s) {
  double mark(Map<String, dynamic> r) => (r['marks_obtained'] as num?)?.toDouble() ?? 0;
  final obtained = s.serverResponses.values.fold(0.0, (acc, r) => acc + mark(r));
  final all = s.questions.fold(0.0, (acc, q) => acc + q.marks);
  final percentage = s.result?.percentage ?? (all == 0 ? 0.0 : (obtained / all * 100).clamp(0.0, 100.0));
  final pass = s.exam.passingScore ?? 60;
  final max = s.exam.maxSubmissions;
  return {
    'visible': true,
    'state': 'graded',
    'percentage': percentage,
    'passed': s.result?.passed ?? (percentage >= pass),
    'score': s.result?.marksObtained ?? obtained,
    'max_score': s.result?.totalMarks ?? all,
    'pass_percent': pass,
    if (max != null && max > 0 && s.result != null) ...{'attempt_no': s.result!.submissionCount, 'max_attempts': max},
    'attempt_id': 'legacy.${s.exam.id}.${s.result?.submissionCount ?? 0}',
    if (s.serverResponses.isNotEmpty)
      'answers': [
        for (final (i, q) in s.questions.indexed)
          {
            'question_id': q.id,
            'position': i + 1,
            'type': q.options.isEmpty ? 'short_answer' : 'mcq_single',
            'prompt': q.title,
            'your_answer': s.answers[i] ?? tx('exam_not_answered'),
            // no answer counts as zero; an answer the server did not mark stays open
            'score': s.answers[i] == null
                ? 0.0
                : (s.serverResponses[i]?['marks_obtained'] ?? (s.serverResponses[i]?['is_correct'] == false ? 0.0 : null)),
            'max': q.marks,
          },
      ],
  };
}
