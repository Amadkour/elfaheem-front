// fx1228/t-requests: the teacher's booking requests, round 28.
//   - a decline offers ready reasons (one tap fills the field, a second tap clears it); a release / withdraw has none
//   - a paid booking reads «ر.س», never the ISO code, in Arabic
//   - the accept-times sheet at 320 px keeps the whole clock («٤:٠٠ م») in its button
//   - the older roster says who booked (a parent) and why a request was declined
//   - a phone number stays on one line in the contact card
//   - the seat inbox's words are Alfaheem's (assets = sync/translation_alfaheem.json)
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/packages_desk/booking_accept_times_sheet.dart';
import 'package:flutter_education_app/features/courses/packages_desk/booking_request_card.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart';
import 'package:flutter_education_app/features/courses/seats/seat_contact_card.dart';
import 'package:flutter_education_app/features/courses/seats/seat_inbox.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart' show PackageRosterList;
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

void main() {
  final saved = translation;
  setUp(() {
    AppConfig.lang = 'ar';
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  });
  tearDown(() => translation = saved);

  testWidgets('a decline: a ready reason is one tap, a second tap clears it', (tester) async {
    String? popped = 'unset';
    await tester.pumpWidget(layoutHost(
      Builder(
        builder: (context) => Center(
          child: AppButton.primary(
            label: 'open',
            onPressed: () async => popped = await showAppSheet<String>(
                context, (_) => SeatReasonBody(title: 'pkd_decline_title'.tr, confirmLabel: 'pkd_decline'.tr, quickReasons: seatDeclineReasons())),
          ),
        ),
      ),
      scale: 1,
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(seatDeclineReasons(), hasLength(4));
    expect(find.text('المواعيد ما تناسبني'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('seat_inbox.reason.quick.0')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('seat_inbox.reason.quick.0')));
    await tester.pump();
    expect(tester.widget<EditableText>(find.byType(EditableText)).controller.text, '', reason: 'the second tap clears it');
    await tester.tap(find.byKey(const ValueKey('seat_inbox.reason.quick.2')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('seat_inbox.reason_confirm')));
    await tester.tap(find.byKey(const ValueKey('seat_inbox.reason_confirm')));
    await tester.pumpAndSettle();
    expect(popped, 'المكان بعيد عني');
  });

  testWidgets('the reason sheet: no overflow with the ready reasons; a release has none', (tester) async {
    await expectNoLayoutErrors(
        tester, () => SingleChildScrollView(child: SeatReasonBody(title: 'pkd_decline_title'.tr, confirmLabel: 'pkd_decline'.tr, studentName: 'عبدالعزيز القحطاني', quickReasons: seatDeclineReasons())));
    AppConfig.lang = 'ar';
    await tester.pumpWidget(layoutHost(SingleChildScrollView(child: SeatReasonBody(title: 'seat_release_title'.tr, confirmLabel: 'seat_release'.tr)), scale: 1));
    expect(find.byType(AppChoiceChip), findsNothing);
  });

  testWidgets('a paid booking reads «ر.س» in Arabic and the code in English', (tester) async {
    PkdBooking b() => PkdBooking.fromJson({
          'enrollment_id': 4,
          'package_id': 11,
          'student': {'user_id': 9, 'name': 'نورة العتيبي'},
          'status': 'active',
          'amount_paid': 400,
          'currency': 'SAR',
        });
    await tester.pumpWidget(layoutHost(SingleChildScrollView(child: BookingRequestCard(booking: b())), scale: 1));
    final ar = tester.widget<Text>(find.byKey(const ValueKey('pkd.booking.4.paid'))).data!;
    expect(ar, contains('ر.س'));
    expect(ar, isNot(contains('SAR')));
    AppConfig.lang = 'en';
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(layoutHost(SingleChildScrollView(child: BookingRequestCard(booking: b())), scale: 1));
    expect(tester.widget<Text>(find.byKey(const ValueKey('pkd.booking.4.paid'))).data!, contains('SAR'));
  });

  testWidgets('accept times at 320 px: the clock is whole in its button', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(layoutHost(
      SingleChildScrollView(
        child: BookingAcceptTimesSheet(times: const [PkdTime(6, '16:00'), PkdTime(2, '19:30')], timeMode: 'agreed', onSubmit: (_) async => null),
      ),
      scale: 1,
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
    final button = find.byKey(const ValueKey('pkd.accept_times.time.0'));
    final label = find.descendant(of: button, matching: find.byType(Text));
    expect(label, findsOneWidget);
    final p = tester.renderObject<RenderParagraph>(find.descendant(of: label, matching: find.byType(RichText)));
    expect(p.didExceedMaxLines, isFalse, reason: 'the time is never cut to «…»');
    expect(tester.getSize(button).width, greaterThan(tester.getSize(find.byKey(const ValueKey('pkd.accept_times.day.0'))).width - 1),
        reason: 'under the day, as wide as it');
  });

  testWidgets('the older roster: who booked, the decline reason, a Saudi empty text', (tester) async {
    await tester.pumpWidget(layoutHost(
      SingleChildScrollView(
        child: PackageRosterList(
          load: () async => [
            PackageRosterRow.fromJson({
              'id': 1,
              'student': {'user_id': 9, 'name': 'ريم العتيبي'},
              'status': 'requested',
              'by_parent': true,
              'parent': {'name': 'خالد العتيبي'},
              'contact': {'name': 'خالد العتيبي', 'phone': '+966551234567', 'address': 'حي الملقا'},
            }),
            PackageRosterRow.fromJson({
              'id': 2,
              'student': {'user_id': 10, 'name': 'سلطان الدوسري'},
              'status': 'declined',
              'decline_reason': 'المواعيد ما تناسبني',
            }),
          ],
          onDecide: (_, _, _) async {},
        ),
      ),
      scale: 1,
    ));
    await tester.pump();
    await tester.pump();
    expect(tester.widget<Text>(find.byKey(const ValueKey('roster.9.parent'))).data, contains('خالد العتيبي'));
    expect(tester.widget<Text>(find.byKey(const ValueKey('roster.10.reason'))).data, contains('المواعيد ما تناسبني'));
    expect(find.text('معتذر عنه'), findsOneWidget, reason: 'the polite word of the filter, not «مرفوض»');
    final phone = tester.widget<Text>(find.textContaining('+966551234567'));
    expect(phone.textDirection, TextDirection.ltr, reason: 'a phone reads left to right in the roster too');
    final para = tester.renderObject<RenderParagraph>(find.descendant(of: find.textContaining('+966551234567'), matching: find.byType(RichText)));
    expect(para.textDirection, TextDirection.ltr);
    final plus = para.getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 1)).first;
    final last = para.getBoxesForSelection(const TextSelection(baseOffset: 12, extentOffset: 13)).first;
    expect(plus.left, lessThan(last.left), reason: 'the + is drawn before the digits');

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(layoutHost(PackageRosterList(load: () async => const []), scale: 1));
    await tester.pump();
    await tester.pump();
    expect(find.text('ما انضم أحد للحين'), findsOneWidget);
  });

  testWidgets('the contact card: a Saudi phone stays on one line at 320 px (text 1.3)', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => const SingleChildScrollView(
              child: SeatContactCard(
                  contact: SeatContact(name: 'فهد القحطاني', phone: '+966551234567', address: 'حي الملقا، شارع أنس بن مالك'), title: 'معلومات الطالب'),
            ));
    AppConfig.lang = 'ar';
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(layoutHost(
        const SingleChildScrollView(child: SeatContactCard(contact: SeatContact(name: 'فهد القحطاني', phone: '+966551234567'), title: 'معلومات الطالب'))));
    final phone = find.textContaining('+966551234567');
    expect(phone, findsOneWidget);
    expect(tester.widget<Text>(phone).maxLines, 1);
    expect(find.byIcon(Icons.home_outlined), findsNothing, reason: 'the house is the home visit card only');
  });

  test('the seat inbox words are Alfaheem\'s: assets and the sync file agree', () {
    final sync = jsonDecode(File('sync/translation_alfaheem.json').readAsStringSync()) as Map<String, dynamic>;
    for (final k in const [
      'seat_inbox_sub', 'seat_inbox_waiting', 'seat_inbox_no_courses', 'seat_inbox_no_courses_sub', 'seat_inbox_empty',
      'seat_inbox_empty_accepted', 'seat_accept', 'seat_decline', 'seat_release', 'seat_decline_title', 'seat_release_title',
      'seat_reason_hint', 'seat_inbox_accepted', 'seat_inbox_declined', 'seat_inbox_released', 'seat_cap_no_limit',
      'tq_reason_times', 'tq_reason_full', 'tq_reason_far', 'tq_reason_subject', 'tq_roster_empty', 'pkr_status_declined', 'pkd_filter_open',
    ]) {
      expect(sync[k], isNotNull, reason: k);
      expect((translation[k] as Map)['ar'], (sync[k] as Map)['ar'], reason: k);
      expect(((translation[k] as Map)['en'] as String).isNotEmpty, isTrue, reason: k);
    }
    expect('seat_inbox_empty'.tr, 'ما فيه طلبات تنتظرك');
  });
}
