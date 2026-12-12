// Student home: HTTP requests on first open, duplicates, waterfall depth, pull-to-refresh — within the budget
// (home_requests_harness.dart). Its own file = its own isolate (fresh app singletons).
import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_education_app/features/home/student/dashboard/dashboard_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'home_requests_harness.dart';

void main() {
  testWidgets('Student home: requests on open and on pull-to-refresh stay within the budget', (tester) async {
    final m = await measureHome(tester, 'student', const DashboardScreen(), size: const Size(400, 3000));
    expectWithinBudget(m);
    // the reminder of the fixture: one "seen", the LAST call of the open, and none on a refresh
    const seen = 'POST /api/v1/me/reminder/12/seen';
    expect([for (final c in m.open) if (c.key == seen) c.key], [seen]);
    expect(m.open.last.key, seen);
    expect(m.open.where((c) => c.key != seen).map((c) => c.depth), everyElement(lessThanOrEqualTo(2))); // nothing waits for it
    expect([for (final c in m.refresh) if (c.key == seen) c.key], isEmpty);
  });
}
