// Round 2 of the teacher's package flow (fix group F2): the legacy roster gives way to the course desk for a course
// package and asks a reason on decline (F04); the centre address says where it came from and offers to save it
// whenever the server allows (F08); the seat policy stores a tap on a default (F19); the form leaves the approval to
// the server while the requests are off, hides the student's home while home visits are off and names a 403
// feature_disabled (F19); only really locked fields fade (F13); the desk warns of clashing and missing times, names
// a taken time, offers «راسل الطالب» (F06, F07), counts accepted-not-paid apart from plain checkouts (F11) and shows
// an admin's pause (F13); the profile keeps a saved centre address (F08).
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/courses/packages_desk/booking_accept_times_sheet.dart';
import 'package:flutter_education_app/features/courses/packages_desk/booking_request_card.dart';
import 'package:flutter_education_app/features/courses/packages_desk/course_packages_desk.dart';
import 'package:flutter_education_app/features/courses/packages_desk/package_bookings_page.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_api.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart';
import 'package:flutter_education_app/features/courses/seats/seat_policy_page.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_place_fields.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart';
import 'package:flutter_education_app/features/teachers/teacher_onboarding.dart';
import 'package:flutter_education_app/features/teachers/teachers_api.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import 'layout_harness.dart';
import 'teachers_layout_test.dart' show specialtiesFixture;
import 'teachers_models_test.dart' show packageJson, profileJson;

const _course = CourseBrief(id: 5, nameAr: 'الكيمياء', nameEn: 'Chemistry', modes: ['live', 'recorded', 'in_person'], places: ['center', 'home']);

TeacherPackage _pkg({bool linked = true, Map<String, dynamic>? offer, int seatsTaken = 0}) => TeacherPackage.fromJson({
      ...packageJson(owner: true, seatsTaken: seatsTaken),
      if (linked) 'course_id': 5,
      if (linked) 'mode': 'in_person',
      if (linked) 'place': 'center',
      'offer': ?offer,
    });

PackageRosterRow _request() => PackageRosterRow.fromJson({
      'id': 9,
      'student': {'user_id': 3, 'name': 'سارة محمد'},
      'status': 'requested',
      'contact': {'name': 'سارة', 'phone': '+966 50 111 2222'},
    });

PackageDraft _centre() {
  final d = PackageDraft()
    ..courseId = 5
    ..title = 'باقة المركز'
    ..groupType = 'group';
  applyPackageMode(d, _course, 'in_person');
  d
    ..place = 'center'
    ..location = 'حي الملقا، شارع أنس';
  return d;
}

Map<String, dynamic> _booking(int id, String status, {Map<String, dynamic> extra = const {}}) => {
      'enrollment_id': id,
      'package_id': 11,
      'package_title': 'باقة فردية',
      'group_type': 'individual',
      'place': 'center',
      'student': {'user_id': 30 + id, 'name': 'طالب $id'},
      'status': status,
      'times': [
        {'day': 0, 'start': '17:00'},
        {'day': 2, 'start': '18:00'},
      ],
      ...extra,
    };

class _FakeSeats extends SeatsApi {
  _FakeSeats(this.answer, {this.explicit});

  Map<String, String> answer;
  final Set<String>? explicit;
  final puts = <MapEntry<String, String>>[];
  int reads = 0;

  @override
  Future<Map<String, String>> policy() async {
    lastExplicit = explicit;
    return answer;
  }

  @override
  Future<Map<String, String>> setPolicy(String mode, String value) async {
    puts.add(MapEntry(mode, value));
    lastExplicit = {...?lastExplicit, mode};
    return answer = {...answer, mode: value};
  }

  @override
  Future<Map<String, String>> explicitPolicy() async {
    reads++;
    return const {'in_person': 'approve'};
  }
}

/// The opacity of the nearest faded ancestor of [key] (1 = not faded).
double _fade(WidgetTester t, String key) {
  final o = find.ancestor(of: find.byKey(ValueKey(key), skipOffstage: false), matching: find.byType(Opacity));
  var v = 1.0;
  for (final e in o.evaluate()) {
    v *= (e.widget as Opacity).opacity;
  }
  return v;
}

void main() {
  setUp(() {
    AppConfig.lang = 'ar';
    AppConfig.setDisableList(const []);
  });

  // ── F04 · the roster ────────────────────────────────────────────────────────

  group('F04 a course package goes to the course desk; the legacy roster asks a reason', () {
    late FakeApi api;
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      mockRequestPlugins();
      api = FakeApi({
        'GET /api/v1/courses/5/packages/bookings': (_) => {'items': const [], 'total': 0, 'counts': const {}},
        'GET /api/v1/courses/5/packages/desk': (_) => {'course': {'id': 5}, 'packages': const []},
        'GET /api/v1/packages/11/enrollments': (_) => {'items': const []},
      }, latency: Duration.zero)
        ..install();
    });
    tearDown(() => api.uninstall());

    testWidgets('My packages: a course package\'s Roster opens its bookings page on the course desk', (t) async {
      await t.pumpWidget(layoutHost(SingleChildScrollView(child: MyPackagesSection(packages: [_pkg()])), scale: 1));
      await t.pump();
      await t.ensureVisible(find.byKey(const ValueKey('mypackage.roster.11')));
      await t.tap(find.byKey(const ValueKey('mypackage.roster.11')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(PackageBookingsPage), findsOneWidget);
      expect(find.byType(PackageRosterList), findsNothing);
      final call = api.calls.firstWhere((c) => c.path == '/api/v1/courses/5/packages/bookings');
      expect('${call.query['package_id']}', '11');
    });

    testWidgets('My packages: an older package (no course) keeps its roster in the card', (t) async {
      // waiting students: its roster starts open in the card (a course package's never does)
      await t.pumpWidget(layoutHost(SingleChildScrollView(child: MyPackagesSection(packages: [_pkg(linked: false)])), scale: 1));
      await t.pump();
      expect(find.byKey(const ValueKey('mypackage.students.11')), findsOneWidget);
      await t.ensureVisible(find.byKey(const ValueKey('mypackage.roster.11')));
      await t.tap(find.byKey(const ValueKey('mypackage.roster.11')));
      await t.pump();
      expect(find.byKey(const ValueKey('mypackage.students.11')), findsNothing);
      expect(find.byType(PackageBookingsPage), findsNothing);
      await t.pumpWidget(layoutHost(SingleChildScrollView(child: MyPackagesSection(key: UniqueKey(), packages: [_pkg()])), scale: 1));
      await t.pump();
      expect(find.byKey(const ValueKey('mypackage.students.11')), findsNothing, reason: 'a course package has no roster in the card');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });

    testWidgets('the roster decline asks for a reason and passes it on', (t) async {
      final decided = <(int, bool, String?)>[];
      await t.pumpWidget(layoutHost(
          SingleChildScrollView(
              child: PackageRosterList(load: () async => [_request()], onDecide: (r, a, reason) async => decided.add((r.enrollmentId, a, reason)))),
          scale: 1));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('roster.3.decline')));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('seat_inbox.reason')), findsOneWidget, reason: 'the reason field of the desk');
      await t.enterText(find.byKey(const ValueKey('seat_inbox.reason')), 'المواعيد ما تناسب');
      await t.tap(find.byKey(const ValueKey('seat_inbox.reason_confirm')));
      await t.pumpAndSettle();
      expect(decided.single, (9, false, 'المواعيد ما تناسب'));
    });

    testWidgets('a refusal (409 request_closed) reloads the roster', (t) async {
      var loads = 0;
      await t.pumpWidget(layoutHost(
          SingleChildScrollView(
            child: PackageRosterList(
              load: () async {
                loads++;
                return loads == 1 ? [_request()] : const [];
              },
              onDecide: (r, a, reason) async =>
                  throw const ApiException(message: 'تغيّرت حالة هذا الطلب', statusCode: 409, code: 'request_closed'),
            ),
          ),
          scale: 1));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('roster.3.accept')));
      await t.pumpAndSettle();
      expect(loads, 2);
      expect(find.byKey(const ValueKey('roster.3.accept')), findsNothing);
    });
  });

  // ── F08 · the centre address ────────────────────────────────────────────────

  group('F08 the centre address', () {
    testWidgets('prefilled from my last package: «من آخر باقة لك» and the save switch (can_save)', (t) async {
      final d = _centre();
      await t.pumpWidget(layoutHost(PackageWizardForm(
          draft: d,
          course: _course,
          defaultCenter: d.location,
          defaultCenterSource: 'package',
          canSaveCenter: true,
          recurrenceSlot: packageRecurrencePlaceholder,
          onSave: () {})));
      await t.pump();
      expect(find.text('pko_r2_center_from_package'.tr, skipOffstage: false), findsOneWidget);
      expect(find.text('pko_center_from_profile'.tr, skipOffstage: false), findsNothing);
      expect(find.byKey(const ValueKey('package.save_center'), skipOffstage: false), findsOneWidget);
    });

    testWidgets('from my card: «من ملفك», no switch when the server does not allow saving', (t) async {
      final d = _centre();
      await t.pumpWidget(layoutHost(PackageWizardForm(
          draft: d, course: _course, defaultCenter: d.location, defaultCenterSource: 'card', recurrenceSlot: packageRecurrencePlaceholder, onSave: () {})));
      await t.pump();
      expect(find.text('pko_center_from_profile'.tr, skipOffstage: false), findsOneWidget);
      expect(find.byKey(const ValueKey('package.save_center'), skipOffstage: false), findsNothing);
    });

    testWidgets('the page offers the switch whenever can_save, also with an address from a package', (t) async {
      SharedPreferences.setMockInitialValues({});
      mockRequestPlugins();
      final api = FakeApi({
        'GET /api/v1/me/teacher/center-address': (_) => {'address': 'حي الملقا، شارع أنس', 'source': 'package', 'can_save': true},
      }, latency: Duration.zero)
        ..install();
      addTearDown(api.uninstall);
      await t.pumpWidget(layoutHost(PackageWizardPage(
          course: const CourseWithPackages(course: _course), seatsApi: _FakeSeats(const {}), recurrenceSlot: packageRecurrencePlaceholder)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      // the page's draft: an in-person group at the centre
      await t.ensureVisible(find.byKey(const ValueKey('package.mode.in_person')));
      await t.tap(find.byKey(const ValueKey('package.mode.in_person')));
      await t.pump();
      if (find.byKey(const ValueKey('package.place.center')).evaluate().isNotEmpty) {
        await t.ensureVisible(find.byKey(const ValueKey('package.place.center')));
        await t.tap(find.byKey(const ValueKey('package.place.center')));
        await t.pump();
      }
      expect(find.byKey(const ValueKey('package.save_center'), skipOffstage: false), findsOneWidget,
          reason: 'can_save is true: the card has no centre address even though the form was prefilled from a package');
      expect(find.text('pko_r2_center_from_package'.tr, skipOffstage: false), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });

    testWidgets('the profile keeps a saved centre address although the delivery has no "offline"', (t) async {
      final p = TeacherProfile.fromJson({...profileJson(status: 'draft'), 'delivery': ['online'], 'inperson_address': 'حي الملقا، شارع أنس'});
      await t.pumpWidget(layoutHost(TeacherOnboardingWizard(initial: p, startAt: TeacherStep.subjects, specialties: specialtiesFixture()), scaffold: false));
      await t.pump();
      expect(find.byKey(const ValueKey('teacher.wizard.inperson_address'), skipOffstage: false), findsOneWidget);
      final none = TeacherProfile.fromJson({...profileJson(status: 'draft'), 'delivery': ['online'], 'inperson_address': ''});
      await t.pumpWidget(layoutHost(TeacherOnboardingWizard(key: UniqueKey(), initial: none, startAt: TeacherStep.subjects, specialties: specialtiesFixture()), scaffold: false));
      await t.pump();
      expect(find.byKey(const ValueKey('teacher.wizard.inperson_address'), skipOffstage: false), findsNothing);
    });

    testWidgets('no overflow: the address block from a package with the switch', (t) async {
      await expectNoLayoutErrors(
          t,
          () => PackageCenterAddress(
              controller: TextEditingController(text: 'حي العليا، شارع التحلية، الرياض ' * 3), onChanged: (_) {}, source: 'package', canSave: true, onSave: (_) {}));
    });
  });

  // ── F19 · the policy and the approval ───────────────────────────────────────

  group('F19 the seat policy and the form\'s approval', () {
    testWidgets('a tap on a default value is stored; a tap on a stored value is not sent again', (t) async {
      final api = _FakeSeats({'in_person': 'approve', 'home': 'approve', 'online': 'auto'}, explicit: {'home'});
      await t.pumpWidget(layoutHost(SeatPolicyPage(api: api), scale: 1, scaffold: false));
      await t.pump(const Duration(milliseconds: 200));
      Future<void> tap(String mode, String label) async {
        await t.tap(find.descendant(of: find.byKey(ValueKey('seat_policy.$mode.choice')), matching: find.text(label.tr)).first);
        await t.pump(const Duration(milliseconds: 200));
      }

      await tap('in_person', 'bkr_policy_approve');
      expect(api.puts.map((e) => '${e.key}=${e.value}'), ['in_person=approve'], reason: 'the centre was on its default');
      await tap('home', 'bkr_policy_approve');
      expect(api.puts.length, 1, reason: 'home was stored as approve already');
      await tap('in_person', 'bkr_policy_approve');
      expect(api.puts.length, 1, reason: 'now stored');
    });

    test('the policy read keeps the server\'s explicit list', () {
      expect(SeatsApi.explicitModesOf({'policy': const {}, 'explicit': ['online']}), {'online'});
      expect(SeatsApi.explicitModesOf({'policy': const {}}), isNull);
    });

    test('a new package created with the server\'s approval leaves `approval` out', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      mockRequestPlugins();
      final bodies = <Map<String, dynamic>>[];
      final api = FakeApi({
        'POST /api/v1/packages': (o) {
          bodies.add(Map<String, dynamic>.from(o.data as Map));
          return {...packageJson(owner: true), 'course_id': 5};
        },
      }, latency: Duration.zero)
        ..install();
      try {
        await TeachersApi().createPackage(_centre(), serverApproval: true);
        await TeachersApi().createPackage(_centre());
      } finally {
        api.uninstall();
      }
      expect(bodies[0].containsKey('approval'), isFalse);
      expect(bodies[1]['approval'], 'auto');
      // agreed times always approve, whatever is asked
      final agreed = PackageDraft()
        ..courseId = 5
        ..title = 'x'
        ..groupType = 'individual'
        ..mode = 'live'
        ..timeMode = 'agreed';
      expect(agreed.approvalForced, isTrue);
    });

    testWidgets('the form reads the policy even while the requests are switched off', (t) async {
      AppConfig.setDisableList([kSeatRequestsFeature]);
      SharedPreferences.setMockInitialValues({});
      mockRequestPlugins();
      final api = FakeApi({'GET /api/v1/me/teacher/center-address': (_) => {'address': '', 'source': null, 'can_save': false}}, latency: Duration.zero)
        ..install();
      addTearDown(api.uninstall);
      final seats = _FakeSeats(const {});
      await t.pumpWidget(layoutHost(PackageWizardPage(
          course: const CourseWithPackages(course: _course), seatsApi: seats, recurrenceSlot: packageRecurrencePlaceholder)));
      await t.pump();
      expect(seats.reads, 1);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });

    test('home visits off: no «بيت الطالب» among the places', () {
      expect(packagePlaceChoices('individual', ['center', 'home']), ['center', 'home', 'agreed']);
      AppConfig.setDisableList(['courses.home_visits']);
      expect(packagePlaceChoices('individual', ['center', 'home']), ['center', 'agreed']);
      expect(packageHomeVisitsOff(), isTrue);
    });

    testWidgets('home visits off: the form draws no home option', (t) async {
      AppConfig.setDisableList(['courses.home_visits']);
      final d = _centre()..groupType = 'individual';
      await t.pumpWidget(layoutHost(PackageWizardForm(draft: d, course: _course, recurrenceSlot: packageRecurrencePlaceholder, onSave: () {})));
      await t.pump();
      expect(find.byKey(const ValueKey('package.place.center'), skipOffstage: false), findsOneWidget);
      expect(find.byKey(const ValueKey('package.place.home'), skipOffstage: false), findsNothing);
    });

    testWidgets('a 403 feature_disabled on save names the home visits', (t) async {
      SharedPreferences.setMockInitialValues({});
      mockRequestPlugins();
      final api = FakeApi({
        'GET /api/v1/me/teacher/center-address': (_) => {'address': '', 'source': null, 'can_save': false},
        'PUT /api/v1/packages/11': (_) => const FakeResponse(403, {
              'detail': {'code': 'feature_disabled', 'message': 'feature disabled'},
            }),
      }, latency: Duration.zero)
        ..install();
      addTearDown(api.uninstall);
      final home = TeacherPackage.fromJson({
        ...packageJson(owner: true, seatsTaken: 0, max: 1),
        'course_id': 5,
        'mode': 'in_person',
        'place': 'home',
        'start_date': null,
        'schedule': null,
        'offer': {'group_type': 'individual', 'place': 'home', 'time_mode': 'agreed', 'weekly_sessions': 2, 'locked': false},
      });
      await t.pumpWidget(layoutHost(PackageWizardPage(
          initial: home, course: const CourseWithPackages(course: _course), seatsApi: _FakeSeats(const {}), recurrenceSlot: packageRecurrencePlaceholder)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      final save = find.byKey(const ValueKey('package.save'), skipOffstage: false);
      expect(save, findsOneWidget);
      // the footer's button (a tap at its centre is covered by the page's scroll in the test viewport)
      (t.widget(save) as dynamic).onPressed();
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(api.calls.map((c) => '${c.method} ${c.path}'), contains('PUT /api/v1/packages/11'));
      expect(find.text('pko_r2_home_off'.tr, skipOffstage: false), findsWidgets);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });
  });

  // ── F13 · the locked look ───────────────────────────────────────────────────

  group('F13 only really locked fields fade', () {
    testWidgets('locked shape: sessions and minutes fade, the weeks and the currency stay normal', (t) async {
      final d = _centre();
      // the weeks and the currency are under «خيارات أكثر»
      await t.pumpWidget(layoutHost(PackageWizardForm(
          draft: d, course: _course, locked: true, moreOpen: true, package: _pkg(offer: {'group_type': 'group', 'locked': true}), recurrenceSlot: packageRecurrencePlaceholder, onSave: () {})));
      await t.pump();
      expect(_fade(t, 'package.sessions'), lessThan(1));
      expect(_fade(t, 'package.minutes'), lessThan(1));
      expect(_fade(t, 'package.weeks'), 1, reason: 'the server keeps the weeks editable');
      expect(_fade(t, 'package.currency'), 1);
      expect(find.text('pko_r2_currency_locked'.tr, skipOffstage: false), findsNothing);
    });

    testWidgets('the server locks the currency: shown locked', (t) async {
      final d = _centre();
      final p = _pkg(offer: {'group_type': 'group', 'locked': ['sessions_count', 'currency']});
      await t.pumpWidget(layoutHost(PackageWizardForm(
          draft: d, course: _course, locked: true, moreOpen: true, package: p, lockedFields: p.offer.lockedFields, recurrenceSlot: packageRecurrencePlaceholder, onSave: () {})));
      await t.pump();
      expect(_fade(t, 'package.currency'), lessThan(1));
      expect(find.text('pko_r2_currency_locked'.tr, skipOffstage: false), findsOneWidget);
      expect(_fade(t, 'package.minutes'), 1, reason: 'the server\'s list names what is locked');
      expect(_fade(t, 'package.sessions'), lessThan(1));
    });
  });

  // ── F06 / F07 · the desk's requests ─────────────────────────────────────────

  group('F06 F07 the request card and the accept sheet', () {
    test('clashes and needs_times are read defensively', () {
      final a = PkdBooking.fromJson(_booking(1, 'requested', extra: {
        'clashes': [
          {'day': 0, 'start': '17:00', 'with': 'طالب ثاني'},
        ],
        'needs_times': true,
      }));
      expect(a.clashes, isTrue);
      expect(a.clashTimes, [const PkdTime(0, '17:00')]);
      expect(a.needsTimes, isTrue);
      expect(PkdBooking.fromJson(_booking(2, 'requested', extra: {'clashes': 2})).clashes, isTrue);
      expect(PkdBooking.fromJson(_booking(3, 'requested', extra: {'clashes': true})).clashTimes, isEmpty);
      final none = PkdBooking.fromJson(_booking(4, 'requested'));
      expect((none.clashes, none.needsTimes), (false, false));
    });

    test('409 time_taken names the taken time', () {
      final e = ApiException(message: 'x', statusCode: 409, code: 'time_taken', body: {
        'detail': {
          'code': 'time_taken',
          'taken': [
            {'day': 0, 'start': '17:00'},
          ],
        },
      });
      final text = pkdDecideErrorText(e);
      expect(text, isNot('pkd_err_time_taken'.tr), reason: 'the text naming the time');
      expect(text, 'pkd_r2_time_taken_at'.tr.replaceAll('{times}', const PkdTime(0, '17:00').label));
      expect(pkdDecideErrorText(const ApiException(message: 'x', statusCode: 409, code: 'time_taken')), 'pkd_err_time_taken'.tr);
    });

    testWidgets('the card: the clash warning, «ما اختار مواعيد» and «راسل الطالب»', (t) async {
      var chats = 0;
      final b = PkdBooking.fromJson(_booking(1, 'requested', extra: {
        'times': const [],
        'needs_times': true,
        'clashes': [
          {'day': 2, 'start': '18:00'},
        ],
      }));
      await t.pumpWidget(layoutHost(SingleChildScrollView(child: BookingRequestCard(booking: b, onAccept: () {}, onDecline: () {}, onChat: () => chats++)), scale: 1));
      expect(find.byKey(const ValueKey('pkd.booking.1.clash')), findsOneWidget);
      expect(find.text(pkdClashText(b)), findsOneWidget);
      expect(pkdClashText(b), 'pkd_r2_clash_times'.tr.replaceAll('{times}', const PkdTime(2, '18:00').label));
      expect(find.byKey(const ValueKey('pkd.booking.1.needs_times')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('pkd.chat.1')));
      expect(chats, 1);
      await t.pumpWidget(layoutHost(SingleChildScrollView(child: BookingRequestCard(booking: b, onAccept: () {}, onDecline: () {})), scale: 1));
      expect(find.byKey(const ValueKey('pkd.chat.1')), findsNothing);
    });

    test('the chat call: the peer, and a 404 hides the button', () async {
      final ok = PackageBookingsController(
          courseId: 5, api: PackagesDeskApi(transport: (path, {query, body, post = false}) async => {'peer_id': 77, 'conversation_id': 4}));
      final b = PkdBooking.fromJson(_booking(1, 'approved'));
      expect(await ok.chatWith(b), 77);
      final paths = <String>[];
      final old = PackageBookingsController(
          courseId: 5,
          api: PackagesDeskApi(transport: (path, {query, body, post = false}) async {
            paths.add(path);
            throw const ApiException(message: 'Not Found', statusCode: 404);
          }));
      expect(old.chatOn, isTrue);
      expect(await old.chatWith(b), isNull);
      expect(old.chatOn, isFalse);
      expect(paths, ['/api/v1/packages/11/enrollments/1/chat']);
      AppConfig.setDisableList(['chat']);
      expect(PackageBookingsController(courseId: 5).chatOn, isFalse);
    });

    testWidgets('the accept sheet warns of the clash and marks the clashing row', (t) async {
      await t.pumpWidget(layoutHost(
          BookingAcceptTimesSheet(
            times: const [PkdTime(0, '17:00'), PkdTime(2, '18:00')],
            timeMode: 'agreed',
            clashWarning: 'pkd_r2_clash'.tr,
            clashTimes: const [PkdTime(2, '18:00')],
            onSubmit: (_) async => null,
          ),
          scale: 1));
      expect(find.byKey(const ValueKey('pkd.accept_times.clash')), findsOneWidget);
      expect(find.byKey(const ValueKey('pkd.accept_times.clash.1')), findsOneWidget);
      expect(find.byKey(const ValueKey('pkd.accept_times.clash.0')), findsNothing);
    });

    testWidgets('no overflow: the card with every new line and the sheet with the warning', (t) async {
      final b = PkdBooking.fromJson(_booking(1, 'requested', extra: {
        'needs_times': true,
        'clashes': [
          {'day': 0, 'start': '17:00'},
          {'day': 2, 'start': '18:00'},
        ],
        'contact': {'name': 'سارة محمد عبد الرحمن', 'phone': '+966 50 111 2222'},
      }));
      await expectNoLayoutErrors(t, () => SingleChildScrollView(child: BookingRequestCard(booking: b, onAccept: () {}, onDecline: () {}, onChat: () {})));
      await expectNoLayoutErrors(
          t,
          () => BookingAcceptTimesSheet(
                times: const [PkdTime(0, '17:00'), PkdTime(2, '18:00')],
                timeMode: 'agreed',
                clashWarning: pkdClashText(b),
                clashTimes: b.clashTimes,
                onSubmit: (_) async => null,
              ));
    });
  });

  // ── F11 · the numbers; F13 · the admins' pause ──────────────────────────────

  group('F11 the desk numbers, F13 the admins\' pause', () {
    test('accepted-not-paid = approved + the checkouts from an acceptance; plain checkouts are paying', () {
      final k = PkdCounts.fromJson({'approved': 2, 'pending_payment': 3, 'pending_payment_accepted': 1, 'offered': 4, 'approved_blocked': 1});
      expect(k.acceptedUnpaid, 3);
      expect(k.paying, 6, reason: 'the server counts offered as paying: 3 + 4 - 1 accepted');
      expect(k.approvedBlocked, 1);
      final old = PkdCounts.fromJson({'approved': 2, 'pending_payment': 3});
      expect((old.acceptedUnpaid, old.paying), (2, 3), reason: 'an older server: checkouts are not acceptances');
      expect(pkdUnpaidFilter(const PkdCounts(pendingPayment: 2, acceptedPaying: 2)), 'pending_payment');
      expect(pkdUnpaidFilter(const PkdCounts(approved: 1, pendingPayment: 5)), 'approved');
      expect((k + k).acceptedPaying, 2);
    });

    testWidgets('the strip and the card say accepted, paying and blocked apart', (t) async {
      final d = PackagesDesk.fromJson({
        'course': {'id': 5},
        'totals': {'packages': 1, 'requested': 1, 'approved': 2, 'pending_payment': 3, 'pending_payment_accepted': 1, 'approved_blocked': 1, 'seats_left': 4},
        'packages': [
          {
            'id': 11, 'title': 'باقة', 'state': 'open', 'is_open': true, 'seats_total': 8, 'seats_taken': 4, 'seats_left': 4,
            'counts': {'approved': 2, 'pending_payment': 3, 'pending_payment_accepted': 1, 'approved_blocked': 1},
          },
        ],
      });
      await t.pumpWidget(layoutHost(SingleChildScrollView(child: PackagesDeskView(desk: d)), scale: 1));
      final tile = find.byKey(const ValueKey('pkd.stat.accepted'));
      expect(find.descendant(of: tile, matching: find.text('pkd_r2_stat_accepted'.tr)), findsOneWidget);
      expect(find.descendant(of: tile, matching: find.textContaining(RegExp('[3٣]'))), findsWidgets);
      expect(find.byKey(const ValueKey('pkd.paying_line')), findsOneWidget);
      expect(find.byKey(const ValueKey('pkd.package.11.paying')), findsOneWidget);
      expect(find.byKey(const ValueKey('pkd.package.11.blocked')), findsOneWidget);
      await expectNoLayoutErrors(t, () => SingleChildScrollView(child: PackagesDeskView(desk: d)));
    });

    test('an admin\'s pause is read from the flag, the state or who paused it', () {
      expect(PkdPackage.fromJson({'id': 1, 'paused_by_admin': true}).pausedByAdmin, isTrue);
      expect(PkdPackage.fromJson({'id': 1, 'state': 'paused_admin'}).pausedByAdmin, isTrue);
      expect(PkdPackage.fromJson({'id': 1, 'status': 'paused', 'paused_by': 2}).pausedByAdmin, isTrue);
      expect(PkdPackage.fromJson({'id': 1, 'status': 'paused', 'paused_by': null}).pausedByAdmin, isFalse);
    });

    testWidgets('paused by the admins: the note, the switch off and disabled', (t) async {
      final p = PkdPackage.fromJson({'id': 11, 'title': 'باقة', 'state': 'closed', 'is_open': true, 'status': 'paused', 'paused_by_admin': true});
      await t.pumpWidget(layoutHost(SingleChildScrollView(child: PkdPackageCard(package: p, onOpen: (_) {})), scale: 1));
      expect(find.text('pkd_paused_admin_note'.tr), findsOneWidget);
      final sw = t.widget(find.byKey(const ValueKey('pkd.open.11'))) as dynamic;
      expect(sw.value, isFalse);
      expect(sw.onChanged, isNull);
    });
  });
}
