// VISUAL review renders (tag visual, not a CI suite) of the v9 admin data the server now sends: the certificate
// queue's final grade (row 037), the Quran teacher's recitation and years (041), the games' play counts (042), help
// pages that need an update (044), the parents' linked-parents headline, contact changes and messages per teacher
// (027 / 028). 390x844 and 1100x900, Arabic, English for the main ones.
//
//   flutter test test/visual/redesign/a2x/n/v9_data_golden_test.dart --update-goldens [--plain-name games]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/admin/admin_parents_page.dart';
import 'package:flutter_education_app/features/admin/governance/cert_queue_page.dart';
import 'package:flutter_education_app/features/admin/help/admin_help_page.dart';
import 'package:flutter_education_app/features/games/admin/games_admin_page.dart';
import 'package:flutter_education_app/features/quran/admin/quran_admin_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart';
import '../../../../support/redesign/a2x_l_content_fakes.dart';
import '../../../../support/redesign/a2x_l_fakes.dart';
import '../../../../support/redesign/a2x_m_queues_fakes.dart';
import '../../kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

void main() {
  Future<void> render(WidgetTester tester, String name, Widget Function() build, Map<String, FakeHandler> routes,
      {List<String> langs = const ['ar'], List<Size> sizes = _sizes, String role = 'super-admin',
      Future<void> Function(WidgetTester)? act}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: role);
    mockRequestPlugins();
    final fake = FakeApi(routes, latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(tester, name, build,
        storage: storage, sizes: sizes, modes: const [false], langs: langs, grow: false, scaffold: false, act: act);
  }

  testWidgets('certs', (t) => render(t, 'certs', () => const AdminCertificateQueuePage(), a2mCertRoutes(),
      langs: ['ar', 'en'], role: 'admin'));
  testWidgets('quran', (t) => render(t, 'quran', () => const QuranAdminPage(), a2lQuranRoutes(), langs: ['ar', 'en']));
  testWidgets('games', (t) => render(t, 'games', () => const GamesAdminPage(), a2lGamesRoutes(), langs: ['ar', 'en']));
  testWidgets('help', (t) => render(t, 'help', () => const AdminHelpPage(api: A2lHelpApi()), a1Routes(), langs: ['ar', 'en']));
  testWidgets('parents', (t) => render(t, 'parents', () => const AdminParentsPage(), a2lParentRoutes(), role: 'admin'));
  testWidgets('parent', (t) => render(
      t,
      'parent',
      () => ChangeNotifierProvider(create: (_) => AdminParentsProvider(), child: const AdminParentDetailPage(id: 501)),
      a2lParentRoutes(),
      sizes: const [Size(390, 844)],
      langs: ['ar', 'en'],
      role: 'admin'));
}
