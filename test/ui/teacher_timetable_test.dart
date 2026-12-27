// W32: the teacher's weekly timetable (timetable/), its place on the schedule page, the split button, one refresh.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_shell_nav.dart' show ShellChrome;
import 'package:flutter_education_app/features/calendar/calendar_models.dart' show CalView;
import 'package:flutter_education_app/features/calendar/schedule_page.dart';
import 'package:flutter_education_app/features/calendar/schedule_store.dart';
import 'package:flutter_education_app/features/calendar/timetable/teacher_timetable_api.dart';
import 'package:flutter_education_app/features/calendar/timetable/teacher_timetable_grid.dart';
import 'package:flutter_education_app/features/calendar/timetable/teacher_timetable_models.dart';
import 'package:flutter_education_app/features/calendar/timetable/teacher_timetable_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/redesign/t2b_fakes.dart';
import '../support/teacher_timetable_fakes.dart';
import 'layout_harness.dart';

List<TtbItem> _items(Map<String, dynamic> json) => TeacherTimetable.fromJson(json).items;

TtbItem _at(int day, int hour, {int minutes = 60, int id = 1, TtbKind kind = TtbKind.group}) =>
    TtbItem(day: day, start: hour * 60, minutes: minutes, packageId: id, kind: kind, packageTitle: 'P$id');

Widget _grid(List<TtbItem> items) => SingleChildScrollView(child: TeacherTimetableGrid(items: items, today: 1, onTap: (_) {}, onMore: (_) {}));

Future<void> _pump(WidgetTester tester, Widget page, {Size size = const Size(390, 844)}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(layoutHost(page, scale: 1));
  await _frames(tester);
}

Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() {
    AppConfig.lang = 'ar';
    AppConfig.disableList = [];
    SharedPreferences.setMockInitialValues({});
  });

  group('data', () {
    test('bad rows are skipped, the length falls back to the end, a class runs past midnight', () {
      final items = _items(crowdedTimetableJson());
      expect(items.length, 8);
      expect(items.firstWhere((i) => i.packageId == 30).end, 24 * 60 + 30);
      final t = TeacherTimetable.fromJson({
        'items': [
          {'day': 2, 'start': '23:30', 'end': '01:00', 'kind': 'free_slot', 'state': 'paused'},
        ],
      }).items.single;
      expect(t.minutes, 90);
      expect(t.free && t.paused, isTrue);
      expect(TeacherTimetable.fromJson(null).items, isEmpty);
      expect(TeacherTimetable.fromJson({'items': 'x'}).items, isEmpty);
    });

    test('the hours: an hour of air, never fewer than six, past midnight', () {
      expect(ttbAxis(const []), (15 * 60, 21 * 60));
      expect(ttbAxis([_at(0, 16), _at(1, 21)]), (15 * 60, 23 * 60));
      expect(ttbAxis([_at(0, 16), _at(1, 21)], padded: false), (16 * 60, 22 * 60));
      final (f, t) = ttbAxis([_at(0, 17)]);
      expect(t - f, greaterThanOrEqualTo(6 * 60));
      expect(ttbAxis([_at(3, 23, minutes: 90)], padded: false).$2, greaterThanOrEqualTo(25 * 60));
    });

    test('lanes: touching classes share one, overlapping ones stack, a fourth folds', () {
      expect(ttbDay([_at(0, 16), _at(0, 17)]).lanes, 1);
      expect(ttbDay([_at(0, 16), _at(0, 16, id: 2)]).lanes, 2);
      final four = ttbDay([for (var i = 0; i < 4; i++) _at(0, 17, id: i)]);
      expect(four.lanes, 3);
      expect(four.blocks.length, 3);
      expect(four.blocks.last.more.length, 2);
      final free = ttbDay([_at(0, 17, id: 9, kind: TtbKind.freeSlot), for (var i = 0; i < 2; i++) _at(0, 17, id: i), _at(0, 17, id: 8, kind: TtbKind.freeSlot)]);
      expect(free.blocks.last.more.every((i) => i.free), isTrue);
    });

    test('every subject has its own colour, the known ones their usual', () {
      final keys = ttbSubjectKeys(_items(teacherTimetableJson()));
      expect(keys['الرياضيات'], 'math');
      expect(keys['الفيزياء'], 'physics');
      expect(keys.values.toSet().length, keys.length);
      expect(keys.values, isNot(contains('other')));
    });
  });

  group('grid', () {
    for (final (name, items) in [
      ('empty', <TtbItem>[]),
      ('one block', [_at(2, 17)]),
      ('a usual week', _items(teacherTimetableJson())),
      ('four in one cell, past midnight, 06:00', _items(crowdedTimetableJson())),
      ('06:00 to 23:00', [_at(5, 6), _at(4, 22)]),
      ('ten minutes', [_at(5, 6, minutes: 10)]),
    ]) {
      testWidgets(name, (tester) async {
        await expectNoLayoutErrors(tester, () => _grid(items), act: (tester) async {
          for (final d in kTtbDays) {
            expect(find.byKey(ValueKey('ttb.day.$d')), findsOneWidget, reason: 'every day has its row');
          }
          final tops = [for (final d in kTtbDays) tester.getTopLeft(find.byKey(ValueKey('ttb.day.$d'))).dy];
          expect(tops, [...tops]..sort());
        });
      });
    }

    testWidgets('in Arabic the hours run from the right and the day column stands still', (tester) async {
      await _pump(tester, _grid([_at(5, 8), _at(5, 20)]));
      Finder block(int h) => find.byKey(ValueKey('ttb.block.5.${h * 60}.1'));
      expect(tester.getCenter(block(8)).dx, greaterThan(tester.getCenter(block(20)).dx));
      final day = tester.getTopLeft(find.byKey(const ValueKey('ttb.day.5')));
      expect(day.dx, greaterThan(200));
      final before = tester.getCenter(block(8)).dx;
      await tester.drag(find.byKey(const ValueKey('ttb.scroll')), const Offset(200, 0));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getCenter(block(8)).dx, greaterThan(before));
      expect(tester.getTopLeft(find.byKey(const ValueKey('ttb.day.5'))), day);
    });

    testWidgets('the hours stay on top while the page scrolls past the table', (tester) async {
      await _pump(tester, _grid(_items(crowdedTimetableJson())), size: const Size(390, 400));
      final head = find.byKey(const ValueKey('ttb.head')), friday = find.byKey(const ValueKey('ttb.day.4'));
      final top = tester.getTopLeft(head).dy, row = tester.getTopLeft(friday).dy;
      await tester.dragFrom(const Offset(370, 300), const Offset(0, -200));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getTopLeft(friday).dy, lessThan(row - 100));
      expect(tester.getTopLeft(head).dy, closeTo(top, 2));
    });

    testWidgets("a phone opens on today's first class, not on another day's early one", (tester) async {
      const items = [TtbItem(day: 5, start: 6 * 60, minutes: 60), TtbItem(day: 1, start: 17 * 60, minutes: 60)];
      await _pump(tester, _grid(items));
      final bar = tester.widget<AppHScroll>(find.byKey(const ValueKey('ttb.scroll')));
      expect(bar.controller!.offset, greaterThan(300));
      await _pump(tester, _grid([items.first]), size: const Size(320, 640));
      expect(tester.takeException(), isNull);
    });
    testWidgets('it fills a wide page', (tester) async {
      await _pump(tester, _grid([_at(5, 17)]), size: const Size(1400, 900));
      expect(tester.getSize(find.byKey(const ValueKey('ttb.block.5.1020.1'))).width, greaterThan(150));
    });

    testWidgets('the sheets lay out', (tester) async {
      final items = _items(crowdedTimetableJson());
      await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: TtbDetailsSheet(item: items.first, onOpen: () {}, onEdit: () {})));
      await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: TtbMoreSheet(items: items, onPick: (_) {})));
    });
  });

  group('AppSplitButton', () {
    AppSplitButton split(VoidCallback main, VoidCallback second, {bool one = false}) => AppSplitButton(
          mainKey: const ValueKey('main'),
          menuKey: const ValueKey('menu'),
          label: 'اجتماع جديد New meeting',
          icon: Icons.add_rounded,
          onPressed: main,
          items: [
            AppSplitItem(icon: Icons.event_rounded, label: 'Schedule', onTap: main),
            if (!one) AppSplitItem(icon: Icons.sensors_rounded, label: 'Now', onTap: second),
          ],
        );

    testWidgets('lays out; the arrow is inside the button and opens the menu', (tester) async {
      var main = 0, second = 0;
      await expectNoLayoutErrors(tester, () => Center(child: split(() => main++, () => second++)));
      await _pump(tester, Center(child: split(() => main++, () => second++)));
      final all = tester.getRect(find.byType(AppSplitButton)), arrow = tester.getRect(find.byKey(const ValueKey('menu')));
      expect(all.contains(arrow.topLeft) && all.contains(arrow.bottomRight - const Offset(1, 1)), isTrue);
      expect(arrow.width, greaterThanOrEqualTo(44));
      expect(arrow.height, greaterThanOrEqualTo(44));
      await tester.tap(find.byKey(const ValueKey('main')));
      expect((main, second), (1, 0));
      await tester.tap(find.byKey(const ValueKey('menu')));
      await _frames(tester);
      await tester.tap(find.text('Now'));
      await _frames(tester);
      expect((main, second), (1, 1));
    });

    testWidgets('with one way it is a plain button', (tester) async {
      await _pump(tester, Center(child: split(() {}, () {}, one: true)));
      expect(find.byKey(const ValueKey('menu')), findsNothing);
      expect(find.byType(AppButton), findsOneWidget);
    });
  });

  group('page', () {
    SchedulePage page(TeacherTimetableApi api, {CalendarStore? store, CalView? view, bool links = false, String role = 'teacher'}) => SchedulePage(
          api: const T2bCalApi(),
          store: store ?? CalendarStore(),
          now: t2bNow,
          liveKeys: const {},
          weeklyGet: t2bWeekly,
          role: role,
          asTab: true,
          initialView: view,
          initialLinks: links,
          timetableApi: api,
        );
    Finder tab(String k) => find.byKey(ValueKey('cal.tab.$k'));

    testWidgets('it opens on the timetable; then the calendar, then what is coming; no links tab', (tester) async {
      final api = FakeTimetableApi();
      await _pump(tester, page(api), size: const Size(1366, 900));
      expect(find.byType(TeacherTimetableGrid), findsOneWidget);
      expect(api.calls, 1);
      final x = [for (final k in ['timetable', 'calendar', 'list']) tester.getCenter(tab(k)).dx];
      expect(x[0] > x[1] && x[1] > x[2], isTrue, reason: 'right to left in Arabic');
      expect(tab('links'), findsNothing);
      await tester.tap(tab('calendar'));
      await _frames(tester);
      expect(find.byType(TeacherTimetableGrid), findsNothing);
      expect(find.byKey(const ValueKey('cal.full_day')), findsOneWidget);
      await tester.tap(tab('list'));
      await _frames(tester);
      expect(find.byKey(const ValueKey('cal.full_day')), findsNothing);
      await tester.tap(tab('timetable'));
      await _frames(tester);
      expect(find.byType(TeacherTimetableGrid), findsOneWidget);
      expect(api.calls, 1, reason: 'kept while the page lives');
    });

    testWidgets('it lays out everywhere: a week, nothing, an error', (tester) async {
      for (final api in [FakeTimetableApi(), FakeTimetableApi(json: const {'items': []}), FakeTimetableApi(error: Exception('offline'))]) {
        await expectNoLayoutErrors(tester, () => page(api), frames: 8);
      }
    });

    testWidgets('an error retries', (tester) async {
      final api = FakeTimetableApi(error: Exception('offline'));
      await _pump(tester, page(api));
      expect(find.byType(AppErrorState), findsOneWidget);
      api.error = null;
      final retry = find.descendant(of: find.byType(AppErrorState), matching: find.byType(AppButton));
      await tester.ensureVisible(retry);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(retry);
      await _frames(tester);
      expect(find.byType(TeacherTimetableGrid), findsOneWidget);
    });

    testWidgets('an older server: the calendar opens and the tab goes', (tester) async {
      await _pump(tester, page(FakeTimetableApi(error: const ApiException(statusCode: 404, message: 'Not Found'))), size: const Size(1366, 900));
      expect(tab('timetable'), findsNothing);
      expect(find.byKey(const ValueKey('cal.full_day')), findsOneWidget);
    });

    testWidgets('one refresh: none on the hero under a shell bar, one on a page with no header', (tester) async {
      await _pump(tester, page(FakeTimetableApi()));
      expect(find.byKey(const ValueKey('cal.refresh')), findsOneWidget);
      expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, ShellChrome(barShown: true, tools: null, child: page(FakeTimetableApi())));
      expect(find.byKey(const ValueKey('cal.refresh')), findsNothing);
      expect(find.byIcon(Icons.refresh_rounded), findsNothing);
      await tester.tap(find.byKey(const ValueKey('cal.more')));
      await _frames(tester);
      expect(find.byKey(const ValueKey('cal.more.refresh')), findsNothing);
      expect(find.byKey(const ValueKey('cal.more.links')), findsOneWidget);
    });

    testWidgets("the shell bar's refresh asks for the timetable again", (tester) async {
      final api = FakeTimetableApi(), store = CalendarStore();
      await _pump(tester, page(api, store: store));
      await tester.runAsync(store.reloadPages);
      await _frames(tester);
      expect(api.calls, 2);
    });

    testWidgets('a block opens its details; "+N" its list', (tester) async {
      await _pump(tester, page(FakeTimetableApi(json: crowdedTimetableJson())), size: const Size(1366, 1200));
      final more = find.byWidgetPredicate((w) => w.key.toString().contains('ttb.more.0'));
      await tester.ensureVisible(more);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(more);
      await _frames(tester);
      expect(find.byType(TtbMoreSheet), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('ttb.more.item.0')));
      await _frames(tester);
      expect(find.byType(TtbDetailsSheet), findsOneWidget);
      expect(find.byKey(const ValueKey('ttb.edit')), findsOneWidget);
      expect(find.byKey(const ValueKey('ttb.open')), findsOneWidget);
    });

    testWidgets('a student has no timetable tab', (tester) async {
      final api = FakeTimetableApi();
      await _pump(tester, page(api, role: 'student'));
      expect(tab('timetable'), findsNothing);
      expect(find.byType(TeacherTimetableView), findsNothing);
      expect(api.calls, 0);
    });

    test('the clock reads the platform setting', () => expect(ttbTimeText(17 * 60, 18 * 60 + 30), AppTime.clockRange('17:00', '18:30')));
  });
}
