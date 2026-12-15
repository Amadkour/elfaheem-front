// Review render (home v2): the whole bookcase on a phone and on a desktop, to check by eye that every title is whole,
// the bars sit at the foot of the spines and the case is complete.
//
//   flutter test test/visual/redesign/hv2/bookcase_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/home/student/home_sections.dart';
import 'package:flutter_test/flutter_test.dart';

import '../kit_golden_harness.dart';

const _courses = [
  ('أساسيات الخط العربي', 62),
  ('الرياضيات', 38),
  ('الفيزياء', 64),
  ('اللغة الإنجليزية', 81),
  ('الكيمياء', 12),
  ('برمجة بايثون', 45),
  ('التاريخ الحديث', 90),
  ('الأحياء', 0),
];
const _books = ['قواعد النحو الميسّرة', 'أطلس العلوم', 'حكايات عالمية', 'كتاب التمارين', 'المعجم المصوّر', 'فن الخط', 'تاريخ العلوم', 'ألغاز رياضية'];

Widget _case() => SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: StudentShelfCard(
        courses: [for (final (t, p) in _courses) StudentShelfBook(title: t, percent: p, course: true, onOpen: () {})],
        books: [for (final (i, t) in _books.indexed) StudentShelfBook(title: t, suggested: i == 3, onOpen: () {})],
        total: 30,
        onStore: () {},
        onAll: () {},
        onAdd: () {},
        onGame: () {},
      ),
    );

void main() {
  late StorageService storage;
  setUpAll(() async => storage = await kitGoldenSetUp());
  testWidgets('bookcase', (t) => kitRender(t, 'hv2_bookcase', _case, storage: storage, sizes: const [Size(390, 844), Size(1360, 900)], langs: const ['ar', 'en'], modes: const [false]));
}
