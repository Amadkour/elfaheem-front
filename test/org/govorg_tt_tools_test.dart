// Gov timetable tools: the one-day substitute sheet, the breaks / days-off page and the merge banner.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_groups.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_tools.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

const _meetings = [GoTtSubMeeting(key: 'ga1.1', title: 'قواعد البيانات — محاضرة', start: '08:00', end: '09:30', instructor: 'د. سارة', substitute: 'د. أحمد عبد الرحمن')];
const _data = GoTtConstraints(
  days: ['saturday', 'sunday', 'monday', 'tuesday', 'wednesday', 'thursday'],
  periods: [(id: 1, label: 'الفترة الأولى', breakAfter: false), (id: 2, label: 'الفترة الثانية', breakAfter: true)],
  staff: [(id: 7, name: 'د. أحمد عبد الرحمن محمد السيد', off: {'sunday'})],
);

void main() {
  setUp(() => AppConfig.lang = 'ar');

  testWidgets('substitute sheet lays out on every size', (tester) async {
    await expectNoLayoutErrors(tester, () => const GoTtSubstituteBody(date: '2026-12-27', meetings: _meetings, people: [(id: 3, name: 'د. منى')], selected: 'ga1.1', teacher: 3, error: 'غير متاح'));
  });

  testWidgets('constraints page lays out and saves only what changed', (tester) async {
    await expectNoLayoutErrors(tester, () => GoTtConstraintsBody(data: _data, onSave: (_, _) async {}));
    List<int>? breaks;
    List<Map<String, dynamic>>? staff;
    await tester.pumpWidget(layoutHost(GoTtConstraintsBody(data: _data, onSave: (b, s) async {
      breaks = b;
      staff = s;
    })));
    await tester.tap(find.byKey(const ValueKey('con-7-monday')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('con-save')));
    await tester.tap(find.byKey(const ValueKey('con-save')));
    await tester.pump();
    expect(breaks, [2]);
    expect(staff!.single['user_id'], 7);
    expect(staff!.single['days_off'], unorderedEquals(['sunday', 'monday']));
  });

  testWidgets('a merge suggestion offers one tap', (tester) async {
    GoTtMerge? tapped;
    const m = GoTtMerge(text: 'المجموعتان S1 وS2 صغيرتان ويمكن دمجهما', courseId: 7, ids: [1, 2]);
    await tester.pumpWidget(layoutHost(GoTtGroupSizesBody(rows: const [], merges: const [m], onMerge: (x) => tapped = x, onSave: (_, _) {})));
    await tester.tap(find.text('ادمج'));
    expect(tapped?.ids, [1, 2]);
  });
}
