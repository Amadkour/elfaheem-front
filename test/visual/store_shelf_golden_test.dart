// VISUAL review renders of the book shelves (D-1925): the home's "My library" card and the course page's "The
// teacher's books for this course" card (owned books checked, the second book hovered), real fonts, 390x844 and
// 1360x900, ar / en, light / dark, into test/visual/goldens/store_shelf_*.png. Not a CI suite; compared by eye.
//
//   flutter test test/visual/store_shelf_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/home_a2.dart' show HomeSideCard;
import 'package:flutter_education_app/features/store/store_shelf.dart';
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

const _titles = [
  ('ملخص الفيزياء الشامل للصف الثالث الثانوي', 'Complete physics summary, grade 12'),
  ('مذكرة الكيمياء العضوية', 'Organic chemistry notes'),
  ('بنك أسئلة الرياضيات', 'Maths question bank'),
  ('قواعد اللغة العربية', 'Arabic grammar'),
  ('الأحياء: الوراثة', 'Biology: genetics'),
  ('English grammar in use', 'English grammar in use'),
  ('التاريخ الحديث', 'Modern history'),
  ('الجغرافيا', 'Geography'),
];

List<StoreShelfBook> _books(int n, {bool mixed = false}) => [
      for (var i = 0; i < n; i++)
        StoreShelfBook(
          id: 11 + i * 7,
          title: AppConfig.lang == 'ar' ? _titles[i].$1 : _titles[i].$2,
          owned: !mixed || i.isEven,
        ),
    ];

void main() {
  setUpAll(() async {
    await _loadFonts();
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  });

  for (final size in goldenSizes(const [Size(390, 844), Size(1360, 900)])) {
    for (final dark in goldenThemes()) {
      for (final lang in ['ar', 'en']) {
        final name = '${size.width.toInt()}_${lang}_${dark ? 'dark' : 'light'}';
        testWidgets('shelves $name', (tester) async {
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
              darkTheme: theme.materialTheme(dark: true),
              themeMode: dark ? ThemeMode.dark : ThemeMode.light,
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
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          HomeSideCard(
                            title: 'sd_h_library'.tr,
                            icon: Icons.local_library_rounded,
                            actionLabel: 'store_shelf_all'.tr,
                            onAction: () {},
                            child: StoreBookShelf(books: _books(8), onOpen: (_) {}),
                          ),
                          const SizedBox(height: AppSpace.md),
                          CourseBookShelfCard(books: _books(3, mixed: true), onOpen: (_) {}),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ));
          await tester.pump(const Duration(milliseconds: 300));
          final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
          await g.addPointer(location: tester.getCenter(find.byKey(const ValueKey('store.shelf.18')).last));
          addTearDown(g.removePointer);
          await g.moveBy(const Offset(1, 1));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          await expectLater(find.byKey(const ValueKey('shot')), matchesGoldenFile('goldens/store_shelf_$name.png'));
        });
      }
    }
  }
}
