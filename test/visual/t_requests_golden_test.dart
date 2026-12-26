// VISUAL review renders of the teacher's booking-request pieces (fx1228/t-requests), compared by eye; NOT a CI suite:
//
//   flutter test test/visual/t_requests_golden_test.dart --update-goldens
//
// → test/visual/goldens/treq_<scene>_<width>_ar_<light|dark>.png at 320 and 390 wide.
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/packages_desk/booking_accept_times_sheet.dart';
import 'package:flutter_education_app/features/courses/packages_desk/booking_request_card.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart';
import 'package:flutter_education_app/features/courses/seats/seat_inbox.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart' show PackageRosterList;
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'redesign/kit_golden_harness.dart';

Map<String, dynamic> _b(int id, String status, [Map<String, dynamic> extra = const {}]) => {
      'enrollment_id': id,
      'package_id': 11,
      'package_title': 'رياضيات ثالث متوسط - حصتين بالأسبوع',
      'group_type': 'individual',
      'place': 'home',
      'time_mode': 'agreed',
      'student': {'user_id': 100 + id, 'name': 'عبدالعزيز بن فهد القحطاني'},
      'status': status,
      'created_at': '2026-12-24T09:00:00',
      'requested_at': '2026-12-24T09:00:00',
      'times': [
        {'day': 6, 'start': '16:00'},
        {'day': 2, 'start': '19:30'},
      ],
      'contact': {'name': 'فهد القحطاني', 'phone': '+966551234567', 'address': 'حي الملقا، شارع أنس بن مالك، فيلا ١٢', 'landmark': 'جنب جامع الراجحي'},
      ...extra,
    };

final _now = DateTime.utc(2026, 12, 24, 12);

void main() {
  late StorageService storage;
  setUp(() async => storage = await kitGoldenSetUp());

  Future<void> render(WidgetTester t, String name, Widget Function() build) => kitRender(t, 'treq_$name', build,
      storage: storage, sizes: const [Size(320, 640), Size(390, 844)], langs: const ['ar']);

  Widget list(List<Widget> children) => ListView(padding: const EdgeInsets.all(AppSpace.md), children: [
        for (final w in children) ...[w, const SizedBox(height: AppSpace.sm)],
      ]);

  testWidgets('booking cards', (t) => render(
      t,
      'cards',
      () => list([
            BookingRequestCard(booking: PkdBooking.fromJson(_b(1, 'requested', {'by_parent': true, 'parent_name': 'فهد القحطاني'})), now: _now, onAccept: () {}, onDecline: () {}, onChat: () {}),
            BookingRequestCard(booking: PkdBooking.fromJson(_b(2, 'requested', {'clashes': true})), now: _now, onAccept: () {}, onDecline: () {}, acceptBlocked: 'full'),
            BookingRequestCard(booking: PkdBooking.fromJson(_b(3, 'approved', {'approved_at': '2026-12-24T10:00:00'})), now: _now, onWithdraw: () {}, onChat: () {}),
            BookingRequestCard(booking: PkdBooking.fromJson(_b(4, 'active', {'amount_paid': 400, 'paid_at': '2026-12-24T11:00:00'})), now: _now),
            BookingRequestCard(booking: PkdBooking.fromJson(_b(5, 'declined', {'decline_reason': 'الموعد ما يناسبني هالفصل'})), now: _now),
            BookingRequestCard(booking: PkdBooking.fromJson(_b(6, 'requested', {'group_type': 'group', 'place': 'center', 'times': [], 'contact': null})), now: _now, onAccept: () {}, onDecline: () {}),
          ])));

  testWidgets('seat rows', (t) => render(
      t,
      'seats',
      () => list([
            SeatCourseSeats(
                course: SeatCourse.fromJson({
              'id': 4,
              'name_ar': 'تأسيس الرياضيات للمرحلة المتوسطة',
              'modes': [
                {'mode': 'online', 'capacity': 10, 'accepted': 4, 'paid': 3, 'left': 6, 'pending': 2, 'full': false},
                {'mode': 'in_person', 'capacity': 5, 'accepted': 5, 'paid': 5, 'left': 0, 'pending': 1, 'full': true},
              ],
            })),
            SeatRequestRow(
                request: SeatRequest.fromJson({
                  'id': 1,
                  'course_id': 4,
                  'mode': 'home',
                  'status': 'pending',
                  'note': 'أبي أركز على الكسور والجبر قبل الاختبارات',
                  'created_at': '2026-12-24T09:00:00',
                  'course_name_ar': 'تأسيس الرياضيات للمرحلة المتوسطة',
                  'student': {'id': 9, 'name': 'عبدالعزيز بن فهد القحطاني'},
                  'contact': {'name': 'فهد القحطاني', 'phone': '+966551234567', 'address': 'حي الملقا، شارع أنس بن مالك'},
                }),
                now: _now,
                onAccept: () {},
                onDecline: () {},
                onRelease: () {}),
            SeatRequestRow(
                request: SeatRequest.fromJson({
                  'id': 2,
                  'course_id': 4,
                  'mode': 'online',
                  'status': 'accepted',
                  'created_at': '2026-12-23T09:00:00',
                  'course_name_ar': 'تأسيس الرياضيات',
                  'student': {'id': 10, 'name': 'نورة العتيبي', 'phone': '+966501112233'},
                }),
                now: _now,
                onAccept: () {},
                onDecline: () {},
                onRelease: () {}),
          ])));

  testWidgets('reason sheet', (t) => render(t, 'reason',
      () => SingleChildScrollView(child: SeatReasonBody(title: 'pkd_decline_title'.tr, confirmLabel: 'pkd_decline'.tr, studentName: 'عبدالعزيز القحطاني'))));

  testWidgets('accept times', (t) => render(
      t,
      'times',
      () => SingleChildScrollView(
            child: BookingAcceptTimesSheet(
              studentName: 'عبدالعزيز القحطاني',
              times: const [PkdTime(6, '16:00'), PkdTime(2, '19:30')],
              timeMode: 'agreed',
              clashWarning: 'هالمواعيد تتعارض مع حجز طالب ثاني',
              clashTimes: const [PkdTime(2, '19:30')],
              onSubmit: (_) async => null,
            ),
          )));

  testWidgets('roster', (t) => render(
      t,
      'roster',
      () => list([
            PackageRosterList(
              load: () async => [
                PackageRosterRow.fromJson({
                  'id': 1,
                  'student': {'user_id': 9, 'name': 'عبدالعزيز بن فهد القحطاني'},
                  'status': 'requested',
                  'contact': {'name': 'فهد القحطاني', 'phone': '+966551234567', 'address': 'حي الملقا، شارع أنس بن مالك'},
                }, place: 'home'),
                PackageRosterRow.fromJson({'id': 2, 'student': {'user_id': 10, 'name': 'نورة العتيبي'}, 'status': 'active'}),
                PackageRosterRow.fromJson({'id': 3, 'student': {'user_id': 11, 'name': 'سلطان الدوسري'}, 'status': 'waitlisted', 'position': 2}),
              ],
              onDecide: (_, _, _) async {},
            ),
          ])));
}
