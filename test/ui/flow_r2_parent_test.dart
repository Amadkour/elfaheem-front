// Fix round 2, a parent's teacher bookings (F3-front-parent):
//   1 the card and the pay confirmation say the booking's price_due (what the checkout charges), else final_price;
//   2 times_changed: «المعلم غيّر المواعيد»;
//   3 Pay posts intent 'pay' with the child's student_id; 409 request_closed reloads and says the teacher's reason;
//     asking again after a decline is its own button;
//   4 a seat that cannot be paid now (payable false / pay_blocked full): Pay drawn off with the "group is full" line;
//   5 an agreed place never shows an address line;
// and every new state at 320 px and wide, ar / en, text 1.3.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/parent/pa_kit.dart' show paFmt;
import 'package:flutter_education_app/features/parent/pay/pa_package_card.dart';
import 'package:flutter_education_app/features/parent/pay/pa_packages_api.dart';
import 'package:flutter_education_app/features/parent/pay/pa_packages_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import 'layout_harness.dart';

const _address = 'الرياض، حي النرجس، شارع الأمير سعود بن محمد بن مقرن';

Map<String, dynamic> _booking(
  int id,
  String status, {
  Object? priceDue,
  bool timesChanged = false,
  bool? payable,
  String? payBlocked,
  String place = 'center',
  String groupType = 'group',
  String? reason,
  bool pay = false,
}) =>
    {
      'enrollment_id': id,
      'status': status,
      'created_at': '2026-12-20T10:00:00',
      'approved_at': '2026-12-21T10:00:00',
      'times': [
        {'day': 6, 'start': '16:00'},
      ],
      'decline_reason': reason,
      'times_changed': timesChanged,
      'price_due': ?priceDue,
      'payable': ?payable,
      'pay_blocked': ?payBlocked,
      'package': {
        'id': 100 + id,
        'title': 'باقة الفيزياء',
        'mode': 'in_person',
        'place': place,
        'group_type': groupType,
        'time_mode': groupType == 'group' ? 'fixed' : 'agreed',
        'weekly_sessions': 1,
        'sessions_count': 8,
        'session_minutes': 60,
        'price': 300,
        'final_price': 240,
        'currency': 'SAR',
        'place_address': _address,
      },
      'course': {'id': 9, 'name_ar': 'الفيزياء', 'name_en': 'Physics'},
      'teacher': {'user_id': 5, 'name': 'أ. سارة العتيبي'},
      'can_pay': pay,
      'can_cancel': true,
    };

Map<String, dynamic> _offer({String? status, Object? priceDue, bool timesChanged = false, bool? payable, String? payBlocked, String place = 'center', String? reason}) => {
      'id': 41,
      'title': 'باقة الفيزياء',
      'mode': 'in_person',
      'place': place,
      'sessions_count': 8,
      'session_minutes': 60,
      'price': 300,
      'final_price': 240,
      'currency': 'SAR',
      'seats_left': 2,
      'is_open': true,
      'teacher': {'user_id': 5, 'name': 'أ. سارة'},
      'my_enrollment': status == null
          ? null
          : {
              'status': status,
              'times': [
                {'day': 2, 'start': '17:00'},
              ],
              'decline_reason': reason,
              'times_changed': timesChanged,
              'price_due': ?priceDue,
              'payable': ?payable,
              'pay_blocked': ?payBlocked,
            },
      'offer': {
        'group_type': 'individual',
        'place': place,
        'place_address': _address,
        'place_address_hidden': false,
        'area': {'name_ar': 'حي النرجس', 'name_en': 'Al Narjis'},
        'time_mode': 'agreed',
        'weekly_sessions': 1,
        'approval': 'approve',
      },
    };

Future<void> _settle(WidgetTester tester, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void _wide(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
}

Map _body(Object? sent) => (sent is String ? jsonDecode(sent) : sent) as Map;

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppConfig.lang = 'ar';
  });

  group('models', () {
    test('1: the amount is price_due, else final_price', () {
      expect(PaChildBooking.fromJson(_booking(1, 'pending_payment', priceDue: 250)).amount, 250);
      expect(PaChildBooking.fromJson(_booking(1, 'approved')).amount, 240);
      expect(PaOfferPackage.fromJson(_offer(status: 'pending_payment', priceDue: 250)).amount, 250);
      expect(PaOfferPackage.fromJson(_offer()).amount, 240);
      // a declined one asks again at today's price
      expect(PaOfferPackage.fromJson(_offer(status: 'declined', priceDue: 250)).amount, 240);
    });

    test('2 + 4: times_changed, payable / pay_blocked', () {
      final b = PaChildBooking.fromJson(_booking(1, 'approved', timesChanged: true, payBlocked: 'full', pay: true));
      expect(b.timesChanged, isTrue);
      expect(b.payStopped, isTrue);
      expect(PaChildBooking.fromJson(_booking(1, 'approved', payable: false)).payStopped, isTrue);
      expect(PaChildBooking.fromJson(_booking(1, 'approved', payable: true)).payStopped, isFalse);
      expect(PaChildBooking.fromJson(_booking(1, 'active', payable: false)).payStopped, isFalse);
      expect(PaOfferPackage.fromJson(_offer(status: 'approved', payBlocked: 'full')).payStopped, isTrue);
      expect(paPayBlockedText('full'), 'pkp_pay_blocked_full'.tr);
      expect(paPayBlockedText(null), 'pkp_pay_blocked'.tr);
    });

    test('5: an agreed place carries no address and no area', () {
      expect(PaChildBooking.fromJson(_booking(1, 'active', place: 'agreed')).package.placeAddress, isNull);
      expect(PaChildBooking.fromJson(_booking(1, 'active')).package.placeAddress, _address);
      final o = PaOfferPackage.fromJson(_offer(place: 'agreed'));
      expect(o.placeAddress, isNull);
      expect(o.areaName, isNull);
    });

    test('3: request_closed has its own words; after a decline the reason', () {
      expect(paRequestClosedText('declined', 'مشغول'), paFmt('pkp_st_declined_reason', {'reason': 'مشغول'}));
      expect(paRequestClosedText('declined', null), 'pkp_st_declined'.tr);
      expect(paRequestClosedText('active', null), 'pkp_err_request_closed'.tr);
    });

    test('the new keys exist in both translation files with Saudi and formal Arabic', () {
      final a = jsonDecode(File('sync/translation_alfaheem.json').readAsStringSync()) as Map<String, dynamic>;
      for (final k in const [
        'pkp_times_changed',
        'pkp_pay_blocked_full',
        'pkp_pay_blocked',
        'pkp_request_again',
        'pkp_err_request_closed',
        'pkp_pay_confirm',
        'pkp_pay_confirm_plain',
      ]) {
        final t = translation[k] as Map;
        expect((t['en'] as String).isNotEmpty && (t['ar'] as String).isNotEmpty, isTrue, reason: k);
        expect((a[k] as Map)['base_ar'], isNotEmpty, reason: k);
      }
      expect((translation['pkp_times_changed'] as Map)['ar'], 'المعلم غيّر المواعيد');
    });
  });

  group('cards', () {
    testWidgets('1 + 2 + 5: the price is price_due, the times changed line, no address at an agreed place', (tester) async {
      final changed = PaChildBooking.fromJson(_booking(1, 'pending_payment', priceDue: 250, timesChanged: true, pay: true));
      final agreed = PaChildBooking.fromJson(_booking(2, 'active', place: 'agreed', groupType: 'individual'));
      await tester.pumpWidget(layoutHost(
        ListView(children: [
          PaPackageCard(booking: changed, onPay: () async {}),
          PaPackageCard(booking: agreed, onPay: () async {}),
        ]),
        scale: 1,
      ));
      await tester.pump();
      expect(find.text(paPackagePrice(250, 'SAR')), findsOneWidget);
      expect(find.text(paPackagePrice(240, 'SAR')), findsOneWidget); // the paid one with no price_due
      expect(find.byKey(const ValueKey('pkp.booking.1.changed')), findsOneWidget);
      expect(find.text('المعلم غيّر المواعيد'), findsOneWidget);
      expect(find.text(_address), findsOneWidget); // the centre booking only
      expect(find.byIcon(Icons.place_outlined), findsOneWidget);
    });

    testWidgets('4: a seat that cannot be paid: Pay off with the group-is-full line', (tester) async {
      final b = PaChildBooking.fromJson(_booking(3, 'approved', payBlocked: 'full', pay: true));
      var tapped = false;
      await tester.pumpWidget(layoutHost(ListView(children: [PaPackageCard(booking: b, onPay: () async => tapped = true)]), scale: 1));
      await tester.pump();
      expect(find.text('pkp_pay_blocked_full'.tr), findsOneWidget);
      final btn = find.byKey(const ValueKey('pkp.booking.3.pay'));
      expect(btn, findsOneWidget);
      await tester.tap(btn, warnIfMissed: false);
      await tester.pump();
      expect(tapped, isFalse);
    });

    testWidgets('3: a declined booking has its own Ask again, never a Pay', (tester) async {
      final b = PaChildBooking.fromJson(_booking(4, 'declined', reason: 'المواعيد محجوزة'));
      var asked = false;
      await tester.pumpWidget(layoutHost(
        ListView(children: [PaPackageCard(booking: b, onPay: () async {}, onAskAgain: () async => asked = true)]),
        scale: 1,
      ));
      await tester.pump();
      expect(find.byKey(const ValueKey('pkp.booking.4.pay')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('pkp.booking.4.again')));
      await tester.pump();
      expect(asked, isTrue);
    });

    testWidgets('offer card: price_due, times changed, blocked, ask again, agreed without a place line', (tester) async {
      await tester.pumpWidget(layoutHost(
        ListView(children: [
          PaOfferCard(package: PaOfferPackage.fromJson(_offer(status: 'pending_payment', priceDue: 250, timesChanged: true)), onAction: () async {}),
          PaOfferCard(package: PaOfferPackage.fromJson({..._offer(status: 'approved', payBlocked: 'full'), 'id': 42}), onAction: () async {}),
          PaOfferCard(package: PaOfferPackage.fromJson({..._offer(status: 'declined', reason: 'مشغول', place: 'agreed'), 'id': 43}), onAction: () async {}),
        ]),
        scale: 1,
      ));
      await tester.pump();
      expect(find.text(paPackagePrice(250, 'SAR')), findsOneWidget);
      expect(find.byKey(const ValueKey('pkp.offer.41.changed')), findsOneWidget);
      expect(find.byKey(const ValueKey('pkp.offer.42.blocked')), findsOneWidget);
      final blocked = tester.widget<AppButton>(find.byKey(const ValueKey('pkp.offer.42.go')));
      expect(blocked.onPressed, isNull);
      expect(find.text('pkp_request_again'.tr), findsOneWidget);
      expect(find.text(_address), findsNWidgets(2)); // the two centre ones; the agreed one has no line
    });
  });

  group('the page', () {
    testWidgets('3 + 1: Pay confirms price_due, posts intent pay with the child', (tester) async {
      mockRequestPlugins();
      Object? sent;
      var paid = false;
      final api = FakeApi({
        'GET /api/v1/parent/children/7/packages': (_) => {
              'items': [paid ? _booking(2, 'active') : _booking(2, 'pending_payment', priceDue: 250, pay: true)],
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
      _wide(tester);
      await tester.pumpWidget(layoutHost(const PaPackagesPage(childId: 7), scaffold: false, scale: 1));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('pkp.booking.2.pay')));
      await _settle(tester, 6);
      expect(find.textContaining(paPackagePrice(250, 'SAR')), findsWidgets);
      expect(find.byType(AppConfirmDialog), findsOneWidget);
      expect(find.descendant(of: find.byType(AppConfirmDialog), matching: find.textContaining(paPackagePrice(250, 'SAR'))), findsOneWidget);
      await tester.tap(find.text('pkp_pay_now'.tr).last);
      await _settle(tester, 20);
      final body = _body(sent);
      expect(body['student_id'], 7);
      expect(body['intent'], 'pay');
      expect(body.containsKey('times'), isFalse);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('3: 409 request_closed reloads and says the teacher\'s reason', (tester) async {
      mockRequestPlugins();
      var declined = false;
      var loads = 0;
      final api = FakeApi({
        'GET /api/v1/parent/children/7/packages': (_) {
          loads++;
          return {
            'items': [declined ? _booking(2, 'declined', reason: 'المجموعة تغيّرت') : _booking(2, 'approved', pay: true)],
            'total': 1,
          };
        },
        'POST /api/v1/packages/102/enroll': (_) {
          declined = true;
          return const FakeResponse(409, {
            'detail': {'code': 'request_closed', 'message': 'This request is no longer open', 'status': 'declined'},
          });
        },
      }, latency: const Duration(milliseconds: 5), fallback: (_) => const FakeResponse(200, {'items': []}))
        ..install();
      addTearDown(api.uninstall);
      _wide(tester);
      await tester.pumpWidget(layoutHost(const PaPackagesPage(childId: 7), scaffold: false, scale: 1));
      await _settle(tester);
      final before = loads;
      await tester.tap(find.byKey(const ValueKey('pkp.booking.2.pay')));
      await _settle(tester, 6);
      await tester.tap(find.text('pkp_pay_now'.tr).last);
      await _settle(tester, 20);
      expect(loads, greaterThan(before));
      final words = paFmt('pkp_st_declined_reason', {'reason': 'المجموعة تغيّرت'});
      expect(find.text(words), findsWidgets); // the notice and the card's status line
      expect(find.byKey(const ValueKey('pkp.booking.2.pay')), findsNothing);
      expect(find.byKey(const ValueKey('pkp.booking.2.again')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('3: the course page pays with intent pay and price_due', (tester) async {
      mockRequestPlugins();
      Object? sent;
      final api = FakeApi({
        'GET /api/v1/courses/9/packages': (_) => {
              'items': [_offer(status: 'approved', priceDue: 250)],
            },
        'POST /api/v1/packages/41/enroll': (o) {
          sent = o.data;
          return {'status': 'active', 'position': null, 'checkout': null};
        },
      }, latency: const Duration(milliseconds: 5), fallback: (_) => const FakeResponse(200, {'items': []}))
        ..install();
      addTearDown(api.uninstall);
      _wide(tester);
      await tester.pumpWidget(layoutHost(const PaCoursePackagesPage(courseId: 9, courseName: 'الفيزياء', childId: 7, childName: 'ريم'), scaffold: false, scale: 1));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('pkp.offer.41.go')));
      await _settle(tester, 6);
      expect(find.descendant(of: find.byType(AppConfirmDialog), matching: find.textContaining('ريم')), findsOneWidget);
      await tester.tap(find.text('pkp_pay_now'.tr).last);
      await _settle(tester, 20);
      final body = _body(sent);
      expect(body['student_id'], 7);
      expect(body['intent'], 'pay');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });
  });

  group('layout', () {
    final bookings = [
      _booking(1, 'pending_payment', priceDue: 1250.5, timesChanged: true, pay: true),
      _booking(2, 'approved', payBlocked: 'full', pay: true),
      _booking(3, 'approved', payable: false, pay: true),
      _booking(4, 'declined', reason: 'المواعيد المطلوبة كلها محجوزة هذا الفصل، أقترح باقة المركز الجماعية بدلها'),
      _booking(5, 'expired'),
      _booking(6, 'active', place: 'agreed', groupType: 'individual'),
    ];
    for (final raw in bookings) {
      testWidgets('card: ${raw['status']} ${raw['enrollment_id']}', (tester) async {
        final b = PaChildBooking.fromJson(raw);
        await expectNoLayoutErrors(
          tester,
          () => SingleChildScrollView(child: PaPackageCard(booking: b, onPay: () async {}, onCancel: () async {}, onAskAgain: () async {})),
        );
      });
    }

    testWidgets('the list with every new state', (tester) async {
      final data = PaChildBookings.fromJson({'items': bookings});
      await expectNoLayoutErrors(
        tester,
        () => PaPackagesView(childId: 7, childName: 'ريم عبدالله محمد العبدالكريم', data: data, onPay: (_) async {}, onAskAgain: (_) async {}, onBook: () {}),
      );
    });

    testWidgets('offer cards with every new state', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => ListView(children: [
          for (final o in [
            _offer(status: 'pending_payment', priceDue: 1250.5, timesChanged: true),
            _offer(status: 'approved', payBlocked: 'full'),
            _offer(status: 'declined', reason: 'مشغول', place: 'agreed'),
            _offer(status: 'expired'),
          ])
            PaOfferCard(package: PaOfferPackage.fromJson(o), onAction: () async {}),
        ]),
      );
    });

    testWidgets('the pay confirmation', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => AppConfirmDialog(
          message: paFmt('pkp_pay_confirm', {
            'amount': paPackagePrice(1250.5, 'SAR'),
            'title': 'باقة الكيمياء العضوية المكثفة للمراجعة النهائية قبل الاختبارات',
            'name': 'ريم عبدالله محمد العبدالكريم',
          }),
          confirmLabel: 'pkp_pay_now'.tr,
        ),
      );
    });
  });
}
