// Track F, the course wizard's delivery questions (FF1): the kind, remote / in person / both, the place (centre, home
// visits, both), each place's price, the seats per mode, the acceptance and the weekly meetings choice drive the
// create / update body (TEACHER_UI_R2_F_CONTRACT.md); the new pieces lay out at every size; the home-visit kill switch
// hides those places.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart' show kSeatRequestsFeature;
import 'package:flutter_education_app/features/courses/seats/seat_plan_section.dart';
import 'package:flutter_education_app/features/courses/teacher/course_form_provider.dart';
import 'package:flutter_education_app/core/edu/edu_catalog.dart' show EduArea;
import 'package:flutter_education_app/features/courses/teacher/wizard/course_form_draft.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/form_sections.dart' show CfInPersonSeats;
import 'package:flutter_education_app/features/courses/teacher/wizard/step_panels.dart' show WizardStepBody, WzMeetingsChoice;
import 'package:provider/provider.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_steps.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart' show TeacherCourse;
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show kPackagesFeature;
import 'package:flutter_test/flutter_test.dart';

import '../support/redesign/t1_wizard_fakes.dart';
import 'layout_harness.dart';

Future<void> _settle(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester t, String key) async {
  final f = find.byKey(ValueKey(key));
  await t.ensureVisible(f);
  await t.tap(f);
  await _settle(t, 3);
}

Future<void> _next(WidgetTester t, int n) async {
  for (var i = 0; i < n; i++) {
    await _tap(t, 'wizard.next');
  }
}

CourseFormProvider _provider(WidgetTester t) =>
    Provider.of<CourseFormProvider>(t.element(find.byType(WizardStepBody)), listen: false);

void _bigView(WidgetTester t) {
  t.view.physicalSize = const Size(1000, 2400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

void main() {
  setUp(() async {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    AppConfig.disableList = [kPackagesFeature];
    await t1WizardSetUp(t1WizardApi());
  });

  group('the body', () {
    test('remote only: no place, no place prices; the meetings choice always goes', () {
      final p = CourseFormProvider();
      final b = p.setupBodyForTest();
      expect(b.containsKey('in_person_place'), isFalse);
      expect(b.containsKey('mode_prices'), isFalse);
      expect(b['auto_meetings'], isTrue, reason: 'a new course starts on the recommended choice');
      p.setAutoMeetings(false);
      expect(p.setupBodyForTest()['auto_meetings'], isFalse);
    });

    test('in person, centre and home: place, per-place prices, seats per mode, acceptance', () {
      final p = CourseFormProvider();
      p.setDeliveryMode('in_person');
      expect(p.setupBodyForTest()['in_person_place'], 'center');
      expect(p.priceRowPlaces, isEmpty, reason: 'one place alone is the base price');
      expect(p.setupBodyForTest()['mode_prices'], {'center': null, 'home': null});

      p.setInPersonPlace('both');
      expect(p.offeredSeatModes, ['in_person', 'home']);
      expect(p.priceRowPlaces, ['center', 'home']);
      expect(p.seatsOn, isTrue, reason: 'a home visit is always a request');
      p.setModePrice('home', const PlacePrice(fees: 900, priceMonthly: 100));
      expect(p.seatsInPersonMissing, isTrue, reason: 'in person: the available seats are required (D-2470)');
      p.setSeatCapacity('home', 4);
      expect(p.seatsInPersonMissing, isTrue, reason: 'the centre has no number yet');
      p.setSeatCapacity('in_person', 12);
      expect(p.seatsInPersonMissing, isFalse);
      p.setSeatAutoAccept(true);
      final b = p.setupBodyForTest();
      expect(b['in_person_place'], 'both');
      final prices = b['mode_prices'] as Map;
      expect(prices['center'], isNull, reason: 'same as the base price: no row');
      expect(prices['home'], {'fees': 900.0, 'price_monthly': 100.0, 'price_six_months': null});
      expect(b['join_by_request'], isTrue);
      expect(b['capacity_in_person'], 12);
      expect(b['capacity_home'], 4);
      expect(b['capacity_online'], isNull);
      expect(b['seat_auto_accept'], isTrue);
    });

    test('remote and centre: the centre gets a price row; home seats are not sent', () {
      final p = CourseFormProvider();
      p.setDeliveryMode('both');
      expect(p.priceRowPlaces, ['center']);
      p.setJoinByRequest(true);
      p.setSeatCapacity('in_person', 20);
      final b = p.setupBodyForTest();
      expect((b['capacity_in_person'], b['capacity_home']), (20, null));
      expect(wizardDeliveryLine(p), isNotEmpty);
    });

    test('the home-visit kill switch: home visits are off', () {
      expect(homeVisitsOff(), isFalse);
      AppConfig.disableList = [kHomeVisitsFeature, kPackagesFeature];
      expect(homeVisitsOff(), isTrue);
      AppConfig.disableList = [kPackagesFeature];
    });

    test('the first step asks the place, its area and its available seats (D-2470)', () {
      AppConfig.lang = 'en';
      final p = CourseFormProvider();
      final d = CourseFormDraft(null);
      d.titleEn.text = 'Algebra';
      p.setDeliveryMode('in_person');
      expect(wizardStepIssue(CourseWizardStep.basics, d, p), isNotNull, reason: 'no area yet');
      p.setArea(const EduArea(id: 5, key: 'cairo', nameAr: 'القاهرة', nameEn: 'Cairo', level: 1, hasChildren: false), null);
      expect(wizardStepIssue(CourseWizardStep.basics, d, p), seatInPersonRequiredText(), reason: 'no available seats yet');
      p.setSeatCapacity('in_person', 20);
      expect(wizardStepIssue(CourseWizardStep.basics, d, p), isNull);
      expect(wizardStepIssue(CourseWizardStep.pricing, d, p), isNull, reason: 'the price step no longer asks in-person seats');
      for (final place in ['home', 'both']) {
        p.setInPersonPlace(place);
        expect(wizardStepIssue(CourseWizardStep.basics, d, p), seatInPersonRequiredText(), reason: '$place: home seats');
        p.setSeatCapacity('home', 3);
        p.setSeatCapacity('home', null);
      }
      p.setSeatCapacity('home', 3);
      expect(wizardStepIssue(CourseWizardStep.basics, d, p), isNull);
      AppConfig.disableList = [kSeatRequestsFeature, kPackagesFeature];
      expect(p.setupBodyForTest()['capacity_in_person'], 20, reason: 'stored with the seat requests switched off too');
      expect(p.setupBodyForTest()['capacity_home'], 3);
      AppConfig.disableList = [kPackagesFeature];
      d.dispose();
    });

  });

  group('the wizard', () {
    testWidgets('create: the three questions drive the payload', (t) async {
      AppConfig.lang = 'en';
      _bigView(t);
      Map? body;
      final api = t1WizardApi(extra: {
        'POST /api/v1/courses': (o) {
          body = o.data as Map;
          return {...t1WizardCourseJson(), 'id': 77, 'is_published': false};
        },
        'POST /api/v1/courses/77/publish': (_) => {'ok': true},
        'GET /api/v1/courses/77': (_) => {...t1WizardCourseJson(), 'id': 77},
      });
      await t1WizardSetUp(api);
      await t.pumpWidget(layoutHost(t1WizardForm(), scale: 1, scaffold: false));
      await _settle(t, 8);
      await _tap(t, 'wizard.kind.subject');
      expect(find.byKey(const ValueKey('wizard.place.center')), findsNothing, reason: 'remote: no place question');
      await _tap(t, 'wizard.delivery.in_person');
      expect(find.byKey(const ValueKey('wizard.place.home')), findsOneWidget);
      await _tap(t, 'wizard.place.home');
      expect(find.byKey(const ValueKey('wizard.place.area')), findsOneWidget);
      expect(find.byKey(const ValueKey('wizard.type.recorded')), findsNothing, reason: 'no live / recorded question');
      expect(find.byKey(const ValueKey('wizard.place.seats.home')), findsOneWidget, reason: 'home visits: available seats');
      await t.enterText(find.descendant(of: find.byKey(const ValueKey('wizard.place.seats.home')), matching: find.byType(TextFormField)), '3');
      await t.pump();
      await t.enterText(find.byType(TextFormField).at(1), 'Algebra'); // after the seats
      await t.pump();
      final p = _provider(t);
      p.setArea(const EduArea(id: 5, key: 'cairo', nameAr: 'القاهرة', nameEn: 'Cairo', level: 1, hasChildren: false), null);
      await _settle(t, 2);
      await _next(t, 1);
      expect(find.byKey(const ValueKey('wizard.card.audience')), findsOneWidget);
      await t.ensureVisible(find.text('Primary 1'));
      await t.tap(find.text('Primary 1')); // a study subject serves a grade
      await _settle(t, 2);
      await _next(t, 1);
      expect(find.byKey(const ValueKey('course_seats.home_fixed')), findsOneWidget, reason: 'home: always by approval');
      await _next(t, 1);
      expect(find.byKey(const ValueKey('wizard.review.line')), findsOneWidget);
      await _tap(t, 'wizard.publish');
      await _settle(t, 10);
      expect(body, isNotNull);
      expect(body!['program_kind'], 'subject');
      expect(body!['delivery_mode'], 'in_person');
      expect(body!['in_person_place'], 'home');
      expect(body!['join_by_request'], isTrue);
      expect(body!['capacity_home'], 3);
      expect(body!['type'], 'both', reason: 'a new course is live + recorded');
      for (final k in ['capacity_home', 'seat_auto_accept', 'auto_meetings', 'mode_prices']) {
        expect(body!.containsKey(k), isTrue, reason: k);
      }
    });

    testWidgets('the home-visit kill switch hides the home places', (t) async {
      AppConfig.lang = 'en';
      AppConfig.disableList = [kHomeVisitsFeature, kPackagesFeature];
      addTearDown(() => AppConfig.disableList = []);
      _bigView(t);
      await t.pumpWidget(layoutHost(t1WizardForm(), scale: 1, scaffold: false));
      await _settle(t, 8);
      await _tap(t, 'wizard.delivery.in_person');
      expect(find.byKey(const ValueKey('wizard.place.home')), findsNothing);
      expect(find.byKey(const ValueKey('wizard.place.both')), findsNothing);
    });

    testWidgets('edit: the stored places and prices load', (t) async {
      AppConfig.lang = 'en';
      _bigView(t);
      final json = {
        ...t1WizardCourseJson(),
        'in_person_place': 'both',
        'capacity_home': 3,
        'seat_auto_accept': true,
        'auto_meetings': true,
        'mode_prices': {
          'home': {'fees': 900.0, 'price_monthly': null, 'price_six_months': null}
        },
      };
      await t1WizardSetUp(t1WizardApi(extra: {'GET /api/v1/courses/41': (_) => json}));
      await t.pumpWidget(layoutHost(t1WizardForm(course: TeacherCourse.fromJson(json)), scale: 1, scaffold: false));
      await _settle(t, 8);
      expect(find.byKey(const ValueKey('wizard.place.both')), findsOneWidget);
      final p = _provider(t);
      expect((p.inPersonPlace, p.capacityHome, p.seatAutoAccept, p.autoMeetings), ('both', 3, true, true));
      expect(p.modePrices['home']?.fees, 900);
      final b = p.setupBodyForTest(update: true);
      expect((b['mode_prices'] as Map)['home'], {'fees': 900.0, 'price_monthly': null, 'price_six_months': null});
    });
  });

  group('sold by package (D-2480)', () {
    testWidgets('in person says only how: no place cards, the area stays, no place in the body', (t) async {
      AppConfig.lang = 'en';
      AppConfig.disableList = [];
      _bigView(t);
      final json = {
        ...t1WizardCourseJson(),
        'sells_by_package': true,
        'delivery_mode': 'in_person',
        'in_person_place': 'both',
        'capacity_home': 3,
        'mode_prices': {
          'home': {'fees': 900.0, 'price_monthly': null, 'price_six_months': null}
        },
      };
      await t1WizardSetUp(t1WizardApi(extra: {'GET /api/v1/courses/41': (_) => json}));
      await t.pumpWidget(layoutHost(t1WizardForm(course: TeacherCourse.fromJson(json)), scale: 1, scaffold: false));
      await _settle(t, 8);
      await _next(t, 1); // the "how do I teach" step
      for (final k in ['center', 'home', 'both']) {
        expect(find.byKey(ValueKey('wizard.place.$k')), findsNothing, reason: k);
      }
      expect(find.byKey(const ValueKey('wizard.place.in_packages')), findsOneWidget);
      expect(find.byKey(const ValueKey('wizard.place.area')), findsOneWidget, reason: 'the area stays');
      final p = _provider(t);
      expect(p.soldByPackage, isTrue);
      final b = p.setupBodyForTest(update: true);
      for (final k in ['in_person_place', 'mode_prices', 'capacity_home']) {
        expect(b.containsKey(k), isFalse, reason: k);
      }
      expect(b['delivery_mode'], 'in_person');
      expect(wizardPlaceText(p), 'In person');
    });
  });

  group('layout', () {
    for (final (delivery, place) in const [('online', 'center'), ('in_person', 'center'), ('in_person', 'home'), ('both', 'both')]) {
      testWidgets('seats block $delivery / $place', (t) => expectNoLayoutErrors(
          t,
          () => SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: CourseSeatPlanSection(
                  deliveryMode: delivery,
                  inPersonPlace: place,
                  byRequest: true,
                  onByRequest: (_) {},
                  capacityOnline: null,
                  capacityInPerson: 100000,
                  capacityHome: null,
                  onCapacity: (_, _) {},
                  inPersonMissing: true,
                  limited: const {'in_person': true, 'home': true},
                  onLimited: (_, _) {},
                  autoAccept: true,
                  onAutoAccept: (_) {},
                ),
              )));
    }

    for (final modes in const [['in_person'], ['home'], ['in_person', 'home']]) {
      testWidgets('available seats ${modes.join('+')}', (t) => expectNoLayoutErrors(
          t,
          () => SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: CfInPersonSeats(
                  modes: modes,
                  both: modes.length > 1,
                  capacityInPerson: null,
                  capacityHome: 100000,
                  onCapacity: (_, _) {},
                  missing: true,
                ),
              )));
    }

    testWidgets('meetings choice, with and without slots', (t) async {
      await expectNoLayoutErrors(t, () => SingleChildScrollView(child: WzMeetingsChoice(auto: true, hasSlots: false, onChanged: (_) {})));
      await expectNoLayoutErrors(t, () => SingleChildScrollView(child: WzMeetingsChoice(auto: false, hasSlots: true, onChanged: (_) {})));
    });

    testWidgets('create: the first step with the place question, the price step with place prices', (t) async {
      final json = {...t1WizardCourseJson(), 'in_person_place': 'both', 'capacity_in_person': 20, 'capacity_home': 3};
      await t1WizardSetUp(t1WizardApi(extra: {'GET /api/v1/courses/41': (_) => json}));
      await expectNoLayoutErrors(
        t,
        () => t1WizardForm(course: TeacherCourse.fromJson(json)),
        scaffold: false,
        frames: 8,
        act: (t) async {
          expect(find.byKey(const ValueKey('wizard.place.both')), findsOneWidget);
          await _next(t, CourseWizardStep.pricing.index);
          expect(find.byKey(const ValueKey('wizard.card.pricing')), findsOneWidget);
        },
      );
    });
  });
}
