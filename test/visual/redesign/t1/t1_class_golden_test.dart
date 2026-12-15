// VISUAL review renders of the redesigned T1 "Class" screens (Tea1Class.dc.html: attendance, projector code, QR, manual,
// announcements, rules and sections, team, archive, path, students, nudge): the real course page at 390x844 and
// 1360x900, Arabic, light, CAST demo data (test/support/redesign/t1_*_fakes.dart). Compared by eye with
// D:/platform/redesign-ref/ref/teacher/035..045_Tea1Class_*.png. Not a CI suite.
//
//   flutter test test/visual/redesign/t1/t1_class_golden_test.dart --update-goldens [--plain-name students]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/attendance/attendance_live_screen.dart';
import 'package:flutter_education_app/features/attendance/attendance_models.dart';
import 'package:flutter_education_app/features/attendance/attendance_ui.dart' show AttView;
import 'package:flutter_education_app/features/attendance/teacher_attendance_controller.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/sessions/teacher/sessions_provider.dart';
import 'package:flutter_education_app/features/sessions/teacher/students/course_student_provider.dart';
import 'package:flutter_education_app/features/sessions/teacher/sessions_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../support/redesign/t1_class_fakes.dart' hide t1Api, t1SetUp;
import '../../../support/redesign/t1_course_fakes.dart';
import '../../../support/redesign/t2_fakes.dart';
import '../kit_golden_harness.dart';

final _arrivals = [
  for (final (i, (id, name)) in t1Boys.take(6).indexed)
    AttArrival(id: id, name: name, at: DateTime.now().toUtc().subtract(Duration(minutes: i)), via: i == 2 ? 'relay' : 'qr'),
];

void main() {
  late StorageService storage;
  setUp(() async => storage = await kitGoldenSetUp());
  tearDown(TeacherAttendanceController.instance.clear);

  Future<void> render(WidgetTester tester, String name, Widget Function() build, {bool root = false, Future<void> Function(WidgetTester)? act}) async {
    await t2SetUp(t1Api());
    await kitRender(tester, 't1/class_$name', build,
        storage: storage, langs: const ['ar'], modes: const [false], scaffold: false, act: act, root: root, grow: !root);
  }

  /// The real course page on [tab].
  Widget page(String tab) => ChangeNotifierProvider(
        create: (_) => TeacherCourseScreenProvider(initialCourse: t1Course()),
        child: ChangeNotifierProvider(create: (_) => EnrolledStudentsProvider(api: ApiClient()), child: TeacherSessionsScreen(initialTab: tab)),
      );

  testWidgets('t1 attendance', (t) => render(t, 'attendance', () => page('class')));
  testWidgets('t1 attqr', (t) async {
    final c = TeacherAttendanceController.instance
      ..prepare(104, null, title: 'المتتابعات الهندسية', course: t1CourseId)
      ..window = TeacherWindow(
        id: 1,
        sessionId: 104,
        rotationSeconds: 45,
        expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 7, seconds: 40)).toIso8601String().replaceAll('Z', ''),
        requiredWitnesses: 0,
        method: 'code',
        allowWeb: true,
        closeGraceSeconds: 5,
      )
      ..code = const TeacherCode(code: '482917', secondsLeft: 12, isOpen: true, presentCount: 6)
      ..secondsLeft = 12
      ..expected = 8
      ..arrivals = _arrivals;
    expect(c.isOpen, isTrue);
    await render(t, 'attqr', () => page('class'));
  });
  testWidgets('t1 attmanual', (t) => render(t, 'attmanual', () => page('class'), act: (t) async {
        for (final k in ['att.view.manual', 'att.start']) {
          await t.ensureVisible(find.byKey(ValueKey(k)));
          await t.pump();
          await t.tap(find.byKey(ValueKey(k)));
          await t.pump(const Duration(milliseconds: 50));
        }
      }));
  testWidgets('t1 announce', (t) => render(t, 'announce', () => page('announcements')));
  testWidgets('t1 rules', (t) => render(t, 'rules', () => page('rules')));
  testWidgets('t1 team', (t) => render(t, 'team', () => page('team')));
  testWidgets('t1 archive', (t) async {
    t1OrgCourse = true; // "end the term" is an organization's action
    addTearDown(() => t1OrgCourse = false);
    await render(t, 'archive', () => page('archive'));
  });
  testWidgets('t1 path', (t) => render(t, 'path', () => page('path')));
  testWidgets('t1 students', (t) => render(t, 'students', () => page('students'), act: (t) async {
        for (final id in const [102, 106]) {
          final box = find.byKey(ValueKey('course_student.check.$id'));
          await t.ensureVisible(box);
          await t.pump();
          await t.tap(box);
          await t.pump();
        }
      }));
  // The floating selection bar lives in the root overlay.
  testWidgets('t1 students bar', (t) => render(t, 'students_bar', () => page('students'), root: true, act: (t) async {
        for (final id in const [102, 106]) {
          final box = find.byKey(ValueKey('course_student.check.$id'));
          await t.ensureVisible(box);
          await t.pump();
          await t.tap(box);
          await t.pump();
        }
      }));
  testWidgets('t1 nudge', (t) => render(t, 'nudge', () => page('students'), root: true, act: (t) async {
        final all = find.byKey(const ValueKey('course_students.nudge_all'));
        await t.ensureVisible(all);
        await t.pump();
        await t.tap(all);
      }));

  Widget projector(AttView v) => AttendanceProjectorView(
      view: v,
      state: AttProjectorState.open,
      usesCode: true,
      code: '482917',
      rotationSeconds: 45,
      secondsLeft: 18,
      closingLeft: 0,
      registrationLeft: const Duration(minutes: 7, seconds: 40),
      present: 6,
      expected: 8,
      arrivals: _arrivals.take(3).toList(),
      lesson: 'المتتابعات الهندسية',
      onMinimize: () {},
      onClose: () {},
      onDone: () {});
  testWidgets('t1 attcode', (t) => render(t, 'attcode', () => projector(AttView.code)));
  testWidgets('t1 attqr projector', (t) => render(t, 'attqr_projector', () => projector(AttView.qr)));
}
