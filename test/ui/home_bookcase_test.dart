// Home v2: the bookcase (StudentShelfCard). The rules of a shelf, the wave, and the case at every harness size.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/home/student/home_sections.dart';
import 'package:flutter_education_app/features/home/student/library_cabinet_page.dart' show playCabinetDoors;
import 'package:flutter_education_app/features/home/student/shelf_layout.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'layout_harness.dart';

StudentShelfCard _case({int courses = 30, int books = 30, VoidCallback? onAll, VoidCallback? onAdd, VoidCallback? onGame, ValueChanged<int>? onOpen, bool? horizontal}) =>
    StudentShelfCard(
      horizontal: horizontal,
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

  test('studentShelfLeans: about one in five, never the first or the last, never two side by side', () {
    var leaning = 0;
    for (var seed = 0; seed < 40; seed++) {
      final row = [for (var i = 0; i < 12; i++) studentShelfLeans(i, 12, seed: seed * 31)];
      expect(row.first || row.last, isFalse);
      for (var i = 1; i < row.length; i++) {
        expect(row[i] && row[i - 1], isFalse);
      }
      leaning += row.where((x) => x).length;
      for (var i = 0; i < 12; i++) {
        expect(studentShelfLeanSide(i, seed: seed).abs(), 1);
      }
    }
    expect(leaning / (40 * 12), inInclusiveRange(.08, .3));
  });

  testWidgets('grand cabinet: 30 + 30 covers fit; a draft wears a flat tab inside its head and the kind ribbon hangs from it', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(child: StudentShelfWall(books: _teacher(30, 30), grand: true)),
      act: (tester) async {
        expect(find.byKey(const ValueKey('home.shelf.gilt')), findsNothing);
        final status = find.byKey(const ValueKey('home.shelf.status')).first;
        final book = find.ancestor(of: status, matching: find.byType(MergeSemantics)).first;
        final cover = find.descendant(of: book, matching: find.byType(InkWell));
        final kind = find.descendant(of: book, matching: find.byKey(const ValueKey('home.shelf.kind')));
        expect(kind, findsOneWidget);
        // the tab lies flat inside the head (no overhang); the ribbon hangs from the head, never at the foot
        expect(tester.getRect(status).top, greaterThan(tester.getRect(cover).top));
        expect(tester.getRect(status).bottom, lessThan(tester.getRect(cover).center.dy));
        expect(tester.getRect(kind).top, closeTo(tester.getRect(cover).top, 1.5));
        expect(tester.getRect(kind).bottom, lessThan(tester.getRect(cover).center.dy));
        // every cover is one button of 48 or more, with the spine's spoken label
        for (final e in find.byType(InkWell).evaluate().take(8)) {
          final s = tester.getSize(find.byWidget(e.widget));
          expect(s.width >= 48 && s.height >= 48, isTrue);
        }
        expect(find.bySemanticsLabel(RegExp('^جبر 1, ${RegExp.escape('hv2_kind_course'.tr)}, 41 students\$')), findsOneWidget);
      },
    );
  });

  testWidgets('teacher spines (kindAtFoot): the kind on a strip at the physical left, the status at its head, the title along the rest; no gilt lines', (tester) async {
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
    // and a teacher's draft course, in both directions: the kind flag hangs at the physical left, the status flag at the right;
    // the title runs the whole height between them; no figure on the spine
    for (final dir in TextDirection.values) {
      await tester.pumpWidget(layoutHost(Directionality(
          textDirection: dir, child: SingleChildScrollView(child: StudentShelfWall(books: _teacher(1, 0))))));
      await tester.pump();
      final spine = tester.getRect(find.byType(InkWell).first);
      final status = tester.getRect(find.byKey(const ValueKey('home.shelf.status')));
      final kind = tester.getRect(find.byKey(const ValueKey('home.shelf.kind')));
      // the kind flag hangs at the physical left, its twin (the status) at the physical right, both from the head
      expect(kind.left, greaterThan(spine.left));
      expect(kind.left, lessThan(spine.left + spine.width / 4));
      expect(status.right, lessThan(spine.right));
      expect(status.right, greaterThan(spine.right - spine.width / 4));
      expect(status.top, closeTo(spine.top, 1.5));
      expect(kind.top, closeTo(spine.top, 1.5));
      expect(kind.bottom, lessThan(spine.top + spine.height / 2));
      expect(kind.width, lessThan(spine.width / 2));
      final title = tester.getRect(find.descendant(of: find.byType(InkWell).first, matching: find.byType(RotatedBox)).first);
      expect(title.left, greaterThanOrEqualTo(kind.right - .5));
      expect(title.right, lessThanOrEqualTo(status.left + .5));
      expect(title.height, greaterThan(spine.height * .8));
      expect(find.text('0'), findsNothing);
    }
  });

  testWidgets('the large bookcase (the teacher home): 30 + 30 fit with leaning spines; a lean straightens under a pointer', (tester) async {
    StudentShelfCard large() => StudentShelfCard(large: true, courses: _teacher(30, 0), books: _teacher(0, 30), onAll: () {}, onAdd: () {}, onStore: () {});
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: large()));
    await tester.pumpWidget(layoutHost(MediaQuery(
        data: const MediaQueryData(size: Size(1400, 900)), child: SingleChildScrollView(child: SizedBox(width: 1200, child: large())))));
    await tester.pump();
    final lean = find.byKey(const ValueKey('home.shelf.lean'));
    expect(lean, findsWidgets);
    final r = tester.widget<AnimatedRotation>(lean.first);
    expect(r.turns.abs(), greaterThan(0));
    final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await g.addPointer(location: tester.getCenter(lean.first));
    await tester.pump();
    await g.moveTo(tester.getCenter(lean.first));
    await tester.pumpAndSettle();
    expect(tester.widget<AnimatedRotation>(lean.first).turns, 0);
    await g.removePointer();
  });

  group('the layout switch (upright / lying books)', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      ShelfLayout.instance.resetForTest();
    });

    for (final (courses, books) in [(30, 30), (2, 1), (0, 3)]) {
      testWidgets('lying books, $courses + $books: never overflow, with the slots and "Show all"', (tester) async {
        await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: _case(courses: courses, books: books, horizontal: true)));
      });
    }

    testWidgets('the large (teacher) case lies flat too', (tester) async {
      await expectNoLayoutErrors(
          tester,
          () => SingleChildScrollView(
              child: StudentShelfCard(large: true, horizontal: true, courses: _teacher(30, 0), books: _teacher(0, 30), onAll: () {}, onAdd: () {}, onStore: () {})));
    });

    for (final w in [390.0, 360.0, 320.0]) {
      testWidgets('the student home case (large, one course) lying at $w px still shows its book', (tester) async {
        tester.view.physicalSize = Size(w, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(layoutHost(
            SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: StudentShelfCard(
                    large: true,
                    horizontal: true,
                    courses: [StudentShelfBook(title: 'دورة الفيزياء', course: true, onOpen: () {})],
                    books: const [],
                    onAll: () {},
                    onAdd: () {},
                    onGame: () {},
                    onStore: () {})),
            scale: 1));
        await tester.pump();
        expect(find.textContaining('دورة الفيزياء'), findsWidgets);
      });
    }

    testWidgets('the head switches the layout and keeps it for the person', (tester) async {
      await tester.pumpWidget(layoutHost(SingleChildScrollView(child: _case(courses: 3, books: 3))));
      await tester.pump();
      final toggle = find.byKey(const ValueKey('home.library.layout'));
      expect(toggle, findsOneWidget);
      expect(find.byTooltip('وضع الكتب بالعرض'), findsOneWidget);
      final upright = tester.getSize(find.byType(StudentShelfCard)).height;
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(ShelfLayout.instance.value, isTrue);
      expect(find.byTooltip('وضع الكتب بالطول'), findsOneWidget);
      // face-out covers stand taller than the spines
      expect(tester.getSize(find.byType(StudentShelfCard)).height, greaterThan(upright));
      expect((await SharedPreferences.getInstance()).getString(ShelfLayout.keyFor(null)), ShelfLayout.horizontal);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(ShelfLayout.instance.value, isFalse);
    });

    testWidgets('an empty case has no switch', (tester) async {
      await tester.pumpWidget(layoutHost(SingleChildScrollView(child: _case(courses: 0, books: 0))));
      await tester.pump();
      expect(find.byKey(const ValueKey('home.library.layout')), findsNothing);
    });

    testWidgets('the cabinet doors play over the window once and leave; none under Reduce motion', (tester) async {
      late BuildContext ctx;
      await tester.pumpWidget(layoutHost(Builder(builder: (c) {
        ctx = c;
        return const SizedBox.expand();
      })));
      playCabinetDoors(ctx);
      await tester.pump();
      expect(find.byType(Transform), findsWidgets);
      final during = tester.widgetList(find.byType(IgnorePointer)).length;
      await tester.pumpAndSettle();
      expect(tester.widgetList(find.byType(IgnorePointer)).length, lessThan(during));
      await tester.pumpWidget(layoutHost(MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(builder: (c) {
            ctx = c;
            return const SizedBox.expand();
          }))));
      final before = tester.widgetList(find.byType(IgnorePointer)).length;
      playCabinetDoors(ctx);
      await tester.pump();
      expect(tester.widgetList(find.byType(IgnorePointer)).length, before);
    });
  });
}
