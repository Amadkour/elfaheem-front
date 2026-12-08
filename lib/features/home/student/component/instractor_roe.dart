// lib/features/home/student/component/instractor_roe.dart — "Best teachers" on the student's home.
//
// One card in the language of the teachers list (Stu2Teachers): each teacher on a soft tint of its own colour, the
// initial on the solid colour (or the photo), the name, the specialization, the rating and the course count.
// Three to a row on a wide home; a phone shows one under the other.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_subject_colors.dart' show kSubjectKeys;
import 'package:flutter_education_app/features/courses/course_filters.dart' show courseCountText;
import 'package:flutter_education_app/features/home/student/home_provider.dart';
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart' show TeacherProfilePage;
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show UserText;

class BestTeachersCard extends StatelessWidget {
  const BestTeachersCard({super.key, required this.teachers, this.onOpen});

  final List<InstructorData> teachers;

  /// Opens a teacher (default: the teacher's public page).
  final ValueChanged<InstructorData>? onOpen;

  @override
  Widget build(BuildContext context) {
    final shown = [for (final x in teachers) if (x.teacher != null) x].take(6).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    final keys = [for (final k in kSubjectKeys) if (k != 'other') k];
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Semantics(
          header: true,
          child: Text('best_teachers'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
        ),
        const SizedBox(height: AppSpace.sm),
        LayoutBuilder(builder: (context, box) {
          final cols = box.maxWidth >= 900 ? 3 : (box.maxWidth >= 560 ? 2 : 1);
          final w = (box.maxWidth - AppSpace.sm * (cols - 1)) / cols;
          return Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
            for (final (i, x) in shown.indexed)
              SizedBox(
                width: w,
                child: _TeacherTile(
                  data: x,
                  toneKey: keys[i % keys.length],
                  onTap: () => onOpen != null
                      ? onOpen!(x)
                      : Navigator.of(context)
                          .push(MaterialPageRoute<void>(builder: (_) => TeacherProfilePage(teacherId: x.teacher!.id))),
                ),
              ),
          ]);
        }),
      ]),
    );
  }
}

class _TeacherTile extends StatelessWidget {
  const _TeacherTile({required this.data, required this.toneKey, required this.onTap});

  final InstructorData data;
  final String toneKey;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = c.kit.subject(toneKey);
    final p = data.teacher!;
    final spec = p.teacherProfile?.specialization;
    final subject = spec == null ? '' : (AppConfig.lang == 'ar' ? spec.nameAr : spec.nameEn).trim();
    final photo = p.imageUrl ?? '';
    final name = p.name.trim();
    return AppCard(
      variant: AppCardVariant.tint,
      tone: s.tone,
      onTap: onTap,
      child: Row(children: [
        ExcludeSemantics(
          child: photo.isNotEmpty
              ? AppAvatar(name: name, url: photo, size: AppDashSize.avatarSm)
              : Container(
                  width: AppDashSize.avatarSm,
                  height: AppDashSize.avatarSm,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: s.tone.color,
                    borderRadius: BorderRadius.circular(AppRadius.tile),
                    boxShadow: AppShadow.button(context, s.tone.color),
                  ),
                  child: Text(p.initials.characters.first,
                      style: AppType.section(context).copyWith(color: s.fg)),
                ),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            UserText(block: false, name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: c.textDark)),
            if (subject.isNotEmpty)
              Text(subject, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: s.tone.ink)),
            if (data.doctorRate > 0 || data.totalCourses > 0) ...[
              const SizedBox(height: AppSpace.xxs),
              Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                if (data.doctorRate > 0)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.star_rounded, size: AppIconSize.sm, color: c.accent2),
                    const SizedBox(width: AppSpace.xxs),
                    Text(appDigits(data.doctorRate.toStringAsFixed(1)),
                        style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                  ]),
                if (data.totalCourses > 0)
                  Text(courseCountText(data.totalCourses), style: AppType.meta(context).copyWith(color: c.textMedium)),
              ]),
            ],
          ]),
        ),
        Icon(Icons.chevron_right_rounded, size: AppIconSize.sm, color: s.tone.ink),
      ]),
    );
  }
}
