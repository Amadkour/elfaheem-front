// VISUAL review renders (tag visual, not a CI suite) of the account pages: My account (admin 004, super 106) and the
// phone's More (admin 003, super 107), 390x844 and 1100x900, Arabic (English for the main ones).
//
//   flutter test test/visual/redesign/a2x/j/account_golden_test.dart --update-goldens [--plain-name more]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/admin/admin_more_page.dart';
import 'package:flutter_education_app/features/admin/admin_profile_page.dart';
import 'package:flutter_education_app/features/admin/admin_providers.dart' show AdminPendingPayoutsProvider;
import 'package:flutter_education_app/features/payments/enrollment_request/teacher_transfers_provider.dart';
import 'package:flutter_education_app/features/profile/compalints/complaint_provider.dart';
import 'package:flutter_education_app/features/profile/profile_provider.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../../../support/redesign/a2x_j_fakes.dart';
import '../../kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

Widget _providers(Widget child, StorageService storage) => MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ProfileProvider(storage: storage)),
        ChangeNotifierProvider(create: (_) => AdminPendingPayoutsProvider()),
        ChangeNotifierProvider(create: (_) => TeacherTransfersProvider()),
        ChangeNotifierProvider(create: (_) => ComplaintProvider()),
      ],
      child: child,
    );

void main() {
  Future<void> render(WidgetTester tester, String name, Widget Function() build,
      {String role = 'admin', List<String> langs = const ['ar'], List<Size> sizes = _sizes, bool grow = false, bool scaffold = false}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: role);
    mockRequestPlugins();
    final fake = FakeApi(a2jRoutes(role: role), latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(tester, name, () => _providers(build(), storage),
        storage: storage, sizes: sizes, langs: langs, modes: const [false], scaffold: scaffold, grow: grow);
  }

  testWidgets('account admin', (t) => render(t, 'account_admin', () => const AdminProfilePage(), langs: ['ar', 'en']));
  testWidgets('account super', (t) => render(t, 'account_super', () => const AdminProfilePage(), role: 'super-admin', grow: true));
  testWidgets('account tab', (t) => render(t, 'account_tab', () => const AdminProfilePage(asTab: true),
      sizes: const [Size(1100, 900)], grow: true));
  testWidgets('more admin', (t) => render(t, 'more_admin', () => const AdminMorePage(),
      langs: ['ar', 'en'], sizes: const [Size(390, 844), Size(1100, 900)], grow: true, scaffold: true));
  testWidgets('more super', (t) =>
      render(t, 'more_super', () => const AdminMorePage(), role: 'super-admin', sizes: const [Size(390, 844)], scaffold: true));
}
