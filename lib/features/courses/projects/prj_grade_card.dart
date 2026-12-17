// lib/features/courses/projects/prj_grade_card.dart — the student's PUBLISHED grade (D-2768: an unpublished grade never
// reaches the app): «الدرجة ١٨ من ٢٠», the rubric breakdown when the project shows it, the late-penalty line, the
// teacher's feedback. Plain values, so the layout test pumps it as it is.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'prj_models.dart';
import 'prj_texts.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

class PrjGradeCard extends StatelessWidget {
  const PrjGradeCard({super.key, required this.grade, this.criteria = const [], this.lateDays = 0});

  final PrjMyGrade grade;

  /// The rubric; the breakdown is drawn only when [PrjMyGrade.scores] came with the grade.
  final List<PrjCriterion> criteria;

  /// The latest submission's lateness (the penalty line names it).
  final int lateDays;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final scores = grade.scores;
    final rows = <Widget>[];
    if (scores != null) {
      for (final k in criteria) {
        final got = k.id == null ? null : scores[k.id];
        if (got == null) continue;
        rows.add(_Row(label: k.title, value: '${prjNum(got)} / ${prjNum(k.points)}', ratio: k.points <= 0 ? 0 : got / k.points));
      }
    }
    return AppBlock(
      tone: AppBlockTone.emerald,
      semanticLabel: prjGradeLabel(grade.finalPoints, grade.maxPoints),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_t('الدرجة', 'Your grade'), style: AppType.overline(context)),
        const SizedBox(height: AppSpace.xxs),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Flexible(child: Text(appDigits(prjNum(grade.finalPoints)), style: AppType.figureLarge(context), maxLines: 1, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: AppSpace.xs),
          Flexible(child: Text(appDigits(_t('من ${prjNum(grade.maxPoints)}', 'of ${prjNum(grade.maxPoints)}')), style: AppType.body(context), maxLines: 1, overflow: TextOverflow.ellipsis)),
        ]),
        if (rows.isNotEmpty) ...[
          const SizedBox(height: AppSpace.md),
          Text(_t('معايير التقييم', 'Rubric'), style: AppType.bodyStrong(context)),
          const SizedBox(height: AppSpace.xs),
          ...rows,
        ],
        if (grade.penalty > 0) ...[
          const SizedBox(height: AppSpace.sm),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.schedule_rounded, size: AppIconSize.sm, color: c.danger),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: Text(
                  appDigits(_t('خصم التأخير: ${prjNum(grade.penalty)} (المجموع قبل الخصم ${prjNum(grade.subtotal)})${lateDays > 0 ? ' — ${prjLateDaysLabel(lateDays)}' : ''}',
                      'Late penalty: ${prjNum(grade.penalty)} (subtotal ${prjNum(grade.subtotal)})${lateDays > 0 ? ' — ${prjLateDaysLabel(lateDays)}' : ''}')),
                  style: AppType.label(context).copyWith(color: c.textDark)),
            ),
          ]),
        ],
        if (grade.feedback.trim().isNotEmpty) ...[
          const SizedBox(height: AppSpace.md),
          Text(_t('ملاحظات المعلم', 'Teacher feedback'), style: AppType.bodyStrong(context)),
          const SizedBox(height: AppSpace.xxs),
          Text(grade.feedback.trim(), style: AppType.body(context).copyWith(color: c.textDark)),
        ],
        if (grade.publishedAt != null) ...[
          const SizedBox(height: AppSpace.sm),
          Text(_t('نُشرت ${AppTime.date(grade.publishedAt!)}', 'Published ${AppTime.date(grade.publishedAt!)}'), style: AppType.label(context)),
        ],
      ]),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, required this.ratio});
  final String label;
  final String value;
  final double ratio;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(label, style: AppType.body(context).copyWith(color: c.textDark), maxLines: 3, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: AppSpace.xs),
          Text(appDigits(value), style: AppType.bodyStrong(context)),
        ]),
        const SizedBox(height: AppSpace.xxs),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: LinearProgressIndicator(value: ratio.clamp(0.0, 1.0), minHeight: AppSpace.xxs, backgroundColor: c.kit.track, color: c.primary),
        ),
      ]),
    );
  }
}
