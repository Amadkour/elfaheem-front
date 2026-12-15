import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart';
import 'package:flutter_education_app/features/exams/shared/exam_shared_parts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

final _courses = [
  for (var i = 1; i <= 20; i++)
    SharedCourse(id: i, title: 'دورة طويلة جدًا جدًا في أساسيات الرياضيات المتقدمة والفيزياء الحديثة رقم $i / A very long course title number $i', home: i == 1),
];

void main() {
  testWidgets('chip lays out', (tester) async {
    await expectNoLayoutErrors(tester, () => Wrap(children: [SharedExamChip(onTap: () {}), const SharedExamChip()]));
  });

  testWidgets('sheet lays out with 20 long titles and hidden courses', (tester) async {
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: SharedCoursesSheet(courses: _courses, total: 25)));
  });

  testWidgets('picker lays out with 20 long titles', (tester) async {
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: SharedCoursesPicker(courses: _courses, homeId: 1, selected: const {1, 2, 3}, onChanged: (_) {})));
  });

  testWidgets('result filter lays out with 20 long titles', (tester) async {
    await expectNoLayoutErrors(tester, () => ResultCourseFilter(courses: _courses, selectedId: 2, onSelect: (_) {}));
  });
}
