// W27 fix round, the parent's side of «times belong to the package» (D-3101, D-3102): a booked group names its days
// and time (its schedule, else «المواعيد يعلنها المعلم قبل البدء») while the booking is open, and the weekly-count
// chip belongs to an individual package only (a group's schedule line already says its days).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/parent/pay/pa_package_card.dart';
import 'package:flutter_education_app/features/parent/pay/pa_packages_api.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show packageScheduleText;
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _weekly = {
  'freq': 'weekly',
  'interval': 1,
  'weekdays': [6, 1],
  'start_date': '2027-01-03',
  'start_time': '17:00',
  'end_time': '18:00',
};

Map<String, dynamic> _booking({
  String status = 'approved',
  String group = 'group',
  Map<String, dynamic>? schedule,
  bool inOffer = false,
  List<Map<String, dynamic>> times = const [],
}) =>
    {
      'enrollment_id': 41,
      'status': status,
      'course': {'id': 5, 'name_ar': 'الكيمياء', 'name_en': 'Chemistry'},
      'teacher': {'user_id': 7, 'name': 'أ. سارة القحطاني'},
      'times': times,
      'can_pay': status == 'approved',
      'can_cancel': true,
      'package': {
        'id': 9,
        'title': 'مجموعة الكيمياء للصف الثالث المتوسط',
        'mode': 'live',
        'sessions_count': 8,
        'session_minutes': 60,
        'price': 300,
        'currency': 'SAR',
        if (!inOffer && schedule != null) 'schedule': schedule,
        'offer': {
          'group_type': group,
          'time_mode': group == 'group' ? 'fixed' : 'slots',
          'weekly_sessions': 2,
          if (inOffer && schedule != null) 'schedule': schedule,
        },
      },
    };

PaChildBooking _b({
  String status = 'approved',
  String group = 'group',
  Map<String, dynamic>? schedule,
  bool inOffer = false,
  List<Map<String, dynamic>> times = const [],
}) =>
    PaChildBooking.fromJson(_booking(status: status, group: group, schedule: schedule, inOffer: inOffer, times: times));

Widget _card(PaChildBooking b) => SingleChildScrollView(child: PaPackageCard(booking: b, onPay: () async {}, onCancel: () async {}));

void main() {
  setUp(() {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    AppConfig.lang = 'ar';
    AppConfig.setDisableList(const []);
  });

  group('the booked group names its days and time (D-3102)', () {
    test('the schedule is read from the package or its offer', () {
      expect(_b(schedule: _weekly).package.schedule, isNotNull);
      expect(_b(schedule: _weekly, inOffer: true).package.schedule, isNotNull);
      expect(_b().package.schedule, isNull);
      expect(PaChildBooking.fromJson(_booking(schedule: const {})).package.schedule, isNull, reason: 'an empty rule is no schedule');
    });

    test('the line: the schedule, else «announced»; open bookings only; never for an individual', () {
      final set = packageScheduleText(_weekly, 8);
      expect(set, isNotNull);
      for (final st in ['requested', 'approved', 'pending_payment', 'active']) {
        expect(paBookedScheduleLine(_b(status: st, schedule: _weekly)), set, reason: st);
        expect(paBookedScheduleLine(_b(status: st)), 'w27b_times_announced'.tr, reason: st);
      }
      for (final st in ['declined', 'cancelled', 'expired']) {
        expect(paBookedScheduleLine(_b(status: st, schedule: _weekly)), isNull, reason: st);
      }
      expect(paBookedScheduleLine(_b(group: 'individual', schedule: _weekly)), isNull);
    });

    for (final st in ['approved', 'pending_payment', 'active']) {
      testWidgets('the card draws it, $st', (t) => expectNoLayoutErrors(t, () => _card(_b(status: st, schedule: _weekly)), act: (t) async {
            expect(find.byKey(const ValueKey('pkp.booking.41.schedule')), findsOneWidget);
          }));
    }

    testWidgets('no schedule yet: «announced» on the card', (t) => expectNoLayoutErrors(t, () => _card(_b(status: 'requested')), act: (t) async {
          expect(find.text('w27b_times_announced'.tr), findsOneWidget);
        }));

    testWidgets('an individual booking keeps its own chosen times and no schedule line', (t) async {
      final b = _b(group: 'individual', times: const [
        {'day': 6, 'start': '17:00'},
        {'day': 1, 'start': '17:00'},
      ]);
      await expectNoLayoutErrors(t, () => _card(b), act: (t) async {
        expect(find.byKey(const ValueKey('pkp.booking.41.schedule')), findsNothing);
        expect(find.text(paTimesLabel(b.times)), findsOneWidget);
      });
    });
  });

  group('the weekly-count chip (D-3101)', () {
    test('an individual package shows it; a group does not', () {
      const individual = PaPackageShape(mode: 'live', groupType: 'individual', timeMode: 'slots', weeklySessions: 2);
      const group = PaPackageShape(mode: 'live', groupType: 'group', timeMode: 'fixed', weeklySessions: 1);
      AppConfig.lang = 'en';
      expect(individual.chips(), contains('2 sessions a week'));
      expect(group.chips().where((c) => c.contains('a week')), isEmpty);
      expect(group.chips(), contains('pkp_times_fixed'.tr));
      AppConfig.lang = 'ar';
      expect(group.chips().where((c) => c.contains('أسبوعيًا')), isEmpty);
    });
  });
}
