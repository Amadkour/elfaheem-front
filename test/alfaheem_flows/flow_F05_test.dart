// QA flow F05 (round 2): individual at the centre, the teacher's available times (slots), two students. The REAL
// server payloads of tests/alfaheem_flows/flow_F05.py (back, F05_DUMP=<dir>) read by the student's booking sheet, the
// teacher's bookings list and the parent's child page: A holds Mon 16:00 + Wed 16:00 and paid; B sees 3 free times,
// cannot pick A's, a stale post (409 time_taken, the server's own body) sends B back to the picker, and 1 or 3 times
// never go out. Plain values; the picker over B's real offer at every screen size.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart';
import 'package:flutter_education_app/features/parent/pay/pa_packages_api.dart';
import 'package:flutter_education_app/features/teachers/booking/package_booking_sheet.dart';
import 'package:flutter_education_app/features/teachers/booking/package_booking_status.dart';
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_education_app/features/teachers/booking/package_times_picker.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

const _bView = r'''{"id": 1, "teacher_id": 1, "teacher": {"user_id": 1, "name": "أ. خالد", "avatar_url": null, "gender": "male"}, "subject": null, "title": "تجويد فردي بالمركز", "description": null, "goal": null, "level": "all", "delivery": "offline", "location": null, "sessions_count": 8, "session_minutes": 60, "schedule": null, "series_id": null, "start_date": "2026-12-25", "max_students": 3, "overbook": "none", "overbook_limit": null, "price": 200.0, "currency": "EGP", "discount_percent": null, "final_price": 200.0, "status": "published", "seats_taken": null, "waitlist_count": null, "full": false, "seats_left": 1, "my_enrollment": null, "retry_payment": false, "created_at": "2026-12-25T17:05:18.811308", "ended_booking": null, "area": null, "area_id": null, "arrange_with_student": false, "show_phone": false, "hold_policy": null, "cover_url": null, "duration_weeks": null, "outline": [], "review_status": null, "review_reason": null, "review_submitted_at": null, "review_decided_at": null, "approved": true, "has_pending_changes": false, "pending_changes": null, "paused_by_admin": false, "course_id": 1, "course": {"id": 1, "name_ar": "التجويد", "name_en": "التجويد", "subject": null, "subject_ar": null, "subject_en": null, "booking_closed": false, "is_published": true}, "mode": "in_person", "place": "center", "seats_total": 3, "state": "open", "is_open": true, "course_closed": false, "deletable": null, "subject_ar": null, "subject_en": null, "offer": {"group_type": "individual", "place": "center", "place_address": null, "place_address_hidden": true, "area": null, "time_mode": "slots", "weekly_sessions": 2, "time_slots": [{"day": 0, "start": "16:00", "taken": true}, {"day": 1, "start": "17:00", "taken": false}, {"day": 2, "start": "16:00", "taken": true}, {"day": 3, "start": "18:30", "taken": false}, {"day": 5, "start": "10:00", "taken": false}], "slots_free": 3, "approval": "auto", "approval_stored": null, "contact": null, "locked": null, "bookable": true, "bookable_reason": null, "tz": "Africa/Cairo"}, "needs_contact": false, "needs_approval": false}''';
const _aView = r'''{"id": 1, "teacher_id": 1, "teacher": {"user_id": 1, "name": "أ. خالد", "avatar_url": null, "gender": "male"}, "subject": null, "title": "تجويد فردي بالمركز", "description": null, "goal": null, "level": "all", "delivery": "offline", "location": "مركز النور، شارع الأمير سلطان، جدة", "sessions_count": 8, "session_minutes": 60, "schedule": null, "series_id": null, "start_date": "2026-12-25", "max_students": 3, "overbook": "none", "overbook_limit": null, "price": 200.0, "currency": "EGP", "discount_percent": null, "final_price": 200.0, "status": "published", "seats_taken": null, "waitlist_count": null, "full": false, "seats_left": 1, "my_enrollment": {"status": "active", "position": null, "hold_until": null, "expires_at": null, "over_capacity": false, "times": [{"day": 0, "start": "16:00"}, {"day": 2, "start": "16:00"}], "decline_reason": null, "by_parent": false, "series_id": 1, "times_changed": false, "pay_by": null, "price_due": 200.0}, "retry_payment": false, "created_at": "2026-12-25T17:05:18.811308", "ended_booking": null, "area": null, "area_id": null, "arrange_with_student": false, "show_phone": false, "hold_policy": null, "cover_url": null, "duration_weeks": null, "outline": [], "review_status": null, "review_reason": null, "review_submitted_at": null, "review_decided_at": null, "approved": true, "has_pending_changes": false, "pending_changes": null, "paused_by_admin": false, "course_id": 1, "course": {"id": 1, "name_ar": "التجويد", "name_en": "التجويد", "subject": null, "subject_ar": null, "subject_en": null, "booking_closed": false, "is_published": true}, "mode": "in_person", "place": "center", "seats_total": 3, "state": "open", "is_open": true, "course_closed": false, "deletable": null, "subject_ar": null, "subject_en": null, "offer": {"group_type": "individual", "place": "center", "place_address": "مركز النور، شارع الأمير سلطان، جدة", "place_address_hidden": false, "area": null, "time_mode": "slots", "weekly_sessions": 2, "time_slots": [{"day": 0, "start": "16:00", "taken": true}, {"day": 1, "start": "17:00", "taken": false}, {"day": 2, "start": "16:00", "taken": true}, {"day": 3, "start": "18:30", "taken": false}, {"day": 5, "start": "10:00", "taken": false}], "slots_free": 3, "approval": "auto", "approval_stored": null, "contact": null, "locked": null, "bookable": true, "bookable_reason": null, "tz": "Africa/Cairo"}, "needs_contact": false, "needs_approval": false}''';
const _bookings = r'''{"items": [{"enrollment_id": 1, "package_id": 1, "package_title": "تجويد فردي بالمركز", "group_type": "individual", "place": "center", "mode": "in_person", "student": {"user_id": 2, "name": "f05_a", "avatar_url": null}, "status": "active", "created_at": "2026-12-25T17:05:19.032885", "updated_at": "2026-12-25T17:05:19.291333", "requested_at": null, "position": null, "can_withdraw": false, "can_accept": false, "approved_at": null, "paid_at": "2026-12-25T17:05:19.129561", "hold_until": null, "times": [{"day": 0, "start": "16:00"}, {"day": 2, "start": "16:00"}], "decline_reason": null, "by_parent": false, "parent_name": null, "contact": null, "amount_paid": 200.0, "currency": "EGP"}], "total": 1, "counts": {"requested": 0, "approved": 0, "pending_payment": 0, "offered": 0, "active": 1, "waitlisted": 0, "declined": 0, "cancelled": 0, "expired": 0, "refund_due": 0}}''';
const _parentChild = r'''{"child": {"id": 2, "name": "f05_a"}, "items": [{"enrollment_id": 1, "status": "active", "created_at": "2026-12-25T17:05:19.032885", "updated_at": "2026-12-25T17:05:19.291333", "approved_at": null, "paid_at": "2026-12-25T17:05:19.129561", "hold_until": null, "times": [{"day": 0, "start": "16:00"}, {"day": 2, "start": "16:00"}], "decline_reason": null, "by_parent": false, "booked_by_me": false, "booked_by_name": null, "position": null, "pay_by": null, "contact": null, "package": {"id": 1, "title": "تجويد فردي بالمركز", "mode": "in_person", "place": "center", "group_type": "individual", "time_mode": "slots", "weekly_sessions": 2, "sessions_count": 8, "session_minutes": 60, "schedule": null, "start_date": "2026-12-25", "price": 200.0, "final_price": 200.0, "currency": "EGP", "area": null, "place_address": "مركز النور، شارع الأمير سلطان، جدة", "place_address_hidden": false}, "course": {"id": 1, "name_ar": "التجويد", "name_en": "التجويد"}, "teacher": {"user_id": 1, "name": "أ. خالد", "avatar_url": null}, "can_pay": false, "can_confirm": false, "can_cancel": true, "next_session": "2026-12-28T14:00:00"}], "total": 1}''';

Map<String, dynamic> _j(String s) => jsonDecode(s) as Map<String, dynamic>;

/// The same package as B saw it BEFORE A's booking (a stale page): every time free.
Map<String, dynamic> _stale() {
  final m = _j(_bView);
  final o = Map<String, dynamic>.from(m['offer'] as Map);
  o['time_slots'] = [for (final s in o['time_slots'] as List) {...(s as Map), 'taken': false}];
  o['slots_free'] = 5;
  return {...m, 'offer': o, 'seats_left': 3};
}

final mon = bkTime(0, '16:00'), tue = bkTime(1, '17:00'), wed = bkTime(2, '16:00'), thu = bkTime(3, '18:30'), sat = bkTime(5, '10:00');

void main() {
  setUp(() => AppConfig.lang = 'ar');

  test('B reads the real offer: A\'s two times taken, three free, one seat (3 free // 2 a week)', () {
    final p = BkPackage.fromJson(_j(_bView));
    final o = p.offer!;
    expect(o.picksSlots, isTrue);
    expect(o.timesNeeded, 2);
    expect(o.freeTimes, [tue, thu, sat]);
    expect(o.slotsFree, 3);
    expect(p.approves, isFalse, reason: 'approval OFF: B books directly');
    expect(bkStepsFor(p), [BkStep.times, BkStep.confirm], reason: 'a centre package with approval off asks no details');
  });

  testWidgets('B cannot pick A\'s times on the picker', (t) async {
    final o = BkPackage.fromJson(_j(_bView)).offer!;
    var picked = <PackageTime?>[];
    await t.pumpWidget(layoutHost(StatefulBuilder(
        builder: (context, set) => PackageTimesPicker(offer: o, times: picked, onChanged: (v) => set(() => picked = v))), scale: 1));
    await t.tap(find.byKey(const ValueKey('pkb.slot.0@16:00')), warnIfMissed: false);
    await t.pump();
    expect(picked, isEmpty, reason: 'Mon 16:00 is A\'s');
    await t.tap(find.byKey(const ValueKey('pkb.slot.1@17:00')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('pkb.slot.5@10:00')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('pkb.slot.3@18:30')));
    await t.pump();
    expect(picked, [tue, sat], reason: 'no third time');
  });

  test('1 or 3 times never go out; a stale post (the server\'s 409 body) sends B back to pick again', () async {
    var calls = 0;
    BkBookingChoice? sent;
    final k = PackageBookingController(BkPackage.fromJson(_stale()), enroll: (c) async {
      calls++;
      if (calls == 1) {
        // the body flow_F05.py §3 asserts: 409 {detail: {code: time_taken, taken: [Mon 16:00]}}
        throw ApiException(statusCode: 409, message: 'x', code: 'time_taken', body: {
          'detail': {
            'code': 'time_taken',
            'message': 'حجز غيرك هذا الموعد للتو: اختر موعداً آخر',
            'taken': [
              {'day': 0, 'start': '16:00'},
            ],
          },
        });
      }
      sent = c;
      return PackageEnrollResult.fromJson({'status': 'pending_payment', 'checkout': {'url': 'https://pay.example/x'}});
    }, reload: () async => BkPackage.fromJson(_j(_bView)));
    expect(k.step, BkStep.times);
    k.setTimes([tue]);
    expect(await k.next(), isNull);
    expect(k.step, BkStep.times, reason: '1 time: stays');
    expect(k.error, bkPickCountText(2));
    k.setTimes([mon, tue]);
    await k.next();
    expect(k.step, BkStep.confirm);
    expect(await k.next(), isNull);
    expect(calls, 1);
    expect(k.step, BkStep.times, reason: 'back on the picker');
    expect(k.error, 'pkb_err_time_taken'.tr);
    expect(k.times, [tue], reason: 'the lost time dropped, the other kept');
    expect(bkHasTime(k.refused, mon) && bkHasTime(k.refused, wed), isTrue, reason: 'the reload marks both of A\'s');
    expect(k.package.offer!.freeTimes, [tue, thu, sat]);
    k.setTimes([tue, wed]);
    expect(k.problem, isNotNull, reason: 'a taken time is refused on the device too');
    k.setTimes([tue, sat]);
    await k.next();
    expect(await k.next(), isNotNull);
    expect(sent!.times, [tue, sat]);
    k.dispose();
  });

  testWidgets('A sees his two weekly times and the address; the teacher and the parent read the same times', (t) async {
    final a = BkPackage.fromJson(_j(_aView));
    expect(a.mine!.times, [mon, wed]);
    expect(a.package.myEnrollment!.status, 'active');
    await t.pumpWidget(layoutHost(PackageBookingStatus(package: a), scale: 1));
    expect(find.byKey(const ValueKey('pkb.status.times')), findsOneWidget);
    expect(find.byKey(const ValueKey('pkb.status.hidden')), findsNothing, reason: 'active: the address is his');
    final tb = PkdBookingsPage.fromJson(_j(_bookings)).items.firstWhere((x) => x.status == 'active');
    expect([for (final x in tb.times) (x.day, x.start)], [(0, '16:00'), (2, '16:00')]);
    final kid = PaChildBookings.fromJson(_j(_parentChild)).items.single;
    expect(kid.status, 'active');
    expect([for (final x in kid.times) x.label], [for (final x in a.mine!.times) bkTimeLabel(x)],
        reason: 'the parent reads the same times, in the same words, as A');
    expect(kid.canPay, isFalse);
  });

  testWidgets('no overflow: B\'s real picker and A\'s real status', (t) async {
    final o = BkPackage.fromJson(_j(_bView)).offer!;
    await expectNoLayoutErrors(
        t,
        () => SingleChildScrollView(
              child: Column(children: [
                PackageTimesPicker(offer: o, times: [tue], refused: [mon], onChanged: (_) {}),
                PackageBookingStatus(package: BkPackage.fromJson(_j(_aView))),
              ]),
            ));
  });
}
