// QA flow F17 round 2 (fx1226/int): what a guest from the landing reads on the course page, from the REAL visitor
// payload of GET /api/v1/courses/{id}/packages (back tests/alfaheem_flows/flow_F17.py, F17_DUMP=…, after section 15):
// a free trial that is full, a group at the centre (300, auto), an individual «by agreement» (450, approval forced)
// and an individual slots package that is full (500). Checks: the header price skips the full free trial, each card's
// one button, the package intent that the card's booking leaves behind, every screen size, ar / en, text scale 1.3.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/routing/pending_intent.dart';
import 'package:flutter_education_app/features/courses/course_space/course_packages_section.dart';
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart' show packagePriceLabel;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/layout_harness.dart';

BkCoursePackages _read() =>
    BkCoursePackages.fromJson(jsonDecode(File('test/alfaheem_flows/f17_visitor_packages.json').readAsStringSync()));

void main() {
  setUp(() {
    AppConfig.lang = 'ar';
    SharedPreferences.setMockInitialValues({});
  });

  test('the visitor payload: four packages, two full, booking open', () {
    final l = _read();
    expect(l.list.sellsByPackage, isTrue);
    expect(l.list.bookingState, 'open');
    final byTitle = {for (final p in l.list.items) p.title: p};
    expect(byTitle['تجربة مجانية']!.state, 'full');
    expect(byTitle['مجموعة المركز']!.state, 'open');
    expect(byTitle['خصوصي بالاتفاق']!.state, 'open');
    expect(byTitle['خصوصي أونلاين']!.state, 'full');
    expect(l.list.items.every((p) => p.myEnrollment == null), isTrue, reason: 'a visitor has no booking');
    expect(l.byId[byTitle['خصوصي بالاتفاق']!.id]!.approves, isTrue, reason: 'agreed times always ask the teacher');
  });

  test('the course page header price skips the full free trial (the explorer card reads «free», see the report)', () {
    final l = _read();
    expect(l.cheapestOpen?.title, 'مجموعة المركز');
    expect(l.cheapestOpen?.finalPrice, 300);
    // the keys stand for the texts here (no translation.json): «من {price}», never «مجاني · ومن {price}»
    expect(l.headerPrice, 'pkb_from'.tr.replaceAll('{price}', packagePriceLabel(300, 'SAR')));
    expect(l.headerPrice, isNot(contains('pkb_free_and_from'.tr)));
  });

  testWidgets('each card has its one button: View on a full one, Book on the group, Ask on the agreed one', (tester) async {
    final l = _read();
    final ids = {for (final p in l.list.items) p.title: p.id};
    final booked = <int>[];
    await tester.pumpWidget(layoutHost(SingleChildScrollView(
        child: CoursePackagesView(list: l.list, offers: l.byId, onBook: (p) => booked.add(p.id)))));
    await tester.pump();
    expect(find.byKey(ValueKey('course.package.book.${ids['مجموعة المركز']}')), findsOneWidget);
    expect(find.byKey(ValueKey('course.package.ask.${ids['خصوصي بالاتفاق']}')), findsOneWidget);
    expect(find.byKey(ValueKey('course.package.ask.${ids['تجربة مجانية']}')), findsNothing);
    for (final w in ['مع مجموعة', 'فردي مع المعلم']) {
      expect(find.textContaining(w), findsNothing, reason: 'platform booking «$w» on a course sold by package');
    }
    final book = find.byKey(ValueKey('course.package.book.${ids['مجموعة المركز']}'));
    await tester.ensureVisible(book);
    await tester.tap(book);
    await tester.pump();
    expect(booked, [ids['مجموعة المركز']]);
  });

  test('the guest guard keeps «book this package» for the course the card belongs to', () async {
    final l = _read();
    final g = l.list.items.firstWhere((p) => p.title == 'مجموعة المركز');
    expect(g.courseId, isNotNull, reason: 'without course_id the guard saves no intent: a blank home after sign-in');
    final intent = PendingIntent.forPackage('${g.courseId}', g.id);
    expect(GuestGuard.registerRoleFor(intent), 'student');
    await PendingIntent.save(intent);
    final got = await PendingIntent.take();
    expect(got?.id, '${g.courseId}');
    expect(PendingIntent.takeResumedPackage('${g.courseId}'), g.id);
    expect(PendingIntent.takeResumedPackage('${g.courseId}'), isNull, reason: 'once');
  });

  testWidgets('no overflow', (tester) async {
    await expectNoLayoutErrors(tester, () {
      final l = _read();
      return SingleChildScrollView(child: CoursePackagesView(list: l.list, offers: l.byId, onBook: (_) {}));
    });
  });
}
