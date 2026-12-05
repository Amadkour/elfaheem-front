// VISUAL review renders (tag visual, not a CI suite) of the admin approvals pages (reference rows 033-038): the
// accounts waiting, 390x844 and 1100x900, Arabic (English for the main one).
//
//   flutter test test/visual/redesign/a2x/j/approvals_golden_test.dart --update-goldens [--plain-name accounts]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/admin/admin_account_approval.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart';
import '../../../../support/redesign/a2x_j_fakes.dart';
import '../../kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

void main() {
  Future<void> render(WidgetTester tester, String name, Widget Function() build,
      {List<String> langs = const ['ar']}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn();
    mockRequestPlugins();
    final fake = FakeApi(a2jApprovalRoutes(), latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(tester, name, build,
        storage: storage, sizes: _sizes, modes: const [false], langs: langs, grow: false, scaffold: false);
  }

  testWidgets('accounts', (t) => render(t, 'accounts', () => const AdminPendingAccountsPage(), langs: ['ar', 'en']));
}
