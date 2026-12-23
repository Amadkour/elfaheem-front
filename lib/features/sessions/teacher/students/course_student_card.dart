// course_student_card.dart
//
// One student of a course's students page (D-870), from plain values: the avatar, the name with the progress
// figure, the progress bar with the class average as its marker, one meta line (last active · lessons · exam
// average), and only what needs saying under it — the low-progress reason in amber ("No activity for 12 days") and
// "Nudged 3 h ago". The trailing bell nudges an at-risk student in one tap; while selecting, a check leads the card.
// The layout harness pumps it on its own (test/ui/course_students_page_layout_test.dart).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/config/theme/kit_palette.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/courses/course_profile/t1_class_parts.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppPressScale;

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/sessions/teacher/students/course_student_provider.dart';

class CourseStudentCard extends StatelessWidget {
  const CourseStudentCard({
    super.key,
    required this.student,
    required this.now,
    this.classAverage,
    this.selected = false,
    this.selecting = false,
    this.checked = false,
    this.showNudge = false,
    this.onTap,
    this.onLongPress,
    this.onNudge,
    this.onCheck,
    this.onMore,
  });

  /// The card's ⋮: what the old details dialog held (certificates, progress, nudge) now that a tap opens the profile.
  final VoidCallback? onMore;

  /// Ticks the student (the box in the card's corner); null: no box.
  final VoidCallback? onCheck;

  final EnrolledStudent student;
  final DateTime now;

  /// The class average, drawn as the bar's marker.
  final double? classAverage;

  /// Open in the detail panel.
  final bool selected;

  /// The page is in selection mode: a check leads the card and a tap toggles it.
  final bool selecting;
  final bool checked;

  /// Draw the bell (an at-risk student the server lets us nudge now, the kill switch on).
  final bool showNudge;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onNudge;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final s = student;
    final set = AppAreaScope.of(context);
    final warm = kit.accent(AppAccent.sun);
    final done = s.state == 'completed';
    final low = !done && (s.atRisk || s.progressPercentage < 40);
    final meta = AppType.meta(context).copyWith(color: c.textLight);
    final lit = selected || checked;
    final facts = <String>[
      lastActiveText(s.lastActiveAt, now),
      if (lessonsText(s.lessonsDone, s.lessonsTotal).isNotEmpty) lessonsText(s.lessonsDone, s.lessonsTotal),
      if (s.examAvg != null) t('الاختبارات ${appPercent(s.examAvg!.round())}', 'Exams ${s.examAvg!.round()}%'),
    ];
    final reason = s.atRisk && s.risk != null ? riskText(s.risk!) : null;
    final bell = showNudge && !selecting;
    final radius = BorderRadius.circular(AppRadius.nav + AppSpace.xxs);
    return AppPressScale(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: lit ? [BoxShadow(color: set.mark.withValues(alpha: .14), spreadRadius: AppSpace.xxs)] : null,
        ),
        child: Material(
          color: s.atRisk ? Color.alphaBlend(warm.tint.withValues(alpha: .28), c.cardBg) : c.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: lit ? set.mark : kit.line, width: AppBorder.strong),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('md.course_student.${s.id}'),
            onTap: onTap,
            onLongPress: onLongPress,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.sm),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  AppAvatar(name: s.name, url: s.imageUrl, size: 44),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
                      Text(facts.join(t('، ', ', ')), maxLines: 2, overflow: TextOverflow.ellipsis, style: meta),
                    ]),
                  ),
                  const SizedBox(width: AppSpace.xs),
                  Text(appPercent(s.progressPercentage.round()), style: AppType.tileTitle(context).copyWith(color: low ? kit.error.ink : c.textDark)),
                  if (onMore != null && !selecting)
                    AppIconButton(
                      key: ValueKey('course_student.more.${s.id}'),
                      icon: Icons.more_vert_rounded,
                      tooltip: t('المزيد عن ${s.name}', 'More about ${s.name}'),
                      onPressed: onMore,
                    ),
                  if (onCheck != null || selecting) ...[const SizedBox(width: AppSpace.xs), _check(context, set)],
                ]),
                AppSpace.gapSm,
                Semantics(
                  label: t('التقدّم', 'Progress'),
                  value: appPercent(s.progressPercentage.round()),
                  child: ExcludeSemantics(child: CourseStudentBar(value: s.progressPercentage, average: classAverage, low: low)),
                ),
                if (reason != null || s.lastNudgedAt != null || done || bell) ...[
                  AppSpace.gapXs,
                  Row(children: [
                    Expanded(
                      child: Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        if (done) ClTag(t('أتمّ الدورة', 'Completed'), kit.ok, icon: Icons.task_alt_rounded),
                        if (reason != null)
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.error_outline_rounded, size: AppIconSize.sm, color: kit.warmTone.ink),
                            const SizedBox(width: AppSpace.xxs),
                            Flexible(child: Text(reason, maxLines: 2, overflow: TextOverflow.ellipsis, style: meta.copyWith(color: kit.warmTone.ink, fontWeight: FontWeight.w700))),
                          ]),
                        if (s.lastNudgedAt != null) Text(nudgedText(s.lastNudgedAt!, now), style: meta),
                      ]),
                    ),
                    if (bell)
                      AppIconButton(
                        key: ValueKey('course_student.nudge.${s.id}'),
                        icon: Icons.notifications_none_rounded,
                        tooltip: t('تذكير ${s.name}', 'Nudge ${s.name}'),
                        onPressed: onNudge,
                      ),
                  ]),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _check(BuildContext context, KitSet set) {
    final c = context.colors;
    return Semantics(
      checked: checked,
      label: checked ? t('محدد', 'Selected') : t('غير محدد', 'Not selected'),
      child: GestureDetector(
        key: ValueKey('course_student.check.${student.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: onCheck,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: AppSpace.xs, bottom: AppSpace.xs),
          child: Container(
            width: AppIconSize.lg - AppBorder.focus,
            height: AppIconSize.lg - AppBorder.focus,
            decoration: BoxDecoration(
              color: checked ? set.mark : c.cardBg,
              borderRadius: BorderRadius.circular(AppSpace.xs),
              border: Border.all(color: checked ? set.mark : c.kit.fieldEdge, width: AppBorder.focus),
            ),
            child: checked ? Icon(Icons.check_rounded, size: AppIconSize.xs, color: set.btnFg) : null,
          ),
        ),
      ),
    );
  }
}

/// A student's progress beside the class's: the gradient fill and the class average as a dark tick across it.
class CourseStudentBar extends StatelessWidget {
  const CourseStudentBar({super.key, required this.value, this.average, this.low = false});

  final double value;
  final double? average;
  final bool low;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final colors = low ? [c.kit.error.color, c.kit.accent(AppAccent.sun).color] : [set.btnA, set.btnB];
    Widget tube({Color? color, Gradient? gradient}) =>
        Container(height: AppSpace.xs, decoration: BoxDecoration(color: color, gradient: gradient, borderRadius: BorderRadius.circular(AppRadius.pill)));
    return SizedBox(
      height: AppSpace.md,
      child: Stack(alignment: AlignmentDirectional.centerStart, children: [
        tube(color: c.kit.track),
        FractionallySizedBox(
          widthFactor: value.clamp(0, 100) / 100,
          child: tube(gradient: LinearGradient(begin: AlignmentDirectional.centerStart, end: AlignmentDirectional.centerEnd, colors: colors)),
        ),
        if (average != null)
          Align(
            alignment: AlignmentDirectional(average!.clamp(0, 100) / 50 - 1, 0),
            child: SizedBox(width: AppBorder.focus, height: AppSpace.md, child: ColoredBox(color: c.textDark)),
          ),
      ]),
    );
  }
}
