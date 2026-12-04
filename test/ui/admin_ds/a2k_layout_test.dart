// Layout checks (320x640 and 1400x900, ar/en, text scale 1.3) of the pages and pieces redesigned in split A2x/k:
// parent link requests and a request's page, the requirements and their editor, and the rest of the split's pages.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/admin/admin_parent_requests_page.dart';
import 'package:flutter_education_app/features/admin/admin_requirements_page.dart';
import 'package:flutter_education_app/features/parent/parent_link_providers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_api.dart';
import '../../support/redesign/a2x_k_fakes.dart';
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

  Future<void> layout(WidgetTester tester, Map<String, FakeHandler> routes, Widget Function() page) {
    final fake = FakeApi(routes, latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    return expectNoLayoutErrors(
      tester,
      () => ChangeNotifierProvider(create: (_) => LangProvider(storage: storage), child: page()),
      scaffold: false,
      frames: 12,
    );
  }

  testWidgets('parent link requests', (t) => layout(t, a2kLinkRoutes(), () => const AdminParentRequestsPage()));
  testWidgets('parent link request page', (t) => layout(t, a2kLinkRoutes(),
      () => ChangeNotifierProvider(create: (_) => AdminParentLinkProvider(), child: const ParentRequestDetailPage(id: 5))));
  testWidgets('requirements', (t) => layout(t, a2kRequirementRoutes(), () => const AdminRequirementsPage()));
  testWidgets('requirement editor', (t) => layout(t, a2kRequirementRoutes(),
      () => Scaffold(body: SingleChildScrollView(child: RequirementEditor(onSaved: () {}, onDelete: () {})))));
}
