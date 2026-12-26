// «حجوزاتي» (D-3125): the booking that waits for the student is on My teachers in every state, with one next step; the
// course card says it instead of the price; the parent's count per child.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/attention/attention_service.dart' show AttentionItem;
import 'package:flutter_education_app/features/courses/course_row.dart' show courseMyBookingLabel, coursePackagesFooter;
import 'package:flutter_education_app/features/home/student/models.dart' show CourseModel;
import 'package:flutter_education_app/features/parent/pa_child_pages.dart' show paToPayOf;
import 'package:flutter_education_app/features/teachers/booking/my_bookings_section.dart';
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart' show MyTeachersView;
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

Map<String, dynamic> _row(int id, String status, {bool payable = true, String? blocked, double due = 1234.5}) => {
      'enrollment_id': id,
      'status': status,
      'pay_by': status == 'approved' ? '2027-01-10T14:00:00' : null,
      'hold_until': status == 'pending_payment' || status == 'offered' ? '2027-01-10T14:00:00' : null,
      'position': status == 'waitlisted' ? 3 : null,
      'package': {'id': id, 'title': 'الرياضيات للصف الثالث المتوسط مع المراجعة النهائية وحل نماذج الاختبارات', 'mode': 'live', 'price': 1500, 'final_price': 1300, 'currency': 'SAR'},
      'course': {'id': 9, 'name_ar': 'الرياضيات للثالث المتوسط، الفصل الدراسي الثاني', 'name_en': 'Mathematics, grade nine, second term'},
      'teacher': {'user_id': 4, 'name': 'الأستاذ فهد بن عبدالرحمن القحطاني'},
      'price_due': const {'approved', 'pending_payment', 'offered'}.contains(status) ? due : null,
      'payable': const {'approved', 'pending_payment', 'offered'}.contains(status) && payable,
      'pay_blocked': blocked,
      'can_pay': payable && due > 0,
      'can_cancel': status != 'refund_due',
    };

final _all = [
  _row(1, 'approved'),
  _row(2, 'pending_payment'),
  _row(3, 'offered'),
  _row(4, 'approved', due: 0),
  _row(5, 'approved', payable: false, blocked: 'full'),
  _row(6, 'requested'),
  _row(7, 'waitlisted'),
  _row(8, 'refund_due'),
];

CourseModel _course(String? mine) => CourseModel.fromJson({
      'id': 1, 'name_ar': 'أ', 'name_en': 'A', 'type': 'live', 'is_enrolled': false, 'is_published': true, 'fees': 300, 'final_price': 300, 'currency': 'SAR',
      'sells_by_package': true, 'booking_state': 'open', 'my_booking': mine, //
    });

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() => AppConfig.lang = 'ar');

  test('one next step per state', () {
    expect([for (final b in myBookingsFromJson({'items': _all})) myBookingStep(b)], const [
      MyBookingStep.pay, MyBookingStep.pay, MyBookingStep.pay, MyBookingStep.confirm, MyBookingStep.blocked, //
      MyBookingStep.waitTeacher, MyBookingStep.waitSeat, MyBookingStep.refund,
    ]);
    expect(myBookingsFromJson(null), isEmpty);
  });

  testWidgets('the section in every state, and a list that failed beside it', (tester) async {
    final items = myBookingsFromJson({'items': _all});
    await expectNoLayoutErrors(
        tester, () => MyTeachersView(items: const [], bookings: items, onBooking: (_) {}, onPayBooking: (_) {}, onCancelBooking: (_) {}, onBrowse: () {}));
    await expectNoLayoutErrors(tester, () => MyTeachersView(items: const [], bookings: items.take(1).toList(), error: 'x' * 90, onRetry: () {}));
    await expectNoLayoutErrors(tester, () => MyTeachersView(items: const [], bookingsError: 'x' * 90, onRetry: () {}));
  });

  testWidgets('pay is a button, waiting is words, cancel is in the menu', (tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final paid = <int>[], cancelled = <int>[];
    await tester.pumpWidget(layoutHost(SingleChildScrollView(
      child: MyBookingsSection(
        items: myBookingsFromJson({'items': [_all[0], _all[5]]}),
        onPay: (b) => paid.add(b.enrollmentId),
        onCancel: (b) => cancelled.add(b.enrollmentId),
      ),
    )));
    await tester.pumpAndSettle();
    expect(find.text('حجوزاتي'), findsOneWidget);
    expect(find.text('ادفع الحين'), findsOneWidget);
    expect(find.text('بانتظار المعلم'), findsOneWidget);
    expect(find.byKey(const ValueKey('mbk.6.go')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('mbk.1.go')));
    expect(paid, [1]);
    expect(find.byKey(const ValueKey('mbk.6.cancel')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('mbk.6.menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('mbk.6.cancel')));
    await tester.pumpAndSettle();
    expect(cancelled, [6]);
  });

  test('a course I booked says my next step, not the price', () {
    expect(coursePackagesFooter(_course('to_pay')).price, 'ادفع الحين');
    expect(coursePackagesFooter(_course('to_pay')).muted, isFalse);
    expect(coursePackagesFooter(_course('requested')).price, 'بانتظار المعلم');
    expect(coursePackagesFooter(_course('requested')).muted, isTrue);
    expect(coursePackagesFooter(_course('waitlisted')).price, 'في قائمة الانتظار');
    expect(coursePackagesFooter(_course(null)).price, startsWith('من '));
    expect(courseMyBookingLabel(_course('something_new')), isNull);
  });

  test("the parent's count is per child", () {
    final items = [AttentionItem({'key': 'packages:to_pay', 'tab': 'packages.to_pay', 'count': 3, 'counts_by_child': {'7': 2, '9': 1}})];
    expect((paToPayOf(items, 7), paToPayOf(items, 9), paToPayOf(items, 1)), (2, 1, 0));
  });
}
