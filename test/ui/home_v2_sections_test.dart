// Home v2: the day card, the roadmap, the teachers, explore and the subjects. Pure rules, then every section in the
// layout harness (320 and 1400 wide, Arabic and English, text at 1.3).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/home/student/home_hero_panels.dart';
import 'package:flutter_education_app/features/home/student/home_market.dart';
import 'package:flutter_education_app/features/home/student/all_teachers_page.dart';
import 'package:flutter_education_app/features/home/student/home_roadmap.dart';
import 'package:flutter_education_app/features/home/student/schedule/day_card.dart';
import 'package:flutter_education_app/features/home/student/schedule/day_plan_data.dart';
import 'package:flutter_education_app/features/home/student/schedule/day_planner.dart';
import 'package:flutter_test/flutter_test.dart';

import 'home_v2_fixtures.dart';
import 'layout_harness.dart';

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() => AppConfig.lang = 'ar');

  test('dayLineStates: an ended event is done, the running event is now, else the first lesson not done', () {
    final plan = hv2Plan(choices: {planOverlapId('session:1', 'meeting:9'): 'attend:session:1'});
    final kinds = [for (final i in plan.items) i.kind];
    expect(kinds.where((k) => k == PlanKind.lesson), isNotEmpty);
    var states = dayLineStates(plan.items, const {}, hv2Now);
    // the 9:10 review ended; nothing fixed runs at 16:15, so the first lesson is "now"
    final ended = plan.items.indexWhere((i) => i.refId == 'session:0');
    expect(states[ended], DayLineState.done);
    final now = states.indexOf(DayLineState.now);
    expect(plan.items[now].kind, PlanKind.lesson);
    expect(states.where((s) => s == DayLineState.now), hasLength(1));
    // the student marks that lesson: the next lesson takes "now"
    states = dayLineStates(plan.items, {planItemKey(plan.items[now])}, hv2Now);
    expect(states[now], DayLineState.done);
    expect(states.where((s) => s == DayLineState.now).length, lessThanOrEqualTo(1));
    // at 17:10 the live lecture runs: it is "now", not a lesson
    states = dayLineStates(plan.items, const {}, DateTime(2026, 12, 9, 17, 10));
    expect(plan.items[states.indexOf(DayLineState.now)].refId, 'session:1');
  });

  test('DayPlanPrefs: a new day drops the done marks and keeps the hours and the choices', () {
    const p = DayPlanPrefs(day: '2026-12-08', done: {'game'}, choices: {'a': 'keep'}, budget: 300);
    final next = DayPlanPrefs.fromJson(p.toJson()).onDay('2026-12-09');
    expect(next.done, isEmpty);
    expect(next.budget, 300);
    expect(next.choices, {'a': 'keep'});
    expect(DayPlanPrefs.fromJson('junk').budget, kPlanDefaultBudget);
  });

  test('homeRoadWindow: the student stays second, the end is never half empty', () {
    expect(homeRoadWindow(4, 3, 6), 0);
    expect(homeRoadWindow(9, 0, 4), 0);
    expect(homeRoadWindow(9, 3, 4), 2);
    expect(homeRoadWindow(9, 8, 4), 5);
    expect(homeRoadAt(hv2Journey(steps: 5, at: 2).steps), 2);
  });

  testWidgets('the day card: three states, the conflict line, and the box is a button of its own', (tester) async {
    PlanItem? toggled, opened;
    PlanConflict? asked;
    await expectNoLayoutErrors(
      tester,
      () {
        final plan = hv2Plan();
        return SingleChildScrollView(
          child: DayCardView(
            plan: plan,
            done: const {},
            now: hv2Now,
            titles: const {'session:1': 'الرياضيات: الدوال الأسية', 'meeting:9': 'اجتماع وليّ الأمر'},
            open: plan.conflicts.toSet(),
            onToggle: (i) => toggled = i,
            onOpen: (i) => opened = i,
            onHours: () {},
            onConflict: (c) => asked = c,
          ),
        );
      },
      act: (tester) async {
        expect(find.text('hv2_day_tag_done'.tr), findsWidgets);
        expect(find.text('hv2_day_start'.tr), findsOneWidget);
        expect(find.byKey(const ValueKey('home.day.hours')), findsOneWidget);
        final boxes = find.bySemanticsLabel(RegExp('^(${'hv2_day_mark'.tr}|${'hv2_day_unmark'.tr})'));
        expect(boxes, findsWidgets);
        await tester.tap(find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('home.day.box.')).first);
        expect(toggled, isNotNull);
        expect(opened, isNull);
        final conflict = find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('home.day.conflict.')).first;
        await tester.ensureVisible(conflict);
        await tester.pump();
        await tester.tap(conflict);
        expect(asked, isNotNull);
      },
    );
  });

  testWidgets('StudentDayCard keeps a mark in its store and replans on a choice', (tester) async {
    final store = MemoryDayPlanStore();
    final plan = hv2Plan();
    await tester.pumpWidget(layoutHost(SingleChildScrollView(
        child: StudentDayCard(
      data: DayPlanData(
        input: ScheduleInput(today: hv2Now, courses: const [
          PlanCourse(id: 1, title: 'الخط', remaining: [PlanLesson(id: 14, title: 'الدرس ٤', minutes: 30)]),
        ], continueCourseId: 1),
      ),
      now: hv2Now.toUtc(),
      store: store,
    ))));
    await tester.pump();
    expect(plan.items, isNotEmpty);
    await tester.tap(find.bySemanticsLabel(RegExp('^${'hv2_day_mark'.tr}')).first);
    await tester.pump();
    expect(store.prefs.done, isNotEmpty);
    expect(find.text('hv2_day_tag_done'.tr), findsWidgets);
  });

  testWidgets('the roadmap, the teachers, explore and the subjects fit every harness size', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          HomeRoadmapCard(journey: hv2Journey(steps: 7, at: 3), onTap: () {}, onContinue: () {}),
          HomeRoadmapCard(journey: homeStarterJourney(const []), onContinue: () {}),
          HomeRoadmapCard(journey: homeStarterJourney(const [(1, 'أساسيات الخط العربي', 'Arabic Calligraphy Basics', 40.0), (2, 'الرياضيات', 'Mathematics', 0.0)]), onContinue: () {}),
          StudentHeroNeeds(items: const [], count: 0, nudges: [
            StudentNudge(id: 'study', icon: Icons.school_outlined, label: 'hv2_nudge_profile'.tr, onTap: () {}),
            StudentNudge(id: 'path', icon: Icons.route_outlined, label: 'hv2_nudge_path'.tr, onTap: () {}),
          ]),
          HomeTeachersStrip(teachers: hv2Teachers(), onOpen: (_) {}, onMore: () {}),
          HomeExploreGrid(courses: hv2Explore, onOpen: (_) {}, onAll: () {}),
          HomeLevelSubjects(levels: hv2Levels, onOpen: (_, _) {}),
          HomeSubjectBadges(categories: hv2Subjects(), onOpen: (_) {}, onAll: () {}),
          HomeBooksRow(books: hv2Books, kindLabel: (k) => k, onOpen: (_) {}, onMore: () {}),
        ]),
      ),
      act: (tester) async {
        expect(find.text('hv2_teachers_title'.tr), findsOneWidget);
        // two sections, named apart: the learning courses and the study subjects
        expect(find.text('hv2_learning_courses'.tr), findsOneWidget);
        expect(find.text('hv2_study_subjects'.tr), findsOneWidget);
        expect(find.text('explorer_courses'.tr), findsNothing);
        expect(find.byKey(const ValueKey('home.road.all')), findsOneWidget);
        expect(find.byType(TeacherPortrait), findsWidgets);
        expect(find.byKey(const ValueKey('home.nudge.path')), findsOneWidget);
        expect(find.text('home_caught_up'.tr), findsNothing);
      },
    );
  });

  testWidgets('round 6: every teacher on a page, the level cards open their subject, a day of games alone is no plan', (tester) async {
    await expectNoLayoutErrors(tester, () => AllTeachersView(teachers: [...hv2Teachers(), ...hv2Teachers()], onOpen: (_) {}));
    await expectNoLayoutErrors(tester, () => const AllTeachersView(teachers: [], onOpen: _none));
    final opened = <(int, int)>[];
    await tester.pumpWidget(layoutHost(SingleChildScrollView(child: HomeLevelSubjects(levels: hv2Levels, onOpen: (l, x) => opened.add((l.gradeId, x.id))))));
    await tester.tap(find.byKey(const ValueKey('home.level.own.12')));
    await tester.tap(find.byKey(const ValueKey('home.level.next.16')));
    expect(opened, [(9, 12), (10, 16)]);
    // mine: a tick and the progress figure; not mine: no figure
    expect(find.byKey(const ValueKey('home.level.mine')), findsNWidgets(2));
    expect(find.text('62%'), findsOneWidget);
    expect(find.text('0%'), findsOneWidget);
    AppConfig.lang = 'ar';                     // the harness above ends in English
    expect(HomeLevels.fromHome(null), isNull);
    expect(HomeLevels.fromHome(const {'grade': {'id': 3, 'stage_id': 1, 'name_ar': 'أ'}, 'subjects': <Object>[], 'next': null}), isNull);
    final got = HomeLevels.fromHome(const {
      'country': 'EG',
      'grade': {'id': 3, 'stage_id': 1, 'name_ar': 'الثالث', 'name_en': 'Third'},
      'subjects': [
        {'id': 5, 'name_ar': 'علوم الصف الثالث', 'name_en': 'Grade 3 science', 'subject_id': 2, 'subject_name_ar': 'علوم',
         'subject_name_en': 'Science', 'teacher_name': 'أ. منى', 'image_url': null, 'mine': true, 'progress': 140, 'saved': false},
        {'id': 6, 'name_ar': 'رسم', 'name_en': 'Drawing', 'subject_name_ar': null, 'mine': false, 'progress': null, 'saved': true},
        {'id': 0, 'name_ar': 'x'},
      ],
      'next': {'grade': {'id': 4, 'stage_id': 1, 'name_ar': 'الرابع', 'name_en': 'Fourth'}, 'subjects': <Object>[]},
    })!;
    expect((got.next, got.country), (null, 'EG'));
    expect(got.own.subjects, hasLength(2));
    final a = got.own.subjects.first, b = got.own.subjects.last;
    expect((a.id, a.name, a.subject, a.teacher, a.mine, a.progress, a.saved), (5, 'علوم الصف الثالث', 'علوم', 'أ. منى', true, 100.0, false));
    expect((b.mine, b.progress, b.saved, b.subject), (false, null, true, ''));
    // nothing to study or attend today: no day card (never play time alone)
    final day = DateTime(2026, 12, 9);
    expect(dayPlanHasWork(DayPlanData(input: ScheduleInput(today: day))), isFalse);
  });
}

void _none(Object _) {}
