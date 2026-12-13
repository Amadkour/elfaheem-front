// VISUAL review of the price seal (D-2311): the seals alone, the home's course tickets and study-subject cards, and the
// course hero's cover corner, at 390 and 1360, ar / en, light / dark, into test/visual/goldens/seal_*.png. Not a CI suite.
//
//   flutter test test/visual/course_price_seal_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/courses/course_price_seal.dart';
import 'package:flutter_education_app/features/courses/course_space/course_space.dart';
import 'package:flutter_education_app/features/home/student/home_market.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrency;
import 'package:flutter_test/flutter_test.dart';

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

Widget _host(Widget child, {required bool dark}) {
  final theme = ThemeConfigProvider(api: ApiClient());
  final rtl = AppConfig.lang == 'ar';
  return ThemeConfigScope(
    provider: theme,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme.materialTheme(dark: false),
      darkTheme: theme.materialTheme(dark: true),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      builder: (context, w) => Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: w!),
      home: RepaintBoundary(
        key: _shot,
        child: Builder(builder: (context) => Scaffold(backgroundColor: context.colors.background, body: child)),
      ),
    ),
  );
}

const _price = HomeCardPrice(amount: 450, original: 600, currency: AppCurrency.egp);

Widget _page() => SingleChildScrollView(
  padding: const EdgeInsets.all(16),
  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    const Wrap(spacing: 12, runSpacing: 12, children: [
      CoursePriceSeal(amount: 0, currency: AppCurrency.egp),
      CoursePriceSeal(amount: 450, currency: AppCurrency.egp),
      CoursePriceSeal(amount: 12450, currency: AppCurrency.egp, original: 15000),
      CoursePriceSeal(amount: 450, currency: AppCurrency.egp, original: 600, compact: true),
      CoursePriceSeal(amount: 0, currency: AppCurrency.egp, compact: true),
    ]),
    const SizedBox(height: 24),
    HomeExploreGrid(
      courses: const [
        HomeExploreItem(name: 'الهندسة الفراغية', teacher: 'أ. منى سالم', lessons: 24, price: _price),
        HomeExploreItem(name: 'برمجة بايثون', teacher: 'م. عمر حسن', lessons: 30, price: HomeCardPrice(amount: 0, currency: AppCurrency.egp)),
        HomeExploreItem(name: 'قواعد اللغة', teacher: 'أ. سامي علي', lessons: 12),
      ],
      onOpen: (_) {},
      onAll: () {},
    ),
    const SizedBox(height: 24),
    HomeLevelSubjects(
      levels: const HomeLevels(
        own: HomeLevel(gradeId: 9, stageId: 2, name: 'الصف الثالث الإعدادي', subjects: [
          HomeLevelSubject(id: 11, name: 'الجبر والهندسة', subject: 'الرياضيات', teacher: 'أ. محمد', price: _price),
          HomeLevelSubject(id: 12, name: 'العلوم المتكاملة', subject: 'العلوم', mine: true, progress: 40),
          HomeLevelSubject(id: 13, name: 'النحو', subject: 'اللغة العربية', price: HomeCardPrice(amount: 0, currency: AppCurrency.egp)),
        ]),
        next: HomeLevel(gradeId: 10, stageId: 3, name: 'الصف الأول الثانوي', subjects: [
          HomeLevelSubject(id: 21, name: 'الفيزياء العامة', subject: 'الفيزياء', teacher: 'د. هالة', price: _price),
        ]),
      ),
      onOpen: (_, _) {},
    ),
    const SizedBox(height: 24),
    CourseSpaceHero(
      rounded: false,
      data: CourseSpaceHeroData(
        title: 'أساسيات الذكاء الاصطناعي بلغة بايثون',
        subtitle: 'من الصفر حتى بناء مشاريع حقيقية',
        teacherName: 'د. سارة الحسيني',
        seal: const CoursePriceSeal(amount: 450, currency: AppCurrency.egp, original: 600),
        cta: CourseSpaceCta(primary: CourseSpaceButton(label: 'انضم الآن', onTap: () {})),
      ),
      background: const DecoratedBox(
        decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF1B2A4A), Color(0xFF2E6F95), Color(0xFFE8794A)])),
      ),
    ),
  ]),
);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
  });

  testWidgets('seal', (tester) async {
    final prev = AppConfig.lang;
    debugDisableShadows = false;
    try {
      for (final size in const [Size(390, 2000), Size(1360, 1500)]) {
        for (final lang in const ['ar', 'en']) {
          for (final dark in const [false, true]) {
            if (dark && lang == 'en') continue;
            AppConfig.lang = lang;
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = size;
            await tester.pumpWidget(const SizedBox());
            await tester.pumpWidget(_host(_page(), dark: dark));
            for (var i = 0; i < 10; i++) {
              await tester.pump(const Duration(milliseconds: 100));
            }
            expect(tester.takeException(), isNull);
            await expectLater(
              find.byKey(_shot),
              matchesGoldenFile('goldens/seal_${size.width.toInt()}_${lang}_${dark ? 'dark' : 'light'}.png'),
            );
          }
        }
      }
    } finally {
      AppConfig.lang = prev;
      await tester.pumpWidget(const SizedBox());
      debugDisableShadows = true;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    }
  });
}
