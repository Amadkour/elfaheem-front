// VISUAL review renders (tag visual, not a CI suite) of the super admin's people pages (SupAdmins): admins, roles,
// View as, 390x844 and 1100x900, Arabic (English for the main ones). Compare with
// D:/platform/redesign-ref/ref/super/03[89]*, 04[0-5]*.
//
//   flutter test test/visual/redesign/a2x/i/admins_golden_test.dart --update-goldens [--plain-name roles]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/admin/admin_admins_page.dart';
import 'package:flutter_education_app/features/admin/admin_view_as_page.dart';
import 'package:flutter_education_app/features/admin/governance/admin_roles_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart' show mockRequestPlugins;
import '../../../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../../../support/redesign/a2x_i_fakes.dart';
import '../../kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

void main() {
  Future<void> render(WidgetTester tester, String name, Widget Function() build,
      {List<String> langs = const ['ar'], Future<void> Function(WidgetTester)? act, bool grow = true}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    mockRequestPlugins();
    final fake = a2iInstall();
    addTearDown(fake.uninstall);
    await kitRender(tester, name, build,
        storage: storage, sizes: _sizes, langs: langs, modes: const [false], scaffold: false, act: act, grow: grow);
  }

  testWidgets('admins', (t) => render(t, 'admins', () => const AdminAdminsPage(), langs: ['ar', 'en']));
  testWidgets('roles', (t) => render(t, 'roles', () => const AdminRolesPage(), langs: ['ar', 'en']));
  testWidgets('view as', (t) => render(t, 'view_as', () => const AdminViewAsPage(), langs: ['ar', 'en']));
}
