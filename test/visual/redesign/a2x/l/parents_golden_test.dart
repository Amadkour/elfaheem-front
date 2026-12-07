// VISUAL review renders (tag visual, not a CI suite) of the admin parents directory (split A2x/l, reference rows
// 027 the list, 028 one parent), 390x844 and 1100x900, Arabic in every state, English for the main one.
//
//   flutter test test/visual/redesign/a2x/l/parents_golden_test.dart --update-goldens [--plain-name parents]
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

  Widget detail(int id) => ChangeNotifierProvider(create: (_) => AdminParentsProvider(), child: AdminParentDetailPage(id: id));

  testWidgets('parents', (t) => render(t, 'parents', () => const AdminParentsPage(), a2lParentRoutes(), langs: ['ar', 'en']));
  testWidgets('parents open', (t) => render(t, 'parents_open', () => const AdminParentsPage(), a2lParentRoutes(),
      sizes: const [Size(1100, 900)], langs: ['ar', 'en'], act: (t) async {
        await t.tap(find.byKey(AppDataTable.rowKey(501)).first);
        await t.pumpAndSettle();
      }));
  testWidgets('parents empty', (t) => render(t, 'parents_empty', () => const AdminParentsPage(), a2lParentRoutes(empty: true)));
  testWidgets('parent', (t) => render(t, 'parent', () => detail(501), a2lParentRoutes(),
      sizes: const [Size(390, 844)], langs: ['ar', 'en']));
  testWidgets('parent no children', (t) => render(t, 'parent_none', () => detail(508), a2lParentRoutes(),
      sizes: const [Size(390, 844)]));
}
