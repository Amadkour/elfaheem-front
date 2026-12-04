// VISUAL review renders (tag visual, not a CI suite) of the super admin's Revenue & ledger (AdminMoneyPage, the
// Ledger tab) and the refund sheet: 390x844 and 1100x900, Arabic (+ English for the page). Compare with
// D:/platform/redesign-ref/ref/super/009–010_SupFinance_*.png.
//
//   flutter test test/visual/redesign/a2x/a/money_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/admin/admin_money_p8.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../../../support/redesign/a2x_a_fakes.dart';
import '../../kit_golden_harness.dart';

void main() {
  testWidgets('ledger', (tester) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    mockRequestPlugins();
    final fake = FakeApi(a2xRoutes(), latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(
      tester,
      'a2a_money_ledger',
      () => const AdminMoneyPage(initialTab: 2, superAdmin: true),
      storage: storage,
      sizes: const [Size(390, 844), Size(1100, 900)],
      modes: const [false],
      scaffold: false,
    );
  });

  testWidgets('refund sheet', (tester) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    await kitRender(
      tester,
      'a2a_money_refund',
      () => Builder(
        builder: (context) => Align(
          alignment: AlignmentDirectional.centerEnd,
          child: SizedBox(
            width: 390,
            child: Material(
              color: Theme.of(context).colorScheme.surface,
              child: const RefundSheet(paymentId: 48199, remaining: 240, currency: 'EGP', superAdmin: true),
            ),
          ),
        ),
      ),
      storage: storage,
      sizes: const [Size(390, 844)],
      langs: const ['ar'],
      modes: const [false],
      grow: false,
    );
  });
}
