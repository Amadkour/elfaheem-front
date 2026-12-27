// VISUAL review renders of the teacher's schedule (redesign T2b, Tea2Schedule cal / month / list): 390x844 and
// 1360x900, Arabic and English, light, CAST demo data (أ. ماجد الشهري's week, his maths class live at 7:30 pm on
// Tuesday 24 Nov 2026). Compared by eye with D:/platform/redesign-ref/ref/teacher/050_* … 054_*. Not a CI suite.
//
//   flutter test test/visual/redesign/t2b --update-goldens [--plain-name schedule]
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show translation;
import 'package:flutter_education_app/features/calendar/calendar_meeting.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/calendar/calendar_models.dart' show CalView;
import 'package:flutter_education_app/features/calendar/schedule_page.dart';
import 'package:flutter_education_app/features/calendar/schedule_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/redesign/t2b_fakes.dart';
import '../../../support/teacher_timetable_fakes.dart';
import '../kit_golden_harness.dart';

void main() {
  late StorageService storage;
  setUpAll(() async {
    storage = await kitGoldenSetUp();
    // round 3's strings (D-2325), not yet folded into translation.json
    for (final f in ['docs/teacher-home/strings/C1.json', 'docs/teacher-home/strings/C2.json']) {
      if (File(f).existsSync()) translation.addAll(jsonDecode(File(f).readAsStringSync()) as Map<String, dynamic>);
    }
  });

  // «جدولي» · «التقويم» · «القادمة» (W32): the weekly timetable, its first tab
  for (final (name, api) in [('week', () => FakeTimetableApi()), ('empty', () => FakeTimetableApi(json: const {'items': []})), ('crowded', () => FakeTimetableApi(json: crowdedTimetableJson()))]) {
    testWidgets('schedule timetable $name', (tester) async {
      await kitRender(
        tester,
        't2b_timetable_$name',
        () => SchedulePage(
          key: UniqueKey(),
          api: const T2bCalApi(),
          store: CalendarStore(),
          now: t2bNow,
          liveKeys: const {'session:2'},
          weeklyGet: t2bWeekly,
          role: 'teacher',
          asTab: true,
          timetableApi: api(),
        ),
        storage: storage,
        sizes: const [Size(390, 844), Size(1366, 900)],
        modes: name == 'week' ? const [false, true] : const [false],
        langs: const ['ar'],
      );
    });
  }

  for (final (name, view) in [('week', CalView.week), ('month', CalView.month), ('list', CalView.agenda)]) {
    testWidgets('schedule $name', (tester) async {
      await kitRender(
        tester,
        't2b_schedule_$name',
        () => SchedulePage(
          api: const T2bCalApi(),
          store: CalendarStore(),
          now: t2bNow,
          liveKeys: const {'session:2'},
          weeklyGet: t2bWeekly,
          role: 'teacher',
          initialView: view,
          asTab: true,
        ),
        storage: storage,
        modes: const [false],
        langs: name == 'week' ? const ['ar', 'en'] : const ['ar'],
      );
    });
  }

  // the sheets, drawn as the page (a pushed sheet sits above the captured boundary)
  Widget sheet(Widget child) => T2Scope(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: Material(child: child)),
        ),
      );

  testWidgets('schedule new meeting', (tester) async {
    await t2bSetUp();
    await kitRender(tester, 't2b_schedule_new', () => sheet(MeetingForm(api: const T2bCalApi(), start: t2bWall(1, 20))),
        storage: storage, modes: const [false], langs: const ['ar'], grow: false);
  });

  testWidgets('schedule meeting', (tester) async {
    await t2bSetUp();
    await kitRender(tester, 't2b_schedule_meet', () => sheet(const MeetingSheet(api: T2bCalApi(), meetingId: 5)),
        storage: storage, modes: const [false], grow: false);
  });
}
