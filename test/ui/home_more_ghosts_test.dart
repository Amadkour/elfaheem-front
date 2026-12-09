// Home v2: a row's "More" is a ghost of the row's own card (a dashed outline), never a generic button. Each ghost
// keeps its key and its destination, and fits every harness size.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_dashed.dart';
import 'package:flutter_education_app/features/home/student/home_market.dart';
import 'package:flutter_education_app/features/home/student/home_sections.dart';
import 'package:flutter_test/flutter_test.dart';

import 'home_v2_fixtures.dart';
import 'layout_harness.dart';

// two books, so the lazy books row builds its last cover
const _keys = ['home.teachers.more', 'home.explore.all', 'home.subjects.all', 'home.books.more'];

Widget _rows({VoidCallback? onTeachers, VoidCallback? onCourses, VoidCallback? onSubjects, VoidCallback? onBooks}) => SingleChildScrollView(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        HomeTeachersStrip(teachers: hv2Teachers(), onOpen: (_) {}, onMore: onTeachers ?? () {}),
        HomeExploreGrid(courses: hv2Explore, onOpen: (_) {}, onAll: onCourses ?? () {}),
        HomeSubjectBadges(categories: hv2Subjects(), onOpen: (_) {}, onAll: onSubjects ?? () {}),
        HomeBooksRow(books: hv2Books.take(2).toList(), kindLabel: (k) => k, onOpen: (_) {}, onMore: onBooks ?? () {}),
      ]),
    );

void main() {
  setUpAll(() {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  });
  setUp(() => AppConfig.lang = 'ar');

  test('appDashPath cuts a closed outline into whole dashes', () {
    final dashes = appDashPath(Path()..addRect(const Rect.fromLTWH(0, 0, 100, 100)), dash: 6, gap: 4);
    final pieces = dashes.computeMetrics().toList();
    // 400 around at a 10 step: 40 dashes, each 6 long
    expect(pieces.length, 40);
    expect(pieces.every((m) => (m.length - 6).abs() < .01), isTrue);
  });

  testWidgets('every row ends with a dashed ghost of its own card, at every harness size', (tester) async {
    await expectNoLayoutErrors(
      tester,
      _rows,
      act: (tester) async {
        for (final k in _keys) {
          final ghost = find.byKey(ValueKey(k), skipOffstage: false);
          expect(ghost, findsOneWidget, reason: k);
          // drawn dashed: an AppDashedBox above the tap target
          expect(find.ancestor(of: ghost, matching: find.byType(AppDashedBox, skipOffstage: false)), findsWidgets, reason: k);
        }
        // the generic "More" words are gone; each ghost says what it leads to
        expect(find.text('hv2_more'.tr), findsNothing);
        expect(find.text('hv2_more_teachers'.tr), findsOneWidget);
        expect(find.text('hv2_explore_all'.tr), findsOneWidget);
        expect(find.text('sa_explore_all_subjects'.tr), findsOneWidget);
      },
    );
  });

  testWidgets('each ghost opens its own destination and is a button with its label', (tester) async {
    final hits = <String>[];
    await tester.pumpWidget(layoutHost(_rows(
      onTeachers: () => hits.add('teachers'),
      onCourses: () => hits.add('courses'),
      onSubjects: () => hits.add('subjects'),
      onBooks: () => hits.add('books'),
    )));
    await tester.pump();
    for (final k in _keys) {
      await tester.ensureVisible(find.byKey(ValueKey(k)));
      await tester.pump();
      await tester.tap(find.byKey(ValueKey(k)));
    }
    expect(hits, ['teachers', 'courses', 'subjects', 'books']);
    expect(find.bySemanticsLabel('hv2_more_teachers'.tr), findsOneWidget);
    expect(find.bySemanticsLabel('hv2_books_more_all'.tr), findsOneWidget);
    // a ghost is at least as large as the touch minimum
    for (final k in _keys) {
      final s = tester.getSize(find.byKey(ValueKey(k)));
      expect(s.shortestSide, greaterThanOrEqualTo(48), reason: k);
    }
  });

  testWidgets('the bookcase: "Show all" is the bottom shelf\'s last book, a dashed spine', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        child: StudentShelfCard(
          courses: [for (var i = 0; i < 12; i++) StudentShelfBook(title: 'جبر $i', percent: 40, course: true, onOpen: () {})],
          books: [for (var i = 0; i < 12; i++) StudentShelfBook(title: 'كتاب $i', onOpen: () {})],
          onStore: () {},
          onAll: () {},
          onAdd: () {},
          onGame: () {},
        ),
      ),
      act: (tester) async {
        final all = find.byKey(const ValueKey('home.library.all'));
        expect(all, findsOneWidget);
        expect(find.descendant(of: all, matching: find.byType(AppDashedBox)), findsOneWidget);
      },
    );
  });
}
