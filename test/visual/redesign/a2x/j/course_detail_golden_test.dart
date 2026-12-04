// VISUAL review renders (tag visual, not a CI suite) of the admin course detail (reference rows 022-024): the
// courses list with a course open, 390x844 and 1100x900, Arabic (English for the overview).
//
//   flutter test test/visual/redesign/a2x/j/course_detail_golden_test.dart --update-goldens [--plain-name students]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_tabs.dart' show AppUnderlineTabs;
import 'package:flutter_education_app/features/admin/admin_courses_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart';
import '../../../../support/redesign/a2x_h_fakes.dart';
import '../../../../support/redesign/a2x_j_fakes.dart';
import '../../kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

void main() {
  Future<void> render(WidgetTester tester, String name, {List<String> langs = const ['ar'], String? tab, bool manage = false}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn();
    mockRequestPlugins();
    final fake = FakeApi({
      ...a2hRoutes(),
      'GET /api/v1/entities/courses/*': (o) => o.uri.path.endsWith('/students')
          ? a2jFixture('entity_course_students')
          : a2jFixture('entity_course'),
    }, latency: const Duration(milliseconds: 10))
      ..install();
    addTearDown(fake.uninstall);
    await kitRender(tester, name, () => Navigator(onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => const AdminCoursesPage())),
        storage: storage, sizes: _sizes, modes: const [false], langs: langs, grow: false, scaffold: false,
        act: (t) async {
      await t.tap(find.text('الرياضيات: الدوال الأسية').evaluate().isEmpty
          ? find.text('Maths: exponential functions').first
          : find.text('الرياضيات: الدوال الأسية').first);
      await t.pumpAndSettle(const Duration(milliseconds: 50));
      if (manage) {
        await t.tap(find.text(AppConfig.lang == 'ar' ? 'إدارة' : 'Manage').first);
        await t.pumpAndSettle(const Duration(milliseconds: 50));
      }
      if (tab != null) {
        await t.tap(find.descendant(of: find.byType(AppUnderlineTabs), matching: find.textContaining(tab.tr)).first);
        await t.pumpAndSettle(const Duration(milliseconds: 50));
      }
    });
  }

  testWidgets('course detail', (t) => render(t, 'course_detail', langs: const ['ar', 'en']));
  testWidgets('manage overview', (t) => render(t, 'course_manage', manage: true, langs: const ['ar', 'en']));
  testWidgets('manage students', (t) => render(t, 'course_manage_students', manage: true, tab: 'a2j_cd_students'));
  testWidgets('manage management', (t) => render(t, 'course_manage_admin', manage: true, tab: 'a2j_cd_manage'));
}
