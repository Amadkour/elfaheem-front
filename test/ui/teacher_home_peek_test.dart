// Teacher home round 2 (D-2320): the hero's two count chips and their panels at 320×640 and 1400×900, Arabic +
// English, textScaler 1.3; a tap opens the side panel on a wide window and the bottom sheet on a phone; a to-do tap
// closes the panel and calls back once; zero counts show the check and the empty state; the switch off brings the
// round 1 panels back.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/home_kit.dart';
import 'package:flutter_education_app/features/courses/teacher/component/teacher_stats.dart';
import 'package:flutter_education_app/features/home/teacher/home_screen.dart';
import 'package:flutter_education_app/features/home/teacher/t1_home_cards.dart' show T1MoneyRow, T1TodayRow;
import 'package:flutter_education_app/features/home/teacher/teacher_home_extra.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_home_peek.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_home_shelf.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart';
import 'package:flutter_education_app/features/home/teacher/todo/teacher_todo_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const longAr = 'إدارة شؤون الطلاب والدراسات العليا والبحث العلمي بكلية الهندسة والتكنولوجيا';
const longEn = 'Office of Student Affairs, Graduate Studies and Scientific Research, Faculty of Engineering';

TodoList todo(int n) => TodoList.fromJson({
      'items': [
        for (var i = 0; i < n; i++)
          {'key': 'k$i', 'kind': 'grading', 'priority': i == 0 ? 'high' : 'normal', 'score': 10 - i, 'title_ar': longAr, 'title_en': longEn, 'why_ar': longAr, 'why_en': longEn, 'course_name': longEn},
      ],
      'counts': {'total': n, 'high': 1},
    });

ScheduleSession session(int id, String start, String end, {bool ongoing = false}) => ScheduleSession(
      scheduleId: id,
      courseId: id,
      courseName: '$longAr $longEn',
      day: 'monday',
      dayLabel: 'monday',
      startTime: start,
      endTime: end,
      durationMinutes: 90,
      isToday: true,
      isOngoing: ongoing,
      scheduledDate: DateTime.now(),
      minutesUntilStart: ongoing ? null : 75,
      minutesUntilEnd: ongoing ? 40 : null,
      maxStudents: 120,
      dayLabelStr: 'monday',
    );

final rows = [
  T1TodayRow(start: '08:00', end: '09:30', title: '$longAr $longEn', subtitle: longEn, onTap: () {}),
  T1TodayRow(start: '10:00', end: '11:30', title: longAr, live: true, onTap: () {}, onEnter: () {}, onEnterLongPress: () {}),
];

void main() {
  setUp(() {
    AppModeController.applyContext = (_) {};
    homeAttentionBadge = (_, child) => child;
    AppConfig.disableList = [];
  });

  testWidgets('the chip bar: counts, zero, live, one chip, narrow stack', (tester) async {
    Widget bar({int needs = 1200, int today = 3, bool live = true, bool both = true}) => Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: TeacherHeroPeekBar(
            needsCount: needs,
            needsUrgent: true,
            todayCount: today,
            todayLive: live,
            onNeeds: both ? () {} : null,
            onToday: () {},
          ),
        );
    await expectNoLayoutErrors(tester, () => bar());
    await expectNoLayoutErrors(tester, () => bar(needs: 0, today: 0, live: false));
    await expectNoLayoutErrors(tester, () => bar(both: false));
    await expectNoLayoutErrors(tester, () => const Center(child: SizedBox(width: 240, child: TeacherHeroPeekBar(needsCount: 4, todayCount: 2, todayLive: true, onNeeds: _noop, onToday: _noop))));
    // zero → the check glyph, never a "0" badge
    await tester.pumpWidget(layoutHost(bar(needs: 0, today: 0, live: false)));
    await tester.pump();
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(2));
    expect(find.text('0'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('three chips (D-2323): no overflow at 320 with text 1.3, two lines on a phone, one on a wide window', (tester) async {
    Widget bar({int money = 3}) => Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: TeacherHeroPeekBar(
            needsCount: 1200,
            needsUrgent: true,
            todayCount: 3,
            todayLive: true,
            moneyCount: money,
            onNeeds: () {},
            onToday: () {},
            onMoney: () {},
          ),
        );
    await expectNoLayoutErrors(tester, () => bar());
    await expectNoLayoutErrors(tester, () => bar(money: 0));
    await expectNoLayoutErrors(tester, () => const Center(child: SizedBox(width: 240, child: TeacherHeroPeekBar(onNeeds: _noop, onToday: _noop, onMoney: _noop))));
    for (final (w, lines) in const [(390.0, 2), (900.0, 1)]) {
      await tester.pumpWidget(layoutHost(Center(child: SizedBox(width: w, child: bar()))));
      await tester.pump();
      double top(String k) => tester.getTopLeft(find.byKey(ValueKey('teacher_home.peek.$k'))).dy;
      expect(top('money') > top('needs'), lines == 2, reason: '$w wide');
      expect(top('today'), top('needs'));
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the money panel: rows, the earnings foot; a row tap closes it and calls back once', (tester) async {
    final opened = <String>[];
    List<T1MoneyRow> money() => [
          T1MoneyRow(icon: Icons.receipt_long_outlined, tone: Colors.orange, title: '$longAr $longEn', subtitle: longEn, names: const ['أ ب', 'C D', 'E F', 'G H'], onTap: () => opened.add('transfers')),
          T1MoneyRow(icon: Icons.account_balance_wallet_outlined, tone: Colors.teal, title: longAr, subtitle: '2,500', onTap: () => opened.add('payout')),
        ];
    await expectNoLayoutErrors(tester, () => TeacherMoneyPeek(rows: money(), onEarnings: () {}));
    await tester.pumpWidget(layoutHost(Builder(
      builder: (context) => Center(
        child: TeacherHeroPeekBar(moneyCount: 3, onMoney: () => showTeacherMoneyPeek(context, rows: money(), onEarnings: () => opened.add('earnings'))),
      ),
    )));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('teacher_home.peek.money')));
    await tester.pumpAndSettle();
    expect(find.byType(TeacherMoneyPeek), findsOneWidget);
    expect(find.byKey(const ValueKey('teacher_home.peek.earnings')), findsOneWidget);
    await tester.tap(find.text('$longAr $longEn'));
    await tester.pumpAndSettle();
    expect(find.byType(TeacherMoneyPeek), findsNothing);
    expect(opened, ['transfers']);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the two panels: to-do tiles, pending rows, caught up, today with Enter the room, a free day', (tester) async {
    await expectNoLayoutErrors(tester, () => TeacherNeedsPeek(todo: todo(4), onOpenTodo: (_) {}, onTodoMenu: (_, _) {}, onSeeAll: () {}));
    await expectNoLayoutErrors(
      tester,
      () => TeacherNeedsPeek(needs: [
        TeacherNeed(icon: Icons.grading_rounded, label: '$longAr $longEn', count: 1200, onTap: () {}),
        TeacherNeed(icon: Icons.how_to_reg_outlined, label: longEn, count: 3, onTap: () {}),
        const TeacherNeed(icon: Icons.upload_file_outlined, label: 'zero', count: 0),
      ], onSeeAll: () {}),
    );
    await expectNoLayoutErrors(tester, () => const TeacherNeedsPeek(caughtUpLine: '$longAr $longEn'));
    await expectNoLayoutErrors(tester, () => TeacherTodayPeek(rows: rows, onSchedule: () {}));
    await expectNoLayoutErrors(tester, () => TeacherTodayPeek(rows: const [], freeLine: '$longAr $longEn', onSchedule: () {}));
    await tester.pumpWidget(layoutHost(const TeacherNeedsPeek()));
    await tester.pump();
    expect(find.byKey(const ValueKey('teacher_home.peek.caught_up')), findsOneWidget);
    await tester.pumpWidget(layoutHost(TeacherTodayPeek(rows: rows)));
    await tester.pump();
    expect(find.byKey(const ValueKey('t1_today.enter_room')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  for (final size in const [Size(1400, 900), Size(320, 640)]) {
    testWidgets('a tap opens the panel (${size.width.toInt()} wide); a to-do tap closes it and calls back once', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final opened = <String>[];
      final list = todo(2);
      await tester.pumpWidget(layoutHost(Builder(
        builder: (context) => Center(
          child: TeacherHeroPeekBar(
            needsCount: list.totalCount,
            todayCount: rows.length,
            todayLive: true,
            onNeeds: () => showTeacherNeedsPeek(context, todo: list, onOpenTodo: (x) => opened.add(x.key)),
            onToday: () => showTeacherTodayPeek(context, rows: rows),
          ),
        ),
      )));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('teacher_home.peek.needs')));
      await tester.pumpAndSettle();
      expect(find.byType(TeacherNeedsPeek), findsOneWidget);
      expect(find.byType(AppSideSheetFrame), size.width > 1000 ? findsOneWidget : findsNothing);
      final tile = find.byKey(const ValueKey('teacher_home.peek.todo.k0'));
      final action = find.descendant(of: tile, matching: find.byType(AppButton));
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(find.byType(TeacherNeedsPeek), findsNothing);
      expect(opened, ['k0']);
      // Today: the same panel, Enter the room inside
      await tester.tap(find.byKey(const ValueKey('teacher_home.peek.today')));
      await tester.pumpAndSettle();
      expect(find.byType(TeacherTodayPeek), findsOneWidget);
      expect(find.byKey(const ValueKey('t1_today.enter_room')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('the home: two chips and no panels; switched off → the round 1 panels come back', (tester) async {
    Widget body() => SingleChildScrollView(
          child: TeacherHomeBody(
            loading: false,
            stats: const TeacherStats(totalStudents: 1840, totalCourses: 6, overallRating: 4.8),
            schedule: [session(1, '08:00', '09:30'), session(2, '10:00', '11:00', ongoing: true)],
            pending: const {'grading': 3, 'attendance_missing': 2},
            courses: const [],
            extra: TeacherHomeExtra.fromJson(const {}),
            onTab: (_) {},
            onOpenCourse: (_) {},
            onOpenCourseId: (_) {},
            onNewCourse: () {},
            showFeeds: false,
          ),
        );
    await expectNoLayoutErrors(tester, body);
    await tester.pumpWidget(layoutHost(body()));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('teacher_home.peek.needs')), findsOneWidget);
    // teacher UI round 2: the Today chip left the bar, the hero's "Today's appointments" figure opens the panel
    expect(find.byKey(const ValueKey('teacher_home.peek.today')), findsNothing);
    expect(find.byKey(const ValueKey('teacher_home.today_card')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('teacher_home.today_card')));
    await tester.pumpAndSettle();
    expect(find.byType(TeacherTodayPeek), findsOneWidget);
    expect(find.byKey(const ValueKey('t1_today.enter_room')), findsOneWidget);
    await tester.pumpWidget(layoutHost(body()));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('teacher_home.needs')), findsNothing);
    expect(find.byKey(const ValueKey('teacher_home.today')), findsNothing);
    AppConfig.disableList = [kTeacherHeroChipsFeatureKey];
    await tester.pumpWidget(layoutHost(body()));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('teacher_home.peek.needs')), findsNothing);
    expect(find.byKey(const ValueKey('teacher_home.needs')), findsOneWidget);
    expect(find.byKey(const ValueKey('teacher_home.today')), findsOneWidget);
    AppConfig.disableList = [];
    await tester.pumpWidget(const SizedBox());
  });
}

void _noop() {}
