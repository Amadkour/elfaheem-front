// Gov timetable: the group-size editor — the pure totals, the field parsing, the save call, and the layout.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_groups.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_models.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_wizard.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

GoTtGroupRow _r(int id, int course, String kind, int size, [String g = '']) =>
    GoTtGroupRow(id: id, courseId: course, title: 'Databases — $kind', kind: kind, size: size, groups: g.isEmpty ? const [] : [g]);

void main() {
  setUp(() => AppConfig.lang = 'ar');

  test('totals: sections against the lecture, edits laid over', () {
    final rows = [_r(1, 7, 'lecture', 50), _r(2, 7, 'section', 25, 'S1'), _r(3, 7, 'section', 25, 'S2'), _r(4, 8, 'lecture', 40)];
    var t = goTtGroupTotals(rows);
    expect(t.length, 2);
    expect(t[0].mismatch, isFalse);
    expect(t[1].hasSections, isFalse);
    t = goTtGroupTotals(rows, {2: 30});
    expect(t[0].sections, 55);
    expect(t[0].mismatch, isTrue);
    expect(t[0].diff, 5);
    expect(goTtGroupTotals(rows, {2: 30, 3: 20})[0].mismatch, isFalse);
  });

  test('a size is a whole number of at least 1', () {
    expect(goTtParseSize(' 12 '), 12);
    expect(goTtParseSize('0'), isNull);
    expect(goTtParseSize('-2'), isNull);
    expect(goTtParseSize('x'), isNull);
    expect(goTtParseSize(''), isNull);
  });

  test('a preflight line and a finding carry the course of the notice', () {
    final l = GoTtPreflightLine.fromJson({'code': 'split_mismatch', 'severity': 'warning', 'text_ar': 'أ', 'fix': {'kind': 'open_course', 'course_id': 7}});
    expect(l.courseId, 7);
    expect(GoTtFinding.fromJson({'code': 'split_mismatch', 'fix': {'kind': 'open_course', 'course_id': 9}}).courseId, 9);
  });

  testWidgets('saving sends only the changed sizes; the total shows', (tester) async {
    Map<int, int>? sent;
    bool? allowed;
    final rows = [_r(1, 7, 'lecture', 50), _r(2, 7, 'section', 25, 'S1'), _r(3, 7, 'section', 25, 'S2')];
    await tester.pumpWidget(layoutHost(GoTtGroupSizesBody(rows: rows, canAllow: true, onSave: (s, a) {
      sent = s;
      allowed = a;
    })));
    await tester.enterText(find.byKey(const ValueKey('gs-2')).first, '30');
    await tester.pump();
    expect(find.textContaining('55'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('gs-allow')));
    expect(sent, {2: 30});
    expect(allowed, isTrue);
    await tester.enterText(find.byKey(const ValueKey('gs-2')).first, '0');
    await tester.pump();
    sent = null;
    await tester.tap(find.byKey(const ValueKey('gs-save')));
    expect(sent, isNull, reason: 'an invalid size cannot be saved');
  });

  testWidgets('layout at every size and language', (tester) async {
    final rows = [
      _r(1, 7, 'lecture', 500),
      for (var i = 0; i < 6; i++) _r(10 + i, 7, 'section', 80, 'مجموعة طويلة جدًا لاختبار الالتفاف ${i + 1}'),
      _r(30, 8, 'lecture', 40),
      _r(31, 8, 'lab', 20, 'LAB1'),
    ];
    await expectNoLayoutErrors(tester, () => GoTtGroupSizesBody(rows: rows, error: 'مجموع مجموعات المقرر لا يساوي عدد الطلاب.', canAllow: true, remaining: const ['فرق متبقٍّ'], onSave: (_, _) {}));
  });
}
