// A parent and a teacher's package (D-2965 – D-2969): the models read from payloads written per the contract, the
// booking card in every status, the list (empty, one, many, long names, a child no longer linked), the course
// packages and the booking steps, at 320 px and wide, ar / en, text 1.3; and, over the fake server, «ادفع الحين»
// posts `enroll` with the child's `student_id` and the card then reads «مدفوع ومؤكد».
// Fix round F4: package payments in the payments list, Cancel beside Pay (a paid booking warns: no refund), the
// Saudi wording, an empty by-agreement proposal (Next waits), who booked it, the contact (shown, edited with the
// child's id, home fields, prefilled after a decline), pay-by / queue place, the live refresh in every status, the
// booking entry with `booking` off.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/parent/pa_kit.dart' show paFmt;
import 'package:flutter_education_app/features/parent/pay/pa_book_page.dart' show paBookEntryOn;
import 'package:flutter_education_app/features/parent/pay/pa_payments_page.dart';
import 'package:flutter_education_app/utils/live_events.dart';
import 'package:flutter_education_app/features/parent/pay/pa_package_card.dart';
import 'package:flutter_education_app/features/parent/pay/pa_packages_api.dart';
import 'package:flutter_education_app/features/parent/pay/pa_packages_page.dart';
import 'package:flutter_education_app/design/app_bidi.dart' show phoneText;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import 'layout_harness.dart';

const _long = 'باقة الكيمياء العضوية المكثفة للمراجعة النهائية قبل الاختبارات مع حل نماذج الأعوام السابقة كاملة';

Map<String, dynamic> _booking(int id, String status, {String? reason, bool pay = false, bool cancel = false, String teacher = 'أ. سارة العتيبي'}) => {
      'enrollment_id': id,
      'status': status,
      'created_at': '2026-12-20T10:00:00',
      'approved_at': status == 'requested' ? null : '2026-12-21T10:00:00',
      'paid_at': status == 'active' ? '2026-12-22T10:00:00' : null,
      'hold_until': status == 'pending_payment' ? '2026-12-25T18:30:00Z' : null,
      'times': [
        {'day': 6, 'start': '16:00'},
        {'day': 1, 'start': '17:30'},
      ],
      'decline_reason': reason,
      'by_parent': true,
      'package': {
        'id': 100 + id,
        'title': id == 1 ? _long : 'البيت',
        'mode': 'in_person',
        'place': 'home',
        'group_type': 'individual',
        'time_mode': 'slots',
        'weekly_sessions': 2,
        'sessions_count': 8,
        'session_minutes': 60,
        'price': 600,
        'final_price': 540,
        'currency': 'SAR',
        'place_address': status == 'active' ? 'الرياض، حي النرجس، شارع الأمير سعود بن محمد بن مقرن، بجوار المسجد' : null,
      },
      'course': {'id': 9, 'name_ar': 'الكيمياء', 'name_en': 'Chemistry'},
      'teacher': {'user_id': 5, 'name': teacher, 'avatar_url': null},
      'can_pay': pay,
      'can_cancel': cancel,
      'next_session': status == 'active' ? '2026-12-27T13:00:00Z' : null,
    };

List<Map<String, dynamic>> _all() => [
      _booking(1, 'requested', cancel: true),
      _booking(2, 'approved', pay: true, cancel: true),
      _booking(3, 'pending_payment', pay: true, cancel: true),
      _booking(4, 'offered', pay: true),
      _booking(5, 'active', teacher: 'الأستاذ عبدالرحمن بن عبدالعزيز بن محمد آل الشيخ'),
      _booking(6, 'waitlisted', cancel: true),
      _booking(7, 'declined', reason: 'المواعيد المطلوبة كلها محجوزة هذا الفصل، أقترح باقة المركز الجماعية بدلها'),
      _booking(8, 'cancelled'),
      _booking(9, 'expired'),
      _booking(10, 'refund_due'),
    ];

Map<String, dynamic> _offer({String timeMode = 'slots', String approval = 'approve', String? status, String place = 'home', Map<String, dynamic>? contact}) => {
      'id': 31,
      'title': 'البيت',
      'description': 'حصص انفرادية في بيت الطالب',
      'mode': 'in_person',
      'place': 'home',
      'sessions_count': 8,
      'session_minutes': 60,
      'price': 600,
      'final_price': 600,
      'currency': 'SAR',
      'seats_left': 3,
      'full': false,
      'is_open': true,
      'needs_contact': true,
      'needs_approval': false,
      'teacher': {'user_id': 5, 'name': 'أ. سارة'},
      'my_enrollment': status == null ? null : {'status': status, 'times': [], 'decline_reason': 'مشغول', 'contact': contact},
      'offer': {
        'group_type': 'individual',
        'place': place,
        'place_address': null,
        'place_address_hidden': true,
        'area': {'name_ar': 'حي النرجس', 'name_en': 'Al Narjis'},
        'time_mode': timeMode,
        'weekly_sessions': 2,
        'time_slots': [
          {'day': 6, 'start': '16:00', 'taken': false},
          {'day': 0, 'start': '16:00', 'taken': true},
          {'day': 1, 'start': '17:30', 'taken': false},
          {'day': 3, 'start': '18:00', 'taken': false},
        ],
        'slots_free': 3,
        'approval': approval,
        'tz': 'Asia/Riyadh',
      },
    };

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('models', () {
    test('bookings: order, times, reason, place, actions', () {
      final d = PaChildBookings.fromJson({'items': _all(), 'total': 10});
      expect(d.total, 10);
      expect(d.items.first.order, 0); // what waits for the parent first
      expect(d.items.take(3).map((b) => b.status).toSet(), {'approved', 'pending_payment', 'offered'});
      final declined = d.items.firstWhere((b) => b.status == 'declined');
      expect(declined.declineReason, contains('المواعيد'));
      final paid = d.items.firstWhere((b) => b.status == 'active');
      expect(paid.package.placeAddress, isNotNull);
      expect(paid.nextSession, isNotNull);
      expect(paid.times, [const PaTime(6, '16:00'), const PaTime(1, '17:30')]);
      expect(paid.package.shape.individual, isTrue);
      expect(paid.package.shape.place, 'home');
      expect(paid.package.finalPrice, 540);
      expect(d.items.firstWhere((b) => b.status == 'approved').canPay, isTrue);
      expect(d.count({'requested', 'waitlisted'}), 2);
      AppConfig.lang = 'en';
      expect(paid.courseName, 'Chemistry');
      AppConfig.lang = 'ar';
      expect(paid.courseName, 'الكيمياء');
    });

    test('a course package: the offer block wins, the action follows the state', () {
      final p = PaOfferPackage.fromJson(_offer());
      expect(p.shape.needsTimes, isTrue);
      expect(p.slots.length, 4);
      expect(p.freeSlots, 3);
      expect(p.placeAddress, isNull); // hidden until the teacher accepts
      expect(p.asksApproval, isTrue);
      expect(paOfferAction(p), PaOfferAction.request);
      expect(paOfferAction(PaOfferPackage.fromJson(_offer(approval: 'auto'))), PaOfferAction.book);
      // by agreement: the teacher always approves first (D-2936)
      expect(PaOfferPackage.fromJson(_offer(timeMode: 'agreed', approval: 'auto')).asksApproval, isTrue);
      expect(paOfferAction(PaOfferPackage.fromJson(_offer(status: 'approved'))), PaOfferAction.pay);
      expect(paOfferAction(PaOfferPackage.fromJson(_offer(status: 'requested'))), PaOfferAction.waiting);
      expect(paOfferAction(PaOfferPackage.fromJson(_offer(status: 'active'))), PaOfferAction.booked);
    });

    test('an older package view without the offer block still reads', () {
      final p = PaOfferPackage.fromJson({'id': 1, 'title': 'x', 'mode': 'in_person', 'place': 'center', 'arrange_with_student': false, 'price': 0});
      expect(p.shape.place, 'center');
      expect(p.shape.needsTimes, isFalse);
      expect(p.isFree, isTrue);
      expect(PaOfferPackage.fromJson({'id': 2, 'mode': 'in_person', 'arrange_with_student': true}).shape.place, 'agreed');
    });

    test('package courses: only the ones sold by package', () {
      final l = PaPackageCourse.listOf({
        'items': [
          {'id': 1, 'name_ar': 'الكيمياء', 'sells_by_package': true, 'teacher': {'name': 'سارة'}, 'final_price': 300, 'currency': 'SAR'},
          {'id': 2, 'name_ar': 'الفيزياء', 'sells_by_package': false},
        ],
      });
      expect(l.map((c) => c.id), [1]);
      expect(l.first.teacherName, 'سارة');
    });
  });

  group('layout', () {
    final all = PaChildBookings.fromJson({'items': _all()});
    for (final b in all.items) {
      testWidgets('card: ${b.status}', (tester) async {
        await expectNoLayoutErrors(
          tester,
          () => SingleChildScrollView(child: PaPackageCard(booking: b, onPay: () async {}, onCancel: () async {})),
        );
      });
    }

    testWidgets('list: many, long names', (tester) async {
      await expectNoLayoutErrors(tester, () => PaPackagesView(childId: 7, childName: 'ريم عبدالله محمد العبدالكريم', data: all, onBook: () {}));
    });

    testWidgets('list: one', (tester) async {
      await expectNoLayoutErrors(
          tester, () => PaPackagesView(childId: 7, childName: 'ريم', data: PaChildBookings.fromJson({'items': [_booking(2, 'approved', pay: true)]}), onBook: () {}));
    });

    testWidgets('list: empty, unlinked, error, loading', (tester) async {
      await expectNoLayoutErrors(tester, () => PaPackagesView(childId: 7, childName: 'ريم', data: const PaChildBookings(), onBook: () {}));
      await expectNoLayoutErrors(tester, () => PaPackagesView(childId: 7, childName: 'ريم', data: const PaChildBookings(unlinked: true)));
      await expectNoLayoutErrors(tester, () => PaPackagesView(childId: 7, childName: 'ريم', data: null, error: 'تعذر التحميل', onRetry: () {}));
      await expectNoLayoutErrors(tester, () => const PaPackagesView(childId: 7, childName: 'ريم', data: null, loading: true));
    });

    testWidgets('a course package in every state', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => ListView(children: [
          for (final o in [_offer(), _offer(approval: 'auto'), _offer(status: 'approved'), _offer(status: 'requested'), _offer(status: 'declined')])
            PaOfferCard(package: PaOfferPackage.fromJson(o), onAction: () async {}),
        ]),
      );
    });

    testWidgets('times: the teacher\'s slots and the child\'s own', (tester) async {
      final p = PaOfferPackage.fromJson(_offer());
      await expectNoLayoutErrors(
        tester,
        () => ListView(children: [
          PaSlotPicker(slots: p.slots, picked: const [PaTime(6, '16:00')], weekly: 2, onChanged: (_) {}),
          PaTimesProposer(weekly: 2, initial: const [PaTime(6, '16:00'), PaTime(6, '16:00')], onChanged: (_) {}),
          PaTimesProposer(weekly: 3, onChanged: (_) {}),
        ]),
      );
    });

    testWidgets('booking steps: times → details → confirm', (tester) async {
      final p = PaOfferPackage.fromJson(_offer());
      await expectNoLayoutErrors(tester, () => PaPackageBookPage(package: p, childId: 7, childName: 'ريم'), scaffold: false);
      await expectNoLayoutErrors(
        tester,
        () => PaPackageBookPage(package: PaOfferPackage.fromJson(_offer(timeMode: 'agreed')), childId: 7, childName: 'ريم'),
        scaffold: false,
      );
    });
  });

  testWidgets('pay now posts enroll with the child, then the card reads paid', (tester) async {
    AppConfig.lang = 'ar';
    mockRequestPlugins();
    var paid = false;
    Object? sent;
    final api = FakeApi({
      'GET /api/v1/parent/children/7/packages': (_) => {
            'items': [paid ? _booking(2, 'active') : _booking(2, 'approved', pay: true, cancel: true)],
            'total': 1,
          },
      'POST /api/v1/packages/102/enroll': (o) {
        sent = o.data;
        paid = true;
        return {'status': 'active', 'position': null, 'checkout': null};
      },
    }, latency: const Duration(milliseconds: 5), fallback: (_) => const FakeResponse(200, {'items': []}))
      ..install();
    addTearDown(api.uninstall);
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(layoutHost(const PaPackagesPage(childId: 7), scaffold: false, scale: 1));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final pay = find.byKey(const ValueKey('pkp.booking.2.pay'));
    expect(pay, findsOneWidget);
    await tester.tap(pay);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    // round 2: the amount is said first, then the confirm button pays
    await tester.tap(find.text('pkp_pay_now'.tr).last);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final body = sent is String ? jsonDecode(sent as String) : sent;
    expect((body as Map)['student_id'], 7);
    expect(body['intent'], 'pay');
    expect(find.text('pkp_st_active'.tr), findsWidgets);
    expect(find.byKey(const ValueKey('pkp.booking.2.pay')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  group('F4 fixes', () {
    Future<void> settle(WidgetTester tester, [int n = 12]) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    void wide(WidgetTester tester) {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
    }

    test('3: the Saudi wording', () {
      AppConfig.lang = 'ar';
      expect('pkp_pay_now'.tr, 'ادفع الحين');
      expect('pkp_agreed_hint'.tr, contains('يأكّدها'));
      final sync = jsonDecode(File('sync/translation_alfaheem.json').readAsStringSync()) as Map<String, dynamic>;
      expect((sync['pkp_pay_now'] as Map)['ar'], 'ادفع الحين');
      for (final k in ['pkp_cancel_booking', 'pkp_cancel_paid_confirm', 'pkp_by_name', 'pkp_pay_by_accept', 'pkp_wait_position', 'pkp_contact_title', 'pkp_pay_kind']) {
        expect(sync[k], isA<Map>(), reason: k);
        expect((sync[k] as Map)['base_ar'], isNotEmpty, reason: k);
        expect((translation[k] as Map)['en'], isNotEmpty, reason: k);
      }
    });

    test('5: who booked it comes from booked_by_me / booked_by_name, never by_parent alone', () {
      AppConfig.lang = 'ar';
      final none = PaChildBooking.fromJson(_booking(1, 'requested')); // by_parent: true, no booked_by_*
      expect(none.bookedByLabel, isNull);
      final mine = PaChildBooking.fromJson({..._booking(1, 'requested'), 'booked_by_me': true});
      expect(mine.bookedByLabel, 'pkp_by_you'.tr);
      final other = PaChildBooking.fromJson({..._booking(1, 'requested'), 'booked_by_me': false, 'booked_by_name': 'أم ريم'});
      expect(other.bookedByLabel, contains('أم ريم'));
      expect(other.bookedByLabel, isNot('pkp_by_you'.tr));
    });

    test('7: the deadline to pay, the place in the queue, can_pay from the server', () {
      final approved = PaChildBooking.fromJson(_booking(2, 'approved', pay: true));
      expect(approved.payDeadline, DateTime.utc(2026, 12, 24, 10)); // 72 h after the acceptance (D-2939)
      final told = PaChildBooking.fromJson({..._booking(2, 'approved', pay: true), 'pay_by': '2026-12-23T08:00:00Z'});
      expect(told.payDeadline, DateTime.utc(2026, 12, 23, 8));
      final paying = PaChildBooking.fromJson(_booking(3, 'pending_payment', pay: true));
      expect(paying.payDeadline, DateTime.utc(2026, 12, 25, 18, 30));
      expect(PaChildBooking.fromJson(_booking(5, 'active')).payDeadline, isNull);
      expect(PaChildBooking.fromJson({..._booking(6, 'waitlisted'), 'position': 3}).position, 3);
      // the server's can_pay decides: approved but can_pay false draws no Pay
      expect(PaChildBooking.fromJson(_booking(2, 'approved')).canPay, isFalse);
    });

    test('8: the booking entry stays with `booking` off while packages are on', () {
      final before = AppConfig.disableList;
      addTearDown(() => AppConfig.disableList = before);
      AppConfig.disableList = ['booking'];
      expect(paBookEntryOn(), isTrue);
      AppConfig.disableList = ['booking', 'packages'];
      expect(paBookEntryOn(), isFalse);
      AppConfig.disableList = [];
      expect(paBookEntryOn(), isTrue);
    });

    test('9: the alerts page has no package branch left', () {
      final src = File('lib/features/parent/parent_alerts_page.dart').readAsStringSync();
      expect(src.contains('PaPackagesPage'), isFalse);
      expect(src.contains('_isPackage'), isFalse);
    });

    testWidgets('2 + 6 + 7: Pay and Cancel together, the contact, pay-by and the queue place', (tester) async {
      AppConfig.lang = 'ar';
      final contact = {'name': 'أم ريم', 'phone': '0551234567', 'address': 'حي النرجس، شارع ١٢', 'landmark': 'بجوار المسجد', 'notes': 'الدور الثاني'};
      final approved = PaChildBooking.fromJson({..._booking(2, 'approved', pay: true, cancel: true), 'contact': contact, 'booked_by_me': true});
      final queued = PaChildBooking.fromJson({..._booking(6, 'waitlisted', cancel: true), 'position': 2});
      await tester.pumpWidget(layoutHost(
        ListView(children: [
          PaPackageCard(booking: approved, onPay: () async {}, onCancel: () async {}, onEditContact: () async {}),
          PaPackageCard(booking: queued, onPay: () async {}, onCancel: () async {}),
        ]),
        scale: 1,
      ));
      await tester.pump();
      expect(find.byKey(const ValueKey('pkp.booking.2.pay')), findsOneWidget);
      expect(find.byKey(const ValueKey('pkp.booking.2.cancel')), findsOneWidget); // no longer hidden by Pay
      expect(find.text('pkp_cancel_booking'.tr), findsOneWidget);
      expect(find.text('pkp_cancel_request'.tr), findsOneWidget); // the waiting one withdraws a request
      expect(find.textContaining(phoneText('0551234567')), findsOneWidget);
      expect(find.text('بجوار المسجد'), findsOneWidget);
      expect(find.byKey(const ValueKey('pkp.contact.edit')), findsOneWidget); // home: editable
      expect(find.textContaining('pkp_pay_by_accept'.tr.split('{when}').first), findsOneWidget);
      expect(find.textContaining(appNumber(2)), findsWidgets);
      expect(find.text(paFmt('pkp_wait_position', {'n': appNumber(2)})), findsOneWidget);
      expect(find.text('pkp_by_you'.tr), findsOneWidget);
    });

    testWidgets('2: cancelling a paid booking warns that nothing is refunded by itself', (tester) async {
      AppConfig.lang = 'ar';
      mockRequestPlugins();
      Object? left;
      final api = FakeApi({
        'GET /api/v1/parent/children/7/packages': (_) => {'items': [_booking(5, 'active', cancel: true)], 'total': 1},
        'POST /api/v1/packages/105/leave': (o) {
          left = o.data;
          return {'status': 'cancelled', 'refund': 'none'};
        },
      }, latency: const Duration(milliseconds: 5), fallback: (_) => const FakeResponse(200, {'items': []}))
        ..install();
      addTearDown(api.uninstall);
      wide(tester);
      await tester.pumpWidget(layoutHost(const PaPackagesPage(childId: 7), scaffold: false, scale: 1));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('pkp.booking.5.cancel')));
      await settle(tester);
      expect(find.text('pkp_cancel_paid_confirm'.tr), findsOneWidget);
      await tester.tap(find.text('pkp_cancel_booking'.tr).last);
      await settle(tester, 20);
      final body = left is String ? jsonDecode(left as String) : left;
      expect((body as Map)['student_id'], 7);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('6: editing the contact sends PUT …/enrollment/contact with the child', (tester) async {
      AppConfig.lang = 'ar';
      mockRequestPlugins();
      Object? put;
      final contact = {'name': 'أم ريم', 'phone': '0551234567', 'address': 'حي النرجس، شارع ١٢'};
      final api = FakeApi({
        'GET /api/v1/parent/children/7/packages': (_) => {'items': [{..._booking(2, 'approved', pay: true, cancel: true), 'contact': contact}], 'total': 1},
        'PUT /api/v1/packages/102/enrollment/contact': (o) {
          put = o.data;
          return {'contact': contact};
        },
      }, latency: const Duration(milliseconds: 5), fallback: (_) => const FakeResponse(200, {'items': []}))
        ..install();
      addTearDown(api.uninstall);
      wide(tester);
      await tester.pumpWidget(layoutHost(const PaPackagesPage(childId: 7), scaffold: false, scale: 1));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('pkp.contact.edit')));
      await settle(tester);
      expect(find.byKey(const ValueKey('pkp.contact.landmark')), findsOneWidget);
      await tester.enterText(find.descendant(of: find.byKey(const ValueKey('pkp.contact.landmark')), matching: find.byType(EditableText)), 'قرب الحديقة');
      await tester.tap(find.byKey(const ValueKey('pkp.contact.save')));
      await settle(tester, 20);
      final body = (put is String ? jsonDecode(put as String) : put) as Map;
      expect(body['student_id'], 7);
      expect(body['landmark'], 'قرب الحديقة');
      expect(body['address'], 'حي النرجس، شارع ١٢');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('7: every status reloads the list live, even when nothing waits', (tester) async {
      AppConfig.lang = 'ar';
      mockRequestPlugins();
      final api = FakeApi({
        'GET /api/v1/parent/children/7/packages': (_) => {'items': [_booking(5, 'active', cancel: true)], 'total': 1},
      }, latency: const Duration(milliseconds: 5), fallback: (_) => const FakeResponse(200, {'items': []}))
        ..install();
      addTearDown(api.uninstall);
      wide(tester);
      await tester.pumpWidget(layoutHost(const PaPackagesPage(childId: 7), scaffold: false, scale: 1));
      await settle(tester);
      int reads() => api.calls.where((c) => c.path.endsWith('/parent/children/7/packages')).length;
      final before = reads();
      for (final status in ['cancelled', 'pending_payment', 'waitlisted']) {
        final n = reads();
        LiveEvents.instance.emit(LiveEvents.packageRequestUpdated, {'student_id': 7, 'status': status, 'package_id': 105});
        await settle(tester, 30);
        expect(reads(), greaterThan(n), reason: status);
      }
      // another child's event does not reload this one
      final n = reads();
      LiveEvents.instance.emit(LiveEvents.packageRequestUpdated, {'student_id': 8, 'status': 'approved'});
      await settle(tester, 30);
      expect(reads(), n);
      expect(reads(), greaterThan(before));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('4: the by-agreement proposal starts empty and Next waits for every time', (tester) async {
      AppConfig.lang = 'ar';
      final p = PaOfferPackage.fromJson(_offer(timeMode: 'agreed', place: 'agreed'));
      wide(tester);
      await tester.pumpWidget(layoutHost(PaPackageBookPage(package: p, childId: 7, childName: 'ريم'), scaffold: false, scale: 1));
      await tester.pump();
      final next = tester.widget<AppButton>(find.byKey(const ValueKey('pkp.book.next')));
      expect(next.onPressed, isNull);
      final day = tester.widget<AppDropdown<int>>(find.byKey(const ValueKey('pkp.times.0.day')));
      expect(day.value, isNull);
      final start = tester.widget<AppDropdown<String>>(find.byKey(const ValueKey('pkp.times.1.start')));
      expect(start.value, isNull);
    });

    testWidgets('4: the slots step enables Next once the weekly number is picked', (tester) async {
      AppConfig.lang = 'ar';
      final p = PaOfferPackage.fromJson(_offer());
      wide(tester);
      await tester.pumpWidget(layoutHost(PaPackageBookPage(package: p, childId: 7, childName: 'ريم'), scaffold: false, scale: 1));
      await tester.pump();
      AppButton next() => tester.widget<AppButton>(find.byKey(const ValueKey('pkp.book.next')));
      expect(next().onPressed, isNull);
      await tester.tap(find.byKey(const ValueKey('pkp.slot.6.16:00')));
      await tester.pump();
      expect(next().onPressed, isNull);
      await tester.tap(find.byKey(const ValueKey('pkp.slot.1.17:30')));
      await tester.pump();
      expect(next().onPressed, isNotNull);
    });

    testWidgets('6: the details step: home asks landmark + notes and prefills the last contact; agreed asks name + phone', (tester) async {
      AppConfig.lang = 'ar';
      wide(tester);
      final home = PaOfferPackage.fromJson(_offer(
        timeMode: 'fixed',
        status: 'declined',
        contact: {'name': 'أم ريم', 'phone': '0551234567', 'address': 'حي النرجس، شارع ١٢', 'landmark': 'بجوار المسجد'},
      ));
      expect(home.shape.needsTimes, isFalse);
      await tester.pumpWidget(layoutHost(PaPackageBookPage(package: home, childId: 7, childName: 'ريم'), scaffold: false, scale: 1));
      await tester.pump();
      expect(find.byKey(const ValueKey('pkp.contact.landmark')), findsOneWidget);
      expect(find.byKey(const ValueKey('pkp.contact.notes')), findsOneWidget);
      expect(find.text('بجوار المسجد'), findsOneWidget); // prefilled from the declined request
      expect(find.text('0551234567'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      final agreed = PaOfferPackage.fromJson(_offer(timeMode: 'fixed', place: 'agreed'));
      await tester.pumpWidget(layoutHost(PaPackageBookPage(package: agreed, childId: 7, childName: 'ريم'), scaffold: false, scale: 1));
      await tester.pump();
      expect(find.byKey(const ValueKey('pkp.contact.name')), findsOneWidget);
      expect(find.byKey(const ValueKey('pkp.contact.phone')), findsOneWidget);
      expect(find.byKey(const ValueKey('pkp.contact.address')), findsNothing);
      expect(find.byKey(const ValueKey('pkp.contact.landmark')), findsNothing);
    });

    testWidgets('D-3150: a known name and phone go straight to confirm, with an edit link; a home class still asks', (tester) async {
      AppConfig.lang = 'ar';
      wide(tester);
      const who = {'name': 'أم ريم', 'phone': '0551234567', 'address': 'حي النرجس، شارع ١٢'};
      final centre = PaOfferPackage.fromJson(_offer(timeMode: 'fixed', place: 'center', status: 'declined', contact: who));
      await tester.pumpWidget(layoutHost(PaPackageBookPage(package: centre, childId: 7, childName: 'ريم'), scaffold: false, scale: 1));
      await tester.pump();
      expect(find.byKey(const ValueKey('pkp.contact.name')), findsNothing);
      expect(find.textContaining('أم ريم'), findsOneWidget);
      expect(find.textContaining('شارع ١٢'), findsNothing, reason: 'no address outside the home');
      await tester.tap(find.byKey(const ValueKey('pkp.book.edit_contact')));
      await tester.pump();
      expect(find.byKey(const ValueKey('pkp.contact.name')), findsOneWidget);
      expect(find.byKey(const ValueKey('pkp.contact.address')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('pkp.book.next')));
      await tester.pump();
      expect(find.byKey(const ValueKey('pkp.book.edit_contact')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      final home = PaOfferPackage.fromJson(_offer(timeMode: 'fixed', status: 'declined', contact: who));
      await tester.pumpWidget(layoutHost(PaPackageBookPage(package: home, childId: 7, childName: 'ريم'), scaffold: false, scale: 1));
      await tester.pump();
      expect(find.byKey(const ValueKey('pkp.contact.address')), findsOneWidget);
    });

    test('1: a package payment row parses', () {
      final p = PaPayment.tryParsePackage({
        'id': 4, 'package_id': 102, 'enrollment_id': 2, 'package_title': 'البيت', 'amount': 540.0, 'currency': 'SAR',
        'status': 'refunded', 'paid_at': '2026-12-22T10:00:00', 'refunded_at': '2026-12-23T10:00:00',
      })!;
      expect(p.isPackage, isTrue);
      expect(p.group, 'refunded');
      expect(p.courseName, 'البيت');
      expect(p.refundedAt, isNotNull);
    });

    testWidgets('1: the payments page draws the package payments with their label, filtered by the tab', (tester) async {
      AppConfig.lang = 'ar';
      mockRequestPlugins();
      final api = FakeApi({
        'GET /api/v1/parent/children': (_) => [
              {'id': 7, 'name': 'ريم'},
            ],
        'GET /api/v1/parent/children/7/payments': (_) => {
              'items': [
                {'id': 1, 'amount': 200, 'status': 'completed', 'course_name': 'الرياضيات', 'paid_at': '2026-12-10T10:00:00', 'currency': 'SAR'},
              ],
              'total': 1,
            },
        'GET /api/v1/parent/children/7/package-payments': (_) => {
              'items': [
                {'id': 1, 'package_id': 102, 'enrollment_id': 2, 'package_title': 'باقة البيت', 'amount': 540, 'currency': 'SAR', 'status': 'paid', 'paid_at': '2026-12-22T10:00:00'},
                {'id': 2, 'package_id': 103, 'enrollment_id': 3, 'package_title': 'باقة المركز', 'amount': 300, 'currency': 'SAR', 'status': 'refunded', 'paid_at': '2026-12-12T10:00:00', 'refunded_at': '2026-12-13T10:00:00'},
              ],
              'total': 2,
            },
      }, latency: const Duration(milliseconds: 5), fallback: (_) => const FakeResponse(200, {'items': []}))
        ..install();
      addTearDown(api.uninstall);
      wide(tester);
      await tester.pumpWidget(layoutHost(const ParentPaymentsPage(childId: 7), scaffold: false, scale: 1));
      await settle(tester, 20);
      expect(find.byKey(const ValueKey('pa.pay.1')), findsOneWidget); // the platform payment
      expect(find.byKey(const ValueKey('pa.pay.pkg.1')), findsOneWidget); // same id, its own row
      expect(find.byKey(const ValueKey('pa.pay.pkg.2')), findsOneWidget);
      expect(find.text('pkp_pay_kind'.tr), findsNWidgets(2));
      expect(find.text('باقة البيت'), findsOneWidget);
      // the Refunded tab keeps the refunded package payment only
      await tester.tap(find.descendant(of: find.byType(AppTabs), matching: find.text('pa_pay_tab_refunded'.tr)).first);
      await settle(tester, 20);
      expect(find.byKey(const ValueKey('pa.pay.pkg.2')), findsOneWidget);
      expect(find.byKey(const ValueKey('pa.pay.pkg.1')), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('layout: the contact sheet and the card with a contact', (tester) async {
      final contact = {'name': 'أم ريم عبدالله محمد العبدالكريم', 'phone': '0551234567', 'address': 'الرياض، حي النرجس، شارع الأمير سعود بن محمد بن مقرن، بجوار المسجد', 'landmark': 'بجوار المسجد', 'notes': 'الدور الثاني، الباب الأيمن'};
      final b = PaChildBooking.fromJson({..._booking(2, 'approved', pay: true, cancel: true), 'contact': contact, 'booked_by_me': false, 'booked_by_name': 'أم ريم عبدالله محمد العبدالكريم'});
      await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: PaPackageCard(booking: b, onPay: () async {}, onCancel: () async {}, onEditContact: () async {})));
      await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: PaContactSheet(contact: b.contact, home: true, onSave: (_) async => null)));
    });
  });
}
