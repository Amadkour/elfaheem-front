// A group package's weekly schedule with a time PER DAY and a clear end (fx1229): the rule's wire shape (`day_times`
// only when the days differ, an older one-time rule untouched), the sentence every reader prints, the end line, and
// the picker's rows at 320x640 and 1400x900, Arabic + English, textScaler 1.3.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_picker.dart';
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart';
import 'package:flutter_education_app/features/calendar/recurrence/series_actions.dart' show seriesRuleAtClock;
import 'package:flutter_education_app/features/teachers/package_wizard.dart' show packageScheduleSynced;
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show packageScheduleText;
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const sat = 5, mon = 0, wed = 2;

/// Saturday 17:00 and Monday 10:00, two hours, 8 classes from Sat 1 Mar 2031.
RecurrenceRule satMon({int count = 8}) => RecurrenceRule(
      freq: RecurrenceFreq.weekly,
      weekdays: const [mon, sat],
      startDate: DateTime(2031, 3, 1),
      count: count,
      startTime: 10 * 60,
      endTime: 12 * 60,
      tz: 'Asia/Riyadh',
      dayTimes: const {mon: 10 * 60, sat: 17 * 60},
    );

void main() {
  AppDigits.configure('latin');
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() => AppConfig.lang = 'en');

  group('the rule', () {
    test('day_times goes on the wire only when the days differ, and comes back', () {
      final j = satMon().toJson();
      expect(j['day_times'], [
        {'day': mon, 'start': '10:00', 'end': '12:00'},
        {'day': sat, 'start': '17:00', 'end': '19:00'},
      ]);
      expect((j['start_time'], j['end_time'], j['count']), ('10:00', '12:00', 8));
      final back = RecurrenceRule.fromJson(j)!;
      expect((back.startOn(sat), back.startOn(mon), back.perDay, back.lengthMinutes), (17 * 60, 10 * 60, true, 120));
      // the same time on both days: the older shape, no key at all
      final same = satMon().withDayTimes(const {mon: 600, sat: 600});
      expect(same.perDay, isFalse);
      expect(same.toJson().containsKey('day_times'), isFalse);
    });

    test('an older rule (one time for every day) reads as before', () {
      final old = RecurrenceRule.fromJson({
        'freq': 'weekly', 'weekdays': [mon, sat], 'start_date': '2031-03-01', 'start_time': '18:00', 'end_time': '19:00', 'count': 8,
      })!;
      expect((old.perDay, old.startOn(sat), old.startOn(mon)), (false, 18 * 60, 18 * 60));
      expect(old.dayTimes, isEmpty);
      expect(old.toJson().containsKey('day_times'), isFalse);
      expect(describeRule(old, 'en', h24: true, sessions: true), 'Every week on Mon and Sat, 18:00 to 19:00, for 8 sessions');
    });

    test('the sentence names each day with its own time', () {
      expect(describeRule(satMon(), 'en', h24: false, sessions: true), 'Every week, Mon 10:00\u00A0AM, Sat 5:00\u00A0PM, for 8 sessions');
      expect(describeRule(satMon(), 'ar', h24: false, sessions: true), 'كل أسبوع، الاثنين 10:00\u00A0ص، السبت 5:00\u00A0م، لـ8 حصص');
      // what the package card, the booking summary and the review page print
      AppConfig.lang = 'ar';
      expect(packageScheduleText(satMon().toJson(), 8), contains('الاثنين 10:00\u00A0ص، السبت 5:00\u00A0م'));
      expect(recurrenceDayTimes(satMon(), 'ar', range: true), ['الاثنين 10:00\u00A0ص – 12:00\u00A0م', 'السبت 5:00\u00A0م – 7:00\u00A0م']);
    });

    test('the end: the last class is the count-th date, and the line says weeks, classes and that day', () {
      final r = satMon();
      expect(r.lastDate(), DateTime(2031, 3, 24)); // Sat 1, Mon 3, … Sat 22, Mon 24 March
      expect(r.matches(DateTime(2031, 3, 29)), isTrue, reason: 'the step alone goes on; the count ends it');
      expect(recurrenceEndLine(r), '4 weeks · 8 classes · last class Mon 24 Mar');
      AppConfig.lang = 'ar';
      expect(recurrenceEndLine(r), '4 أسابيع · 8 حصص · آخر حصة الاثنين 24 مارس');
      expect(recurrenceEndLine(satMon(count: 16)), startsWith('8 أسابيع · 16 حصة · '));
    });

    test('a changed session length moves every day\'s end; the start date and a moved class keep the days', () {
      final j = packageScheduleSynced(satMon().toJson(), sessionsCount: 8, sessionMinutes: 90)!;
      expect(j['day_times'], [
        {'day': mon, 'start': '10:00', 'end': '11:30'},
        {'day': sat, 'start': '17:00', 'end': '18:30'},
      ]);
      // "this and following" on a Saturday class dragged to 18:00 Riyadh (15:00 UTC): Saturday moves, Monday stays
      final moved = seriesRuleAtClock(satMon(), DateTime.utc(2031, 3, 8, 15), DateTime.utc(2031, 3, 8, 17));
      expect((moved.startOn(sat), moved.startOn(mon), moved.lengthMinutes), (18 * 60, 10 * 60, 120));
    });
  });

  group('the picker', () {
    final start = DateTime(2031, 3, 1, 17);
    Widget picker(RecurrenceRule? rule, ValueChanged<RecurrenceRule?> onChanged, {bool enabled = true}) => SingleChildScrollView(
          child: RecurrencePicker(
            rule: rule,
            start: start,
            end: start.add(const Duration(hours: 2)),
            fixedCount: 8,
            perDayTimes: true,
            enabled: enabled,
            hint: 'w29d_hint'.tr,
            onChanged: onChanged,
          ),
        );

    testWidgets('one row per chosen day; a new day takes the previous day\'s time; a day off loses its row', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 1600);
      addTearDown(tester.view.reset);
      RecurrenceRule? got = RecurrenceRule(
          freq: RecurrenceFreq.weekly, weekdays: const [sat], startDate: DateTime(2031, 3, 1), count: 8, startTime: 17 * 60, endTime: 19 * 60);
      await tester.pumpWidget(layoutHost(StatefulBuilder(builder: (ctx, set) => picker(got, (r) => set(() => got = r))), scale: 1));
      await tester.pump();
      expect(find.byType(RecurrenceDayTimeRow), findsOneWidget);
      expect(find.byKey(const ValueKey('recurrence.from')), findsNothing, reason: 'the one from–to gave way to the rows');
      expect(find.byKey(const ValueKey('recurrence.hint')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('recurrence.day.$mon')));
      await tester.pump();
      expect(got!.weekdays.toSet(), {mon, sat});
      expect((got!.startOn(mon), got!.startOn(sat), got!.perDay), (17 * 60, 17 * 60, false), reason: 'the same time costs nothing');
      expect(find.byType(RecurrenceDayTimeRow), findsNWidgets(2));
      expect(find.text('4 weeks · 8 classes · last class Mon 24 Mar'), findsOneWidget);

      // Monday gets its own time (the time dialog is the platform's: its result is driven through the callback)
      tester.widget<RecurrencePicker>(find.byType(RecurrencePicker)).onChanged(got!.withDayTimes({...got!.dayTimes, mon: 10 * 60}));
      await tester.pump();
      expect((got!.startOn(mon), got!.startOn(sat), got!.perDay), (10 * 60, 17 * 60, true));
      expect(find.textContaining('Mon 10:00\u00A0AM, Sat 5:00\u00A0PM'), findsOneWidget, reason: 'the live summary');
      expect(tester.widget<RecurrenceDayTimeRow>(find.byKey(const ValueKey('recurrence.day_time.$sat'))).start, 17 * 60);

      // a third day starts with the last day's time; taking Monday off drops its row and its time
      await tester.tap(find.byKey(const ValueKey('recurrence.day.$wed')));
      await tester.pump();
      expect(got!.startOn(wed), 17 * 60, reason: 'the previous (last shown) day is Saturday in English order');
      await tester.tap(find.byKey(const ValueKey('recurrence.day.$mon')));
      await tester.pump();
      expect(got!.weekdays.toSet(), {wed, sat});
      expect(got!.dayTimes.containsKey(mon), isFalse);
      expect(find.byType(RecurrenceDayTimeRow), findsNWidgets(2));
    });

    testWidgets('no day yet: seven chips; the first tap gives that day its row, the last one off clears the schedule', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 1600);
      addTearDown(tester.view.reset);
      AppConfig.setDisableList(['calendar.recurring']); // the meetings' switch never hides a group's days
      addTearDown(() => AppConfig.setDisableList([]));
      RecurrenceRule? got;
      await tester.pumpWidget(layoutHost(StatefulBuilder(builder: (ctx, set) => picker(got, (r) => set(() => got = r))), scale: 1));
      await tester.pump();
      expect(find.byKey(const ValueKey('recurrence.day.$wed')), findsOneWidget);
      expect(find.byType(RecurrenceDayTimeRow), findsNothing);
      for (final k in ['recurrence.freq', 'recurrence.any_time', 'recurrence.from']) {
        expect(find.byKey(ValueKey(k)), findsNothing, reason: k);
      }
      await tester.tap(find.byKey(const ValueKey('recurrence.day.$wed')));
      await tester.pump();
      expect((got!.freq, got!.startOn(wed), got!.lengthMinutes, got!.count), (RecurrenceFreq.weekly, 17 * 60, 120, 8));
      expect(got!.weekdays, [wed]);
      // the row sits between the days and the start date
      double y(Key k) => tester.getTopLeft(find.byKey(k)).dy;
      expect(y(const ValueKey('recurrence.day_time.$wed')), greaterThan(y(const ValueKey('recurrence.day.$wed'))));
      expect(y(const ValueKey('recurrence.day_time.$wed')), lessThan(y(const ValueKey('recurrence.start_date'))));
      await tester.tap(find.byKey(const ValueKey('recurrence.day.$wed')));
      await tester.pump();
      expect(got, isNull);
    });

    testWidgets('an older every-day rule reads as its days and turns weekly only when something changes', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 1800);
      addTearDown(tester.view.reset);
      final daily = RecurrenceRule(
          freq: RecurrenceFreq.daily, skipWeekdays: const [4], startDate: DateTime(2031, 3, 1), count: 8, startTime: 17 * 60, endTime: 19 * 60);
      RecurrenceRule? got = daily;
      var calls = 0;
      await tester.pumpWidget(layoutHost(StatefulBuilder(
          builder: (ctx, set) => picker(got, (r) {
                calls++;
                set(() => got = r);
              })), scale: 1));
      await tester.pump();
      expect(find.byType(RecurrenceDayTimeRow), findsNWidgets(6));
      expect((calls, identical(got, daily)), (0, true));
      await tester.tap(find.byKey(const ValueKey('recurrence.day.$wed')));
      await tester.pump();
      expect((got!.freq, got!.weekdays.length, got!.startOn(mon)), (RecurrenceFreq.weekly, 5, 17 * 60));
      expect(got!.skipWeekdays, isEmpty);
    });

    testWidgets('an older every-two-days rule keeps its step and its one time', (tester) async {
      final r = RecurrenceRule(
          freq: RecurrenceFreq.custom, interval: 2, startDate: DateTime(2031, 3, 1), count: 8, startTime: 17 * 60, endTime: 19 * 60);
      await tester.pumpWidget(layoutHost(picker(r, (_) {})));
      await tester.pump();
      expect(find.byKey(const ValueKey('recurrence.legacy_days')), findsOneWidget);
      expect(find.byKey(const ValueKey('recurrence.from')), findsOneWidget);
      expect(find.byType(RecurrenceDayTimeRow), findsNothing);
      await expectNoLayoutErrors(tester, () => picker(r, (_) {}));
    });

    testWidgets('no day chosen at every size', (tester) async {
      await expectNoLayoutErrors(tester, () => picker(null, (_) {}));
    });

    testWidgets('a locked schedule shows the rows but changes nothing', (tester) async {
      var calls = 0;
      await tester.pumpWidget(layoutHost(picker(satMon(), (_) => calls++, enabled: false)));
      await tester.pump();
      expect(find.byType(RecurrenceDayTimeRow), findsNWidgets(2));
      expect(tester.widget<RecurrenceDayTimeRow>(find.byType(RecurrenceDayTimeRow).first).onTap, isNull);
      expect(calls, 0);
    });

    testWidgets('two days with their own times at every size', (tester) async {
      await expectNoLayoutErrors(tester, () => picker(satMon(), (_) {}));
    });

    testWidgets('seven days, sixteen classes at every size', (tester) async {
      final all = RecurrenceRule(
        freq: RecurrenceFreq.weekly,
        weekdays: const [0, 1, 2, 3, 4, 5, 6],
        startDate: DateTime(2031, 3, 1),
        count: 16,
        startTime: 23 * 60 + 30,
        endTime: 1 * 60,
        dayTimes: const {0: 600, 1: 630, 2: 660, 3: 720, 4: 780, 5: 1020, 6: 1410},
      );
      await expectNoLayoutErrors(tester, () => picker(all, (_) {}));
    });

    testWidgets('one day row alone at every size', (tester) async {
      await expectNoLayoutErrors(
          tester, () => Padding(padding: const EdgeInsets.all(8), child: RecurrenceDayTimeRow(day: wed, start: 23 * 60 + 30, minutes: 120, onTap: () {})));
    });
  });
}
