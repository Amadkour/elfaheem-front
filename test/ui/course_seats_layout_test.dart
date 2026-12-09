// Seats by request (server 0227, lib/features/courses/seats/): the course form's block, the student's sheet in its
// three states, the teacher's rows and seats, the teacher profile's place fields. Each at 320 and 1400 px, Arabic and
// English, text scale 1.3. Plus the plain logic: the modes of a delivery choice, the parsers, the form's body.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/features/courses/course_setup.dart';
import 'package:flutter_education_app/features/courses/seats/seat_inbox.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart';
import 'package:flutter_education_app/features/courses/seats/seat_plan_section.dart';
import 'package:flutter_education_app/features/courses/seats/seat_request_sheet.dart';
import 'package:flutter_education_app/features/courses/teacher/course_form_provider.dart';
import 'package:flutter_education_app/features/teachers/teacher_in_person_fields.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _longAr = 'دورة الرياضيات المتقدمة للصف الثالث الثانوي مع مراجعة شاملة وتدريبات أسبوعية';
const _longName = 'عبد الرحمن محمد عبد العزيز الشريف الحسيني';

SeatPlan _plan({SeatRequest? mine, bool inPersonFull = false}) => SeatPlan(
      enabled: true,
      place: 'مدينة نصر، القاهرة، بجوار محطة المترو الرئيسية',
      myRequest: mine,
      modes: [
        const SeatMode(mode: 'online'),
        SeatMode(mode: 'in_person', capacity: 12, full: inPersonFull),
      ],
    );

SeatRequest _req(String status, {String mode = 'in_person', String? address, String? reason}) => SeatRequest(
      id: 7,
      courseId: 3,
      mode: mode,
      status: status,
      note: 'أفضّل الحضور يومي السبت والثلاثاء بعد صلاة العصر إن أمكن ذلك',
      reason: reason,
      address: address,
      createdAt: DateTime.utc(2026, 12, 9, 10),
      studentId: 5,
      studentName: _longName,
      courseNameAr: _longAr,
      courseNameEn: 'Advanced mathematics for the third secondary grade with weekly practice',
    );

Widget _sheet(SeatPlan plan, {String? mode}) => SingleChildScrollView(
      child: SeatRequestBody(
        courseTitle: _longAr,
        plan: plan,
        mode: mode,
        note: TextEditingController(),
        onMode: (_) {},
        onSend: () {},
        onCancel: () {},
        onContinue: () {},
      ),
    );

void main() {
  setUpAll(() {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  });
  setUp(() {
    AppConfig.lang = 'ar';
    AppConfig.disableList = [];
  });

  group('layout', () {
    for (final mode in ['online', 'in_person', 'both']) {
      testWidgets('course form block, $mode', (t) => expectNoLayoutErrors(
          t,
          () => SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: CourseSeatPlanSection(
                  deliveryMode: mode,
                  byRequest: true,
                  onByRequest: (_) {},
                  capacityOnline: null,
                  capacityInPerson: mode == 'online' ? null : 100000,
                  onCapacity: (_, _) {},
                  inPersonMissing: true,
                ),
              )));
    }

    testWidgets('course form block, switched off', (t) => expectNoLayoutErrors(
        t,
        () => CourseSeatPlanSection(
            deliveryMode: 'both', byRequest: false, onByRequest: (_) {}, capacityOnline: null, capacityInPerson: null, onCapacity: (_, _) {})));

    testWidgets('student sheet: ask', (t) => expectNoLayoutErrors(t, () => _sheet(_plan(inPersonFull: true), mode: 'online')));
    testWidgets('student sheet: ask again after a decline',
        (t) => expectNoLayoutErrors(t, () => _sheet(_plan(mine: _req('declined', reason: 'المجموعة مخصصة لطلاب الصف الثالث الثانوي فقط')))));
    testWidgets('student sheet: waiting', (t) => expectNoLayoutErrors(t, () => _sheet(_plan(mine: _req('pending')))));
    testWidgets('student sheet: accepted with the address',
        (t) => expectNoLayoutErrors(t, () => _sheet(_plan(mine: _req('accepted', address: '12 شارع عباس العقاد، الدور الثالث، شقة 5، مدينة نصر')))));

    testWidgets('inbox rows and seats', (t) => expectNoLayoutErrors(
        t,
        () => SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const SeatCourseSeats(
                    course: SeatCourse(id: 3, nameAr: _longAr, nameEn: 'Advanced mathematics for the third secondary grade', modes: [
                  SeatMode(mode: 'online', accepted: 14, pending: 3),
                  SeatMode(mode: 'in_person', capacity: 12, accepted: 12, left: 0, full: true, pending: 11),
                ])),
                const SeatCourseSeats(
                    course: SeatCourse(id: 4, nameAr: 'نحو', nameEn: 'Grammar', modes: [SeatMode(mode: 'in_person', capacity: 30, accepted: 7, left: 23, pending: 2)])),
                SeatRequestRow(request: _req('pending'), onAccept: () {}, onDecline: () {}, onRelease: () {}, now: DateTime.utc(2026, 12, 9, 13)),
                SeatRequestRow(request: _req('pending', mode: 'online'), busy: true, onAccept: () {}, onDecline: () {}, onRelease: () {}),
                SeatRequestRow(request: _req('accepted'), onAccept: () {}, onDecline: () {}, onRelease: () {}),
              ]),
            )));

    testWidgets('decline reason', (t) => expectNoLayoutErrors(
        t, () => SingleChildScrollView(child: SeatReasonBody(title: 'seat_decline_title'.tr, confirmLabel: 'seat_decline'.tr, studentName: _longName))));

    testWidgets('teacher profile place fields', (t) => expectNoLayoutErrors(
        t,
        () => SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: TeacherInPersonFields(place: TextEditingController(text: 'مدينة نصر، القاهرة'), address: TextEditingController()),
            )));
  });

  group('logic', () {
    test('the modes of a delivery choice', () {
      expect(seatModesOf('online'), ['online']);
      expect(seatModesOf('in_person'), ['in_person']);
      expect(seatModesOf('both'), ['online', 'in_person']);
      expect(seatModesOf('anything'), ['online']);
    });

    test('the plan and the inbox parse the server payloads', () {
      final plan = SeatPlan.fromJson({
        'enabled': true,
        'place': 'Nasr City',
        'enrolled': false,
        'modes': [
          {'mode': 'online', 'capacity': null, 'full': false},
          {'mode': 'in_person', 'capacity': 3, 'full': true},
        ],
        'my_request': {'id': 9, 'course_id': 2, 'mode': 'in_person', 'status': 'accepted', 'address': '7 Tahrir Sq', 'created_at': '2026-12-09T10:00:00'},
      });
      expect(plan.enabled, isTrue);
      expect(plan.modes.map((m) => m.full), [false, true]);
      expect(plan.modes.first.capacity, isNull);
      expect(plan.myRequest!.accepted, isTrue);
      expect(plan.myRequest!.address, '7 Tahrir Sq');
      expect(plan.myRequest!.createdAt, DateTime.utc(2026, 12, 9, 10));
      expect(const SeatPlan().enabled, isFalse);

      final box = SeatInbox.fromJson({
        'pending': 2,
        'total': 1,
        'courses': [
          {
            'id': 2,
            'name_ar': 'جبر',
            'name_en': 'Algebra',
            'modes': [
              {'mode': 'in_person', 'capacity': 3, 'full': false, 'accepted': 1, 'left': 2, 'pending': 2}
            ]
          }
        ],
        'items': [
          {'id': 9, 'course_id': 2, 'mode': 'in_person', 'status': 'pending', 'note': ' hi ', 'student': {'id': 5, 'name': 'Sara'}, 'course_name_en': 'Algebra'}
        ],
      });
      expect(box.pending, 2);
      expect(box.courses.single.modes.single.left, 2);
      expect(box.items.single.studentName, 'Sara');
      expect(box.items.single.note, 'hi');
      expect(box.items.single.pending, isTrue);
    });

    test('the course payload carries the plan; old payloads have none', () {
      final s = CourseSetup.fromJson({'delivery_mode': 'both', 'join_by_request': true, 'capacity_online': null, 'capacity_in_person': 20});
      expect((s.joinByRequest, s.capacityOnline, s.capacityInPerson), (true, null, 20));
      final old = CourseSetup.fromJson({'delivery_mode': 'online'});
      expect((old.joinByRequest, old.capacityOnline, old.capacityInPerson), (false, null, null));
    });

    test('the form sends the plan only when it is switched on (create) or touched (update)', () {
      final p = CourseFormProvider();
      expect(p.setupBodyForTest().containsKey('join_by_request'), isFalse);
      expect(p.setupBodyForTest(update: true).containsKey('join_by_request'), isFalse, reason: 'an untouched edit keeps the stored plan');
      p.setDeliveryMode('both');
      p.setJoinByRequest(true);
      expect(p.seatsInPersonMissing, isTrue);
      p.setSeatCapacity('in_person', 12);
      p.setSeatCapacity('online', 40);
      expect(p.seatsInPersonMissing, isFalse);
      final body = p.setupBodyForTest(update: true);
      expect((body['join_by_request'], body['capacity_online'], body['capacity_in_person']), (true, 40, 12));
      p.setDeliveryMode('online'); // the in-person number is not sent for a remote-only course
      expect(p.setupBodyForTest()['capacity_in_person'], isNull);
      expect(p.seatsInPersonMissing, isFalse);

      AppConfig.disableList = [kSeatRequestsFeature];
      expect(p.setupBodyForTest(update: true).containsKey('join_by_request'), isFalse, reason: 'kill switch off: as before');
      expect(p.seatsInPersonMissing, isFalse);
    });

    test('the teacher profile sends the place fields only while the feature is on', () {
      final p = TeacherProfile.fromJson({'user_id': 1, 'delivery': ['online', 'offline'], 'inperson_place': 'Nasr City', 'inperson_address': '12 Abbas St'});
      expect((p.inpersonPlace, p.inpersonAddress), ('Nasr City', '12 Abbas St'));
      final d = TeacherProfileDraft.of(p);
      expect(d.toJson()['inperson_place'], 'Nasr City');
      expect(d.toJson()['inperson_address'], '12 Abbas St');
      AppConfig.disableList = [kSeatRequestsFeature];
      expect(d.toJson().containsKey('inperson_place'), isFalse);
    });

    test('every new error code has a text in both languages', () {
      ApiException e(String code, [Map<String, dynamic> extra = const {}]) => ApiException(
          message: 'server', statusCode: 409, code: code, body: {'detail': {'code': code, 'message': 'server', ...extra}});
      for (final lang in ['ar', 'en']) {
        AppConfig.lang = lang;
        for (final code in [
          'seat_mode_full',
          'seat_request_required',
          'seat_request_exists',
          'seat_request_closed',
          'seat_request_not_found',
          'seat_requests_off',
          'seat_mode_not_offered',
          'capacity_below_accepted',
          'capacity_in_person_required',
          'capacity_invalid',
          'seat_already_enrolled',
        ]) {
          expect(apiErrorText(e(code, {'mode': 'in_person', 'accepted': 3})), isNot('server'), reason: '$code / $lang');
        }
      }
      AppConfig.lang = 'en';
      expect(apiErrorText(e('capacity_below_accepted', {'accepted': 3})), contains('3'));
      expect(apiErrorText(e('seat_mode_full', {'mode': 'online'})), contains('remote'));
    });
  });
}
