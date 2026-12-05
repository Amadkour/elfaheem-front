// Review renders of the REAL student dashboard (shell + home) over FakeApi with the CAST demo data (Faisal, maths
// live with أ. ماجد الشهري, the functions quiz closing at 9 pm), 390x844 and 1360x900, next to
// D:/platform/redesign-ref/ref/student/001_StuHome_screen-home.{phone,web}.png. Not a CI suite.
//
//   flutter test test/visual/redesign/sa/stu_home_full_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/providers.dart';
import 'package:flutter_education_app/features/home/student/dashboard/dashboard_screen.dart';
import 'package:flutter_education_app/main.dart' show navigatorKey;
import 'package:flutter_education_app/utils/widget/app_navigator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../perf/home_requests_harness.dart' show homeRoutes;
import '../../../ui/games_home_v4_test.dart' show homeOf, level;
import '../../../support/fake_api.dart';
import '../kit_golden_harness.dart';

String _iso(DateTime d) => d.toUtc().toIso8601String().replaceFirst(RegExp(r'\.\d+Z$'), 'Z');

bool get _ar => AppConfig.lang == 'ar';
String _t(String ar, String en) => _ar ? ar : en;

/// The CAST student home, relative to [now] (the widgets read the real clock).
/// The design's nine books: the percent each shelf spine shows.
const _libraryPercents = [38, 64, 81, 65, 20, 100, 12, 47, 0];

Map<String, dynamic> stuHomePayload(DateTime now) {
  Map<String, dynamic> ev(String id, Duration from, int minutes, String title, String sub,
          {String source = 'session', int course = 1, String? mode = 'online'}) =>
      {
        'id': id,
        'source': source,
        'title': title,
        'subtitle': sub,
        'starts_at': _iso(now.add(from)),
        'ends_at': _iso(now.add(from + Duration(minutes: minutes))),
        'course_id': course,
        'mode': mode,
      };
  return {
    'now': _iso(now),
    'today_date': '2026-11-25',
    'timezone': 'Asia/Riyadh',
    'role': 'student',
    'orgs_enabled': true,
    'today': [
      ev('p', const Duration(hours: -3, minutes: -42), 50, _t('الفيزياء', 'Physics'), _t('أ. فهد المطيري', 'Mr. Fahad Al-Mutairi'),
          course: 2, source: 'timetable'),
      ev('m', const Duration(minutes: -12), 50, _t('الرياضيات', 'Mathematics'), _t('أ. ماجد الشهري', 'Mr. Majed Al-Shehri'),
          source: 'timetable'),
      ev('q', const Duration(hours: 1, minutes: 17, seconds: 40), 60, _t('اختبار الدوال', 'Functions quiz'),
          _t('الرياضيات، ٢٠ سؤال', 'Maths, 20 questions'), source: 'exam', mode: null),
    ],
    'upcoming': const [],
    'attention': {
      'counts': {'home': 3},
      'total': 3,
      'items': [
        {'key': 'inbox:exam:5', 'kind': 'exam', 'tab': 'home', 'count': 1, 'title': 'اختبار الدوال', 'title_en': 'Functions quiz',
          'subtitle': _t('يقفل الليلة ٩ المساء', 'Closes tonight at 9 pm'), 'action': {'type': 'exam'}},
        {'key': 'inbox:form:8', 'kind': 'form', 'tab': 'home', 'count': 1, 'title': 'واجب الفيزياء', 'title_en': 'Physics homework',
          'subtitle': _t('سلّمه قبل الخميس', 'Hand it in before Thursday'), 'action': {'type': 'form', 'id': 8}},
        {'key': 'chat:unread', 'kind': 'chat', 'tab': 'home', 'count': 1, 'title': 'رسالة من أ. ماجد', 'title_en': 'A message from Mr. Majed',
          'subtitle': _t('قبل ساعتين', '2 hours ago'), 'action': {'type': 'chat'}},
      ],
    },
    'inbox_preview': [
      {
        'key': 'exam:5',
        'kind': 'exam',
        'segment': 'todo',
        'title': _t('اختبار الدوال', 'Functions quiz'),
        'subtitle': _t('الرياضيات', 'Maths'),
        'due_at': _iso(now.add(const Duration(hours: 1, minutes: 17, seconds: 40))),
        'created_at': _iso(now.subtract(const Duration(days: 1))),
        'action': {'type': 'exam'},
      },
      {
        'key': 'form:8',
        'kind': 'form',
        'segment': 'todo',
        'title': _t('واجب الفيزياء', 'Physics homework'),
        'subtitle': _t('أ. فهد المطيري', 'Mr. Fahad Al-Mutairi'),
        'due_at': _iso(now.add(const Duration(days: 1, hours: 4))),
        'created_at': _iso(now.subtract(const Duration(days: 2))),
        'action': {'type': 'form', 'id': 8},
      },
      {
        'key': 'ann:3',
        'kind': 'announcement',
        'segment': 'news',
        'title': _t('رسالة من أ. ماجد', 'A message from Mr. Majed'),
        'subtitle': '',
        'created_at': _iso(now.subtract(const Duration(hours: 2))),
        'action': {'type': 'announcement'},
      },
    ],
    'inbox_counts': {'todo': 2, 'news': 1, 'offers': 0, 'done': 0, 'overdue': 0, 'due_soon': 1, 'mandatory': 0},
    'notifications_unread': 5,
    'org_overview': {'items': [], 'pending_total': 0},
    'live_now': [
      {
        'id': 7,
        'kind': 'session',
        'title': _t('الرياضيات: الدوال الأسية', 'Maths: exponential functions'),
        'course_id': 1,
        'host': {'id': 9, 'name': _t('أ. ماجد الشهري', 'Mr. Majed Al-Shehri')},
        'live_started_at': _iso(now.subtract(const Duration(minutes: 12))),
      },
    ],
    'courses_progress': [
      {
        'course_id': 1,
        'name_ar': 'الرياضيات',
        'name_en': 'Mathematics',
        'progress': 38,
        'next_lecture': {'id': 11, 'name': _t('الدوال الأسية', 'Exponential functions')},
      },
      {
        'course_id': 2,
        'name_ar': 'الفيزياء',
        'name_en': 'Physics',
        'progress': 64,
        'next_lecture': {'id': 21, 'name': _t('قوانين نيوتن', "Newton's laws")},
      },
      {
        'course_id': 3,
        'name_ar': 'الإنجليزي من الصفر',
        'name_en': 'English from zero',
        'progress': 81,
        'next_lecture': {'id': 31, 'name': 'Unit 4: Daily routines'},
      },
      {'course_id': 4, 'name_ar': 'القدرات: القسم الكمي', 'name_en': 'Qudurat: quantitative', 'progress': 65},
    ],
    'streak_days': 5,
    'library': [
      for (final (i, ar, en) in [
        (1, 'الرياضيات', 'Maths'),
        (2, 'الفيزياء', 'Physics'),
        (3, 'الإنجليزي', 'English'),
        (4, 'القدرات', 'Qudurat'),
        (5, 'البرمجة', 'Coding'),
        (6, 'الكيمياء', 'Chemistry'),
        (7, 'التحصيلي', 'Tahsili'),
        (8, 'لغتي', 'Arabic'),
        (9, 'الأحياء', 'Biology'),
      ])
        {'id': i, 'kind': 'book', 'title_ar': ar, 'title_en': en, 'cover_url': '', 'pages': 120, 'progress': _libraryPercents[i - 1]},
    ],
  };
}

/// The CAST student's enrolments (Stu1Discover?screen=mycourses).
Map<String, dynamic> stuMyCourses() {
  Map<String, dynamic> c(int id, String ar, String en, String teacher, int lessons, int progress) => {
        'id': id,
        'name_ar': ar,
        'name_en': en,
        'image_url': '',
        'is_enrolled': true,
        'is_subscribed': true,
        'is_published': true,
        'is_private': false,
        'progress': progress,
        'sessions_count': lessons,
        'materials_total': lessons,
        'materials_completed': (lessons * progress / 100).round(),
        'teacher': {'id': id + 100, 'name': teacher, 'created_at': '2026-01-01T00:00:00'},
        'category': {'id': id, 'name_ar': ar, 'name_en': en},
        'type': 'online',
        'fees': 0,
      };
  final items = [
    c(1, 'الرياضيات ٢ ثانوي، الفصل الأول', 'Maths 2, term 1', _t('أ. ماجد الشهري', 'Mr. Majed'), 24, 38),
    c(2, 'الفيزياء: الحركة والقوى', 'Physics: motion and forces', _t('أ. فهد المطيري', 'Mr. Fahad'), 18, 64),
    c(3, 'الإنجليزي من الصفر', 'English from zero', _t('أ. خالد العتيبي', 'Mr. Khalid'), 30, 81),
    c(4, 'القدرات: القسم الكمي', 'Qudurat: quantitative', _t('أ. خالد المطيري', 'Mr. Khalid Al-Mutairi'), 20, 20),
    c(5, 'الكيمياء: أساسيات المادة', 'Chemistry: matter basics', _t('أ. ماهر السبيعي', 'Mr. Maher'), 16, 100),
  ];
  return {'items': items, 'total': items.length};
}

/// The student's schedule (StuSchedule's list): a class that ended, the live maths class, tonight's exam, an
/// empty tomorrow, Thursday's English class and a meeting invitation; a few other days for the strip's dots.
Map<String, dynamic> stuCalendar(DateTime nowUtc) {
  final now = nowUtc.toLocal();
  final day = DateTime(now.year, now.month, now.day);
  DateTime at(int d, int h, [int m = 0]) => day.add(Duration(days: d, hours: h, minutes: m));
  Map<String, dynamic> ev(String id, String source, String title, DateTime s, int minutes,
          {String? subtitle, int? courseId, int? meetingId, String? mode, String? myStatus, String? kind}) =>
      {
        'id': id,
        'source': source,
        'title': title,
        'starts_at': _iso(s),
        'ends_at': _iso(s.add(Duration(minutes: minutes))),
        'subtitle': ?subtitle,
        'course_id': ?courseId,
        'meeting_id': ?meetingId,
        'mode': ?mode,
        'my_status': ?myStatus,
        'kind': ?kind,
      };
  final live = nowUtc.subtract(const Duration(minutes: 12)).toLocal();
  return {
    'items': [
      ev('session:5', 'course_session', _t('الفيزياء: مراجعة الفصل', 'Physics: chapter review'), at(0, 16).isBefore(live) ? at(0, 16) : live.subtract(const Duration(hours: 2)), 50,
          subtitle: _t('أ. فهد المطيري', 'Mr. Fahad Al-Mutairi'), courseId: 2),
      ev('session:7', 'course_session', _t('الرياضيات: الدوال الأسية', 'Maths: exponential functions'), live, 50,
          subtitle: _t('أ. ماجد الشهري', 'Mr. Majed Al-Shehri'), courseId: 1, mode: 'online'),
      ev('exam:3', 'exam', _t('اختبار الدوال', 'Functions quiz'), live.add(const Duration(hours: 2)), 30,
          subtitle: _t('الرياضيات ٢ ث، ٢٠ سؤال', 'Maths 2, 20 questions'), courseId: 1),
      ev('session:9', 'course_session', _t('الإنجليزي: Unit 5', 'English: Unit 5'), at(2, 16), 50,
          subtitle: _t('أ. خالد العتيبي', 'Mr. Khalid Al-Otaibi'), courseId: 3, mode: 'online'),
      ev('m:11', 'meeting', _t('مذاكرة الفيزياء', 'Physics study group'), at(2, 21), 40,
          meetingId: 11, mode: 'online', myStatus: 'pending', subtitle: _t('من عبدالعزيز القحطاني', 'From Abdulaziz')),
      ev('session:4', 'course_session', _t('الكيمياء: المادة', 'Chemistry: matter'), at(-2, 17), 50, courseId: 5),
      ev('session:3', 'course_session', _t('القدرات: النسبة', 'Qudurat: ratio'), at(-1, 18), 50, courseId: 4),
    ],
  };
}

late StorageService _storage;

String _pubCache() =>
    Platform.environment['PUB_CACHE'] ?? '${Platform.environment['LOCALAPPDATA'] ?? ''}/Pub/Cache'.replaceAll(r'\\', '/');

Future<void> _shoot(WidgetTester tester, String name, Size size, String lang, {String? tab, bool tall = false}) async {
  AppConfig.orgsEnabled = false; // the design's student has no organization: the bar keeps chat and the bell only
  AppConfig.lang = lang;
  AppDigits.mode = 'arabic_indic';
  _pinClock();
  await _storage.saveUser({'id': 7, 'name': _t('فيصل العنزي', 'Faisal Al-Anazi'), 'gmail': 'faisal@example.com', 'role': 'student', 'study_grade': {'name_ar': 'الصف الثاني الثانوي', 'name_en': '2nd secondary'}});
  final now = DateTime.now().toUtc();
  final api = FakeApi({
    ...homeRoutes(),
    'GET /api/v1/me/home': (_) => stuHomePayload(now),
    'GET /api/v1/my-enrolled-courses': (_) => stuMyCourses(),
    'GET /api/v1/me/calendar': (_) => stuCalendar(now),
    // the games tab (Stu2Games): the v4 home, then the subject's levels (the classic list shares the path)
    'GET /api/v1/games/v4/home': (_) => homeOf().raw,
    'GET /api/v1/games': (_) => {
          'items': [for (var i = 1; i <= 7; i++) level(10 + i, i, stars: i < 4 ? 4 - i : 0, locked: i > 4)],
          'champions': {
            'scope': 'platform',
            'period': 'weekly',
            'period_end': _iso(DateTime.now().toUtc().add(const Duration(hours: 5))),
            'top': [
              {'rank': 1, 'name': _t('نجم سهيل', 'Suhail Star'), 'points': 420},
              {'rank': 2, 'name': _t('صقر الأرقام', 'Number Falcon'), 'points': 395},
              {'rank': 3, 'name': _t('بطل الكسور', 'Fraction Hero'), 'points': 371},
            ],
            'me': {'rank': 12, 'name': _t('فيصل', 'Faisal'), 'points': 240, 'is_me': true},
          },
        },
    'GET /api/v1/module-settings/games': (_) => {'values': {'points_rewards': true}},
  }, fallback: (_) => const <String, dynamic>{}, latency: const Duration(milliseconds: 5));
  api.install();
  AppModeController.applyContext = (_) {};
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  final theme = ThemeConfigProvider(api: ApiClient());
  final key = GlobalKey();
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(MultiProvider(
    providers: appProviders(storage: _storage, api: ApiClient()),
    child: ThemeConfigScope(
      provider: theme,
      child: MaterialApp(
        navigatorKey: navigatorKey,
        debugShowCheckedModeBanner: false,
        theme: theme.materialTheme(dark: false),
        builder: (context, w) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
          child: Directionality(textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr, child: w!),
        ),
        home: RepaintBoundary(key: key, child: const DashboardScreen()),
      ),
    ),
  ));
  // the phone bar's logo mark decodes off the fake clock: warm it
  await tester.runAsync(() => precacheImage(const AssetImage('assets/images/logo_mark_on_dark.png'), tester.element(find.byType(MaterialApp))));
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  if (tab != null) {
    AppNavigator.requestedTab.value = tab;
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
  if (tall || const bool.fromEnvironment('FULL')) {
    for (var i = 0; i < 4; i++) {
      var extra = 0.0;
      for (final e in find.byType(Scrollable).evaluate()) {
        final s = (e as StatefulElement).state as ScrollableState;
        if (s.position.axis == Axis.vertical && s.position.hasContentDimensions) extra = math.max(extra, s.position.maxScrollExtent);
      }
      if (extra < 1) break;
      tester.view.physicalSize = Size(size.width, math.min(5000, tester.view.physicalSize.height + extra));
      for (var j = 0; j < 4; j++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }
  }
  await expectLater(find.byKey(key), matchesGoldenFile('goldens/$name.png'));
  await tester.pumpWidget(const SizedBox());
  for (var i = 0; i < 70; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
  api.uninstall();
}

void main() {
  const only = String.fromEnvironment('PAGE');
  setUpAll(() async {
    _storage = await kitGoldenSetUp();
    final cupertino = File('${_pubCache()}/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf');
    if (cupertino.existsSync()) {
      await (FontLoader('packages/cupertino_icons/CupertinoIcons')
            ..addFont(Future.value(ByteData.sublistView(cupertino.readAsBytesSync()))))
          .load();
    }
    mockRequestPlugins();
  });
  tearDown(() {
    AppDigits.mode = 'latin';
    AppConfig.orgsEnabled = true;
    debugDisableShadows = true;
  });

  for (final (w, h) in [(390.0, 844.0), (1360.0, 900.0)]) {
    for (final lang in ['ar', 'en']) {
      if (only.isNotEmpty) continue;
      testWidgets('student home full ${w.toInt()} $lang', (tester) async {
        debugDisableShadows = false;
        try {
          await _shoot(tester, 'stu_home_full_${w.toInt()}_$lang', Size(w, h), lang);
        } finally {
          debugDisableShadows = true;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }
      });
    }
  }

  // the whole scroll height (the library bookcase and the day card are below the first screen): stu_home_tall_*
  for (final w in [390.0, 1360.0]) {
    testWidgets('student home tall ${w.toInt()}', (tester) async {
      if (only.isNotEmpty) return;
      debugDisableShadows = false;
      try {
        await _shoot(tester, 'stu_home_tall_${w.toInt()}_ar', Size(w, 900), 'ar', tall: true);
      } finally {
        debugDisableShadows = true;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }
    });
  }

  // another tab of the dashboard: --dart-define=PAGE=my_courses
  for (final (w, h) in [(390.0, 844.0), (1360.0, 900.0)]) {
    testWidgets('student tab $only ${w.toInt()}', (tester) async {
      if (only.isEmpty) return;
      debugDisableShadows = false;
      try {
        await _shoot(tester, 'stu_${only}_${w.toInt()}_ar', Size(w, h), 'ar', tab: only);
      } finally {
        debugDisableShadows = true;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }
    });
  }
}

/// The widgets read the real clock (`DateTime.now()`), so the render cannot freeze it. What it can fix is the hour the
/// greeting shows: the platform zone is the whole-hour `Etc/GMT` zone in which the real clock reads 07:xx, so the
/// greeting is "صباح الخير" at any time of day. The minutes, the "12 minutes ago" and the countdown follow the real
/// clock, so the countdown reads 01:17:4x. (Digits: `AppDigits.mode`, reset in `tearDown`.)
void _pinClock() {
  final utcHour = DateTime.now().toUtc().hour;
  final offset = ((7 - utcHour + 12) % 24) - 12; // -12 .. 11 hours east of UTC
  AppTime.configurePlatform(zone: offset == 0 ? 'Etc/UTC' : 'Etc/GMT${offset > 0 ? '-' : '+'}${offset.abs()}');
}
