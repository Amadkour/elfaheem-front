// The package offer (D-2930 family, D-2950 .. D-2954): the shared model read from `offer` (and from the legacy keys
// of an older server), the body each combination sends, the edit restoring every field, the locked package, and no
// overflow for the form in its six states and the slots editor.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_labels.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_place_fields.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_times_editor.dart';
import 'package:flutter_education_app/features/teachers/offer/package_offer.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart' show SeatsApi;
import 'package:flutter_education_app/features/teachers/package_wizard.dart';
import 'package:flutter_education_app/features/teachers/teachers_api.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import 'layout_harness.dart';
import 'teachers_models_test.dart' show packageJson;

const _course = CourseBrief(id: 5, nameAr: 'الكيمياء', nameEn: 'Chemistry', modes: ['live', 'recorded', 'in_person'], places: ['center', 'home']);

const _slots = [
  {'day': 0, 'start': '17:00', 'taken': true, 'taken_by': 9},
  {'day': 0, 'start': '18:30'},
  {'day': 2, 'start': '9:5'},
  {'day': 6, 'start': '20:00'},
];

/// A course package as the server answers it, with its `offer`.
Map<String, dynamic> _linked({String mode = 'in_person', String? place = 'center', Map<String, dynamic>? offer, int seatsTaken = 0}) => {
      ...packageJson(owner: true, seatsTaken: seatsTaken),
      'course_id': 5,
      'mode': mode,
      'place': place,
      'offer': ?offer,
    };

/// A group's weekly schedule (D-3102: an open group needs one).
const Map<String, dynamic> _weekly = {'freq': 'weekly', 'interval': 1, 'weekdays': [0, 2], 'start_date': '2027-01-03', 'start_time': '17:00', 'end_time': '18:00'};

PackageDraft _draft({required String mode, String? groupType, String? place, String? timeMode, int? weekly, List<PackageTime>? slots}) {
  final d = PackageDraft()
    ..courseId = 5
    ..title = 'باقة البيت'
    ..groupType = groupType;
  applyPackageMode(d, _course, mode);
  if (place != null) d.place = place;
  d
    ..arrangeWithStudent = place == 'agreed'
    ..timeMode = timeMode
    ..weeklySessions = weekly;
  if (slots != null) d.timeSlots.addAll(slots);
  if (place == 'center') d.location = 'حي النخيل، شارع الأمير سلطان';
  if (d.kind == 'group') d.schedule = Map<String, dynamic>.from(_weekly);
  // the form's place change re-reads the untouched seats (home = 1)
  d.seats = PackageSeatRule.defaultSeats(mode, d.place, groupType: d.kind);
  return d;
}

void main() {
  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.setDisableList(const []);
  });

  group('the model', () {
    test('PackageTime: bad rows skipped, clocks padded, duplicates dropped, sorted', () {
      final l = PackageTime.listFrom([
        ..._slots,
        {'day': 2, 'start': '09:05'},
        {'day': 9, 'start': '10:00'},
        {'day': 1, 'start': 'soon'},
        'x',
      ]);
      expect(l.map((t) => '${t.day} ${t.start}').toList(), ['0 17:00', '0 18:30', '2 09:05', '6 20:00']);
      expect(l.first.taken, isTrue);
      expect(l.first.takenBy, 9);
      expect(l.first.toJson(), {'day': 0, 'start': '17:00'});
      expect(PackageTime.listFrom(null), isEmpty);
    });

    test('PackageOffer from the server\'s offer', () {
      final o = TeacherPackage.fromJson(_linked(offer: {
        'group_type': 'individual', 'place': 'center', 'place_address': 'حي النخيل', 'place_address_hidden': false,
        'area': {'id': 3, 'name_ar': 'الرياض', 'name_en': 'Riyadh'}, 'time_mode': 'slots', 'weekly_sessions': 2,
        'time_slots': _slots, 'slots_free': 3, 'approval': 'approve', 'tz': 'Asia/Riyadh',
      })).offer;
      expect((o.groupType, o.place, o.placeAddress, o.timeMode, o.weeklySessions, o.slotsFree, o.approval, o.tz),
          ('individual', 'center', 'حي النخيل', 'slots', 2, 3, 'approve', 'Asia/Riyadh'));
      expect(o.timeSlots, hasLength(4));
      expect(o.freeSlots, hasLength(3));
      expect((o.isIndividual, o.studentPicksTimes, o.needsApproval), (true, true, true));
      expect(o.areaName, 'Riyadh');
      AppConfig.lang = 'ar';
      expect(o.areaName, 'الرياض');
    });

    test('PackageOffer without `offer` falls back to the legacy keys', () {
      // a home visit: one-to-one, agreed times, approval when the server asked for it
      final home = TeacherPackage.fromJson({..._linked(place: 'home'), 'max_students': 1, 'needs_approval': true}).offer;
      expect((home.groupType, home.place, home.timeMode, home.weeklySessions, home.approval), ('individual', 'home', 'agreed', 1, 'approve'));
      // the centre agreed with each student = the new `agreed` place; ten seats = a group with a fixed schedule
      final agreed = TeacherPackage.fromJson({..._linked(), 'arrange_with_student': true}).offer;
      expect((agreed.groupType, agreed.place, agreed.timeMode, agreed.approval), ('group', 'agreed', 'fixed', 'auto'));
      final live = TeacherPackage.fromJson(_linked(mode: 'live', place: null)).offer;
      expect((live.groupType, live.place, live.timeMode), ('group', null, 'fixed'));
      final recorded = TeacherPackage.fromJson(_linked(mode: 'recorded', place: null)).offer;
      expect((recorded.groupType, recorded.place, recorded.timeMode, recorded.weeklySessions), (null, null, null, null));
      // an old package without a course or a mode, and no JSON at all
      expect(TeacherPackage.fromJson(packageJson()).offer.groupType, isNull);
      expect(PackageOffer.fromJson(null).approval, 'auto');
    });

    test('the enrollment and the roster row read the new fields', () {
      final p = TeacherPackage.fromJson({
        ..._linked(),
        'my_enrollment': {'status': 'declined', 'times': [{'day': 1, 'start': '16:00'}], 'decline_reason': 'الوقت محجوز', 'by_parent': true, 'series_id': 44},
      });
      final m = p.myEnrollment!;
      expect((m.times!.single.start, m.declineReason, m.byParent, m.seriesId), ('16:00', 'الوقت محجوز', true, 44));
      final r = packageRosterFromJson({
        'items': [
          {'id': 3, 'student': {'user_id': 9, 'name': 'Sara'}, 'status': 'requested', 'times': [{'day': 4, 'start': '19:00'}], 'by_parent': true, 'parent': {'name': 'Omar'}},
        ],
      }).single;
      expect((r.times!.single.day, r.byParent, r.parentName, r.declineReason), (4, true, 'Omar', null));
    });

    test('the labels', () {
      final o = PackageOffer.fromJson({'group_type': 'individual', 'place': 'home', 'time_mode': 'slots', 'weekly_sessions': 2, 'slots_free': 3});
      expect(packageOfferChips(o), ['pko_type_individual'.tr, 'pko_place_home'.tr, 'pko_tm_slots_teacher'.tr]);
      expect(packageOfferChips(o, forStudent: true)[1], 'pko_place_home_you'.tr);
      expect(packageTimesSummary(o), allOf(contains('pko_tm_slots'.tr), isNot(contains('pko_tm_fixed'.tr))));
      expect(packageTimesSummary(const PackageOffer(groupType: 'group', timeMode: 'fixed')), 'pko_tm_fixed'.tr);
      expect(packageTimesSummary(const PackageOffer()), '');
      expect(packageTimeText(const PackageTime(day: 0, start: '17:00')), startsWith('Mon'));
      expect(packagePlaceChoices('group', ['center', 'home']), ['center', 'agreed']);
      expect(packagePlaceChoices('individual', ['center', 'home']), ['center', 'home', 'agreed']);
      expect(packagePlaceChoices('individual', ['center']), ['center', 'agreed']);
      expect(packageRoundedClock(9, 58), '10:00');
      expect(packageRoundedClock(23, 59), '00:00');
    });
  });

  group('the body of each combination', () {
    const slots = [PackageTime(day: 0, start: '17:00'), PackageTime(day: 3, start: '18:00'), PackageTime(day: 5, start: '16:30')];
    Map<String, dynamic> offerKeys(Map<String, dynamic> b) => {
          for (final k in ['mode', 'place', 'group_type', 'time_mode', 'weekly_sessions', 'time_slots', 'approval', 'location', 'arrange_with_student', 'save_center_address'])
            if (b.containsKey(k)) k: b[k],
        };

    test('group at the centre', () {
      final d = _draft(mode: 'in_person', groupType: 'group', place: 'center')..saveCenterAddress = true;
      expect(packageFormErrors(d), isEmpty);
      expect(offerKeys(d.toLinkedJson()), {
        'mode': 'in_person', 'place': 'center', 'group_type': 'group', 'time_mode': 'fixed', 'weekly_sessions': null, 'time_slots': <Object>[],
        'approval': 'auto', 'location': 'حي النخيل، شارع الأمير سلطان', 'arrange_with_student': false, 'save_center_address': true,
      });
      expect(d.toLinkedJson()['max_students'], 10);
    });

    test('group by agreement', () {
      final d = _draft(mode: 'in_person', groupType: 'group', place: 'agreed');
      expect(packageFormErrors(d), isEmpty);
      final b = d.toLinkedJson();
      expect(offerKeys(b), {
        'mode': 'in_person', 'place': 'agreed', 'group_type': 'group', 'time_mode': 'fixed', 'weekly_sessions': null, 'time_slots': <Object>[],
        'approval': 'approve', 'location': null, 'arrange_with_student': true, 'save_center_address': false,
      });
      expect((b.containsKey('area_id'), b['area_id']), (true, null));
    });

    test('one-to-one at the centre with the teacher\'s times', () {
      final d = _draft(mode: 'in_person', groupType: 'individual', place: 'center', timeMode: 'slots', weekly: 2, slots: slots);
      expect(packageFormErrors(d), isEmpty);
      expect(offerKeys(d.toLinkedJson()), {
        'mode': 'in_person', 'place': 'center', 'group_type': 'individual', 'time_mode': 'slots', 'weekly_sessions': 2,
        'time_slots': [for (final s in slots) s.toJson()], 'approval': 'auto', 'location': 'حي النخيل، شارع الأمير سلطان',
        'arrange_with_student': false, 'save_center_address': false,
      });
      expect(d.toLinkedJson()['max_students'], 1, reason: 'one student in a one-to-one package by default');
      // too few listed times for the weekly number
      expect(packageFormErrors(d..weeklySessions = 4).keys, ['time_slots']);
    });

    test('one-to-one at the student\'s home by agreement', () {
      final d = _draft(mode: 'in_person', groupType: 'individual', place: 'home', timeMode: 'agreed', weekly: 3)..approval = 'auto';
      expect(packageFormErrors(d), isEmpty);
      expect(offerKeys(d.toLinkedJson()), {
        'mode': 'in_person', 'place': 'home', 'group_type': 'individual', 'time_mode': 'agreed', 'weekly_sessions': 3, 'time_slots': <Object>[],
        'approval': 'approve', 'location': null, 'arrange_with_student': false, 'save_center_address': false,
      });
      expect(d.toLinkedJson()['max_students'], 1);
      // a group never meets at the student's home (and, open, needs its schedule: D-3102)
      expect(packageFormErrors(d..groupType = 'group').keys, ['place', 'schedule']);
    });

    test('one-to-one live with the teacher\'s times', () {
      final d = _draft(mode: 'live', groupType: 'individual', timeMode: 'slots', weekly: 1, slots: slots.take(1).toList())..approval = 'approve';
      expect(packageFormErrors(d), isEmpty);
      expect(offerKeys(d.toLinkedJson()), {
        'mode': 'live', 'place': null, 'group_type': 'individual', 'time_mode': 'slots', 'weekly_sessions': 1,
        'time_slots': [slots.first.toJson()], 'approval': 'approve',
      });
    });

    test('recorded: no type, place or times', () {
      final d = _draft(mode: 'recorded');
      expect(packageFormErrors(d), isEmpty);
      final b = d.toLinkedJson();
      expect(offerKeys(b), {'mode': 'recorded', 'place': null, 'group_type': null, 'time_mode': null, 'weekly_sessions': null, 'time_slots': <Object>[], 'approval': 'auto'});
      expect(b.containsKey('max_students'), isFalse);
    });

    test('the approval: the teacher\'s policy, then the place; the requests switched off only hide the switch', () {
      final d = _draft(mode: 'live', groupType: 'group');
      expect(d.effectiveApproval, 'auto');
      d.approvalPolicy = const {'online': 'approve'};
      expect(d.effectiveApproval, 'approve');
      d.approval = 'auto';
      expect(d.effectiveApproval, 'auto', reason: 'the teacher\'s own choice wins');
      AppConfig.setDisableList(const ['courses.seat_requests']);
      final agreedPlace = _draft(mode: 'in_person', groupType: 'group', place: 'agreed');
      expect((agreedPlace.effectiveApproval, agreedPlace.approvalShown), ('approve', false), reason: 'F1-1: the kill switch hides the switch, the value is kept');
      final agreedTimes = _draft(mode: 'in_person', groupType: 'individual', place: 'home', timeMode: 'agreed');
      expect((agreedTimes.effectiveApproval, agreedTimes.approvalShown), ('approve', true), reason: 'agreed times always approve');
    });

    test('the centre needs its address; one-to-one needs 1..7 a week', () {
      expect(packageFormErrors(_draft(mode: 'in_person', groupType: 'group', place: 'center')..location = '').keys, ['location']);
      expect(packageFormErrors(_draft(mode: 'live', groupType: 'individual', timeMode: 'agreed', weekly: 9)).keys, ['weekly_sessions']);
    });
  });

  group('F1 round 1', () {
    test('1: an edit sends the stored approval untouched unless the switch moved', () {
      AppConfig.setDisableList(const ['courses.seat_requests']);
      // the owner's view: effective approve (home), stored null (the policy decides)
      final p = TeacherPackage.fromJson(_linked(place: 'home', offer: {
        'group_type': 'individual', 'place': 'home', 'time_mode': 'slots', 'weekly_sessions': 1,
        'time_slots': [{'day': 1, 'start': '16:00'}], 'approval': 'approve', 'approval_stored': null,
      }));
      final d = PackageDraft.of(p)..title = 'اسم جديد';
      final b = d.toLinkedJson(create: false);
      expect((b.containsKey('approval'), b['approval']), (true, null), reason: 'the stored null goes back, never "auto"');
      final stored = PackageDraft.of(TeacherPackage.fromJson(_linked(mode: 'live', place: null, offer: {
        'group_type': 'group', 'time_mode': 'fixed', 'approval': 'approve', 'approval_stored': 'approve',
      })));
      expect(stored.toLinkedJson(create: false)['approval'], 'approve');
      // an older server (no approval_stored): the key is left out, the server keeps its value
      final old = PackageDraft.of(TeacherPackage.fromJson(_linked(mode: 'live', place: null, offer: {'group_type': 'group', 'time_mode': 'fixed', 'approval': 'approve'})));
      expect(old.toLinkedJson(create: false).containsKey('approval'), isFalse);
      // the teacher moved the switch: his choice is sent
      old.setApproval(false);
      expect(old.toLinkedJson(create: false)['approval'], 'auto');
      // a new package sends its effective value
      expect(_draft(mode: 'live', groupType: 'group').toLinkedJson()['approval'], 'auto');
    });

    test('2: only the modes the teacher set are his policy', () {
      final all = {'policy': {'online': 'approve', 'in_person': 'approve', 'home': 'approve'}};
      expect(SeatsApi.explicitPolicyOf({...all, 'explicit': ['home']}), {'home': 'approve'});
      expect(SeatsApi.explicitPolicyOf({...all, 'explicit': <String>[]}), isEmpty);
      // an older server sends no list: only its "auto" answers are sure to be set
      expect(SeatsApi.explicitPolicyOf({'policy': {'online': 'auto', 'in_person': 'approve', 'home': 'approve'}}), {'online': 'auto'});
      // no policy: the D-2938 default (auto online and at the centre, approve at home)
      final live = _draft(mode: 'live', groupType: 'group')..approvalPolicy = SeatsApi.explicitPolicyOf({...all, 'explicit': <String>[]});
      expect(live.effectiveApproval, 'auto');
      final home = _draft(mode: 'in_person', groupType: 'individual', place: 'home', timeMode: 'slots', weekly: 1)..approvalPolicy = const {};
      expect(home.effectiveApproval, 'approve');
    });

    testWidgets('3: a recorded package has no approval switch and sends auto', (tester) async {
      final d = _draft(mode: 'recorded')..approval = 'approve';
      expect((d.approvalShown, d.toLinkedJson()['approval']), (false, 'auto'));
      await tester.pumpWidget(layoutHost(PackageWizardForm(draft: d, course: _course, recurrenceSlot: packageRecurrencePlaceholder, onSave: () {})));
      await tester.pump();
      expect(find.byKey(const ValueKey('package.approval')), findsNothing);
      final live = _draft(mode: 'live', groupType: 'group');
      await tester.pumpWidget(layoutHost(PackageWizardForm(draft: live, course: _course, recurrenceSlot: packageRecurrencePlaceholder, onSave: () {})));
      await tester.pump();
      expect(find.byKey(const ValueKey('package.approval'), skipOffstage: false), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('4: the save-as-my-centre switch shows only when the server allows it', (tester) async {
      expect(TeacherCenterAddress.fromJson({'address': ' حي الملقا ', 'source': 'profile', 'can_save': false}).address, 'حي الملقا');
      for (final can in [false, true]) {
        final d = _draft(mode: 'in_person', groupType: 'group', place: 'center')..location = '';
        await tester.pumpWidget(layoutHost(PackageWizardForm(draft: d, course: _course, canSaveCenter: can, recurrenceSlot: packageRecurrencePlaceholder, onSave: () {})));
        await tester.pump();
        expect(find.byKey(const ValueKey('package.save_center'), skipOffstage: false), can ? findsOneWidget : findsNothing, reason: 'can_save $can');
      }
      // the centre address prefills a new package; a city is never one (the server answers the address only)
      final d = _draft(mode: 'in_person', groupType: 'group', place: 'center')..location = '';
      await tester.pumpWidget(layoutHost(PackageWizardForm(draft: d, course: _course, defaultCenter: 'حي الملقا، شارع أنس', recurrenceSlot: packageRecurrencePlaceholder, onSave: () {})));
      await tester.pump();
      expect(d.location, 'حي الملقا، شارع أنس');
      expect(find.byKey(const ValueKey('package.save_center'), skipOffstage: false), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    test('4: an older server: the profile\'s exact address only, saving only with a card', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      mockRequestPlugins();
      for (final (profile, want) in [
        (FakeResponse(200, {'status': 'approved', 'inperson_place': 'الرياض', 'inperson_address': ''}), ('', true)),
        (FakeResponse(200, {'status': 'approved', 'inperson_place': 'الرياض', 'inperson_address': 'حي الملقا'}), ('حي الملقا', false)),
        (const FakeResponse(404, {'detail': {'code': 'no_profile'}}), ('', false)),
      ]) {
        final api = FakeApi({'GET /api/v1/me/teacher-profile': (_) => profile}, latency: Duration.zero)..install();
        try {
          final a = await TeachersApi().centerAddress();
          expect((a.address, a.canSave), want);
        } finally {
          api.uninstall();
        }
      }
      final api = FakeApi({'GET /api/v1/me/teacher/center-address': (_) => {'address': 'حي النرجس', 'source': 'profile', 'can_save': false}}, latency: Duration.zero)
        ..install();
      try {
        final a = await TeachersApi().centerAddress();
        expect((a.address, a.source, a.canSave), ('حي النرجس', 'profile', false));
        expect(api.calls.map((c) => c.path), ['/api/v1/me/teacher/center-address']);
      } finally {
        api.uninstall();
      }
    });

    test('5: the lock follows the server\'s offer.locked', () {
      expect(TeacherPackage.fromJson(_linked(seatsTaken: 0, offer: {'group_type': 'group', 'locked': true})).offerLocked, isTrue,
          reason: 'a waiting request locks it too');
      final listed = TeacherPackage.fromJson(_linked(seatsTaken: 0, offer: {'group_type': 'group', 'locked': ['mode', 'place']}));
      expect(listed.offerLocked, isTrue);
      expect(listed.offer.lockedFields, ['mode', 'place']);
      expect(TeacherPackage.fromJson(_linked(seatsTaken: 2, offer: {'group_type': 'group', 'locked': false})).offerLocked, isFalse);
      // an older server: a taken seat
      expect(TeacherPackage.fromJson(_linked(seatsTaken: 2)).offerLocked, isTrue);
      expect(TeacherPackage.fromJson(_linked(seatsTaken: 0)).offerLocked, isFalse);
    });

    testWidgets('6: a one-to-one package offers no waiting list; a requested time warns before it goes', (tester) async {
      final d = _draft(mode: 'in_person', groupType: 'individual', place: 'center', timeMode: 'slots', weekly: 1,
          slots: PackageTime.listFrom([{'day': 0, 'start': '17:00', 'requested': true}, {'day': 2, 'start': '18:00'}]))
        ..overbook = 'waitlist';
      expect(d.toLinkedJson()['overbook'], 'none');
      expect(d.timeSlots.first.requested, isTrue);
      expect(PackageTime.listFrom([{'day': 1, 'start': '10:00', 'requested_count': 2}]).single.requested, isTrue);
      var answer = false;
      final asked = <PackageTime>[];
      tester.view.physicalSize = const Size(1400, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(layoutHost(StatefulBuilder(
        builder: (context, setState) => SingleChildScrollView(
          child: PackageSlotsEditor(
            slots: d.timeSlots,
            weekly: 1,
            confirmRemove: (t) async {
              asked.add(t);
              return answer;
            },
            onChanged: (l) => setState(() => d.timeSlots
              ..clear()
              ..addAll(l)),
          ),
        ),
      )));
      await tester.pump();
      expect(find.byKey(const ValueKey('package.slot.0.17:00.requested')), findsOneWidget);
      expect(find.byKey(const ValueKey('package.slots.requested')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('package.slot.0.17:00.remove')));
      await tester.pump();
      expect((asked.length, d.timeSlots.length), (1, 2), reason: 'kept when the teacher says no');
      answer = true;
      await tester.tap(find.byKey(const ValueKey('package.slot.0.17:00.remove')));
      await tester.pump();
      expect(d.timeSlots.map((t) => t.day), [2]);
      // a time nobody asked for goes without a question
      await tester.tap(find.byKey(const ValueKey('package.slot.2.18:00.remove')));
      await tester.pump();
      expect(asked.length, 2);
      expect(d.timeSlots, isEmpty);
      // the form: no waiting list choice for one-to-one, still there for a group
      for (final (draft, shown) in [(d, false), (_draft(mode: 'in_person', groupType: 'group', place: 'center'), true)]) {
        await tester.pumpWidget(layoutHost(PackageWizardForm(draft: draft, course: _course, moreOpen: true, recurrenceSlot: packageRecurrencePlaceholder, onSave: () {})));
        await tester.pump();
        expect(find.byKey(const ValueKey('package.overbook.waitlist'), skipOffstage: false), shown ? findsOneWidget : findsNothing);
      }
      await tester.pumpWidget(const SizedBox());
    });

    test('7: the join state honours a closed course, bookable and an ended booking; the new view fields', () {
      TeacherPackage pk({Map<String, dynamic>? mine, bool courseClosed = false, Map<String, dynamic>? offer, Object? ended, String status = 'published'}) =>
          TeacherPackage.fromJson({
            ..._linked(offer: offer),
            'status': status,
            'seats_taken': 0,
            'my_enrollment': ?mine,
            'course_closed': courseClosed,
            'ended_booking': ?ended,
          });
      expect(packageJoinState(pk(courseClosed: true)), PackageJoinState.closed);
      expect(packageJoinState(pk(courseClosed: true, mine: {'status': 'approved'})), PackageJoinState.pay, reason: 'an accepted request keeps Pay');
      expect(packageJoinState(pk(courseClosed: true, mine: {'status': 'pending_payment'})), PackageJoinState.pendingPayment);
      expect(packageJoinState(pk(courseClosed: true, mine: {'status': 'cancelled'})), PackageJoinState.closed);
      expect(packageJoinState(pk(offer: {'group_type': 'group', 'bookable': false})), PackageJoinState.notOpen);
      expect(packageJoinState(pk(offer: {'group_type': 'group', 'bookable': false}, mine: {'status': 'approved'})), PackageJoinState.pay);
      expect(packageJoinState(pk(offer: {'group_type': 'group', 'bookable': true})), PackageJoinState.pay);
      expect(packageJoinState(pk(status: 'closed', ended: {'status': 'cancelled', 'ended_at': '2026-12-20T10:00:00'})), PackageJoinState.ended);
      expect(packageJoinActionable(PackageJoinState.ended), isFalse);
      // an ended booking on a package still open: the student may book again
      expect(packageJoinState(pk(ended: true)), PackageJoinState.pay);
      final p = TeacherPackage.fromJson({
        ..._linked(offer: {'group_type': 'group', 'contact': 'basic', 'approval_stored': 'auto', 'area': 'حي الملقا'}),
        'paused_by_admin': true,
        'my_enrollment': {
          'status': 'approved', 'pay_by': '2026-12-28T10:00:00', 'price_due': 250, 'times_changed': true,
          'ended_booking': {'status': 'expired'},
        },
      });
      final m = p.myEnrollment!;
      expect((m.payBy!.isUtc, m.priceDue, m.timesChanged, m.endedBooking!.status), (true, 250.0, true, 'expired'));
      expect((p.pausedByAdmin, p.endedBooking!.status, p.offer.contact, p.offer.approvalStored, p.offer.areaName), (true, 'expired', 'basic', 'auto', 'حي الملقا'));
      // F07: `offer.contact` is what a booking asks (none | basic | home), a string; anything else reads as not sent
      expect(PackageOffer.fromJson({'contact': 'home'}).contact, 'home');
      expect(PackageOffer.fromJson({'contact': {'name': 'x'}}).contact, isNull);
      expect(PackageOffer.fromJson({'area': {'id': 4, 'name_ar': 'جدة'}}).areaId, 4);
    });

    test('8: the words', () {
      final app = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
      final alf = jsonDecode(File('sync/translation_alfaheem.json').readAsStringSync()) as Map<String, dynamic>;
      expect((app['pko_time_agreed_sub'] as Map)['ar'], contains('تأكّدها'));
      expect((alf['pko_time_agreed_sub'] as Map)['ar'], contains('تأكّدها'));
      expect((app['pko_place_agreed_student'] as Map)['ar'], 'المكان بالاتفاق مع المعلم');
      for (final k in ['pko_place_agreed_student', 'pko_booking_ended', 'pko_time_requested', 'pko_slot_requested_confirm', 'pko_slots_requested_note']) {
        expect(((app[k] as Map)['en'] as String).isNotEmpty && ((alf[k] as Map)['base_ar'] as String).isNotEmpty, isTrue, reason: k);
      }
      expect(packagePlaceLabelV2('agreed', forStudent: true), 'pko_place_agreed_student'.tr);
      expect(packagePlaceLabelV2('agreed'), 'pko_place_agreed_short'.tr);
      expect(packageOfferChips(const PackageOffer(groupType: 'group', place: 'agreed'), forStudent: true), contains('pko_place_agreed_student'.tr));
    });
  });

  test('editing restores every field from `offer`', () {
    final p = TeacherPackage.fromJson(_linked(offer: {
      'group_type': 'individual', 'place': 'center', 'place_address': 'حي الياسمين', 'time_mode': 'slots', 'weekly_sessions': 3,
      'time_slots': _slots, 'approval': 'approve',
    }));
    final d = PackageDraft.of(p);
    expect((d.groupType, d.place, d.location, d.timeMode, d.weeklySessions, d.approval, d.timeSlots.length, d.timeSlots.first.taken),
        ('individual', 'center', 'حي الياسمين', 'slots', 3, 'approve', 4, true));
    final b = d.toLinkedJson(create: false);
    expect((b['group_type'], b['time_mode'], b['weekly_sessions'], (b['time_slots'] as List).length), ('individual', 'slots', 3, 4));
    // D-2938 (F1-1): the approval is not re-sent untouched (this server tells no `approval_stored`)
    expect(b.containsKey('approval'), isFalse);
    expect(b.containsKey('course_id'), isFalse);
    // an agreed place keeps its mirror
    final agreed = PackageDraft.of(TeacherPackage.fromJson(_linked(offer: {'group_type': 'group', 'place': 'agreed', 'time_mode': 'fixed', 'approval': 'auto'})));
    expect((agreed.place, agreed.arrangeWithStudent, agreed.effectiveApproval), ('agreed', true, 'auto'));
  });

  testWidgets('a locked package: the shape is faded, a time can still be added, a booked one cannot be removed', (tester) async {
    final p = TeacherPackage.fromJson(_linked(seatsTaken: 1, offer: {
      'group_type': 'individual', 'place': 'center', 'place_address': 'حي الياسمين', 'time_mode': 'slots', 'weekly_sessions': 1,
      'time_slots': _slots, 'approval': 'auto',
    }));
    final d = PackageDraft.of(p);
    tester.view.physicalSize = const Size(1400, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(layoutHost(PackageWizardForm(
      draft: d,
      package: p,
      course: _course,
      locked: true,
      booked: 1,
      recurrenceSlot: packageRecurrencePlaceholder,
      pickTime: (_, day, {initial}) async => '21:15',
      onSave: () {},
    )));
    await tester.pump();
    expect(find.byKey(const ValueKey('package.offer.locked')), findsOneWidget);
    // the type cannot change
    await tester.tap(find.byKey(const ValueKey('package.type.group')));
    await tester.pump();
    expect(d.groupType, 'individual');
    // a booked time shows its lock and has no remove button
    expect(find.byKey(const ValueKey('package.slot.0.17:00.lock')), findsOneWidget);
    expect(find.byKey(const ValueKey('package.slot.0.17:00.remove')), findsNothing);
    // a new time is added on Tuesday
    await tester.ensureVisible(find.byKey(const ValueKey('package.slots.add.1')));
    await tester.tap(find.byKey(const ValueKey('package.slots.add.1')));
    await tester.pump();
    await tester.pump();
    expect(d.timeSlots.any((t) => t.day == 1 && t.start == '21:15'), isTrue);
    // the price and the seats stay editable, the sessions do not
    expect(tester.widget<AppNumberField>(find.byKey(const ValueKey('package.price'))).enabled, isTrue);
    expect(tester.widget<AppNumberField>(find.byKey(const ValueKey('package.sessions'))).enabled, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('no overflow: the form in its six states, locked, and the slots editor', (tester) async {
    final states = <PackageDraft Function()>[
      () => _draft(mode: 'in_person', groupType: 'group', place: 'center'),
      () => _draft(mode: 'in_person', groupType: 'group', place: 'agreed'),
      () => _draft(mode: 'in_person', groupType: 'individual', place: 'center', timeMode: 'slots', weekly: 2,
          slots: PackageTime.listFrom(_slots)),
      () => _draft(mode: 'in_person', groupType: 'individual', place: 'home', timeMode: 'agreed', weekly: 3),
      () => _draft(mode: 'live', groupType: 'individual', timeMode: 'slots', weekly: 3, slots: const [PackageTime(day: 1, start: '16:00')]),
      () => _draft(mode: 'recorded'),
    ];
    for (final make in states) {
      await expectNoLayoutErrors(tester, () => PackageWizardForm(draft: make(), course: _course, recurrenceSlot: packageRecurrencePlaceholder, onSave: () {}));
    }
    // locked, with a failed save's field marks and the profile without a centre address
    await expectNoLayoutErrors(
      tester,
      () => PackageWizardForm(
        draft: _draft(mode: 'in_person', groupType: 'individual', place: 'center', timeMode: 'slots', weekly: 2, slots: PackageTime.listFrom(_slots)),
        course: _course,
        locked: true,
        booked: 2,
        moreOpen: true,
        recurrenceSlot: packageRecurrencePlaceholder,
        errors: const {'time_slots': 'A booked time cannot be removed: it is back in the list', 'place': 'Students have joined: this no longer changes'},
        onSave: () {},
      ),
    );
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        child: PackageSlotsEditor(slots: PackageTime.listFrom([..._slots, for (var i = 0; i < 8; i++) {'day': 3, 'start': '${10 + i}:30'}]), weekly: 7, onChanged: (_) {}),
      ),
    );
  });
}
