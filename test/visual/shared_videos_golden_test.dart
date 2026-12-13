// Visual review renders of «فيديوهات مُشاركة» (D-2331 … D-2333, G3): the page with five links, the expiry sheet of
// an expired link ("Renew the link") and the access-code sheet right after a code is made (the code shown once) —
// compared by eye like the other test/visual files (NOT a CI suite):
//
//   flutter test test/visual/shared_videos_golden_test.dart --update-goldens
//
// → test/visual/goldens/shared_videos_<page|expiry|code>_<width>_<lang>_<light|dark>.png at 390×844 and 1360×900.
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/features/courses/shared_videos/shared_videos_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/shared_videos_test.dart' show FakeSharedVideosApi, fiveLinks;
import 'golden_sizes.dart';
import 'home_screens_golden_test.dart' show pubspecFonts;

String _sdkFonts() {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null && root.isNotEmpty) return '$root/bin/cache/artifacts/material_fonts';
  final exe = File(Platform.resolvedExecutable).absolute.path.replaceAll('\\', '/');
  return '${exe.substring(0, exe.indexOf('/bin/cache/'))}/bin/cache/artifacts/material_fonts';
}

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final p in paths) {
      loader.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
    }
    await loader.load();
  }

  for (final (family, assets) in pubspecFonts(File('pubspec.yaml').readAsStringSync())) {
    await load(family, assets);
  }
  final sdk = _sdkFonts();
  await load('Roboto', [for (final w in ['regular', 'medium', 'bold']) '$sdk/roboto-$w.ttf']);
  await load('MaterialIcons', ['$sdk/materialicons-regular.otf']);
}

final _shot = GlobalKey();

void main() {
  setUpAll(() async {
    final all = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    all.addAll(jsonDecode(File('docs/teacher-home/strings/G3.json').readAsStringSync()) as Map<String, dynamic>);
    translation = all;
    await _loadFonts();
  });
  setUp(() {
    AppConfig.disableList = [];
    AppTime.nowOverride = () => DateTime.utc(2026, 12, 13, 10);
  });
  tearDown(() => AppTime.nowOverride = null);

  Widget host({required bool dark}) {
    final theme = ThemeConfigProvider(api: ApiClient());
    final rtl = AppConfig.lang == 'ar';
    return ThemeConfigScope(
      provider: theme,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme.materialTheme(dark: false),
        darkTheme: theme.materialTheme(dark: true),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        builder: (context, w) => RepaintBoundary(
          key: _shot,
          child: Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: w!),
        ),
        home: SharedVideosPage(courseId: 5, courseName: 'الرياضيات — الصف الأول', api: FakeSharedVideosApi(fiveLinks())),
      ),
    );
  }

  Future<void> frames(WidgetTester t) async {
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> scene(WidgetTester tester, String name, {Future<void> Function(WidgetTester)? act}) async {
    final prevLang = AppConfig.lang;
    debugDisableShadows = false;
    try {
      for (final size in goldenSizes(const [Size(390, 844), Size(1360, 900)])) {
        for (final lang in const ['ar']) {
          for (final dark in goldenThemes()) {
            AppConfig.lang = lang;
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = size;
            await tester.pumpWidget(const SizedBox());
            await tester.pumpWidget(host(dark: dark));
            await frames(tester);
            if (act != null) {
              await act(tester);
              await frames(tester);
            }
            expect(tester.takeException(), isNull);
            await expectLater(find.byKey(_shot),
                matchesGoldenFile('goldens/shared_videos_${name}_${size.width.toInt()}_${lang}_${dark ? 'dark' : 'light'}.png'));
          }
        }
      }
    } finally {
      AppConfig.lang = prevLang;
      debugDisableShadows = true;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    }
  }

  testWidgets('page', (tester) => scene(tester, 'page'));

  testWidgets('expiry sheet', (tester) => scene(tester, 'expiry', act: (t) async {
        await Scrollable.ensureVisible(t.element(find.byKey(const ValueKey('sv.renew.3'))), alignment: .5);
        await frames(t);
        await t.tap(find.byKey(const ValueKey('sv.renew.3')));
      }));

  testWidgets('code sheet, shown once', (tester) => scene(tester, 'code', act: (t) async {
        await Scrollable.ensureVisible(t.element(find.byKey(const ValueKey('sv.more.1'))), alignment: .5);
        await frames(t);
        await t.tap(find.byKey(const ValueKey('sv.more.1')));
        await frames(t);
        await t.tap(find.byKey(const ValueKey('sv.action.code')));
        await frames(t);
        await t.tap(find.byKey(const ValueKey('sv.code.generate')));
      }));
}
