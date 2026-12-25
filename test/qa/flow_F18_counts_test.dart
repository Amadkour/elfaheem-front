// Flow F18 (QA): the teacher's package desk reads the server's numbers as the server means them.
//
// The payloads are the shapes of GET /courses/{id}/packages/desk and /packages/bookings on fx1226/int
// (features/packages/package_desk.py): `counts` carries every status, `offered` and `refund_due` included, and
// `totals.open` is the number of OPEN PACKAGES, not of bookings.
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, int> _counts({int requested = 0, int approved = 0, int pendingPayment = 0, int offered = 0, int active = 0,
        int waitlisted = 0, int declined = 0, int cancelled = 0, int expired = 0, int refundDue = 0}) =>
    {
      'requested': requested,
      'approved': approved,
      'pending_payment': pendingPayment,
      'offered': offered,
      'active': active,
      'waitlisted': waitlisted,
      'declined': declined,
      'cancelled': cancelled,
      'expired': expired,
      'refund_due': refundDue,
    };

void main() {
  test('bookings page: the "open" chip counts what the server\'s open filter lists (offered included)', () {
    // the group package after a hold ran out: S4 active, S5 expired, S6 offered the seat
    final page = PkdBookingsPage.fromJson({
      'items': const [],
      'total': 4, // GET /bookings (status=open) lists requested + offered + the two active here
      'counts': _counts(requested: 1, offered: 1, active: 2, declined: 1, cancelled: 1, expired: 1),
    });
    expect(page.counts.of('open'), 4, reason: 'server OPEN (package_desk.OPEN) = requested, approved, pending_payment, offered, active, waitlisted');
  });

  test('bookings page: "all" counts every row the server has', () {
    final page = PkdBookingsPage.fromJson({
      'items': const [],
      'total': 8,
      'counts': _counts(requested: 1, offered: 1, active: 3, declined: 1, cancelled: 1, refundDue: 1),
    });
    expect(page.counts.of('all'), 8);
  });

  test('desk totals: counts.open is a count of bookings, not totals.open (= open packages)', () {
    final desk = PackagesDesk.fromJson({
      'course': {'id': 1, 'name_ar': 'رياضيات', 'name_en': 'Maths'},
      'currency': 'EGP',
      'totals': {
        'packages': 3,
        'open': 3, // three packages open for booking
        ..._counts(requested: 1, pendingPayment: 1, active: 3, waitlisted: 1, declined: 1, cancelled: 1),
        'students': 3,
        'seats_total': 7,
        'seats_taken': 3,
        'seats_left': 4,
        'revenue_paid': 230.0,
      },
      'packages': const [],
    });
    expect(desk.totals.open, 3);
    expect(desk.totals.counts.open, 6 /* requested + pending_payment + active + waitlisted (= bookings_open) */,
        reason: 'live bookings, not the 3 open packages');
    final desk2 = PackagesDesk.fromJson({
      'course': {'id': 1},
      'totals': {'packages': 1, 'open': 1, ..._counts(requested: 4)},
      'packages': const [],
    });
    expect(desk2.totals.counts.open, 4, reason: 'four waiting requests are four open bookings');
  });
}
