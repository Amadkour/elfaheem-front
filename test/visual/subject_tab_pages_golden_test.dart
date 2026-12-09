// VISUAL review of the student course pages the sweep (st2) restyled: the other tabs of a course as pages with a hero
// (progress + attendance log, announcements), the not-bought page without the empty price card, and the store's
// section picker. Realistic data, the app's real fonts, 390x844 and 1360x900, Arabic. Pictures go to
// D:/platform/design-match/sweep/st2/g_*.png (not tracked). Not a CI suite.
//
//   flutter test test/visual/subject_tab_pages_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/courses/course_filters.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_profile_hub.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_profile_parts.dart' show CpAttendanceTab;
import 'package:flutter_education_app/features/courses/course_space/course_space.dart' show CourseSpaceTab;
import 'package:flutter_education_app/features/courses/student/details/subject_guest_space.dart';
import 'package:flutter_education_app/features/courses/student/details/subject_page_glue.dart';
import 'package:flutter_education_app/features/store/store_tab.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/course_profile_test.dart' as cpt show payload;
import 'home_screens_golden_test.dart' show pubspecFonts;

const _out = '../../../../../../design-match/sweep/st2';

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

final _key = GlobalKey();

Widget _host(Widget child) {
  final theme = ThemeConfigProvider(api: ApiClient());
  return RepaintBoundary(
    key: _key,
    child: ThemeConfigScope(
      provider: theme,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme.materialTheme(dark: false),
        builder: (context, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        home: child,
      ),
    ),
  );
}

Future<void> _frames(WidgetTester tester, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _shot(WidgetTester tester, String name, Widget Function() build, {Future<void> Function()? act}) async {
  debugDisableShadows = false;
  AppConfig.lang = 'ar';
  try {
    for (final size in const [Size(390, 844), Size(1360, 900)]) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_host(build()));
      await _frames(tester);
      if (act != null) {
        await act();
        await _frames(tester);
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
        tester.view.physicalSize = Size(size.width, math.min(4000, tester.view.physicalSize.height + extra));
        await _frames(tester, 6);
      }
      expect(tester.takeException(), isNull);
      await expectLater(find.byKey(_key), matchesGoldenFile('$_out/g_${name}_${size.width.toInt()}.png'));
    }
  } finally {
    await tester.pumpWidget(const SizedBox());
    // let any timer the page started run out, so the test ends with none pending
    await tester.pump(const Duration(seconds: 30));
    debugDisableShadows = true;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  }
}

void main() {
  setUpAll(_loadFonts);

  for (final tab in [kCpTabProgress, kCpTabAnnouncements]) {
    testWidgets('tab page $tab', (tester) async {
      await _shot(tester, 'tab_$tab', () {
        final hub = CourseProfileHub(7, initial: cpt.payload('student'));
        final tabs = courseProfileTabs(hub: hub, staff: false, org: true, enrolled: true, forced: tab, onOpenTab: (_) {});
        return SubjectTabPage(tab: tabs.firstWhere((t) => t.id == tab), course: 'هندسة البرمجيات');
      });
    });
  }

  testWidgets('not-bought page: no empty price card', (tester) async {
    await _shot(
      tester,
      'guest_nocard',
      () => Scaffold(
        body: SubjectGuestSpace(
          title: 'التفاضل والتكامل ١',
          teacher: 'Dr. Laila Nabil',
          subject: 'الرياضيات',
          kindLabel: 'حصص مباشرة ودروس مسجّلة',
          lessonsCount: 16,
          // the transfer-status banner draws nothing most of the time
          notes: const [SizedBox.shrink()],
        ),
      ),
    );
  });

  testWidgets('store section picker', (tester) async {
    await _shot(
      tester,
      'store_picker',
      () => Scaffold(
        body: StoreBrowseView(
          filters: CourseFilters.empty,
          onFilters: (_) {},
          categories: const [(id: 1, name: 'الرياضيات'), (id: 2, name: 'العلوم'), (id: 3, name: 'اللغة العربية')],
          items: const [],
          total: 0,
        ),
      ),
      act: () async {
        await tester.tap(find.byKey(const ValueKey('store.categories')));
      },
    );
  });

  testWidgets('attendance log of a student', (tester) async {
    await _shot(tester, 'attendance_log', () {
      final hub = CourseProfileHub(7, initial: cpt.payload('student'));
      final tab = CourseSpaceTab(
        id: 'att',
        label: 'حضوري',
        icon: Icons.how_to_reg_rounded,
        builder: (_) => CourseProfileTabBody(
          hub: hub,
          builder: (p) => CpAttendanceTab(profile: p, initial: {
            'held': 4,
            'missed_by_staff': 1,
            'sessions': [
              for (final (i, me) in ['present', 'present', 'absent', 'present', 'not_held'].indexed)
                {
                  'id': i + 1,
                  'name': ['مراجعة الوحدة الأولى', 'الدوال العكسية', 'تحويلات الدوال', 'المجال والمدى', 'مدخل إلى الدوال'][i],
                  'track': 'lecture',
                  'scheduled_at': '2026-11-${20 - i * 3}T09:30:00Z',
                  'held': me != 'not_held',
                  'missed_by_staff': me == 'not_held',
                  'me': me,
                  'expected': 30,
                  'present': 27,
                },
            ],
            'students': [
              {'absence_pct': 20},
            ],
          }),
        ),
      );
      return SubjectTabPage(tab: tab, course: 'هندسة البرمجيات');
    });
  });
}
