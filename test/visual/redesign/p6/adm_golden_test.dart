// VISUAL review renders of the admin pages against D:/platform/redesign-ref/ref/admin/021-052: 390x844 and 1360x900,
// Arabic, light. Not a CI suite.
//
//   flutter test test/visual/redesign/p6/adm_golden_test.dart --update-goldens [--plain-name hub]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/app_data_table.dart' show AppDataTable;
import 'package:flutter_education_app/design/app_tabs.dart' show AppUnderlineTabs;
import 'package:flutter_education_app/features/admin/admin_courses_page.dart';
import 'package:flutter_education_app/features/admin/admin_parent_requests_page.dart';
import 'package:flutter_education_app/features/admin/admin_parents_page.dart';
import 'package:flutter_education_app/features/admin/admin_providers.dart' show AdminPendingPayoutsProvider;
import 'package:flutter_education_app/features/admin/admin_services_hub.dart';
import 'package:flutter_education_app/features/payments/enrollment_request/teacher_transfers_provider.dart';
import 'package:flutter_education_app/features/profile/compalints/complaint_provider.dart';
import 'package:flutter_education_app/features/profile/teacher/switch_device_requests/teacher_device_requests_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../support/fake_api.dart';
import '../../../support/redesign/a1_fakes.dart';
import '../../../support/redesign/a2x_h_fakes.dart';
import '../../../support/redesign/a2x_j_fakes.dart';
import '../../../support/redesign/a2x_k_fakes.dart';
import '../../../support/redesign/a2x_l_fakes.dart';
import '../../../support/redesign/p6_adm_fakes.dart';
import '../kit_golden_harness.dart';

Widget _providers(Widget child) => MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AdminPendingPayoutsProvider()),
        ChangeNotifierProvider(create: (_) => TeacherTransfersProvider()),
        ChangeNotifierProvider(create: (_) => TeacherDeviceRequestsProvider()),
        ChangeNotifierProvider(create: (_) => ComplaintProvider()),
      ],
      child: child,
    );

void main() {
  late StorageService storage;

  Future<void> render(WidgetTester tester, String name, Widget Function() build,
      {String role = 'admin', bool grow = true, List<Size> sizes = kitGoldenSizes, Map<String, FakeHandler> routes = const {}, Future<void> Function(WidgetTester)? act}) async {
    storage = await kitGoldenSetUp();
    await a1SignIn(role: role);
    mockRequestPlugins();
    final fake = FakeApi({...a1Routes(), ...p6HubRoutes(), ...routes}, latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(tester, 'p6/$name', () => _providers(build()),
        storage: storage, modes: const [false], langs: const ['ar'], sizes: sizes, grow: grow, scaffold: false, act: act);
  }

  for (final g in ['people', 'learning', 'support']) {
    testWidgets('hub $g', (t) => render(t, 'hub_$g', () => AdminServicesHub(groupId: g)));
  }

  Widget nav(Widget w) => Navigator(onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => w));
  const list = [Size(390, 1400), Size(1100, 900)];
  Map<String, FakeHandler> courses() {
    final base = a2hRoutes();
    return {
      ...base,
      'GET /api/v1/entities/courses/*': (o) =>
          o.uri.path.endsWith('/students') ? a2jFixture('entity_course_students') : a2jFixture('entity_course'),
      for (final e in base.entries)
        if (e.key.startsWith('GET /api/v1/admin/courses/')) e.key: (o) => {...(e.value(o) as Map), ...p6CourseExtras()},
    };
  }

  testWidgets('courses list', (t) => render(t, 'courses', () => const AdminCoursesPage(), sizes: list, grow: false, routes: courses(), act: (t) async {
        await t.tap(find.bySemanticsLabel('ad6_pick'.tr).at(1), warnIfMissed: false);
        await t.pumpAndSettle();
      }));
  testWidgets('courses form', (t) => render(t, 'courses_form', () => nav(const AdminCoursesPage(autoAdd: true)), sizes: list, grow: false, routes: courses()));
  for (final tab in ['a2j_cd_overview', 'a2j_cd_students', 'a2j_cd_manage']) {
    testWidgets('courses detail $tab',
        (t) => render(t, 'courses_$tab', () => nav(const AdminCoursesPage()), sizes: const [Size(390, 1400), Size(1100, 1400)], grow: false, routes: courses(), act: (t) async {
              await t.tap(find.text('الرياضيات: الدوال الأسية').first);
              await t.pumpAndSettle(const Duration(milliseconds: 50));
              await t.tap(find.descendant(of: find.byType(AppUnderlineTabs), matching: find.textContaining(tab.tr)).first);
              await t.pumpAndSettle(const Duration(milliseconds: 50));
            }));
  }

  const tall = [Size(390, 1400), Size(1100, 900)];
  testWidgets('parents', (t) => render(t, 'parents', () => const AdminParentsPage(), sizes: tall, grow: false, routes: a2lParentRoutes()));
  testWidgets('parents open', (t) => render(t, 'parents_open', () => nav(const AdminParentsPage()), sizes: tall, grow: false, routes: a2lParentRoutes(), act: (t) async {
        await t.tap(find.byKey(AppDataTable.rowKey(501)).first);
        await t.pumpAndSettle(const Duration(milliseconds: 50));
      }));
  testWidgets('links', (t) => render(t, 'links', () => const AdminParentRequestsPage(), sizes: tall, grow: false, routes: {...a2kLinkRoutes()}));
  testWidgets('links reject', (t) => render(t, 'links_reject', () => const AdminParentRequestsPage(), sizes: const [Size(1100, 1100)], grow: false, routes: {...a2kLinkRoutes()}, act: (t) async {
        await t.tap(find.text('pl_reject'.tr).last);
        await t.pumpAndSettle();
      }));
}
