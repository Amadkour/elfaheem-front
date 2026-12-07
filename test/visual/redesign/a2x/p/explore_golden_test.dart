// VISUAL review renders (tag visual, not a CI suite) of Explore's recommended sections (D-2090): a student with a
// grade and interests (interests · grade · next grade, courses and books, then every course), and one with nothing
// known yet (the soft study-profile prompt over the catalogue); 390x844 and 1360x900, Arabic.
//
//   flutter test test/visual/redesign/a2x/p/explore_golden_test.dart --update-goldens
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

const _sizes = [Size(390, 844), Size(1360, 900)];

const _titles = [
  'الرياضيات للصف الثاني الثانوي، الفصل الأول',
  'الفيزياء الحديثة',
  'اللغة الإنجليزية: المحادثة',
  'الكيمياء العضوية',
  'الأحياء: الخلية والوراثة',
  'Python Foundation',
];

Map<String, dynamic> _course(int i) => {
      'id': 100 + i,
      'name_ar': _titles[i % _titles.length],
      'name_en': 'Course $i',
      'fees': 150 + 50 * i,
      'type': i.isEven ? 'recorded' : 'live',
      'image_url': null,
      'sessions_count': 8 + i * 2,
      'average_rating': 4.5,
      'is_published': true,
      'is_enrolled': false,
      'teacher': {'id': 4, 'name': 'أحمد مدكور', 'role': 'teacher', 'created_at': '2026-09-26T00:42:26'},
    };

Map<String, dynamic> _book(int i, String title) => {
      'id': 500 + i,
      'kind': 'ebook',
      'title_ar': title,
      'title_en': title,
      'cover_url': null,
      'price': {'net': 40, 'vat': 0, 'gross': 40, 'currency': 'EGP', 'vat_percent': 0, 'includes_vat': true},
      'owned': false,
    };

Map<String, dynamic> _explore() => {
      'profile': {'complete': true},
      'sections': [
        {
          'key': 'interests',
          'categories': [
            {'id': 1, 'name_ar': 'الرياضيات', 'name_en': 'Math'},
            {'id': 2, 'name_ar': 'البرمجة', 'name_en': 'Programming'},
          ],
          'courses': [_course(0), _course(5), _course(2)],
          'items': [_book(1, 'ملخص الجبر'), _book(2, 'تمارين الهندسة'), _book(3, 'بايثون للمبتدئين')],
        },
        {
          'key': 'grade',
          'grade': {'id': 7, 'name_ar': 'الصف الأول الثانوي', 'name_en': 'Secondary 1'},
          'courses': [_course(1), _course(3)],
          'items': [_book(4, 'مراجعة الفيزياء')],
        },
        {
          'key': 'next_grade',
          'grade': {'id': 8, 'name_ar': 'الصف الثاني الثانوي', 'name_en': 'Secondary 2'},
          'courses': [_course(4)],
          'items': <dynamic>[],
        },
      ],
    };

Map<String, FakeHandler> _routes({required bool known}) {
  final cats = jsonDecode(File('test/fixtures/real/categories.json').readAsStringSync()) as List<dynamic>;
  return {
    'GET /api/v1/categories': (_) => cats,
    'GET /api/v1/courses': (o) => {
          'items': [for (var i = 0; i < 6; i++) _course(i)],
          'total': 6,
          'has_more': false,
        },
    'GET /api/v1/me/explore': (_) => known ? _explore() : {'profile': {'complete': false}, 'sections': <dynamic>[]},
    'GET /api/v1/me/study-profile': (_) => const FakeResponse(404, {'detail': 'none'}),
  };
}

void main() {
  Future<void> render(WidgetTester tester, String name, Map<String, FakeHandler> routes) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'student');
    mockRequestPlugins();
    final fake = FakeApi(routes, latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(
      tester,
      name,
      () => ChangeNotifierProvider(create: (_) => CategoriesProvider(), child: const CategoriesScreen()),
      storage: storage,
      sizes: _sizes,
      modes: const [false],
      langs: const ['ar'],
      scaffold: false,
    );
  }

  testWidgets('recommended', (t) => render(t, 'explore_recs', _routes(known: true)));
  testWidgets('unknown profile', (t) => render(t, 'explore_prompt', _routes(known: false)));
}
