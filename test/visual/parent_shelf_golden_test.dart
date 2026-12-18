// VISUAL review renders of the parent home's bookcase (parent-shelf): flutter test test/visual/parent_shelf_golden_test.dart --update-goldens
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
import 'package:flutter_education_app/features/parent/parent_home_shelf.dart';
import 'package:flutter_education_app/features/parent/parent_overview.dart';
import 'package:flutter_test/flutter_test.dart';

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

List<ParentChildOverview> _kids() => [
      for (var k = 0; k < 4; k++)
        ParentChildOverview.fromJson({
          'child': {'id': 100 + k, 'name': ['عبد الرحمن محمد', 'سارة', 'يوسف أحمد', 'مريم'][k]},
          'books': k == 1
              ? <Map<String, dynamic>>[]
              : [
                  for (var i = 0; i < (k == 0 ? 9 : 3); i++)
                    {'course_id': k * 100 + i, 'name_ar': ['الرياضيات', 'الفيزياء الحديثة', 'قواعد اللغة العربية', 'الأحياء'][i % 4], 'name_en': ['Maths', 'Modern physics', 'Arabic grammar', 'Biology'][i % 4], 'progress': (i * 23 + 10) % 101},
                ],
          'books_total': k == 1 ? 0 : (k == 0 ? 9 : 3),
        }),
    ];

void main() {
  setUpAll(() async {
    await _loadFonts();
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  });

  for (final size in const [Size(390, 1100), Size(1360, 1000)]) {
    for (final lying in [false, true]) {
      for (final lang in ['ar', 'en']) {
        final name = '${size.width.toInt()}_${lang}_${lying ? 'lying' : 'upright'}';
        testWidgets('parent shelf $name', (tester) async {
          AppConfig.lang = lang;
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = size;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });
          final theme = ThemeConfigProvider(api: ApiClient());
          await tester.pumpWidget(ThemeConfigScope(
            provider: theme,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: theme.materialTheme(dark: false),
              builder: (context, w) =>
                  Directionality(textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr, child: w!),
              home: Builder(
                builder: (context) => Scaffold(
                  backgroundColor: context.colors.background,
                  body: RepaintBoundary(
                    key: const ValueKey('shot'),
                    child: ColoredBox(
                      color: context.colors.background,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(AppSpace.md),
                        child: ParentHomeShelf(children: _kids(), horizontal: lying, onOpenCourse: (_, _) {}, onAll: () {}),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ));
          await tester.pump(const Duration(milliseconds: 300));
          await expectLater(find.byKey(const ValueKey('shot')), matchesGoldenFile('goldens/parent_shelf_$name.png'));
        });
      }
    }
  }
}
