// The package offer (D-2930 family, D-2950 .. D-2954): the shared model read from `offer` (and from the legacy keys
// of an older server), the body each combination sends, the edit restoring every field, the locked package, and no
// overflow for the form in its six states and the slots editor.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_labels.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_place_fields.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_times_editor.dart';
import 'package:flutter_education_app/features/teachers/offer/package_offer.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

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
      expect(d.toLinkedJson()['max_students'], 5, reason: 'D-2937: five one-to-one students by default');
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
      // a group never meets at the student's home
      expect(packageFormErrors(d..groupType = 'group').keys, ['place']);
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

    test('the approval: the teacher\'s policy, then the place; the requests switched off', () {
      final d = _draft(mode: 'live', groupType: 'group');
      expect(d.effectiveApproval, 'auto');
      d.approvalPolicy = const {'online': 'approve'};
      expect(d.effectiveApproval, 'approve');
      d.approval = 'auto';
      expect(d.effectiveApproval, 'auto', reason: 'the teacher\'s own choice wins');
      AppConfig.setDisableList(const ['courses.seat_requests']);
      expect(_draft(mode: 'in_person', groupType: 'group', place: 'agreed').effectiveApproval, 'auto');
      expect(_draft(mode: 'in_person', groupType: 'individual', place: 'home', timeMode: 'agreed').effectiveApproval, 'approve', reason: 'agreed times always approve');
    });

    test('the centre needs its address; one-to-one needs 1..7 a week', () {
      expect(packageFormErrors(_draft(mode: 'in_person', groupType: 'group', place: 'center')..location = '').keys, ['location']);
      expect(packageFormErrors(_draft(mode: 'live', groupType: 'individual', weekly: 9)).keys, ['weekly_sessions']);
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
    expect((b['group_type'], b['time_mode'], b['weekly_sessions'], b['approval'], (b['time_slots'] as List).length), ('individual', 'slots', 3, 'approve', 4));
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
      pickTime: (_, day) async => '21:15',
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
