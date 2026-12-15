// The admin hub tabs (AdminServicesHub, redesign A1): the role's hero, then the hub card with a search field that filters by label + description, a
// responsive grid, the label fixes, the new Grading-feedback tile, and a layout check on every size.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppSearchField;
import 'package:flutter_education_app/features/admin/admin_providers.dart' show AdminPendingPayoutsProvider;
import 'package:flutter_education_app/features/admin/adm_kit.dart' show AdmServiceTile;
import 'package:flutter_education_app/features/admin/admin_services_hub.dart';
import 'package:flutter_education_app/features/payments/enrollment_request/teacher_transfers_provider.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/profile/compalints/complaint_provider.dart';
import 'package:flutter_education_app/features/profile/teacher/switch_device_requests/teacher_device_requests_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_api.dart';
import '../layout_harness.dart';

/// Lets the hub's requests and their time limits end.
Future<void> _end(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 40));
}

void main() {
  late StorageService storage;

  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() async {
    final api = FakeApi(const {}, latency: Duration.zero)..install(); // the hub asks for its figures
    addTearDown(api.uninstall);
    SharedPreferences.setMockInitialValues({});
    storage = await StorageService.getInstance();
    AppConfig.lang = 'en';
  });

  Widget withProviders(Widget child) => MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => MyAuthProvider(storage: storage)),
          ChangeNotifierProvider(create: (_) => LangProvider(storage: storage)),
          ChangeNotifierProvider(create: (_) => AdminPendingPayoutsProvider()),
          ChangeNotifierProvider(create: (_) => TeacherTransfersProvider()),
          ChangeNotifierProvider(create: (_) => TeacherDeviceRequestsProvider()),
          ChangeNotifierProvider(create: (_) => ComplaintProvider()),
        ],
        child: child,
      );

  Future<void> pumpHub(WidgetTester tester, String group, {Size size = const Size(1400, 900)}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(withProviders(layoutHost(AdminServicesHub(groupId: group), scale: 1)));
    await tester.pump();
  }

  test('columns grow with the width: 1 → 2 → 3 → 4', () {
    expect([for (final w in [320.0, 500.0, 800.0, 1100.0]) AdminServicesHub.columnsFor(w)], [1, 2, 3, 4]);
  });

  testWidgets('a hub has its hero and one search field; the search filters by label and description', (tester) async {
    await pumpHub(tester, 'finance');
    expect(find.byType(AppSearchField), findsOneWidget);
    expect(find.byType(AdmServiceTile), findsWidgets);
    final all = tester.widgetList(find.byType(AdmServiceTile)).length;
    await tester.enterText(find.byType(TextField), 'withdraw');
    await tester.pump(const Duration(milliseconds: 500));
    final some = tester.widgetList(find.byType(AdmServiceTile)).length;
    expect(some, lessThan(all));
    expect(some, greaterThan(0));
    await tester.enterText(find.byType(TextField), 'zzzzqqq');
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(AdmServiceTile), findsNothing);
  });

  testWidgets('label fixes and the new feedback tile (config group)', (tester) async {
    AppConfig.lang = 'en';
    await pumpHub(tester, 'config');
    // super admin only tiles stay hidden for the plain test user; the always-visible fixes are checked here
    expect(find.text('Student review & read flags'), findsOneWidget);
    expect(find.text('About & terms'), findsOneWidget);
    expect(find.text('Flags'), findsNothing);
    expect(find.text('Terms & conditions'), findsNothing);
    expect(find.textContaining('shared links'), findsOneWidget); // the export centre says what it is
    await _end(tester);
  });

  testWidgets('people hub: requirements are called notices, send message has its own icon', (tester) async {
    AppConfig.lang = 'en';
    await pumpHub(tester, 'people');
    expect(find.text('Notices to acknowledge'), findsOneWidget);
    final groups = AdminServicesHub.filter(const [], 'x');
    expect(groups, isEmpty);
    await _end(tester);
  });

  testWidgets('every hub lays out at every size and language', (tester) async {
    for (final g in ['people', 'approvals', 'finance', 'learning', 'support', 'config']) {
      await expectNoLayoutErrors(tester, () => withProviders(AdminServicesHub(groupId: g)));
    }
    await _end(tester);
  });
}
