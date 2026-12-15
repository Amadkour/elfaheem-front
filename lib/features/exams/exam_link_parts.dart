// Widgets of the exam links (exam_links.dart): the chip under a lesson / live session / video, the "Course exam"
// card on the course page and the prompt over a finished video. The chip and the cards take plain values; the
// `…Of` wrappers read [ExamLinksStore] (one call per course, made by the course page) and open the exam.
import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMapList, t;
import 'package:flutter_education_app/features/courses/student/details/session_exam_gate.dart' show EngineGateTarget, engineGateTarget;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show ExamEngineApi;
import 'package:flutter_education_app/features/exams/exam_links.dart';
import 'package:flutter_education_app/features/exams/shared/exam_shared_parts.dart' show SharedExamChip, showSharedCoursesSheet;
import 'package:flutter_education_app/features/exams/exam_taking_screen.dart' deferred as exam_taking;

/// The tone of a state: passed = success, review = warning, failed = danger, not taken = the brand.
Color _tone(BuildContext context, ExamLinkState s) {
  final c = context.colors;
  return switch (s) {
    ExamLinkState.passed => c.success,
    ExamLinkState.pending => c.warning,
    ExamLinkState.failed => c.danger,
    ExamLinkState.notTaken => c.primary,
  };
}

IconData _icon(ExamLinkState s) => switch (s) {
  ExamLinkState.passed => Icons.check_circle_outline_rounded,
  ExamLinkState.pending => Icons.hourglass_top_rounded,
  ExamLinkState.failed => Icons.refresh_rounded,
  ExamLinkState.notTaken => Icons.quiz_outlined,
};

/// One quiet line under a lesson, a live session or a video: icon · the exam's title · its state. Tapping opens it
/// ([onTap] null = the exam cannot be opened now: passed, under review, no attempts left).
class ExamLinkChip extends StatelessWidget {
  const ExamLinkChip({super.key, required this.link, this.onTap});

  final ExamLink link;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = _tone(context, link.state);
    final ink = c.blockAccentInk(tone, appTintOn(context, tone));
    final title = link.title.isEmpty ? t('اختبار', 'Exam') : link.title;
    return Semantics(
      button: onTap != null,
      label: '$title, ${examLinkStateText(link)}',
      excludeSemantics: true,
      child: Material(
        color: appTintOn(context, tone),
        borderRadius: BorderRadius.circular(AppRadius.chip),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.chip),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(_icon(link.state), size: AppIconSize.sm, color: ink),
                  const SizedBox(width: AppSpace.xs),
                  Flexible(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: AppSpace.xs),
                  Text(examLinkStateText(link), maxLines: 1, style: AppType.meta(context).copyWith(color: ink)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The "Course exam" card of the course page: the title, the facts line (pass mark · attempts left · certificate)
/// and one button.
class ExamLinkCard extends StatelessWidget {
  const ExamLinkCard({super.key, required this.link, this.onOpen, this.heading});

  final ExamLink link;
  final VoidCallback? onOpen;

  /// The card's title; null = "Course exam".
  final String? heading;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = _tone(context, link.state);
    final facts = examLinkFacts(link);
    final title = link.title.isEmpty ? t('اختبار', 'Exam') : link.title;
    return AppCard(
      title: heading ?? t('اختبار الدورة', 'Course exam'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(_icon(link.state), size: AppIconSize.lg, color: c.blockAccentInk(tone, c.cardBg)),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark)),
                    if (link.showShared) ...[
                      const SizedBox(height: AppSpace.xxs),
                      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [SharedExamChip(onTap: () => showSharedCoursesSheet(context, link.sharing))]),
                    ],
                    const SizedBox(height: AppSpace.xxs),
                    Text(examLinkStateText(link), style: AppType.meta(context).copyWith(color: c.blockAccentInk(tone, c.cardBg), fontWeight: FontWeight.w700)),
                    if (facts.isNotEmpty) ...[
                      const SizedBox(height: AppSpace.xxs),
                      Text(facts, style: AppType.meta(context).copyWith(color: c.textMedium)),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (onOpen != null && link.canOpen) ...[
            const SizedBox(height: AppSpace.sm),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.primary(label: examLinkActionText(link), size: AppButtonSize.sm, onPressed: () async => onOpen!()),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Reading the store ───────────────────────────────────────────────────────

/// Opens the exam of [link] through the student's engine entry point (consent → attempt → taking screen). An exam the
/// player cannot start from here (paper, not open yet, a passcode) says where to find it. Refreshes the links after.
Future<void> openExamLink(BuildContext context, int courseId, ExamLink link) async {
  final r = await ExamEngineApi().studentExams(courseId: courseId);
  if (!context.mounted) return;
  final exam = r.ok ? asMapList(r.map['items']).where((e) => asInt(e['id']) == link.examId).firstOrNull : null;
  if (exam == null || engineGateTarget(exam) == EngineGateTarget.examsTab) {
    showAppNotice(t('افتح هذا الاختبار من تبويب الاختبارات في الدورة', 'Open this exam from the Exams tab of the course'));
    return;
  }
  if (!await loadDeferredShown('exam_taking', exam_taking.loadLibrary) || !context.mounted) return;
  await exam_taking.openEngineExam(context, exam);
  await ExamLinksStore.instance.load(courseId, force: true);
}

/// The chips of one lesson / live session / video, from the store. Draws nothing without a link.
class ExamLinksOf extends StatelessWidget {
  const ExamLinksOf({super.key, required this.courseId, this.sessionId, this.materialId, this.skipExamIds = const {}});

  final int courseId;
  final int? sessionId, materialId;

  /// Exams already drawn another way (the lesson's gate button).
  final Set<int> skipExamIds;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ExamLinksStore.instance,
      builder: (context, _) {
        final links = [
          for (final l in ExamLinksStore.instance.peek(courseId).linksFor(sessionId: sessionId, materialId: materialId))
            if (!skipExamIds.contains(l.examId)) l,
        ];
        if (links.isEmpty) return const SizedBox.shrink();
        return Wrap(
          spacing: AppSpace.xs,
          runSpacing: AppSpace.xs,
          children: [
            for (final l in links)
              ExamLinkChip(link: l, onTap: l.canOpen ? () => openExamLink(context, courseId, l) : null),
          ],
        );
      },
    );
  }
}

/// The course page's cards for the whole-course exams. It makes the page's ONE `exam-links` call.
class ExamLinksCourseCards extends StatefulWidget {
  const ExamLinksCourseCards({super.key, required this.courseId});

  final int courseId;

  @override
  State<ExamLinksCourseCards> createState() => _ExamLinksCourseCardsState();
}

class _ExamLinksCourseCardsState extends State<ExamLinksCourseCards> {
  @override
  void initState() {
    super.initState();
    ExamLinksStore.instance.load(widget.courseId);
  }

  @override
  void didUpdateWidget(ExamLinksCourseCards old) {
    super.didUpdateWidget(old);
    if (old.courseId != widget.courseId) ExamLinksStore.instance.load(widget.courseId);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ExamLinksStore.instance,
      builder: (context, _) {
        final links = ExamLinksStore.instance.peek(widget.courseId).course;
        if (links.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final l in links) ...[
              ExamLinkCard(link: l, onOpen: () => openExamLink(context, widget.courseId, l)),
              AppSpace.gapSm,
            ],
          ],
        );
      },
    );
  }
}
