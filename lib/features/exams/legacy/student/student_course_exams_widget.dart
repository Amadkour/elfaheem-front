import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:provider/provider.dart';

import 'package:flutter_education_app/features/profile/passcode/passcode_screen.dart';
import 'package:flutter_education_app/features/exams/legacy/student/exam_tr.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_api.dart';
import 'package:flutter_education_app/features/exams/engine_exams_section.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show loadDeferredShown;
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_detail_screen.dart' deferred as exam_detail;
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_list_screen.dart' show ScExamStage, StudentExamCard, scExamStageOf;
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_provider.dart';

/// Opens [exam] the same way the course exam list does: passcode sheet first
/// when the exam is protected, otherwise straight to the detail screen.
/// Shared by the exam list tiles and the per-session "Start exam" button.
Future<void> openStudentExam(
    BuildContext context,
    StudentExamProvider prov,
    StudentExamListItem exam,
    Future Function() callback) async {
  // [callback] must run AFTER the result screen is closed. detail → quiz →
  // result all use pushReplacement, so awaiting the first push is NOT enough
  // (it completes when the quiz opens). The result screen fires this hook
  // through StudentExamProvider.finishFlow(); it also covers the passcode
  // path, which has no Navigator.push to await.
  prov.onFlowFinished = () async {
    await callback();
  };

  if (exam.enablePasscode) {
    final unlocked = await PasscodeSheet.show(
      context: context,
      title: tx('exam_passcode_title'),
      hint: tx('exam_passcode_hint'),
      wrongText: tx('exam_passcode_wrong'),
      pinLength: exam.passcode!.length,
      verify: (code) => code == exam.passcode,
    );
    if (!unlocked || !context.mounted) {
      // Sheet dismissed: no flow started, so don't leave a stale hook behind.
      prov.onFlowFinished = null;
      return;
    }
  }

  if (!await loadDeferredShown('student_exam_detail', exam_detail.loadLibrary) || !context.mounted) {
    prov.onFlowFinished = null;
    return;
  }
  await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider.value(
        value: prov,
        child: exam_detail.StudentExamDetailScreen(exam: exam),
      ),
    ),
  );
  // Detail screen closed WITHOUT starting a quiz → no result screen will
  // ever fire the hook, so run it now. (If a quiz was started the session
  // is non-null and the result screen will fire it later.)
  if (prov.session == null && prov.onFlowFinished != null) {
    prov.onFlowFinished = null;
    await callback();
  }
}

/// "Start exam" button for a session card. Renders nothing unless an exam is
/// attached to [sessionId]. Needs a [StudentExamProvider] above it in the tree
/// (the same one the course exam list uses).
class SessionExamButton extends StatefulWidget {
  final int courseId;
  final int sessionId;
  final Future<void> Function() callback;

  /// Renders the button so the host card keeps its own button style.
  final Widget Function(
      BuildContext context, {
      required IconData icon,
      required String label,
      required Color color,
      required VoidCallback? onTap,
      }) builder;

  const SessionExamButton({
    super.key,
    required this.courseId,
    required this.sessionId,
    required this.builder,
    required this.callback,
  });

  @override
  State<SessionExamButton> createState() => _SessionExamButtonState();
}

class _SessionExamButtonState extends State<SessionExamButton> {
  String get _cid => widget.courseId.toString();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final prov = context.read<StudentExamProvider>();
      // Several session cards mount together; only the first one fetches.
      if (!prov.courseExamsLoadedFor(_cid) &&
          !prov.loadingCourseExamsFor(_cid)) {
        prov.loadCourseExams(_cid);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<StudentExamProvider>();
    final exam = prov.examForSession(_cid, widget.sessionId);
    if (exam == null) return const SizedBox.shrink();

    final done = exam.isSubmitted;
    final closed = exam.isFrozen;

    final String label;
    final Color color;
    if (done) {
      label = exam.percentage != null
          ? tx('exam_session_exam_pct',
          {'pct': exam.percentage!.toStringAsFixed(0)})
          : tx('exam_session_exam');
      color = exam.passed == true ? context.colors.success : context.colors.danger;
    } else if (closed) {
      label = tx('exam_closed');
      color = context.colors.textLight;
    } else {
      label = tx('exam_start');
      color = context.colors.primary;
    }

    return widget.builder(
      context,
      icon: done ? Icons.check_circle_rounded : Icons.quiz_rounded,
      label: label,
      color: color,
      onTap: closed
          ? null
          : () => openStudentExam(context, prov, exam, widget.callback),
    );
  }
}

class StudentCourseExamsWidget extends StatefulWidget {
  final Future<void> Function() callback;
  final String courseId;

  const StudentCourseExamsWidget(
      {super.key, required this.callback, required this.courseId});

  @override
  State<StudentCourseExamsWidget> createState() =>
      _StudentCourseExamsWidgetState();
}

class _StudentCourseExamsWidgetState extends State<StudentCourseExamsWidget> {
  int _engineExams = 0;                  // shown by the Exam Engine section above: then no "no exams" line below

  @override
  void initState() {
    super.initState();
    // the page opens on its own: when no session card asked for the list before, it asks itself (it used to wait on
    // its skeleton for ever)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final prov = context.read<StudentExamProvider>();
      if (!prov.courseExamsLoadedFor(widget.courseId) && !prov.loadingCourseExamsFor(widget.courseId)) {
        prov.loadCourseExams(widget.courseId);
      }
    });
  }

  @override
  Widget build(BuildContext context) => AppAreaScope(
        area: AppArea.exam,
        child: AppWidthBox(
          width: AppWidth.content,
          gutters: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // Exam Engine exams of the course (Phase 5, D-018); renders nothing while the engine is not deployed
              EngineExamsSection(
                courseId: int.tryParse(widget.courseId),
                onCount: (n) {
                  if (mounted && n != _engineExams) setState(() => _engineExams = n);
                },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
                child: Builder(builder: _legacy),
              ),
            ]),
          ),
        ),
      );

  Widget _legacy(BuildContext context) {
    final prov = context.watch<StudentExamProvider>();
    final loading = prov.loadingCourseExamsFor(widget.courseId);
    final error = prov.courseExamsErrorFor(widget.courseId);
    final exams = prov.courseExamsFor(widget.courseId);
    final loaded = prov.courseExamsLoadedFor(widget.courseId);

    // Show the skeleton on the very first frame too (before the post-frame
    // load starts) so "no exams yet" never flashes.
    if (loading || (!loaded && error == null)) return const AppLoadingState(items: 3);

    if (error != null) return AppCard(child: AppErrorState(message: error, onRetry: () => prov.loadCourseExams(widget.courseId)));

    if (exams.isEmpty) {
      if (_engineExams > 0) return const SizedBox.shrink();
      return AppCard(child: AppEmpty(icon: Icons.quiz_outlined, title: tx('exam_no_exams_course')));
    }

    final done = exams.where((e) => e.isSubmitted).length;
    final set = AppAreaScope.of(context);
    final firstOngoing = exams.indexWhere((e) => scExamStageOf(e, DateTime.now()) == ScExamStage.open && e.answeredCount > 0);

    return AppCard(
      title: _engineExams > 0 ? t('اختبارات أخرى', 'More exams') : tx('exam_exams'),
      action: Text(appDigits(t('أنهيت $done من ${exams.length}', '$done of ${exams.length} done')), style: AppType.meta(context)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppProgressBar(value: done * 100 / exams.length, color: set.a),
        const SizedBox(height: AppSpace.md),
        for (final (i, exam) in exams.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpace.sm),
          StudentExamCard(
            exam: exam,
            showCourse: false,
            forward: i == firstOngoing,
            onOpen: () => openStudentExam(context, prov, exam, widget.callback),
          ),
        ],
      ]),
    );
  }
}
