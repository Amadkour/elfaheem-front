// W27 WP3, the teacher's side of «times belong to the package» (D-3100 .. D-3107): the course wizard never asks for
// weekly times (a legacy course that has them keeps its card), the package form's one question «من يحدد المواعيد؟»
// in its three modes (fixed / slots / agreed) with the body each sends, the group's schedule rule, the one times line
// every teacher screen uses, and the desk's nudge for a published group with no schedule.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_picker.dart' show RecurrencePicker;
import 'package:flutter_education_app/features/courses/packages_desk/course_packages_desk.dart' show PkdPackageCard, PkdScheduleNudge;
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart' show PkdBooking, PkdPackage, PkdTime;
import 'package:flutter_education_app/features/courses/teacher/course_form_provider.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/course_form_draft.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/package_flow.dart' show PackageMiniRow;
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_steps.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart' show TeacherCourse;
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_labels.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_times_editor.dart';
import 'package:flutter_education_app/features/teachers/offer/package_offer.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart';
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show kPackagesFeature;
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/redesign/t1_wizard_fakes.dart';
import 'layout_harness.dart';
import 'teachers_models_test.dart' show packageJson;

const _course = CourseBrief(id: 5, nameAr: 'الكيمياء', nameEn: 'Chemistry', modes: ['live', 'in_person'], places: ['center', 'home']);

const _weekly = {'freq': 'weekly', 'interval': 1, 'weekdays': [0, 2], 'start_date': '2027-01-03', 'start_time': '17:00', 'end_time': '18:00'};

const _sunTue = [PackageTime(day: 6, start: '17:00'), PackageTime(day: 1, start: '17:00')];

PackageDraft _individual(String? timeMode, {List<PackageTime> slots = const [], String mode = 'live'}) {
  final d = PackageDraft()
    ..courseId = 5
    ..title = 'Chemistry one-to-one'
    ..groupType = 'individual';
  applyPackageMode(d, _course, mode);
  if (mode == 'in_person') {
    d
      ..place = 'center'
      ..location = 'حي النخيل';
  }
  d
    ..timeMode = timeMode
    ..timeSlots.addAll(slots);
  d.seats = PackageSeatRule.defaultSeats(mode, d.place, groupType: d.kind);
  return d;
}

PackageDraft _group({Map<String, dynamic>? schedule, bool open = true}) {
  final d = PackageDraft()
    ..courseId = 5
    ..title = 'Chemistry group'
    ..groupType = 'group';
  applyPackageMode(d, _course, 'live');
  d
    ..schedule = schedule == null ? null : Map<String, dynamic>.from(schedule)
    ..open = open;
  d.seats = PackageSeatRule.defaultSeats('live', null, groupType: 'group');
  return d;
}

Future<void> _settle(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    AppConfig.lang = 'en';
    AppConfig.setDisableList(const []);
  });

  group('the course wizard (D-3100)', () {
    test('a new course never keeps weekly times, even with a pending slot; the readiness has no times item', () {
      final d = CourseFormDraft(null);
      final p = CourseFormProvider()..addPendingSchedule(PendingSchedule(day: 'sunday', startTime: '17:00', endTime: '18:00'));
      addTearDown(d.dispose);
      expect(wizardKeepsSchedule(d, p), isFalse);
      expect(wizardReadiness(d, p), hasLength(4));
      expect(wizardReadyItems(d, p).map((e) => e.$1), isNot(contains('t1_wz_rd_weekly'.tr)));
    });

    testWidgets('a legacy course with saved times keeps its card; one without has none', (t) async {
      AppConfig.disableList = [kPackagesFeature];
      addTearDown(() => AppConfig.disableList = []);
      t.view.physicalSize = const Size(1000, 2400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      for (final (withTimes, want) in [(true, 'Ready 5 of 5'), (false, 'Ready 4 of 4')]) {
        final json = {...t1WizardCourseJson(), if (!withTimes) 'schedules': <Object>[]};
        await t1WizardSetUp(t1WizardApi(extra: {'GET /api/v1/courses/41': (_) => json}));
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(layoutHost(t1WizardForm(course: TeacherCourse.fromJson(json)), scale: 1, scaffold: false));
        await _settle(t);
        for (var i = 0; i < 3; i++) {
          final b = find.byKey(const ValueKey('wizard.next'));
          await t.ensureVisible(b);
          await t.tap(b);
          await _settle(t, 4);
        }
        expect(find.byKey(const ValueKey('wizard.ready')), findsOneWidget);
        expect(find.text(want), findsOneWidget, reason: 'times $withTimes');
        expect(find.byKey(const ValueKey('wizard.more.schedule')), withTimes ? findsOneWidget : findsNothing, reason: 'times $withTimes');
        // never opened by itself (D-3100)
        expect(find.byKey(const ValueKey('wizard.slot.new')), findsNothing);
      }
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('the packages flow review row tells who sets each package\'s times', (t) async {
      final p = TeacherPackage.fromJson({
        ...packageJson(owner: true),
        'course_id': 5,
        'mode': 'live',
        'offer': {'group_type': 'individual', 'time_mode': 'fixed', 'weekly_sessions': 2, 'time_slots': [for (final s in _sunTue) s.toJson()]},
      });
      await expectNoLayoutErrors(t, () => SingleChildScrollView(child: PackageMiniRow(package: p, onEdit: () {})),
          act: (t) async => expect(find.byKey(ValueKey('wizard.package.${p.id}.times')), findsOneWidget));
    });
  });

  group('who sets the times (D-3101, D-3107)', () {
    test('a new individual package starts on slots; fixed sends its times, one student and no waiting list', () {
      expect(_individual(null).effectiveTimeMode, 'slots');
      final d = _individual('fixed', slots: _sunTue)..overbook = 'waitlist';
      expect(packageFormErrors(d), isEmpty);
      final b = d.toLinkedJson();
      expect((b['group_type'], b['time_mode'], b['weekly_sessions'], b['max_students'], b['overbook']), ('individual', 'fixed', 2, 1, 'none'));
      expect(b['time_slots'], [for (final s in sortPackageTimes(_sunTue)) s.toJson()]);
      expect(d.approvalForced, isFalse, reason: 'the approval stays the teacher\'s choice');
      // slots and agreed are unchanged
      final slots = _individual('slots', slots: _sunTue)..weeklySessions = 2;
      expect(slots.toLinkedJson()['time_mode'], 'slots');
      expect(slots.toLinkedJson()['max_students'], 5);
      final agreed = _individual('agreed', slots: _sunTue)..weeklySessions = 1;
      expect((agreed.toLinkedJson()['time_mode'], agreed.approvalForced), ('agreed', true));
      expect(agreed.toLinkedJson()['time_slots'], isEmpty);
    });

    test('packageFormErrors: fixed needs 1..7 times; an open group needs its schedule, a draft does not', () {
      expect(packageFormErrors(_individual('fixed')).keys, ['time_slots']);
      final eight = [for (var i = 0; i < 7; i++) PackageTime(day: i, start: '08:00'), const PackageTime(day: 0, start: '09:00')];
      expect(packageFormErrors(_individual('fixed', slots: eight)).keys, ['time_slots']);
      expect(packageFormErrors(_individual('fixed', slots: eight.take(7).toList())), isEmpty);
      expect(packageFormErrors(_individual('fixed', slots: _sunTue)..seats = null), isEmpty, reason: 'no seats are asked');
      expect(packageFormErrors(_group()).keys, ['schedule']);
      expect(packageFormErrors(_group(open: false)), isEmpty, reason: 'a closed draft may wait');
      expect(packageFormErrors(_group(), locked: true), isEmpty, reason: 'students joined: set once, never required');
      expect(packageFormErrors(_group(schedule: _weekly)), isEmpty);
    });

    test('the server\'s schedule_required lands on the schedule block', () {
      expect(packageErrorBlock('schedule'), 'schedule');
    });

    test('the one times line', () {
      expect(packageTimesLine(const PackageOffer()), '');
      expect(packageTimesLine(const PackageOffer(groupType: 'group', timeMode: 'fixed')), 'w27t_line_group_none'.tr);
      expect(packageTimesLine(const PackageOffer(groupType: 'group', timeMode: 'fixed'), schedule: _weekly, sessionsCount: 8), isNot('w27t_line_group_none'.tr));
      final fixed = PackageOffer(groupType: 'individual', timeMode: 'fixed', timeSlots: sortPackageTimes(_sunTue));
      expect(packageTimesLine(fixed), allOf(contains(', '), isNot(contains('w27t'))));
      expect(packageTimesLine(const PackageOffer(groupType: 'individual', timeMode: 'fixed')), 'w27t_line_fixed_none'.tr);
      expect(packageTimesLine(const PackageOffer(groupType: 'individual', timeMode: 'slots', weeklySessions: 2)), contains('2'));
      expect(packageTimesLine(const PackageOffer(groupType: 'individual', timeMode: 'agreed')), 'w27t_line_agreed'.tr);
      // an individual fixed package parses its imposed times
      final o = PackageOffer.fromJson({'group_type': 'individual', 'time_mode': 'fixed', 'time_slots': [for (final s in _sunTue) s.toJson()]});
      expect((o.timeMode, o.timeSlots.length, o.studentPicksTimes), ('fixed', 2, false));
    });

    for (final mode in ['fixed', 'slots', 'agreed']) {
      testWidgets('the question, $mode', (t) => expectNoLayoutErrors(
            t,
            () => SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                PackageTimeModeQuestion(mode: mode, weekly: 2, onMode: (_) {}, onWeekly: (_) {}),
                if (mode != 'agreed') PackageSlotsEditor(slots: _sunTue, weekly: 2, fixed: mode == 'fixed', onChanged: (_) {}),
              ]),
            ),
            act: (t) async {
              expect(find.byKey(const ValueKey('package.weekly')), mode == 'fixed' ? findsNothing : findsOneWidget);
              for (final k in ['fixed', 'slots', 'agreed']) {
                expect(find.byKey(ValueKey('package.time_mode.$k')), findsOneWidget);
              }
            },
          ));
    }

    testWidgets('the form: fixed hides the seats; a tap on the question switches the mode', (t) async {
      final d = _individual('fixed', slots: _sunTue);
      t.view.physicalSize = const Size(1400, 3600);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(layoutHost(PackageWizardForm(draft: d, course: _course, recurrenceSlot: packageRecurrencePlaceholder, onSave: () {})));
      await t.pump();
      expect(find.byKey(const ValueKey('package.seats.fixed'), skipOffstage: false), findsOneWidget);
      expect(find.byKey(const ValueKey('package.slots.fixed'), skipOffstage: false), findsOneWidget);
      await t.ensureVisible(find.byKey(const ValueKey('package.time_mode.slots')));
      await t.tap(find.byKey(const ValueKey('package.time_mode.slots')));
      await t.pump();
      expect(d.effectiveTimeMode, 'slots');
      expect(find.byKey(const ValueKey('package.seats.fixed'), skipOffstage: false), findsNothing);
      expect(find.byKey(const ValueKey('package.weekly'), skipOffstage: false), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('the form in its three individual modes and a group lays out', (t) async {
      for (final d in [_individual('fixed', slots: _sunTue, mode: 'in_person'), _individual('slots', slots: _sunTue), _individual('agreed'), _group()]) {
        await expectNoLayoutErrors(t, () => PackageWizardForm(draft: d, course: _course, recurrenceSlot: packageRecurrencePlaceholder, onSave: () {}),
            act: (t) async => expect(find.byKey(const ValueKey('package.times.group_sub'), skipOffstage: false), d.kind == 'group' ? findsOneWidget : findsNothing));
      }
    });
  });

  group('the first set of a locked group (D-3102, fix round)', () {
    // the real RecurrencePicker (no recurrenceSlot): its own `enabled` must follow the first-set rule
    Future<RecurrencePicker> pump(WidgetTester t, {Map<String, dynamic>? stored}) async {
      final saved = TeacherPackage.fromJson({...packageJson(), 'group_type': 'group', 'schedule': stored});
      t.view.physicalSize = const Size(1400, 3600);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(layoutHost(PackageWizardForm(
          draft: _group(schedule: stored), course: _course, package: saved, locked: true, booked: 3, lockedFields: const ['schedule', 'start_date'], onSave: () {})));
      await t.pump();
      return t.widget<RecurrencePicker>(find.byType(RecurrencePicker, skipOffstage: false));
    }

    testWidgets('a published group with no schedule: the real picker is enabled, students or not', (t) async {
      final picker = await pump(t);
      expect(picker.enabled, isTrue, reason: 'the IgnorePointer is lifted AND the picker itself is enabled');
      expect(find.byKey(const ValueKey('package.times.first_set'), skipOffstage: false), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('a stored schedule the picker cannot read (no start date) counts as set: locked', (t) async {
      final picker = await pump(t, stored: {'freq': 'weekly', 'interval': 1, 'weekdays': [0, 2], 'start_time': '17:00', 'end_time': '18:00'});
      expect(picker.enabled, isFalse, reason: 'the server would answer package_locked');
      expect(find.byKey(const ValueKey('package.times.first_set'), skipOffstage: false), findsNothing);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('a set schedule stays locked', (t) async {
      expect((await pump(t, stored: _weekly)).enabled, isFalse);
      await t.pumpWidget(const SizedBox());
    });
  });

  group('the desk accept asks for times only when the student chose them (D-3101, fix round)', () {
    PkdBooking b(String? timeMode, {String group = 'individual'}) => PkdBooking(
        enrollmentId: 1, packageId: 9, groupType: group, timeMode: timeMode, status: 'requested', times: const [PkdTime(6, '17:00')]);
    PkdPackage pkg(String timeMode, {int id = 9}) => PkdPackage.fromJson({'id': id, 'title': 'x', 'state': 'open', 'group_type': 'individual', 'time_mode': timeMode});

    test('the row\'s time_mode decides', () {
      expect(b('slots').confirmsTimes, isTrue);
      expect(b('agreed').confirmsTimes, isTrue);
      expect(b('fixed').confirmsTimes, isFalse, reason: 'the teacher\'s own times: a one-tap accept');
      expect(b('slots', group: 'group').confirmsTimes, isFalse);
      expect(b('fixed').confirmsTimesWith(pkg('slots')), isFalse, reason: 'the row wins over the desk');
    });

    test('an older server (no time_mode): the desk package row, else never only because it is individual', () {
      expect(b(null).confirmsTimes, isFalse);
      expect(b(null).confirmsTimesWith(pkg('fixed')), isFalse);
      expect(b(null).confirmsTimesWith(pkg('slots')), isTrue);
      expect(b(null).confirmsTimesWith(pkg('slots', id: 10)), isFalse, reason: 'another package\'s row is not read');
    });
  });

  group('the desk nudge (D-3102)', () {
    Map<String, dynamic> row({String group = 'group', Object? hasSchedule = false, String state = 'open'}) => {
          'id': 9, 'title': 'Chemistry group', 'state': state, 'is_open': true, 'mode': 'live', 'group_type': group,
          'time_mode': group == 'group' ? 'fixed' : 'slots', 'has_schedule': hasSchedule, 'price': 300, 'currency': 'SAR',
          'seats_total': 10, 'seats_taken': 2, 'seats_left': 8,
        };

    test('only a published group the server says has no schedule', () {
      expect(PkdPackage.fromJson(row()).needsSchedule, isTrue);
      expect(PkdPackage.fromJson(row(hasSchedule: true)).needsSchedule, isFalse);
      expect(PkdPackage.fromJson(row(hasSchedule: null)).needsSchedule, isFalse, reason: 'not said: no nudge');
      expect(PkdPackage.fromJson(row(group: 'individual')).needsSchedule, isFalse);
      expect(PkdPackage.fromJson(row(state: 'draft')).needsSchedule, isFalse);
      expect(PkdPackage.fromJson(row()).withOpen(false).needsSchedule, isTrue, reason: 'kept across the switch');
    });

    testWidgets('the card shows it and it opens the form', (t) async {
      var edits = 0;
      await expectNoLayoutErrors(t, () => SingleChildScrollView(child: PkdPackageCard(package: PkdPackage.fromJson(row()), onEdit: () => edits++)),
          act: (t) async {
        final f = find.byKey(const ValueKey('pkd.package.9.schedule_nudge'));
        expect(f, findsOneWidget);
        await t.ensureVisible(f);
        await t.tap(f);
      });
      expect(edits, greaterThan(0));
      await expectNoLayoutErrors(t, () => const SingleChildScrollView(child: PkdScheduleNudge()));
    });
  });
}
