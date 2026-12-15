// lib/features/courses/course_space/course_exams_tab.dart
//
// The course desk's Exams tab (teacher round 2, B2): a head row (the count, the primary "New exam", the ghost "Exams
// centre"), then every exam of the course as the row CourseExamsCard draws, the ones that wait for the teacher first.
// Plain values and callbacks only: no provider, no request (the desk already holds the exams). The page scrolls it.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'course_overview.dart' show CourseExamItem, CourseExamsCard;

class CourseExamsTab extends StatelessWidget {
  const CourseExamsTab({super.key, required this.items, required this.onNew, required this.onOpenHub});

  final List<CourseExamItem> items;

  /// "New exam" (the create wizard, for this course).
  final VoidCallback onNew;

  /// "Exams centre" (the hub).
  final VoidCallback onOpenHub;

  /// Exams that wait for the teacher (an urgent step, then any step) come first; the rest keep their order.
  static List<CourseExamItem> needsActionFirst(List<CourseExamItem> list) {
    int rank(CourseExamItem x) => x.urgent ? 0 : (x.action != null ? 1 : 2);
    final indexed = list.indexed.toList()
      ..sort((a, b) {
        final r = rank(a.$2).compareTo(rank(b.$2));
        return r != 0 ? r : a.$1.compareTo(b.$1);
      });
    return [for (final e in indexed) e.$2];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final count = items.length;
    final head = Wrap(
      spacing: AppSpace.sm,
      runSpacing: AppSpace.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        AppButton.primary(label: 'r2_exams_new'.tr, icon: Icons.add_rounded, onPressed: onNew),
        AppButton.ghost(label: 'r2_exams_hub'.tr, onPressed: onOpenHub),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                count == 0
                    ? 'r2_exams_none'.tr
                    : countText(count,
                        ar1: 'اختبار واحد',
                        ar2: 'اختباران',
                        arFew: '{n} اختبارات',
                        arMany: '{n} اختبارًا',
                        en1: '1 exam',
                        en: '{n} exams'),
                style: AppType.section(context).copyWith(color: c.textDark),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.sm),
        head,
        const SizedBox(height: AppSpace.md),
        if (count == 0)
          AppEmpty(
            icon: Icons.quiz_rounded,
            title: 'r2_exams_none'.tr,
            message: 'r2_exams_none_hint'.tr,
            actionLabel: 'r2_exams_new'.tr,
            onAction: onNew,
          )
        else
          CourseExamsCard(exams: null, staff: true, bare: true, items: needsActionFirst(items)),
      ],
    );
  }
}
