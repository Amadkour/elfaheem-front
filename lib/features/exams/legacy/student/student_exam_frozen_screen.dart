import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_header.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/exam_page_width.dart';
import 'package:flutter_education_app/features/exams/legacy/student/exam_tr.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_api.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';

/// An exam the student can no longer sit (deadline passed or attempts used up), Stu2Exams "result / frozen": the hero
/// with the reason, the last result on a card riding on it, the facts, and the way back.
class StudentExamFrozenScreen extends StatelessWidget {
  final StudentExamListItem exam;
  final VoidCallback onBack;

  const StudentExamFrozenScreen({
    super.key,
    required this.exam,
    required this.onBack,
  });

  StudentExamListItem get e => exam;

  bool get _isDeadline => e.isDeadlineFrozen;
  bool get _isSubmissions => e.isSubmissionsFrozen;
  bool get _hasScore => e.isSubmitted && e.percentage != null;

  @override
  Widget build(BuildContext context) => AppAreaScope(area: AppArea.exam, child: Builder(builder: _buildPage));

  Widget _buildPage(BuildContext context) {
    final hero = AppHero(
      kicker: e.name,
      kickerPill: true,
      title: _isDeadline ? tx('exam_frozen_deadline_title') : tx('exam_frozen_attempts_title'),
      subtitle: _isDeadline ? tx('exam_frozen_deadline_msg') : appDigits(countText(e.submissionCount,
              ar1: 'سلّمت هذا الاختبار مرة واحدة، وهو الحد المسموح به.', ar2: 'سلّمت هذا الاختبار مرتين، وهو الحد المسموح به.',
              arFew: 'سلّمت هذا الاختبار {n} مرات، وهو الحد المسموح به.', arMany: 'سلّمت هذا الاختبار {n} مرة، وهو الحد المسموح به.',
              en1: 'You handed this exam in once, which is the limit.', en: 'You handed this exam in {n} times, which is the limit.')),
    );
    final facts = <(IconData, String, String, AppTone)>[
      if (_isDeadline && e.endDate != null) (Icons.event_busy_rounded, tx('exam_deadline'), AppTime.dateTime(e.endDate!), AppTone.danger),
      if (_isSubmissions) (Icons.repeat_rounded, tx('exam_used_attempts'), appDigits('${e.submissionCount} / ${e.maxSubmissions}'), AppTone.brand),
    ];
    final meta = <(IconData, String, String, AppTone)>[
      if (e.duration != null) (Icons.timer_outlined, tx('exam_exam_duration'), appDigits(tx('exam_n_minutes', {'n': e.duration})), AppTone.success),
      if (e.questionCount > 0) (Icons.help_outline_rounded, tx('exam_question_count'), appDigits('${e.questionCount}'), AppTone.info),
      if (e.passingScore != null) (Icons.star_outline_rounded, tx('exam_passing_score'), appDigits('${e.passingScore!.toInt()}%'), AppTone.warning),
    ];
    final cards = <Widget>[
      if (_hasScore) ParentComponent(featureKey: 'exam_frozen.score', child: FrozenScoreCard(exam: e)),
      if (facts.isNotEmpty) AppCard(child: FrozenFacts(rows: facts)),
      if (meta.isNotEmpty) ParentComponent(featureKey: 'exam_frozen.meta', child: AppCard(child: FrozenFacts(rows: meta))),
      AppButton.primary(label: tx('exam_back_to_exams'), icon: Icons.arrow_back_rounded, expand: true, onPressed: onBack),
    ];
    return BasePage(
      key: const ValueKey('exam_frozen'),
      appBar: AppHeader(title: t('الاختبار مغلق', 'Exam closed'), onBack: onBack),
      child: ExamPageWidth(
        width: AppWidth.reading,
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

/// The last result on a card: the ring, the verdict and the marks (plain values, tested by the layout harness).
class FrozenScoreCard extends StatelessWidget {
  const FrozenScoreCard({super.key, this.exam, this.percentage, this.passed, this.marks});

  final StudentExamListItem? exam;
  final double? percentage;
  final bool? passed;

  /// The "obtained of total" line.
  final String? marks;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final x = exam;
    final pct = percentage ?? x?.percentage ?? 0;
    final ok = (passed ?? x?.passed) == true;
    final line = marks ??
        (x?.marksObtained != null && x?.totalMarks != null
            ? tx('exam_marks_of_total', {'obtained': appNumber(x!.marksObtained!, decimals: 1), 'total': x.totalMarks!.toStringAsFixed(0)})
            : null);
    return AppCard(
      child: Column(children: [
        Text(tx('exam_last_result'), style: AppType.label(context).copyWith(color: c.textMedium)),
        AppSpace.gapSm,
        AppProgressRing(value: pct / 100, size: 120, stroke: AppSpace.sm, tone: ok ? c.kit.ok : c.kit.error, labelStyle: AppType.figure(context)),
        AppSpace.gapSm,
        AppStatusBadge(label: ok ? t('نجحت', 'Passed') : t('لم تجتز', 'Not passed'), tone: ok ? AppTone.success : AppTone.danger),
        if (line != null) ...[
          AppSpace.gapXs,
          Text(appDigits(line), style: AppType.meta(context), textAlign: TextAlign.center),
        ],
      ]),
    );
  }
}

/// Icon tile, label and value per row, a hairline between rows.
class FrozenFacts extends StatelessWidget {
  const FrozenFacts({super.key, required this.rows});

  final List<(IconData, String, String, AppTone)> rows;

  @override
  Widget build(BuildContext context) => Column(children: [
        for (final (i, r) in rows.indexed) ...[
          if (i > 0) Divider(height: AppSpace.lg, thickness: AppBorder.hairline, color: context.colors.divider),
          Row(children: [
            AppIconBox(icon: r.$1, tone: appKitTone(context, r.$4)),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: Text(r.$2, style: AppType.body(context).copyWith(color: context.colors.textMedium))),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(r.$3, style: AppType.bodyStrong(context), textAlign: TextAlign.end)),
          ]),
        ],
      ]);
}
