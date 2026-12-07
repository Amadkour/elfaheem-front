// Explore's recommended sections (D-2090): GET /me/explore's parsing (empty sections dropped, names in the app's
// language, the prompt's `complete`), the sections and the soft study-profile prompt on a phone and a wide window,
// ar / en, text 1.3, and the course filter chips (CourseFilterChips) with their Clear.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/category/explore_sections.dart';
import 'package:flutter_education_app/features/courses/course_filters.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _long = 'ملخص الفيزياء الشامل للصف الثالث الثانوي مع الحلول النموذجية والمراجعة النهائية';

Map<String, dynamic> _course(int i) => {'id': i, 'name_ar': i.isEven ? _long : 'دورة $i', 'name_en': 'Course $i', 'fees': 100 + i};

Map<String, dynamic> _book(int i) => {
      'id': i,
      'kind': 'ebook',
      'title_ar': i.isEven ? _long : 'كتاب $i',
      'title_en': 'Book $i',
      'price': {'net': 10, 'vat': 0, 'gross': 10, 'currency': 'EGP', 'vat_percent': 0, 'includes_vat': true},
      'owned': false,
    };

Map<String, dynamic> _payload({bool complete = true}) => {
      'profile': {'complete': complete},
      'sections': [
        {
          'key': 'interests',
          'categories': [
            {'id': 1, 'name_ar': 'رياضيات', 'name_en': 'Math'},
            {'id': 2, 'name_ar': 'فيزياء', 'name_en': 'Physics'},
          ],
          'courses': [for (var i = 1; i <= 5; i++) _course(i)],
          'items': [for (var i = 1; i <= 4; i++) _book(i)],
        },
        {
          'key': 'grade',
          'grade': {'id': 7, 'name_ar': 'الصف الأول الثانوي', 'name_en': 'Secondary 1'},
          'courses': [_course(9)],
          'items': <dynamic>[],
        },
        {'key': 'next_grade', 'grade': {'id': 8, 'name_ar': 'الثاني', 'name_en': 'Secondary 2'}, 'courses': <dynamic>[], 'items': <dynamic>[]},
      ],
    };

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() => AppConfig.lang = 'ar');

  test('parsing: empty sections dropped, names in the app language, complete', () {
    final d = ExploreData.fromJson(_payload());
    expect(d.sections.map((s) => s.key).toList(), ['interests', 'grade']);
    expect(d.complete, isTrue);
    expect(d.sections.first.courses.length, 5);
    expect(d.sections.first.books.length, 4);
    expect(d.sections.first.label, 'رياضيات، فيزياء');
    expect(d.sections[1].label, 'الصف الأول الثانوي');
    AppConfig.lang = 'en';
    expect(ExploreData.fromJson(_payload()).sections[1].label, 'Secondary 1');
    expect(ExploreData.fromJson(const {}).sections, isEmpty);
    expect(ExploreData.fromJson(_payload(complete: false)).complete, isFalse);
  });

  testWidgets('the sections and the prompt fit a phone and a wide window', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        child: Column(children: [
          ExploreProfilePrompt(onOpen: () {}),
          ExploreSectionsView(sections: ExploreData.fromJson(_payload()).sections, onCourse: (_) {}),
        ]),
      ),
    );
  });

  testWidgets('the filter chips: one per picked filter, Clear keeps the country', (tester) async {
    CourseFilters? got;
    const f = CourseFilters(country: 'EG', gradeId: 3, subjectId: 4, delivery: 'online');
    await expectNoLayoutErrors(tester, () => CourseFilterChips(value: f, onChanged: (v) => got = v));
    await tester.pumpWidget(layoutHost(CourseFilterChips(value: f, onChanged: (v) => got = v)));
    await tester.tap(find.byKey(const ValueKey('course_filters.chips.clear')));
    expect(got, const CourseFilters(country: 'EG'));
    await tester.pumpWidget(layoutHost(CourseFilterChips(value: const CourseFilters(country: 'EG'), onChanged: (_) {})));
    expect(find.byKey(const ValueKey('course_filters.chips')), findsNothing);
  });
}
