// The teacher's grading pages (Tea2Exams grade / results) under the layout harness:
// 320x640 and 1400x900, Arabic and English, text scale 1.3.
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
}
