// Home v2: the bookcase (StudentShelfCard). The rules of a shelf, the wave, and the case at every harness size.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/home/student/home_sections.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

StudentShelfCard _case({int courses = 30, int books = 30, VoidCallback? onAll, VoidCallback? onAdd, VoidCallback? onGame, ValueChanged<int>? onOpen}) =>
    StudentShelfCard(
      courses: [
        for (var i = 0; i < courses; i++)
          StudentShelfBook(title: i.isEven ? 'أساسيات الخط العربي والزخرفة $i' : 'جبر $i', percent: (i * 13) % 101, course: true, onOpen: () => onOpen?.call(i)),
      ],
      books: [for (var i = 0; i < books; i++) StudentShelfBook(title: 'كتاب التمارين المصوّر $i', suggested: i == 1, onOpen: () {})],
      onStore: () {},
      onAll: onAll ?? () {},
      onAdd: onAdd ?? () {},
      onGame: onGame ?? () {},
    );

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() => AppConfig.lang = 'ar');
  _grandMain();

  test('studentShelfFit: the slots take their place first, and one spine always stands', () {
    // 300 wide, 40 + 8: six spines alone, four once the add slot and the game stand
    expect(studentShelfFit(300, spine: 40, gap: 8), 6);
    expect(studentShelfFit(300, spine: 40, gap: 8, slots: 2), 4);
    expect(studentShelfFit(20, spine: 40, gap: 8, slots: 2), 1);
  });

  test('studentShelfRows: never fewer than two shelves, as many as the books take above that', () {
    expect([for (final n in [0, 1, 6, 12, 13, 60]) studentShelfRows(n, 6)], [2, 2, 2, 2, 3, 10]);
  });

  test('studentShelfWave: between 0 and 1, at rest at the start, each book behind the one before', () {
    expect(studentShelfWave(0, 0), closeTo(0, .02));
    expect(studentShelfWave(.5, 0), closeTo(1, .02));
    for (var i = 0; i < 6; i++) {
      for (var t = 0.0; t <= 1; t += .05) {
        expect(studentShelfWave(t, i), inInclusiveRange(-.01, 1.01));
      }
      // book i is where book 0 was one lag ago
      expect(studentShelfWave(.5 + i * StuHome.waveLag, i), closeTo(1, .02));
    }
  });

  testWidgets('30 + 30 never overflow; the rest is behind "Show all", with the add slot and a game on each shelf', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(child: _case()),
      act: (tester) async {
        expect(find.byKey(const ValueKey('home.library.all')), findsOneWidget);
        expect(find.byKey(const ValueKey('home.library.add')), findsOneWidget);
        expect(find.byKey(const ValueKey('home.library.game')), findsNWidgets(2));
      },
    );
  });

  testWidgets('a tap opens the book, the slots and "Show all" answer, and an empty library still draws the whole case', (tester) async {
    var opened = -1, all = 0, add = 0, game = 0;
    await tester.pumpWidget(layoutHost(SingleChildScrollView(child: _case(courses: 2, books: 1, onOpen: (i) => opened = i, onAll: () => all++, onAdd: () => add++, onGame: () => game++))));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel(RegExp('^جبر 1')));
    expect(opened, 1);
    await tester.tap(find.byKey(const ValueKey('home.library.add')));
    await tester.tap(find.byKey(const ValueKey('home.library.game')).first);
    await tester.tap(find.byKey(const ValueKey('home.library.all')));
    expect((add, game, all), (1, 1, 1));

    await tester.pumpWidget(layoutHost(SingleChildScrollView(child: _case(courses: 0, books: 0))));
    await tester.pump();
    expect(find.byKey(const ValueKey('home.library.browse')), findsOneWidget);
    expect(find.byKey(const ValueKey('home.library.all')), findsNothing);
  });

  testWidgets('Reduce motion: the wave never starts', (tester) async {
    await tester.pumpWidget(layoutHost(
        MediaQuery(data: const MediaQueryData(size: Size(390, 800), disableAnimations: true), child: SingleChildScrollView(child: _case(courses: 3, books: 2)))));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });
}

// The teacher's shelf and the grand cabinet (L1): the kind at the foot, a status at the head, face-out covers.
List<StudentShelfBook> _teacher(int courses, int books) => [
      for (var i = 0; i < courses; i++)
        StudentShelfBook(
          title: i.isEven ? 'أساسيات الخط العربي والزخرفة الإسلامية للمبتدئين $i' : 'جبر $i',
          course: true,
          subject: i % 5 == 0,
          kindAtFoot: true,
          ribbon: i % 3 == 0 ? 'مسودة' : null,
          foot: '${i * 41}',
          footIcon: Icons.people_alt_rounded,
          footLabel: '${i * 41} students',
          onOpen: () {},
        ),
      for (var i = 0; i < books; i++)
        StudentShelfBook(
          title: 'Illustrated workbook of exercises, second edition $i',
          kindAtFoot: true,
          kindLabel: i.isEven ? 'Book' : null,
          ribbon: i == 2 ? 'In review' : null,
          foot: '${i * 3}',
          footIcon: Icons.shopping_bag_rounded,
          onOpen: () {},
        ),
    ];

void _grandMain() {
  test('studentGrandFit: fit at the minimum, then stretch to fill the shelf, never past the maximum', () {
    final phone = studentGrandFit(264, min: StuHome.grandCoverMinPhone, max: StuHome.grandCoverMaxPhone, gap: StuHome.grandGapPhone);
    expect(phone.fit, 2);
    expect(phone.width, closeTo(126, .01));
    final wide = studentGrandFit(1012, min: StuHome.grandCoverMin, max: StuHome.grandCoverMax, gap: StuHome.grandGap);
    expect(wide.fit, 5);
    expect(wide.width, closeTo(189.6, .01));
    expect(studentGrandFit(150, min: 112, max: 168, gap: 12).width, 150);
    expect(studentGrandFit(170, min: 112, max: 168, gap: 12).width, 168);
  });

  testWidgets('grand cabinet: 30 + 30 covers fit; a draft wears its status at the head and the kind at the foot', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(child: StudentShelfWall(books: _teacher(30, 30), grand: true)),
      act: (tester) async {
        expect(find.byKey(const ValueKey('home.shelf.gilt')), findsNothing);
        final status = find.byKey(const ValueKey('home.shelf.status')).first;
        final cover = find.ancestor(of: status, matching: find.byType(InkWell)).first;
        final kind = find.descendant(of: cover, matching: find.byKey(const ValueKey('home.shelf.kind')));
        expect(kind, findsOneWidget);
        expect(tester.getTopLeft(status).dy, closeTo(tester.getTopLeft(cover).dy, .01));
        expect(tester.getBottomLeft(kind).dy, closeTo(tester.getBottomLeft(cover).dy, .01));
        // every cover is one button of 48 or more, with the spine's spoken label
        for (final e in find.byType(InkWell).evaluate().take(8)) {
          final s = tester.getSize(find.byWidget(e.widget));
          expect(s.width >= 48 && s.height >= 48, isTrue);
        }
        expect(find.bySemanticsLabel(RegExp('^جبر 1, ${RegExp.escape('hv2_kind_course'.tr)}, 41 students\$')), findsOneWidget);
      },
    );
  });

  testWidgets('teacher spines (kindAtFoot): status at the head, kind at the foot, no gilt lines; the student spine keeps them', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(child: StudentShelfWall(books: _teacher(30, 30))),
      act: (tester) async {
        expect(find.byKey(const ValueKey('home.shelf.gilt')), findsNothing);
      },
    );
    // the student's store book without progress still wears the gilt lines under its title
    await tester.pumpWidget(layoutHost(SingleChildScrollView(child: StudentShelfWall(books: [StudentShelfBook(title: 'كتاب', onOpen: () {})]))));
    await tester.pump();
    expect(find.byKey(const ValueKey('home.shelf.gilt')), findsOneWidget);
    // and a teacher's draft course: the status band is above the title, the kind band is the last thing at the foot
    await tester.pumpWidget(layoutHost(SingleChildScrollView(child: StudentShelfWall(books: _teacher(1, 0)))));
    await tester.pump();
    final kind = find.text('hv2_kind_subject'.tr);
    final draft = find.text('مسودة');
    expect(tester.getTopLeft(draft).dy, lessThan(tester.getTopLeft(find.text('0')).dy));
    expect(tester.getTopLeft(kind).dy, greaterThan(tester.getTopLeft(find.text('0')).dy));
  });
}
