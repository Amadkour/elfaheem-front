// QA flow F19, round 2 (fx1226/int): the kill switches and the policy defaults as the screens draw them.
//
//   * home visits off: the REAL server views of a home package (test/fixtures/flows/f19_views.json, written by the
//     back's tests/alfaheem_flows/flow_F19.py with F19_DUMP=…) for a new student, a visitor, a student holding a seat
//     and a student the teacher accepted before the switch. The server says `offer.bookable: false,
//     bookable_reason: home_visits_off` to the first two: the course page's card must not offer a button the server
//     refuses with 403 feature_disabled; the two others keep their way to pay
//   * the seat policy page (More › Settings › طريقة قبول الطلاب) for a teacher who never set a policy: the server
//     answers "approve" for every unset mode, `explicit: []`; a tap on «موافقتي» for the centre must store it (it is
//     what prefills a new centre package's approval switch, D-2938)
//   * the package form's approval switch, prefilled from the policy, saved explicitly; hidden while
//     `courses.seat_requests` is off
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppButton;
import 'package:flutter_education_app/features/courses/course_space/course_packages_section.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart' show SeatsApi, kSeatRequestsFeature;
import 'package:flutter_education_app/features/courses/seats/seat_policy_page.dart';
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart' show PackageDraft;
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

Map<String, dynamic> _views() =>
    jsonDecode(File('test/fixtures/flows/f19_views.json').readAsStringSync()) as Map<String, dynamic>;

BkPackage _view(String name) => BkPackage.fromJson(_views()[name] as Map<String, dynamic>);

Future<void> _pumpCard(WidgetTester t, BkPackage p) => t.pumpWidget(layoutHost(
    SingleChildScrollView(child: CoursePackageCard(package: p.package, booking: p, onBook: () {})),
    scale: 1));

/// The key of the card's enabled button, if any (null = none drawn, or drawn disabled).
String? _enabledButton(WidgetTester t, int id) {
  for (final k in ['book', 'ask', 'pay', 'hold', 'open']) {
    final f = find.byKey(ValueKey('course.package.$k.$id'));
    if (f.evaluate().isEmpty) continue;
    final w = f.evaluate().first.widget;
    if (w is AppButton && w.onPressed != null) return k;
  }
  return null;
}

class _FakeSeats extends SeatsApi {
  _FakeSeats(this.answer);

  Map<String, String> answer;
  final puts = <MapEntry<String, String>>[];

  @override
  Future<Map<String, String>> policy() async => answer;

  @override
  Future<Map<String, String>> setPolicy(String mode, String value) async {
    puts.add(MapEntry(mode, value));
    return answer = {...answer, mode: value};
  }
}

void main() {
  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
  });
  tearDown(() => AppConfig.disableList = []);

  group('home visits off (server views)', () {
    testWidgets('a new student and a visitor get no enabled booking button on the home package', (t) async {
      for (final name in ['home_off_new_student_list', 'home_off_visitor_list']) {
        final p = _view(name);
        expect(p.package.offer.bookable, isFalse, reason: '$name: the server says it cannot be booked');
        await _pumpCard(t, p);
        expect(_enabledButton(t, p.id), isNull,
            reason: '$name: the card offers «اطلب الحجز» although the server answers 403 feature_disabled '
                '(CoursePackageCard ignores offer.bookable / bookable_reason)');
      }
    });

    testWidgets('a student holding a seat or accepted before the switch keeps the way to pay', (t) async {
      for (final name in ['home_off_holder', 'home_off_accepted']) {
        final p = _view(name);
        await _pumpCard(t, p);
        expect(_enabledButton(t, p.id), isNotNull, reason: name);
      }
    });

    testWidgets('the home package cards: no overflow', (t) async {
      for (final name in ['home_off_new_student_list', 'home_off_holder']) {
        final p = _view(name);
        await expectNoLayoutErrors(t, () => SingleChildScrollView(child: CoursePackageCard(package: p.package, booking: p, onBook: () {})));
      }
    });
  });

  group('seat policy page (D-2938 default of the approval switch)', () {
    testWidgets('a fresh teacher taps «approve» for the centre: the choice is stored', (t) async {
      final api = _FakeSeats({'in_person': 'approve', 'home': 'approve', 'online': 'approve'});
      await t.pumpWidget(layoutHost(SeatPolicyPage(api: api), scale: 1, scaffold: false));
      await t.pump(const Duration(milliseconds: 200));
      final choice = find.byKey(const ValueKey('seat_policy.in_person.choice'));
      expect(choice, findsOneWidget);
      await t.tap(find.descendant(of: choice, matching: find.text('bkr_policy_approve'.tr)).first);
      await t.pump(const Duration(milliseconds: 200));
      expect(api.puts, isNotEmpty,
          reason: 'the page shows an unset mode as approve and skips a tap on the value shown, so the centre stays '
              'unset and a new centre package is prefilled OFF (auto)');
    });
  });

  group('package form approval', () {
    PackageDraft centre() => PackageDraft(courseId: 1, mode: 'in_person', place: 'center', groupType: 'group', title: 'x');

    test('centre policy approve: switch ON and sent explicitly', () {
      final d = centre()..approvalPolicy = SeatsApi.explicitPolicyOf({
        'policy': {'in_person': 'approve', 'home': 'approve', 'online': 'approve'},
        'explicit': ['in_person'],
      });
      expect(d.approvalShown, isTrue);
      expect(d.effectiveApproval, 'approve');
      expect(d.toLinkedJson()['approval'], 'approve');
    });

    test('seat requests off: the switch is hidden; agreed times still force approve', () {
      AppConfig.disableList = [kSeatRequestsFeature];
      expect(centre().approvalShown, isFalse);
      final ind = PackageDraft(courseId: 1, mode: 'live', groupType: 'individual', timeMode: 'agreed', title: 'x');
      expect(ind.approvalShown, isTrue);
      expect(ind.toLinkedJson()['approval'], 'approve');
    });
  });
}
