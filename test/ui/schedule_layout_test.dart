// The one schedule page (D-085): its presentational parts at 320x640 and 1400x900, Arabic + English, text x1.3
// (layout_harness.dart), and the page's behaviour over a fake calendar API — one feed call per range and the cache
// across views, detail requested, a failing weekly-appointments load never failing the page, the error state,
// filters, an invitation answered from the agenda.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/features/calendar/calendar_api.dart';
import 'package:flutter_education_app/features/calendar/calendar_models.dart';
import 'package:flutter_education_app/features/calendar/calendar_views.dart' show CalEventBlock, CalTimeGrid;
import 'package:flutter_education_app/features/calendar/schedule_logic.dart';
import 'package:flutter_education_app/features/calendar/schedule_page.dart';
import 'package:flutter_education_app/features/calendar/schedule_parts.dart';
import 'package:flutter_education_app/features/calendar/schedule_store.dart';
import 'package:flutter_education_app/features/calendar/teacher_schedule_parts.dart' show T3RailRow;
import 'package:flutter_education_app/features/calendar/schedule_links.dart' show SchLinkButton;
import 'package:flutter_education_app/features/live/meeting_links.dart';
import 'package:flutter_education_app/features/live/meeting_links_view.dart' show MeetingLinksView;
import 'package:flutter_education_app/features/payments/points/points_api.dart' show LivePlan;
import 'package:flutter_education_app/features/calendar/student_schedule_parts.dart' show StuSchRow;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'layout_harness.dart';

const _longAr = 'مراجعة شاملة لمقرر هياكل البيانات والخوارزميات المتقدمة قبل امتحان منتصف الفصل الدراسي';
const _longEn = 'Full review of Advanced Data Structures and Algorithms before the midterm examination';

DateTime _wall(int d, int h, [int m = 0]) => DateTime(2026, 10, 29 + d, h, m);
DateTime get _now => AppTime.fromZone(_wall(0, 9, 50)).toUtc();
String _iso(DateTime wall) => AppTime.fromZone(wall).toUtc().toIso8601String().replaceAll('Z', '');

Map<String, dynamic> _ev(String id, String source, DateTime s, DateTime e, {int? meeting, String? status, String? mode, Map<String, dynamic>? change, bool cancelled = false, int org = 4}) => {
      'id': id,
      'source': source,
      'title': '$_longAr $_longEn',
      'subtitle': _longEn,
      'starts_at': _iso(s),
      'ends_at': _iso(e),
      'org_id': org,
      'org': {'id': org, 'name_ar': _longAr, 'name_en': _longEn},
      'location': _longEn,
      'meeting_id': meeting,
      'my_status': status,
      'mode': mode,
      'kind': 'lab',
      'course_id': 3,
      'change': ?change,
      if (cancelled) 'cancelled': true,
    };

List<Map<String, dynamic>> _items() => [
      _ev('slot:a', 'timetable', _wall(0, 8, 30), _wall(0, 9, 45)),
      _ev('session:5', 'course_session', _wall(0, 9, 30), _wall(0, 10, 30), mode: 'online'),
      _ev('slot:b', 'timetable', _wall(0, 11), _wall(0, 12, 30), mode: 'online', change: {
        'id': 7,
        'mode': 'online',
        'online_url': 'https://x.io',
        'cancelled': false,
        'substitute': true,
        'my_response': null,
        'can_respond': true,
        'can_edit': true,
        'responses': {'accept': 2, 'reject': 1},
      }),
      _ev('exam:1', 'exam', _wall(0, 13), _wall(0, 14)),
      _ev('meeting:9', 'meeting', _wall(0, 16), _wall(0, 17), meeting: 9, status: 'pending', mode: 'online'),
      _ev('slot:c', 'timetable', _wall(1, 10), _wall(1, 11), cancelled: true, org: 5),
    ];

class _Api extends RemoteCalendarApi {
  _Api({this.fail = false, this.extra = const []});
  final bool fail;
  final List<Map<String, dynamic>> extra;
  final feeds = <(String, String, bool)>[];
  final answers = <(int, Map<String, dynamic>)>[];

  @override
  Future<dynamic> feed(String start, String end, {int? orgId, int? deptId, bool detail = false}) async {
    feeds.add((start, end, detail));
    if (fail) throw Exception('offline');
    return {
      'items': [..._items(), ...extra],
      'pending_invites': 1,
      'pauses': [
        {'exam_schedule_id': 1, 'name': _longEn, 'start_date': '2026-11-02', 'end_date': '2026-11-05', 'org_id': 4},
      ],
    };
  }

  @override
  Future<dynamic> respond(int id, Map<String, dynamic> body) async {
    answers.add((id, body));
    return {'id': id};
  }
}

List<CalEvent> get _events => CalEvent.listFrom({'items': _items()});

Future<void> _pumpPage(WidgetTester tester, Widget page, {Size size = const Size(390, 844)}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(layoutHost(page, scale: 1));
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// A few frames: a popup menu's opening animation runs through.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// The tab strip scrolls in the tests' wide font: bring the tab in first.
Future<void> _openCalendarTab(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Calendar'));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.text('Calendar'));
}

void main() {
  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
    SharedPreferences.setMockInitialValues({});
  });

  group('parts', () {
    testWidgets('view switch, filter chips, filter panel', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
          child: Column(children: [
            CalViewSwitch(view: CalView.week, onView: (_) {}, expand: true),
            CalFilterChips(
              counts: calCountsByCat(_events),
              filters: const CalFilters(hiddenCats: {CalCat.exams}),
              onCat: (_) {},
              orgs: calOrgsOf(_events),
              onOrg: (_) {},
            ),
            SizedBox(
              width: 300,
              child: CalFilterPanel(counts: calCountsByCat(_events), filters: const CalFilters(), onCat: (_) {}, orgs: calOrgsOf(_events), onOrg: (_) {}),
            ),
          ]),
        ),
      );
    });

    testWidgets('month picker (mini and roomy) and week strip', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
          child: Column(children: [
            SizedBox(
              width: 280,
              child: CalMonthPicker(
                month: DateTime(2026, 10),
                selected: DateTime(2026, 10, 29),
                today: DateTime(2026, 10, 29),
                rangeStart: DateTime(2026, 10, 26),
                rangeEnd: DateTime(2026, 11, 1),
                dotsOf: (d) => d.day.isEven ? const [Colors.red, Colors.blue, Colors.green, Colors.amber] : const [],
                pausedOf: (d) => d.day == 30,
                onPick: (_) {},
                onMonth: (_) {},
              ),
            ),
            CalMonthPicker(month: DateTime(2026, 10), selected: DateTime(2026, 10, 2), today: DateTime(2026, 10, 29), roomy: true, onPick: (_) {}, onMonth: (_) {}),
            CalWeekStrip(
              days: calVisibleDays(CalView.week, DateTime(2026, 10, 29)),
              selected: DateTime(2026, 10, 29),
              today: DateTime(2026, 10, 29),
              dotsOf: (_) => const [Colors.red, Colors.blue],
              onPick: (_) {},
            ),
          ]),
        ),
      );
    });

    testWidgets('agenda with live, change, invitation, cancelled, pause and the now line', (tester) async {
      final pause = CalPause(start: _wall(4, 0), end: _wall(7, 0), name: _longEn, orgName: _longAr);
      await expectNoLayoutErrors(
        tester,
        () => CalAgendaList(
          days: calAgenda(_events, from: _wall(0, 0), days: 14, nowWall: _wall(0, 9, 50), pauses: [pause]),
          nowUtc: _now,
          liveKeys: const {'session:5'},
          showOrg: true,
          actions: CalTileActions(onTap: (_) {}, onJoin: (_) {}, onRsvp: (_, _) {}, onAnswerChange: (_, _) {}),
          emptyRange: const CalFreeDay(),
        ),
      );
    });

    testWidgets('the list head: the two tabs, today, live now, the bar; an ended row and block', (tester) async {
      final ended = CalEvent.listFrom({
        'items': [
          {..._ev('meeting:8', 'meeting', _wall(0, 9), _wall(0, 18), meeting: 8, status: 'accepted', mode: 'online'), 'status': 'ended'},
        ],
      }).single;
      await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(children: [
              CalPageTabs(index: 0, invites: 3, expand: true, onChanged: (_) {}),
              CalTodayHero(nowUtc: _now, left: 3, week: 12, invites: 2, next: _events[4], nextJoinable: true, onTapNext: () {}, onJoinNext: () {}),
              CalTodayHero(nowUtc: _now, left: 0),
              CalLiveNowCard(event: _events[1], nowUtc: _now, onTap: () {}, onJoin: () {}),
              CalListBar(title: _longEn, actionLabel: _longEn, actionIcon: Icons.history_rounded, onAction: () {}),
              CalAgendaTile(event: ended, nowUtc: _now, past: true, history: true),
              const CalFreeDay(today: true, done: true),
              const CalScheduleSkeleton(view: CalView.agenda, bare: true),
              SizedBox(width: 120, height: 70, child: CalEventBlock(event: ended, height: 70)),
            ]),
          ),
        ),
      );
    });

    testWidgets('a free today and nothing ahead', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => CalAgendaList(
          days: calAgenda(const [], from: _wall(0, 0), days: 14, nowWall: _wall(0, 9, 50)),
          nowUtc: _now,
          emptyRange: const Text('nothing'),
        ),
        act: (t) async => expect(find.byType(CalFreeDay), findsOneWidget),
      );
    });

    testWidgets('event sheet: a changed class with answers, the staff undo, join', (tester) async {
      final e = _events.firstWhere((x) => x.id == 'slot:b');
      await expectNoLayoutErrors(
        tester,
        () => CalEventSheet(
          event: e,
          nowUtc: _now,
          joinable: true,
          onJoin: () {},
          onOpenCourse: () {},
          onOpenTimetable: () {},
          onAnswer: (_) {},
          onOpenLink: () {},
          onUndo: () {},
        ),
      );
    });

    testWidgets('up next, invitations, skeletons', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
          child: Column(children: [
            SizedBox(width: 280, child: CalUpNextCard(event: _events[1], nowUtc: _now, live: true)),
            SizedBox(width: 280, child: CalInvitesCard(invites: [_events[4]], actions: CalTileActions(onTap: (_) {}, onRsvp: (_, _) {}))),
            const SizedBox(height: 500, child: CalScheduleSkeleton(view: CalView.agenda)),
            const SizedBox(height: 400, child: CalScheduleSkeleton(view: CalView.week)),
          ]),
        ),
      );
    });

    for (final v in CalView.values) {
      testWidgets('the page: ${v.name}', (tester) async {
        await expectNoLayoutErrors(
          tester,
          () => SchedulePage(api: _Api(), store: CalendarStore(), now: _now, liveKeys: const {'session:5'}, initialView: v, role: 'student', weeklyGet: (_) async => {'all_courses': []}),
          frames: 6,
        );
      });
    }
  });

  group('behaviour', () {
    testWidgets('one detailed feed call per range; the Calendar tab opens its month (its own), week and day reuse the list', (tester) async {
      final api = _Api();
      await _pumpPage(tester, SchedulePage(api: api, store: CalendarStore(), now: _now, initialView: CalView.agenda, liveKeys: const {}));
      expect(api.feeds.length, 1);
      expect(api.feeds.single.$3, isTrue, reason: 'detail=true: changes, cancelled dates, pauses');
      await _openCalendarTab(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(api.feeds.length, 2, reason: 'a phone opens the Calendar tab on the month');
      await tester.tap(find.byKey(const ValueKey('cal.view.week')));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(const ValueKey('cal.view.day')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(api.feeds.length, 2, reason: 'the list already fetched this week');
    });

    testWidgets('the tab and the grid are remembered on the device; a list opened with nothing stored stays the default', (tester) async {
      await _pumpPage(tester, SchedulePage(api: _Api(), store: CalendarStore(), now: _now, liveKeys: const {}));
      expect(find.byType(CalAgendaList), findsOneWidget, reason: 'a phone opens on Scheduled meetings');
      await _openCalendarTab(tester);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(const ValueKey('cal.view.week')));
      await tester.pump(const Duration(milliseconds: 400));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(calViewPrefKey), 'week|week');
      await tester.pumpWidget(const SizedBox());
      await _pumpPage(tester, SchedulePage(api: _Api(), store: CalendarStore(), now: _now, liveKeys: const {}));
      expect(find.byType(CalAgendaList), findsNothing);
      expect(find.byType(CalTimeGrid), findsOneWidget);
    });

    testWidgets('a closed meeting leaves "coming up" for Past and ended, calm and without Join', (tester) async {
      final api = _Api(extra: [
        {..._ev('meeting:77', 'meeting', _wall(0, 9), _wall(0, 18), meeting: 77, status: 'accepted', mode: 'online'), 'title': 'Closed one', 'status': 'ended'},
      ]);
      await _pumpPage(tester, SchedulePage(api: api, store: CalendarStore(), now: _now, initialView: CalView.agenda, liveKeys: const {'meeting:77'}));
      expect(find.text('Closed one'), findsNothing, reason: 'its scheduled end is still ahead, but it was closed');
      expect(find.byKey(const ValueKey('cal.join.meeting:77')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('cal.past.toggle')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(api.feeds.length, 2, reason: 'the days before today are fetched when the list is first opened');
      expect(find.text('Closed one'), findsOneWidget);
      expect(find.text('Ended'), findsOneWidget);
      expect(find.byKey(const ValueKey('cal.join.meeting:77')), findsNothing);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('a failing weekly-appointments load never fails the page', (tester) async {
      await _pumpPage(
        tester,
        SchedulePage(api: _Api(), store: CalendarStore(), now: _now, initialView: CalView.agenda, liveKeys: const {}, role: 'student', weeklyGet: (_) async => throw Exception('500')),
      );
      // a student's own list draws its rows as StuSchRow (Stu2Schedule)
      expect(find.byType(StuSchRow), findsWidgets);
      expect(find.text('Could not load your schedule'), findsNothing);
    });

    for (final size in const [Size(390, 844), Size(1400, 900)]) {
      for (final initial in const [null, CalView.month]) {
        testWidgets('a student always gets the list (${size.width.toInt()}, ${initial?.name ?? 'stored week'})', (tester) async {
          SharedPreferences.setMockInitialValues({calViewPrefKey: 'week|week'});
          await _pumpPage(
            tester,
            SchedulePage(api: _Api(), store: CalendarStore(), now: _now, liveKeys: const {}, role: 'student', initialView: initial, weeklyGet: (_) async => {'all_courses': []}),
            size: size,
          );
          expect(find.byType(StuSchRow), findsWidgets);
          expect(find.byType(CalTimeGrid), findsNothing);
          expect(find.byType(CalMonthPicker), findsNothing);
          expect(find.byKey(const ValueKey('cal.tab.calendar')), findsNothing);
          final prefs = await SharedPreferences.getInstance();
          expect(prefs.getString(calViewPrefKey), 'week|week', reason: 'a student never writes the stored view');
        });
      }
    }

    testWidgets("a student's show more is one wider feed call", (tester) async {
      final api = _Api();
      await _pumpPage(tester, SchedulePage(api: api, store: CalendarStore(), now: _now, liveKeys: const {}, role: 'student', weeklyGet: (_) async => {'all_courses': []}));
      expect(api.feeds.length, 1);
      await tester.dragUntilVisible(find.byKey(const ValueKey('cal.agenda.more')), find.byType(ListView).first, const Offset(0, -200));
      await tester.ensureVisible(find.byKey(const ValueKey('cal.agenda.more')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('cal.agenda.more')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(api.feeds.length, 2);
    });

    testWidgets('a class that is on has its Join on the hero', (tester) async {
      await _pumpPage(tester, SchedulePage(api: _Api(), store: CalendarStore(), now: _now, liveKeys: const {'session:5'}, role: 'student', weeklyGet: (_) async => {'all_courses': []}));
      expect(find.byKey(const ValueKey('stu.sch.next')), findsNothing);
      expect(find.byKey(const ValueKey('stu.sch.next.action')), findsOneWidget);
    });

    testWidgets("a student keeps 'New meeting'", (tester) async {
      await _pumpPage(tester, SchedulePage(api: _Api(), store: CalendarStore(), now: _now, liveKeys: const {}, role: 'student', weeklyGet: (_) async => {'all_courses': []}));
      expect(find.byKey(const ValueKey('cal.new_meeting')), findsOneWidget);
    });

    testWidgets('weekly appointments of a personal course join the agenda', (tester) async {
      await _pumpPage(
        tester,
        SchedulePage(
          api: _Api(),
          store: CalendarStore(),
          now: _now,
          initialView: CalView.agenda,
          liveKeys: const {},
          role: 'student',
          weeklyGet: (path) async {
            expect(path, '/api/v1/student/schedules');
            return {
              'all_courses': [
                {
                  'course_id': 22,
                  'course_name': 'Business English',
                  'schedules': [
                    {'schedule_id': 1, 'day': 'thursday', 'start_time': '19:00', 'end_time': '20:00'},
                  ],
                },
              ],
            };
          },
        ),
      );
            expect(find.text('Business English'), findsWidgets);
    });

    testWidgets('a failed feed shows the error with a retry, never a spinner', (tester) async {
      final api = _Api(fail: true);
      await _pumpPage(tester, SchedulePage(api: api, store: CalendarStore(), now: _now, initialView: CalView.agenda, liveKeys: const {}));
      expect(find.text('Could not load your schedule'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.tap(find.text('Try again'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(api.feeds.length, 2);
    });

    testWidgets('a kind chip hides it and is remembered on the device', (tester) async {
      await _pumpPage(tester, SchedulePage(api: _Api(), store: CalendarStore(), now: _now, initialView: CalView.agenda, liveKeys: const {}));
      final before = find.byType(CalAgendaTile).evaluate().length;
      await tester.tap(find.byKey(const ValueKey('cal.filter.exams')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(CalAgendaTile).evaluate().length, before - 1);
      final prefs = await SharedPreferences.getInstance();
      expect(CalFilters.decode(prefs.getString(calFiltersPrefKey)).hiddenCats, {CalCat.exams});
    });

    testWidgets('an invitation is accepted from the agenda', (tester) async {
      final api = _Api();
      await _pumpPage(tester, SchedulePage(api: api, store: CalendarStore(), now: _now, initialView: CalView.agenda, liveKeys: const {}));
      final accept = find.byKey(const ValueKey('cal.accept.meeting:9'));
      await tester.scrollUntilVisible(accept, 200, scrollable: find.descendant(of: find.byType(CalAgendaList), matching: find.byType(Scrollable)).first);
      await Scrollable.ensureVisible(tester.element(accept), alignment: 0.4); // clear of the header and the floating buttons
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(accept);
      await tester.pump(const Duration(milliseconds: 600));
      expect(api.answers.single.$1, 9);
      expect(api.answers.single.$2, {'status': 'accepted'}); // a record holding a map never equals another
      await tester.pump(const Duration(seconds: 4)); // the notice leaves
    });

    testWidgets('H10: every phone list / grid ends with room for the "+" (and the safe area); it slides away while scrolling down',
        (tester) async {
      tester.view.padding = const FakeViewPadding(bottom: 34);
      addTearDown(tester.view.resetPadding);
      const fabRoom = 56 + 16 + 16 + 34.0; // the button, its margin, air, the safe area
      for (final v in CalView.values) {
        await _pumpPage(tester, SchedulePage(api: _Api(), store: CalendarStore(), now: _now, initialView: v, liveKeys: const {}));
        expect(find.byKey(const ValueKey('cal.new_meeting')), findsOneWidget);
        final lists = tester.widgetList<ListView>(find.byType(ListView)).where((l) => l.scrollDirection == Axis.vertical);
        final grids = tester.widgetList<CalTimeGrid>(find.byType(CalTimeGrid));
        expect(lists.length + grids.length, greaterThan(0), reason: v.name);
        for (final l in lists) {
          expect((l.padding! as EdgeInsets).bottom, greaterThanOrEqualTo(fabRoom), reason: '${v.name} list');
        }
        for (final g in grids) {
          expect(g.bottomPadding, greaterThanOrEqualTo(fabRoom), reason: '${v.name} grid');
        }
        await tester.pumpWidget(const SizedBox());
      }

      // the agenda: a drag down the rows tucks the button away, a drag back brings it
      await _pumpPage(tester, SchedulePage(api: _Api(), store: CalendarStore(), now: _now, initialView: CalView.agenda, liveKeys: const {}));
      AnimatedSlide slide() => tester.widget<AnimatedSlide>(
          find.ancestor(of: find.byKey(const ValueKey('cal.new_meeting')), matching: find.byType(AnimatedSlide)));
      expect(slide().offset, Offset.zero);
      final list = find.byWidgetPredicate((w) => w is ListView && w.scrollDirection == Axis.vertical).first;
      final gesture = await tester.startGesture(tester.getCenter(list));
      await gesture.moveBy(const Offset(0, -40));
      await gesture.moveBy(const Offset(0, -40));
      await tester.pump();
      expect(slide().offset, isNot(Offset.zero), reason: 'scrolling down through rows: out of the way');
      await gesture.moveBy(const Offset(0, 30));
      await gesture.moveBy(const Offset(0, 30));
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 400));
      expect(slide().offset, Offset.zero, reason: 'a scroll up brings it back');
    });

    testWidgets('desktop: the sidebar holds the mini month, up next, invitations and the filters', (tester) async {
      await _pumpPage(tester, SchedulePage(api: _Api(), store: CalendarStore(), now: _now, liveKeys: const {'session:5'}), size: const Size(1440, 900));
      expect(find.byType(CalMonthPicker), findsOneWidget);
      expect(find.byType(CalUpNextCard), findsOneWidget);
      expect(find.byType(CalInvitesCard), findsOneWidget);
      expect(find.byType(CalFilterPanel), findsOneWidget);
      expect(find.byKey(const ValueKey('cal.view.week')), findsOneWidget);
    });
  });

  // D-2325: the links inside «جدولي» — the pill / tab, ONE GET only once Links is opened, the rows' copy button, the
  group('teacher (R2 "C")', () {
    SchedulePage teacher({int? orgId}) => SchedulePage(
          api: _Api(),
          store: CalendarStore(),
          now: _now,
          liveKeys: const {'session:5'},
          initialView: CalView.agenda,
          role: 'teacher',
          orgId: orgId,
          weeklyGet: (_) async => {'all_courses': []},
        );

    for (final size in [const Size(390, 844), const Size(1440, 900)]) {
      testWidgets('one filled button, one ⋮, every old action reachable (${size.width.toInt()})', (tester) async {
        await _pumpPage(tester, teacher(), size: size);
        expect(find.byType(T2bScheduleHero), findsOneWidget);
        expect(find.byKey(const ValueKey('cal.new_meeting')), findsOneWidget);
        expect(find.byKey(const ValueKey('cal.more')), findsOneWidget, reason: 'one ⋮ per width');
        expect(find.byType(T3RailRow), findsWidgets);
        await tester.tap(find.byKey(const ValueKey('cal.new_meeting.more')));
        await _settle(tester);
        expect(find.byKey(const ValueKey('cal.new_meeting.schedule')), findsOneWidget);
        expect(find.byKey(const ValueKey('cal.meet_now')), findsOneWidget);
        await tester.tapAt(const Offset(2, 2));
        await _settle(tester);
        await tester.tap(find.byKey(const ValueKey('cal.more')));
        await _settle(tester);
        expect(find.byKey(const ValueKey('cal.more.ics')), findsOneWidget);
        expect(find.byKey(const ValueKey('cal.more.refresh')), findsOneWidget);
        await tester.tapAt(const Offset(2, 2));
        await _settle(tester);
      });
    }

    testWidgets('the Calendar tab on a phone keeps the one ⋮ in the hero', (tester) async {
      await _pumpPage(tester, teacher());
      await tester.tap(find.byKey(const ValueKey('cal.tab.calendar')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('cal.more')), findsOneWidget);
    });

    testWidgets('an organization calendar keeps its own page', (tester) async {
      await _pumpPage(tester, teacher(orgId: 4));
      expect(find.byType(T2bScheduleHero), findsNothing);
      expect(find.byType(T3RailRow), findsNothing);
    });
  });

  // two switches
  group('links', () {
    String? clip;
    setUp(() {
      clip = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') clip = (call.arguments as Map)['text'] as String?;
        return null;
      });
    });
    tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

    SchedulePage page(_LinksApi links, {String? role, bool initialLinks = false, _Api? api}) => SchedulePage(
          api: api ?? _Api(),
          store: CalendarStore(),
          now: _now,
          liveKeys: const {},
          initialView: CalView.agenda,
          role: role,
          weeklyGet: (_) async => {'all_courses': []},
          initialLinks: initialLinks,
          linksApi: links,
          linksPlan: () async => const LivePlan(dailyFreeMinutes: 30, dailyFreeLeft: 12),
        );

    for (final role in ['teacher', 'student', null]) {
      testWidgets('${role ?? 'others'}: Links loads only when opened, with no second feed call', (tester) async {
        final links = _LinksApi(), api = _Api();
        await _pumpPage(tester, page(links, role: role, api: api), size: const Size(1360, 900));
        expect(links.calls, 0);
        expect(find.byType(MeetingLinksView), findsNothing);
        final feeds = api.feeds.length;
        if (role == null) {
          await tester.ensureVisible(find.text('sch_tab_links'));
          await tester.pump(const Duration(milliseconds: 300));
          await tester.tap(find.text('sch_tab_links'));
        } else {
          await tester.tap(find.byKey(const ValueKey('cal.tab.links')));
        }
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.byType(MeetingLinksView), findsOneWidget);
        expect(links.calls, 1);
        expect(api.feeds.length, feeds);
        expect(tester.takeException(), isNull);
      });
    }

    for (final role in ['teacher', 'student', null]) {
      testWidgets('${role ?? 'others'}: a coming online row copies its member link', (tester) async {
        await _pumpPage(tester, page(_LinksApi(), role: role));
        if (role == 'teacher') {
          // R2 "C": a teacher's coming row keeps one primary action; the copy sits under its ⋮
          final more = find.byKey(const ValueKey('cal.row.more.meeting:9'));
          await tester.ensureVisible(more);
          await tester.pump(const Duration(milliseconds: 300));
          await tester.tap(more);
          await _settle(tester);
          await tester.tap(find.byKey(const ValueKey('cal.row.copy.meeting:9')));
          await _settle(tester);
          expect(clip, matches(RegExp(r'^https://.+/s/meeting/9$')));
          await tester.pump(const Duration(seconds: 4));
          return;
        }
        expect(find.byType(SchLinkButton), findsWidgets);
        final button = find.byType(SchLinkButton).first;
        await tester.ensureVisible(button);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(button);
        await tester.pump(const Duration(milliseconds: 100));
        expect(clip, matches(RegExp(r'^https://.+/s/(meeting/9|session/5)$')));
        await tester.pump(const Duration(seconds: 4));
      });
    }

    for (final role in ['teacher', 'student', null]) {
      testWidgets('${role ?? 'others'}: schedule.links_tab off: no Links pill or tab, no row button', (tester) async {
        AppConfig.disableList = ['schedule.links_tab'];
        await _pumpPage(tester, page(_LinksApi(), role: role));
        expect(find.byKey(const ValueKey('cal.tab.links')), findsNothing);
        expect(find.text('sch_tab_links'), findsNothing);
        expect(find.byType(SchLinkButton), findsNothing);
        if (role == 'teacher') {
          await tester.ensureVisible(find.byKey(const ValueKey('cal.row.more.meeting:9')));
          await tester.pump(const Duration(milliseconds: 300));
          await tester.tap(find.byKey(const ValueKey('cal.row.more.meeting:9')));
          await _settle(tester);
          expect(find.byKey(const ValueKey('cal.row.copy.meeting:9')), findsNothing);
          await tester.tapAt(const Offset(2, 2));
          await _settle(tester);
        }
      });
    }

    testWidgets('live.meeting_links off: no Links either', (tester) async {
      AppConfig.disableList = ['live.meeting_links'];
      await _pumpPage(tester, page(_LinksApi(), role: 'teacher'));
      expect(find.byKey(const ValueKey('cal.tab.links')), findsNothing);
      expect(find.byType(SchLinkButton), findsNothing);
    });

    testWidgets('the teacher picks another pill and leaves Links; Meet now is the hero\'s filled button there', (tester) async {
      await _pumpPage(tester, page(_LinksApi(), role: 'teacher', initialLinks: true));
      expect(find.byType(MeetingLinksView), findsOneWidget);
      expect(find.byKey(const ValueKey('links.meet_now')), findsOneWidget);
      expect(find.byKey(const ValueKey('cal.new_meeting')), findsNothing);
      await tester.ensureVisible(find.byKey(const ValueKey('cal.tab.list')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('cal.tab.list')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(MeetingLinksView), findsNothing);
      expect(find.byKey(const ValueKey('cal.new_meeting')), findsOneWidget);
    });

    for (final role in ['teacher', 'student', null]) {
      testWidgets('${role ?? 'others'}: the page on Links lays out at every size', (tester) async {
        await expectNoLayoutErrors(tester, () => page(_LinksApi(), role: role, initialLinks: true), frames: 6);
      });
      testWidgets('${role ?? 'others'}: the list with its link buttons lays out at every size', (tester) async {
        await expectNoLayoutErrors(tester, () => page(_LinksApi(), role: role), frames: 6);
      });
    }
  });
}

class _LinksApi extends MeetingLinksApi {
  int calls = 0;

  @override
  Future<MeetingLinksData> load() async {
    calls++;
    final now = DateTime.now().toUtc();
    MeetingLinkItem item(int id, MeetingLinkStatus status) => MeetingLinkItem(
          kind: 'meeting',
          refId: id,
          title: '$_longAr $_longEn',
          subtitle: _longEn,
          status: status,
          appLink: 'https://alfheemacademy.com/s/meeting/$id',
          startsAt: now.add(Duration(minutes: status == MeetingLinkStatus.live ? -10 : 90)),
          endsAt: now.add(const Duration(minutes: 150)),
          isHost: id.isOdd,
          myStatus: id.isOdd ? 'owner' : 'accepted',
          guest: id.isOdd ? MeetingGuestLink(url: 'https://alfheemacademy.com/live/g$id', hasPin: true, direct: true, guestsJoined: 3, active: true) : null,
        );
    return MeetingLinksData([item(1, MeetingLinkStatus.live), item(2, MeetingLinkStatus.scheduled), item(3, MeetingLinkStatus.scheduled)]);
  }
}
