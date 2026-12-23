// The student home's journey card (D-120, amended 2026-10-31 "personal context"): it shows in the personal context
// with the server's block — also for a student who is ALSO an organization member — and never in Organization mode,
// for an organization login, with the switch off, or without a clear interest (no block). Data: the REAL /me/home
// payload of ../back/tests/contract/dump_payloads.py (test/fixtures/payloads/me_home_student_journey.json).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/core/home/me_home.dart';
import 'package:flutter_education_app/features/courses/roadmap/journey_page.dart';
import 'package:flutter_education_app/features/courses/roadmap/roadmap_api.dart';
import 'package:flutter_education_app/features/home/student/home_journey.dart';
import 'package:flutter_education_app/features/home/student/home_roadmap.dart';
import 'package:flutter_education_app/features/home/student/home_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/layout_harness.dart';

Map<String, dynamic> _home() => Map<String, dynamic>.from(
      (jsonDecode(File('test/fixtures/payloads/me_home_student_journey.json').readAsStringSync()) as Map)['payload'] as Map,
    );

const _member = {
  'items': [
    {
      'organization': {'id': 7, 'name_ar': 'جامعة', 'name_en': 'Uni', 'status': 'approved'},
      'role': 'member',
    },
  ],
};

/// What the home draws in the journey slot: the card, or nothing.
Widget _slot(Map<String, dynamic>? raw, {String role = 'student'}) {
  final j = homeJourney(raw, role: role);
  return j == null ? const SizedBox.shrink() : HomeJourneyCard(journey: j, onTap: () {});
}

void main() {
  late AppModeController mode;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
    AppConfig.setOrgsEnabled(true);
    AppModeController.applyContext = (_) {};
    mode = AppModeController.instance;
    mode.debugSet(_member, mode: AppMode.individual, orgId: 7);
  });
  tearDown(() {
    AppConfig.disableList = [];
    mode.debugSet(const {}, mode: AppMode.individual);
  });

  test('the fixture is a real card (a block with its next step)', () {
    final raw = MeHome.fromJson(_home()).journey;
    expect(raw, isNotNull);
    expect(Journey.fromJson(raw), isNotNull);
  });

  testWidgets('personal context, a member of an organization, with data: the card shows on the home body', (t) async {
    expect(mode.available, isTrue, reason: 'the student IS an organization member');
    expect(mode.isOrg, isFalse);
    final home = MeHome.fromJson(_home());
    await t.pumpWidget(layoutHost(SingleChildScrollView(
      child: StudentHomeBody(data: StudentHomeData(home: home, now: DateTime.utc(2026, 10, 31, 9)), onTab: (_) {}, onOpenJourney: () {}),
    )));
    await t.pump();
    expect(find.byType(HomeRoadmapCard), findsOneWidget);
    expect(homeJourney(home.journey), isNotNull);
    expect(roadmapOrgAccount('student'), isFalse, reason: 'membership alone no longer hides the roadmap');
  });

  testWidgets('Organization mode: no card', (t) async {
    final raw = MeHome.fromJson(_home()).journey;
    await t.pumpWidget(layoutHost(_slot(raw)));
    expect(find.byType(HomeJourneyCard), findsOneWidget);
    mode.debugSet(_member, mode: AppMode.organization, orgId: 7);
    expect(mode.isOrg, isTrue);
    await t.pumpWidget(layoutHost(_slot(raw)));
    expect(find.byType(HomeJourneyCard), findsNothing);
    expect(homeJourney(raw), isNull);
    expect(roadmapOrgAccount('student'), isTrue);
  });

  testWidgets('no clear interest yet (the server sends no block): no journey card; the road is drawn only with a course of mine', (t) async {
    await t.pumpWidget(layoutHost(_slot(null)));
    expect(find.byType(HomeJourneyCard), findsNothing);
    // a block without a next step is no card either
    expect(homeJourney(const {'source': 'interest', 'next': <String, dynamic>{}}), isNull);
    final home = MeHome.fromJson({..._home()}..remove('journey'));
    await t.pumpWidget(layoutHost(SingleChildScrollView(
      child: StudentHomeBody(data: StudentHomeData(home: home, now: DateTime.utc(2026, 10, 31, 9)), onTab: (_) {}),
    )));
    await t.pump();
    // round 6: a road with no real station (no journey, no course of mine) is not drawn at all
    expect(find.byType(HomeRoadmapCard), findsNothing);
    // S3: one course and no next lesson is not a road either
    final lone = MeHome.fromJson({..._home(), 'courses_progress': [{'course_id': 7, 'name_ar': 'جبر', 'name_en': 'Algebra', 'progress': 20}]}..remove('journey'));
    await t.pumpWidget(layoutHost(SingleChildScrollView(
      child: StudentHomeBody(data: StudentHomeData(home: lone, now: DateTime.utc(2026, 10, 31, 9)), onTab: (_) {}),
    )));
    await t.pump();
    expect(find.byType(HomeRoadmapCard), findsNothing);
    final withCourse = MeHome.fromJson({..._home(), 'courses_progress': [{'course_id': 7, 'name_ar': 'جبر', 'name_en': 'Algebra', 'progress': 20, 'next_lecture': {'id': 3, 'name': 'درس', 'scheduled_at': '2026-11-01T10:00:00Z'}}]}..remove('journey'));
    await t.pumpWidget(layoutHost(SingleChildScrollView(
      child: StudentHomeBody(data: StudentHomeData(home: withCourse, now: DateTime.utc(2026, 10, 31, 9)), onTab: (_) {}),
    )));
    await t.pump();
    expect(find.byType(HomeRoadmapCard), findsOneWidget, reason: 'the road of the course I study with its next lesson');
  });

  test('an organization login or a switch off: no card', () {
    final raw = MeHome.fromJson(_home()).journey;
    expect(homeJourney(raw, role: 'org-admin'), isNull);
    expect(homeJourney(raw, role: 'org-staff'), isNull);
    AppConfig.disableList = [kRoadmapJourneyKey];
    expect(homeJourney(raw), isNull);
    AppConfig.disableList = [kRoadmapKey];
    expect(homeJourney(raw), isNull);
    AppConfig.disableList = [];
    expect(homeJourney(raw), isNotNull);
  });

  // ── D-309 ──
  test('the home block carries the whole path, so the page needs no call', () {
    final j = Journey.fromJson(MeHome.fromJson(_home()).journey)!;
    expect(j.steps, isNotEmpty);
    expect(j.steps.where((s) => s.current).single.id, j.next.id);
    expect(journeyComplete(j), isTrue);
    expect(journeyComplete(Journey.fromJson({...MeHome.fromJson(_home()).journey!}..remove('steps'))), isFalse,
        reason: 'an older server: the page asks /me/journey');
  });

  testWidgets('the card: Continue opens the next course, the card opens the path', (t) async {
    final home = MeHome.fromJson(_home());
    int? opened;
    var path = 0;
    await t.pumpWidget(layoutHost(SingleChildScrollView(
      child: StudentHomeBody(
        data: StudentHomeData(home: home, now: DateTime.utc(2026, 10, 31, 9)),
        onTab: (_) {},
        onOpenCourse: (id) => opened = id,
        onOpenJourney: () => path++,
      ),
    )));
    await t.pump();
    // the phone home puts the shortcut grid above it (D-631): bring the card into view first
    await t.ensureVisible(find.byKey(const ValueKey('home_journey.continue')));
    await t.tap(find.byKey(const ValueKey('home_journey.continue')));
    expect(opened, homeJourney(home.journey)!.next.id);
    await t.ensureVisible(find.byKey(const ValueKey('home.road.all')));
    await t.tap(find.byKey(const ValueKey('home.road.all')));
    expect(path, 1);
  });

  testWidgets('no journey + the hint from the server: the "pick your interests" invite', (t) async {
    final raw = {..._home(), 'journey': null, 'journey_hint': 'pick_interests'};
    final home = MeHome.fromJson(raw);
    expect(home.journeyHint, 'pick_interests');
    var picked = 0;
    await t.pumpWidget(layoutHost(SingleChildScrollView(
      child: StudentHomeBody(data: StudentHomeData(home: home, now: DateTime.utc(2026, 10, 31, 9)), onTab: (_) {}, onPickInterests: () => picked++),
    )));
    await t.pump();
    // home v2: the invitation is a chip of "Needs your attention"; with no course of mine there is no road (round 6)
    expect(find.byType(HomeJourneyInvite), findsNothing);
    expect(find.byType(HomeRoadmapCard), findsNothing);
    expect([for (final n in studentNudgesOf(home, onInterests: () => picked++)) n.id], ['path']);
    studentNudgesOf(home, onInterests: () => picked++).single.onTap();
    expect(picked, 1);
    final blank = homeStarterJourney(const []);
    expect((blank.steps.length, blank.next.id), (3, -1));
    final mine = homeStarterJourney(const [(7, 'أ', 'A', 100.0), (8, 'ب', 'B', 20.0), (9, 'ج', 'C', 0.0)]);
    expect((mine.next.id, mine.done, mine.steps.first.done), (8, 1, true));
    // one course: one real station, nothing made up after it (homeRoadFor decides whether it is a road)
    final one = homeStarterJourney(const [(7, 'أ', 'A', 10.0)]);
    expect((one.steps.length, one.next.id), (1, 7));
    expect(homeStarterJourney(const [(7, 'أ', 'A', 100.0)]).next.id, 7);
    // recommendations off, Organization mode, or no hint: nothing
    AppConfig.disableList = [kRoadmapRecsKey];
    expect(homeJourneyInvite(home.journeyHint), isFalse);
    AppConfig.disableList = [];
    expect(homeJourneyInvite(null), isFalse);
    expect(homeJourneyInvite('pick_interests', role: 'org-staff'), isFalse);
  });
}
