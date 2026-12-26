// The open notes of the package page, the teacher's packages desk and the package form (2026-12-26): each fact once
// on the package page, a full package's next step, the review's reason, one-to-one packages count students, the
// roster's times, a new group's weekly default, overlapping times refused before Save, a package course in the path.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart';
import 'package:flutter_education_app/features/courses/course_space/course_packages_section.dart';
import 'package:flutter_education_app/features/courses/packages_desk/course_packages_desk.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart';
import 'package:flutter_education_app/features/courses/roadmap/roadmap_api.dart';
import 'package:flutter_education_app/features/courses/roadmap/roadmap_tab.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show CourseSummary;
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/offer/package_offer.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart';
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';
import 'package_booking_test.dart' show bk;

const _course = CourseBrief(id: 5, nameAr: 'الكيمياء', nameEn: 'Chemistry', modes: ['live', 'recorded', 'in_person'], places: ['center', 'home']);

Map<String, dynamic> _row({String state = 'open', Map<String, dynamic> extra = const {}}) => {
      'id': 1, 'title': 'باقة', 'state': state, 'is_open': state != 'rejected', 'mode': 'live', 'group_type': 'group', 'time_mode': 'fixed',
      'has_schedule': true, 'price': 300, 'final_price': 300, 'currency': 'SAR', 'seats_total': 5, 'seats_taken': 5, 'seats_left': 0, ...extra,
    };

PackageDraft _new(String type) {
  final d = PackageDraft()
    ..courseId = 5
    ..title = 'باقة جديدة'
    ..groupType = type;
  applyPackageMode(d, _course, 'live');
  return d;
}

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() => AppConfig.lang = 'ar');

  group('the package page says each fact once', () {
    Future<void> page(WidgetTester t, BkPackage p, double width) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width, 2400);
      addTearDown(t.view.reset);
      await t.pumpWidget(layoutHost(PackageView(package: p.package, booking: p, onJoin: () {}), scale: 1));
      await t.pump(const Duration(seconds: 1));
    }

    for (final width in [390.0, 1200.0]) {
      testWidgets('held: one amount, one status line ($width)', (t) async {
        await page(t, bk(2, 'group_center', mine: {'status': 'pending_payment', 'price_due': 380}), width);
        expect(find.textContaining(packagePriceLabel(380, 'SAR')), findsOneWidget);
        expect(find.byKey(const ValueKey('pkb.status.due')), findsNothing);
        expect(find.text('pkb_st_holding'.tr), findsNothing);
        expect(find.text('pkb_pv_held'.tr), findsOneWidget);
        expect(find.byKey(const ValueKey('pkb.status.place')), findsOneWidget, reason: 'the rest of the booking stays');
        expect(t.takeException(), isNull);
      });
      testWidgets('accepted: one amount, one status line, the pay-by date stays ($width)', (t) async {
        await page(t, bk(1, 'ind_agreed', mine: {'status': 'approved', 'price_due': 420, 'pay_by': '2030-01-02T15:00:00'}), width);
        expect(find.textContaining(packagePriceLabel(420, 'SAR')), findsOneWidget);
        expect(find.text('pkb_st_approved'.tr), findsNothing);
        expect(find.text('pkr_approved_title'.tr), findsOneWidget);
        expect(find.byKey(const ValueKey('pkb.status.pay_by')), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }
  });

  group('the desk', () {
    Future<void> card(WidgetTester t, Map<String, dynamic> row) =>
        t.pumpWidget(layoutHost(SingleChildScrollView(child: PkdPackageCard(package: PkdPackage.fromJson(row), onOpen: (_) {})), scale: 1));
    String switchText(WidgetTester t) => t.widget<Text>(find.byKey(const ValueKey('pkd.package.1.switch_text'))).data!;

    testWidgets('a full package says what happens to a new student', (t) async {
      await card(t, _row(state: 'full', extra: {'keeps_waitlist': true}));
      expect(switchText(t), 'مكتملة · الجديد يدخل قائمة الانتظار');
      await card(t, _row(state: 'full', extra: {'keeps_waitlist': false, 'counts': {'waitlisted': 2}}));
      expect(switchText(t), 'pkd_full_closed'.tr, reason: 'a list switched off keeps its waiters and takes nobody new');
      await card(t, _row());
      expect(switchText(t), 'pkd_booking_open'.tr);
      expect(PkdPackage.fromJson(_row(state: 'full', extra: {'keeps_waitlist': true, 'review_reason': 'x'})).withOpen(false).keepsWaitlist, isTrue);
    });

    testWidgets('a rejected package says why', (t) async {
      final row = _row(state: 'rejected', extra: {'review_reason': 'الوصف ناقص، اكتب وش يتعلم الطالب في الباقة'});
      await card(t, row);
      expect(find.textContaining('الوصف ناقص', findRichText: true), findsOneWidget);
      await expectNoLayoutErrors(t, () => SingleChildScrollView(child: PkdPackageCard(package: PkdPackage.fromJson(row), onOpen: (_) {})));
      await expectNoLayoutErrors(
          t, () => SingleChildScrollView(child: PkdPackageCard(package: PkdPackage.fromJson(_row(state: 'full', extra: {'keeps_waitlist': true})), onOpen: (_) {})));
    });
  });

  test('a one-to-one package counts students, a group seats', () {
    TeacherPackage p(String type, int left) =>
        TeacherPackage.fromJson({'id': 1, 'title': 'x', 'mode': 'live', 'max_students': 9, 'seats_left': left, 'offer': {'group_type': type, 'time_mode': type == 'group' ? 'fixed' : 'slots'}});
    expect(packageSeatsText(p('individual', 5)), 'يستقبل ٥ طلاب');
    expect(pkbPlacesText(p('individual', 1), 1), 'يستقبل طالب واحد');
    expect(pkbPlacesText(p('group', 3), 3), 'باقي ٣ مقاعد');
    AppConfig.lang = 'en';
    expect(packageSeatsText(p('individual', 5)), 'Takes 5 more students');
    expect(packageSeatsText(p('group', 5)), '5 seats left');
  });

  testWidgets('the roster draws the weekly times the student chose', (t) async {
    final rows = [
      PackageRosterRow.fromJson({
        'id': 9, 'student': {'user_id': 3, 'name': 'سارة'}, 'status': 'requested',
        'times': [{'day': 6, 'start': '17:00'}, {'day': 1, 'start': '18:30'}],
      }),
      PackageRosterRow.fromJson({'id': 10, 'student': {'user_id': 4, 'name': 'نورة'}, 'status': 'active'}),
    ];
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: PackageRosterList(load: () async => rows)), scale: 1));
    await t.pumpAndSettle();
    final text = t.widget<Text>(find.byKey(const ValueKey('roster.3.times'))).data!;
    expect(text, allOf(contains('الأحد'), contains('الثلاثاء')));
    expect(find.byKey(const ValueKey('roster.4.times')), findsNothing);
  });

  group('the form', () {
    testWidgets('a new group starts weekly; «does not repeat» stays once picked', (t) async {
      final d = _new('group');
      await t.pumpWidget(layoutHost(PackageWizardForm(draft: d, course: _course, today: DateTime(2026, 12, 26, 20), onSave: () {}), scale: 1));
      final r = RecurrenceRule.fromJson(d.schedule)!;
      expect((r.freq, r.count, r.startTime, r.endTime), (RecurrenceFreq.weekly, d.sessionsCount, 17 * 60, 18 * 60));
      expect(r.startDate, DateTime(2026, 12, 27), reason: 'at 8 PM today\'s 5 PM has passed');
      expect(d.startDate, r.startDate);
      expect(packageFormErrors(d, today: DateTime(2026, 12, 26, 20)).containsKey('schedule'), isFalse);
      d.schedule = null; // «لا يتكرر»
      await t.pumpWidget(layoutHost(PackageWizardForm(draft: d, course: _course, today: DateTime(2026, 12, 26, 20), onSave: () {}), scale: 1));
      expect(d.schedule, isNull);
    });

    testWidgets('one to one gets no schedule', (t) async {
      final one = _new('individual');
      await t.pumpWidget(layoutHost(PackageWizardForm(draft: one, course: _course, onSave: () {}), scale: 1));
      expect(one.schedule, isNull);
    });

    test('two times closer than one class are refused before Save', () {
      const a = PackageTime(day: 6, start: '16:00'), b = PackageTime(day: 6, start: '16:30'), c = PackageTime(day: 6, start: '17:00');
      expect(packageTimesOverlap(const [a, b], 60), isTrue);
      expect(packageTimesOverlap(const [a, c], 60), isFalse, reason: 'back to back is fine');
      expect(packageTimesOverlap(const [PackageTime(day: 6, start: '23:30'), PackageTime(day: 0, start: '00:00')], 60), isTrue, reason: 'the week wraps');
      for (final mode in ['slots', 'fixed']) {
        final d = _new('individual')..timeMode = mode;
        d.timeSlots.addAll(const [a, b]);
        expect(packageFormErrors(d)['time_slots'], 'فيه موعدين متداخلين: خلّ بين كل موعد والثاني مدة الحصة');
        d.sessionMinutes = 30;
        expect(packageFormErrors(d).containsKey('time_slots'), isFalse);
      }
    });
  });

  testWidgets('a suggested course sold by package says where its packages start', (t) async {
    CourseSummary s(Map<String, dynamic> x) => CourseSummary.fromJson({'id': 7, 'name': 'Physics', 'final_price': 300, 'currency': 'SAR', ...x});
    Future<void> show(CourseSummary c) => t.pumpWidget(layoutHost(
        SingleChildScrollView(child: RoadmapTabContent(roadmap: const Roadmap(course: RmCourse(id: 1)), staff: false, onOpenCourse: (_) {}, teacherPicks: [c])),
        scale: 1));
    final from = 'pkb_from'.tr.replaceAll('{price}', packagePriceLabel(300, 'SAR'));
    await show(s({'sells_by_package': true}));
    expect(find.text(from), findsOneWidget);
    await show(s({'sells_by_package': true, 'booking_closed': true}));
    expect(find.text('pkb_row_closed'.tr), findsOneWidget);
    await show(s({}));
    expect(find.text(from), findsNothing);
  });
}
