// student_exam_quiz_screen.dart: the sitting of a course exam (the older exams), in the design of the Exam Engine's
// sitting (Stu2Exams?screen=take) and from the same parts. The state, the timer, the answers and the submit all live in
// StudentExamProvider; this page only draws them.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/app_keyboard.dart' show EnterSubmits;
import 'package:flutter_education_app/design/app_shell_nav.dart' show AppShellNav;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/exam_page_width.dart';
import 'package:flutter_education_app/features/exams/exam_taking.dart' show PaperQuestion, PaperSection;
import 'package:flutter_education_app/features/exams/exam_taking_screen.dart'
    show ExamNavBar, ExamProgressBar, ExamQuestionCard, ExamQuestionSwap, ExamSubmitSheet, ExamTimerChip, closeExamSheets;
import 'package:flutter_education_app/features/exams/legacy/exam_model.dart';
import 'package:flutter_education_app/features/exams/legacy/student/exam_tr.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_provider.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_result_screen.dart';
import 'package:flutter_education_app/features/exams/stu_exam_parts.dart' show ExamQuestionPanel, showExamQuestionGrid;
import 'package:flutter_education_app/features/exams/stu_exam_sit.dart' show ExamSitBar;
import 'package:flutter_education_app/features/rag/app_assistant.dart' show AppAssistant;
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:provider/provider.dart';

/// A question of an older exam as the sitting's parts take it: one choice (its id is its own text, what the server is
/// sent) or a written answer.
PaperQuestion legacyPaperQuestion(Question q, int index, String? answer) => PaperQuestion(
      questionId: q.id,
      type: q.options.isEmpty ? 'short_answer' : 'mcq_single',
      points: q.marks,
      body: {
        'prompt': q.title,
        'options': [for (final o in q.options) {'id': o, 'text': o}],
      },
      answer: answer == null ? null : {q.options.isEmpty ? 'text' : 'option': answer},
      sectionIndex: 0,
      index: index,
    );

class StudentExamQuizScreen extends StatefulWidget {
  const StudentExamQuizScreen({super.key});

  @override
  State<StudentExamQuizScreen> createState() => _StudentExamQuizScreenState();
}

class _StudentExamQuizScreenState extends State<StudentExamQuizScreen> {
  // Guards against pushing the result screen more than once.
  bool _navigatedToResult = false;

  /// Which way the last move went (the question's entrance).
  bool _forward = true;

  static final PaperSection _section = PaperSection(sectionId: 0, title: '', mode: 'online', navigation: 'free', questions: const []);

  @override
  void initState() {
    super.initState();
    AppAssistant.hide(); // full screen, like the Exam Engine's sitting: the bubble sat on the Next button
  }

  @override
  void dispose() {
    AppAssistant.release();
    super.dispose();
  }

  Future<bool> _confirmSubmit(BuildContext context) async {
    final prov = context.read<StudentExamProvider>();
    final s = prov.session!;
    final ok = await showAppSheet<bool>(
      context,
      (_) => ExamSubmitSheet(
        answered: s.answeredCount,
        left: s.questions.length - s.answeredCount,
        firstLeft: [for (var i = 0; i < s.questions.length; i++) if (!s.answers.containsKey(i)) i + 1].firstOrNull,
        remainingSeconds: prov.secondsLeft,
        saved: prov.reviewFlagsEnabled ? s.questions.where((q) => prov.isReviewFlagged(q.id)).length : 0,
      ),
    );
    return ok == true;
  }

  Future<void> _submit(BuildContext context, StudentExamProvider prov) async {
    final ok = await _confirmSubmit(context);
    if (ok && context.mounted) await prov.submitExam();
  }

  Future<void> _toggleFlag(StudentExamProvider prov, Question q) async {
    final wasFlagged = prov.isReviewFlagged(q.id);
    final err = await prov.toggleReviewFlag(q);
    // a failure reads as an error, not as a quiet confirmation
    showAppNotice(err ?? (wasFlagged ? tx('flag_review_removed') : tx('flag_review_added')), error: err != null);
  }

  void _move(StudentExamProvider prov, int i) {
    final s = prov.session;
    if (s == null) return;
    _forward = i >= s.currentIndex;
    prov.goToQuestion(i);
  }

  @override
  Widget build(BuildContext context) => AppAreaScope(area: AppArea.exam, child: Builder(builder: _buildPage));

  Widget _buildPage(BuildContext context) {
    AppShellNav.markFullScreen(context); // a sitting: no tab bar even when opened inside a tab (D-081)
    final prov = context.watch<StudentExamProvider>();
    final s = prov.session;

    // Session might be null briefly on hot-reload — guard
    if (s == null) return const BasePage(child: AppListSkeleton(items: 4, withAvatar: false));

    // Navigate to the result screen once, right after submitting.
    if (s.submitted && !_navigatedToResult) {
      _navigatedToResult = true;
      final nav = Navigator.of(context);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        // the time ran out under an open sheet: the result replaces the sitting, never the sheet
        closeExamSheets(this.context);
        nav.pushReplacement(
          MaterialPageRoute(
            builder: (_) => ChangeNotifierProvider.value(
              value: prov,
              child: StudentExamResultScreen(
                session: s,
                onExit: () {
                  // Pop the result screen (back to the course / exam list).
                  nav.pop();
                  prov.closeSession();
                },
              ),
            ),
          ),
        );
      });
    }

    final total = s.questions.length;
    final index = s.currentIndex;
    final q = s.currentQuestion;
    final open = !s.submitting && !s.submitted;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _submit(context, prov);
      },
      child: BasePage(
        appBar: ExamSitBar(
          title: s.exam.name,
          actions: [
            // only this pill rebuilds every second
            ValueListenableBuilder<int>(
              valueListenable: prov.secondsLeftNotifier,
              builder: (_, secs, _) => ExamTimerChip(remainingSeconds: secs, timed: true, totalSeconds: (s.exam.duration ?? 60) * 60),
            ),
          ],
        ),
        child: LayoutBuilder(builder: (context, page) {
          final wide = page.maxWidth >= Breakpoints.desktop;
          final ids = [for (final x in s.questions) x.id];
          final answered = {for (var i = 0; i < total; i++) ids[i]: s.answers.containsKey(i)};
          final flagged = {if (prov.reviewFlagsEnabled) for (final id in ids) if (prov.isReviewFlagged(id)) id};
          void jump(int i) => _move(prov, i);
          void openGrid() => showExamQuestionGrid(context,
              answered: answered, questionIds: ids, current: index, onJump: jump, flagged: flagged, onSubmit: open ? () => _submit(context, prov) : null);
          final question = Expanded(
            // Enter in the answer box goes to the next question, never to "Hand in"
            child: EnterSubmits(
              onSubmit: s.isLast ? null : () => jump(index + 1),
              child: ExamQuestionSwap(
                forward: _forward,
                child: ExamQuestionCard(
                  key: ValueKey('lq.$index'), // a new card per question, so the answer box starts from its own answer
                  question: legacyPaperQuestion(q, index, s.answers[index]),
                  number: index + 1,
                  section: _section,
                  enabled: open,
                  onAnswer: (a) {
                    if (q.options.isNotEmpty) HapticFeedback.selectionClick();
                    prov.selectAnswer('${a['option'] ?? a['text'] ?? ''}');
                  },
                  flagged: flagged.contains(q.id),
                  onFlag: prov.reviewFlagsEnabled ? () => prov.flagBusy ? null : _toggleFlag(prov, q) : null,
                ),
              ),
            ),
          );
          final width = wide ? AppWidth.content : AppWidth.reading;
          final progress = ExamProgressBar(
            index: index,
            total: total,
            answered: s.answeredCount,
            locked: false,
            warning: s.submitError,
            pendingSaves: 0,
            answeredFlags: [for (final id in ids) answered[id] == true],
            savedFlags: [for (final id in ids) flagged.contains(id)],
            onOpenGrid: wide ? null : openGrid,
            width: width,
          );
          final nav = ExamNavBar(
            index: index,
            total: total,
            canBack: !s.isFirst,
            submitting: s.submitting,
            onBack: () => jump(index - 1),
            onNext: () => jump(index + 1),
            onJump: jump,
            answered: answered,
            questionIds: ids,
            onSubmit: open ? () => _submit(context, prov) : null,
            showGrid: !wide,
            onGrid: openGrid,
            flagged: flagged,
            width: wide ? AppWidth.full : width,
          );
          if (!wide) return Column(children: [progress, question, nav]);
          return Column(children: [
            progress,
            Expanded(
              child: ExamPageWidth(
                width: AppWidth.content,
                builder: (side) => Padding(
                  padding: EdgeInsets.symmetric(horizontal: side - AppSpace.md),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: Column(children: [question])),
                    Padding(
                      padding: const EdgeInsetsDirectional.only(top: AppSpace.md, end: AppSpace.md),
                      child: SizedBox(
                        width: AppWidth.control - AppTouch.min,
                        child: ExamQuestionPanel(
                          answered: answered,
                          questionIds: ids,
                          current: index,
                          onJump: jump,
                          flagged: flagged,
                          onSubmit: open ? () => _submit(context, prov) : null,
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
            nav,
          ]);
        }),
      ),
    );
  }
}
