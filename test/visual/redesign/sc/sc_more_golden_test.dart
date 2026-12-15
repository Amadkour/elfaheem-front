// VISUAL review renders of the S-C schedule, analysis and messages screens (redesign Stu2Schedule, Stu2Analysis,
// Stu1Comm) with the CAST.md demo data, at 390x844 and 1360x900, Arabic and English, light. Compared by eye with
// D:/platform/redesign-ref/ref/student/056_* … 067_*, 155_* … 167_*. Not a CI suite.
//
//   flutter test test/visual/redesign/sc --update-goldens [--plain-name schedule]
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/live/meeting_links.dart';
import 'package:flutter_education_app/features/live/meeting_links_page.dart' show MeetingLinksPage;
import 'package:flutter_education_app/features/payments/points/points_api.dart' show LivePlan;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/core/api_client.dart' show ApiErrorType, ApiException;
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/analytics/student/student_analytics_api.dart';
import 'package:flutter_education_app/features/analytics/student/student_analytics_provider.dart';
import 'package:flutter_education_app/features/analytics/student/student_analytics_screen.dart';
import 'package:flutter_education_app/features/attendance/analysis/student/student_attendance_model.dart';
import 'package:flutter_education_app/features/calendar/calendar_api.dart';
import 'package:flutter_education_app/features/calendar/calendar_models.dart' show CalView;
import 'package:flutter_education_app/features/calendar/schedule_page.dart';
import 'package:flutter_education_app/features/calendar/schedule_store.dart';
import 'package:flutter_education_app/features/data_lab/data_lab_models.dart';
import 'package:flutter_education_app/features/messaging/chat/chat_page.dart' show ScAnnouncementsBanner, ScPrivateReplyNote;
import 'package:flutter_education_app/features/messaging/inbox/inbox_page.dart' show ScInboxHero;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../kit_golden_harness.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

// Wednesday 25 Nov 2026 (a school day): the maths class is on now, 7:30 to 8:20 pm
DateTime _wall(int day, int h, [int m = 0]) => DateTime(2026, 11, 25 + day, h, m);
DateTime get _now => AppTime.fromZone(_wall(0, 19, 40)).toUtc();
String _iso(DateTime wall) => AppTime.fromZone(wall).toUtc().toIso8601String().replaceAll('Z', '');

Map<String, dynamic> _ev(String id, String source, DateTime s, DateTime e, String title,
        {String? sub, int? course, String? mode, int? meeting, String? status}) =>
    {
      'id': id,
      'source': source,
      'title': title,
      'subtitle': sub,
      'starts_at': _iso(s),
      'ends_at': _iso(e),
      'course_id': course,
      'mode': mode,
      'meeting_id': meeting,
      'my_status': status,
    };

class _CalApi extends RemoteCalendarApi {
  const _CalApi({this.empty = false, this.fail = false});
  final bool empty, fail;

  @override
  Future<dynamic> feed(String start, String end, {int? orgId, int? deptId, bool detail = false}) async {
    if (fail) throw const ApiException(statusCode: 0, type: ApiErrorType.network, message: 'offline');
    return _feed();
  }

  @override
  Future<dynamic> busy(Map<String, dynamic> body) async => {'busy': const []};

  @override
  Future<dynamic> meeting(int id) async => {
        'id': id,
        'title': _t('مذاكرة الفيزياء', 'Physics revision'),
        'starts_at': _iso(_wall(1, 21)),
        'ends_at': _iso(_wall(1, 21, 40)),
        'mode': 'online',
        'visibility': 'private',
        'status': 'scheduled',
        'owner': {'id': 9, 'name': _t('عبدالعزيز القحطاني', 'Abdulaziz Alqahtani')},
        'is_owner': false,
        'my_status': 'pending',
        'can_join': false,
        'counts': const {},
        'attendees': const [],
      };

  Map<String, dynamic> _feed() => {
        'items': empty
            ? const []
            : [
                _ev('session:1', 'course_session', _wall(0, 16), _wall(0, 16, 50), _t('الفيزياء: مراجعة الفصل', 'Physics: chapter review'),
                    sub: _t('أ. فهد المطيري', 'Mr Fahad Almutairi'), course: 11, mode: 'online'),
                _ev('session:2', 'course_session', _wall(0, 19, 30), _wall(0, 20, 20), _t('الرياضيات: الدوال الأسية', 'Maths: exponential functions'),
                    sub: _t('أ. ماجد الشهري', 'Mr Majed Alshehri'), course: 12, mode: 'online'),
                _ev('exam:3', 'exam', _wall(0, 21), _wall(0, 22), _t('اختبار الدوال', 'Functions quiz'), course: 12),
                _ev('meeting:5', 'meeting', _wall(1, 21), _wall(1, 21, 40), _t('مذاكرة الفيزياء', 'Physics revision'),
                    sub: _t('عبدالعزيز القحطاني', 'Abdulaziz Alqahtani'), mode: 'online', meeting: 5, status: 'pending'),
                _ev('session:4', 'course_session', _wall(1, 16), _wall(1, 16, 50), _t('الإنجليزي: Unit 5', 'English: Unit 5'),
                    sub: _t('أ. خالد العتيبي', 'Mr Khaled Alotaibi'), course: 13, mode: 'online'),
              ],
        'pending_invites': empty ? 0 : 1,
      };
}

Future<dynamic> _weekly(String path) async => {'all_courses': const []};

class _AnApi extends StudentAnalyticsApi {
  @override
  Future<List<EnrolledCourse>> fetchMyEnrollments() async => [
        EnrolledCourse(id: 12, title: _t('الرياضيات', 'Maths'), teacherName: _t('أ. ماجد الشهري', 'Mr Majed Alshehri'), progress: 64, sessionsCount: 18),
        EnrolledCourse(id: 11, title: _t('الفيزياء', 'Physics'), teacherName: _t('أ. فهد المطيري', 'Mr Fahad Almutairi'), progress: 71, sessionsCount: 14),
        EnrolledCourse(id: 13, title: _t('الإنجليزي', 'English'), progress: 81, sessionsCount: 12),
        EnrolledCourse(id: 14, title: _t('الكيمياء', 'Chemistry'), progress: 32, sessionsCount: 10),
      ];

  @override
  Future<DlProfile?> fetchMyProfile({int? courseId}) async => null;
}

void main() {
  late StorageService storage;
  setUpAll(() async {
    storage = await kitGoldenSetUp();
    // this task's new strings (not yet folded into translation.json)
    final sp = File('docs/v11-home/strings/new_sp.json');
    if (sp.existsSync()) translation.addAll(jsonDecode(sp.readAsStringSync()) as Map<String, dynamic>);
    final p5s = File('docs/v11-home/strings/new_p5s.json');
    if (p5s.existsSync()) translation.addAll(jsonDecode(p5s.readAsStringSync()) as Map<String, dynamic>);
    // round 3's strings (D-2325), not yet folded into translation.json
    for (final f in ['docs/teacher-home/strings/C1.json', 'docs/teacher-home/strings/C2.json']) {
      if (File(f).existsSync()) translation.addAll(jsonDecode(File(f).readAsStringSync()) as Map<String, dynamic>);
    }
  });

  // «جدولي» · «روابطي» (D-2325): the list with the rows' link buttons, then the links inside the page
  testWidgets('schedule with links', (tester) async {
    for (final (name, links) in [('sc_schedule_tabs_list', false), ('sc_schedule_tabs_links', true)]) {
      await kitRender(
        tester,
        name,
        () => SchedulePage(
          key: UniqueKey(),
          api: const _CalApi(),
          store: CalendarStore(),
          now: _now,
          liveKeys: const {'session:2'},
          weeklyGet: _weekly,
          role: 'student',
          initialView: CalView.agenda,
          asTab: true,
          initialLinks: links,
          linksApi: const _LinksApi(),
          linksPlan: () async => LivePlan.fromJson(const {'active': false, 'price_points': 100, 'days': 30, 'free_minutes': 15, 'balance': 40, 'daily_free_minutes': 60, 'daily_free_left': 25}),
        ),
        storage: storage,
        modes: const [false],
        langs: const ['ar'],
        grow: false,
      );
    }
  });

  testWidgets('schedule', (tester) async {
    for (final (name, empty, fail, view) in [
      ('sc_schedule_list', false, false, CalView.agenda),
      ('sc_schedule_empty', true, false, CalView.agenda),
      ('sc_schedule_error', false, true, CalView.agenda),
    ]) {
      await kitRender(
        tester,
        name,
        () => SchedulePage(
          key: UniqueKey(),
          api: _CalApi(empty: empty, fail: fail),
          store: CalendarStore(),
          now: _now,
          liveKeys: const {'session:2'},
          weeklyGet: _weekly,
          role: 'student',
          initialView: view,
          asTab: true,
        ),
        storage: storage,
        modes: const [false],
        langs: name == 'sc_schedule_list' ? const ['ar', 'en'] : const ['ar'],
        grow: false,
      );
    }
  });

  testWidgets('schedule sheets', (tester) async {
    for (final (name, tap) in [
      ('sc_schedule_sheet_meeting', () => find.text(_t('مذاكرة الفيزياء', 'Physics revision')).first),
      ('sc_schedule_sheet_new', () => find.byKey(const ValueKey('cal.new_meeting')).first),
    ]) {
      await kitRender(
        tester,
        name,
        () => SchedulePage(
          key: UniqueKey(),
          api: const _CalApi(),
          store: CalendarStore(),
          now: _now,
          liveKeys: const {'session:2'},
          weeklyGet: _weekly,
          role: 'student',
          initialView: CalView.agenda,
          asTab: true,
        ),
        storage: storage,
        modes: const [false],
        langs: const ['ar'],
        grow: false,
        root: true,
        act: (t) async {
          final f = tap();
          // the invitation sits below the next card now: scroll to it first
          if (name == 'sc_schedule_sheet_meeting') {
            await t.ensureVisible(f);
            await t.pump();
          }
          await t.tap(f);
        },
      );
    }
  });

  testWidgets('meeting links', (tester) async {
    await kitRender(
      tester,
      'sc_schedule_links',
      () => MeetingLinksPage(
        key: UniqueKey(),
        role: 'student',
        api: const _LinksApi(),
        plan: () async => LivePlan.fromJson(const {'active': false, 'price_points': 100, 'days': 30, 'free_minutes': 15, 'balance': 40, 'daily_free_minutes': 60, 'daily_free_left': 25}),
      ),
      storage: storage,
      modes: const [false],
      langs: const ['ar'],
    );
  });

  testWidgets('analysis', (tester) async {
    await kitRender(
      tester,
      'sc_analysis_overview',
      () => ChangeNotifierProvider(create: (_) => StudentAnalyticsProvider(api: _AnApi()), child: const StudentAnalyticsScreen()),
      storage: storage,
      modes: const [false],
    );
  });

  testWidgets('messages pieces', (tester) async {
    await kitRender(
      tester,
      'sc_messages_pieces',
      () => const AppAreaScope(
        area: AppArea.chat,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ScInboxHero(waiting: 4, late: 1),
          ScAnnouncementsBanner(),
          Padding(padding: EdgeInsets.symmetric(horizontal: AppSpace.md), child: ScPrivateReplyNote()),
        ]),
      ),
      storage: storage,
      modes: const [false],
      grow: false,
    );
  });
}

class _LinksApi extends MeetingLinksApi {
  const _LinksApi();

  @override
  Future<MeetingLinksData> load() async {
    String at(int days, int hour) => DateTime.utc(DateTime.now().year, DateTime.now().month, DateTime.now().day + days, hour).toIso8601String();
    return MeetingLinksData.fromJson({
      'items': [
        {'kind': 'meeting', 'ref_id': 1, 'title': 'غرفة المذاكرة', 'status': 'scheduled', 'starts_at': at(1, 16), 'ends_at': at(1, 17), 'is_host': true},
        {'kind': 'meeting', 'ref_id': 2, 'title': 'مشروع العلوم', 'status': 'scheduled', 'starts_at': at(3, 17), 'ends_at': at(3, 18), 'is_host': true},
        {'kind': 'session', 'ref_id': 3, 'title': 'مراجعة القدرات', 'status': 'scheduled', 'starts_at': at(5, 15), 'ends_at': at(5, 16), 'course_id': 4, 'subtitle': 'أ. خالد إبراهيم'},
      ],
    });
  }
}
