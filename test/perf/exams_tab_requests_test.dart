// Exams redesign: the teacher's Exams tab opens with at most 2 requests (the teacher's courses + ONE
// GET /exam/exams/mine) and no duplicates. The teacher home's budget is unchanged: shell tabs are lazy, so this tab
// loads nothing until it is visited. P3 adds the workspace's budget (≤ 3) to this file.
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_education_app/features/exams/workspace/list/exams_list_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'home_requests_harness.dart';

/// Requests on opening each exams page (a new budget entry; the 2 are my-courses + exams/mine).
const examsTabBudget = (open: 2, duplicates: 0);

void main() {
  testWidgets('Exams tab: open within the budget, no duplicates', (tester) async {
    final api = await pumpHome(tester, 'teacher', const ExamsListScreen());
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final calls = api.calls.map((c) => '$c').toList();
    expect(api.calls.length, lessThanOrEqualTo(examsTabBudget.open), reason: calls.join('\n'));
    expect(api.duplicates.length, examsTabBudget.duplicates, reason: '${api.duplicates}');
    await tester.pumpWidget(const SizedBox());
    for (var i = 0; i < 70; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  });
}
