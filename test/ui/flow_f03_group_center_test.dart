// QA flow F03 (fx1226): a group package at the centre that the teacher approves first, read from the REAL server
// payloads of the back flow script (tests/alfaheem_flows/flow_F03.py, F03_DUMP=<dir>): the student's view before
// booking, after asking, after the teacher's yes, and the teacher's desk at that moment. Checks what each screen
// decides from them (card button, booking sheet steps, status block, the exact address, the desk's numbers) and that
// the card, the status block and the desk draw without overflow on every screen size, ar / en, text scale 1.3.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/course_space/course_packages_section.dart';
import 'package:flutter_education_app/features/courses/packages_desk/course_packages_desk.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart';
import 'package:flutter_education_app/features/teachers/booking/package_booking_sheet.dart';
import 'package:flutter_education_app/features/teachers/booking/package_booking_status.dart';
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _addr = 'حي النسيم، شارع الأمير سلطان، مركز التميّز — الدور الثاني';

Map<String, dynamic> _fixture(String name) =>
    jsonDecode(File('test/fixtures/flows/f03/f03_$name.json').readAsStringSync()) as Map<String, dynamic>;

BkPackage _view(String name) => BkPackage.fromJson(_fixture(name));

BkCoursePackages _list(String name) =>
    BkCoursePackages.fromJson({'sells_by_package': true, 'course_closed': false, 'booking_state': 'open', 'items': [_fixture(name)]});

void main() {
  setUp(() => AppConfig.lang = 'ar');

  group('F03 the student', () {
    test('before booking: ask with my details, the address hidden', () {
      final p = _view('none');
      expect(p.approves, isTrue);
      expect(packageRequestState(p.package), PackageRequestState.ask);
      expect(bkStepsFor(p), [BkStep.details, BkStep.confirm], reason: 'a group at the centre: no times, name + phone');
      expect(p.offer?.place, 'center');
      expect(p.offer?.placeAddress, isNull);
      expect(p.offer?.placeAddressHidden, isTrue);
      expect(bkStatusShows(p), isFalse);
    });

    test('asked: waiting, still hidden, my contact kept', () {
      final p = _view('requested');
      expect(packageRequestState(p.package), PackageRequestState.waiting);
      expect(p.package.myEnrollment?.contact?.phone, '+966 55 123 4567');
      expect(p.offer?.placeAddress, isNull);
      expect(bkStatusShows(p), isTrue);
    });

    test('accepted: pay only, the exact address now visible', () {
      final p = _view('approved');
      expect(packageRequestState(p.package), PackageRequestState.approved);
      expect(bkStepsFor(p), [BkStep.confirm], reason: 'the details went with the request: one tap to pay');
      expect(p.offer?.placeAddress, _addr);
      expect(p.offer?.placeAddressHidden, isFalse);
      expect(p.mine?.declineReason, isNull);
      expect(p.mine?.byParent, isFalse);
    });

    testWidgets('the course card and the status block in each state: no overflow', (t) async {
      for (final s in ['none', 'requested', 'approved']) {
        final l = _list(s);
        await expectNoLayoutErrors(
            t,
            () => SingleChildScrollView(
                  child: Column(children: [
                    CoursePackagesView(list: l.list, offers: l.byId, onBook: (_) {}),
                    PackageBookingStatus(package: _view(s)),
                  ]),
                ));
      }
    });

    testWidgets('accepted: the status block shows the address, not «after acceptance»', (t) async {
      await t.pumpWidget(layoutHost(SingleChildScrollView(child: PackageBookingStatus(package: _view('approved'))), scale: 1));
      expect(find.byKey(const ValueKey('pkb.status.approved')), findsOneWidget);
      expect(find.textContaining(_addr), findsOneWidget);
      expect(find.byKey(const ValueKey('pkb.status.hidden')), findsNothing);
    });

    testWidgets('asked: the status block says the address comes after acceptance', (t) async {
      await t.pumpWidget(layoutHost(SingleChildScrollView(child: PackageBookingStatus(package: _view('requested'))), scale: 1));
      expect(find.byKey(const ValueKey('pkb.status.hidden')), findsOneWidget);
      expect(find.textContaining(_addr), findsNothing);
    });
  });

  group('F03 the teacher', () {
    test('the desk after the accept: requested 0, accepted 1, seats untouched', () {
      final d = PackagesDesk.fromJson(_fixture('desk_approved'));
      expect(d.totals.counts.requested, 0);
      expect(d.totals.counts.approved, 1);
      expect(d.totals.counts.acceptedUnpaid, 1);
      expect(d.totals.counts.active, 0);
      expect(d.totals.seatsLeft, 4);
      expect(d.packages.single.counts.approved, 1);
    });

    testWidgets('the desk block: no overflow', (t) async {
      final d = PackagesDesk.fromJson(_fixture('desk_approved'));
      await expectNoLayoutErrors(
          t,
          () => SingleChildScrollView(
              child: PackagesDeskView(desk: d, onNew: () {}, onTile: (_) {}, onEdit: (_) {}, onOpen: (_, _) {}, onPackage: (_) {})));
    });
  });
}
