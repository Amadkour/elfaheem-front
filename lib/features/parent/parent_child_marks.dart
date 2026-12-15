// lib/features/parent/parent_child_marks.dart
// "Marks from the teachers" inside a parent's report (Pa2Reports `.rp-marks`) — the child's analytics profile, i.e.
// EXACTLY what the child sees in the student app: per course, the child next to the class average (progress,
// attendance, exams) as bars with the class's marker, and every mark the teacher published from the Data Lab as a chip.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/data_lab/data_lab_models.dart';

import '../../config/app_config.dart';
import 'pa_kit.dart';
import 'parent_report_widgets.dart';
import 'parent_widgets.dart';

class ParentChildMarksSection extends StatelessWidget {
  const ParentChildMarksSection({super.key, required this.profile, this.teachers = const {}});

  final DlProfile profile;

  /// Course id → its teacher's name.
  final Map<int, String> teachers;

  /// The class's average of one built-in column (`progress` · `attendance` · `exam_avg`).
  static double? classAvg(DlCourseBlock b, String key) {
    for (final c in b.columns) {
      if (c.key == key) return c.classAvg;
    }
    return null;
  }

  static bool _hasContent(DlCourseBlock b) =>
      b.extraColumns.isNotEmpty || ['progress', 'attendance', 'exam_avg'].any((k) => classAvg(b, k) != null);

  /// Null when no teacher published anything.
  static Widget? maybe({required DlProfile profile, Map<int, String> teachers = const {}}) =>
      profile.courses.any(_hasContent) ? ParentChildMarksSection(profile: profile, teachers: teachers) : null;

  @override
  Widget build(BuildContext context) {
    final blocks = profile.courses.where(_hasContent).toList();
    if (blocks.isEmpty) return const SizedBox.shrink();
    return PlSection(
      flush: true,
      icon: Icons.school_outlined,
      title: 'pl_sec_marks'.tr,
      hint: 'pl_sec_marks_hint'.tr,
      child: LayoutBuilder(
        builder: (context, box) => PaGrid(
          columns: box.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= Breakpoints.mobile && blocks.length > 1 ? 2 : 1,
          gap: AppSpace.sm,
          children: [for (final b in blocks) _CourseMarks(block: b, teacher: teachers[b.courseId])],
        ),
      ),
    );
  }
}

class _CourseMarks extends StatelessWidget {
  const _CourseMarks({required this.block, this.teacher});

  final DlCourseBlock block;
  final String? teacher;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    final b = block;
    final rows = [
      ('pa_progress'.tr, b.progress, ParentChildMarksSection.classAvg(b, 'progress')),
      ('pa_attendance'.tr, b.attendance, ParentChildMarksSection.classAvg(b, 'attendance')),
      ('pa_exams'.tr, b.examAvg, ParentChildMarksSection.classAvg(b, 'exam_avg')),
    ].where((r) => r.$2 != null).toList();
    final attention = (b.attendance != null && b.attendance! < 60) || (b.examAvg != null && b.examAvg! < 50);
    String pct(double v) => appPercent(v.round());
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: kit.line, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Flexible(child: Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700))),
          if (attention) ...[
            const SizedBox(width: AppSpace.xs),
            AppStatusBadge(label: 'an_needs_attention'.tr, tone: AppTone.warning),
          ],
          const SizedBox(width: AppSpace.xs),
          if ((teacher ?? '').isNotEmpty)
            Expanded(child: Text(teacher!, textAlign: TextAlign.end, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
        ]),
        for (final r in rows) ...[
          const SizedBox(height: AppSpace.xs),
          Row(children: [
            Expanded(flex: 3, child: Text(r.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
            Expanded(flex: 7, child: PaMarkerBar(value: r.$2!, marker: r.$3, color: (kit.sparkFor(AppAreaScope.of(context)) ?? kit.warmTone).color)),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              flex: 5,
              child: Text(
                r.$3 == null ? pct(r.$2!) : paT('${pct(r.$2!)}، الفصل ${pct(r.$3!)}', '${pct(r.$2!)}, class ${pct(r.$3!)}'),
                textAlign: TextAlign.end,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppType.meta(context).copyWith(color: context.colors.textDark, fontWeight: FontWeight.w700),
              ),
            ),
          ]),
        ],
        if (b.extraColumns.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
            for (final m in b.extraColumns) AppStatusBadge(label: paMarkText(m)),
          ]),
        ],
      ]),
    );
  }
}

/// "Fractions quiz 23/25" · "Participation good".
String paMarkText(DlProfileColumn m) {
  final v = dlNum(m.value);
  final text = m.isNumber && v != null ? '${appNumber(v, decimals: 1)}/${appNumber(m.maxValue, decimals: 1)}' : (m.value == null ? '—' : appDigits('${m.value}'));
  return '${m.label} $text';
}
