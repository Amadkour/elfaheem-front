// My Library holds the enrolled courses beside the store files: the REAL payload of GET /my-enrolled-courses (one
// active enrolment on the personal side) over the fake backend, on a fresh MyCoursesProvider.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/core/providers.dart';
import 'package:flutter_education_app/features/store/store_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';

void main() {
  testWidgets('a student with one active enrolment sees the course in My Library', (tester) async {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    AppConfig.lang = 'ar';
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    final storage = await StorageService.getInstance();
    final enrolled = jsonDecode(File('test/fixtures/store_library/my_enrolled_courses.json').readAsStringSync());
    final api = FakeApi({
      'GET /api/v1/my-enrolled-courses': (_) => enrolled,
      'GET /api/v1/store/library': (_) => {'items': []},
      'GET /api/v1/store/orders': (_) => {'items': [], 'total': 0},
    }, fallback: (_) => const <String, dynamic>{});
    api.install();
    addTearDown(api.uninstall);
    AppModeController.applyContext = (_) {};
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final theme = ThemeConfigProvider(api: ApiClient());
    await tester.pumpWidget(MultiProvider(
      providers: appProviders(storage: storage, api: ApiClient()),
      child: ThemeConfigScope(provider: theme, child: const MaterialApp(home: StoreLibraryPage())),
    ));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('store.library.empty')), findsNothing);
    expect(find.byKey(const ValueKey('store.library.course.11')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
