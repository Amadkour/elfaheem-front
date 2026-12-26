// D-3101 / D-3102 (w27, WP4): times belong to the package. The student (and the parent for the child) picks times only
// on an individual package left to the student (slots, agreed); a group and an individual `fixed` show the teacher's
// times read only («مواعيدك»), never draw the picker and never send times. The teacher's desk shows a fixed or group
// booking's times as the package's and accepts it in one tap. Plain values; every screen size, ar / en, scale 1.3.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/features/courses/packages_desk/booking_accept_times_sheet.dart' show pkdAcceptAsksTimes;
import 'package:flutter_education_app/features/courses/packages_desk/booking_request_card.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart';
import 'package:flutter_education_app/features/parent/pay/pa_package_card.dart';
import 'package:flutter_education_app/features/parent/pay/pa_packages_api.dart';
import 'package:flutter_education_app/features/parent/pay/pa_packages_page.dart' show PaImposedTimesNote;
import 'package:flutter_education_app/features/teachers/booking/package_booking_sheet.dart';
import 'package:flutter_education_app/features/teachers/booking/package_booking_status.dart';
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show packageScheduleText;
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';
import 'package_booking_test.dart' show pkgJson;

const _schedule = {
  'freq': 'weekly',
  'interval': 1,
  'weekdays': [6, 1],
  'start_date': '2027-01-03',
  'start_time': '17:00',
  'end_time': '18:00',
};

Map<String, dynamic> _offer(String shape) => switch (shape) {
      'group' => {'group_type': 'group', 'place': 'center', 'time_mode': 'fixed', 'approval': 'auto'},
      'fixed' => {
          'group_type': 'individual',
          'place': 'home',
          'time_mode': 'fixed',
          'weekly_sessions': 2,
          'time_slots': [
            {'day': 3, 'start': '18:00', 'taken': false},
            {'day': 0, 'start': '16:30', 'taken': false},
          ],
          'approval': 'approve',
          'contact': 'home',
        },
      'slots' => {
          'group_type': 'individual',
          'place': 'center',
          'time_mode': 'slots',
          'weekly_sessions': 1,
          'time_slots': [
            {'day': 1, 'start': '16:00', 'taken': false},
            {'day': 4, 'start': '19:00', 'taken': false},
          ],
          'approval': 'auto',
        },
      _ => {'group_type': 'individual', 'place': 'agreed', 'time_mode': 'agreed', 'weekly_sessions': 2, 'approval': 'approve'},
    };

/// [shape]: group | group_none (a group published without a schedule) | fixed | slots | agreed | legacy (no offer).
Map<String, dynamic> _json(int id, String shape, {Map<String, dynamic>? mine}) {
  final j = pkgJson(id, 'group_center', mine: mine);
  if (shape == 'legacy') {
    j.remove('offer');
    j['schedule'] = _schedule;
    return j;
  }
  j['offer'] = _offer(shape == 'group_none' ? 'group' : shape);
  j['schedule'] = shape == 'group' ? _schedule : null;
  j['needs_approval'] = _offer(shape)['approval'] == 'approve';
  return j;
}

BkPackage _bk(int id, String shape, {Map<String, dynamic>? mine}) => BkPackage.fromJson(_json(id, shape, mine: mine));

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() => AppConfig.lang = 'ar');

  test('who picks the times: only an individual package left to the student', () {
    final table = {'group': false, 'group_none': false, 'fixed': false, 'slots': true, 'agreed': true, 'legacy': false};
    for (final MapEntry(key: shape, value: picks) in table.entries) {
      final p = _bk(1, shape);
      expect(bkStudentPicksTimes(p), picks, reason: shape);
      expect(bkStepsFor(p).contains(BkStep.times), picks, reason: shape);
      expect(paChildPicksTimes(PaOfferPackage.fromJson(_json(1, shape))), shape == 'legacy' ? false : picks, reason: 'parent $shape');
    }
  });

  test('the imposed times and the one-line summary', () {
    final fixed = bkImposedTimes(_bk(1, 'fixed'))!;
    expect({for (final t in fixed.times) '${t.day}@${t.start}'}, {'3@18:00', '0@16:30'});
    expect(fixed.announced, isFalse);
    expect(bkTimesSummary(_bk(1, 'fixed')), fixed.line);
    expect(fixed.line, contains('، '));
    final group = bkImposedTimes(_bk(2, 'group'))!;
    expect(group.schedule, isNotNull);
    expect(bkTimesSummary(_bk(2, 'group')), group.schedule);
    final none = bkImposedTimes(_bk(3, 'group_none'))!;
    expect(none.announced, isTrue);
    expect(bkTimesSummary(_bk(3, 'group_none')), 'w27b_times_announced'.tr);
    expect(bkImposedTimes(_bk(4, 'slots')), isNull);
    expect(bkImposedTimes(_bk(5, 'agreed')), isNull);
    expect(bkTimesSummary(_bk(4, 'slots')), 'w27b_times_slots'.tr.replaceAll('{n}', appNumber(1)));
    expect(bkTimesSummary(_bk(5, 'agreed')), 'w27b_times_agreed'.tr);
    // fixed is never "agreed" for time
    expect(bkContactOpen(_bk(1, 'fixed')).$2, isFalse);
  });

  test('the contact box: an accepted agreed request no longer agrees the time (T08-1)', () {
    // before any request (or still requested): the place and the time are both open
    for (final mine in [null, {'status': 'requested'}]) {
      final p = _bk(5, 'agreed', mine: mine);
      expect(bkContactOpen(p), (true, true), reason: '$mine');
      expect(bkContactBody(p), 'u6_agree_body'.tr, reason: '$mine');
    }
    // the teacher accepted (or a seat is held): only the place is still open
    for (final st in ['approved', 'pending_payment', 'offered', 'active']) {
      final p = _bk(5, 'agreed', mine: {'status': st});
      expect(bkContactOpen(p), (true, false), reason: st);
      expect(bkContactBody(p), 'pkb_contact_place'.tr, reason: st);
      expect(bkContactBody(p, seated: true), 'pkb_contact_place_mine'.tr, reason: st);
      expect(bkContactBody(p, seated: true), isNot(contains('قبل')), reason: st);
    }
    // the caller's status wins over the package's (PackageView passes the TeacherPackage's own)
    expect(bkContactOpen(_bk(5, 'agreed'), status: 'approved'), (true, false));
    // a fixed place too: once accepted the box is just a question
    final j = _json(6, 'agreed', mine: {'status': 'active'});
    (j['offer'] as Map<String, dynamic>)['place'] = 'center';
    final centre = BkPackage.fromJson(j);
    expect(bkContactOpen(centre), (false, false));
    expect(bkContactAgrees(centre), isFalse);
    expect(bkContactBody(centre, seated: true), 'pkb_contact_any_mine'.tr);
  });

  test('time_taken without a picker: the teacher is busy, stay on the confirm step (T05-3)', () async {
    const taken = ApiException(statusCode: 409, message: 'x', code: 'time_taken');
    expect(bkBookingErrorText(taken), 'pkb_err_time_taken'.tr);
    expect(bkBookingErrorText(taken, picks: false), 'r5_err_teacher_busy'.tr);
    for (final shape in ['group', 'fixed']) {
      var reloads = 0;
      final k = PackageBookingController(_bk(1, shape), prefillName: 'سارة', prefillPhone: '0550000000',
          enroll: (c) async => throw taken, reload: () async {
        reloads++;
        return _bk(1, shape);
      });
      k.address.text = 'حي النرجس، شارع ١٢';
      for (var i = 0; i < 4 && k.step != BkStep.confirm; i++) {
        await k.next();
      }
      expect(k.step, BkStep.confirm, reason: shape);
      await k.next();
      expect(k.error, 'r5_err_teacher_busy'.tr, reason: shape);
      expect(k.error, isNot(contains('اختر أوقات')), reason: shape);
      expect(k.step, BkStep.confirm, reason: shape);
      expect(k.steps.contains(BkStep.times), isFalse, reason: shape);
      expect(reloads, 0, reason: shape);
      k.dispose();
    }
    // a slots package keeps the picker message
    final s = PackageBookingController(_bk(4, 'slots'), times: [bkTime(1, '16:00')], enroll: (c) async => throw taken);
    while (s.step != BkStep.confirm) {
      await s.next();
    }
    await s.next();
    expect(s.error, 'pkb_err_time_taken'.tr);
    expect(s.step, BkStep.times);
    s.dispose();
  });

  test('the Saudi strings of this round (T08-3, review)', () {
    String ar(String k) => '${(translation[k] as Map)['ar']}';
    expect(ar('u6_agree_body'), 'اتفق مع المعلم على المكان والموعد قبل ما تحجز.');
    expect(ar('w27t_times_q'), 'من يحدد المواعيد؟');
    expect(ar('w27t_err_fixed_max'), isNot(matches(RegExp(r'[0-9]'))));
    expect(ar('r5_err_teacher_busy'), 'المعلم ما عاد متاح في هالمواعيد، شوف باقة ثانية.');
    final sync = jsonDecode(File('sync/translation_alfaheem.json').readAsStringSync()) as Map<String, dynamic>;
    for (final k in ['u6_agree_title', 'u6_agree_body', 'u6_agree_body_mine', 'u6_agree_action', 'u6_agree_phone', 'r5_err_teacher_busy', 'w27t_times_q', 'w27t_err_fixed_max']) {
      final e = sync[k] as Map<String, dynamic>;
      expect(e['ar'], ar(k), reason: k);
      expect('${e['base_ar']}', isNotEmpty, reason: k);
    }
  });

  test('a group or a fixed package sends no times, even with times in the controller', () async {
    for (final shape in ['group', 'fixed']) {
      BkBookingChoice? sent;
      final k = PackageBookingController(_bk(1, shape), prefillName: 'سارة', prefillPhone: '0550000000', times: [bkTime(0, '16:30')],
          enroll: (c) async {
        sent = c;
        throw StateError('stop');
      });
      k.address.text = 'حي النرجس، شارع ١٢';
      for (var i = 0; i < 4 && k.step != BkStep.confirm; i++) {
        await k.next();
      }
      expect(k.step, BkStep.confirm, reason: shape);
      await k.next();
      expect(sent, isNotNull, reason: shape);
      expect(sent!.times, isEmpty, reason: shape);
      k.dispose();
    }
    final s = PackageBookingController(_bk(4, 'slots'), times: [bkTime(1, '16:00')]);
    expect(s.choice.times, hasLength(1));
    s.dispose();
  });

  group('the sheet', () {
    for (final shape in ['group', 'group_none', 'fixed']) {
      testWidgets('$shape: no picker, the times read only', (t) async {
        final k = PackageBookingController(_bk(1, shape), prefillName: 'سارة', prefillPhone: '0550000000');
        expect(k.steps.first, isNot(BkStep.times));
        await t.pumpWidget(layoutHost(SingleChildScrollView(child: PackageBookingSheetView(controller: k, onNext: () {})), scale: 1));
        expect(find.byKey(const ValueKey('pkb.times.slots')), findsNothing);
        expect(find.byKey(const ValueKey('pkb.times.agreed')), findsNothing);
        expect(find.byKey(const ValueKey('pkb.imposed')), findsOneWidget, reason: 'the first step says the times');
        expect(find.text('w27b_your_times'.tr), findsOneWidget);
        if (shape == 'fixed') expect(find.byKey(const ValueKey('pkb.imposed.0@16:30')), findsOneWidget);
        if (shape == 'group_none') expect(find.text('w27b_times_announced'.tr), findsOneWidget);
        // the summary says them too
        k.index = k.steps.indexOf(BkStep.confirm);
        await t.pumpWidget(layoutHost(SingleChildScrollView(child: PackageBookingSheetView(controller: k, onNext: () {}, coupon: const SizedBox())), scale: 1));
        expect(find.byKey(const ValueKey('pkb.summary')), findsOneWidget);
        expect(find.byKey(const ValueKey('pkb.imposed')), findsOneWidget);
        k.dispose();
      });
    }

    for (final shape in ['slots', 'agreed']) {
      testWidgets('$shape: the picker stays', (t) async {
        final k = PackageBookingController(_bk(1, shape));
        expect(k.step, BkStep.times);
        await t.pumpWidget(layoutHost(SingleChildScrollView(child: PackageBookingSheetView(controller: k, onNext: () {})), scale: 1));
        expect(find.byKey(ValueKey('pkb.times.$shape')), findsOneWidget);
        expect(find.byKey(const ValueKey('pkb.imposed')), findsNothing);
        k.dispose();
      });
    }

    testWidgets('the read-only block: every screen size', (t) async {
      final fixed = bkImposedTimes(_bk(1, 'fixed'))!;
      final group = bkImposedTimes(_bk(2, 'group'))!;
      final none = bkImposedTimes(_bk(3, 'group_none'))!;
      await expectNoLayoutErrors(
          t,
          () => SingleChildScrollView(
                child: Column(children: [BkImposedTimesBlock(times: fixed), BkImposedTimesBlock(times: group), BkImposedTimesBlock(times: none)]),
              ));
    });
  });

  testWidgets('the status of a fixed request: my times, never «proposed»', (t) async {
    final p = _bk(1, 'fixed', mine: {'status': 'requested'});
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: PackageBookingStatus(package: p)), scale: 1));
    expect(find.text('pkb_times_mine'.tr), findsOneWidget);
    expect(find.text('pkb_times_proposed'.tr), findsNothing);
  });

  testWidgets('the parent: the read-only times on the card and the note', (t) async {
    final fixed = PaOfferPackage.fromJson(_json(1, 'fixed'));
    final group = PaOfferPackage.fromJson(_json(2, 'group'));
    final slots = PaOfferPackage.fromJson(_json(3, 'slots'));
    expect(paImposedTimes(fixed), hasLength(2));
    expect(paImposedTimesLine(fixed), contains(paTimesLabel(paImposedTimes(fixed))));
    // the group's schedule reads as its days and time; a group without one, «المواعيد يعلنها المعلم»
    expect(paImposedTimesLine(group), packageScheduleText(group.schedule, group.shape.sessionsCount));
    expect(paImposedTimesLine(group), isNot('w27b_parent_group_line'.tr));
    expect(paImposedTimesLine(PaOfferPackage.fromJson(_json(4, 'group_none'))), 'w27b_times_announced'.tr);
    expect(paImposedTimesLine(slots), isNull);
    await expectNoLayoutErrors(
        t, () => SingleChildScrollView(child: Column(children: [PaImposedTimesNote(package: fixed), PaImposedTimesNote(package: group)])));
  });

  group('the desk', () {
    PkdBooking booking(String groupType, String timeMode, {List<Map<String, dynamic>> times = const []}) => PkdBooking.fromJson({
          'enrollment_id': 7,
          'package_id': 1,
          'package_title': 'باقة',
          'group_type': groupType,
          'time_mode': timeMode,
          'mode': 'in_person',
          'status': 'requested',
          'student': {'id': 3, 'name': 'سارة'},
          'times': times,
          'needs_times': groupType == 'individual',
        });

    test('accept opens the times sheet only for times the student chose', () {
      expect(pkdAcceptAsksTimes('slots'), isTrue);
      expect(pkdAcceptAsksTimes('agreed'), isTrue);
      expect(pkdAcceptAsksTimes('fixed'), isFalse);
      expect(pkdAcceptAsksTimes(null), isFalse);
      expect(pkdTeacherSetTimes(booking('individual', 'fixed')), isTrue);
      expect(pkdTeacherSetTimes(booking('group', 'fixed')), isTrue);
      expect(pkdTeacherSetTimes(booking('individual', 'agreed')), isFalse);
    });

    testWidgets('a fixed request reads «مواعيد الباقة», a group the group times', (t) async {
      final fixed = booking('individual', 'fixed', times: [
        {'day': 0, 'start': '16:30'},
      ]);
      await t.pumpWidget(layoutHost(SingleChildScrollView(child: BookingRequestCard(booking: fixed, onAccept: () {}, onDecline: () {})), scale: 1));
      expect(find.text('w27b_desk_package_times'.tr), findsOneWidget);
      expect(find.text('pkd_times_proposed'.tr), findsNothing);
      await t.pumpWidget(layoutHost(SingleChildScrollView(child: BookingRequestCard(booking: booking('individual', 'fixed'), onAccept: () {})), scale: 1));
      expect(find.byKey(const ValueKey('pkd.booking.7.needs_times')), findsNothing, reason: 'nothing for the student to pick');
      final group = booking('group', 'fixed');
      await t.pumpWidget(layoutHost(SingleChildScrollView(child: BookingRequestCard(booking: group, onAccept: () {})), scale: 1));
      expect(find.byKey(const ValueKey('pkd.booking.7.group_times')), findsOneWidget);
      await expectNoLayoutErrors(t, () => SingleChildScrollView(child: BookingRequestCard(booking: group, onAccept: () {}, onDecline: () {})));
    });
  });
}
