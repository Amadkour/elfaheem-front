// VISUAL review renders (tag visual, not a CI suite) of the super admin's Transfers & payments (AdminFinancePage):
// 390x844 and 1100x900, Arabic (+ English for the pending transfers). Compare with
// D:/platform/redesign-ref/ref/super/017–020_SupFinance_*.png.
//
//   flutter test test/visual/redesign/a2x/a/payments_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/admin/admin_finance_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../../../support/redesign/a2x_a_fakes.dart';
import '../../kit_golden_harness.dart';

void main() {
  Future<void> page(WidgetTester tester, String name, {int tab = 0, List<String> langs = const ['ar'], Future<void> Function(WidgetTester)? act}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    mockRequestPlugins();
    final fake = FakeApi(a2xRoutes(), latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(
      tester,
      name,
      () => AdminFinancePage(initialTab: tab),
      storage: storage,
      sizes: const [Size(390, 844), Size(1100, 900)],
      langs: langs,
      modes: const [false],
      scaffold: false,
      grow: false,
      act: act,
    );
  }

  testWidgets('pending', (t) => page(t, 'a2a_payments_pending', langs: const ['ar', 'en']));
  testWidgets('pending scrolled', (t) => page(t, 'a2a_payments_cards', act: (t) async {
        await t.dragFrom(t.getCenter(find.byType(AdminFinancePage)) + const Offset(0, 200), const Offset(0, -420));
        await t.pumpAndSettle();
      }));
  testWidgets('history', (t) => page(t, 'a2a_payments_history', tab: 1));
}
