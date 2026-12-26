// VISUAL review of the student's course cards for a course sold by package (fx1228 s-home): list tiles and rows, the
// guest home rows, the home tickets with the «من» seal, at 390 and 1360, ar, light / dark, into
// test/visual/goldens/shome_*.png. Not a CI suite.
//
//   flutter test test/visual/s_home_cards_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/courses/course_price_seal.dart';
import 'package:flutter_education_app/features/courses/course_list_card.dart' show CourseCardShape;
import 'package:flutter_education_app/features/courses/course_row.dart';
import 'package:flutter_education_app/features/guest/guest_home_parts.dart';
import 'package:flutter_education_app/features/home/student/home_market.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrency, CourseModel;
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

CourseModel _c(int id, String title, double fees, {bool pkg = true, String state = 'open', bool closed = false, String delivery = 'in_person', String type = 'recorded'}) =>
    CourseModel.fromJson({
      'id': id, 'name_ar': title, 'name_en': title, 'fees': fees, 'final_price': fees, 'currency': 'SAR', 'type': type,
      'delivery_mode': delivery, 'sells_by_package': pkg, 'booking_state': state, 'booking_closed': closed,
      'show_price_home': true, 'is_enrolled': false, 'is_published': true, 'sessions_count': pkg ? 0 : 12,
      'teacher': {'id': 3, 'name': 'فهد بن عبدالله القحطاني', 'role': 'teacher', 'gmail': '', 'created_at': '2026-11-28T04:10:49'},
    });

final _list = [
  _c(1, 'تأسيس الرياضيات للصف الثالث المتوسط', 300),
  _c(2, 'الفيزياء للصف الأول الثانوي', 450, delivery: 'online'),
  _c(3, 'اللغة الإنجليزية: محادثة', 0, delivery: 'both'),
  _c(4, 'الكيمياء للصف الثاني الثانوي', 300, state: 'unavailable'),
  _c(5, 'القدرات: الكمي واللفظي', 300, closed: true, delivery: 'online'),
  _c(6, 'أساسيات الخط العربي', 0, pkg: false),
  _c(7, 'التحصيلي: أحياء', 199, pkg: false, type: 'live'),
];

Widget _page() => SingleChildScrollView(
  padding: const EdgeInsets.all(16),
  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Wrap(spacing: 12, runSpacing: 12, children: [
      for (final c in _list) CourseCard(course: c, isTeacher: false, onTap: (_) {}, pageName: 'g', fixedWidth: 172),
    ]),
    const SizedBox(height: 16),
    for (final c in _list.take(3)) Padding(padding: const EdgeInsets.only(bottom: 8), child: CourseCard(course: c, isTeacher: false, onTap: (_) {}, pageName: 'r', shape: CourseCardShape.row)),
    const SizedBox(height: 16),
    GuestCoursesCard(courses: _list, onOpen: (_) {}, max: 6),
    const SizedBox(height: 16),
    const Wrap(spacing: 12, children: [
      CoursePriceSeal(amount: 300, currency: AppCurrency.sar, from: true),
      CoursePriceSeal(amount: 300, currency: AppCurrency.sar, from: true, compact: true),
      CoursePriceSeal(amount: 1250, currency: AppCurrency.sar, from: true, compact: true),
      CoursePriceSeal(amount: 199, currency: AppCurrency.sar, original: 250, compact: true),
    ]),
    const SizedBox(height: 24),
    HomeExploreGrid(
      courses: [for (final c in _list) HomeExploreItem(name: c.titleAr ?? '', teacher: c.teacher?.name ?? '', lessons: c.sessionsCount, price: HomeCardPrice.ofCourse(c))],
      onOpen: (_) {},
      onAll: () {},
    ),
  ]),
);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    await _loadFonts();
  });

  testWidgets('s-home cards', (tester) async {
    final prev = AppConfig.lang;
    debugDisableShadows = false;
    try {
      for (final size in const [Size(390, 2300), Size(1360, 1500)]) {
        for (final dark in const [false, true]) {
          AppConfig.lang = 'ar';
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = size;
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(_host(_page(), dark: dark));
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(tester.takeException(), isNull);
          await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/shome_${size.width.toInt()}_${dark ? 'dark' : 'light'}.png'));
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
