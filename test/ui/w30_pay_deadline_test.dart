// One deadline at a time on a booking that waits for its payment (D-3142): the acceptance's end while nothing is held,
// the hold's end (and that the teacher's yes outlives it) once the pay page took the seat; and «المعلم وافق» is never
// said of a package that books directly.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/features/parent/pay/pa_package_card.dart';
import 'package:flutter_education_app/features/parent/pay/pa_packages_api.dart';
import 'package:flutter_education_app/features/teachers/booking/my_bookings_section.dart';
import 'package:flutter_education_app/features/teachers/booking/package_booking_sheet.dart' show bkPayNote;
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart' show PackageView;
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';
import 'package_booking_test.dart' show bk;

final _hold = DateTime.utc(2030, 1, 1, 17, 35), _yes = DateTime.utc(2030, 1, 3, 17, 4);

/// The server's row: [yes] = a teacher accepted it.
PaChildBooking _b(int id, String status, {bool yes = false}) => PaChildBooking.fromJson({
      'enrollment_id': id, 'status': status,
      'approved_at': yes ? '2029-12-31T17:04:00' : null,
      'pay_by': status == 'approved' ? '2030-01-03T17:04:00' : null,
      'hold_until': status == 'approved' ? null : '2030-01-01T17:35:00',
      'approval_until': status == 'pending_payment' && yes ? '2030-01-03T17:04:00' : null,
      'package': {'id': id, 'title': 'مجموعة المراجعة النهائية - السبت والاثنين والأربعاء', 'mode': 'live', 'group_type': 'group', 'final_price': 450, 'currency': 'SAR'},
      'course': {'id': 9, 'name_ar': 'الرياضيات للصف الثالث المتوسط', 'name_en': 'Mathematics, grade nine'},
      'teacher': {'user_id': 4, 'name': 'فهد بن عبدالله القحطاني'},
      'price_due': 450, 'payable': true, 'can_pay': true, 'can_cancel': true, //
    });

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() => AppConfig.lang = 'ar');

  test('one line, true for each state', () {
    expect(_b(1, 'approved', yes: true).payDeadlineText, 'ادفع قبل ${AppTime.dateTime(_yes)}، وإلا تنتهي الموافقة');
    expect(_b(2, 'pending_payment', yes: true).payDeadlineText, 'المقعد محجوز إلى ${AppTime.time(_hold)}، وموافقة المعلم سارية إلى ${AppTime.dateTime(_yes)}');
    expect(_b(3, 'pending_payment').payDeadlineText, 'ادفع قبل ${AppTime.dateTime(_hold)} وإلا ينفك المقعد');
    expect(_b(4, 'offered').payDeadlineText, 'ادفع قبل ${AppTime.dateTime(_hold)} وإلا ينفك المقعد');
    expect(_b(5, 'active').payDeadlineText, isNull);
  });

  testWidgets('a directly booked seat is held, not accepted by a teacher', (t) async {
    t.view.physicalSize = const Size(390, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: MyBookingsSection(items: [_b(3, 'pending_payment')], onPay: (_) {})), scale: 1));
    expect(find.text('مقعدك محجوز، باقي الدفع'), findsOneWidget);
    expect(find.textContaining('المعلم وافق'), findsNothing);
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: MyBookingsSection(items: [_b(1, 'approved', yes: true)], onPay: (_) {})), scale: 1));
    expect(find.text('المعلم وافق، باقي الدفع'), findsOneWidget);
  });

  test('the confirm step and the held box name the acceptance only when there is one', () {
    BkPackage p(Map<String, dynamic> mine) => bk(1, 'group_center', mine: mine);
    expect(bkPayNote(p({'status': 'approved', 'pay_by': '2030-01-03T17:04:00'})), contains(AppTime.dateTime(_yes)));
    expect(bkPayNote(bk(1, 'group_center')), 'pkb_pay_note'.tr);
  });

  testWidgets('the held package page: the countdown, and what stays when it ends', (t) async {
    t.view.physicalSize = const Size(390, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Future<void> page(Map<String, dynamic> mine) async {
      final p = bk(2, 'group_center', mine: {'status': 'pending_payment', 'price_due': 380, ...mine});
      await t.pumpWidget(layoutHost(PackageView(package: p.package, booking: p, onJoin: () {}), scale: 1));
      await t.pump(const Duration(seconds: 1));
    }

    await page({'approval_until': '2030-01-03T17:04:00'});
    expect(find.textContaining('موافقة المعلم سارية إلى ${AppTime.dateTime(_yes)}'), findsOneWidget);
    await page({});
    expect(find.text('u6_hold_body'.tr), findsOneWidget);
    expect(find.textContaining('موافقة المعلم'), findsNothing);
  });

  testWidgets('no overflow in both lists', (t) async {
    final all = [_b(1, 'approved', yes: true), _b(2, 'pending_payment', yes: true), _b(3, 'pending_payment'), _b(4, 'offered')];
    await expectNoLayoutErrors(t, () => SingleChildScrollView(child: MyBookingsSection(items: all, onPay: (_) {}, onCancel: (_) {})));
    await expectNoLayoutErrors(t, () => ListView(children: [for (final b in all) PaPackageCard(booking: b, onPay: () async {}, onCancel: () async {})]));
  });
}
