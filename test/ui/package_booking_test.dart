// D-2955..2959: the student books the teacher's REAL packages — the offer read, the course card in every state, the
// weekly times picker (slots + agreed), the booking sheet's steps and its 409 time_taken recovery, the status block,
// the subject page's one primary action (a course sold by package never offers the platform booking) and the guest's
// "book this package" intent. Plain values; every screen size, ar / en, text scale 1.3.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/routing/pending_intent.dart';
import 'package:flutter_education_app/features/courses/course_space/course_packages_section.dart';
import 'package:flutter_education_app/features/courses/student/details/course_detail_screen.dart' show SubjectPrimary, subjectPrimaryAction;
import 'package:flutter_education_app/features/teachers/booking/package_booking_sheet.dart';
import 'package:flutter_education_app/features/teachers/booking/package_booking_status.dart';
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_education_app/features/teachers/booking/package_times_picker.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'layout_harness.dart';
import 'teachers_models_test.dart' show packageJson;

/// The six shapes: group centre / group agreed / individual centre slots / individual home slots / individual agreed
/// times / online one to one.
Map<String, dynamic> offerJson(String shape) => switch (shape) {
      'group_center' => {'group_type': 'group', 'place': 'center', 'place_address_hidden': true, 'area': 'حي النرجس', 'time_mode': 'fixed', 'approval': 'auto'},
      'group_agreed' => {'group_type': 'group', 'place': 'agreed', 'time_mode': 'fixed', 'approval': 'approve'},
      'ind_center_slots' => {
          'group_type': 'individual',
          'place': 'center',
          'place_address_hidden': true,
          'time_mode': 'slots',
          'weekly_sessions': 2,
          'time_slots': [
            {'day': 0, 'start': '16:00', 'taken': false},
            {'day': 2, 'start': '18:30', 'taken': true},
            {'day': 3, 'start': '17:00', 'taken': false},
            {'day': 5, 'start': '20:00', 'taken': false},
          ],
          'slots_free': 3,
          'approval': 'auto',
        },
      'ind_home_slots' => {
          'group_type': 'individual',
          'place': 'home',
          'time_mode': 'slots',
          'weekly_sessions': 1,
          'time_slots': [
            {'day': 6, 'start': '19:00', 'taken': false},
          ],
          'approval': 'approve',
        },
      'ind_agreed' => {'group_type': 'individual', 'place': 'agreed', 'time_mode': 'agreed', 'weekly_sessions': 3, 'approval': 'approve'},
      _ => {'group_type': 'individual', 'time_mode': 'agreed', 'weekly_sessions': 1, 'approval': 'approve'},
    };

const shapes = ['group_center', 'group_agreed', 'ind_center_slots', 'ind_home_slots', 'ind_agreed', 'online_one'];

Map<String, dynamic> pkgJson(int id, String shape, {Map<String, dynamic>? mine, String state = 'open', double price = 450}) => {
      ...packageJson(),
      'id': id,
      'title': 'البيت — باقة الكيمياء للمراجعة النهائية قبل الاختبار $id',
      'course_id': 4,
      'mode': shape == 'online_one' ? 'live' : 'in_person',
      'place': shape.contains('home') ? 'home' : 'center',
      'needs_approval': offerJson(shape)['approval'] == 'approve',
      'state': state,
      'schedule': null,
      'review_status': null,
      'status': 'published',
      'final_price': price,
      'currency': 'SAR',
      'offer': offerJson(shape),
      'my_enrollment': ?mine,
    };

BkPackage bk(int id, String shape, {Map<String, dynamic>? mine, String state = 'open'}) => BkPackage.fromJson(pkgJson(id, shape, mine: mine, state: state));

void main() {
  setUp(() => AppConfig.lang = 'en');

  group('the offer', () {
    test('reads the six shapes', () {
      final s = bk(1, 'ind_center_slots');
      expect(s.offer!.picksSlots, isTrue);
      expect(s.offer!.timesNeeded, 2);
      expect(s.offer!.freeTimes, [const BkTime(0, '16:00'), const BkTime(3, '17:00'), const BkTime(5, '20:00')]);
      expect(bk(2, 'ind_agreed').offer!.proposesTimes, isTrue);
      expect(bk(2, 'ind_agreed').approves, isTrue, reason: 'by-agreement times always need the teacher (D-2936)');
      expect(bk(3, 'group_center').offer!.studentPicksTimes, isFalse);
      expect(bk(3, 'group_center').approves, isFalse);
      expect(BkPackage.fromJson({...packageJson(), 'id': 9}).offer, isNull, reason: 'an older server: no offer');
    });

    test('my booking: times, the decline reason, a parent', () {
      final p = bk(1, 'ind_agreed', mine: {
        'status': 'declined',
        'times': [
          {'day': 1, 'start': '17:00'},
          {'day': 9, 'start': '17:00'},
        ],
        'decline_reason': 'الوقت ما يناسبني',
        'by_parent': true,
      });
      expect(p.mine!.times, [const BkTime(1, '17:00')], reason: 'an impossible day is dropped');
      expect(p.mine!.declineReason, 'الوقت ما يناسبني');
      expect(p.mine!.byParent, isTrue);
    });

    test('the cheapest OPEN package is the header price', () {
      final l = BkCoursePackages.fromJson({
        'sells_by_package': true,
        'items': [pkgJson(1, 'group_center', price: 300), pkgJson(2, 'ind_agreed', price: 120, state: 'closed'), pkgJson(3, 'ind_agreed', price: 200)],
      });
      expect(l.cheapestOpen!.id, 3);
      expect(BkCoursePackages.fromJson({'sells_by_package': true, 'items': [pkgJson(2, 'ind_agreed', state: 'closed')]}).cheapestOpen, isNull);
    });

    test('409 time_taken carries the lost times', () {
      final e = ApiException(statusCode: 409, message: 'x', code: 'time_taken', body: {
        'detail': {
          'code': 'time_taken',
          'taken': [
            {'day': 0, 'start': '16:00'},
          ],
        },
      });
      expect(bkTakenTimes(e), [const BkTime(0, '16:00')]);
      expect(bkBookingErrorText(e), 'pkb_err_time_taken'.tr);
    });
  });

  group('times', () {
    test('what is still missing', () {
      final o = bk(1, 'ind_center_slots').offer!;
      expect(bkTimesProblem(o, const []), isNotNull);
      expect(bkTimesProblem(o, const [BkTime(0, '16:00'), BkTime(3, '17:00')]), isNull);
      expect(bkTimesProblem(o, const [BkTime(0, '16:00'), BkTime(2, '18:30')]), isNotNull, reason: 'a taken slot');
      final a = bk(2, 'ind_agreed').offer!;
      expect(bkTimesProblem(a, const [BkTime(0, '16:00'), BkTime(0, '16:00'), BkTime(1, '17:00')]), 'pkb_times_twice'.tr);
      expect(bkTimesProblem(a, const [BkTime(0, '16:00'), null, BkTime(1, '17:00')]), isNotNull);
    });

    testWidgets('the slots picker takes exactly the weekly number', (t) async {
      var picked = <BkTime?>[];
      final o = bk(1, 'ind_center_slots').offer!;
      await t.pumpWidget(layoutHost(StatefulBuilder(
          builder: (c, set) => SingleChildScrollView(child: PackageTimesPicker(offer: o, times: picked, onChanged: (v) => set(() => picked = v)))), scale: 1));
      await t.tap(find.byKey(const ValueKey('pkb.slot.0@16:00')));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('pkb.slot.2@18:30')));
      await t.pump();
      expect(picked, [const BkTime(0, '16:00')], reason: 'a taken time cannot be picked');
      await t.tap(find.byKey(const ValueKey('pkb.slot.3@17:00')));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('pkb.slot.5@20:00')));
      await t.pump();
      expect(picked.length, 2, reason: 'no third time once two are picked');
    });

    testWidgets('no overflow: slots, refused times and agreed rows', (t) async {
      final s = bk(1, 'ind_center_slots').offer!;
      final a = bk(2, 'ind_agreed').offer!;
      await expectNoLayoutErrors(
          t,
          () => SingleChildScrollView(
                child: Column(children: [
                  PackageTimesPicker(offer: s, times: const [BkTime(0, '16:00')], refused: const [BkTime(5, '20:00')], onChanged: (_) {}),
                  PackageTimesPicker(offer: a, times: const [BkTime(6, '22:30'), null], onChanged: (_) {}),
                ]),
              ));
    });
  });

  group('the course card', () {
    final states = <String, Map<String, dynamic>?>{
      'book': null,
      'requested': {'status': 'requested'},
      'approved': {'status': 'approved'},
      'declined': {'status': 'declined', 'decline_reason': 'المجموعة اكتملت هذا الفصل، جرّب الباقة الفردية'},
      'holding': {'status': 'pending_payment', 'hold_until': '2030-01-01T00:00:00'},
      'active': {'status': 'active'},
      'waitlisted': {'status': 'waitlisted', 'position': 2},
    };

    testWidgets('one button by state, the real type / place / times', (t) async {
      Future<void> pumpCard(BkPackage p) async {
        await t.pumpWidget(layoutHost(SingleChildScrollView(child: CoursePackageCard(package: p.package, booking: p, onBook: () {})), scale: 1));
      }

      await pumpCard(bk(1, 'group_center'));
      expect(find.byKey(const ValueKey('course.package.book.1')), findsOneWidget);
      expect(find.textContaining('pkb_type_group'.tr), findsOneWidget);
      expect(find.textContaining('pkb_place_center'.tr), findsOneWidget);
      await pumpCard(bk(2, 'ind_agreed'));
      expect(find.byKey(const ValueKey('course.package.ask.2')), findsOneWidget, reason: 'by-agreement times: a request');
      expect(find.textContaining('pkb_times_agreed'.tr), findsOneWidget);
      await pumpCard(bk(3, 'ind_center_slots', mine: {'status': 'approved'}));
      expect(find.byKey(const ValueKey('course.package.pay.3')), findsOneWidget);
      await pumpCard(bk(4, 'group_center', mine: {'status': 'pending_payment'}));
      expect(find.byKey(const ValueKey('course.package.hold.4')), findsOneWidget);
      await pumpCard(bk(5, 'ind_agreed', mine: states['declined']));
      expect(find.byKey(const ValueKey('course.package.reason.5')), findsOneWidget);
      expect(find.byKey(const ValueKey('course.package.ask.5')), findsOneWidget);
      await pumpCard(bk(6, 'group_center', mine: {'status': 'active'}));
      expect(find.byKey(const ValueKey('course.package.open.6')), findsOneWidget);
    });

    testWidgets('no overflow in any state and shape', (t) async {
      final list = BkCoursePackages.fromJson({
        'sells_by_package': true,
        'items': [
          for (final (i, s) in shapes.indexed) pkgJson(10 + i, s),
          for (final (i, e) in states.entries.indexed) pkgJson(30 + i, shapes[i % shapes.length], mine: e.value),
        ],
      });
      await expectNoLayoutErrors(
          t,
          () => SingleChildScrollView(
                child: CoursePackagesView(list: list.list, offers: list.byId, onBook: (_) {}),
              ));
    });

    testWidgets('a course sold by package with nothing open: one calm note', (t) async {
      final list = BkCoursePackages.fromJson({'sells_by_package': true, 'items': [pkgJson(1, 'group_center', state: 'closed')]});
      await t.pumpWidget(layoutHost(CoursePackagesView(list: list.list, offers: list.byId, onBook: (_) {}), scale: 1));
      expect(find.text('pkb_not_open'.tr), findsOneWidget);
    });
  });

  group('the booking sheet', () {
    test('the steps of each shape', () {
      expect(bkStepsFor(bk(1, 'group_center')), [BkStep.confirm]);
      expect(bkStepsFor(bk(1, 'group_agreed')), [BkStep.details, BkStep.confirm]);
      expect(bkStepsFor(bk(1, 'ind_center_slots')), [BkStep.times, BkStep.confirm]);
      expect(bkStepsFor(bk(1, 'ind_home_slots')), [BkStep.times, BkStep.details, BkStep.confirm]);
      expect(bkStepsFor(bk(1, 'ind_agreed')), [BkStep.times, BkStep.details, BkStep.confirm]);
      expect(bkStepsFor(bk(1, 'online_one')), [BkStep.times, BkStep.details, BkStep.confirm]);
      expect(bkStepsFor(bk(1, 'ind_agreed', mine: {'status': 'approved'})), [BkStep.confirm], reason: 'accepted: pay only');
    });

    test('each shape books end to end: a request or the payment, with the times and details sent', () async {
      for (final s in shapes) {
        BkBookingChoice? sent;
        final p = bk(1, s);
        final k = PackageBookingController(p, prefillName: 'سارة', prefillPhone: '0550000000', enroll: (c) async {
          sent = c;
          return PackageEnrollResult.fromJson(p.approves ? {'status': 'requested'} : {'status': 'pending_payment', 'checkout': {'url': 'https://pay.example/x'}});
        });
        if (k.step == BkStep.times) {
          k.setTimes(p.offer!.picksSlots ? p.offer!.freeTimes.take(p.offer!.timesNeeded).toList() : [for (var i = 0; i < p.offer!.timesNeeded; i++) BkTime(i, '17:00')]);
        }
        if (k.steps.contains(BkStep.details)) k.address.text = 'الرياض، حي الياسمين';
        PackageEnrollResult? r;
        for (var i = 0; i < 4 && r == null; i++) {
          r = await k.next();
        }
        expect(r, isNotNull, reason: s);
        expect(r!.requested, p.approves, reason: s);
        expect(sent!.times.length, p.offer!.studentPicksTimes ? p.offer!.timesNeeded : 0, reason: s);
        expect(sent!.contact != null, k.steps.contains(BkStep.details), reason: s);
        expect(k.primaryLabel, p.approves ? 'pkb_send_request'.tr : 'pkb_go_pay'.tr, reason: s);
        k.dispose();
      }
    });

    test('409 time_taken: reload, mark the lost time, back on the times step', () async {
      final p = bk(1, 'ind_center_slots');
      var calls = 0;
      final k = PackageBookingController(p, enroll: (c) async {
        calls++;
        if (calls == 1) {
          throw ApiException(statusCode: 409, message: 'x', code: 'time_taken', body: {
            'detail': {
              'code': 'time_taken',
              'taken': [
                {'day': 0, 'start': '16:00'},
              ],
            },
          });
        }
        return PackageEnrollResult.fromJson({'status': 'pending_payment', 'checkout': {'url': 'https://pay.example/x'}});
      }, reload: () async => p);
      k.setTimes(const [BkTime(0, '16:00'), BkTime(3, '17:00')]);
      await k.next();
      expect(k.step, BkStep.confirm);
      expect(await k.next(), isNull);
      expect(k.step, BkStep.times);
      expect(k.refused, contains(const BkTime(0, '16:00')));
      expect(k.times, [const BkTime(3, '17:00')]);
      expect(k.error, 'pkb_err_time_taken'.tr);
      k.setTimes(const [BkTime(3, '17:00'), BkTime(5, '20:00')]);
      await k.next();
      expect(await k.next(), isNotNull);
      k.dispose();
    });

    testWidgets('no overflow: every step of every shape', (t) async {
      for (final s in shapes) {
        final p = bk(1, s);
        for (final step in bkStepsFor(p)) {
          final k = PackageBookingController(p, prefillName: 'عبدالرحمن بن عبدالعزيز آل سعود', prefillPhone: '0550000000');
          k.index = k.steps.indexOf(step);
          if (step == BkStep.confirm && p.offer!.studentPicksTimes) k.setTimes([for (var i = 0; i < p.offer!.timesNeeded; i++) BkTime(i, '17:30')]);
          await expectNoLayoutErrors(t, () => PackageBookingSheetView(controller: k, onNext: () {}, coupon: const SizedBox(height: 48)));
          k.dispose();
        }
      }
    });
  });

  group('the status block', () {
    testWidgets('times, the address once allowed, the reason', (t) async {
      await t.pumpWidget(layoutHost(PackageBookingStatus(package: bk(1, 'ind_center_slots', mine: {'status': 'requested', 'times': [{'day': 0, 'start': '16:00'}]})), scale: 1));
      expect(find.byKey(const ValueKey('pkb.status.times')), findsOneWidget);
      expect(find.byKey(const ValueKey('pkb.status.hidden')), findsOneWidget);
      final open = BkPackage.fromJson({
        ...pkgJson(2, 'group_center', mine: {'status': 'active'}),
        'offer': {...offerJson('group_center'), 'place_address': 'الرياض، طريق الملك فهد، مركز الفهيم', 'place_address_hidden': false},
      });
      await t.pumpWidget(layoutHost(PackageBookingStatus(package: open), scale: 1));
      expect(find.byKey(const ValueKey('pkb.status.hidden')), findsNothing);
      expect(find.textContaining('مركز الفهيم'), findsOneWidget);
      expect(bkStatusShows(bk(3, 'group_center')), isFalse);
    });

    testWidgets('no overflow in every status', (t) async {
      for (final st in kBkStatusShown) {
        final p = bk(1, 'ind_agreed', mine: {
          'status': st,
          'times': [
            {'day': 3, 'start': '21:30'},
            {'day': 4, 'start': '07:00'},
            {'day': 6, 'start': '13:30'},
          ],
          'decline_reason': 'أعتذر، هذه الأوقات لا تناسب جدولي في هذا الفصل، ممكن نختار أوقاتاً أخرى؟',
          'by_parent': true,
        });
        await expectNoLayoutErrors(t, () => SingleChildScrollView(child: PackageBookingStatus(package: p)));
      }
    });
  });

  group('the subject page', () {
    test('a course sold by package never offers the platform booking', () {
      SubjectPrimary of({bool byPackage = true, bool open = true, bool bookable = true, bool mine = false, bool note = false}) => subjectPrimaryAction(
          sellsByPackage: byPackage, anyPackageOpen: open, hasBooking: mine, bookable: bookable, canEnroll: true, entryGate: false, bookingNote: note);
      expect(of(), SubjectPrimary.choosePackage, reason: 'bookable subject, still the packages');
      expect(of(open: false), SubjectPrimary.none, reason: 'nothing open: no primary button');
      expect(of(note: true), SubjectPrimary.none);
      expect(of(byPackage: false), SubjectPrimary.bookSubject, reason: 'other courses keep today');
      expect(of(byPackage: false, bookable: false), SubjectPrimary.join);
      expect(of(byPackage: false, mine: true), SubjectPrimary.none);
    });
  });

  group('a guest books a package', () {
    test('the intent rides on bookCourse and hands the package to the course page once', () async {
      SharedPreferences.setMockInitialValues({});
      await PendingIntent.save(PendingIntent.forPackage('4', 12));
      final i = await PendingIntent.take();
      expect(i!.kind, PendingIntentKind.bookCourse);
      expect(i.id, '4');
      expect(PendingIntent.takeResumedPackage('5'), isNull);
      expect(PendingIntent.takeResumedPackage('4'), 12);
      expect(PendingIntent.takeResumedPackage('4'), isNull, reason: 'once');
    });
  });
}
