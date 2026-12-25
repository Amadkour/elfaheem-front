// QA flow F02 (fx1226/int): a group package at the centre, auto accept, paid. The views are the REAL server answers
// of the back's tests/alfaheem_flows/flow_F02.py at each step (test/fixtures/flows/f02_views.json): before booking,
// the seat held for the payment, and paid. Checks what the student's course card, the booking sheet's steps and the
// package page's status block draw from them, and that none of them overflows.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/course_space/course_packages_section.dart';
import 'package:flutter_education_app/features/teachers/booking/package_booking_sheet.dart';
import 'package:flutter_education_app/features/teachers/booking/package_booking_status.dart';
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _edited = 'حي الروضة، شارع الأمير سلطان، مبنى 12، الدور الثاني، جدة';

Map<String, dynamic> _views() =>
    jsonDecode(File('test/fixtures/flows/f02_views.json').readAsStringSync()) as Map<String, dynamic>;

BkPackage _view(String name) => BkPackage.fromJson(_views()[name]);

Future<void> _pumpCard(WidgetTester t, BkPackage p) => t.pumpWidget(layoutHost(
    SingleChildScrollView(child: CoursePackageCard(package: p.package, booking: p, onBook: () {})),
    scale: 1));

void main() {
  // the product's words (pkb_ keys, F10): the cards and the package page read them
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() => AppConfig.lang = 'en');

  testWidgets('before booking: Book, group at the centre, 3 seats left, no address', (t) async {
    for (final name in ['visitor_list_item', 'student_before']) {
      final p = _view(name);
      expect(p.offer!.placeAddress, isNull, reason: name);
      expect(p.offer!.placeAddressHidden, isTrue, reason: name);
      expect(p.approves, isFalse, reason: 'approval is off');
      expect(bkStepsFor(p), [BkStep.confirm], reason: 'no times and no details are asked');
      final k = PackageBookingController(p);
      expect(k.primaryLabel, 'pkb_go_pay'.tr, reason: 'a paid direct booking goes to the payment');
      k.dispose();
      await _pumpCard(t, p);
      expect(find.byKey(ValueKey('course.package.book.${p.id}')), findsOneWidget, reason: name);
      expect(find.textContaining('pko_type_group'.tr), findsOneWidget);
      expect(find.textContaining('pko_place_center'.tr), findsOneWidget);
      expect(find.text('3 seats left'), findsOneWidget);
      expect(find.textContaining(_edited), findsNothing);
    }
  });

  testWidgets('seat held: continue to pay, the exact address, the hold in UTC', (t) async {
    final p = _view('student_holding');
    final raw = _views()['student_holding']['my_enrollment'] as Map<String, dynamic>;
    expect(p.package.myEnrollment!.status, 'pending_payment');
    final exp = p.package.myEnrollment!.expiresAt!;
    expect(exp.isUtc, isTrue);
    expect(exp, DateTime.parse('${raw['hold_until']}Z'), reason: 'naive server time read as UTC, not local');
    expect(bkStepsFor(p), [BkStep.confirm]);
    await _pumpCard(t, p);
    expect(find.byKey(ValueKey('course.package.hold.${p.id}')), findsOneWidget);
    expect(find.text('2 seats left'), findsOneWidget);
    await t.pumpWidget(layoutHost(PackageBookingStatus(package: p), scale: 1));
    expect(find.byKey(const ValueKey('pkb.status.pending_payment')), findsOneWidget);
    expect(find.textContaining(_edited), findsOneWidget, reason: 'the seat is held: the address is shown');
    expect(find.byKey(const ValueKey('pkb.status.hidden')), findsNothing);
  });

  testWidgets('paid: joined, view, the address stays, 2 seats left', (t) async {
    final p = _view('student_active');
    await _pumpCard(t, p);
    expect(find.byKey(ValueKey('course.package.open.${p.id}')), findsOneWidget);
    expect(find.text('Joined'), findsOneWidget);
    expect(find.text('2 seats left'), findsOneWidget);
    await t.pumpWidget(layoutHost(PackageBookingStatus(package: p), scale: 1));
    expect(find.byKey(const ValueKey('pkb.status.active')), findsOneWidget);
    expect(find.textContaining(_edited), findsOneWidget);
  });

  // Round 2 (QA F02): before booking the server hides the exact address and sends the area instead (D-2935,
  // offer.area = the teacher card's city here): the card names it next to «في المركز» (fixed in F1 round 2).
  testWidgets('before booking: the area stands in for the hidden address', (t) async {
    final p = _view('visitor_list_item');
    expect(p.offer!.areaNameAr, 'جدة', reason: 'the server sends the area');
    AppConfig.lang = 'ar';
    await _pumpCard(t, p);
    expect(find.textContaining('جدة'), findsOneWidget, reason: 'the card names the area of a hidden centre address');
  });

  testWidgets('no overflow: the card and the status at every step', (t) async {
    for (final name in ['visitor_list_item', 'student_holding', 'student_active']) {
      final p = _view(name);
      await expectNoLayoutErrors(
          t,
          () => SingleChildScrollView(
                child: Column(children: [
                  CoursePackageCard(package: p.package, booking: p, onBook: () {}),
                  PackageBookingStatus(package: p),
                ]),
              ));
    }
  });
}
