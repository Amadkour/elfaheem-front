// VISUAL review renders (tag visual, not a CI suite) of the super admin's Teacher payouts (AdminPayoutsPage):
// 390x844 and 1100x900, Arabic (+ English for the requests). Compare with
// D:/platform/redesign-ref/ref/super/011–016_SupFinance_*.png.
//
//   flutter test test/visual/redesign/a2x/a/payouts_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/admin/admin_payouts_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../../../support/redesign/a2x_a_fakes.dart';
import '../../kit_golden_harness.dart';

void main() {
  Future<void> page(WidgetTester tester, String name, {String? ar, List<String> langs = const ['ar']}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    mockRequestPlugins();
    final fake = FakeApi(a2xRoutes(), latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(
      tester,
      name,
      () => const AdminPayoutsPage(),
      storage: storage,
      sizes: const [Size(390, 844), Size(1100, 900)],
      langs: langs,
      modes: const [false],
      scaffold: false,
      act: ar == null ? null : (t) async => t.tap(find.text(ar).last),
    );
  }

  testWidgets('requests', (t) => page(t, 'a2a_payouts_requests', langs: const ['ar', 'en']));
  testWidgets('teachers', (t) => page(t, 'a2a_payouts_teachers', ar: 'المعلمون'));
  testWidgets('settings', (t) => page(t, 'a2a_payouts_settings', ar: 'الإعدادات'));
}
