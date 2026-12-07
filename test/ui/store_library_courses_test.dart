// My Library holds the enrolled courses beside the store files: the REAL payload of GET /my-enrolled-courses (one
// active enrolment on the personal side) over the fake backend; and (v11 P5) EVERY enrolled course — every page, on
// "All" (the personal account and every organization) — through MyCoursesProvider's own paging.
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart' show RequestOptions;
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

Future<FakeApi> _pumpLibrary(WidgetTester tester, Object? Function(RequestOptions o) enrolled) async {
  translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  AppConfig.lang = 'ar';
  SharedPreferences.setMockInitialValues({});
  mockRequestPlugins();
  final storage = await StorageService.getInstance();
  final api = FakeApi({
    'GET /api/v1/my-enrolled-courses': enrolled,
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
  return api;
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 2));
}

void main() {
  testWidgets('a student with one active enrolment sees the course in My Library', (tester) async {
    final enrolled = jsonDecode(File('test/fixtures/store_library/my_enrolled_courses.json').readAsStringSync());
    await _pumpLibrary(tester, (_) => enrolled);
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('store.library.empty')), findsNothing);
    expect(find.byKey(const ValueKey('store.library.course.11')), findsOneWidget);
    await _unmount(tester);
  });

  testWidgets('every enrolled course: all the pages, the personal account and the organizations', (tester) async {
    final fixture = jsonDecode(File('test/fixtures/store_library/my_enrolled_courses.json').readAsStringSync()) as Map;
    final base = Map<String, dynamic>.from((fixture['items'] as List).first as Map);
    // 45 courses: the even ones of an organization, the odd ones personal
    final all = [
      for (var i = 1; i <= 45; i++)
        {...base, 'id': 100 + i, 'name_ar': 'دورة $i', 'name_en': 'Course $i', 'org': i.isEven ? {'id': 4, 'name_ar': 'جامعة', 'name_en': 'University'} : null},
    ];
    final api = await _pumpLibrary(tester, (o) {
      final skip = int.parse('${o.queryParameters['skip'] ?? 0}');
      final limit = int.parse('${o.queryParameters['limit'] ?? 20}');
      final page = all.skip(skip).take(limit).toList();
      return {
        'items': page,
        'total': all.length,
        'scope': o.queryParameters['scope'],
        'has_more': skip + page.length < all.length,
        'scopes': [
          {'kind': 'personal', 'count': 23},
          {'kind': 'org', 'org_id': 4, 'count': 22},
        ],
      };
    });
    expect(tester.takeException(), isNull);
    final pages = api.calls.where((c) => c.path == '/api/v1/my-enrolled-courses').toList();
    expect([for (final c in pages) c.query['skip']], ['0', '20', '40'], reason: 'every page, once');
    expect(pages.every((c) => c.query['scope'] == 'all'), isTrue, reason: 'the personal account and every organization');
    // the first and the last page's courses are both on the shelf
    expect(find.byKey(const ValueKey('store.library.course.101')), findsOneWidget);
    await tester.dragUntilVisible(
        find.byKey(const ValueKey('store.library.course.145')), find.byType(Scrollable).first, const Offset(0, -400));
    expect(find.byKey(const ValueKey('store.library.course.145')), findsOneWidget);
    await _unmount(tester);
  });
}
