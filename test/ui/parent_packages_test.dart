// A parent and a teacher's package (D-2965 – D-2969): the models read from payloads written per the contract, the
// booking card in every status, the list (empty, one, many, long names, a child no longer linked), the course
// packages and the booking steps, at 320 px and wide, ar / en, text 1.3; and, over the fake server, «ادفع الآن»
// posts `enroll` with the child's `student_id` and the card then reads «مدفوع ومؤكد».
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/parent/pay/pa_package_card.dart';
import 'package:flutter_education_app/features/parent/pay/pa_packages_api.dart';
import 'package:flutter_education_app/features/parent/pay/pa_packages_page.dart';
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

Map<String, dynamic> _offer({String timeMode = 'slots', String approval = 'approve', String? status}) => {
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
      'my_enrollment': status == null ? null : {'status': status, 'times': [], 'decline_reason': 'مشغول'},
      'offer': {
        'group_type': 'individual',
        'place': 'home',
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
          PaTimesProposer(times: const [PaTime(6, '16:00'), PaTime(6, '16:00')], onChanged: (_) {}),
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
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final body = sent is String ? jsonDecode(sent as String) : sent;
    expect((body as Map)['student_id'], 7);
    expect(find.text('pkp_st_active'.tr), findsWidgets);
    expect(find.byKey(const ValueKey('pkp.booking.2.pay')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
