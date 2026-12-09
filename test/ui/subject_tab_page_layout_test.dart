// The subject's other tabs as their own page (exams, about, announcements …): hero + the tab's body, no overflow.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/courses/course_space/course_space.dart';
import 'package:flutter_education_app/features/courses/student/details/subject_page_glue.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

void main() {
  testWidgets('SubjectTabPage lays out on phone and web', (tester) async {
    final tab = CourseSpaceTab(
      id: 'about',
      label: 'عن الدورة',
      icon: Icons.info_outline_rounded,
      builder: (_) => Column(children: [for (var i = 0; i < 4; i++) const Card(child: SizedBox(height: 80, width: double.infinity))]),
    );
    await expectNoLayoutErrors(
      tester,
      () => SubjectTabPage(tab: tab, course: 'التفاضل والتكامل ١ - جامعة نكست برين التجريبية للعلوم'),
      scaffold: false,
    );
  });
}
