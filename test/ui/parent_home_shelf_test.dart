// The parent home's bookcase (parent_home_shelf.dart): one shelf per child, the plaque, the knob, the payload.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/parent/parent_home_shelf.dart';
import 'package:flutter_education_app/features/parent/parent_overview.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

List<ParentChildOverview> _kids(int n, int courses) => [
      for (var k = 0; k < n; k++)
        ParentChildOverview.fromJson({
          'child': {'id': 100 + k, 'name': k.isEven ? 'عبد الرحمن محمد أحمد الشريف $k' : 'Sara $k'},
          // the second child has no course: an empty shelf
          'books': k == 1
              ? <Map<String, dynamic>>[]
              : [
                  for (var i = 0; i < courses; i++)
                    {
                      'course_id': k * 100 + i,
                      'name_ar': i.isEven ? 'أساسيات الخط العربي والزخرفة الإسلامية $i' : 'جبر $i',
                      'name_en': 'Algebra $i',
                      'image_url': null,
                      'progress': (i * 17) % 101,
                      'teacher_name': 'أ. منى',
                    },
                ],
          'books_total': k == 1 ? 0 : courses,
        }),
    ];

Widget _case(int kids, int courses, {bool? horizontal, void Function(int child, int course)? onOpen, VoidCallback? onAll, bool wrap = false}) =>
    SingleChildScrollView(
      child: ParentHomeShelf(
        children: _kids(kids, courses),
        horizontal: horizontal,
        wrap: wrap,
        max: wrap ? null : parentShelfMax,
        onOpenCourse: (c, id) => onOpen?.call(c.id, id),
        onAll: onAll ?? () {},
      ),
    );

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() => AppConfig.lang = 'ar');

  test('books parse: progress clamped, the title in the reading language, a row without an id dropped', () {
    final c = ParentChildOverview.fromJson({
      'child': {'id': 7, 'name': 'Omar'},
      'books': [
        {'course_id': 3, 'name_ar': 'جبر', 'name_en': 'Algebra', 'progress': 140, 'teacher_name': ''},
        {'name_ar': 'no id'},
      ],
      'books_total': 15,
    });
    expect(c.books.length, 1);
    expect(c.books.first.progress, 100);
    expect(c.books.first.teacherName, isNull);
    expect(c.books.first.title, 'جبر');
    AppConfig.lang = 'en';
    expect(c.books.first.title, 'Algebra');
    expect(c.booksTotal, 15);
    // an older server: no books at all
    expect(ParentChildOverview.fromJson({'child': {'id': 1}}).books, isEmpty);
  });

  for (final kids in [1, 3, 5]) {
    for (final courses in [0, 30]) {
      for (final lying in [false, true]) {
        testWidgets('$kids children × $courses courses, ${lying ? 'lying' : 'upright'}: no overflow', (tester) async {
          await expectNoLayoutErrors(tester, () => _case(kids, courses, horizontal: lying));
        });
      }
    }
  }

  testWidgets('the full page: every shelf on as many rows as it takes, no knob', (tester) async {
    await expectNoLayoutErrors(tester, () => _case(5, 30, wrap: true), act: (tester) async {
      expect(find.byKey(const ValueKey('home.library.all')), findsNothing);
      for (var k = 0; k < 5; k++) {
        expect(find.byKey(ValueKey('shelf.${100 + k}.plaque')), findsOneWidget);
      }
    });
  });

  testWidgets('three shelves on the home, the knob for the rest; an empty shelf says so; a book opens its course', (tester) async {
    var all = 0;
    (int, int)? opened;
    await tester.pumpWidget(layoutHost(_case(5, 2, onAll: () => all++, onOpen: (c, id) => opened = (c, id))));
    await tester.pump();
    expect(find.byKey(const ValueKey('shelf.100.plaque')), findsOneWidget);
    expect(find.byKey(const ValueKey('shelf.102.plaque')), findsOneWidget);
    expect(find.byKey(const ValueKey('shelf.103.plaque')), findsNothing);
    expect(find.byKey(const ValueKey('shelf.101.empty')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('home.library.all')));
    await tester.tap(find.byKey(const ValueKey('home.library.all')));
    expect(all, 1);
    await tester.ensureVisible(find.bySemanticsLabel(RegExp('^جبر 1')).first);
    await tester.tap(find.bySemanticsLabel(RegExp('^جبر 1')).first);
    expect(opened, (100, 1));

    // every shelf shown and every book on it: no knob
    await tester.pumpWidget(layoutHost(_case(2, 1)));
    await tester.pump();
    expect(find.byKey(const ValueKey('home.library.all')), findsNothing);
  });

  testWidgets('Reduce motion: nothing runs', (tester) async {
    await tester.pumpWidget(layoutHost(
        MediaQuery(data: const MediaQueryData(size: Size(390, 800), disableAnimations: true), child: _case(3, 4))));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });
}
