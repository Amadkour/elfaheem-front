// Finding and following a booking (D-3130): a course picked in the search opens THE course page, the booking pages
// survive a reload, both homes show an open booking with its one next step, a subject taught only through teachers'
// packages leads to them, and a teacher's "from" price is the lowest paid one.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/entities/entity_models.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/core/home/home_booking.dart';
import 'package:flutter_education_app/core/home/me_home.dart';
import 'package:flutter_education_app/core/routing/app_routes.dart';
import 'package:flutter_education_app/design/master_detail/entity_search_palette.dart';
import 'package:flutter_education_app/design/master_detail/entity_viewer_actions.dart';
import 'package:flutter_education_app/features/home/student/home_screen.dart';
import 'package:flutter_education_app/features/parent/parent_overview.dart';
import 'package:flutter_education_app/features/parent/parent_overview_page.dart';
import 'package:flutter_education_app/features/parent/pay/pa_book_page.dart';
import 'package:flutter_education_app/features/profile/more_page.dart' show studentBookingsBox;
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/utils/web_entry_route.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _long = 'باقة الرياضيات المكثفة للصف الثالث المتوسط مع حل نماذج الأعوام السابقة كاملة';

Map<String, dynamic> _row(int id, String step, {String title = _long, double amount = 450}) => {
      'enrollment_id': id, 'student_id': 7, 'status': 'approved', 'step': step, 'package_id': 100 + id, 'title': title,
      'course': {'id': 15, 'name_ar': 'الرياضيات', 'name_en': 'Maths'}, 'teacher_name': 'فهد بن عبدالله القحطاني',
      'amount': amount, 'currency': 'SAR', 'deadline': step == 'pay' ? '2026-12-28T10:00:00' : null, //
    };

MeHome _home(List<Map<String, dynamic>> rows) => MeHome.fromJson({'role': 'student', 'package_bookings': rows});

ParentOverviewData _parent(Map<int, List<Map<String, dynamic>>> byChild) => ParentOverviewData.fromJson({
      'children': [
        for (final e in byChild.entries)
          {'child': {'id': e.key, 'name': e.key == 34 ? 'ريم خالد العتيبي' : 'عبدالعزيز خالد العتيبي'}, 'package_bookings': e.value},
      ],
    });

Widget _parentBody(ParentOverviewData d, {ValueChanged<ParentChildOverview>? onBookings}) => SingleChildScrollView(
      child: ParentOverviewBody(
          data: d, onOpenAlerts: (_) {}, onOpenLink: () {}, onOpenChildren: () {}, onOpenChild: (_) {}, onOpenBookings: onBookings),
    );

TeacherProfile _teacher(Map<String, dynamic> more) =>
    TeacherProfile.fromJson({'user_id': 31, 'name': 'فهد', 'gender': 'male', 'status': 'approved', 'subjects': ['nahw'], ...more});

Future<void> _phone(WidgetTester t, Widget w, {Size size = const Size(390, 2400)}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(layoutHost(w, scale: 1));
  await t.pump(const Duration(milliseconds: 600));
}

class _Pushed extends NavigatorObserver {
  final names = <String?>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => names.add(route.settings.name);
}

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() {
    AppConfig.lang = 'ar';
    AppConfig.disableList = [];
  });

  group('a reload keeps the booking pages', () {
    const pages = {
      '/packages/17': 'package.page',
      '/me/teachers': 'teachers.mine',
      '/parent/packages': 'parent.packages',
      '/parent/children/33/packages': 'parent.child_packages',
    };
    for (final e in pages.entries) {
      test(e.key, () {
        expect(AppRoutes.match(e.key)?.id, e.value);
        expect(AppRoutes.locationOf(e.key, null), e.key, reason: 'a pushed page keeps this URL');
        expect(resolveWebEntry(e.key, signedIn: true, home: '/dashboard', isLink: (_) => false), (route: e.key, overHome: true));
        expect(resolveWebEntry(e.key, signedIn: false, home: '/dashboard', isLink: (_) => false), isNull);
        expect(needsSignInFirst(e.key), isTrue, reason: 'signed out: the login, then this page');
      });
    }
    test('the child of the URL', () => expect(AppRoutes.match('/parent/children/33/packages')!.intParam('childId'), 33));
  });

  testWidgets('a course picked in the search opens its course page; anything else its own page', (t) async {
    final opened = <String?>[];
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(
      home: Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      }),
      onGenerateRoute: (s) {
        opened.add(s.name);
        return MaterialPageRoute<void>(settings: s, builder: (_) => const SizedBox());
      },
    ));
    openEntityPick(ctx, const EntityRef(EntityKind.course, 15), coursePage: true);
    openEntityPick(ctx, const EntityRef(EntityKind.course, 15));
    openEntityPick(ctx, const EntityRef(EntityKind.teacher, 31), coursePage: true);
    expect(opened, ['/courses/15', '/view/course/15', '/view/teacher/31']);
  });

  testWidgets("a course the learner is not in has a way to its page; a colleague's course has none", (t) async {
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));
    List<Key?> keys(Map<String, dynamic> stats) {
      final s = EntitySummary.fromJson({'kind': 'course', 'id': 15, 'can': <String, dynamic>{}, 'stats': stats, 'sections': <String>[]});
      return [for (final a in entityViewerActions(ctx, const EntityRef(EntityKind.course, 15), s)) a.key];
    }

    expect(keys({'mine': null}), [const ValueKey('md.open_course')]);
    expect(keys(const {}), isEmpty);
  });

  group('the student home', () {
    test('an older server, junk, or packages switched off: no booking', () {
      expect(MeHome.fromJson(const {}).packageBookings, isEmpty);
      expect(HomeBooking.listOf([1, {'enrollment_id': 'x'}]), isEmpty);
      AppConfig.disableList = ['packages'];
      expect(_home([_row(1, 'pay')]).packageBookings, isEmpty);
    });

    testWidgets('a booking to pay is in the attention block with «ادفع الحين»; a waiting one says so', (t) async {
      final opened = <HomeBooking>[];
      var all = 0;
      await _phone(t, ColoredBox(
          color: Colors.indigo,
          child: studentHeroPanelsOf(_home([_row(1, 'pay'), _row(2, 'wait_teacher')]), DateTime.utc(2026, 12, 26),
              onBooking: opened.add, onBookings: () => all++)));
      expect(find.text('ادفع الحين'), findsOneWidget);
      expect(find.textContaining('بانتظار المعلم'), findsOneWidget);
      expect(find.text(appDigits('1')), findsOneWidget, reason: 'only what waits for me is counted');
      expect(find.text('home_caught_up'.tr), findsNothing);
      await t.tap(find.byKey(const ValueKey('home.booking.1')));
      await t.tap(find.text('حجوزاتي'));
      expect(opened.single.packageId, 101);
      expect(opened.single.step, HomeBookingStep.pay);
      expect(all, 1);
    });

    testWidgets('no course yet but a booking: the card says it and opens my bookings', (t) async {
      var all = 0;
      Widget body(List<Map<String, dynamic>> rows) => SingleChildScrollView(
          child: StudentHomeBody(
              data: StudentHomeData(home: _home(rows), now: DateTime.utc(2026, 12, 26)), onTab: (_) {}, onOpenBookings: () => all++));
      await _phone(t, body([_row(1, 'pay')]));
      expect(find.text('sv_home_s_no_courses'.tr), findsNothing);
      expect(find.text('hbk_pay_title'.tr), findsOneWidget);
      await t.tap(find.text('حجوزاتي'));
      expect(all, 1);
      await _phone(t, body(const []));
      expect(find.text('sv_home_s_no_courses'.tr), findsOneWidget);
    });

    testWidgets('no overflow in any step', (t) async {
      for (final step in ['pay', 'confirm', 'blocked', 'wait_teacher', 'wait_seat']) {
        await expectNoLayoutErrors(
            t,
            () => SingleChildScrollView(
                  child: Column(children: [
                    studentHeroPanelsOf(_home([_row(1, step), _row(2, step)]), DateTime.utc(2026, 12, 26), onBooking: (_) {}, onBookings: () {}),
                    StudentHomeBody(data: StudentHomeData(home: _home([_row(1, step)]), now: DateTime.utc(2026, 12, 26)), onTab: (_) {}, onOpenBookings: () {}),
                  ]),
                ));
      }
    });
  });

  testWidgets('«حجوزاتي» on the More page: a box with its own URL, gone with packages switched off', (t) async {
    final seen = _Pushed();
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(
      navigatorObservers: [seen],
      home: Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      }),
    ));
    final box = studentBookingsBox(ctx)!;
    expect(box.title, 'حجوزاتي');
    box.onTap(); // not pumped: the page itself (a deferred library, a request) is not this test's
    expect(seen.names.last, '/me/teachers');
    expect(AppRoutes.match(seen.names.last!)?.id, 'teachers.mine');
    AppConfig.disableList = ['packages'];
    expect(studentBookingsBox(ctx), isNull);
  });

  group('the parent home', () {
    testWidgets('one row per child with a booking, a payment first; a tap opens that child', (t) async {
      final opened = <int>[];
      await _phone(t, _parentBody(_parent({33: [_row(2, 'wait_teacher')], 34: [_row(1, 'pay')]}), onBookings: (c) => opened.add(c.id)));
      expect(find.text('حجز ينتظر الدفع لـريم'), findsOneWidget);
      expect(find.text('حجز عبدالعزيز بانتظار المعلم'), findsOneWidget);
      expect(t.getTopLeft(find.byKey(const ValueKey('pa.today.booking.34'))).dy, lessThan(t.getTopLeft(find.byKey(const ValueKey('pa.today.booking.33'))).dy));
      await t.tap(find.byKey(const ValueKey('pa.today.booking.34')));
      expect(opened, [34]);
    });

    testWidgets('no booking: no card', (t) async {
      await _phone(t, _parentBody(_parent({33: const [], 34: const []})));
      expect(find.byType(ParentBookingsCard), findsNothing);
    });

    testWidgets('no overflow', (t) async {
      for (final step in ['pay', 'confirm', 'blocked', 'wait_teacher', 'wait_seat']) {
        await expectNoLayoutErrors(t, () => _parentBody(_parent({33: [_row(1, step), _row(2, step)], 34: [_row(3, step)]}), onBookings: (_) {}));
      }
    });
  });

  test('a subject only teachers\' packages teach is told apart from the platform\'s', () {
    final f = PaBookSubject.listOf({
      'items': [
        {'subject_id': 1, 'teachers': 1, 'from_price': 450.0, 'currency': 'SAR', 'platform_teachers': 0, 'packages': 2},
        {'subject_id': 2, 'teachers': 3, 'from_price': 199.0, 'currency': 'SAR', 'platform_teachers': 2, 'packages': 1},
        {'subject_id': 3, 'teachers': 3, 'from_price': 199.0, 'currency': 'SAR'},
      ],
    })!;
    expect([for (final id in [1, 2, 3]) f[id]!.packagesOnly], [true, false, false], reason: 'an older server says nothing');
  });

  group("the teacher's price", () {
    Map<String, dynamic> pack(int id, num price) => {'id': id, 'title': 'p$id', 'status': 'published', 'price': price, 'final_price': price, 'currency': 'SAR'};

    test('the lowest paid price; the free trial on its own', () {
      final listed = _teacher({'from_price': 300, 'from_currency': 'SAR', 'free_trial': true});
      expect(appDigits(teacherFromLabel(listed)!), contains(appDigits('300')));
      expect(teacherHasFreeTrial(listed), isTrue);
      final own = _teacher({'packages': [pack(1, 0), pack(2, 450), pack(3, 300)]});
      expect(appDigits(teacherFromLabel(own)!), contains(appDigits('300')));
      expect(teacherHasFreeTrial(own), isTrue);
    });

    test('free only when every package is', () {
      final free = _teacher({'packages': [pack(1, 0)]});
      expect(teacherFromLabel(free), 'مجاني');
      expect(teacherHasFreeTrial(free), isFalse);
    });

    testWidgets('the card says both, with no overflow', (t) async {
      final p = _teacher({'from_price': 300, 'from_currency': 'SAR', 'free_trial': true});
      await expectNoLayoutErrors(t, () => SingleChildScrollView(child: TeacherListCard(teacher: p, onTap: () {})));
      await _phone(t, TeacherListCard(teacher: p));
      expect(find.text('teacher_free_trial'.tr), findsOneWidget);
      expect(find.text('مجاني'), findsNothing);
    });
  });
}
