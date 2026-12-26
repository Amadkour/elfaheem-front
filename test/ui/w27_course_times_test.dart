// W27 fix F-WIZARD-COURSE (D-3100): times belong to the package, never to the course. The wizard's weekly-times card
// is decided once when the form opens (deleting the last row keeps it), a course with no packages flow at all keeps
// it, the meetings choice goes only with the card, and a course sold by package has no course-level times entry on
// its Home tab or its About block.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/courses/course_space/course_overview.dart' show CourseSetupBar;
import 'package:flutter_education_app/features/courses/teacher/course_form_provider.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/course_form_draft.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/step_panels.dart' show WizardStepBody;
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_steps.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart' show TeacherCourse;
import 'package:flutter_education_app/features/sessions/teacher/sessions_provider.dart';
import 'package:flutter_education_app/features/sessions/teacher/sessions_screen.dart';
import 'package:flutter_education_app/features/sessions/teacher/students/course_student_provider.dart';
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show kPackagesFeature;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../support/redesign/t1_course_fakes.dart';
import '../support/redesign/t1_wizard_fakes.dart';
import '../support/redesign/t2_fakes.dart';
import 'layout_harness.dart';

Future<void> _settle(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void _bigView(WidgetTester t) {
  t.view.physicalSize = const Size(1000, 2400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

CourseFormProvider _provider(WidgetTester t) =>
    Provider.of<CourseFormProvider>(t.element(find.byType(WizardStepBody)), listen: false);

Future<void> _toReview(WidgetTester t) async {
  for (var i = 0; i < 3; i++) {
    final b = find.byKey(const ValueKey('wizard.next'));
    await t.ensureVisible(b);
    await t.tap(b);
    await _settle(t, 4);
  }
  expect(find.byKey(const ValueKey('wizard.ready')), findsOneWidget);
}

void main() {
  setUp(() {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    AppConfig.lang = 'en';
    AppConfig.setDisableList(const []);
  });
  tearDown(() => AppConfig.disableList = []);

  group('the weekly-times card is latched when the form opens', () {
    testWidgets('a legacy course: deleting every saved row keeps the card, its add button and the 5 readiness items', (t) async {
      _bigView(t);
      await t1WizardSetUp(t1WizardApi());
      await t.pumpWidget(layoutHost(t1WizardForm(course: t1WizardCourse()), scale: 1, scaffold: false));
      await _settle(t);
      await _toReview(t);
      expect(find.text('Ready 5 of 5'), findsOneWidget);
      final p = _provider(t);
      expect(p.keepsSchedule, isTrue);
      while (p.form.schedules.isNotEmpty) {
        p.removeFormSchedule(0);
      }
      await _settle(t, 3);
      expect(find.byKey(const ValueKey('wizard.more.schedule')), findsOneWidget, reason: 'the card stays after the last row');
      expect(find.text('Ready 4 of 5'), findsOneWidget, reason: 'the times item stays, not done');
      final card = find.byKey(const ValueKey('wizard.more.schedule'));
      await Scrollable.ensureVisible(t.element(card), alignment: .2);
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.descendant(of: card, matching: find.byType(InkWell)).first);
      await _settle(t, 4);
      expect(find.byKey(const ValueKey('wizard.slot.new')), findsOneWidget, reason: 'the teacher can add one again');
      p.addPendingSchedule(const PendingSchedule(day: 'monday', startTime: '17:00', endTime: '18:00'));
      await _settle(t, 3);
      expect(find.text('Ready 5 of 5'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('packages off: a new course has no packages flow, so it keeps the card and the meetings choice', (t) async {
      AppConfig.disableList = [kPackagesFeature];
      _bigView(t);
      await t1WizardSetUp(t1WizardApi());
      await t.pumpWidget(layoutHost(t1WizardForm(), scale: 1, scaffold: false));
      await _settle(t);
      final p = _provider(t);
      expect((p.keepsSchedule, p.autoMeetings), (true, true));
      expect(p.setupBodyForTest()['auto_meetings'], isTrue);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('packages on, an edit of a personal course without times: no card (D-3100)', (t) async {
      _bigView(t);
      final json = {...t1WizardCourseJson(), 'schedules': <Object>[]};
      await t1WizardSetUp(t1WizardApi(extra: {'GET /api/v1/courses/41': (_) => json}));
      await t.pumpWidget(layoutHost(t1WizardForm(course: TeacherCourse.fromJson(json)), scale: 1, scaffold: false));
      await _settle(t);
      await _toReview(t);
      expect(_provider(t).keepsSchedule, isFalse);
      expect(find.byKey(const ValueKey('wizard.more.schedule')), findsNothing);
      expect(find.text('Ready 4 of 4'), findsOneWidget);
      expect(_provider(t).setupBodyForTest(update: true).containsKey('auto_meetings'), isFalse, reason: 'the stored value stays');
      await t.pumpWidget(const SizedBox());
    });
  });

  group('the meetings choice goes only with the card', () {
    test('no card: a new course sends off, an edit leaves the stored value alone', () {
      final p = CourseFormProvider();
      expect(p.keepsSchedule, isFalse);
      p.autoMeetings = true; // whatever the hidden switch says
      expect(p.setupBodyForTest()['auto_meetings'], isFalse);
      expect(p.setupBodyForTest(update: true).containsKey('auto_meetings'), isFalse);
    });

    test('with the card: the switch is sent as it stands, and the readiness counts the times', () {
      final d = CourseFormDraft(null);
      addTearDown(d.dispose);
      final p = CourseFormProvider()..keepsSchedule = true;
      p.setAutoMeetings(false);
      expect(p.setupBodyForTest()['auto_meetings'], isFalse);
      p.setAutoMeetings(true);
      expect(p.setupBodyForTest(update: true)['auto_meetings'], isTrue);
      expect(wizardKeepsSchedule(d, p), isTrue);
      expect(wizardReadiness(d, p), hasLength(5));
      expect(wizardReadyItems(d, p).map((e) => e.$1), contains('t1_wz_rd_weekly'.tr));
      p.soldByPackage = true;
      expect(wizardKeepsSchedule(d, p), isFalse, reason: 'a course sold by package never keeps it');
    });
  });

  group('the teacher\'s course page of a course sold by package', () {
    late MyAuthProvider auth;
    late StorageService storage;

    Future<void> pump(WidgetTester t, {required bool byPackage}) async {
      AppConfig.lang = 'ar';
      final json = {...t1CourseJson(draft: true), 'sells_by_package': byPackage};
      auth = await t2SetUp(t1Api(draft: true, extra: {'GET /api/v1/courses/41': (_) => json}));
      storage = await StorageService.getInstance();
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1400, 900);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(layoutHost(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider(create: (_) => LangProvider(storage: storage)),
            ChangeNotifierProvider(create: (_) => TeacherCourseScreenProvider(initialCourse: TeacherCourse.fromJson(json))),
            ChangeNotifierProvider(create: (_) => EnrolledStudentsProvider()),
          ],
          child: const TeacherSessionsScreen(),
        ),
        scale: 1,
      ));
      await _settle(t, 10);
    }

    Future<void> end(WidgetTester t) async {
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    }

    testWidgets('the Home tab has no weekly-times step; a classic course keeps it', (t) async {
      await pump(t, byPackage: false);
      expect(find.byType(CourseSetupBar), findsOneWidget);
      expect(t.widget<CourseSetupBar>(find.byType(CourseSetupBar)).steps.map((s) => s.key), contains('schedule'));
      expect(find.text(CourseSetupBar.stepLabel('schedule')), findsOneWidget);
      await end(t);

      await pump(t, byPackage: true);
      expect(find.byType(CourseSetupBar), findsOneWidget);
      expect(t.widget<CourseSetupBar>(find.byType(CourseSetupBar)).steps.map((s) => s.key), isNot(contains('schedule')));
      expect(find.text(CourseSetupBar.stepLabel('schedule')), findsNothing);
      expect(find.text('weekly_schedule'.tr), findsNothing);
      await end(t);
    });
  });
}
