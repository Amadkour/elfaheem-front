// lib/features/sessions/teacher/students/course_enrolled_card.dart — «الطلاب المسجلون» on the course Overview (D-2865, X2).
//
//   CourseEnrolledCardView   plain values: the count, up to five avatars (each opens the student), «عرض الكل»
//   CourseEnrolledCard       the Overview's card: the count the page already has, and the first five students only
//                            when the Students tab has loaded this course's roster (it makes no request of its own)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/profile/student_open.dart';
import 'package:flutter_education_app/features/sessions/teacher/students/course_student_provider.dart';
import 'package:provider/provider.dart';

class CourseEnrolledCardView extends StatelessWidget {
  const CourseEnrolledCardView({super.key, required this.count, required this.people, this.onShowAll, this.courseId});

  final int count;
  final List<({int id, String name, String? imageUrl})> people;
  final VoidCallback? onShowAll;
  final int? courseId;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = countText(count,
        ar0: 'ما فيه طلاب للحين',
        en0: 'No students yet',
        ar1: 'طالب واحد',
        ar2: 'طالبين',
        arFew: '{n} طلاب',
        arMany: '{n} طالب',
        en1: '1 student',
        en: '{n} students');
    return AppCard(
      key: const ValueKey('sr.enrolled'),
      padding: const EdgeInsets.all(AppSpace.md),
      onTap: onShowAll == null ? null : () async => onShowAll!(),
      child: Row(children: [
        Icon(Icons.groups_outlined, size: 22, color: c.primary),
        AppSpace.gapXs,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Semantics(header: true, child: Text('sr_course_enrolled'.tr, style: AppType.section(context))),
            Text(label.replaceAll('{n}', '$count'), style: AppType.meta(context)),
            if (people.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xs),
              Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
                for (final p in people.take(5))
                  StudentTap(
                    id: p.id,
                    name: p.name,
                    imageUrl: p.imageUrl,
                    courseId: courseId,
                    child: Padding(padding: const EdgeInsets.all(AppSpace.hair), child: AppAvatar(name: p.name, url: p.imageUrl, size: 32)),
                  ),
              ]),
            ],
          ]),
        ),
        if (onShowAll != null)
          AppButton.ghost(label: 'show_all'.tr, size: AppButtonSize.sm, onPressed: onShowAll),
      ]),
    );
  }
}

class CourseEnrolledCard extends StatelessWidget {
  const CourseEnrolledCard({super.key, required this.courseId, required this.count, this.onShowAll});

  final int courseId;
  final int count;
  final VoidCallback? onShowAll;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<EnrolledStudentsProvider>();
    final loaded = p.courseId == courseId ? p.students : const <EnrolledStudent>[];
    return CourseEnrolledCardView(
      count: count,
      courseId: courseId,
      onShowAll: onShowAll,
      people: [for (final s in loaded.take(5)) (id: s.id, name: s.name, imageUrl: s.imageUrl)],
    );
  }
}
