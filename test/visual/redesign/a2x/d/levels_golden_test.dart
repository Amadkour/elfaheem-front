// VISUAL review renders (tag visual, not a CI suite) of the super admin's Education levels page (SupPlatform
// `screen=levels`): the four tabs, 390x844 and 1100x900, Arabic (English for the main tab). Compare with
// D:/platform/redesign-ref/ref/super/06[1-4]*.
//
//   flutter test test/visual/redesign/a2x/d/levels_golden_test.dart --update-goldens [--plain-name tax]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/admin/edu/edu_levels_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart' show mockRequestPlugins;
import '../../../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../../../support/redesign/a2x_d_fakes.dart';
import '../../kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

void main() {
  Future<void> render(WidgetTester tester, String name, int tab, {List<String> langs = const ['ar']}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    mockRequestPlugins();
    final fake = a2dInstall(a2dEduRoutes());
    addTearDown(fake.uninstall);
    await kitRender(tester, name, () => AdminEduLevelsPage(initialTab: tab),
        storage: storage, sizes: _sizes, langs: langs, modes: const [false], scaffold: false);
  }

  testWidgets('stages', (t) => render(t, 'levels_stages', 0, langs: ['ar', 'en']));
  testWidgets('subjects', (t) => render(t, 'levels_subjects', 1));
  testWidgets('areas', (t) => render(t, 'levels_areas', 2));
  testWidgets('tax', (t) => render(t, 'levels_tax', 3));
}
