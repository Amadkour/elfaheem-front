// F3 fixes of the teacher's packages desk (D-2936, D-2939 – D-2944, D-2960 – D-2962): the counts follow the server's
// filters (offered, refund_due, `open` = package_desk.OPEN, totals.bookings_open), «بانتظار الدفع» = approved +
// pending_payment + offered, the slot-aware full state, the admins' pause, withdraw on approved only, Accept hidden
// with its reason, waiting requests ordered and aged from requested_at, the queue position, the accept-times sheet
// (unchanged = no times, a changed slot is sent, 409 time_taken shown under the times; 320 px, ar / en), the
// notification links of a package by role, and the waiting requests on My courses' covers.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/packages_desk/booking_accept_times_sheet.dart';
import 'package:flutter_education_app/features/courses/packages_desk/booking_request_card.dart';
import 'package:flutter_education_app/features/courses/packages_desk/course_packages_desk.dart';
import 'package:flutter_education_app/features/courses/packages_desk/package_bookings_page.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_api.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart';
import 'package:flutter_education_app/features/courses/teacher/courses_screen.dart'
    show teacherCoursePackageRequests, teacherCourseRequestsRibbon;
import 'package:flutter_education_app/utils/widget/app_navigator.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

Map<String, dynamic> _pkg(int id, {Map<String, dynamic> extra = const {}}) => {
      'id': id,
      'title': 'باقة $id',
      'state': 'open',
      'is_open': true,
      'mode': 'in_person',
      'place': 'center',
      'group_type': 'individual',
      'time_mode': 'slots',
      'weekly_sessions': 2,
      'price': 300,
      'currency': 'SAR',
      'seats_total': 5,
      'seats_taken': 1,
      'seats_left': 4,
      'slots_free': 3,
      'counts': {'requested': 1, 'approved': 1, 'pending_payment': 1, 'offered': 1, 'active': 1, 'waitlisted': 2},
      ...extra,
    };

Map<String, dynamic> _booking(int id, String status, {Map<String, dynamic> extra = const {}}) => {
      'enrollment_id': id,
      'package_id': 11,
      'package_title': 'باقة ١١',
      'group_type': 'individual',
      'place': 'center',
      'student': {'user_id': 100 + id, 'name': 'سارة $id'},
      'status': status,
      'created_at': '2026-12-24T09:00:00',
      'times': [
        {'day': 6, 'start': '16:00'},
        {'day': 2, 'start': '19:30'},
      ],
      ...extra,
    };

/// Records every call; answers from [answers] by path (an Exception answer is thrown).
class _Rec {
  final calls = <({String path, Map<String, dynamic>? query, Object? body, bool post})>[];
  final Map<String, dynamic> answers = {};

  Future<dynamic> call(String path, {Map<String, dynamic>? query, Object? body, bool post = false}) async {
    calls.add((path: path, query: query, body: body, post: post));
    final a = answers[path];
    if (a is Exception) throw a;
    return a ?? const {};
  }

  List<Object?> bodiesOf(String path) => [for (final c in calls) if (c.path == path) c.body];
}

const _decide = '/api/v1/packages/11/enrollments/1/decide';

Map<String, dynamic> _slotsPackage() => {
      'id': 11,
      'course_id': 4,
      'mode': 'in_person',
      'offer': {
        'group_type': 'individual',
        'place': 'center',
        'time_mode': 'slots',
        'weekly_sessions': 2,
        'time_slots': [
          {'day': 2, 'start': '19:30'},
          {'day': 3, 'start': '18:00'},
          {'day': 4, 'start': '18:00', 'taken': true},
          {'day': 6, 'start': '16:00'},
        ],
      },
    };

void main() {
  setUp(() => AppConfig.lang = 'ar');

  group('counts (issues 2, 3)', () {
    test('every server status is read; open = the server OPEN filter; «قبلتهم وما دفعوا» = approved (+ accepted checkouts)', () {
      final k = PkdCounts.fromJson({
        'requested': 1, 'approved': 2, 'pending_payment': 3, 'offered': 4, 'active': 5, 'waitlisted': 6,
        'declined': 7, 'cancelled': 8, 'expired': 9, 'refund_due': 10,
      });
      expect(k.offered, 4);
      expect(k.refundDue, 10);
      expect(k.open, 1 + 2 + 3 + 4 + 5 + 6, reason: 'package_desk.OPEN includes offered and active');
      expect(k.of('open'), k.open);
      expect(k.of('offered'), 4);
      expect(k.of('refund_due'), 10);
      expect(k.all, 55, reason: 'all = every status once');
      // F11 (round 2): a plain auto checkout is not an acceptance; the server names the accepted ones
      expect(k.acceptedUnpaid, 2);
      expect(k.paying, 7, reason: 'pending_payment + offered, as the server');
      expect((k + k).offered, 8);
      expect((k + k).refundDue, 20);
    });

    test('the totals never read the open PACKAGES as bookings', () {
      final d = PackagesDesk.fromJson({
        'course': {'id': 4},
        'totals': {'packages': 3, 'open': 3, 'requested': 2, 'approved': 1, 'active': 4, 'bookings_open': 17},
        'packages': [_pkg(1)],
      });
      expect(d.totals.open, 3);
      expect(d.totals.counts.open, 17);
      final noKey = PkdTotals.fromJson({'open': 3, 'requested': 2, 'approved': 1, 'active': 4});
      expect(noKey.counts.open, 7, reason: 'no bookings_open: summed from the statuses, not the package count');
    });

    test('the accepted-not-paid number opens the accepted requests (the checkouts when all are there)', () {
      expect(pkdUnpaidFilter(const PkdCounts()), 'approved');
      expect(pkdUnpaidFilter(const PkdCounts(approved: 1, pendingPayment: 3)), 'approved');
      expect(pkdUnpaidFilter(const PkdCounts(pendingPayment: 2, acceptedPaying: 1)), 'pending_payment');
    });

    test('the offered filter is a filter of the page', () {
      expect(kPkdFilters, containsAll(['offered', 'refund_due']));
      expect(pkdFilterLabel('offered'), 'pkd_filter_offered'.tr);
    });
  });

  group('package state (issue 4)', () {
    test('the local fallback: a slots package with fewer free times than one student needs is full', () {
      final p = PkdPackage.fromJson(_pkg(1, extra: {'slots_free': 1, 'weekly_sessions': 2}));
      expect(p.slotsShort, isTrue);
      expect(p.withOpen(true).state, 'full');
      final ok = PkdPackage.fromJson(_pkg(1, extra: {'slots_free': 2, 'weekly_sessions': 2}));
      expect(ok.withOpen(true).state, 'open');
    });

    test('the admins pause is its own state', () {
      final p = PkdPackage.fromJson(_pkg(1, extra: {'paused_by_admin': true, 'state': 'closed', 'is_open': false}));
      expect(p.pausedByAdmin, isTrue);
      expect(p.shownState, 'paused_admin');
      expect(pkdStateLabel('paused_admin'), 'pkd_state_paused_admin'.tr);
      expect(p.withOpen(false).pausedByAdmin, isTrue);
      expect(PkdPackage.fromJson(_pkg(1, extra: {'state': 'paused_admin'})).pausedByAdmin, isTrue);
    });

    testWidgets('the card: the admins pause, its switch off, the waiting list count', (tester) async {
      final paused = PkdPackage.fromJson(_pkg(1, extra: {'paused_by_admin': true, 'is_open': false}));
      await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: PkdPackageCard(package: paused, onOpen: (_) {}, onEdit: () {}, onDuplicate: () {})),
          act: (tester) async {
        expect(find.text('pkd_state_paused_admin'.tr), findsOneWidget);
        expect(find.byKey(const ValueKey('pkd.duplicate.1')), findsOneWidget);
        expect(find.byKey(const ValueKey('pkd.package.1.waitlisted')), findsOneWidget);
        expect(find.text('pkd_paused_admin_note'.tr), findsOneWidget);
        final sw = tester.widget<AppSwitch>(find.byKey(const ValueKey('pkd.open.1')));
        expect(sw.onChanged, isNull, reason: 'the teacher cannot reopen what the admins paused');
      });
    });
  });

  group('bookings (issues 5, 6)', () {
    test('withdraw only on approved; the server may refuse it', () {
      expect(PkdBooking.fromJson(_booking(1, 'approved')).acceptedUnpaid, isTrue);
      expect(PkdBooking.fromJson(_booking(1, 'pending_payment')).acceptedUnpaid, isFalse);
      expect(PkdBooking.fromJson(_booking(1, 'offered')).acceptedUnpaid, isFalse);
      expect(PkdBooking.fromJson(_booking(1, 'approved', extra: {'can_withdraw': false})).acceptedUnpaid, isFalse);
    });

    test('why a request cannot be accepted: the server first, else the desk', () {
      final b = PkdBooking.fromJson(_booking(1, 'requested'));
      final open = PkdPackage.fromJson(_pkg(11));
      expect(pkdAcceptBlock(b, package: open), isNull);
      expect(pkdAcceptBlock(b, package: open, courseClosed: true), 'course_closed');
      expect(pkdAcceptBlock(b, package: PkdPackage.fromJson(_pkg(11, extra: {'is_open': false, 'state': 'closed'}))), 'package_paused');
      expect(pkdAcceptBlock(b, package: PkdPackage.fromJson(_pkg(11, extra: {'paused_by_admin': true}))), 'paused_admin');
      expect(pkdAcceptBlock(b, package: PkdPackage.fromJson(_pkg(11, extra: {'seats_left': 0}))), 'full');
      expect(pkdAcceptBlock(b, package: PkdPackage.fromJson(_pkg(11, extra: {'slots_free': 1}))), 'full');
      final server = PkdBooking.fromJson(_booking(1, 'requested', extra: {'can_accept': false, 'accept_blocked': 'course_closed'}));
      expect(pkdAcceptBlock(server, package: open), 'course_closed');
      expect(pkdAcceptBlock(PkdBooking.fromJson(_booking(1, 'requested', extra: {'can_accept': true})), courseClosed: true), isNull);
    });

    test('waiting requests first, the oldest ask on top (requested_at, else created_at)', () {
      final items = [
        PkdBooking.fromJson(_booking(1, 'active')),
        PkdBooking.fromJson(_booking(2, 'requested', extra: {'requested_at': '2026-12-24T12:00:00', 'created_at': '2026-12-20T09:00:00'})),
        PkdBooking.fromJson(_booking(3, 'requested', extra: {'created_at': '2026-12-23T09:00:00'})),
        PkdBooking.fromJson(_booking(4, 'approved')),
      ];
      expect([for (final b in pkdOrdered(items)) b.enrollmentId], [3, 2, 1, 4]);
      expect(items[1].askedAt, DateTime.utc(2026, 12, 24, 12));
    });

    testWidgets('the card: no Accept and the reason when blocked; the queue position; no withdraw while paying', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
          child: Column(children: [
            BookingRequestCard(
                booking: PkdBooking.fromJson(_booking(1, 'requested')), acceptBlocked: 'paused_admin', onAccept: () {}, onDecline: () {}, now: DateTime.utc(2026, 12, 25)),
            BookingRequestCard(booking: PkdBooking.fromJson(_booking(2, 'waitlisted', extra: {'queue_position': 3})), onWithdraw: () {}),
            BookingRequestCard(booking: PkdBooking.fromJson(_booking(3, 'pending_payment')), onWithdraw: () {}),
            BookingRequestCard(booking: PkdBooking.fromJson(_booking(4, 'offered')), onWithdraw: () {}),
          ]),
        ),
        act: (tester) async {
          expect(find.byKey(const ValueKey('pkd.accept.1'), skipOffstage: false), findsNothing);
          expect(find.byKey(const ValueKey('pkd.decline.1'), skipOffstage: false), findsOneWidget);
          expect(find.byKey(const ValueKey('pkd.booking.1.blocked'), skipOffstage: false), findsOneWidget);
          expect(find.byKey(const ValueKey('pkd.booking.2.queue'), skipOffstage: false), findsOneWidget);
          expect(find.byKey(const ValueKey('pkd.withdraw.3'), skipOffstage: false), findsNothing);
          expect(find.byKey(const ValueKey('pkd.withdraw.4'), skipOffstage: false), findsNothing);
        },
      );
    });

    testWidgets('the list: the offered chip and Accept hidden by the desk', (tester) async {
      final rec = _Rec()
        ..answers['/api/v1/courses/4/packages/bookings'] = {
          'items': [_booking(1, 'requested'), _booking(2, 'offered')],
          'total': 2,
          'counts': {'requested': 1, 'offered': 1},
        }
        ..answers['/api/v1/courses/4/packages/desk'] = {
          'course': {'id': 4, 'booking_closed': true},
          'packages': [_pkg(11)],
        };
      final c = PackageBookingsController(courseId: 4, api: PackagesDeskApi(transport: rec.call));
      await c.load();
      expect(c.acceptBlock(c.items.first), 'course_closed');
      await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: PackageBookingsList(controller: c)), act: (tester) async {
        expect(find.byKey(const ValueKey('pkd.filter.offered')), findsOneWidget);
        expect(find.byKey(const ValueKey('pkd.accept.1'), skipOffstage: false), findsNothing);
      });
      c.dispose();
    });
  });

  group('accept with times (issue 1)', () {
    testWidgets('the sheet at every size, agreed and slots, with a refusal under the times', (tester) async {
      for (final mode in ['agreed', 'slots']) {
        await expectNoLayoutErrors(
          tester,
          () => SingleChildScrollView(
            child: BookingAcceptTimesSheet(
              studentName: 'عبدالرحمن بن عبدالعزيز آل سعود القحطاني',
              times: const [PkdTime(6, '16:00'), PkdTime(2, '19:30'), PkdTime(4, '07:05')],
              timeMode: mode,
              freeSlots: const [PkdTime(3, '18:00'), PkdTime(5, '21:45')],
              onSubmit: (_) async => 'pkd_err_time_taken'.tr,
            ),
          ),
          act: (tester) async {
            await tester.ensureVisible(find.byKey(const ValueKey('pkd.accept_times.confirm')));
            await tester.tap(find.byKey(const ValueKey('pkd.accept_times.confirm')));
            await tester.pump();
            expect(find.byKey(const ValueKey('pkd.accept_times.error')), findsOneWidget);
          },
        );
      }
    });

    Future<_Rec> openFromList(WidgetTester tester, {Object? decideAnswer}) async {
      final rec = _Rec()
        ..answers['/api/v1/courses/4/packages/bookings'] = {
          // the row names its time mode (D-3101): without it (and no desk row) an individual booking is a one-tap accept
          'items': [_booking(1, 'requested', extra: {'can_accept': true, 'time_mode': 'slots'})],
          'total': 1,
          'counts': {'requested': 1},
        }
        ..answers['/api/v1/packages/11'] = _slotsPackage();
      if (decideAnswer != null) rec.answers[_decide] = decideAnswer;
      final c = PackageBookingsController(courseId: 4, api: PackagesDeskApi(transport: rec.call));
      addTearDown(c.dispose);
      await c.load();
      await tester.pumpWidget(layoutHost(SingleChildScrollView(child: PackageBookingsList(controller: c)), scale: 1));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('pkd.accept.1')));
      await tester.pumpAndSettle();
      expect(find.byType(BookingAcceptTimesSheet), findsOneWidget, reason: 'an individual booking with times opens the sheet');
      return rec;
    }

    testWidgets('unchanged times: the same accept as before (no times sent)', (tester) async {
      final rec = await openFromList(tester);
      await tester.tap(find.byKey(const ValueKey('pkd.accept_times.confirm')));
      await tester.pumpAndSettle();
      expect(rec.bodiesOf(_decide), [
        {'action': 'accept'}
      ]);
      expect(find.byType(BookingAcceptTimesSheet), findsNothing);
    });

    testWidgets('a moved slot is sent; only the free slots are offered', (tester) async {
      final rec = await openFromList(tester);
      await tester.tap(find.byKey(const ValueKey('pkd.accept_times.slot.0')));
      await tester.pumpAndSettle();
      expect(find.text(const PkdTime(4, '18:00').label), findsNothing, reason: 'a held slot is not offered');
      await tester.tap(find.text(const PkdTime(3, '18:00').label).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pkd.accept_times.confirm')));
      await tester.pumpAndSettle();
      final body = rec.bodiesOf(_decide).single as Map;
      expect(body['action'], 'accept');
      expect(body['times'], containsAll([
        {'day': 3, 'start': '18:00'},
        {'day': 2, 'start': '19:30'},
      ]));
    });

    testWidgets('409 time_taken is shown under the times and the sheet stays', (tester) async {
      await openFromList(tester, decideAnswer: const ApiException(statusCode: 409, message: 'x', code: 'time_taken'));
      await tester.tap(find.byKey(const ValueKey('pkd.accept_times.confirm')));
      await tester.pumpAndSettle();
      expect(find.byType(BookingAcceptTimesSheet), findsOneWidget);
      expect(find.text('pkd_err_time_taken'.tr), findsOneWidget);
    });

    testWidgets('agreed: a new day and time are sent; two classes at one time are refused before sending', (tester) async {
      List<PkdTime>? sent;
      var calls = 0;
      await tester.pumpWidget(layoutHost(
        Builder(
          builder: (context) => AppButton.primary(
            label: 'open',
            onPressed: () => showAppSheet<bool>(
              context,
              (_) => BookingAcceptTimesSheet(
                times: const [PkdTime(6, '16:00'), PkdTime(2, '19:30')],
                timeMode: 'agreed',
                pickTime: (_, _, {initial}) async => '16:00',
                onSubmit: (t) async {
                  calls++;
                  sent = t;
                  return null;
                },
              ),
            ),
          ),
        ),
        scale: 1,
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      // the second class to Sunday 16:00 = the first one: refused
      await tester.tap(find.byKey(const ValueKey('pkd.accept_times.day.1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(pkdWeekday(6)).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pkd.accept_times.time.1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pkd.accept_times.confirm')));
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(find.text('pkd_times_duplicate'.tr), findsOneWidget);
      // then Thursday 16:00
      await tester.tap(find.byKey(const ValueKey('pkd.accept_times.day.1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(pkdWeekday(3)).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pkd.accept_times.confirm')));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(sent, const [PkdTime(6, '16:00'), PkdTime(3, '16:00')]);
    });

    test('the api sends the confirmed times', () async {
      final rec = _Rec();
      await PackagesDeskApi(transport: rec.call).decide(11, 1, accept: true, times: const [PkdTime(3, '18:00')]);
      expect(rec.calls.single.body, {
        'action': 'accept',
        'times': [
          {'day': 3, 'start': '18:00'}
        ],
      });
    });
  });

  group('links (issues 7, 8)', () {
    test('the package and the course a package link names', () {
      // the push {type: package, id}
      expect(AppNavigator.packageLinkIds('package', null, {'type': 'package', 'id': '7'}), (packageId: 7, courseId: null));
      // the live event / a newer target
      expect(AppNavigator.packageLinkIds('package', 4, {'package_id': 7, 'course_id': 4}), (packageId: 7, courseId: 4));
      // a list tap: the related id is the package
      expect(AppNavigator.packageLinkIds('package', 7, const {}), (packageId: 7, courseId: null));
      // the attention action {type: package_requests, module: course_packages, course_id}
      expect(AppNavigator.packageLinkIds('course_packages', 4, {'type': 'package_requests', 'course_id': 4}), (packageId: null, courseId: 4));
      expect(AppNavigator.packageLinkIds('course_packages', 4, const {}), (packageId: null, courseId: 4));
    });

    testWidgets('the teacher lands on the course bookings: the course is asked from the package', (tester) async {
      final rec = _Rec()
        ..answers['/api/v1/packages/11'] = _slotsPackage()
        ..answers['/api/v1/courses/4/packages/bookings'] = {'items': [], 'total': 0, 'counts': {}};
      final names = <String?>[];
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(key, names));
      unawaited(openPackageBookingsLink(key.currentState!, packageId: 11, status: 'requested', api: PackagesDeskApi(transport: rec.call)));
      await tester.pump();
      await tester.pump();
      expect(rec.calls.first.path, '/api/v1/packages/11');
      expect(names, contains('/teacher/courses/4/bookings'));
      await tester.pumpWidget(const SizedBox());
      // nothing names a course: the notifications list
      final rec2 = _Rec();
      final key2 = GlobalKey<NavigatorState>();
      names.clear();
      await tester.pumpWidget(_app(key2, names));
      unawaited(openPackageBookingsLink(key2.currentState!, packageId: 12, api: PackagesDeskApi(transport: rec2.call)));
      await tester.pumpAndSettle();
      expect(names, contains('/notifications'));
    });

    test('My courses: the waiting requests per course from the attention item', () {
      AttentionItem item(Map<String, dynamic> m) => AttentionItem({'key': 'package_requests', 'tab': AttentionTabs.teacherPackageRequests, ...m});
      expect(teacherCoursePackageRequests([
        item({'count': 5, 'entity_id': 4, 'counts_by_course': {'4': 3, '9': 2}})
      ]), {4: 3, 9: 2});
      expect(teacherCoursePackageRequests([
        item({'count': 5, 'action': {'counts_by_course': [{'course_id': 4, 'count': 5}]}})
      ]), {4: 5});
      // an older server: only the oldest request's course, the number unknown
      expect(teacherCoursePackageRequests([item({'count': 5, 'entity_id': 4})]), {4: 0});
      expect(teacherCoursePackageRequests(const []), isEmpty);
      expect(teacherCourseRequestsRibbon(null), isNull);
      expect(teacherCourseRequestsRibbon(0), 'pkd_course_new_requests'.tr);
      expect(teacherCourseRequestsRibbon(3), pkdNewRequestsText(3));
    });
  });
}

Widget _app(GlobalKey<NavigatorState> key, List<String?> names) => ThemeConfigScope(
      provider: ThemeConfigProvider(api: ApiClient()),
      child: MaterialApp(
        navigatorKey: key,
        navigatorObservers: [_Names(names)],
        routes: {'/notifications': (_) => const Text('notifications')},
        home: const SizedBox(),
      ),
    );

class _Names extends NavigatorObserver {
  _Names(this.names);

  final List<String?> names;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => names.add(route.settings.name);
}
