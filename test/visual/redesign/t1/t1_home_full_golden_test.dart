// VISUAL review renders of the teacher's WHOLE home (TeacherDashboardScreen: the shell, its top bar / sidebar and
// the home tab) over the app's real providers and a fake backend with the CAST day (Tea1Home busy / calm / first),
// 390x844 and 1360x900, Arabic and English, light. Two shots per size: the first screen (`_fold`) as the
// reference screenshot frames it, and the whole scroll. Compared by eye with
// D:/platform/redesign-ref/ref/teacher/00{1,3,4}_Tea1Home_*.png. Not a CI suite.
//
//   flutter test test/visual/redesign/t1/t1_home_full_golden_test.dart --update-goldens [--plain-name busy]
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
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/core/providers.dart';
import 'package:flutter_education_app/features/home/teacher/dashboard/teacher_dashboard_screen.dart';
import 'package:flutter_education_app/main.dart' show navigatorKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../support/fake_api.dart';
import '../kit_golden_harness.dart';

enum _Day { busy, calm, first }

String _iso(DateTime d) => d.toUtc().toIso8601String().replaceAll('Z', '');

Map<String, dynamic> _session(int id, String ar, String en, String start, String end, {bool live = false, int inDays = 0}) {
  final day = DateTime.now().toUtc().add(Duration(days: inDays));
  return {
    'schedule_id': id,
    'course_id': id,
    'course_name': AppConfig.lang == 'ar' ? ar : en,
    'day': 'tuesday',
    'start_time': start,
    'end_time': end,
    'is_today': inDays == 0,
    'is_ongoing': live,
    'is_live': live,
    if (live) 'session_id': 90 + id,
    'scheduled_date': '${_iso(DateTime.utc(day.year, day.month, day.day))}Z',
    'duration_minutes': 50,
    'max_students': id == 2 ? 9 : (id == 1 ? 8 : 10),
  };
}

Map<String, dynamic> _course(int id, String ar, String en, int students, {bool published = true}) => {
      'id': id,
      'name_ar': ar,
      'name_en': en,
      'price': 450 + id * 10.0,
      'currency': 'SAR',
      'type': 'live',
      'students_count': students,
      'sessions_count': 24,
      'is_published': published,
      'rate': {'total': const {1: 20, 2: 16, 3: 10}[id] ?? 0, 'average': 4.8},
    };

Map<String, dynamic> _todo(String key, String kind, String priority, String titleAr, String titleEn, String whyAr, String whyEn,
        {int days = 3, List<Map<String, dynamic>> students = const []}) =>
    {
      'key': key,
      'kind': kind,
      'priority': priority,
      'score': 70,
      'title_ar': titleAr,
      'title_en': titleEn,
      'why_ar': whyAr,
      'why_en': whyEn,
      'course_id': 1,
      'course_name': kind == 'at_risk' ? 'الفيزياء ٢ث' : 'الرياضيات ٣ث، أ',
      'at': _iso(DateTime.now().toUtc().subtract(Duration(days: days))),
      'action': {'type': 'course', 'course_id': 1},
      'students': students,
    };

Map<String, FakeHandler> _routes(_Day day) {
  final first = day == _Day.first, busy = day == _Day.busy;
  final now = DateTime.now().toUtc();
  final h = now.hour;
  String hm(int add) => '${((h + add) % 24).toString().padLeft(2, '0')}:00';
  final schedule = first
      ? <Map<String, dynamic>>[]
      : busy
          ? [
              _session(2, 'الفيزياء ٢ ثانوي', 'Physics 2 S', hm(0), hm(1), live: true),
              _session(1, 'الرياضيات ٣ ثانوي، مجموعة أ', 'Maths 3 S, group A', hm(2), hm(3)),
              _session(3, 'القدرات: الكمي المكثّف', 'Qudurat: intensive quantitative', hm(3), hm(4)),
            ]
          : [_session(1, 'الرياضيات ٣ ثانوي، مجموعة أ', 'Maths 3 S, group A', '13:00', '13:50', inDays: 3)];
  final courses = first
      ? <Map<String, dynamic>>[]
      : [
          _course(1, 'الرياضيات ٣ ثانوي، مجموعة أ', 'Maths 3 S, group A', 18),
          _course(2, 'الفيزياء ٢ ثانوي', 'Physics 2 S', 9),
          _course(3, 'قدرات كمي', 'Qudurat quantitative', 10),
          _course(4, 'تحصيلي رياضيات', 'Tahsili maths', 12, published: false),
        ];
  final todo = busy
      ? {
          'counts': {'total': 9, 'high': 2},
          'items': [
            _todo('grading:1', 'grading', 'high', 'صحّح ٦ تسليمات لواجب الدوال الأسية', 'Grade 6 submissions of the exponential functions homework',
                'أقدم تسليم صار له ٣ أيام، والطلاب ينتظرون درجاتهم', 'The oldest is 3 days old, and students are waiting for their marks'),
            _todo('attendance:1', 'attendance_missing', 'high', 'سجّل حضور حصة أمس', "Log yesterday's attendance",
                'حصة «المتتابعات الحسابية» خلصت بدون ما يتسجّل الحضور', 'The "Arithmetic sequences" class ended with no attendance', days: 1),
            _todo('risk:1', 'at_risk', 'medium', '٣ طلاب يحتاجون متابعة', '3 students need a follow-up',
                'تغيّر أداؤهم هالأسبوع، تذكير ودود يرجّعهم للمسار', 'Their work changed this week; a kind reminder brings them back', days: 0, students: [
              {'id': 1, 'name': 'راكان الحربي', 'reasons': ['absent']},
              {'id': 2, 'name': 'فيصل العنزي', 'reasons': ['inactive']},
              {'id': 3, 'name': 'ليث الدوسري', 'reasons': ['scores']},
            ]),
          ],
        }
      : {'counts': {'total': 0, 'high': 0}, 'items': []};
  return {
    'GET /api/v1/teacher/dashboard': (_) => {
          'composite_rate': first ? 0 : 4.8,
          'total_students': first ? 0 : 74,
          'total_courses': courses.length,
          'courses': courses,
          'schedule': schedule,
          'pending': busy ? {'attendance_missing': 1, 'grading': 6, 'enrollment_requests': 3} : {},
        },
    'GET /api/v1/me/home': (_) => {
          'role': 'teacher',
          'teaching_courses': courses.length,
          if (!first) 'earnings': {'month': 12450.0, 'pending_payout': busy ? 3200 : 0, 'last_month': 10550.0},
          if (!first) 'enrollments_series': [3, 5, 4, 6, 8, 5, 7, 6, 4, 5, 3, 4, 2, 3],
          'pending': busy ? {'attendance_missing': 1, 'grading': 6, 'enrollment_requests': 3} : {},
          'pending_transfers': busy
              ? {'count': 3, 'sum': 980.7, 'currency': 'EGP', 'names': ['راكان الحربي', 'فيصل العنزي', 'ليث الدوسري']}
              : {'count': 0, 'sum': 0.0, 'currency': null, 'names': []},
          'profile_review': first ? {'status': 'pending', 'submitted_at': null, 'progress': 70, 'documents': 10, 'documents_reviewed': 7} : null,
          'inbox_preview': [],
          'notifications_unread': busy ? 5 : 0,
          'live_now': busy
              ? [
                  {
                    'kind': 'meeting',
                    'id': 9,
                    'meeting_id': 9,
                    'title': 'تنسيق اختبارات منتصف الفصل لقسم الرياضيات',
                    'host': {'id': 3, 'name': 'أ. نواف القحطاني'},
                    'live_started_at': _iso(now.subtract(const Duration(minutes: 4))),
                  },
                ]
              : [],
          'todo': todo,
        },
    'GET /api/v1/me/attention': (_) => {'counts': {}, 'total': 0, 'items': []},
    'GET /api/v1/notifications': (_) => {'items': [], 'total': 0, 'unread_count': busy ? 5 : 0},
    'GET /api/v1/org/public/me/overview': (_) => {'items': [], 'pending_total': 0},
    'GET /api/v1/org/mine': (_) => {'items': [], 'can_create_root': false},
  };
}

bool _cupertino = false;

/// The tab bar draws CupertinoIcons: the kit harness loads the app's own fonts only.
Future<void> _cupertinoFont() async {
  if (_cupertino) return;
  _cupertino = true;
  final cfg = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map<String, dynamic>;
  final pkg = (cfg['packages'] as List).cast<Map<String, dynamic>>().firstWhere((p) => p['name'] == 'cupertino_icons');
  final root = Uri.parse(pkg['rootUri'] as String).toFilePath();
  final loader = FontLoader('packages/cupertino_icons/CupertinoIcons')
    ..addFont(Future.value(ByteData.sublistView(File('$root/assets/CupertinoIcons.ttf').readAsBytesSync())));
  await loader.load();
}

void main() {
  setUp(kitGoldenSetUp);

  for (final day in _Day.values) {
    testWidgets('t1 full $day', (tester) async {
      final storage = await kitGoldenSetUp();
      mockRequestPlugins();
      await _cupertinoFont();
      debugDisableShadows = false;
      final prev = AppConfig.lang;
      try {
        for (final size in kitGoldenSizes) {
          for (final lang in const ['ar', 'en']) {
            AppConfig.lang = lang;
            await storage.saveUser({'id': 7, 'name': lang == 'ar' ? 'ماجد الشهري' : 'Majed Alshehri', 'gmail': 'teacher@example.test', 'role': 'teacher'});
            final api = FakeApi(_routes(day), fallback: (_) => const <String, dynamic>{}, latency: Duration.zero);
            api.install();
            AppModeController.applyContext = (_) {};
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = size;
            final theme = ThemeConfigProvider(api: ApiClient());
            final shot = GlobalKey();
            await tester.pumpWidget(const SizedBox());
            await tester.pumpWidget(MultiProvider(
              providers: appProviders(storage: storage, api: ApiClient()),
              child: ThemeConfigScope(
                provider: theme,
                child: MaterialApp(
                  navigatorKey: navigatorKey,
                  debugShowCheckedModeBanner: false,
                  theme: theme.materialTheme(dark: false),
                  builder: (context, w) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(disableAnimations: true, textScaler: TextScaler.noScaling),
                    child: Directionality(textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr, child: w!),
                  ),
                  home: RepaintBoundary(key: shot, child: const TeacherDashboardScreen()),
                ),
              ),
            ));
            for (var i = 0; i < 30; i++) {
              await tester.pump(const Duration(milliseconds: 100));
            }
            final tag = '${day.name}_${size.width.toInt()}_$lang';
            await expectLater(find.byKey(shot), matchesGoldenFile('goldens/t1/full_${tag}_fold.png'));
            for (var i = 0; i < 4; i++) {
              var extra = 0.0;
              for (final e in find.byType(Scrollable).evaluate()) {
                final s = (e as StatefulElement).state as ScrollableState;
                if (s.position.axis == Axis.vertical && s.position.hasContentDimensions) extra = math.max(extra, s.position.maxScrollExtent);
              }
              if (extra < 1) break;
              tester.view.physicalSize = Size(size.width, math.min(5000, tester.view.physicalSize.height + extra));
              for (var k = 0; k < 4; k++) {
                await tester.pump(const Duration(milliseconds: 100));
              }
            }
            await expectLater(find.byKey(shot), matchesGoldenFile('goldens/t1/full_$tag.png'));
            await tester.pumpWidget(const SizedBox());
            for (var i = 0; i < 20; i++) {
              await tester.pump(const Duration(seconds: 1));
            }
            api.uninstall();
          }
        }
      } finally {
        AppConfig.lang = prev;
        debugDisableShadows = true;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }
    });
  }
}
