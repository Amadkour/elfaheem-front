// D-2325: the Links view of «جدولي» (meeting_links_view.dart) and the schedule row's link (schedule_links.dart):
// each role's view at 320 / 1400 px, ar / en, text × 1.3 (layout_harness.dart), empty, error + retry, copy, the
// live-event reload, calEventLink, and the row's link button.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/calendar/calendar_models.dart';
import 'package:flutter_education_app/features/calendar/schedule_links.dart';
import 'package:flutter_education_app/features/live/meeting_links.dart';
import 'package:flutter_education_app/features/live/meeting_links_view.dart';
import 'package:flutter_education_app/features/payments/points/points_api.dart' show LivePlan;
import 'package:flutter_education_app/utils/live_events.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

final _now = DateTime.now().toUtc();

MeetingLinkItem _item(MeetingLinkStatus status, {int id = 7, bool meeting = true, bool host = true, bool guest = true, bool expired = false}) =>
    MeetingLinkItem(
      kind: meeting ? 'meeting' : 'session',
      refId: id,
      title: 'Weekly planning meeting of the mathematics department with a very long title that wraps',
      subtitle: 'Advanced algebra and number theory for the second year',
      orgName: 'Cairo University · Faculty of Engineering',
      courseId: meeting ? null : 3,
      status: status,
      appLink: 'https://alfheemacademy.com/s/meeting/$id',
      startsAt: _now.add(Duration(minutes: status == MeetingLinkStatus.ended ? -600 : 40)),
      endsAt: _now.add(Duration(minutes: status == MeetingLinkStatus.ended ? -540 : 100)),
      isHost: host,
      myStatus: host ? 'owner' : 'pending',
      guest: guest
          ? MeetingGuestLink(url: 'https://alfheemacademy.com/live/guest$id', hasPin: true, direct: true, guestsJoined: 12, active: !expired)
          : null,
    );

final _items = [
  _item(MeetingLinkStatus.live, id: 1),
  _item(MeetingLinkStatus.scheduled, id: 2, meeting: false, host: false, guest: false),
  _item(MeetingLinkStatus.scheduled, id: 3),
  _item(MeetingLinkStatus.ended, id: 4, expired: true),
];

class _FakeApi extends MeetingLinksApi {
  _FakeApi(this.items, {this.fail = false});
  List<MeetingLinkItem> items;
  bool fail;
  int calls = 0;

  @override
  Future<MeetingLinksData> load() async {
    calls++;
    if (fail) throw Exception('offline');
    return MeetingLinksData(items);
  }
}

Future<LivePlan> _plan() async => const LivePlan(dailyFreeMinutes: 30, dailyFreeLeft: 12);
Future<LivePlan> _noPlan() async => throw Exception('points off');

Widget _host(Widget view) => SingleChildScrollView(padding: const EdgeInsets.all(16), child: view);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  String? clip;
  setUp(() {
    AppConfig.lang = 'ar';
    clip = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') clip = (call.arguments as Map)['text'] as String?;
      return null;
    });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
    AppConfig.setDisableList(const []);
  });

  for (final role in ['teacher', 'student', 'org-admin']) {
    testWidgets('the $role view lays out everywhere', (tester) async {
      await expectNoLayoutErrors(tester, () => _host(MeetingLinksView(api: _FakeApi(_items), role: role, plan: _plan)),
          act: (tester) async => expect(find.byKey(const ValueKey('links.card.meeting:1')), findsOneWidget));
    });

    testWidgets('the $role view: empty and error + retry', (tester) async {
      await expectNoLayoutErrors(tester, () => _host(MeetingLinksView(api: _FakeApi(const []), role: role, plan: _noPlan)), act: (tester) async {
        expect(find.byKey(const ValueKey('links.empty')), findsOneWidget);
        expect(find.byKey(const ValueKey('links.meet_now')), findsOneWidget);
      });

      final api = _FakeApi(_items, fail: true);
      await tester.pumpWidget(layoutHost(_host(MeetingLinksView(api: api, role: role, plan: _noPlan))));
      await tester.pump();
      expect(find.byKey(const ValueKey('links.error')), findsOneWidget);
      api.fail = false;
      await tester.tap(find.descendant(of: find.byKey(const ValueKey('links.error')), matching: find.textContaining(RegExp('Retry|إعادة المحاولة'))).first);
      await tester.pump();
      await tester.pump();
      expect(api.calls, 2);
      expect(find.byKey(const ValueKey('links.error')), findsNothing);
      expect(find.byKey(const ValueKey('links.card.meeting:1')), findsOneWidget);
    });
  }

  testWidgets('no Meet now with quick meetings off', (tester) async {
    AppConfig.setDisableList(const ['live.quick_meeting']);
    await tester.pumpWidget(layoutHost(_host(MeetingLinksView(api: _FakeApi(const []), role: 'student', plan: _noPlan))));
    await tester.pump();
    expect(find.byKey(const ValueKey('links.empty')), findsOneWidget);
    expect(find.byKey(const ValueKey('links.meet_now')), findsNothing);
  });

  testWidgets('copy: the member link for a student, the active guest link wins for a teacher', (tester) async {
    tester.view.physicalSize = const Size(1400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(layoutHost(_host(MeetingLinksView(api: _FakeApi([_item(MeetingLinkStatus.scheduled, id: 9, guest: false)]), role: 'student', plan: _noPlan))));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('links.copy.meeting:9')));
    await tester.pump();
    expect(clip, endsWith('/s/meeting/9'));

    clip = null;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(layoutHost(_host(MeetingLinksView(api: _FakeApi([_item(MeetingLinkStatus.scheduled, id: 5)]), role: 'teacher'))));
    await tester.pump();
    final row = find.byKey(const ValueKey('links.card.meeting:5'));
    await tester.tap(find.descendant(of: row, matching: find.byKey(const ValueKey('links.copy.meeting:5'))));
    await tester.pump();
    expect(clip, 'https://alfheemacademy.com/live/guest5');
  });

  testWidgets('a live event reloads the links (no timer)', (tester) async {
    final api = _FakeApi(const []);
    await tester.pumpWidget(layoutHost(_host(MeetingLinksView(api: api, role: 'org-admin'))));
    await tester.pump();
    expect(api.calls, 1);
    expect(find.byKey(const ValueKey('links.empty')), findsOneWidget);
    api.items = _items;
    LiveEvents.instance.emit(LiveEvents.meetingLive);
    await tester.pump();
    await tester.pump();
    expect(api.calls, 2);
    expect(find.byKey(const ValueKey('links.card.meeting:1')), findsOneWidget);
    LiveEvents.instance.emit(LiveEvents.complaints);
    await tester.pump();
    expect(api.calls, 2);
    await tester.pump(const Duration(minutes: 5));
    expect(api.calls, 2);
  });

  testWidgets('reload() through the state key', (tester) async {
    final api = _FakeApi(_items);
    final key = GlobalKey<MeetingLinksViewState>();
    await tester.pumpWidget(layoutHost(_host(MeetingLinksView(key: key, api: api, role: 'teacher'))));
    await tester.pump();
    await key.currentState!.reload();
    expect(api.calls, 2);
  });

  group('calEventLink', () {
    CalEvent ev(Map<String, dynamic> j) => CalEvent.fromJson({'starts_at': '2026-12-14T09:00:00Z', 'ends_at': '2026-12-14T10:00:00Z', ...j})!;

    test('a meeting has its member link', () {
      final l = calEventLink(ev({'id': 'meeting:12', 'source': 'meeting', 'meeting_id': 12, 'mode': 'online'}));
      expect(l?.url('https://alfheemacademy.com'), 'https://alfheemacademy.com/s/meeting/12');
    });

    test('a course live session has its member link', () {
      final l = calEventLink(ev({'id': 'session:34', 'source': 'course_session', 'course_id': 3}));
      expect(l?.url('https://alfheemacademy.com'), 'https://alfheemacademy.com/s/session/34');
    });

    test('a timetable slot and a weekly course time have none', () {
      expect(calEventLink(ev({'id': 'slot:5', 'source': 'timetable', 'slot_id': 5})), isNull);
      expect(calEventLink(ev({'id': 'weekly:3', 'source': 'course_weekly', 'course_id': 3})), isNull);
    });

    test('the switch: either key off hides the links', () {
      AppConfig.setDisableList(const []);
      expect(scheduleLinksOn, isTrue);
      AppConfig.setDisableList(const [kScheduleLinksFeatureKey]);
      expect(scheduleLinksOn, isFalse);
      AppConfig.setDisableList(const ['live.meeting_links']);
      expect(scheduleLinksOn, isFalse);
    });
  });

  testWidgets('copyCalEventLink puts the member link on the clipboard', (tester) async {
    final e = CalEvent.fromJson({'id': 'meeting:12', 'source': 'meeting', 'meeting_id': 12, 'starts_at': '2026-12-14T09:00:00Z', 'ends_at': '2026-12-14T10:00:00Z'})!;
    await tester.pumpWidget(layoutHost(Builder(builder: (context) => TextButton(onPressed: () => unawaited(copyCalEventLink(context, e)), child: const Text('go')))));
    await tester.tap(find.text('go'));
    await tester.pump();
    expect(clip, endsWith('/s/meeting/12'));
  });

  testWidgets('the row link button lays out, copies on tap, shares on long press', (tester) async {
    var copied = 0, shared = 0;
    await expectNoLayoutErrors(tester, () => Row(children: [
          const Expanded(child: Text('A row title that is long enough to push the button to the end of the row')),
          SchLinkButton(onCopy: () => copied++, onShare: () => shared++),
          Container(color: const Color(0xFF0B4F5C), child: SchLinkButton(onCopy: () => copied++, onHero: true)),
        ]));
    await tester.pumpWidget(layoutHost(Row(children: [
      const Expanded(child: Text('title')),
      SchLinkButton(onCopy: () => copied++, onShare: () => shared++),
    ])));
    final b = find.byType(SchLinkButton);
    expect(tester.getSize(b).width, greaterThanOrEqualTo(48));
    await tester.tap(b);
    await tester.longPress(b);
    expect(copied, 1);
    expect(shared, 1);
    expect(find.byTooltip('sch_link_copy'), findsWidgets);
  });
}
