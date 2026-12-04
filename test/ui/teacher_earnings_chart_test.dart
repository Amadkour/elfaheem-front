// The monthly net earnings of the payouts page: rows grouped by month (refunds left out), the month split by course,
// and the card through the layout harness.
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/profile/teacher/payout/teacher_earnings_chart.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

Map<String, dynamic> _row(String at, double net, {int? course, String status = 'pending'}) => {
      'earned_at': at,
      'net_amount': net,
      'course_id': course,
      'course_name': course == null ? null : 'Course $course',
      'status': status,
    };

void main() {
  setUp(() => AppConfig.lang = 'en');

  test('groups the rows by month, oldest first, without refunds', () {
    final months = earningsByMonth([
      _row('2026-11-03T09:00:00', 100, course: 1),
      _row('2026-11-20T09:00:00', 50, course: 2),
      _row('2026-11-21T09:00:00', 30),
      _row('2026-11-22T09:00:00', 999, course: 1, status: 'refunded'),
      _row('2026-09-10T09:00:00', 70, course: 1),
      _row('2025-01-10T09:00:00', 70, course: 1),
    ], count: 3, now: DateTime(2026, 11, 25));
    expect([for (final m in months) m.month.month], [9, 10, 11]);
    expect([for (final m in months) m.total], [70, 0, 180]);
    expect(months.last.byCourse[1]!.$2, 100);
    expect(months.last.byCourse[0]!.$2, 30);
  });

  test('compact figures', () {
    expect(earningsCompact(7600), '7.6K');
    AppConfig.lang = 'ar';
    expect(earningsCompact(7600), '7.6 ألف');
    expect(earningsCompact(608), '608');
  });

  testWidgets('the card lays out on every size', (t) async {
    final now = DateTime(2026, 11, 25);
    await expectNoLayoutErrors(
      t,
      () => TeacherEarningsCard(
        now: now,
        rows: [
          for (var i = 0; i < 12; i++) _row(DateTime.utc(2026, 11 - i, 3).toIso8601String(), 1000.0 * (i + 1), course: i % 3),
        ],
      ),
    );
    await expectNoLayoutErrors(t, () => TeacherEarningsCard(now: now, rows: const []));
  });
}
