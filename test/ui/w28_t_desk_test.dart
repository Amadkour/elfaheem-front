// fx1228 t-desk: the teacher's packages desk reads the server's real row (package_desk.desk) and says only what is
// true for the students: an acceptance that cannot pay is counted per package, a package with no seat limit is never
// «0 مقاعد فاضية», a package in review is not «الحجز مفتوح», an unpublished course says so, and the students line
// is said only when it adds to the «دفعوا» number.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/packages_desk/course_packages_desk.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

/// One row exactly as package_desk.desk writes it.
Map<String, dynamic> _row(int id,
        {String state = 'open',
        bool isOpen = true,
        Object? seatsTotal = 12,
        int taken = 4,
        Object? left = 8,
        int blocked = 0,
        String groupType = 'group',
        String mode = 'in_person',
        Map<String, int> counts = const {}}) =>
    {
      'id': id,
      'title': id == 1 ? 'مجموعة الرياضيات · ثالث متوسط' : 'باقة $id',
      'state': state,
      'is_open': isOpen,
      'paused_by_admin': false,
      'status': state == 'in_review' ? 'draft' : 'published',
      'mode': mode,
      'place': mode == 'in_person' ? 'center' : null,
      'group_type': groupType,
      'time_mode': 'fixed',
      'weekly_sessions': 2,
      'has_schedule': true,
      'price': 450.0,
      'final_price': 400.0,
      'currency': 'SAR',
      'seats_total': seatsTotal,
      'seats_taken': taken,
      'seats_left': left,
      'full': false,
      'slots_free': null,
      'counts': {
        for (final s in ['requested', 'approved', 'pending_payment', 'offered', 'active', 'waitlisted', 'declined', 'cancelled', 'expired', 'refund_due']) s: counts[s] ?? 0,
      },
      'approved_blocked': blocked,
      'accepted_not_paid': counts['approved'] ?? 0,
      'paying': (counts['pending_payment'] ?? 0) + (counts['offered'] ?? 0),
      'last_request_at': null,
    };

Map<String, dynamic> _desk(List<Map<String, dynamic>> rows, {String state = 'open', bool closed = false, int? students, int? seatsTaken, int seatsLeft = 0}) {
  int sum(String k) => rows.fold(0, (a, r) => a + ((r['counts'] as Map)[k] as int));
  return {
    'course': {'id': 4, 'name_ar': 'الرياضيات', 'name_en': 'Math', 'booking_closed': closed, 'state': state, 'sells_by_package': true},
    'currency': 'SAR',
    'totals': {
      'packages': rows.length,
      'open': rows.length,
      for (final s in ['requested', 'approved', 'pending_payment', 'offered', 'active', 'waitlisted', 'declined', 'cancelled', 'expired', 'refund_due']) s: sum(s),
      'students': students ?? sum('active'),
      'approved_blocked': rows.fold<int>(0, (a, r) => a + (r['approved_blocked'] as int)),
      'seats_total': 12,
      'seats_taken': seatsTaken ?? sum('active'),
      'seats_left': seatsLeft,
      'revenue_paid': 0,
    },
    'packages': rows,
  };
}

Future<void> _pump(WidgetTester t, PackagesDesk d) =>
    t.pumpWidget(layoutHost(SingleChildScrollView(child: PackagesDeskView(desk: d, onOpen: (_, _) {}, onEdit: (_) {}, onNew: () {})), scale: 1));

void main() {
  setUp(() => AppConfig.lang = 'ar');

  test('the row\'s approved_blocked (beside `counts`) is the package\'s; the cards add up to the strip', () {
    final d = PackagesDesk.fromJson(_desk([
      _row(1, blocked: 1, counts: {'approved': 2, 'active': 3}),
      _row(2, blocked: 2, counts: {'approved': 2}),
    ]));
    expect(d.packages[0].counts.approvedBlocked, 1);
    expect(d.packages[1].counts.approvedBlocked, 2);
    expect(d.totals.counts.approvedBlocked, d.packages.fold<int>(0, (a, p) => a + p.counts.approvedBlocked));
    expect(d.packages[0].withOpen(false).counts.approvedBlocked, 1);
  });

  testWidgets('the card says the acceptance that cannot pay', (t) async {
    await _pump(t, PackagesDesk.fromJson(_desk([_row(1, blocked: 1, counts: {'approved': 1})])));
    expect(find.byKey(const ValueKey('pkd.package.1.blocked')), findsOneWidget);
  });

  group('free seats with no seat limit', () {
    test('only a package students can book now makes it «بلا حد»', () {
      PackagesDesk desk(Map<String, dynamic> row, {String state = 'open', bool closed = false}) => PackagesDesk.fromJson(_desk([row], state: state, closed: closed));
      final recorded = _row(1, mode: 'recorded', seatsTotal: null, left: null, taken: 0);
      expect(desk(recorded).packages.single.noSeatLimit, isTrue);
      expect(desk(recorded).freeSeatsUnlimited, isTrue);
      expect(desk(recorded, closed: true).freeSeatsUnlimited, isFalse);
      expect(desk(recorded, state: 'draft').freeSeatsUnlimited, isFalse);
      expect(desk(_row(1, mode: 'recorded', seatsTotal: null, left: null, state: 'closed', isOpen: false)).freeSeatsUnlimited, isFalse);
      expect(desk(_row(1)).freeSeatsUnlimited, isFalse, reason: 'a counted package: the number');
      expect(PkdPackage.fromJson({'id': 1}).noSeatLimit, isFalse, reason: 'an older row without the field is not unlimited');
      expect(desk(recorded).packages.single.withOpen(true).noSeatLimit, isTrue);
    });

    testWidgets('the tile reads «بلا حد», never 0', (t) async {
      await _pump(t, PackagesDesk.fromJson(_desk([_row(1, mode: 'recorded', seatsTotal: null, left: null, taken: 0)])));
      String free() => '${(t.widget(find.byKey(const ValueKey('pkd.stat.free'))) as AppStatTile).value}';
      expect(free(), 'w28d_no_limit'.tr);
      await _pump(t, PackagesDesk.fromJson(_desk([_row(1)], seatsLeft: 8)));
      expect(free(), isNot('w28d_no_limit'.tr));
      expect(free(), anyOf('8', '٨'));
    });
  });

  testWidgets('a discounted package says the price before the discount; a plain one does not', (t) async {
    await _pump(t, PackagesDesk.fromJson(_desk([_row(1)])));
    expect(find.byKey(const ValueKey('pkd.package.1.was')), findsOneWidget, reason: '450 → 400');
    await _pump(t, PackagesDesk.fromJson(_desk([_row(1)..['final_price'] = 450.0])));
    expect(find.byKey(const ValueKey('pkd.package.1.was')), findsNothing);
  });

  testWidgets('a package in review: the switch line says it opens after the approval', (t) async {
    await _pump(t, PackagesDesk.fromJson(_desk([_row(1, state: 'in_review')])));
    expect((t.widget(find.byKey(const ValueKey('pkd.package.1.switch_text'))) as Text).data, 'w28d_in_review_note'.tr);
    await _pump(t, PackagesDesk.fromJson(_desk([_row(1)])));
    expect((t.widget(find.byKey(const ValueKey('pkd.package.1.switch_text'))) as Text).data, 'pkd_booking_open'.tr);
  });

  testWidgets('an unpublished course says the students do not see the packages', (t) async {
    for (final (state, key) in [('in_review', 'w28d_course_in_review'), ('draft', 'w28d_course_draft')]) {
      await _pump(t, PackagesDesk.fromJson(_desk([_row(1)], state: state)));
      expect(find.byKey(const ValueKey('pkd.course_unpublished')), findsOneWidget);
      expect(find.text(key.tr), findsOneWidget);
    }
    await _pump(t, PackagesDesk.fromJson(_desk([_row(1)])));
    expect(find.byKey(const ValueKey('pkd.course_unpublished')), findsNothing);
    // the closed-booking line wins: one reason at a time
    await _pump(t, PackagesDesk.fromJson(_desk([_row(1)], state: 'draft', closed: true)));
    expect(find.byKey(const ValueKey('pkd.course_unpublished')), findsNothing);
    expect(find.byKey(const ValueKey('pkd.open_course')), findsOneWidget);
  });

  testWidgets('the students line only when it adds to «دفعوا»', (t) async {
    await _pump(t, PackagesDesk.fromJson(_desk([_row(1, counts: {'active': 3})])));
    expect(find.byKey(const ValueKey('pkd.students_line')), findsNothing, reason: '3 paid = 3 students = 3 seats');
    // a seat held by a student still paying
    await _pump(t, PackagesDesk.fromJson(_desk([_row(1, counts: {'active': 3, 'pending_payment': 1})], seatsTaken: 4)));
    expect((t.widget(find.byKey(const ValueKey('pkd.students_line'))) as Text).data, '${pkdStudentsText(3)} · ${pkdSeatsTakenText(4)}');
  });

  test('a recorded package has no group / times chips', () {
    expect(PkdPackage.fromJson(_row(1, mode: 'recorded')).chips, isEmpty);
    expect(PkdPackage.fromJson(_row(1)).chips, isNotEmpty);
  });

  test('the counts in plain Saudi words', () {
    expect(pkdRequestsText(0), 'ما فيه طلبات');
    expect(pkdRequestsText(2), 'طلبين');
    expect(pkdStudentsText(1), 'طالب واحد');
    expect(pkdStudentsText(2), 'طالبين');
    expect(pkdPaidText(2), 'دفعوا طالبين');
    expect(pkdPayingText(1), 'طالب واحد يدفع الحين');
    expect(pkdAcceptedUnpaidText(2), 'مقبولين ما دفعوا للحين');
    expect(pkdBlockedText(1), contains('الباقة مكتملة'));
    expect(pkdWaitlistedText(1), 'طالب واحد في قائمة الانتظار');
    AppConfig.lang = 'en';
    expect(pkdStudentsText(4), '4 students');
    expect(pkdSeatsTakenText(1), '1 seat taken');
  });

  testWidgets('every size, both languages', (t) async {
    final d = PackagesDesk.fromJson(_desk([
      _row(1, blocked: 1, counts: {'requested': 2, 'approved': 1, 'pending_payment': 1, 'active': 3}),
      _row(2, state: 'in_review', counts: const {}),
      _row(3, mode: 'recorded', seatsTotal: null, left: null, taken: 0),
    ], state: 'in_review', seatsTaken: 4));
    await expectNoLayoutErrors(t, () => SingleChildScrollView(child: PackagesDeskView(desk: d, onOpen: (_, _) {}, onEdit: (_) {}, onNew: () {}, onTile: (_) {})));
  });
}
