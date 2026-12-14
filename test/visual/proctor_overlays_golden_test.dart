// Visual review of the exam hall's sitting overlays (B7), Arabic, 390 and 1360 wide:
//   flutter test test/visual/proctor_overlays_golden_test.dart --update-goldens
// → test/visual/goldens/proctor_<leave|locked|notes>_<390|1360>.png
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_overlays.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_words.dart';
import 'package:flutter_test/flutter_test.dart';

import 'home_screens_golden_test.dart' show pubspecFonts;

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
  final root = Platform.environment['FLUTTER_ROOT'];
  final exe = File(Platform.resolvedExecutable).absolute.path.replaceAll('\\', '/');
  final sdk = (root != null && root.isNotEmpty) ? '$root/bin/cache/artifacts/material_fonts' : '${exe.substring(0, exe.indexOf('/bin/cache/'))}/bin/cache/artifacts/material_fonts';
  await load('Roboto', [for (final w in ['regular', 'medium', 'bold']) '$sdk/roboto-$w.ttf']);
  await load('MaterialIcons', ['$sdk/materialicons-regular.otf']);
}

final _shot = GlobalKey();

void main() {
  setUpAll(() async {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    await _loadFonts();
  });

  Widget host(Widget body) {
    final theme = ThemeConfigProvider(api: ApiClient())..debugUseColors(jsonDecode(File('test/visual/fixtures/theme_production.json').readAsStringSync()) as Map<String, dynamic>);
    return ThemeConfigScope(
      provider: theme,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme.materialTheme(dark: false),
        builder: (context, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        home: RepaintBoundary(key: _shot, child: AppAreaScope(area: AppArea.exam, child: Scaffold(body: body))),
      ),
    );
  }

  testWidgets('proctor overlays', (tester) async {
    final prevLang = AppConfig.lang;
    debugDisableShadows = false;
    try {
      AppConfig.lang = 'ar';
      final pages = <String, Widget>{
        'leave': LeaveWarningOverlay(seconds: 7, total: 10, onReturn: () {}),
        'locked': ExamLockedScreen(reason: proctorLockReasonText('leave_timeout'), onLeave: () {}),
        'notes': ListView(padding: const EdgeInsets.all(16), children: [
          ProctorWarnBanner(category: 'looking_away', count: 1, max: 2, onClose: () {}),
          const SizedBox(height: 8),
          FullscreenAskBar(onEnter: () {}),
          const SizedBox(height: 24),
          const SizedBox(height: 360, child: ExamLockedScreen(checking: true)),
        ]),
      };
      for (final w in const [390.0, 1360.0]) {
        for (final e in pages.entries) {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(w, w < 600 ? 844 : 900);
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(host(e.value));
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(tester.takeException(), isNull);
          await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/proctor_${e.key}_${w.toInt()}.png'));
        }
      }
    } finally {
      AppConfig.lang = prevLang;
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      debugDisableShadows = true;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    }
  });
}
