// VISUAL review renders of the teacher's course page against Tea1Course (hero with cover pill and ghost buttons, the
// ten-tab pill row with the red unread badge, the compact Next card, the Overview with the attendance bars) at 390x844
// and 1360x900, ar, light, into test/visual/goldens/t1_course_*.png. Not a CI suite; compared by eye.
//
//   flutter test test/visual/teacher_course_t1_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_page_models.dart';
import 'package:flutter_education_app/features/courses/course_space/course_overview.dart';
import 'package:flutter_education_app/features/courses/course_space/course_space.dart';
import 'package:flutter_education_app/features/courses/course_space/course_teacher_hero.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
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

Widget _host(Widget child) {
  final theme = ThemeConfigProvider(api: ApiClient());
  return ThemeConfigScope(
    provider: theme,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme.materialTheme(dark: false),
      builder: (context, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      home: RepaintBoundary(
        key: _shot,
        child: Builder(builder: (context) => Scaffold(backgroundColor: context.colors.background, body: child)),
      ),
    ),
  );
}

Future<void> _render(WidgetTester tester, String name, Widget Function() build) async {
  AppConfig.lang = 'ar';
  debugDisableShadows = false;
  try {
    for (final size in const [Size(390, 844), Size(1360, 900)]) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_host(build()));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      for (var i = 0; i < 4; i++) {
        var extra = 0.0;
        for (final e in find.byType(Scrollable).evaluate()) {
          final s = (e as StatefulElement).state as ScrollableState;
          if (s.position.axis == Axis.vertical && s.position.hasContentDimensions) {
            extra = math.max(extra, s.position.maxScrollExtent);
          }
        }
        if (extra < 1) break;
        tester.view.physicalSize = Size(size.width, math.min(3000, tester.view.physicalSize.height + extra));
        for (var j = 0; j < 6; j++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }
      expect(tester.takeException(), isNull);
      await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/t1_course_${name}_${size.width.toInt()}_ar.png'));
    }
  } finally {
    await tester.pumpWidget(const SizedBox());
    debugDisableShadows = true;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  }
}

CoursePage _page() => CoursePage.fromJson({
      'counts': {'students': 8, 'sessions_total': 24, 'sessions_done': 18, 'lectures': 16, 'sections': 8, 'minutes': 1200, 'hours': 20.0},
      'next': {'id': 1, 'name': 'المتتابعات الهندسية', 'track': 'lecture', 'scheduled_at': '2026-12-08T05:30:00', 'duration_minutes': 50, 'live_now': false},
      'week': {
        'source': 'course',
        'slots': [
          {'day': 'sunday', 'start': '19:30', 'end': '20:20', 'track': 'lecture', 'group_no': null},
          {'day': 'tuesday', 'start': '19:30', 'end': '20:20', 'track': 'lecture', 'group_no': null},
          {'day': 'thursday', 'start': '16:00', 'end': '16:50', 'track': 'section', 'group_no': 1},
        ],
      },
      'exams': {'total': 1, 'upcoming': [], 'upcoming_count': 0, 'to_grade': 0},
      'rules': {'items': []},
      'sections': {'mode': 'teacher_assigns', 'groups': []},
      'team': {'instructor': {'id': 1, 'name': 'ماجد الشهري'}, 'assistants': []},
      'attendance': {
        'rate': 87,
        'at_risk': 0,
        'recent': [
          for (final (i, r) in [88, 80, 92, 85, 90].indexed) {'at': '2026-11-${10 + i * 3}T16:00:00', 'rate': r},
        ],
      },
    });

Widget _scene({bool wide = false}) {
  return Builder(builder: (context) {
    final c = context.colors;
    final hero = CourseTeacherHeroData(
      title: 'الرياضيات ٣ ثانوي، مجموعة أ',
      subtitle: 'مراجعة شاملة لمنهج الرياضيات للصف الثالث الثانوي مع تدريب مكثف على أسئلة التحصيلي.',
      crumbRoot: 'دوراتي',
      badges: [
        CourseSpaceBadge(label: 'منشورة', color: c.success),
        CourseSpaceBadge(label: 'بث مباشر', color: c.danger),
        CourseSpaceBadge(label: 'خاصة بالكود', icon: Icons.lock_rounded, color: c.primary),
      ],
      teacherName: 'أ. ماجد الشهري',
      teacherLine: 'الصف الثالث الثانوي',
      pills: const [
        CourseTeacherPill(icon: Icons.groups_rounded, value: '8', label: 'طلاب'),
        CourseTeacherPill(icon: Icons.payments_rounded, value: '8200', label: 'ريال أرباح'),
        CourseTeacherPill(icon: Icons.video_camera_front_rounded, value: '24', label: 'حصة'),
        CourseTeacherPill(icon: Icons.schedule_rounded, value: '20', label: 'ساعة'),
        CourseTeacherPill(icon: Icons.sell_rounded, value: '450', label: 'ريال سنويًا'),
        CourseTeacherPill(icon: Icons.star_rounded, value: '4.8', label: '(٧)'),
      ],
      primary: CourseSpaceButton(label: 'حصة جديدة', icon: Icons.add_rounded, onTap: () {}),
      secondary: CourseSpaceButton(label: 'تعديل الدورة', icon: Icons.edit_rounded, onTap: () {}),
      icons: [CourseSpaceTopAction(icon: Icons.ios_share_rounded, tooltip: 'مشاركة', onTap: () {})],
      menu: [CourseSpaceTopAction(icon: Icons.refresh_rounded, tooltip: 'تحديث', onTap: () {})],
      ghosts: [
        CourseSpaceTopAction(icon: Icons.science_rounded, tooltip: 'معمل البيانات', onTap: () {}),
        CourseSpaceTopAction(icon: Icons.description_outlined, tooltip: 'اسأل مستندات الدورة', onTap: () {}),
      ],
      previewLabel: 'العرض الأولي',
      onPreview: () {},
      onBack: () {},
    );
    return T2Scope(
      child: CourseSpace(
        hero: CourseSpaceHeroData(title: hero.title),
        heroOverride: CourseTeacherHero(data: hero),
        pillTabs: true,
        onBack: () {},
        spotlight: [
          CourseNextCard(
            title: 'المتتابعات الهندسية',
            when: 'اليوم',
            at: DateTime.utc(2026, 12, 8, 5, 30),
            minutes: 50,
            caption: 'بث مباشر، ٥٠ دقيقة، ٨ طلاب، ٣ مواد جاهزة',
            hotLabel: 'ابدأ البث',
            hotIcon: Icons.sensors_rounded,
            onHot: () {},
            actionLabel: 'ابدأ الحضور',
            actionIcon: Icons.qr_code_2_rounded,
            onAction: () {},
          ),
        ],
        tabs: [
          CourseSpaceTab(
            id: 'overview',
            label: 'نظرة عامة',
            icon: Icons.home_outlined,
            builder: (_) => CourseOverview(
              page: _page(),
              staff: true,
              now: DateTime.utc(2026, 12, 8, 3),
              sessions: [
                CourseApptRow(id: 1, name: 'المتتابعات الهندسية', at: DateTime.utc(2026, 12, 8, 5, 30), minutes: 50),
                CourseApptRow(id: 2, name: 'حل تمارين المتتابعات', track: 'section', groupNo: 1, at: DateTime.utc(2026, 12, 10, 14), minutes: 50),
              ],
            ),
          ),
          CourseSpaceTab(id: 'sessions', label: 'الحصص', icon: Icons.videocam_outlined, builder: (_) => const SizedBox()),
          CourseSpaceTab(id: 'announcements', label: 'الإعلانات', icon: Icons.campaign_outlined, count: 2, alert: true, builder: (_) => const SizedBox()),
          CourseSpaceTab(id: 'class', label: 'الحضور', icon: Icons.how_to_reg_rounded, builder: (_) => const SizedBox()),
          CourseSpaceTab(id: 'rules', label: 'القواعد والسكاشن', icon: Icons.gavel_rounded, builder: (_) => const SizedBox()),
          CourseSpaceTab(id: 'students', label: 'الطلاب', icon: Icons.groups_rounded, builder: (_) => const SizedBox()),
          CourseSpaceTab(id: 'team', label: 'الفريق', icon: Icons.school_outlined, builder: (_) => const SizedBox()),
          CourseSpaceTab(id: 'archive', label: 'الأرشيف', icon: Icons.archive_outlined, builder: (_) => const SizedBox()),
          CourseSpaceTab(id: 'path', label: 'المسار', icon: Icons.route_outlined, builder: (_) => const SizedBox()),
        ],
        activeTab: 'overview',
        onTab: (_) {},
      ),
    );
  });
}

void main() {
  setUpAll(() async {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    await _loadFonts();
  });
  setUp(() => AppConfig.disableList = []);

  testWidgets('teacher course overview', (t) => _render(t, 'overview', _scene));
}
