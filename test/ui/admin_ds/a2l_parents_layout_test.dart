// Layout checks (320x640 and 1400x900, ar/en, text scale 1.3) of the admin parents directory (split A2x/l,
// reference rows 027 / 028): the list, the list with a parent's side panel, a parent's page, and the plain-value
// pieces (a row, a linked child, the Filters sheet, the Link a child sheet).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/admin/admin_parents_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_api.dart';
import '../../support/redesign/a2x_l_fakes.dart';
import '../layout_harness.dart';

void main() {
  late StorageService storage;

  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = await StorageService.getInstance();
    mockRequestPlugins();
    AppConfig.lang = 'ar';
  });

  Future<void> layout(WidgetTester tester, Map<String, FakeHandler> routes, Widget Function() page,
      {Future<void> Function(WidgetTester)? act}) {
    final fake = FakeApi(routes, latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    return expectNoLayoutErrors(
      tester,
      () => ChangeNotifierProvider(create: (_) => LangProvider(storage: storage), child: page()),
      scaffold: false,
      frames: 12,
      act: act,
    );
  }

  testWidgets('parents list', (t) => layout(t, a2lParentRoutes(), () => const AdminParentsPage()));
  testWidgets('parents list, empty', (t) => layout(t, a2lParentRoutes(empty: true), () => const AdminParentsPage()));
  testWidgets('parents list with the side panel', (t) => layout(t, a2lParentRoutes(), () => const AdminParentsPage(),
      act: (t) async {
        final rows = find.byType(ParentRow);
        if (rows.evaluate().isEmpty) return;
        await t.tap(rows.first, warnIfMissed: false);
        for (var i = 0; i < 12; i++) {
          await t.pump(const Duration(milliseconds: 50));
        }
      }));
  testWidgets('parent page', (t) => layout(t, a2lParentRoutes(),
      () => ChangeNotifierProvider(create: (_) => AdminParentsProvider(), child: const AdminParentDetailPage(id: 501))));
  testWidgets('parent page, no children', (t) => layout(t, a2lParentRoutes(),
      () => ChangeNotifierProvider(create: (_) => AdminParentsProvider(), child: const AdminParentDetailPage(id: 508))));
  testWidgets('parent row and linked child', (t) => layout(t, const {}, () => Scaffold(
      body: ListView(children: [
        for (final r in a2lParentRows()) ParentRow(r: r, table: true),
        for (final r in a2lParentRows()) ParentRow(r: r, table: false),
        const ChildLinkTile(name: 'عبدالرحمن بن عبدالعزيز الشمري', line: 'الثاني الثانوي، 6 دورات، متقدم', seed: 3),
      ]))));
  testWidgets('filters sheet', (t) => layout(t, const {}, () => Scaffold(
      body: ParentFiltersSheet(status: 'never', linked: false, signedIn: '90d', onApply: (_, _, _) {}))));
  testWidgets('link a child sheet and rows', (t) => layout(t, const {}, () => Scaffold(
      body: ChangeNotifierProvider(
        create: (_) => AdminParentsProvider(),
        child: ListView(children: [
          const LinkChildSheet(parentName: 'عبدالله بن عبدالعزيز الحربي', linkedIds: {1}),
          LinkChildRow(r: const {'id': 1, 'name': 'ريم عبدالله الحربي', 'gmail': 'reem.abdullah.alharbi@example.com'}, linked: true),
          LinkChildRow(r: const {'id': 2, 'name': 'سلطان عبدالله بن عبدالعزيز الحربي', 'gmail': 'sultan@example.com'}),
        ]),
      ))));
}
