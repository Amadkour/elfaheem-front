// QA flow F07: a package by agreement (no place fixed), group and individual. The student's side from plain values:
// the course card's place words, the booking sheet's steps (times -> my details -> confirm), what the details step
// asks (name + phone, never an address), the summary (no address line, no "the address appears later"), and the
// teacher form's default approval for an agreed place. Expected behaviour of the flow; a failing test is a defect.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/course_space/course_packages_section.dart';
import 'package:flutter_education_app/features/teachers/booking/package_booking_sheet.dart';
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';
import '../ui/teachers_models_test.dart' show packageJson;

Map<String, dynamic> agreedJson(int id, Map<String, dynamic> offer, {Map<String, dynamic>? mine}) => {
      ...packageJson(),
      'id': id,
      'title': 'باقة بالاتفاق $id',
      'course_id': 4,
      'mode': 'in_person',
      'place': 'agreed',
      'delivery': 'offline',
      'location': null,
      'arrange_with_student': true,
      'needs_contact': false,
      'needs_approval': offer['approval'] == 'approve' || offer['time_mode'] == 'agreed',
      'state': 'open',
      'schedule': null,
      'review_status': null,
      'status': 'published',
      'final_price': 200.0,
      'currency': 'SAR',
      'offer': {'place_address': null, 'place_address_hidden': false, 'area': null, 'tz': 'Asia/Riyadh', ...offer},
      'my_enrollment': ?mine,
    };

const groupAgreed = {'group_type': 'group', 'place': 'agreed', 'time_mode': 'fixed', 'weekly_sessions': 2, 'approval': 'approve'};
const indAgreedSlots = {
  'group_type': 'individual',
  'place': 'agreed',
  'time_mode': 'slots',
  'weekly_sessions': 2,
  'time_slots': [
    {'day': 0, 'start': '16:00', 'taken': false},
    {'day': 2, 'start': '17:30', 'taken': false},
    {'day': 4, 'start': '18:00', 'taken': false},
  ],
  'slots_free': 3,
  'approval': 'approve',
};

BkPackage bk(int id, Map<String, dynamic> offer, {Map<String, dynamic>? mine}) => BkPackage.fromJson(agreedJson(id, offer, mine: mine));

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() => AppConfig.lang = 'ar');

  test('the card says the place is agreed WITH THE TEACHER (expected «المكان بالاتفاق مع المعلم»)', () {
    final label = bkPlaceLabel(bk(1, groupAgreed));
    expect(label, isNotNull);
    expect(label, contains('بالاتفاق'));
    expect(label, contains('مع المعلم'), reason: 'card label is "$label"');
  });

  test('both agreed packages ask for approval and take name + phone (details step), no address required', () {
    for (final o in [groupAgreed, indAgreedSlots]) {
      final p = bk(1, o);
      expect(p.approves, isTrue, reason: '$o');
      expect(p.package.asksAddress, isFalse, reason: 'an agreed place needs no address');
      expect(bkStepsFor(p), contains(BkStep.details));
    }
    expect(bkStepsFor(bk(1, indAgreedSlots)).first, BkStep.times);
  });

  test('an agreed package booked directly (approval auto) still asks for the name + phone', () {
    // the server says what a booking asks in offer.contact: by agreement = basic (name + phone, D-2973)
    final p = bk(1, {...groupAgreed, 'approval': 'auto', 'contact': 'basic'});
    expect(bkStepsFor(p), contains(BkStep.details), reason: 'without the details step the teacher never gets a phone to agree the place');
  });

  testWidgets('the details step of an agreed package asks no address (no address / area / landmark field)', (t) async {
    final k = PackageBookingController(bk(1, groupAgreed), prefillName: 'سعد', prefillPhone: '0550000000');
    k.index = k.steps.indexOf(BkStep.details);
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: PackageBookingSheetView(controller: k, onNext: () {}, coupon: const SizedBox())), scale: 1));
    await t.pump();
    expect(find.byKey(const ValueKey('seat_contact.name')), findsOneWidget);
    expect(find.byKey(const ValueKey('seat_contact.phone')), findsOneWidget);
    expect(find.byKey(const ValueKey('seat_contact.address')), findsNothing, reason: 'F07: no address is asked from the student');
    expect(find.byKey(const ValueKey('seat_contact.area')), findsNothing);
    k.dispose();
  });

  testWidgets('the confirm step shows the agreed place and never "the address appears after acceptance"', (t) async {
    final k = PackageBookingController(bk(1, groupAgreed), prefillName: 'سعد', prefillPhone: '0550000000');
    k.index = k.steps.indexOf(BkStep.confirm);
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: PackageBookingSheetView(controller: k, onNext: () {}, coupon: const SizedBox())), scale: 1));
    await t.pump();
    expect(find.textContaining('pkb_address_after'.tr), findsNothing);
    expect(find.textContaining('بالاتفاق', findRichText: true), findsWidgets);
    k.dispose();
  });

  testWidgets('no overflow: the agreed card and every step, both shapes', (t) async {
    for (final o in [groupAgreed, indAgreedSlots]) {
      final p = bk(1, o);
      await expectNoLayoutErrors(t, () => SingleChildScrollView(child: CoursePackageCard(package: p.package, booking: p, onBook: () {})));
      for (final step in bkStepsFor(p)) {
        final k = PackageBookingController(p, prefillName: 'عبدالرحمن بن عبدالعزيز آل سعود', prefillPhone: '0550000000');
        k.index = k.steps.indexOf(step);
        await expectNoLayoutErrors(t, () => PackageBookingSheetView(controller: k, onNext: () {}, coupon: const SizedBox(height: 48)));
        k.dispose();
      }
    }
  });

  test('the teacher form: a new agreed-place package (no policy) defaults to approval ON for group and individual slots', () {
    final d = PackageDraft(courseId: 4)
      ..mode = 'in_person'
      ..place = 'agreed'
      ..groupType = 'group';
    expect(d.effectiveApproval, 'approve');
    d
      ..groupType = 'individual'
      ..timeMode = 'slots';
    expect(d.effectiveApproval, 'approve');
    final j = d.toLinkedJson();
    expect(j['location'], isNull);
    expect(j['area_id'], isNull);
    expect(j['arrange_with_student'], isTrue);
    expect(j['place'], 'agreed');
  });
}
