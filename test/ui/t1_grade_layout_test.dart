// The teacher's grading pages (Tea2Exams grade / results) and My students' hero under the layout harness:
// 320x640 and 1400x900, Arabic and English, text scale 1.3.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/home/teacher/classroom/teacher_classroom.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_test/flutter_test.dart';

import '../visual/redesign/t1/t1_grade_golden_test.dart' show GradeResultsSample, GradeReviewSample;
import 'layout_harness.dart';

void main() {
  testWidgets('grade review: the hero, the answers, the rail', (tester) async {
    await expectNoLayoutErrors(tester, () => const GradeReviewSample());
  });

  testWidgets('results: the hero figures, the bands, publish, still open, tools, the students', (tester) async {
    await expectNoLayoutErrors(tester, () => const GradeResultsSample());
  });

  testWidgets('my students hero: four figures and Export', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => T2Scope(
        child: SingleChildScrollView(
          child: TeacherStudentsHero(
            teacherId: 7,
            loader: () async => (total: 74, active: 58, attention: 6, progress: 68.0),
            bottom: TeacherSpaceTabs(selected: TeacherSpace.students, onSelect: (_) {}),
          ),
        ),
      ),
    );
  });
}
