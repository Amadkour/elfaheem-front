// lib/features/courses/projects/grading/prj_contribution.dart — «المساهمة» of a team's review (D-2767): what each
// member did in the workspace (saves, runs, files, versions, submissions) as grouped bars (app_charts) and one
// line a member with the last activity. The numbers are what the server logged, a hint for the grader, never a
// grade by themselves.
//
//   PrjContributionView(items: review.contribution)          plain values: no API, no provider
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

import '../prj_models.dart';

/// «٣ حفظ · ٥ تشغيل · ملفان» of one member.
String prjContributionLine(PrjContribution x) => [
      countText(x.saves, ar1: 'حفظ واحد', ar2: 'حفظان', arFew: '{n} مرات حفظ', arMany: '{n} مرة حفظ', en1: '1 save', en: '{n} saves'),
      countText(x.runs, ar1: 'تشغيل واحد', ar2: 'تشغيلان', arFew: '{n} مرات تشغيل', arMany: '{n} مرة تشغيل', en1: '1 run', en: '{n} runs'),
      countText(x.files, ar1: 'ملف واحد', ar2: 'ملفان', arFew: '{n} ملفات', arMany: '{n} ملفًا', en1: '1 file', en: '{n} files'),
      countText(x.versions, ar1: 'نسخة واحدة', ar2: 'نسختان', arFew: '{n} نسخ', arMany: '{n} نسخة', en1: '1 version', en: '{n} versions'),
    ].join(' · ');

class PrjContributionView extends StatelessWidget {
  const PrjContributionView({super.key, required this.items});
  final List<PrjContribution> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return AppEmpty(
        icon: Icons.insights_outlined,
        title: t('للحين ما فيه نشاط', 'No activity yet'),
        message: t('يظهر هنا ما فعله كل عضو في مساحة العمل', 'What each member did in the workspace shows here'),
      );
    }
    final labels = [for (final x in items) x.name];
    final total = items.fold<int>(0, (a, x) => a + x.saves + x.runs + x.files + x.versions);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (total > 0 && items.length > 1) ...[
        AppBarChart(
          key: const ValueKey('prj.contribution.chart'),
          title: t('مساهمة الأعضاء', 'Members\' contribution'),
          labels: labels,
          integerAxis: true,
          series: [
            AppChartSeries(t('الحفظ', 'Saves'), [for (final x in items) x.saves.toDouble()]),
            AppChartSeries(t('التشغيل', 'Runs'), [for (final x in items) x.runs.toDouble()]),
            AppChartSeries(t('الملفات', 'Files'), [for (final x in items) x.files.toDouble()]),
            AppChartSeries(t('النسخ', 'Versions'), [for (final x in items) x.versions.toDouble()]),
          ],
        ),
        AppSpace.gapMd,
      ],
      for (final x in items) Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.xs),
        child: AppCard(
          key: ValueKey('prj.contribution.${x.studentId}'),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AppAvatar(name: x.name, url: x.avatar, size: AppIconSize.xl),
            AppSpace.gapSm,
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(x.name, style: AppType.label(context), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(prjContributionLine(x), style: AppType.meta(context)),
                Text(
                  x.lastAt == null
                      ? t('للحين ما اشتغل في مساحة العمل', 'No workspace activity yet')
                      : t('آخر نشاط ${AppTime.dateTime(x.lastAt!)}', 'Last active ${AppTime.dateTime(x.lastAt!)}'),
                  style: AppType.meta(context),
                ),
              ]),
            ),
          ]),
        ),
      ),
    ]);
  }
}
