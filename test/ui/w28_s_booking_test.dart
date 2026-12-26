// w28 (s-booking): the student's booking sheet, checked as a Saudi student uses it.
//   - the phone field is the platform's one (+966 first, a number saved without its code stays visible) and a number
//     the server would refuse stops on the details step, not after «أرسل الطلب»;
//   - a refusal of my details (422 contact_invalid / outside_area / contact_required) returns to the details step;
//   - the area picker lists Saudi areas when the account has no country;
//   - «العنوان يظهر لك بعد الحجز» on a direct booking (nobody accepts there), «… بعد قبول المعلم» on a request;
//   - a request's times read «اخترتها» (slots) or «اقترحتها» (agreed), also once declined;
//   - a proposed time is one row (day beside hour) on a phone; every screen size, ar / en, scale 1.3.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/edu/edu_catalog.dart' show EduArea;
import 'package:flutter_education_app/features/auth/world_phone_field.dart';
import 'package:flutter_education_app/features/courses/seats/seat_contact_form.dart';
import 'package:flutter_education_app/features/teachers/booking/package_booking_sheet.dart';
import 'package:flutter_education_app/features/teachers/booking/package_booking_status.dart';
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_education_app/features/teachers/booking/package_times_picker.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';
import 'package_booking_test.dart' show pkgJson;

Future<List<EduArea>> _noAreas(int? parent) async => const [];

BkPackage _bk(String shape, {Map<String, dynamic>? mine, Map<String, dynamic>? offer}) {
  final j = pkgJson(7, shape, mine: mine);
  if (offer != null) j['offer'] = {...(j['offer'] as Map), ...offer};
  return BkPackage.fromJson(j);
}

ApiException _refusal(String code, {Map<String, dynamic> extra = const {}}) =>
    ApiException(statusCode: 422, message: 'x', code: code, body: {'detail': {'code': code, ...extra}});

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() => AppConfig.lang = 'ar');

  test('a phone the server takes', () {
    expect(seatPhoneOk('+966551234567'), isTrue);
    expect(seatPhoneOk('055 123 4567'), isTrue);
    expect(seatPhoneOk('+96655'), isFalse, reason: 'too short');
    expect(seatPhoneOk(''), isFalse);
    expect(seatPhoneOk('+966 55 abc 4567'), isFalse);
  });

  test('the phone field opens on Saudi Arabia before the server said the default country', () {
    expect(WorldCountries.instance.initial.code, 'SA');
    expect(WorldCountries.instance.initial.dial, '+966');
  });

  test('a short phone stops on the details step', () async {
    var sent = 0;
    final k = PackageBookingController(_bk('group_agreed'), prefillName: 'سلطان الدوسري', prefillPhone: '+96655', loadAreas: _noAreas,
        enroll: (c) async {
      sent++;
      throw StateError('stop');
    });
    expect(k.step, BkStep.details);
    expect(k.problem, 'sa_phone_invalid'.tr);
    await k.next();
    expect(k.step, BkStep.details);
    expect(k.tried, isTrue);
    k.phone.text = '+966551234567';
    expect(k.problem, isNull);
    await k.next();
    expect(k.step, BkStep.confirm);
    expect(sent, 0);
    k.dispose();
  });

  test('a refusal of my details returns to the details step with its reason', () async {
    for (final code in bkContactRefusals) {
      final k = PackageBookingController(
        _bk('ind_home_slots', offer: {'time_mode': 'fixed', 'contact': 'home'}),
        prefillName: 'سلطان الدوسري',
        prefillPhone: '+966551234567',
        loadAreas: _noAreas,
        enroll: (c) async => throw _refusal(code, extra: {'field': 'area_id'}),
      );
      k.address.text = 'حي الملقا، شارع الأمير محمد بن سعد';
      await k.next();
      expect(k.step, BkStep.confirm, reason: code);
      await k.next();
      expect(k.step, BkStep.details, reason: code);
      expect(k.error, isNotNull, reason: code);
      expect(k.tried, isTrue, reason: code);
      expect(k.busy, isFalse);
      k.dispose();
    }
  });

  test('where the address opens: after the booking on a direct package, after the yes on a request', () {
    final direct = _bk('ind_center_slots');
    final request = _bk('ind_center_slots', offer: {'approval': 'approve'});
    expect(direct.approves, isFalse);
    expect(bkAddressAfterText(direct), 'pkb_address_after_book'.tr);
    expect(request.approves, isTrue);
    expect(bkAddressAfterText(request), 'pkb_address_after'.tr);
  });

  testWidgets('the sheet: the package, then the step; my saved number is drawn', (t) async {
    final k = PackageBookingController(_bk('group_agreed'), prefillName: 'سلطان الدوسري', prefillPhone: '0551234567', loadAreas: _noAreas)..editDetails();
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: PackageBookingSheetView(controller: k, onNext: () {})), scale: 1));
    await t.pump();
    final title = k.package.package.title;
    expect(find.textContaining('$title · '), findsOneWidget, reason: 'the dot never sits next to a digit');
    expect(find.text('0551234567'), findsOneWidget, reason: 'a number saved without its code stays readable');
    expect(find.text('+966'), findsOneWidget);
    expect(find.text('+20'), findsNothing);
    k.dispose();
  });

  test('my details have no step when the account has them; an empty name or a home visit still asks', () async {
    BkBookingChoice? sent;
    final k = PackageBookingController(_bk('group_agreed'), prefillName: 'سلطان الدوسري', prefillPhone: '+966551234567', loadAreas: _noAreas,
        enroll: (c) async {
      sent = c;
      throw _refusal('contact_invalid');
    });
    expect(k.steps, [BkStep.confirm]);
    await k.next();
    expect((sent!.contact!.name, sent!.contact!.phone), ('سلطان الدوسري', '+966551234567'));
    expect(k.step, BkStep.details, reason: 'the server refused them: the step opens with the reason');
    expect(k.error, isNotNull);
    expect(k.steps, [BkStep.details, BkStep.confirm]);
    k.dispose();
    final noName = PackageBookingController(_bk('group_agreed'), prefillPhone: '+966551234567', loadAreas: _noAreas);
    expect(noName.step, BkStep.details);
    noName.dispose();
    final home = PackageBookingController(_bk('ind_home_slots', offer: {'time_mode': 'fixed', 'contact': 'home'}),
        prefillName: 'سلطان الدوسري', prefillPhone: '+966551234567', loadAreas: _noAreas);
    expect(home.step, BkStep.details, reason: 'the address is asked');
    home.dispose();
  });

  testWidgets('my details are one row on the confirm step; Edit opens the step and Continue comes back', (t) async {
    final k = PackageBookingController(_bk('group_agreed'), prefillName: 'سلطان الدوسري', prefillPhone: '+966551234567', loadAreas: _noAreas);
    await t.pumpWidget(layoutHost(
        ListenableBuilder(listenable: k, builder: (_, _) => SingleChildScrollView(child: PackageBookingSheetView(controller: k, onNext: k.next, coupon: const SizedBox()))),
        scale: 1));
    expect(find.byKey(const ValueKey('pkb.my_details')), findsOneWidget);
    expect(find.textContaining('سلطان الدوسري', findRichText: true), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('pkb.edit_details')));
    await t.pump();
    expect(find.byKey(const ValueKey('seat_contact.name')), findsOneWidget);
    k.name.text = 'سعد الدوسري';
    await t.ensureVisible(find.byKey(const ValueKey('pkb.next')));
    await t.tap(find.byKey(const ValueKey('pkb.next')));
    await t.pump();
    expect(k.step, BkStep.confirm);
    expect(find.textContaining('سعد الدوسري', findRichText: true), findsOneWidget);
    k.dispose();
    await expectNoLayoutErrors(t, () {
      final x = PackageBookingController(_bk('group_agreed'), prefillName: 'عبدالعزيز بن خالد بن محمد العتيبي', prefillPhone: '+966551234567', loadAreas: _noAreas);
      addTearDown(x.dispose);
      return SingleChildScrollView(child: PackageBookingSheetView(controller: x, onNext: () {}, coupon: const SizedBox()));
    });
  });

  testWidgets('a wrong number says so on the field once Continue was tried', (t) async {
    final k = PackageBookingController(_bk('group_agreed'), prefillName: 'سلطان الدوسري', prefillPhone: '+96655', loadAreas: _noAreas);
    await k.next();
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: PackageBookingSheetView(controller: k, onNext: () {})), scale: 1));
    await t.pump();
    expect(find.text('sa_phone_invalid'.tr), findsOneWidget);
    k.dispose();
  });

  testWidgets('the status: chosen (slots) / proposed (agreed), also once declined; the address line of a direct seat', (t) async {
    final times = [
      {'day': 0, 'start': '16:00'},
      {'day': 3, 'start': '17:00'},
    ];
    Future<void> show(BkPackage p) => t.pumpWidget(layoutHost(SingleChildScrollView(child: PackageBookingStatus(package: p)), scale: 1));
    await show(_bk('ind_center_slots', mine: {'status': 'requested', 'times': times}, offer: {'approval': 'approve'}));
    expect(find.text('pkb_times_chosen'.tr), findsOneWidget);
    expect(find.text('pkb_address_after'.tr), findsOneWidget);
    await show(_bk('ind_agreed', mine: {'status': 'declined', 'times': times, 'decline_reason': 'جدولي مليان هالفصل'}));
    expect(find.text('pkb_times_proposed'.tr), findsOneWidget);
    expect(find.text('جدولي مليان هالفصل'), findsOneWidget);
    await show(_bk('ind_agreed', mine: {'status': 'approved', 'times': times}));
    expect(find.text('pkb_times_mine'.tr), findsOneWidget);
    await show(_bk('ind_center_slots', mine: {'status': 'pending_payment', 'times': times}));
    expect(find.text('pkb_address_after_book'.tr), findsOneWidget);
    expect(find.text('pkb_address_after'.tr), findsNothing);
  });

  testWidgets('a proposed time is one row on a phone', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final o = _bk('ind_agreed').offer!;
    await t.pumpWidget(layoutHost(
        SingleChildScrollView(padding: const EdgeInsets.all(24), child: PackageTimesPicker(offer: o, times: [bkTime(3, '16:00')], onChanged: (_) {})),
        scale: 1));
    final day = t.getRect(find.byKey(const ValueKey('pkb.row.0.day'))), time = t.getRect(find.byKey(const ValueKey('pkb.row.0.time')));
    expect((day.top - time.top).abs() < 1, isTrue, reason: 'the day and the hour sit side by side');
    expect(t.takeException(), isNull);
  });

  testWidgets('no overflow: the details (home), the proposed times, the status', (t) async {
    final home = _bk('ind_home_slots', offer: {'time_mode': 'fixed', 'contact': 'home'});
    await expectNoLayoutErrors(t, () {
      final k = PackageBookingController(home, prefillName: 'عبدالعزيز بن خالد العتيبي', prefillPhone: '+96655', loadAreas: _noAreas)..tried = true;
      addTearDown(k.dispose);
      return SingleChildScrollView(child: PackageBookingSheetView(controller: k, onNext: () {}));
    });
    final o = _bk('ind_agreed').offer!;
    await expectNoLayoutErrors(
        t, () => SingleChildScrollView(child: PackageTimesPicker(offer: o, times: [bkTime(3, '16:00'), bkTime(6, '20:30')], onChanged: (_) {})));
  });
}
