// Flow F18 round 2 (QA): the teacher's course page draws the numbers of a REAL desk answer.
//
// The payload below is GET /courses/{id}/packages/desk as fx1226/int answered it at the end of the back script
// tests/alfaheem_flows/flow_F18.py (6 packages: group centre, individual slots full, recorded, individual slots with
// 3 free times of 5 seats, a free big group, a full one-seat group). The stat strip must say the server's totals and
// every card's full / free seats must be the server's own words.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/packages_desk/course_packages_desk.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

const _desk = r'''{"course": {"id": 1, "name_ar": "رياضيات", "name_en": "رياضيات", "booking_closed": false, "state": "open", "sells_by_package": true}, "currency": "EGP", "totals": {"packages": 6, "open": 6, "bookings_open": 8, "requested": 1, "approved": 0, "pending_payment": 0, "offered": 1, "active": 6, "waitlisted": 0, "declined": 1, "cancelled": 1, "expired": 2, "refund_due": 0, "students": 5, "seats_total": 33, "seats_taken": 6, "seats_left": 22, "revenue_paid": 370.0}, "packages": [{"id": 1, "title": "مجموعة المركز", "state": "full", "is_open": true, "paused_by_admin": false, "status": "published", "mode": "in_person", "place": "center", "group_type": "group", "time_mode": "fixed", "weekly_sessions": 1, "sessions_count": 8, "session_minutes": 45, "price": 80.0, "final_price": 80.0, "currency": "EGP", "seats_total": 2, "seats_taken": 2, "seats_left": 0, "full": true, "slots_free": null, "counts": {"requested": 0, "approved": 0, "pending_payment": 0, "offered": 1, "active": 1, "waitlisted": 0, "declined": 0, "cancelled": 0, "expired": 1, "refund_due": 0}, "last_request_at": null}, {"id": 2, "title": "فردي بمواعيدي", "state": "full", "is_open": true, "paused_by_admin": false, "status": "published", "mode": "live", "place": null, "group_type": "individual", "time_mode": "slots", "weekly_sessions": 1, "sessions_count": 8, "session_minutes": 45, "price": 100.0, "final_price": 100.0, "currency": "EGP", "seats_total": 5, "seats_taken": 2, "seats_left": 0, "full": true, "slots_free": 0, "counts": {"requested": 0, "approved": 0, "pending_payment": 0, "offered": 0, "active": 2, "waitlisted": 0, "declined": 1, "cancelled": 1, "expired": 0, "refund_due": 0}, "last_request_at": null}, {"id": 3, "title": "مسجلة", "state": "open", "is_open": true, "paused_by_admin": false, "status": "published", "mode": "recorded", "place": null, "group_type": null, "time_mode": null, "weekly_sessions": null, "sessions_count": 8, "session_minutes": 45, "price": 50.0, "final_price": 50.0, "currency": "EGP", "seats_total": null, "seats_taken": 1, "seats_left": null, "full": false, "slots_free": null, "counts": {"requested": 0, "approved": 0, "pending_payment": 0, "offered": 0, "active": 1, "waitlisted": 0, "declined": 0, "cancelled": 0, "expired": 0, "refund_due": 0}, "last_request_at": null}, {"id": 4, "title": "فردي ٢", "state": "open", "is_open": true, "paused_by_admin": false, "status": "published", "mode": "live", "place": null, "group_type": "individual", "time_mode": "slots", "weekly_sessions": 1, "sessions_count": 8, "session_minutes": 45, "price": 120.0, "final_price": 120.0, "currency": "EGP", "seats_total": 5, "seats_taken": 0, "seats_left": 3, "full": false, "slots_free": 3, "counts": {"requested": 1, "approved": 0, "pending_payment": 0, "offered": 0, "active": 0, "waitlisted": 0, "declined": 0, "cancelled": 0, "expired": 1, "refund_due": 0}, "last_request_at": "2026-12-25T17:17:25.439395"}, {"id": 5, "title": "مجموعة كبيرة", "state": "open", "is_open": true, "paused_by_admin": false, "status": "published", "mode": "in_person", "place": "center", "group_type": "group", "time_mode": "fixed", "weekly_sessions": 1, "sessions_count": 8, "session_minutes": 45, "price": 0.0, "final_price": 0.0, "currency": "EGP", "seats_total": 20, "seats_taken": 1, "seats_left": 19, "full": false, "slots_free": null, "counts": {"requested": 0, "approved": 0, "pending_payment": 0, "offered": 0, "active": 1, "waitlisted": 0, "declined": 0, "cancelled": 0, "expired": 0, "refund_due": 0}, "last_request_at": null}, {"id": 6, "title": "مجموعة صغيرة", "state": "full", "is_open": true, "paused_by_admin": false, "status": "published", "mode": "live", "place": null, "group_type": "group", "time_mode": "fixed", "weekly_sessions": 1, "sessions_count": 8, "session_minutes": 45, "price": 40.0, "final_price": 40.0, "currency": "EGP", "seats_total": 1, "seats_taken": 1, "seats_left": 0, "full": true, "slots_free": null, "counts": {"requested": 0, "approved": 0, "pending_payment": 0, "offered": 0, "active": 1, "waitlisted": 0, "declined": 0, "cancelled": 0, "expired": 0, "refund_due": 0}, "last_request_at": null}]}''';

Map<String, dynamic> get _raw => (jsonDecode(_desk) as Map).cast<String, dynamic>();

void main() {
  setUp(() => AppConfig.lang = 'en');

  test('stat strip numbers = server totals = sum of the package rows', () {
    final d = PackagesDesk.fromJson(_raw);
    final t = _raw['totals'] as Map;
    expect(d.totals.counts.requested, t['requested']);
    // «قبلتهم وما دفعوا» is never mixed with «يدفعون الحين» (D-3032): the acceptances, plus those already at the checkout
    expect(d.totals.counts.acceptedUnpaid, (t['approved'] as int) + ((t['accepted_paying'] ?? 0) as int));
    expect(d.totals.counts.active, t['active']);
    expect(d.totals.seatsLeft, t['seats_left']);
    expect(d.totals.counts.open, t['bookings_open']);
    final sum = PkdTotals.sum(d.packages);
    for (final s in kPkdFilters) {
      expect(d.totals.counts.of(s), sum.counts.of(s), reason: 'totals.$s = sum of the rows');
    }
  });

  test('every card: full and free seats are the server\'s', () {
    final d = PackagesDesk.fromJson(_raw);
    final rows = [for (final m in _raw['packages'] as List) (m as Map).cast<String, dynamic>()];
    for (final (i, p) in d.packages.indexed) {
      expect(p.isFull, rows[i]['full'], reason: 'package ${p.id} full');
      if (rows[i]['seats_left'] != null) expect(p.seatsLeft, rows[i]['seats_left'], reason: 'package ${p.id} seats_left');
      expect(p.seatsTaken, rows[i]['seats_taken'], reason: 'package ${p.id} seats_taken');
    }
  });

  testWidgets('the real desk draws without overflow and its strip says the totals', (tester) async {
    final d = PackagesDesk.fromJson(_raw);
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: PkdStatStrip(totals: d.totals)), act: (tester) async {
      if (AppConfig.lang != 'en') return;
      String v(String key) => (tester.widgetList<Text>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(Text))))
          .map((w) => w.data ?? '')
          .join('|');
      expect(v('pkd.stat.requested'), contains('${d.totals.counts.requested}'));
      expect(v('pkd.stat.accepted'), contains('${d.totals.counts.acceptedUnpaid}'));
      expect(v('pkd.stat.paid'), contains('${d.totals.counts.active}'));
      expect(v('pkd.stat.free'), contains('${d.totals.seatsLeft}'));
    });
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: PackagesDeskView(desk: d, onNew: () {}, onTile: (_) {}, onEdit: (_) {}, onOpen: (_, _) {}, onPackage: (_) {})));
  });
}
