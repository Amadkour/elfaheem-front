// D-2960 – D-2964: the teacher's packages desk on the course page — the models read from a fixture written per the
// server contract, the strip's numbers equal the cards' counts, the decide call's route and body, and every piece at
// every screen size (ar / en, text scale 1.3): the desk with 0 / 1 / 3 packages, long Arabic titles and big numbers,
// the booking card in every status and the bookings list.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/packages_desk/booking_request_card.dart';
import 'package:flutter_education_app/features/courses/packages_desk/package_bookings_page.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_api.dart';
import 'package:flutter_education_app/features/courses/packages_desk/course_packages_desk.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _longTitle = 'باقة المراجعة النهائية المكثفة لاختبارات منتصف الفصل الدراسي الثاني في الكيمياء العضوية';

Map<String, dynamic> _pkg(int id, {Map<String, int>? counts, String groupType = 'group', String place = 'center', String timeMode = 'fixed', String? title}) => {
      'id': id,
      'title': title ?? (id == 1 ? 'البيت' : '$_longTitle $id'),
      'state': 'open',
      'is_open': true,
      'mode': 'in_person',
      'place': place,
      'group_type': groupType,
      'time_mode': timeMode,
      'weekly_sessions': 2,
      'price': 450,
      'final_price': 400,
      'currency': 'SAR',
      'seats_total': 12,
      'seats_taken': 7,
      'seats_left': 5,
      'slots_free': 3,
      'counts': counts ?? {'requested': 2, 'approved': 1, 'pending_payment': 1, 'active': 7, 'waitlisted': 0, 'declined': 1, 'cancelled': 0, 'expired': 0},
      'last_request_at': '2026-12-24T10:00:00',
    };

Map<String, dynamic> _desk(List<Map<String, dynamic>> packages, {bool closed = false}) {
  int sum(String k) => packages.fold(0, (a, p) => a + ((p['counts'] as Map)[k] as int));
  return {
    'course': {'id': 4, 'name_ar': 'الكيمياء', 'name_en': 'Chemistry', 'booking_closed': closed, 'state': 'open'},
    'currency': 'SAR',
    'totals': {
      'packages': packages.length,
      'open': packages.length,
      for (final k in ['requested', 'approved', 'pending_payment', 'active', 'waitlisted', 'declined', 'cancelled', 'expired']) k: sum(k),
      'students': sum('active'),
      'seats_total': packages.fold(0, (a, p) => a + (p['seats_total'] as int)),
      'seats_taken': packages.fold(0, (a, p) => a + (p['seats_taken'] as int)),
      'seats_left': packages.fold(0, (a, p) => a + (p['seats_left'] as int)),
      'revenue_paid': 2800,
    },
    'packages': packages,
  };
}

Map<String, dynamic> _booking(int id, String status, {bool parent = false, bool times = true}) => {
      'enrollment_id': id,
      'package_id': 10 + id,
      'package_title': _longTitle,
      'group_type': 'individual',
      'place': 'home',
      'student': {'user_id': 100 + id, 'name': 'عبدالرحمن بن عبدالعزيز آل سعود القحطاني', 'avatar_url': null},
      'status': status,
      'created_at': '2026-12-24T09:00:00',
      'approved_at': status == 'approved' ? '2026-12-24T11:00:00' : null,
      'paid_at': status == 'active' ? '2026-12-24T12:00:00' : null,
      'hold_until': status == 'pending_payment' ? '2026-12-25T12:30:00' : null,
      'times': times ? [{'day': 6, 'start': '16:00'}, {'day': 2, 'start': '19:30'}] : [],
      'decline_reason': status == 'declined' ? 'ما عندي وقت فاضي هالأسبوع، جرّب الأسبوع الجاي' : null,
      'by_parent': parent,
      'parent_name': parent ? 'أم عبدالرحمن' : null,
      'contact': {'name': 'عبدالرحمن', 'phone': '+966500000000', 'address': 'حي النرجس، شارع الأمير محمد بن سلمان، عمارة ١٢', 'area_name': 'الرياض'},
      'amount_paid': status == 'active' ? 123456.0 : null,
      'currency': 'SAR',
    };

const _statuses = ['requested', 'approved', 'pending_payment', 'active', 'waitlisted', 'declined', 'cancelled', 'expired'];

/// Records every call; answers from [answers] by path.
class _Rec {
  final calls = <({String path, Map<String, dynamic>? query, Object? body, bool post})>[];
  final Map<String, dynamic> answers = {};

  Future<dynamic> call(String path, {Map<String, dynamic>? query, Object? body, bool post = false}) async {
    calls.add((path: path, query: query, body: body, post: post));
    return answers[path] ?? const {};
  }
}

void main() {
  setUp(() => AppConfig.lang = 'ar');

  group('models', () {
    test('the desk reads the contract and its numbers add up', () {
      final d = PackagesDesk.fromJson(_desk([_pkg(1), _pkg(2), _pkg(3, groupType: 'individual', place: 'home', timeMode: 'slots')]));
      expect(d.courseId, 4);
      expect(d.packages.length, 3);
      final p = d.packages.first;
      expect(p.title, 'البيت');
      expect(p.finalPrice, 400);
      expect((p.seatsTaken, p.seatsTotal, p.seatsLeft), (7, 12, 5));
      expect(p.counts.requested, 2);
      expect(p.counts.acceptedUnpaid, 1, reason: 'F11: approved only; the checkout (no accepted_paying count) is paying');
      expect(p.counts.paying, 1);
      expect(p.lastRequestAt, isNotNull);
      // the strip = the sum of the cards (D-2944)
      final sum = PkdTotals.sum(d.packages);
      expect(d.totals.counts.requested, sum.counts.requested);
      expect(d.totals.counts.acceptedUnpaid, sum.counts.acceptedUnpaid);
      expect(d.totals.counts.active, sum.counts.active);
      expect(d.totals.seatsLeft, sum.seatsLeft);
      expect(d.packages[2].chips, contains('pkd_type_individual'.tr));
    });

    test('an older server without totals: the totals are the sum of the packages', () {
      final raw = _desk([_pkg(1), _pkg(2)])..remove('totals');
      final d = PackagesDesk.fromJson(raw);
      expect(d.totals.counts.requested, 4);
      expect(d.totals.seatsLeft, 10);
      expect(PackagesDesk.fromJson(const {}).packages, isEmpty);
    });

    test('a booking reads the contract', () {
      final b = PkdBooking.fromJson(_booking(1, 'requested', parent: true));
      expect((b.enrollmentId, b.packageId, b.studentId), (1, 11, 101));
      expect(b.waiting, isTrue);
      expect(b.byParent, isTrue);
      expect(b.parentName, 'أم عبدالرحمن');
      expect(b.times, [const PkdTime(6, '16:00'), const PkdTime(2, '19:30')]);
      expect(b.contact?.areaName, 'الرياض');
      final page = PkdBookingsPage.fromJson({'items': [_booking(1, 'requested')], 'total': 40, 'counts': {'requested': 3, 'approved': 2}});
      expect(page.total, 40);
      expect(page.counts.of('open'), 5);
      expect(PkdBooking.fromJson(const {}).status, '');
    });

    test('weekdays follow RecurrenceRule (0 = Monday)', () {
      AppConfig.lang = 'en';
      expect(pkdWeekday(0), 'Monday');
      expect(pkdWeekday(6), 'Sunday');
    });
  });

  group('api', () {
    test('accept calls the decide route with the package and enrollment ids', () async {
      final rec = _Rec();
      final api = PackagesDeskApi(transport: rec.call);
      await api.decide(11, 1, accept: true);
      expect(rec.calls.single.path, '/api/v1/packages/11/enrollments/1/decide');
      expect(rec.calls.single.post, isTrue);
      expect(rec.calls.single.body, {'action': 'accept'});
      await api.decide(11, 1, accept: false, reason: '  ما عندي وقت  ');
      expect(rec.calls.last.body, {'action': 'decline', 'reason': 'ما عندي وقت'});
    });

    test('the controller accepts the booking it is given and reloads the list', () async {
      final rec = _Rec()
        ..answers['/api/v1/courses/4/packages/bookings'] = {
          'items': [_booking(1, 'requested'), _booking(2, 'approved')],
          'total': 2,
          'counts': {'requested': 1, 'approved': 1},
        };
      final c = PackageBookingsController(courseId: 4, api: PackagesDeskApi(transport: rec.call));
      await c.load();
      expect(rec.calls.first.query, {'status': 'open', 'skip': 0, 'limit': 30});
      // an older server without can_accept: the desk says whether the waiting request can be accepted
      expect(rec.calls[1].path, '/api/v1/courses/4/packages/desk');
      final n = rec.calls.length;
      await c.decide(c.items.first, accept: true);
      expect(rec.calls[n].path, '/api/v1/packages/11/enrollments/1/decide');
      expect(rec.calls[n + 1].path, '/api/v1/courses/4/packages/bookings', reason: 'reloaded after the answer');
      c.dispose();
    });

    test('the desk and a package filter call their routes', () async {
      final rec = _Rec();
      final api = PackagesDeskApi(transport: rec.call);
      await api.desk(4);
      await api.bookings(4, status: 'requested', packageId: 12, skip: 30);
      expect(rec.calls.first.path, '/api/v1/courses/4/packages/desk');
      expect(rec.calls.last.query, {'status': 'requested', 'package_id': 12, 'skip': 30, 'limit': 30});
    });
  });

  group('layout', () {
    for (final n in [0, 1, 3]) {
      testWidgets('the desk with $n packages', (tester) async {
        final d = PackagesDesk.fromJson(_desk([
          for (var i = 1; i <= n; i++)
            _pkg(i,
                groupType: i == 3 ? 'individual' : 'group',
                place: i == 3 ? 'agreed' : 'center',
                timeMode: i == 3 ? 'slots' : 'fixed',
                counts: i == 2 ? {'requested': 123456, 'approved': 99999, 'pending_payment': 8888, 'active': 777777, 'waitlisted': 0, 'declined': 0, 'cancelled': 0, 'expired': 0} : null),
        ], closed: n == 3));
        await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: PackagesDeskView(desk: d, onNew: () {}, onTile: (_) {}, onEdit: (_) {}, onOpen: (_, _) {}, onPackage: (_) {})), act: (tester) async {
          if (n == 0) expect(find.byKey(const ValueKey('pkd.empty')), findsOneWidget);
          if (n > 0) expect(find.byKey(const ValueKey('pkd.new')), findsOneWidget, reason: 'one primary action');
        });
      });
    }

    testWidgets('the booking card in every status', (tester) async {
      final now = DateTime.utc(2026, 12, 25, 9);
      await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
          child: Column(children: [
            for (final (i, s) in _statuses.indexed)
              BookingRequestCard(booking: PkdBooking.fromJson(_booking(i + 1, s, parent: i.isEven, times: i != 3)), now: now, onAccept: () {}, onDecline: () {}, onWithdraw: () {}),
          ]),
        ),
        act: (tester) async {
          expect(find.byKey(const ValueKey('pkd.accept.1'), skipOffstage: false), findsOneWidget);
          expect(find.byKey(const ValueKey('pkd.decline.1'), skipOffstage: false), findsOneWidget);
          expect(find.byKey(const ValueKey('pkd.withdraw.2'), skipOffstage: false), findsOneWidget);
          expect(find.byKey(const ValueKey('pkd.accept.2'), skipOffstage: false), findsNothing);
          expect(find.byKey(const ValueKey('pkd.booking.4.paid'), skipOffstage: false), findsOneWidget);
          expect(find.byKey(const ValueKey('pkd.booking.1.parent'), skipOffstage: false), findsOneWidget);
        },
      );
    });

    testWidgets('the bookings list', (tester) async {
      final rec = _Rec()
        ..answers['/api/v1/courses/4/packages/bookings'] = {
          'items': [for (final (i, s) in _statuses.take(4).indexed) _booking(i + 1, s)],
          'total': 40,
          'counts': {'requested': 12, 'approved': 3, 'pending_payment': 2, 'active': 20, 'declined': 3},
        };
      final c = PackageBookingsController(courseId: 4, packageId: 11, api: PackagesDeskApi(transport: rec.call));
      await c.load();
      await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: PackageBookingsList(controller: c, now: DateTime.utc(2026, 12, 25))),
          act: (tester) async {
        expect(find.byKey(const ValueKey('pkd.bookings.more'), skipOffstage: false), findsOneWidget);
        expect(find.byKey(const ValueKey('pkd.filter.declined')), findsOneWidget, reason: 'a quiet filter with rows shows');
        expect(find.byKey(const ValueKey('pkd.filter.expired')), findsNothing, reason: 'a quiet filter without rows hides');
      });
      c.dispose();
    });
  });
}
