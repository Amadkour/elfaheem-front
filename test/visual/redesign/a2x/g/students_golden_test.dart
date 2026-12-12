// VISUAL review renders (tag visual, not a CI suite) of the admin's students and teachers lists (AdminUsersPage) with
// demo data near the reference's numbers: 390x844 (phone) and 1100x900 (the page column beside the 260 px sidebar).
// Compare with D:/platform/redesign-ref/ref/admin/005_AdmStudents_screen-list.* and 014_AdmTeachers_screen-list.*.
//
//   flutter test test/visual/redesign/a2x/g/students_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/attention/attention_service.dart';
import 'package:flutter_education_app/design/master_detail/master_detail_scaffold.dart';
import 'package:flutter_education_app/features/admin/admin_filters.dart';
import 'package:flutter_education_app/features/admin/admin_providers.dart';
import 'package:flutter_education_app/features/admin/admin_users_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../../../support/redesign/a2x_g_fakes.dart';
import '../../kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

Future<void> _render(WidgetTester tester, String name, Widget Function() build,
    {List<String> langs = const ['ar'], Future<void> Function(WidgetTester t)? act, List<Size> sizes = _sizes}) async {
  final storage = await kitGoldenSetUp();
  await a1SignIn();
  mockRequestPlugins();
  final fake = FakeApi(gRoutes(), latency: const Duration(milliseconds: 10))..install();
  addTearDown(fake.uninstall);
  AttentionService.instance.bumpLocal(AttentionTabs.adminUsers, 11);
  addTearDown(() => AttentionService.instance.bumpLocal(AttentionTabs.adminUsers, -11));
  await kitRender(tester, 'g/$name', build,
      storage: storage, sizes: sizes, modes: const [false], langs: langs, grow: false, scaffold: false, act: act);
}

/// A sheet's body as the side sheet draws it (the sheet itself opens in the root overlay, outside the capture).
Widget _sheet(Widget child) => Builder(
      builder: (context) => Align(
        alignment: AlignmentDirectional.centerEnd,
        child: SizedBox(
          width: 390,
          child: Material(color: Theme.of(context).colorScheme.surface, child: child),
        ),
      ),
    );

/// Ticks the 3rd, 5th and 6th rows (the reference's selection).
Future<void> _pick(WidgetTester t) async {
  // the reference's two active filters: subscribed, last sign-in within 30 days
  final host = Provider.of<AdminUsersProvider>(t.element(find.byType(MasterDetailScaffold)), listen: false);
  unawaited(host.setAdv('subscription_status', 'active'));
  unawaited(host.setAdv('last_login', '30d'));
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
  final boxes = find.byType(Checkbox);
  for (final i in [3, 5, 6]) {
    if (boxes.evaluate().length > i) await t.tap(boxes.at(i), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 50));
  }
}

AdminUsersProvider _filtered() => AdminUsersProvider('student')
  ..adv.addAll({'status': 'active', 'subscription_status': 'active', 'verified': true, 'last_login': '30d', 'created_from': DateTime(2026, 6, 17)});

void main() {
  testWidgets('g students list', (t) => _render(t, 'students_list', () => const AdminUsersPage(role: 'student', embedded: true),
      langs: const ['ar', 'en'], act: _pick));
  testWidgets('g students filters', (t) => _render(t, 'students_filters',
      () => _sheet(AdminFilterSheet(host: _filtered(), specs: adminUserFilterSpecs('student'), sort: adminUserSort, title: 'فلتر الطلاب')),
      sizes: const [Size(390, 1400)]));
  testWidgets('g students add', (t) => _render(t, 'students_add',
      () => _sheet(AdminUserFormSheet(provider: AdminUsersProvider('student'))), sizes: const [Size(390, 844)]));
  testWidgets('g teachers list', (t) => _render(t, 'teachers_list', () => const AdminUsersPage(role: 'teacher', embedded: true),
      langs: const ['ar', 'en']));
}
