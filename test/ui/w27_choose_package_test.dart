// W27 WP5 (D-3105, D-3104): «اختر باقة» on the subject page of a course sold by package always opens something (one
// open package: its page; several: the chooser sheet), the chooser sheet holds at every size, and the landing's
// `/explore?course=&package=` deep link parses its package.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/providers.dart';
import 'package:flutter_education_app/core/routing/pending_intent.dart';
import 'package:flutter_education_app/features/courses/course_space/course_packages_section.dart' show bkOpenPackages;
import 'package:flutter_education_app/features/courses/student/details/course_detail_screen.dart';
import 'package:flutter_education_app/features/courses/student/details/package_choice_sheet.dart';
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show CourseModel;
import 'package:flutter_education_app/features/onboarding/start_route.dart';
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import 'layout_harness.dart';

Map<String, dynamic> _pkg(int id, String title, double price,
        {String state = 'open', String group = 'group', String mode = 'online', String timeMode = 'slots', Map<String, dynamic>? schedule, int seats = 10}) =>
    {
      'id': id, 'teacher_id': 2, 'teacher': {'user_id': 2, 'name': 'w27_teacher'}, 'title': title, 'level': 'all',
      'delivery': mode == 'online' ? 'online' : 'offline', 'sessions_count': 8, 'session_minutes': 60, 'schedule': schedule,
      'start_date': '2026-12-25', 'max_students': seats, 'overbook': 'none', 'price': price, 'currency': 'SAR',
      'final_price': price, 'status': 'published', 'full': state == 'full', 'seats_left': state == 'full' ? 0 : seats,
      'my_enrollment': null, 'course_id': 41, 'mode': mode == 'online' ? 'live' : 'in_person',
      'place': mode == 'online' ? null : 'center', 'seats_total': seats, 'state': state, 'is_open': state == 'open',
      'course_closed': false, 'outline': const [], 'approved': true,
      'offer': {
        'group_type': group, 'place': mode == 'online' ? null : 'center', 'place_address_hidden': true,
        'time_mode': timeMode, 'weekly_sessions': 2,
        'time_slots': [
          {'day': 0, 'start': '17:00'},
          {'day': 2, 'start': '17:00'}
        ],
        'approval': 'auto', 'tz': 'Asia/Riyadh'
      },
      'needs_contact': false, 'needs_approval': false,
    };

Map<String, dynamic> _list(List<Map<String, dynamic>> items) =>
    {'items': items, 'course_closed': false, 'sells_by_package': true, 'booking_state': 'open'};

const _course = {
  'id': 41, 'name_ar': 'كيمياء', 'name_en': 'Chemistry', 'status': 'published', 'is_published': true,
  'is_enrolled': false, 'sells_by_package': true, 'booking_state': 'open', 'type': 'live', 'price': 0,
};

class _Pushes extends NavigatorObserver {
  final names = <String?>[];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => names.add(route.settings.name);
}

Future<void> _pumpGuestPage(WidgetTester tester, Map<String, dynamic> packages, {NavigatorObserver? observer, int? openPackage}) async {
  translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  SharedPreferences.setMockInitialValues({});
  mockRequestPlugins();
  final storage = await StorageService.getInstance();
  GuestState.instance.start();
  addTearDown(GuestState.instance.stop);
  final api = FakeApi({
    'GET /api/v1/courses/41': (_) => _course,
    'GET /api/v1/courses/41/packages': (_) => packages,
    'GET /api/v1/courses/41/sessions/public': (_) => {'items': const [], 'total': 0},
    'GET /api/v1/payments/transfer-status': (_) => const <String, dynamic>{},
  }, latency: const Duration(milliseconds: 10), fallback: (_) => const FakeResponse(404, {'detail': 'Not Found'}));
  api.install();
  addTearDown(api.uninstall);
  await tester.binding.setSurfaceSize(const Size(420, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final theme = ThemeConfigProvider(api: ApiClient());
  await tester.pumpWidget(MultiProvider(
    providers: appProviders(storage: storage, api: ApiClient()),
    child: ThemeConfigScope(
      provider: theme,
      child: MaterialApp(
        navigatorObservers: [?observer],
        onGenerateRoute: (s) => MaterialPageRoute<void>(settings: s, builder: (_) => Scaffold(body: Text('ROUTE ${s.name}'))),
        home: CourseDetailScreen(course: CourseModel.fromJson(_course), openPackage: openPackage),
      ),
    ),
  ));
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUp(() => AppConfig.lang = 'ar');

  group('«اختر باقة» on the guest subject page (D-3105)', () {
    testWidgets('two open packages: the tap opens the chooser sheet, one row each', (tester) async {
      await _pumpGuestPage(tester, _list([_pkg(1, 'باقة المجموعة', 300), _pkg(2, 'باقة فردية', 450, group: 'individual')]));
      final cta = find.text('pkb_choose_package'.tr);
      expect(cta, findsWidgets);
      await tester.tap(cta.first, warnIfMissed: false);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.byKey(const ValueKey('w27s.choice.sheet')), findsOneWidget, reason: '«اختر باقة» must open the chooser');
      expect(find.byKey(const ValueKey('w27s.choice.1')), findsOneWidget);
      expect(find.byKey(const ValueKey('w27s.choice.2')), findsOneWidget);
    });

    testWidgets('one open package (the other full): the tap opens that package, no sheet', (tester) async {
      final pushes = _Pushes();
      await _pumpGuestPage(tester, _list([_pkg(1, 'باقة المجموعة', 300), _pkg(2, 'باقة ممتلئة', 200, state: 'full')]), observer: pushes);
      await tester.tap(find.text('pkb_choose_package'.tr).first, warnIfMissed: false);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.byKey(const ValueKey('w27s.choice.sheet')), findsNothing);
      expect(pushes.names, contains('/packages/1'));
    });
  });

  group('the landing deep link /explore?course=&package= (D-3104)', () {
    testWidgets('an open package of this course: its booking opens on top', (tester) async {
      final pushes = _Pushes();
      await _pumpGuestPage(tester, _list([_pkg(1, 'a', 300), _pkg(2, 'b', 450)]), observer: pushes, openPackage: 2);
      expect(pushes.names, contains('/packages/2'));
      expect(find.byKey(const ValueKey('w27s.choice.sheet')), findsNothing);
    });

    testWidgets('an unknown package: the subject page stays, a notice and the chooser', (tester) async {
      final pushes = _Pushes();
      await _pumpGuestPage(tester, _list([_pkg(1, 'a', 300), _pkg(2, 'b', 450)]), observer: pushes, openPackage: 99);
      expect(pushes.names.where((n) => n?.startsWith('/packages/') ?? false), isEmpty);
      expect(find.byKey(const ValueKey('w27s.choice.sheet')), findsOneWidget);
    });
  });

  test('the open packages: open only, cheapest first; none when the course is closed', () {
    final l = BkCoursePackages.fromJson(_list([
      _pkg(1, 'a', 500),
      _pkg(2, 'b', 200),
      _pkg(3, 'c', 100, state: 'full'),
    ]));
    expect([for (final p in bkOpenPackages(l)) p.id], [2, 1]);
    final closed = BkCoursePackages.fromJson({..._list([_pkg(1, 'a', 500)]), 'course_closed': true});
    expect(bkOpenPackages(closed), isEmpty);
  });

  test('choosePackageTarget: one → that package, several → the sheet, none / not loaded → the packages page', () {
    BkCoursePackages l(List<Map<String, dynamic>> items) => BkCoursePackages.fromJson(_list(items));
    expect(choosePackageTarget(null).kind, PackageChoiceKind.packagesPage);
    expect(choosePackageTarget(l([])).kind, PackageChoiceKind.packagesPage);
    final one = choosePackageTarget(l([_pkg(7, 'a', 100), _pkg(8, 'b', 100, state: 'full')]));
    expect(one.kind, PackageChoiceKind.one);
    expect(one.packages.single.id, 7);
    expect(choosePackageTarget(l([_pkg(7, 'a', 100), _pkg(8, 'b', 90)])).kind, PackageChoiceKind.sheet);
  });

  test('a guest who picks a package keeps it across the sign-in (D-2958)', () {
    final i = PendingIntent.forPackage('41', 2);
    expect(i.kind, PendingIntentKind.bookCourse);
    expect(i.id, '41');
    expect(i.packageId, 2);
  });

  test('ExploreRequest reads ?package= (D-3104)', () {
    final r = ExploreRequest.parse('/explore?course=41&package=9&lang=ar');
    expect(r.course, 41);
    expect(r.package, 9);
    expect(r.lang, 'ar');
    expect(ExploreRequest.parse('/explore?course=41').package, isNull);
    expect(ExploreRequest.parse('/explore?course=41&package=x').package, isNull);
  });

  group('the chooser sheet', () {
    PackageChoiceRow row(int id, String title, {String type = 'جماعي', String? place = 'أونلاين'}) => PackageChoiceRow(
          id: id,
          title: title,
          chips: [type, ?place],
          times: 'الأحد والثلاثاء ٥:٠٠ م',
          seats: 'باقي ٣ مقاعد',
          price: '٣٠٠ ر.س',
        );

    testWidgets('a tap on a row picks that package', (tester) async {
      int? picked;
      await tester.pumpWidget(layoutHost(SingleChildScrollView(
          child: PackageChoiceSheetView(rows: [row(1, 'باقة المجموعة'), row(2, 'باقة فردية', type: 'فردي')], onPick: (id) => picked = id)), scale: 1));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('w27s.choice.2')));
      expect(picked, 2);
    });

    testWidgets('no overflow at any size, ar / en, text scale 1.3', (tester) async {
      await expectNoLayoutErrors(tester, () => SingleChildScrollView(
            child: PackageChoiceSheetView(rows: [
              row(1, 'باقة المجموعة المسائية الطويلة جداً للمراجعة النهائية قبل الاختبار'),
              row(2, 'One to one', type: 'One to one', place: 'At the centre'),
              PackageChoiceRow(id: 3, title: 'x', chips: const [], price: 'مجاني'),
            ], onPick: (_) {}),
          ));
    });
  });
}
