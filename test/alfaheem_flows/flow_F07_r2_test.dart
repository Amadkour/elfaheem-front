// QA flow F07 round 2: a package by agreement after the request. The student's status block once accepted (the
// agreed place, no address, no "the address appears after acceptance"), the teacher's request card (name + phone with
// call / copy, no address line, the agreed chip), the package page's "agree with the teacher" box, and what the screens
// show when an older server row of an agreed package still carries an address. A failing test is a defect.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/packages_desk/booking_request_card.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart';
import 'package:flutter_education_app/features/teachers/booking/package_booking_sheet.dart';
import 'package:flutter_education_app/features/teachers/booking/package_booking_status.dart';
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';
import 'flow_F07_test.dart' show agreedJson, groupAgreed, indAgreedSlots;

BkPackage bkMine(Map<String, dynamic> offer, Map<String, dynamic> mine, {String? location}) {
  final j = agreedJson(7, offer, mine: mine);
  if (location != null) {
    j['location'] = location;
    (j['offer'] as Map<String, dynamic>)['place_address'] = location;
  }
  return BkPackage.fromJson(j);
}

const approvedMine = {
  'status': 'approved',
  'position': null,
  'hold_until': null,
  'expires_at': null,
  'over_capacity': false,
  'approved_at': '2026-12-20T10:00:00',
  'contact': {'name': 'سعد', 'phone': '0550000000'},
  'times': [
    {'day': 0, 'start': '16:00'},
    {'day': 2, 'start': '17:30'},
  ],
  'decline_reason': null,
  'by_parent': false,
  'series_id': null,
};

Map<String, dynamic> deskJson(String status) => {
      'enrollment_id': 31,
      'package_id': 7,
      'package_title': 'انفرادي بالاتفاق',
      'group_type': 'individual',
      'place': 'agreed',
      'mode': 'in_person',
      'time_mode': 'slots',
      'student': {'user_id': 5, 'name': 'سعد العتيبي', 'avatar_url': null},
      'status': status,
      'created_at': '2026-12-20T10:00:00',
      'updated_at': '2026-12-20T10:00:00',
      'requested_at': status == 'requested' ? '2026-12-20T10:00:00' : null,
      'can_accept': status == 'requested',
      'can_withdraw': status == 'approved',
      'times': [
        {'day': 0, 'start': '16:00'},
        {'day': 2, 'start': '17:30'},
      ],
      'by_parent': false,
      'contact': {'name': 'سعد العتيبي', 'phone': '+966 50 123 4567', 'address': null, 'landmark': null, 'notes': null},
      'amount_paid': 0,
      'currency': 'SAR',
    };

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() => AppConfig.lang = 'ar');

  testWidgets('student, accepted: the status block names the agreed place, no address and no "address after" line', (t) async {
    final p = bkMine(indAgreedSlots, approvedMine);
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: PackageBookingStatus(package: p)), scale: 1));
    await t.pump();
    expect(find.byKey(const ValueKey('pkb.status.approved')), findsOneWidget);
    final place = t.widget<Text>(find.byKey(const ValueKey('pkb.status.place')));
    expect(place.data, 'pkb_place_agreed'.tr);
    expect(find.byKey(const ValueKey('pkb.status.hidden')), findsNothing);
    expect(find.byKey(const ValueKey('pkb.status.times')), findsOneWidget);
  });

  testWidgets('student, accepted: an agreed row that still carries an address (older server row) shows no address', (t) async {
    final p = bkMine(groupAgreed, approvedMine, location: 'عنوان قديم مكتوب');
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: PackageBookingStatus(package: p)), scale: 1));
    await t.pump();
    final place = t.widget<Text>(find.byKey(const ValueKey('pkb.status.place')));
    expect(place.data, isNot(contains('عنوان قديم مكتوب')), reason: 'no place is fixed, so no address is shown: "${place.data}"');
  });

  test('the package page offers "agree with the teacher" for both agreed shapes', () {
    for (final o in [groupAgreed, indAgreedSlots]) {
      final p = bkMine(o, approvedMine);
      expect(bkContactAgrees(p, schedule: o == groupAgreed), isTrue, reason: '$o');
    }
  });

  testWidgets('teacher, a request: the card shows name + phone (call, copy), no address, the agreed chip, Accept / Decline', (t) async {
    final b = PkdBooking.fromJson(deskJson('requested'));
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: BookingRequestCard(booking: b, onAccept: () {}, onDecline: () {})), scale: 1));
    await t.pump();
    expect(find.text('سعد العتيبي'), findsWidgets);
    expect(find.byKey(const ValueKey('seat_contact.call')), findsOneWidget);
    expect(find.byKey(const ValueKey('seat_contact.copy_phone')), findsOneWidget);
    expect(find.byKey(const ValueKey('seat_contact.maps')), findsNothing, reason: 'no address for an agreed place');
    expect(find.text('pkd_place_agreed'.tr), findsOneWidget);
  });

  testWidgets('teacher, accepted: the contact stays on the card (the teacher calls the student to agree the place)', (t) async {
    final b = PkdBooking.fromJson(deskJson('approved'));
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: BookingRequestCard(booking: b, onWithdraw: () {})), scale: 1));
    await t.pump();
    expect(find.byKey(const ValueKey('seat_contact.call')), findsOneWidget);
  });

  testWidgets('no overflow: the status block and the request card, both agreed shapes', (t) async {
    for (final o in [groupAgreed, indAgreedSlots]) {
      final p = bkMine(o, approvedMine);
      await expectNoLayoutErrors(t, () => SingleChildScrollView(child: PackageBookingStatus(package: p)));
    }
    for (final s in ['requested', 'approved', 'active']) {
      final b = PkdBooking.fromJson(deskJson(s));
      await expectNoLayoutErrors(t, () => SingleChildScrollView(child: BookingRequestCard(booking: b, onAccept: () {}, onDecline: () {}, onWithdraw: () {})));
    }
  });
}
