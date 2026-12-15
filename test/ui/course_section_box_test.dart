import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/course_space/course_section_box.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _long = 'عنوان طويل جدا جدا لقسم في سطح الدورة يمتد على أكثر من سطر Very long section title that wraps';

void main() {
  setUp(() => AppConfig.lang = 'ar');

  testWidgets('the stack lays out, closed and open, at every size', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: CourseSectionStack(children: [
          CourseSectionBox(
              icon: Icons.groups, title: _long, count: 120, actionLabel: 'Add', onAction: () {},
              summary: const Text('summary'), builder: (_) => const Text('body')),
          CourseSectionBox(icon: Icons.rule, title: _long, initiallyOpen: true, builder: (_) => const Text('open body')),
        ]),
      ),
    );
  });

  testWidgets('a closed box never calls its builder; open() builds it', (tester) async {
    var calls = 0;
    final key = GlobalKey<CourseSectionBoxState>();
    await tester.pumpWidget(layoutHost(CourseSectionBox(
        key: key, icon: Icons.route, title: 'Path', builder: (_) { calls++; return const Text('inside'); })));
    expect(calls, 0);
    key.currentState!.open();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(calls, greaterThan(0));
    expect(find.text('inside'), findsOneWidget);
    key.currentState!.close();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('inside'), findsNothing);
  });

  testWidgets('the segment lays out and builds only the open child', (tester) async {
    final built = <int>[];
    await expectNoLayoutErrors(
      tester,
      () => CourseSegment(
        items: const [
          CourseSegmentItem(label: _long, icon: Icons.groups, count: 1200),
          CourseSegmentItem(label: 'B'),
          CourseSegmentItem(label: 'C'),
        ],
        builder: (_, i) { built.add(i); return Text('child$i'); },
      ),
    );
    expect(built.toSet(), {0});
  });

  testWidgets('tapping a segment swaps the one child', (tester) async {
    await tester.pumpWidget(layoutHost(CourseSegment(
      items: const [CourseSegmentItem(label: 'One'), CourseSegmentItem(label: 'Two')],
      builder: (_, i) => Text('child$i'),
    )));
    expect(find.text('child0'), findsOneWidget);
    await tester.tap(find.text('Two'));
    await tester.pump();
    expect(find.text('child0'), findsNothing);
    expect(find.text('child1'), findsOneWidget);
  });
}
