// QA flow F10 (Alfaheem): seats full, the waiting list and a full slots package, as the student's course page and
// package page draw them. Plain values shaped like the server's package_view (tests/alfaheem_flows/flow_F10.py).
// Expected by the flow: a full package without a waiting list stays on the course page as «مكتملة» with View only;
// with a waiting list the button reads «قائمة الانتظار»; a waitlisted student sees his number; an offered seat asks
// for the payment; a slots package with no free time reads full.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/courses/course_space/course_packages_section.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart' show PackageView;
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';
import '../ui/teachers_models_test.dart' show packageJson;

TeacherPackage pkg(int id, {String overbook = 'none', bool full = true, int? left = 0, Map<String, dynamic>? mine, Map<String, dynamic>? offer}) =>
    TeacherPackage.fromJson({
      ...packageJson(overbook: overbook, max: 2, seatsTaken: 2),
      'id': id,
      'title': 'مجموعة الرياضيات $id',
      'course_id': 4,
      'mode': 'live',
      'needs_approval': false,
      'state': full ? 'full' : 'open',
      'full': full,
      'seats_left': left,
      'review_status': 'approved',
      'status': 'published',
      'final_price': 200,
      'currency': 'SAR',
      'my_enrollment': ?mine,
      'offer': ?offer,
    });

const slotsOffer = {
  'group_type': 'individual', 'place': null, 'place_address': null, 'place_address_hidden': false, 'area': null,
  'time_mode': 'slots', 'weekly_sessions': 2,
  'time_slots': [
    {'day': 0, 'start': '16:00', 'taken': true},
    {'day': 2, 'start': '16:00', 'taken': true},
  ],
  'slots_free': 0, 'approval': 'auto', 'tz': 'Asia/Riyadh',
};

void main() {
  // the product's words (pkb_ keys, F10): the cards and the package page read them
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  AppDigits.configure('latin');
  setUp(() => AppConfig.lang = 'en');

  test('F10: a full package without a waiting list is still shown to a student (View only)', () {
    expect(CoursePackagesView.shown(pkg(1)), isTrue, reason: 'expected «مكتملة» with View; the course page hides it');
    expect(CoursePackagesView.shown(pkg(2, overbook: 'waitlist')), isTrue);
    expect(CoursePackagesView.shown(pkg(3, left: 4, offer: slotsOffer)), isTrue, reason: 'a slots package with no free time');
  });

  final list = CoursePackagesList(sellsByPackage: true, items: [
    pkg(1),
    pkg(2, overbook: 'waitlist'),
    pkg(3, overbook: 'waitlist', mine: {'status': 'waitlisted', 'position': 1}),
    pkg(4, overbook: 'waitlist', mine: {'status': 'offered', 'hold_until': '2026-12-26T12:00:00', 'expires_at': '2026-12-26T12:00:00'}),
    pkg(5, left: 4, offer: slotsOffer),
  ]);

  testWidgets('F10: the course page cards; no overflow', (t) async {
    await expectNoLayoutErrors(t, () => SingleChildScrollView(child: CoursePackagesView(list: list, onBook: (_) {})));
    AppConfig.lang = 'en';
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: CoursePackagesView(list: list, onBook: (_) {})), scale: 1));
    expect(find.text('Waiting list'), findsOneWidget, reason: 'full + waitlist: join the queue');
    expect(find.byKey(const ValueKey('course.package.open.3')), findsOneWidget, reason: 'waitlisted: View');
    expect(find.byKey(const ValueKey('course.package.hold.4')), findsOneWidget, reason: 'offered: finish paying');
    expect(find.textContaining('seats left'), findsNothing, reason: 'a full package never reads "4 seats left"');
    expect(find.byKey(const ValueKey('course.package.1')), findsOneWidget, reason: 'full, no waitlist: shown as Full');
    expect(find.byKey(const ValueKey('course.package.5')), findsOneWidget, reason: 'slots full: shown as Full');
  });

  testWidgets('F10: the package page tells a waitlisted student his number; no overflow', (t) async {
    final w = pkg(3, overbook: 'waitlist', mine: {'status': 'waitlisted', 'position': 1});
    await expectNoLayoutErrors(t, () => PackageView(package: w, onJoin: () {}, onLeave: () {}), scaffold: false);
    AppConfig.lang = 'en';
    await t.pumpWidget(layoutHost(PackageView(package: w, onJoin: () {}, onLeave: () {}), scale: 1, scaffold: false));
    expect(find.textContaining('number 1'), findsOneWidget);
    expect(find.byKey(const ValueKey('package.leave')), findsOneWidget);
  });
}
