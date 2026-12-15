// The teacher's course desk (C7, COURSE_PROFILE_PLAN §1): the real TeacherSessionsScreen over the T1 demo data
// (test/support/redesign/t1_course_fakes.dart). Five tabs; the old tab ids land on the right tab and section; every
// element of the plan's table 1.6 is reachable; the attendance segment does not build the students list; a closed
// Path box asks nothing; kill switches still hide their parts; no layout error at 320 × 640 and 1400 × 900, ar / en,
// textScaler 1.3. Tests do not assert on the text of the new `cd_` keys (they may not be folded in yet).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_profile_hub.dart';
import 'package:flutter_education_app/features/courses/course_profile/t1_class_attendance.dart' show ClassAttendancePage;
import 'package:flutter_education_app/features/courses/course_space/course_section_box.dart';
import 'package:flutter_education_app/features/courses/course_space/course_space.dart';
import 'package:flutter_education_app/features/courses/course_space/course_staff_book.dart';
import 'package:flutter_education_app/features/courses/course_space/course_teacher_hero.dart';
import 'package:flutter_education_app/features/courses/roadmap/roadmap_tab.dart' show CourseRoadmapBody;
import 'package:flutter_education_app/features/sessions/teacher/components/sessions_section.dart' show TeacherSessionsBody;
import 'package:flutter_education_app/features/sessions/teacher/components/teacher_course_parts.dart';
import 'package:flutter_education_app/features/sessions/teacher/sessions_provider.dart';
import 'package:flutter_education_app/features/sessions/teacher/sessions_screen.dart';
import 'package:flutter_education_app/features/sessions/teacher/students/course_student_provider.dart';
import 'package:flutter_education_app/features/sessions/teacher/students/course_student_screen.dart' show CourseStudentsTab;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../support/fake_api.dart';
import '../support/redesign/t1_course_fakes.dart';
import '../support/redesign/t2_fakes.dart';
import 'layout_harness.dart';

late MyAuthProvider _auth;
late StorageService _storage;
late FakeApi _api;

Widget _page({String? tab}) => MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _auth),
        ChangeNotifierProvider(create: (_) => LangProvider(storage: _storage)),
        ChangeNotifierProvider(create: (_) => TeacherCourseScreenProvider(initialCourse: t1Course())),
        // app-wide in the app (appProviders): the students list reads it
        ChangeNotifierProvider(create: (_) => EnrolledStudentsProvider()),
      ],
      child: TeacherSessionsScreen(initialTab: tab),
    );

Future<void> _pump(WidgetTester t, {String? tab, Size size = const Size(1400, 900)}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(layoutHost(_page(tab: tab), scale: 1));
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _tab(String id) => find.byKey(ValueKey('course_tab_$id'));

Future<void> _end(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 1));
}

void main() {
  setUp(() async {
    AppConfig.lang = 'ar';
    _api = t1Api();
    _auth = await t2SetUp(_api);
    _storage = await StorageService.getInstance();
    // the new strings while they still sit in the sidecar (the lead folds them into translation.json)
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    final side = File('D:/platform/_cd_strings/C7.json');
    if (side.existsSync()) translation.addAll(jsonDecode(side.readAsStringSync()) as Map<String, dynamic>);
  });

  test('every old tab id resolves to its tab and section', () {
    const want = {
      'class': (tab: kDeskPeople, section: 'class'),
      'students': (tab: kDeskPeople, section: 'students'),
      'rules': (tab: kDeskAbout, section: 'rules'),
      'team': (tab: kDeskAbout, section: 'team'),
      'archive': (tab: kDeskAbout, section: 'archive'),
      'path': (tab: kDeskAbout, section: 'path'),
      'details': (tab: kDeskAbout, section: 'details'),
      'announcements': (tab: kDeskAnnouncements, section: null),
      'sessions': (tab: kDeskSessions, section: null),
      'overview': (tab: kDeskHome, section: null),
      'attendance': (tab: kDeskPeople, section: 'class'),
      'lecture': (tab: kDeskSessions, section: null),
      'exams': (tab: kDeskExams, section: null),
      'analytics': (tab: kDeskAnalytics, section: null),
    };
    for (final e in want.entries) {
      expect(courseDeskResolve(e.key), e.value, reason: e.key);
    }
    expect(courseDeskResolve(null), (tab: kDeskHome, section: null));
    expect(courseDeskResolve(cpMergedTab('certificates', staff: true)), (tab: kDeskPeople, section: 'class'));
  });

  testWidgets('tabs in order; old ids land on the right tab and section', (t) async {
    await _pump(t);
    final tabs = t.widget<CourseSpace>(find.byType(CourseSpace)).tabs.map((x) => x.id).toList();
    expect(tabs.where((x) => x != kDeskAnalytics).toList(), [kDeskHome, kDeskSessions, kDeskExams, kDeskPeople, kDeskAnnouncements, kDeskAbout]); // Analytics joins once the Data Lab config says on
    expect(t.widget<CourseSpace>(find.byType(CourseSpace)).sideTabs, isTrue);
    await _end(t);

    Future<void> lands(String old, String tab, Finder body) async {
      await _pump(t, tab: old);
      expect(_tab(tab), findsOneWidget, reason: '$old → $tab');
      expect(body, findsWidgets, reason: '$old → its section');
      await _end(t);
    }

    await lands('class', kDeskPeople, find.byType(ClassAttendancePage));
    await lands('students', kDeskPeople, find.byType(CourseStudentsTab));
    await lands('rules', kDeskAbout, find.byWidgetPredicate((w) => w.runtimeType.toString() == 'ClassRulesCard' || w is CourseRulesCard));
    await lands('team', kDeskAbout, find.byWidgetPredicate((w) => w.runtimeType.toString() == 'CpTeamTab' || w is CourseTeamCard));
    await lands('archive', kDeskAbout, find.byWidgetPredicate((w) => w.runtimeType.toString() == 'CpArchiveTab'));
    await lands('path', kDeskAbout, find.byType(CourseRoadmapBody));
    await lands('details', kDeskAbout, find.byType(TeacherCourseDetails));
    await lands('announcements', kDeskAnnouncements, find.byType(CourseProfileTabBody));
    await lands('sessions', kDeskSessions, find.byType(TeacherSessionsBody));
    await lands('overview', kDeskHome, find.byType(CourseOverview));
  });

  testWidgets('every element of the desk is reachable; the figures live only in the book', (t) async {
    await _pump(t);
    expect(find.byType(CourseTeacherMasthead), findsOneWidget);
    expect(find.byKey(const ValueKey('course_hero.book_box')), findsOneWidget);
    expect(find.byKey(const ValueKey('course_hero.title')), findsOneWidget);
    expect(find.byType(CourseStaffBook), findsOneWidget);
    expect(find.text('منشورة'), findsOneWidget);
    expect(find.text('add_session_btn'.tr), findsOneWidget);
    expect(find.text('تعديل الدورة'), findsOneWidget);
    expect(find.byIcon(Icons.ios_share_rounded), findsOneWidget);
    // the Home tab: Next card, appointments, the week, exams; no side cards
    expect(find.byType(CourseNextCard), findsOneWidget);
    expect(find.byType(CourseAppointmentsCard), findsOneWidget);
    expect(find.byType(CourseWeekCard), findsOneWidget);
    expect(find.byType(CourseExamsCard), findsOneWidget);
    for (final side in [CourseAttendanceCard, CourseTeamCard, CourseReviewsCard, CoursePathCard]) {
      expect(find.byType(side), findsNothing, reason: '$side is not on Home');
    }
    // no figure tile outside the book
    final tiles = find.byType(CourseFigureTile);
    expect(find.descendant(of: find.byType(CourseStaffBook), matching: find.byType(CourseFigureTile)).evaluate().length,
        tiles.evaluate().length);
    await _end(t);

    // Students · attendance: the Overview's attendance card heads the segment
    await _pump(t, tab: 'class');
    expect(find.byType(CourseSegment), findsOneWidget);
    expect(find.byType(CourseAttendanceCard), findsOneWidget);
    await _end(t);

    // About: the boxes; the details open, every other box closed
    await _pump(t, tab: 'about');
    // details · rules · team · reviews · path · archive (the demo teacher may manage the archive)
    expect(find.byType(CourseSectionBox), findsNWidgets(6));
    expect(find.byType(TeacherCourseDetails), findsOneWidget);
    expect(find.byType(CourseRoadmapBody), findsNothing);
    await _end(t);
  });

  testWidgets('with attendance open the students list is not built', (t) async {
    await _pump(t, tab: 'class');
    expect(find.byType(ClassAttendancePage), findsOneWidget);
    expect(find.byType(CourseStudentsTab), findsNothing);
    // the segment switches in place
    t.state<CourseSegmentState>(find.byType(CourseSegment)).select(0);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(CourseStudentsTab), findsOneWidget);
    expect(find.byType(ClassAttendancePage), findsNothing);
    await _end(t);
  });

  testWidgets('a closed Path box asks nothing', (t) async {
    await _pump(t, tab: 'about');
    bool roadmap() => _api.calls.any((c) => c.path.contains('/roadmap/'));
    expect(roadmap(), isFalse);
    // a link to the path opens its box, which loads the editor
    final box = t.stateList<CourseSectionBoxState>(find.byType(CourseSectionBox)).where((s) => !s.isOpen).toList();
    expect(box, isNotEmpty);
    await _end(t);
    await _pump(t, tab: 'path');
    expect(find.byType(CourseRoadmapBody), findsOneWidget);
    expect(roadmap(), isTrue);
    await _end(t);
  });

  testWidgets('kill switches still hide their parts', (t) async {
    final before = AppConfig.disableList;
    addTearDown(() => AppConfig.disableList = before);
    AppConfig.disableList = [...before, 'course.rules', 'roadmap.path', 'course_stats.price'];
    await _pump(t, tab: 'about');
    expect(find.byType(CourseSectionBox), findsNWidgets(4));
    final book = t.widget<CourseStaffBook>(find.byType(CourseStaffBook));
    expect(book.data.stats.any((s) => s.icon == Icons.sell_outlined), isFalse);
    await _end(t);
  });

  for (final tab in [kDeskHome, kDeskSessions, kDeskExams, 'students', 'class', kDeskAnnouncements, kDeskAbout]) {
    testWidgets('no layout error: $tab', (t) async {
      await expectNoLayoutErrors(t, () => _page(tab: tab), frames: 8);
    });
  }
}
