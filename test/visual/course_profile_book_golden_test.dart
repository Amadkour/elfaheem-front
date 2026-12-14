// VISUAL review renders of the staff's course book (CP1): the teacher's header with the student's book, closed and
// open (the phone opens it in a sheet, the desktop in place over the text), at 390x844 and 1360x900, ar, light, into
// test/visual/goldens/course_profile_book_*.png; C2 adds the phone's book box opening in place (320 and 390 wide,
// a draft). Not a CI suite; compared by eye.
//
//   flutter test test/visual/course_profile_book_golden_test.dart --update-goldens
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

Widget _scene() => Builder(builder: (context) {
      final c = context.colors;
      return CourseTeacherHero(
        data: CourseTeacherHeroData(
          title: 'الرياضيات ٣ ثانوي، مجموعة أ',
          subtitle: 'مراجعة شاملة لمنهج الرياضيات للصف الثالث الثانوي مع تدريب مكثف على أسئلة التحصيلي.',
          crumbRoot: 'دوراتي',
          badges: [
            CourseSpaceBadge(label: 'منشورة', color: c.success),
            CourseSpaceBadge(label: 'بث مباشر', color: c.danger),
          ],
          teacherName: 'أ. ماجد الشهري',
          teacherLine: 'الرياضيات',
          pills: const [
            CourseTeacherPill(icon: Icons.groups_outlined, value: '٨', label: 'طلاب'),
            CourseTeacherPill(icon: Icons.videocam_outlined, value: '١٨/٢٤', label: 'حصة'),
            CourseTeacherPill(icon: Icons.schedule_rounded, value: '٢٠', label: 'ساعة'),
            CourseTeacherPill(icon: Icons.sell_outlined, value: '٤٥٠ ج.م', label: 'السعر'),
            CourseTeacherPill(icon: Icons.star_outline_rounded, value: '٤٫٨', label: '١٢ تقييمًا'),
          ],
          primary: CourseSpaceButton(label: 'حصة جديدة', icon: Icons.add_rounded, onTap: () {}),
          secondary: CourseSpaceButton(label: 'تعديل الدورة', icon: Icons.edit_rounded, onTap: () {}),
          icons: [CourseSpaceTopAction(icon: Icons.ios_share_rounded, tooltip: 'مشاركة', onTap: () {})],
          menu: [CourseSpaceTopAction(icon: Icons.refresh_rounded, tooltip: 'تحديث', onTap: () {})],
          onBack: () {},
          book: const CourseStaffBookData(
            title: 'الرياضيات ٣ ثانوي، مجموعة أ',
            subject: 'math',
            grade: 'الرياضيات',
            teacher: 'أ. ماجد الشهري',
            stats: [
              CourseBookStat(icon: Icons.groups_outlined, value: '8', label: 'طلاب', accent: AppAccent.mint),
              CourseBookStat(icon: Icons.account_balance_wallet_outlined, value: '3,600 ج.م', label: 'الأرباح'),
              CourseBookStat(icon: Icons.videocam_outlined, value: '18/24', label: 'حصة', accent: AppAccent.pink),
              CourseBookStat(icon: Icons.schedule_rounded, value: '20', label: 'ساعة', accent: AppAccent.sky),
              CourseBookStat(icon: Icons.sell_outlined, value: '450 ج.م', label: 'السعر', accent: AppAccent.lime),
              CourseBookStat(icon: Icons.star_outline_rounded, value: '4.8', label: '12 تقييمًا'),
            ],
            progress: .75,
            progressLabel: 'الحصص المنجزة: ١٨ من ٢٤',
          ),
        ),
      );
    });

Future<void> _render(WidgetTester tester, {required bool open}) async {
  AppConfig.lang = 'ar';
  AppConfig.disableList = [];
  debugDisableShadows = false;
  try {
    for (final size in [const Size(390, 844), if (open) ...const [Size(900, 900), Size(1100, 900)], const Size(1360, 900)]) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_host(_scene()));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      if (open) {
        await tester.tap(find.descendant(of: find.byType(SubjectBookStage).first, matching: find.byType(GestureDetector)).first);
        for (var i = 0; i < 14; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byKey(_shot),
        matchesGoldenFile('goldens/course_profile_book_${open ? 'open' : 'closed'}_${size.width.toInt()}_ar.png'),
      );
    }
  } finally {
    await tester.pumpWidget(const SizedBox());
    debugDisableShadows = true;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  }
}

/// C2: the phone's book box, the book opening in place (a draft, so the cover wears its ribbon).
Widget _phoneScene() => Padding(
      padding: const EdgeInsets.all(16),
      child: CourseStaffBook(
        width: 200,
        inPlace: true,
        data: CourseStaffBookData(
          title: 'الرياضيات ٣ ثانوي، مجموعة أ',
          subject: 'math',
          grade: 'الرياضيات',
          teacher: 'أ. ماجد الشهري',
          draft: true,
          stats: [
            CourseBookStat(icon: Icons.groups_outlined, value: '120', label: 'طلاب', accent: AppAccent.mint, onTap: () {}),
            const CourseBookStat(
              icon: Icons.account_balance_wallet_outlined,
              value: '1,234,567 ج.م',
              label: 'الأرباح',
              bars: [2, 5, 3, 8, 6, 9, 7, 12],
              barsCaption: 'آخر 8 أسابيع',
            ),
            const CourseBookStat(
              icon: Icons.videocam_outlined,
              value: '12/24',
              label: 'حصة',
              accent: AppAccent.pink,
              footer: '8 محاضرة · 4 سكشن',
            ),
            const CourseBookStat(icon: Icons.schedule_rounded, value: '36', label: 'ساعة', accent: AppAccent.sky),
            const CourseBookStat(icon: Icons.sell_outlined, value: '450 ج.م', label: 'السعر', accent: AppAccent.lime),
            const CourseBookStat(icon: Icons.star_outline_rounded, value: '4.8', label: '12 تقييمًا'),
          ],
          progress: .5,
          progressLabel: 'الحصص المنجزة: ١٢ من ٢٤',
        ),
      ),
    );

Future<void> _renderPhone(WidgetTester tester, {required bool open}) async {
  AppConfig.lang = 'ar';
  AppConfig.disableList = [];
  debugDisableShadows = false;
  try {
    for (final size in const [Size(320, 640), Size(390, 844)]) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_host(_phoneScene()));
      await tester.pump(const Duration(milliseconds: 400));
      if (open) {
        await tester.tap(find.byKey(const ValueKey('course_book.closed')).first, warnIfMissed: false);
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byKey(_shot),
        matchesGoldenFile('goldens/course_profile_book_phone_${open ? 'open' : 'closed'}_${size.width.toInt()}_ar.png'),
      );
    }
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
    // the course desk's strings before the lead folds them in (absent elsewhere: the keys stand in)
    final c2 = File('D:/platform/_cd_strings/C2.json');
    if (c2.existsSync()) all.addAll(jsonDecode(c2.readAsStringSync()) as Map<String, dynamic>);
    translation = all;
  });

  testWidgets('closed', (t) => _render(t, open: false));
  testWidgets('open', (t) => _render(t, open: true));
  testWidgets('phone, closed', (t) => _renderPhone(t, open: false));
  testWidgets('phone, open in place', (t) => _renderPhone(t, open: true));
}
