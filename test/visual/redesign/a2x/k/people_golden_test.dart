// VISUAL review renders (tag visual, not a CI suite) of the admin people pages left for split k (reference rows
// 029 links, 031 notices, 037 certificate requests), 390x844 and 1100x900, Arabic (English for the main one).
//
//   flutter test test/visual/redesign/a2x/k/people_golden_test.dart --update-goldens [--plain-name links]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/admin/admin_parent_requests_page.dart';
import 'package:flutter_education_app/features/admin/admin_requirements_page.dart';
import 'package:flutter_education_app/features/certificates/certificate_requests_screen.dart';
import 'package:flutter_education_app/features/parent/parent_link_providers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart';
import '../../../../support/redesign/a2x_k_fakes.dart';
import '../../kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

void main() {
  Future<void> render(WidgetTester tester, String name, Widget Function() build, Map<String, FakeHandler> routes,
      {List<String> langs = const ['ar'], List<Size> sizes = _sizes, Future<void> Function(WidgetTester)? act}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn();
    mockRequestPlugins();
    final fake = FakeApi(routes, latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(tester, name, build,
        storage: storage, sizes: sizes, modes: const [false], langs: langs, grow: false, scaffold: false, act: act);
  }

  testWidgets('links', (t) => render(t, 'links', () => const AdminParentRequestsPage(), a2kLinkRoutes(), langs: ['ar', 'en']));
  testWidgets('links detail', (t) => render(
      t,
      'links_detail',
      () => ChangeNotifierProvider(create: (_) => AdminParentLinkProvider(), child: const ParentRequestDetailPage(id: 5)),
      a2kLinkRoutes(),
      sizes: const [Size(390, 844)]));
  testWidgets('notices', (t) => render(t, 'notices', () => const AdminRequirementsPage(), a2kRequirementRoutes(), langs: ['ar', 'en']));
  testWidgets('notices new', (t) => render(t, 'notices_new', () => const AdminRequirementsPage(), a2kRequirementRoutes(),
      sizes: const [Size(1100, 900)], act: (t) async {
        await t.tap(find.byKey(const ValueKey('req.new')));
        await t.pumpAndSettle();
      }));
  testWidgets('certificates', (t) => render(t, 'certificates', () => const CertificateRequestsScreen(), a1Routes()));
}
