// QA flow F09 (Alfaheem): an online one-to-one package (slots, 1 a week) and a recorded package on one course, as the
// teacher's form sends them, the student's course page draws them, the booking sheet steps through them and the
// teacher's desk card labels them. Plain values shaped like the server's package_view (tests/alfaheem_flows/flow_F09.py
// in the back repo).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/courses/course_space/course_packages_section.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart';
import 'package:flutter_education_app/features/teachers/booking/package_booking_sheet.dart';
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_labels.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';
import '../ui/teachers_models_test.dart' show packageJson;

const liveOffer = {
  'group_type': 'individual', 'place': null, 'place_address': null, 'place_address_hidden': false, 'area': null,
  'time_mode': 'slots', 'weekly_sessions': 1,
  'time_slots': [
    {'day': 0, 'start': '16:00', 'taken': false},
    {'day': 1, 'start': '17:00', 'taken': false},
  ],
  'slots_free': 2, 'approval': 'auto', 'tz': 'Asia/Riyadh', 'contact': null, 'bookable': true,
};

const recordedOffer = {
  'group_type': null, 'place': null, 'place_address': null, 'place_address_hidden': false, 'area': null,
  'time_mode': null, 'weekly_sessions': null, 'time_slots': [], 'slots_free': null, 'approval': 'auto',
  'tz': 'Asia/Riyadh', 'contact': null, 'bookable': true,
};

const agreedOffer = {
  'group_type': 'individual', 'place': null, 'place_address': null, 'place_address_hidden': false, 'area': null,
  'time_mode': 'agreed', 'weekly_sessions': 2, 'time_slots': [], 'slots_free': null, 'approval': 'approve',
  'tz': 'Asia/Riyadh', 'contact': 'basic', 'bookable': true,
};

Map<String, dynamic> view(int id, String mode, Map<String, dynamic> offer, {int? max, int? left, bool approval = false}) => {
      ...packageJson(overbook: 'none', max: max ?? 0, seatsTaken: 0),
      'id': id,
      'title': mode == 'recorded' ? 'مسجّلة $id' : 'فردي أونلاين $id',
      'course_id': 4,
      'mode': mode,
      'place': null,
      'location': null,
      'schedule': null,
      'needs_approval': approval,
      'needs_contact': false,
      'state': 'open',
      'full': false,
      'seats_total': max,
      'seats_left': left,
      'max_students': max ?? 0,
      'review_status': null,
      'status': 'published',
      'final_price': 200,
      'currency': 'SAR',
      'offer': offer,
    };

void main() {
  // the course cards read the product's pkb_ strings (F1 r2): the real translation file, as the app loads it
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  AppDigits.configure('latin');
  setUp(() => AppConfig.lang = 'en');

  const course = CourseBrief(id: 4, modes: ['live', 'recorded'], isPublished: true, sellsByPackage: true, currency: 'SAR');

  test('F09 form: a live one-to-one package sends no place, its slots and weekly number', () {
    final d = PackageDraft(courseId: 4);
    applyPackageMode(d, course, 'live');
    d
      ..groupType = 'individual'
      ..timeMode = 'slots'
      ..weeklySessions = 1
      ..timeSlots.addAll(const [PackageTime(day: 0, start: '16:00'), PackageTime(day: 1, start: '17:00')]);
    final j = d.toLinkedJson();
    expect(j['place'], isNull);
    expect(j.containsKey('location'), isFalse, reason: 'an online package carries no address');
    expect(j['group_type'], 'individual');
    expect(j['time_mode'], 'slots');
    expect(j['weekly_sessions'], 1);
    expect((j['time_slots'] as List).length, 2);
    expect(j['overbook'], 'none');
    expect(j['max_students'], isNotNull, reason: 'how many students the teacher takes');
  });

  test('F09 form: a recorded package (even after live was picked) sends no type, times or seats', () {
    final d = PackageDraft(courseId: 4);
    applyPackageMode(d, course, 'live');
    d
      ..groupType = 'individual'
      ..timeMode = 'slots'
      ..weeklySessions = 1
      ..timeSlots.add(const PackageTime(day: 0, start: '16:00'));
    applyPackageMode(d, course, 'recorded');
    final j = d.toLinkedJson();
    expect(j['group_type'], isNull);
    expect(j['time_mode'], isNull);
    expect(j['weekly_sessions'], isNull);
    expect(j['time_slots'], isEmpty);
    expect(j['place'], isNull);
    expect(j['approval'], 'auto');
    expect(j.containsKey('max_students'), isFalse);
    expect(d.approvalShown, isFalse, reason: 'no approval switch for a recorded package');
  });

  test('F09 booking steps: slots = times then confirm; recorded = confirm only; agreed online = times, details', () {
    final live = BkPackage.fromJson(view(1, 'live', liveOffer, max: 5, left: 2));
    final rec = BkPackage.fromJson(view(2, 'recorded', recordedOffer));
    final agreed = BkPackage.fromJson(view(3, 'live', agreedOffer, max: 5, left: 5, approval: true));
    expect(bkStepsFor(live), [BkStep.times, BkStep.confirm]);
    expect(bkStepsFor(rec), [BkStep.confirm]);
    expect(bkStepsFor(agreed), [BkStep.times, BkStep.details, BkStep.confirm]);
    expect(bkTypeLabel(rec), isNull, reason: 'a recorded package has no type');
    expect(bkPlaceLabel(live), isNull, reason: 'an online one-to-one has no place');
  });

  test('F09 chips: student and teacher read the same type / time words', () {
    final o = PackageOffer.fromJson(liveOffer, package: view(1, 'live', liveOffer, max: 5, left: 2));
    final chips = packageOfferChips(o, forStudent: true);
    expect(chips, contains(packageTypeLabel('individual')));
    expect(chips.length, 2, reason: 'type + time mode, no place');
    final r = PackageOffer.fromJson(recordedOffer, package: view(2, 'recorded', recordedOffer));
    expect(packageOfferChips(r, forStudent: true), isEmpty);
    expect(packageTimesSummary(r), '');
    final desk = PkdPackage.fromJson({
      'id': 2, 'title': 'مسجّلة', 'state': 'open', 'is_open': true, 'mode': 'recorded', 'group_type': null,
      'time_mode': null, 'seats_total': null, 'seats_taken': 1, 'seats_left': null, 'price': 150,
    });
    expect(desk.chips, isEmpty, reason: 'the desk card of a recorded package: only the mode chip');
    expect(desk.isFull, isFalse, reason: 'a recorded package is never full');
  });

  final list = CoursePackagesList(sellsByPackage: true, items: [
    TeacherPackage.fromJson(view(1, 'live', liveOffer, max: 5, left: 2)),
    TeacherPackage.fromJson(view(2, 'recorded', recordedOffer)),
  ]);
  final offers = {1: BkPackage.fromJson(view(1, 'live', liveOffer, max: 5, left: 2)), 2: BkPackage.fromJson(view(2, 'recorded', recordedOffer))};

  testWidgets('F09: the course page cards; no overflow', (t) async {
    await expectNoLayoutErrors(t, () => SingleChildScrollView(child: CoursePackagesView(list: list, offers: offers, onBook: (_) {})));
    AppConfig.lang = 'en';
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: CoursePackagesView(list: list, offers: offers, onBook: (_) {})), scale: 1));
    expect(find.byKey(const ValueKey('course.package.1')), findsOneWidget);
    expect(find.byKey(const ValueKey('course.package.2')), findsOneWidget);
    expect(find.textContaining('Recorded'), findsOneWidget, reason: 'the recorded card names its mode');
    expect(find.textContaining('2 seats left'), findsOneWidget, reason: 'the live one-to-one: seats from free times');
    expect(find.textContaining('seats left'), findsOneWidget, reason: 'the recorded card shows no seats');
    expect(find.byKey(const ValueKey('course.package.book.1')), findsOneWidget);
    expect(find.byKey(const ValueKey('course.package.book.2')), findsOneWidget);
  });
}
