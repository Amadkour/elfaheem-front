// The guest home's own pieces (Stu1Public) over the REAL public answer (test/fixtures/payloads/guest_home.json and
// guest_categories.json): the courses card, the hero books, the tint subject tiles, at 320x640 and 1400x900, Arabic
// and English, textScaler 1.3 (layout harness: no overflow anywhere), and the colour cycle of unknown subjects.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/courses/category/categories_provider.dart' show CategoryModel;
import 'package:flutter_education_app/features/courses/category/subject_tiles.dart';
import 'package:flutter_education_app/features/guest/guest_home_parts.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show CourseModel;
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

dynamic _fixture(String name) => jsonDecode(File('test/fixtures/payloads/$name.json').readAsStringSync());

List<CourseModel> _courses() =>
    [for (final e in (_fixture('guest_home')['other_courses'] as List)) CourseModel.fromJson(Map<String, dynamic>.from(e as Map))];

List<CategoryModel> _cats() =>
    [for (final e in (_fixture('guest_categories') as List)) CategoryModel.fromJson(Map<String, dynamic>.from(e as Map))];

void main() {
  testWidgets('guest courses card', (t) async {
    await expectNoLayoutErrors(t, () => SingleChildScrollView(child: GuestCoursesCard(courses: _courses(), onOpen: (_) {}, onAll: () {})));
  });

  testWidgets('guest hero books', (t) async {
    await expectNoLayoutErrors(t, () => GuestBookTrio(books: guestBooksOf(const ['الرياضيات', 'اللغة الإنجليزية', 'الذكاء الاصطناعي'])));
  });

  testWidgets('tint subject tiles', (t) async {
    await expectNoLayoutErrors(t, () => SingleChildScrollView(child: SubjectsCard(categories: _cats(), max: 6, tinted: true, onOpen: (_) {}, onAll: () {})));
  });

  test('unknown subjects cycle the kit set', () {
    final keys = subjectToneKeys(const ['الرياضيات', 'الذكاء الاصطناعي', 'التصوير', 'الفلسفة']);
    expect(keys.first, 'math');
    expect(keys.skip(1).toSet().length, 3, reason: 'three unknown names, three different colours');
    expect(keys.contains('other'), isFalse);
  });
}
