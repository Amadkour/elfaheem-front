// Home v2: "My notebooks" behind the top bar's notebook button, and the folding head that hides on the way down.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_fold_head.dart';
import 'package:flutter_education_app/features/home/student/home_sections.dart';
import 'package:flutter_education_app/features/home/student/library_cabinet_page.dart';
import 'package:flutter_education_app/features/home/student/library_saves.dart';
import 'package:flutter_education_app/features/notebook/notebook_api.dart';
import 'package:flutter_education_app/features/notebook/notebooks_page.dart';
import 'package:flutter_test/flutter_test.dart';

import 'home_v2_fixtures.dart';
import 'layout_harness.dart';

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() => AppConfig.lang = 'ar');

  test('notebookRowsOf: only course notebooks with pages, newest first, named from the home', () {
    final rows = notebookRowsOf(
      [
        NoteSummaryItem(subjectId: 1, courseId: 10, pages: 3, updatedAt: DateTime.utc(2026, 12, 1)),
        NoteSummaryItem(subjectId: 2, courseId: 11, pages: 1, updatedAt: DateTime.utc(2026, 12, 8)),
        NoteSummaryItem(subjectId: 3, courseId: null, pages: 4, updatedAt: DateTime.utc(2026, 12, 9)),
        NoteSummaryItem(subjectId: 4, courseId: 12, pages: 0, updatedAt: DateTime.utc(2026, 12, 9)),
      ],
      {10: 'الخط العربي'},
      fallback: 'دورة',
    );
    expect([for (final r in rows) r.courseId], [11, 10]);
    expect([for (final r in rows) r.title], ['دورة', 'الخط العربي']);
  });

  testWidgets('the notebooks list fits every harness size and a row opens its notebook', (tester) async {
    NotebookRow? opened;
    await expectNoLayoutErrors(
      tester,
      () => NotebooksList(
        rows: [
          NotebookRow(courseId: 1, title: 'أساسيات الخط العربي والزخرفة الإسلامية للمبتدئين والمتقدمين', pages: 12, updatedAt: DateTime.utc(2026, 12, 8)),
          const NotebookRow(courseId: 2, subjectId: 5, title: 'Algebra', pages: 1),
        ],
        onOpen: (r) => opened = r,
      ),
      act: (tester) async {
        await tester.tap(find.byKey(const ValueKey('notebooks.row.2.5')));
        expect(opened?.courseId, 2);
      },
    );
  });

  testWidgets('the cabinet: 30 courses and 30 books on as many shelves as they take, and its doors open', (tester) async {
    var add = 0;
    List<StudentShelfBook> list(String name, int n, {bool course = false}) =>
        [for (var i = 0; i < n; i++) StudentShelfBook(title: '$name $i', percent: (i * 7) % 101, course: course, onOpen: () {})];
    await expectNoLayoutErrors(
      tester,
      () => LibraryCabinetView(
          courses: list('أساسيات الخط العربي', 30, course: true), books: list('كتاب التمارين', 30), onAddCourse: () => add++),
      act: (tester) async {
        await tester.tap(find.byKey(const ValueKey('home.cabinet.add')));
        expect(add, greaterThan(0));
        expect(find.byType(StudentShelfWall), findsOneWidget);
      },
    );
    await expectNoLayoutErrors(tester, () => const LibraryCabinetView(courses: [], books: []));
    // the route: the doors swing and leave nothing over the page
    await tester.pumpWidget(layoutHost(Builder(
        builder: (context) => TextButton(
            onPressed: () => Navigator.of(context)
                .push(libraryCabinetRoute(builder: (_) => LibraryCabinetPage(courses: list('جبر', 3, course: true), books: const []))),
            child: const Text('open')))));
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(find.byType(LibraryCabinetView), findsOneWidget);
    expect(find.byKey(const ValueKey('home.cabinet.books')), findsNothing);
  });

  test('library_saved: courses (a subject, a learning course) and books parse; a bad kind is dropped', () {
    final got = HomeSavedItem.listOf(hv2SavedRaw);
    expect([for (final x in got) (x.kind, x.id)], [('course', 13), ('course', 21), ('book', 4)]);
    expect((got.first.programKind, got.first.byline, got.first.title), ('subject', 'أ. سارة', 'النحو والبلاغة'));
    expect((got.last.isCourse, got.last.byline), (false, 'م. عمر'));
    AppConfig.lang = 'en';
    expect(HomeSavedItem.listOf(hv2SavedRaw)[1].title, 'Photography basics');
  });

  testWidgets('saved spines: a bookmark, no progress on a saved course, the subject band; the shelf and the cabinet fit', (tester) async {
    final courses = [
      StudentShelfBook(title: 'الجبر', percent: 40, course: true, subject: true, onOpen: () {}),
      StudentShelfBook(title: 'النحو والبلاغة', course: true, subject: true, saved: true, onOpen: () {}),
      StudentShelfBook(title: 'أساسيات التصوير', course: true, saved: true, onOpen: () {}),
    ];
    final books = [
      StudentShelfBook(title: 'كتاب التمارين', onOpen: () {}),
      StudentShelfBook(title: 'مرجع النحو', saved: true, onOpen: () {}),
    ];
    expect(studentShelfKind(courses[0]), 'hv2_kind_subject'.tr);
    expect(studentShelfKind(courses[2]), 'hv2_kind_course'.tr);
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(child: StudentShelfCard(books: books, courses: courses, onAll: () {}, onAdd: () {})),
      act: (tester) async {
        expect(find.byType(StudentSavedMark), findsWidgets);
      },
    );
    await expectNoLayoutErrors(
      tester,
      () => LibraryCabinetView(courses: courses, books: books),
      act: (tester) async {
        expect(find.byType(StudentSavedMark), findsNWidgets(3));
        expect(find.text('0%'), findsNothing, reason: 'a saved course has no progress figure');
      },
    );
  });

  testWidgets('the "Add to my library" toggle: both states fit, a tap reaches the callback, busy disables it', (tester) async {
    var taps = 0;
    for (final saved in [false, true]) {
      await expectNoLayoutErrors(
        tester,
        () => Align(alignment: AlignmentDirectional.topStart, child: LibrarySaveToggle(saved: saved, onTap: () => taps++)),
        act: (tester) async {
          await tester.tap(find.byType(LibrarySaveToggle));
          expect(find.text(saved ? 'hv2_lib_in'.tr : 'hv2_lib_add'.tr), findsOneWidget);
        },
      );
    }
    expect(taps, greaterThan(0));
    final before = taps;
    await expectNoLayoutErrors(tester, () => LibrarySaveToggle(saved: false, busy: true, expand: true, onTap: () => taps++),
        act: (tester) async => tester.tap(find.byType(LibrarySaveToggle), warnIfMissed: false));
    expect(taps, before);
  });

  testWidgets('AppFoldHead(hideOnScroll): the bar leaves on the way down and returns on the first scroll up', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(layoutHost(
      AppFoldHead(
        hideOnScroll: true,
        toolbar: (context, fold) => const Text('bar', key: ValueKey('bar')),
        hero: const SizedBox(height: 120),
        body: Column(children: [for (var i = 0; i < 40; i++) SizedBox(height: 80, child: Text('row $i'))]),
      ),
      scaffold: true,
    ));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    double barTop() => tester.getTopLeft(find.byKey(const ValueKey('bar'))).dy;
    final shown = barTop();
    expect(shown, greaterThanOrEqualTo(0));
    // down, past the head: away
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(barTop(), lessThan(0));
    // a little up: back
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 60));
    await tester.pumpAndSettle();
    expect(barTop(), closeTo(shown, .5));
    // without the flag it never leaves
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(layoutHost(AppFoldHead(
      toolbar: (context, fold) => const Text('bar', key: ValueKey('bar')),
      hero: const SizedBox(height: 120),
      body: Column(children: [for (var i = 0; i < 40; i++) SizedBox(height: 80, child: Text('row $i'))]),
    )));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(barTop(), closeTo(shown, .5));
  });
}
