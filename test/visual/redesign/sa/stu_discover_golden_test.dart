// Review renders of the student's discovery pages (Stu1Discover explore / category / journey / recs / favourites),
// the teachers pages (Stu2Teachers) and the analysis (Stu2Analysis) over FakeApi with the CAST demo data, 390x844
// and 1360x900, next to D:/platform/redesign-ref/ref/student/035..041, 144..154 and 155..160. Not a CI suite.
//
//   flutter test test/visual/redesign/sa/stu_discover_golden_test.dart --update-goldens [--plain-name explore]
@Tags(['visual'])
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/core/providers.dart';
import 'package:flutter_education_app/main.dart' show navigatorKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../perf/home_requests_harness.dart' show homeRoutes;
import '../../../support/fake_api.dart';
import '../kit_golden_harness.dart';
import 'stu_discover_fakes.dart';

late StorageService _storage;

String _pubCache() =>
    Platform.environment['PUB_CACHE'] ?? '${Platform.environment['LOCALAPPDATA'] ?? ''}/Pub/Cache'.replaceAll(r'\\', '/');

Future<void> _shoot(WidgetTester tester, String name, Size size, String lang, Widget Function() page,
    {Future<void> Function(WidgetTester tester)? then}) async {
  AppConfig.lang = lang;
  await _storage.saveUser({'id': 7, 'name': stuT('فيصل العنزي', 'Faisal Al-Anazi'), 'gmail': 'faisal@example.com', 'role': 'student'});
  final api = FakeApi({
    ...homeRoutes(),
    ...discoverRoutes(),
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
          child: Directionality(textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
              child: RepaintBoundary(key: key, child: w!)),
        ),
        home: page(),
      ),
    ),
  ));
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  if (then != null) {
    await then(tester);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
  if (const bool.fromEnvironment('FULL')) {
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

  for (final s in discoverShots) {
    for (final (w, h) in [(390.0, 844.0), (1360.0, 900.0)]) {
      for (final lang in s.langs) {
        testWidgets('${s.name} ${w.toInt()} $lang', (tester) async {
          debugDisableShadows = false;
          try {
            await _shoot(tester, 'stu_${s.name}_${w.toInt()}_$lang', Size(w, h), lang, s.page, then: s.then);
          } finally {
            debugDisableShadows = true;
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          }
        });
      }
    }
  }
}
