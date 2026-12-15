// VISUAL review renders (tag visual, not a CI suite) of the parents directory's actions (v9, reference rows 027 / 028):
// the hero with Import Excel and Add parent, the card's Filters / Excel template / Import, a parent's panel with
// Message / Edit / Link a child, the Filters sheet and the Link a child sheet. 390x844 and 1100x900.
//
//   flutter test test/visual/redesign/a2x/o/parents_actions_golden_test.dart --update-goldens [--plain-name parents]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_data_table.dart' show AppDataTable;
import 'package:flutter_education_app/features/admin/admin_parents_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart';
import '../../../../support/redesign/a2x_l_fakes.dart';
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

  testWidgets('parents actions', (t) => render(t, 'parents_actions', () => const AdminParentsPage(), a2lParentRoutes(),
      langs: ['ar', 'en']));
  testWidgets('parents panel actions', (t) => render(t, 'parents_panel_actions', () => const AdminParentsPage(),
      a2lParentRoutes(), sizes: const [Size(1100, 900)], langs: ['ar', 'en'], act: (t) async {
        await t.tap(find.byKey(AppDataTable.rowKey(501)).first);
        await t.pumpAndSettle();
      }));
  testWidgets('parents filters', (t) => render(t, 'parents_filters', () => Scaffold(
      body: ParentFiltersSheet(status: 'active', linked: true, signedIn: '30d', onApply: (_, _, _) {})),
      const {}, sizes: const [Size(390, 844)]));
  testWidgets('parents link child', (t) => render(t, 'parents_link_child', () => Scaffold(
      body: ChangeNotifierProvider(
        create: (_) => AdminParentsProvider(),
        child: ListView(children: [
          const LinkChildSheet(parentName: 'عبدالله الحربي', linkedIds: {1}),
          LinkChildRow(r: const {'id': 1, 'name': 'ريم الحربي', 'gmail': 'reem@example.com'}, linked: true),
          LinkChildRow(r: const {'id': 2, 'name': 'سلطان الحربي', 'gmail': 'sultan@example.com'}),
        ]),
      )), const {}, sizes: const [Size(390, 844)]));
}
