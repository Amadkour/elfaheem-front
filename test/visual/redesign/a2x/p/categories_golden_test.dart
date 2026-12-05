// VISUAL review renders (tag visual, not a CI suite) of the student's categories page (v9, reference row 036
// Stu1Discover?screen=category): every course, a chosen subject, and the empty and failed lists, 390x844 and
// 1100x900, Arabic (English for the main one). The page grows to its whole scroll, so the end of the list shows.
//
//   flutter test test/visual/redesign/a2x/p/categories_golden_test.dart --update-goldens [--plain-name all]
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/courses/category/categories_provider.dart';
import 'package:flutter_education_app/features/courses/category/categories_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart';
import '../../kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

const _titles = [
  ('الرياضيات للصف الثاني الثانوي، الفصل الأول', 'Maths, grade 11, first term'),
  ('Production AI Engineering', 'Production AI Engineering'),
  ('الفيزياء الحديثة', 'Modern physics'),
  ('الإحصاء في علم الذكاء الاصطناعي (Statistics Foundations)', 'Statistics foundations for AI'),
  ('اللغة الإنجليزية: المحادثة', 'English conversation'),
  ('Python Foundation', 'Python Foundation'),
];

Map<String, dynamic> _course(int i) => {
      'id': 100 + i,
      'name_ar': _titles[i].$1,
      'name_en': _titles[i].$2,
      'fees': 150 + 50 * i,
      'type': i.isEven ? 'recorded' : 'live',
      'image_url': null,
      'sessions_count': 8 + i * 2,
      'average_rating': i == 1 ? 0 : 4.5,
      'is_published': true,
      'is_enrolled': false,
      'teacher': {'id': 4, 'name': 'أحمد مدكور', 'role': 'teacher', 'created_at': '2026-09-26T00:42:26'},
    };

Map<String, FakeHandler> _routes({int count = 6, bool fail = false}) {
  final cats = jsonDecode(File('test/fixtures/real/categories.json').readAsStringSync()) as List<dynamic>;
  return {
    'GET /api/v1/categories': (_) => cats,
    'GET /api/v1/courses': (o) => fail
        ? const FakeResponse(500, {'detail': 'boom'})
        : {
            'items': [for (var i = 0; i < count; i++) _course(i)],
            'total': count,
            'has_more': false,
          },
  };
}

void main() {
  Future<void> render(WidgetTester tester, String name, Widget Function() build, Map<String, FakeHandler> routes,
      {List<String> langs = const ['ar']}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'student');
    mockRequestPlugins();
    final fake = FakeApi(routes, latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(tester, name, build, storage: storage, sizes: _sizes, modes: const [false], langs: langs, scaffold: false);
  }

  Widget page({String? selectedId}) =>
      ChangeNotifierProvider(create: (_) => CategoriesProvider(), child: CategoriesScreen(selectedId: selectedId));

  testWidgets('all', (t) => render(t, 'cats_all', page, _routes(), langs: ['ar', 'en']));
  testWidgets('subject', (t) => render(t, 'cats_subject', () => page(selectedId: '1'), _routes()));
  testWidgets('empty', (t) => render(t, 'cats_empty', () => page(selectedId: '1'), _routes(count: 0)));
  testWidgets('failed', (t) => render(t, 'cats_failed', page, _routes(fail: true)));
}
