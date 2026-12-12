// student_exam_detail_screen.dart: the page before a course exam (the older exams), Stu2Exams?screen=consent: the exam in
// the hero, its figures and the one forward button on the card riding on it, then the best result so far, the countdown
// of an exam that has not opened, and the facts. Retry shows while attempts are left.
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_bidi.dart' show AutoDirText;
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppDeal;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/exams/exam_consent_screen.dart' show ConsentDeck, ConsentFigures;
import 'package:flutter_education_app/features/exams/exam_page_width.dart';
import 'package:flutter_education_app/features/exams/legacy/student/exam_tr.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_api.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_frozen_screen.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_provider.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_quiz_screen.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:provider/provider.dart';

class StudentExamDetailScreen extends StatefulWidget {
  final StudentExamListItem exam;

  const StudentExamDetailScreen({super.key, required this.exam});

  @override
  State<StudentExamDetailScreen> createState() =>
      _StudentExamDetailScreenState();
}

class _StudentExamDetailScreenState extends State<StudentExamDetailScreen> {
  bool _starting = false;
  String? _entryError;

  Future<void> _start() async {
    setState(() {
      _starting = true;
      _entryError = null;
    });
    final prov = context.read<StudentExamProvider>();
    final ok = await prov.startExam(widget.exam);
    if (!mounted) return;
    setState(() => _starting = false);
    if (!ok) {
      setState(() => _entryError =
          prov.questionsError ?? tx('exam_load_questions_failed'));
      return;
    }
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: prov,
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
    final exam = widget.exam;
    if (exam.isFrozen && !exam.isSubmitted) {
      return StudentExamFrozenScreen(
        exam: exam,
        onBack: () => Navigator.pop(context),
      );
    }
    return BasePage(
      appBar: AppHeader(title: t('قبل الاختبار', 'Before the exam')),
      child: ExamDetailBody(
        exam: exam,
        firstName: _firstName(context),
        starting: _starting,
        error: _entryError,
        onStart: _start,
        onBack: () => Navigator.pop(context),
        onOpened: () => setState(() {}), // the countdown reached its end: the start button takes its place
      ),
    );
  }
}

/// The page's body from plain values (the layout harness and the goldens pump it).
class ExamDetailBody extends StatelessWidget {
  const ExamDetailBody({super.key, required this.exam, required this.onStart, this.onBack, this.onOpened, this.firstName, this.starting = false, this.error});

  final StudentExamListItem exam;
  final String? firstName;
  final bool starting;

  /// Why the exam did not start.
  final String? error;
  final VoidCallback onStart;
  final VoidCallback? onBack;

  /// The start time has come while the page is open.
  final VoidCallback? onOpened;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDone = exam.isSubmitted;
    final canRetry = exam.canRetry && isDone;
    final isScheduled = exam.startDate != null && exam.startDate!.isAfter(DateTime.now());
    final limited = exam.maxSubmissions != null && exam.maxSubmissions! > 0;
    final remaining = exam.computedRemainingSubmissions ?? 0;
    final description = exam.description?.trim() ?? '';
    final canStart = !isScheduled && (!isDone || canRetry);
    final course = exam.courseName?.trim() ?? '';

    final hero = AppHero(
      wipe: false,
      kicker: exam.endDate == null ? null : t('يُغلق ${AppTime.dateTime(exam.endDate!)}', 'Closes ${AppTime.dateTime(exam.endDate!)}'),
      kickerPill: true,
      title: exam.name,
      subtitle: course.isEmpty ? null : course,
    );

    final ready = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
          isDone && !canRetry
              ? t('أنهيت هذا الاختبار', 'You finished this exam')
              : isScheduled
                  ? t('لم يبدأ الاختبار بعد', 'The exam has not opened yet')
                  : (firstName == null ? t('هل أنت جاهز؟', 'Ready?') : t('هل أنت جاهز يا $firstName؟', 'Ready, $firstName?')),
          style: AppType.section(context),
        ),
        if (description.isNotEmpty) ...[
          AppSpace.gapXs,
          AutoDirText(description, style: AppType.body(context).copyWith(color: c.textMedium, height: 1.7)),
        ],
        AppSpace.gapMd,
        ConsentFigures(questions: exam.questionCount > 0 ? exam.questionCount : null, minutes: exam.duration, attempts: limited ? exam.maxSubmissions : null),
        if (error != null) ...[
          AppSpace.gapMd,
          AppBanner(icon: Icons.error_outline_rounded, color: c.danger, text: error!),
        ],
        if (canStart) ...[
          AppSpace.gapMd,
          AppBanner(icon: Icons.warning_amber_rounded, color: c.warning, text: tx('exam_start_warning')),
          AppSpace.gapMd,
          AppButton.hot(
            key: const ValueKey('exam.detail.start'),
            label: isDone ? tx('exam_retry') : tx('exam_start_now'),
            icon: isDone ? Icons.replay_rounded : Icons.play_arrow_rounded,
            size: AppButtonSize.lg,
            expand: true,
            busy: starting,
            onPressed: onStart,
          ),
          AppSpace.gapSm,
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.schedule_rounded, size: AppIconSize.sm, color: c.textMedium),
            const SizedBox(width: AppSpace.xxs),
            Flexible(
              child: Text(
                  isDone && limited ? appDigits(countText(remaining, ar1: 'بقيت لك محاولة واحدة', ar2: 'بقيت لك محاولتان', arFew: 'بقيت لك {n} محاولات', arMany: 'بقيت لك {n} محاولة', en1: '1 attempt left', en: '{n} attempts left')) : t('يبدأ الوقت لحظة الضغط', 'Your time starts when you tap'),
                  style: AppType.meta(context)),
            ),
          ]),
        ],
        if (isDone) ...[
          AppSpace.gapMd,
          AppButton.secondary(label: tx('exam_back'), expand: true, onPressed: onBack),
        ],
      ]),
    );

    final facts = <(IconData, String, String, AppTone)>[
      if (exam.passingScore != null) (Icons.star_outline_rounded, tx('exam_passing_score'), appPercent(exam.passingScore!), AppTone.warning),
      if (exam.totalMarks != null) (Icons.grade_outlined, tx('exam_total_marks'), appDigits('${exam.totalMarks!.toInt()}'), AppTone.info),
      if (exam.startDate != null) (Icons.schedule_rounded, tx('exam_start_time'), AppTime.dateTime(exam.startDate!), AppTone.success),
      if (exam.endDate != null)
        (Icons.hourglass_bottom_rounded, tx('exam_deadline'), AppTime.dateTime(exam.endDate!), exam.isDeadlineFrozen ? AppTone.danger : AppTone.warning),
      if (limited) ...[
        (Icons.repeat_rounded, tx('exam_used_attempts'), appDigits(t('${exam.submissionCount} من ${exam.maxSubmissions}', '${exam.submissionCount} of ${exam.maxSubmissions}')), AppTone.brand),
        (Icons.replay_rounded, tx('exam_remaining_attempts'), appDigits('$remaining'), remaining > 0 ? AppTone.success : AppTone.danger),
      ],
    ];

    final cards = <Widget>[
      AppDeal(child: ConsentDeck(child: ready)),
      if (isScheduled && !isDone) ExamCountdownCard(target: exam.startDate!, onDone: onOpened),
      if (isDone) ExamBestScoreCard(exam: exam),
      if (facts.isNotEmpty) AppCard(child: FrozenFacts(rows: facts)),
    ];

    return AppAreaScope(
      area: AppArea.exam,
      child: ExamPageWidth(
        width: AppWidth.form,
        builder: (side) => ListView(padding: const EdgeInsets.only(bottom: AppSpace.xl), children: [
          AppHeroOverlap(
            hero: hero,
            // its own nodes: a page with one button was read (and tapped) as one long button
            body: Semantics(container: true, explicitChildNodes: true, child: Padding(
              padding: EdgeInsets.symmetric(horizontal: side),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (i, w) in cards.indexed) ...[if (i > 0) AppSpace.gapMd, w],
              ]),
            )),
          ),
        ]),
      ),
    );
  }
}

/// The best result so far: the ring, the verdict, the marks, how many were answered and how many times it was handed in.
class ExamBestScoreCard extends StatelessWidget {
  const ExamBestScoreCard({super.key, required this.exam});

  final StudentExamListItem exam;

  @override
  Widget build(BuildContext context) {
    final k = context.colors.kit;
    final ok = exam.passed == true;
    final pct = exam.percentage ?? 0;
    final marks = exam.marksObtained ?? 0, total = exam.totalMarks ?? 0;
    return AppCard(
      title: tx('exam_best_score'),
      child: Row(children: [
        AppProgressRing(value: (pct / 100).clamp(0.0, 1.0), size: 88, stroke: AppSpace.xs, tone: ok ? k.ok : k.warmTone, labelStyle: AppType.bodyStrong(context)),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            AppStatusBadge(label: ok ? t('نجحت', 'Passed') : t('لم تجتز', 'Not passed'), tone: ok ? AppTone.success : AppTone.warning),
            AppStatusBadge(label: appDigits(t('${marks.toStringAsFixed(0)} من ${total.toStringAsFixed(0)}', '${marks.toStringAsFixed(0)} of ${total.toStringAsFixed(0)}'))),
            AppStatusBadge(label: appDigits(t('أجبتَ عن ${exam.answeredCount} من ${exam.questionCount}', '${exam.answeredCount} of ${exam.questionCount} answered'))),
            if (exam.submissionCount > 0) AppStatusBadge(label: appDigits(countText(exam.submissionCount, ar1: 'سُلّم مرة واحدة', ar2: 'سُلّم مرتين', arFew: 'سُلّم {n} مرات', arMany: 'سُلّم {n} مرة', en1: 'Handed in once', en: 'Handed in {n} times'))),
          ]),
        ),
      ]),
    );
  }
}

/// "Starts in 02 : 14 : 09" until [target], then [onDone] once.
class ExamCountdownCard extends StatefulWidget {
  const ExamCountdownCard({super.key, required this.target, this.onDone});

  final DateTime target;
  final VoidCallback? onDone;

  @override
  State<ExamCountdownCard> createState() => _ExamCountdownCardState();
}

class _ExamCountdownCardState extends State<ExamCountdownCard> {
  late final Timer _timer;
  Duration _remaining = Duration.zero;

  @override
  void initState() {
    super.initState();
    _remaining = _left();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  Duration _left() {
    final r = widget.target.difference(DateTime.now());
    return r.isNegative ? Duration.zero : r;
  }

  void _tick() {
    if (!mounted) return;
    setState(() => _remaining = _left());
    if (_remaining == Duration.zero) {
      _timer.cancel();
      widget.onDone?.call();
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tone = context.colors.kit.accent(AppAccent.sun);
    Widget box(int n, String label) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs, vertical: AppSpace.sm),
            decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
            child: Column(children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(appDigits('$n'.padLeft(2, '0')),
                    style: AppType.figureLarge(context).copyWith(color: tone.ink, fontFeatures: const [FontFeature.tabularFigures()])),
              ),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: tone.ink)),
            ]),
          ),
        );
    final days = _remaining.inDays;
    return AppCard(
      title: tx('exam_starts_in'),
      child: Row(children: [
        if (days > 0) ...[box(days, t('يوم', 'days')), const SizedBox(width: AppSpace.sm)],
        box(_remaining.inHours % 24, tx('exam_hours')),
        const SizedBox(width: AppSpace.sm),
        box(_remaining.inMinutes % 60, tx('exam_minutes')),
        const SizedBox(width: AppSpace.sm),
        box(_remaining.inSeconds % 60, tx('exam_seconds')),
      ]),
    );
  }
}
