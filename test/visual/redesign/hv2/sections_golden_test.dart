// Review render (home v2): the day card, the roadmap, the bookcase, the teachers, explore and the subjects in the
// page's order, on a phone and on a desktop.
//
//   flutter test test/visual/redesign/hv2/sections_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/features/home/student/home_hero_panels.dart';
import 'package:flutter_education_app/features/home/student/home_market.dart';
import 'package:flutter_education_app/features/home/student/home_roadmap.dart';
import 'package:flutter_education_app/features/home/student/home_sections.dart';
import 'package:flutter_education_app/features/home/student/library_cabinet_page.dart';
import 'package:flutter_education_app/features/home/student/schedule/day_card.dart';
import 'package:flutter_education_app/features/notebook/notebooks_page.dart';
import 'package:flutter_education_app/features/store/store_shelf.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../ui/home_v2_fixtures.dart';
import '../kit_golden_harness.dart';

Widget _page() {
  final plan = hv2Plan();
  return SingleChildScrollView(
    padding: const EdgeInsets.all(12),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      DayCardView(
        plan: plan,
        done: const {},
        now: hv2Now,
        titles: const {'session:1': 'الرياضيات: الدوال الأسية', 'meeting:9': 'اجتماع وليّ الأمر'},
        open: plan.conflicts.toSet(),
        onToggle: (_) {},
        onOpen: (_) {},
        onHours: () {},
        onConflict: (_) {},
      ),
      const SizedBox(height: 16),
      HomeRoadmapCard(journey: hv2Journey(), onTap: () {}, onContinue: () {}),
      const SizedBox(height: 16),
      StudentShelfCard(
        courses: [
          for (final (t, p) in const [('أساسيات الخط العربي', 62), ('الرياضيات', 38), ('الفيزياء', 64), ('اللغة الإنجليزية', 81), ('الكيمياء', 12)])
            StudentShelfBook(title: t, percent: p, course: true, onOpen: () {}),
        ],
        books: [for (final t in const ['قواعد النحو الميسّرة', 'أطلس العلوم', 'حكايات عالمية']) StudentShelfBook(title: t, onOpen: () {})],
        total: 30,
        onStore: () {},
        onAll: () {},
        onAdd: () {},
        onGame: () {},
      ),
      const SizedBox(height: 16),
      HomeTeachersStrip(teachers: hv2Teachers(), onOpen: (_) {}),
      const SizedBox(height: 24),
      HomeRoadmapCard(journey: homeStarterJourney(const []), onContinue: () {}),
      const SizedBox(height: 16),
      Builder(
        builder: (context) => Container(
          color: context.colors.primary,
          padding: const EdgeInsets.all(16),
          child: StudentHeroNeeds(items: const [], count: 0, nudges: [
            StudentNudge(id: 'study', icon: Icons.school_outlined, label: 'hv2_nudge_profile'.tr, onTap: () {}),
            StudentNudge(id: 'path', icon: Icons.route_outlined, label: 'hv2_nudge_path'.tr, onTap: () {}),
          ]),
        ),
      ),
      const SizedBox(height: 24),
      HomeExploreGrid(courses: hv2Explore, onOpen: (_) {}, onAll: () {}),
      const SizedBox(height: 24),
      HomeSubjectBadges(categories: hv2Subjects(), onOpen: (_) {}, onAll: () {}),
    ]),
  );
}

Widget _more() {
  List<StudentShelfBook> list(List<String> names, int n, {bool course = false}) =>
      [for (var i = 0; i < n; i++) StudentShelfBook(title: names[i % names.length], percent: (i * 17) % 101, course: course, onOpen: () {})];
  return SingleChildScrollView(
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      LibraryCabinetView(
        courses: list(const ['أساسيات الخط العربي', 'الرياضيات', 'الفيزياء', 'اللغة الإنجليزية', 'الكيمياء', 'برمجة بايثون', 'التاريخ الحديث'], 11, course: true),
        books: list(const ['قواعد النحو الميسّرة', 'أطلس العلوم', 'حكايات عالمية', 'كتاب التمارين'], 4),
        onAllBooks: () {},
        onAddCourse: () {},
      ),
      Padding(
        padding: const EdgeInsets.all(16),
        child: StoreBookShelf(books: [
          for (final (i, t) in const ['قواعد النحو الميسّرة', 'أطلس العلوم', 'حكايات عالمية'].indexed) StoreShelfBook(id: i + 1, title: t, coverUrl: '', owned: i == 0),
        ], showOwned: true),
      ),
      SizedBox(
        height: 220,
        child: NotebooksList(rows: [
          NotebookRow(courseId: 1, title: 'أساسيات الخط العربي', pages: 12, updatedAt: DateTime.utc(2026, 12, 8)),
          const NotebookRow(courseId: 2, title: 'الرياضيات', pages: 1),
        ], onOpen: (_) {}),
      ),
    ]),
  );
}

/// The three ways to draw a teacher without a photo, for the owner to pick from: one row of cards per style.
Widget _faces() {
  final t = hv2Teachers();
  return Padding(
    padding: const EdgeInsets.all(16),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (final (n, st) in TeacherFaceStyle.values.indexed) ...[
        Builder(builder: (context) => Text('${n + 1}', style: Theme.of(context).textTheme.titleLarge)),
        const SizedBox(height: 8),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, k) in const ['math', 'english', 'arabic'].indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Flexible(child: TeacherFigureCard(data: t[i], toneKey: k, onTap: () {}, face: st)),
            ],
          ]),
        ),
        const SizedBox(height: 24),
      ],
    ]),
  );
}

void main() {
  late StorageService storage;
  setUpAll(() async => storage = await kitGoldenSetUp());
  testWidgets('more', (t) => kitRender(t, 'hv2_more', _more, storage: storage, sizes: const [Size(390, 1500), Size(1360, 1300)], langs: const ['ar'], modes: const [false]));
  testWidgets('faces', (t) => kitRender(t, 'hv2_faces', _faces, storage: storage, sizes: const [Size(390, 760)], langs: const ['ar'], modes: const [false]));
  testWidgets('sections', (t) => kitRender(t, 'hv2_sections', _page, storage: storage, sizes: const [Size(390, 2300), Size(1360, 1900)], langs: const ['ar'], modes: const [false]));
}
