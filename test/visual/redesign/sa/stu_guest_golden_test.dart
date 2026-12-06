// Review renders of the REAL guest home (shell + home) over FakeApi with the REAL public payloads saved in
// test/fixtures/payloads/guest_home.json (GET /teacher/student-dashboard, no token) and guest_categories.json,
// 390x844 and 1360x900, next to D:/platform/redesign-ref/ref/student/026_Stu1Public_screen-guesthome.*. Not a CI suite.
//
//   flutter test test/visual/redesign/sa/stu_guest_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/core/providers.dart';
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/home/student/dashboard/dashboard_screen.dart';
import 'package:flutter_education_app/main.dart' show navigatorKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../support/fake_api.dart';
import '../kit_golden_harness.dart';

late StorageService _storage;

dynamic _fixture(String name) => jsonDecode(File('test/fixtures/payloads/$name.json').readAsStringSync());

String _pubCache() =>
    Platform.environment['PUB_CACHE'] ?? '${Platform.environment['LOCALAPPDATA'] ?? ''}/Pub/Cache'.replaceAll(r'\', '/');

Future<void> _shoot(WidgetTester tester, String name, Size size, String lang, {bool tall = false}) async {
  AppConfig.orgsEnabled = false;
  AppConfig.lang = lang;
  AppDigits.mode = 'arabic_indic';
  GuestState.instance.start();
  final api = FakeApi({
    'GET /api/v1/teacher/student-dashboard': (_) => _fixture('guest_home'),
    'GET /api/v1/categories': (_) => _fixture('guest_categories'),
  }, fallback: (_) => const <String, dynamic>{}, latency: const Duration(milliseconds: 5));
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
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
          child: Directionality(textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr, child: w!),
        ),
        home: RepaintBoundary(key: key, child: const DashboardScreen()),
      ),
    ),
  ));
  await tester.runAsync(() => precacheImage(const AssetImage('assets/images/logo_mark_on_dark.png'), tester.element(find.byType(MaterialApp))));
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  if (tall) {
    for (var i = 0; i < 4; i++) {
      var extra = 0.0;
      for (final e in find.byType(Scrollable).evaluate()) {
        final s = (e as StatefulElement).state as ScrollableState;
        if (s.position.axis == Axis.vertical && s.position.hasContentDimensions) extra = math.max(extra, s.position.maxScrollExtent);
      }
      if (extra < 1) break;
      tester.view.physicalSize = Size(size.width, math.min(5000, tester.view.physicalSize.height + extra));
      for (var j = 0; j < 4; j++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }
  }
  await expectLater(find.byKey(key), matchesGoldenFile('goldens/$name.png'));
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
  tearDown(() {
    GuestState.instance.stop();
    AppDigits.mode = 'latin';
    AppConfig.orgsEnabled = true;
    debugDisableShadows = true;
  });

  for (final (w, h) in [(390.0, 844.0), (1360.0, 900.0)]) {
    for (final lang in ['ar', 'en']) {
      testWidgets('guest home ${w.toInt()} $lang', (tester) async {
        debugDisableShadows = false;
        try {
          await _shoot(tester, 'stu_guest_${w.toInt()}_$lang', Size(w, h), lang);
        } finally {
          debugDisableShadows = true;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }
      });
    }
  }
  for (final w in [390.0, 1360.0]) {
    testWidgets('guest home tall ${w.toInt()}', (tester) async {
      debugDisableShadows = false;
      try {
        await _shoot(tester, 'stu_guest_tall_${w.toInt()}_ar', Size(w, 900), 'ar', tall: true);
      } finally {
        debugDisableShadows = true;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }
    });
  }
}
