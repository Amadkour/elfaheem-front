// Review renders of every role's REAL dashboard shell (sidebar, top bar, phone header and bar) over FakeApi, 390x844
// and 1360x900, ar / en, next to D:/platform/redesign-ref/ref/<role>/001_*.{phone,web}.png. Not a CI suite.
//
//   flutter test test/visual/redesign/shell_roles_golden_test.dart --update-goldens [--plain-name student]
@Tags(['visual'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/core/providers.dart';
import 'package:flutter_education_app/features/admin/admin_dashboard_screen.dart';
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/home/student/dashboard/dashboard_screen.dart';
import 'package:flutter_education_app/features/home/teacher/dashboard/teacher_dashboard_screen.dart';
import 'package:flutter_education_app/features/parent/parent_dashboard_screen.dart';
import 'package:flutter_education_app/main.dart' show navigatorKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../perf/home_requests_harness.dart' show homeRoutes;
import '../../support/fake_api.dart';
import 'kit_golden_harness.dart';

late StorageService _storage;

String _pubCache() =>
    Platform.environment['PUB_CACHE'] ?? '${Platform.environment['LOCALAPPDATA'] ?? ''}/Pub/Cache'.replaceAll(r'\\', '/');

Future<void> _shoot(WidgetTester tester, String name, Size size, String lang, String role, Widget screen) async {
  AppConfig.lang = lang;
  // a guest (ref/student/026): no account, the student shell with its locks, chip and card
  if (role == 'guest') {
    await _storage.clearUser();
    GuestState.instance.start();
  } else {
    GuestState.instance.stop();
    await _storage.saveUser({
      'id': 7,
      'name': lang == 'ar' ? 'فيصل العنزي' : 'Faisal Al-Anazi',
      'gmail': 'faisal@example.com',
      'role': role,
    });
  }
  final api = FakeApi({...homeRoutes()}, fallback: (_) => const <String, dynamic>{}, latency: const Duration(milliseconds: 5));
  api.install();
  AppModeController.applyContext = (_) {};
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  final theme = ThemeConfigProvider(api: ApiClient());
  final key = GlobalKey();
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(MultiProvider(
    providers: appProviders(storage: _storage, api: ApiClient()),
    child: ThemeConfigScope(
      provider: theme,
      child: MaterialApp(
        navigatorKey: navigatorKey,
        debugShowCheckedModeBanner: false,
        theme: theme.materialTheme(dark: false),
        builder: (context, w) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling, disableAnimations: true),
          child: Directionality(textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr, child: w!),
        ),
        home: RepaintBoundary(key: key, child: screen),
      ),
    ),
  ));
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await expectLater(find.byKey(key), matchesGoldenFile('goldens/shell_roles/$name.png'));
  await tester.pumpWidget(const SizedBox());
  for (var i = 0; i < 70; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
  api.uninstall();
}

void main() {
  setUpAll(() async {
    _storage = await kitGoldenSetUp();
    final cupertino = File('${_pubCache()}/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf');
    if (cupertino.existsSync()) {
      await (FontLoader('packages/cupertino_icons/CupertinoIcons')
            ..addFont(Future.value(ByteData.sublistView(cupertino.readAsBytesSync()))))
          .load();
    }
    mockRequestPlugins();
  });

  final roles = <(String, String, Widget Function())>[
    ('student', 'student', () => const DashboardScreen()),
    ('teacher', 'teacher', () => const TeacherDashboardScreen()),
    ('parent', 'parent', () => const ParentDashboardScreen()),
    ('admin', 'admin', () => const AdminDashboardScreen()),
    ('super', 'super-admin', () => const AdminDashboardScreen()),
    ('guest', 'guest', () => const DashboardScreen()),
  ];
  for (final (name, role, screen) in roles) {
    for (final (w, h) in [(390.0, 844.0), (1360.0, 900.0)]) {
      for (final lang in ['ar', 'en']) {
        testWidgets('$name ${w.toInt()} $lang', (tester) async {
          debugDisableShadows = false;
          try {
            await _shoot(tester, '${name}_${w.toInt()}_$lang', Size(w, h), lang, role, screen());
          } finally {
            GuestState.instance.stop();
            debugDisableShadows = true;
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          }
        });
      }
    }
  }
}
