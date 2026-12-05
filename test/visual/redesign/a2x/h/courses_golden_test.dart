// VISUAL review renders of the admin courses pages (reference rows 021–025, D:/platform/redesign-ref/ref/admin/):
// 390x844 and 1100x900 (the page column beside the sidebar), Arabic, English for the list. Not a CI suite.
//
//   flutter test test/visual/redesign/a2x/h/courses_golden_test.dart --update-goldens [--plain-name list]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/admin/admin_courses_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart';
import '../../../../support/redesign/a2x_h_fakes.dart';
import '../../kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

/// A navigator inside the captured area, so a sheet or a pushed page lands in the PNG.
Widget nested(Widget child) => Navigator(onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => child));

void main() {
  Future<void> render(WidgetTester tester, String name, Widget Function() build,
      {List<String> langs = const ['ar'], Future<void> Function(WidgetTester)? act}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn();
    mockRequestPlugins();
    final fake = FakeApi(a2hRoutes(), latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(tester, name, build,
        storage: storage, sizes: _sizes, modes: const [false], langs: langs, grow: false, scaffold: false, act: act);
  }

  testWidgets('courses list', (t) => render(t, 'courses_list', () => const AdminCoursesPage(), langs: const ['ar', 'en']));
  testWidgets('courses form', (t) => render(t, 'courses_form', () => nested(const AdminCoursesPage(autoAdd: true))));
}
