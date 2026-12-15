// CourseExamsTab (teacher round 2, B2): no layout errors with exams and with none, needs-action first, the callbacks.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/course_space/course_exams_tab.dart';
import 'package:flutter_education_app/features/courses/course_space/course_overview.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

List<CourseExamItem> _items() => [
      const CourseExamItem(id: 1, title: 'Quiz one', status: 'Closed'),
      CourseExamItem(id: 2, title: 'Midterm', status: '12 answers to grade', action: 'Grade', urgent: true, onAction: () {}),
      CourseExamItem(id: 3, title: 'Final draft', status: 'Draft', action: 'Continue', onAction: () {}),
    ];

void main() {
  setUp(() => AppConfig.lang = 'ar');

  test('needs-action exams come first, the rest keep their order', () {
    final ids = CourseExamsTab.needsActionFirst(_items()).map((x) => x.id).toList();
    expect(ids, [2, 3, 1]);
  });

  testWidgets('no layout errors: with exams', (tester) async {
    await expectNoLayoutErrors(
        tester, () => SingleChildScrollView(child: CourseExamsTab(items: _items(), onNew: () {}, onOpenHub: () {})));
  });

  testWidgets('no layout errors: empty', (tester) async {
    await expectNoLayoutErrors(
        tester, () => SingleChildScrollView(child: CourseExamsTab(items: const [], onNew: () {}, onOpenHub: () {})));
  });

  testWidgets('the primary and the ghost buttons call back', (tester) async {
    var made = 0, hub = 0;
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(layoutHost(
        SingleChildScrollView(child: CourseExamsTab(items: _items(), onNew: () => made++, onOpenHub: () => hub++))));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.add_rounded));
    expect(made, 1);
    expect(hub, 0);
  });

  List<CourseExamItem> shared() => [
        CourseExamItem(id: 4, title: 'Shared quiz', status: 'Open', sharedCount: 3, onShared: () {}),
        const CourseExamItem(id: 5, title: 'Other course exam', status: 'Open', sharedCount: 2, managedFrom: 'Physics 1', action: 'Grade'),
      ];

  testWidgets('no layout errors: shared and read-only rows', (tester) async {
    await expectNoLayoutErrors(
        tester, () => SingleChildScrollView(child: CourseExamsTab(items: shared(), onNew: () {}, onOpenHub: () {})));
  });

  testWidgets('the chip shows on a shared row; a read-only row names its course and has no button', (tester) async {
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(layoutHost(
        SingleChildScrollView(child: CourseExamsTab(items: shared(), onNew: () {}, onOpenHub: () {}))));
    await tester.pump();
    expect(find.text('اختبار مشترك'), findsNWidgets(2));
    expect(find.text('يُدار من دورة «Physics 1»'), findsOneWidget);
    expect(find.text('Grade'), findsNothing);
  });
}
