// VISUAL review renders of the teacher's course header (the course desk C5): the slim masthead and the book box,
// published and draft, closed and open, at 390x844 and 1360x900, ar, light, into
// test/visual/goldens/course_teacher_hero_*.png. Not a CI suite; compared by eye.
//
//   flutter test test/visual/course_teacher_hero_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppAccent;
import 'package:flutter_education_app/features/courses/course_space/course_space.dart';
import 'package:flutter_education_app/features/courses/course_space/course_staff_book.dart';
import 'package:flutter_education_app/features/courses/course_space/course_teacher_hero.dart';
import 'package:flutter_education_app/features/courses/course_space/subject_space_parts.dart' show SubjectBookStage;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_test/flutter_test.dart';

/// The pubspec's font families and their files (as home_screens_golden_test.dart reads them; not imported, so this
/// render does not compile every home).
List<(String, List<String>)> _pubspecFonts(String yaml) {
  final out = <(String, List<String>)>[];
  final family = RegExp(r'^\s*- family:\s*(\S+)\s*$');
  final asset = RegExp(r'^\s*- asset:\s*(\S+)\s*$');
  for (final line in const LineSplitter().convert(yaml)) {
    final f = family.firstMatch(line);
    if (f != null) {
      out.add((f.group(1)!, <String>[]));
      continue;
    }
    final a = asset.firstMatch(line);
    if (a != null && out.isNotEmpty) out.last.$2.add(a.group(1)!);
  }
  return out;
}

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

  for (final (family, assets) in _pubspecFonts(File('pubspec.yaml').readAsStringSync())) {
    await load(family, assets);
  }
  final sdk = _sdkFonts();
  await load('Roboto', [for (final w in ['regular', 'medium', 'bold']) '$sdk/roboto-$w.ttf']);
  await load('MaterialIcons', ['$sdk/materialicons-regular.otf']);
}

final _shot = GlobalKey();

Widget _host(Widget child) {
  final theme = ThemeConfigProvider(api: ApiClient());
  return ThemeConfigScope(
    provider: theme,
    // the sheet the phone's book opens in is part of the picture
    child: RepaintBoundary(
      key: _shot,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme.materialTheme(dark: false),
        builder: (context, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        home: Builder(
          builder: (context) => Scaffold(
            backgroundColor: context.colors.background,
            body: SingleChildScrollView(child: T2Scope(child: child)),
          ),
        ),
      ),
    ),
  );
}


CourseStaffBookData _book({required bool draft}) => CourseStaffBookData(
      title: 'الرياضيات ٣ ثانوي، مجموعة أ',
      subject: 'math',
      grade: 'الرياضيات',
      teacher: 'أ. ماجد الشهري',
      draft: draft,
      stats: [
        CourseBookStat(icon: Icons.groups_outlined, value: '120', label: 'طلاب', accent: AppAccent.mint, onTap: () {}),
        const CourseBookStat(
            icon: Icons.account_balance_wallet_outlined, value: '4,500 ج.م', label: 'الأرباح', bars: [2, 5, 3, 8, 6, 9, 7, 12], barsCaption: 'آخر 8 أسابيع'),
        const CourseBookStat(icon: Icons.videocam_outlined, value: '12/24', label: 'حصة', accent: AppAccent.pink, footer: '8 محاضرة · 4 سكشن'),
        const CourseBookStat(icon: Icons.schedule_rounded, value: '36', label: 'ساعة', accent: AppAccent.sky),
        const CourseBookStat(icon: Icons.sell_outlined, value: '450 ج.م', label: 'السعر', accent: AppAccent.lime),
        const CourseBookStat(icon: Icons.star_outline_rounded, value: '4.8', label: '12 تقييمًا'),
      ],
      progress: .5,
      progressLabel: 'الحصص المنجزة: ١٢ من ٢٤',
    );

Widget _scene({required bool draft}) => Builder(builder: (context) {
      final c = context.colors;
      return CourseTeacherHero(
        data: CourseTeacherHeroData(
          title: 'الرياضيات ٣ ثانوي، مجموعة أ',
          crumbRoot: 'دوراتي',
          badges: [
            draft ? CourseSpaceBadge(label: 'مسودة', color: c.warning) : CourseSpaceBadge(label: 'منشورة', color: c.success),
            CourseSpaceBadge(label: 'بث مباشر', color: c.danger),
          ],
          teacherName: 'أ. ماجد الشهري',
          teacherLine: 'الرياضيات',
          primary: CourseSpaceButton(label: 'حصة جديدة', icon: Icons.add_rounded, onTap: () {}),
          secondary: CourseSpaceButton(label: 'تعديل الدورة', icon: Icons.edit_rounded, onTap: () {}),
          icons: [CourseSpaceTopAction(icon: Icons.ios_share_rounded, tooltip: 'مشاركة', onTap: () {})],
          menu: [CourseSpaceTopAction(icon: Icons.refresh_rounded, tooltip: 'تحديث', onTap: () {})],
          previewLabel: 'العرض الأولي',
          onPreview: () {},
          notice: draft ? 'الطلاب لا يرون الدورة حتى تنشرها' : null,
          onBack: () {},
          book: _book(draft: draft),
        ),
      );
    });

Future<void> _render(WidgetTester tester, Size size, {required bool open, required bool draft}) async {
  AppConfig.lang = 'ar';
  AppConfig.disableList = [];
  debugDisableShadows = false;
  try {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_host(_scene(draft: draft)));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (open) {
      final phone = find.byKey(const ValueKey('course_book.closed'));
      if (phone.evaluate().isNotEmpty) {
        await tester.tap(phone.first, warnIfMissed: false);
      } else {
        await tester.tap(find.descendant(of: find.byType(SubjectBookStage).first, matching: find.byType(GestureDetector)).first);
      }
      for (var i = 0; i < 14; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byKey(_shot),
      matchesGoldenFile('goldens/course_teacher_hero_${draft ? 'draft' : 'published'}_${open ? 'open' : 'closed'}_${size.width.toInt()}_ar.png'),
    );
  } finally {
    await tester.pumpWidget(const SizedBox());
    debugDisableShadows = true;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  }
}

void main() {
  setUpAll(() async {
    await _loadFonts();
    final all = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    all.addAll(jsonDecode(File('docs/teacher-home/strings/CP1.json').readAsStringSync()) as Map<String, dynamic>);
    for (final f in ['C2', 'C5']) {
      final file = File('D:/platform/_cd_strings/$f.json');
      if (file.existsSync()) all.addAll(jsonDecode(file.readAsStringSync()) as Map<String, dynamic>);
    }
    translation = all;
  });

  for (final size in const [Size(390, 844), Size(1360, 900)]) {
    for (final draft in const [false, true]) {
      testWidgets('${size.width.toInt()} ${draft ? 'draft' : 'published'} closed', (t) => _render(t, size, open: false, draft: draft));
    }
    testWidgets('${size.width.toInt()} open', (t) => _render(t, size, open: true, draft: false));
  }
}
