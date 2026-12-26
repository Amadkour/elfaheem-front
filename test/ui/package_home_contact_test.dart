// A home package's address (D-2480): the teacher's roster shows it (or says it is missing), a centre row has none.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/course_setup.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart' show SeatContact;
import 'package:flutter_education_app/features/teachers/package_address_box.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart' show PackageRosterList;
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart' show PackageView;
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';
import 'teachers_models_test.dart' show packageJson;

Map<String, dynamic> _row(int id, {Map<String, dynamic>? contact}) => {
      'id': id,
      'student': {'user_id': id, 'name': 'Student $id'},
      'status': 'active',
      if (contact != null) 'contact': contact,
    };

const _contact = {'name': 'Student 1', 'phone': '+201000000000', 'address': '12 Nile St', 'landmark': 'Blue gate', 'area_id': 5};

void main() {
  setUp(() {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    AppConfig.lang = 'en';
  });

  test('the roster answer\'s place and the row\'s contact are parsed', () {
    final rows = packageRosterFromJson({
      'mode': 'in_person',
      'place': 'home',
      'items': [_row(1, contact: _contact), _row(2)],
    });
    expect(rows.map((r) => r.place), ['home', 'home']);
    expect(rows[0].contact?.address, '12 Nile St');
    expect(rows[0].contact?.landmark, 'Blue gate');
    expect(rows[1].contact, isNull);
    // an older answer (a bare list) has neither
    final old = packageRosterFromJson([_row(3)]);
    expect((old.single.place, old.single.contact), (null, null));
  });

  testWidgets('a home row opens its address card; a missing address says so; a centre row shows neither', (t) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 1200);
    addTearDown(t.view.reset);
    Future<void> pump(Object? raw) async {
      await t.pumpWidget(layoutHost(PackageRosterList(load: () async => packageRosterFromJson(raw)), scale: 1, scaffold: false));
      await t.pump(const Duration(milliseconds: 300));
    }

    await pump({'place': 'home', 'items': [_row(1, contact: _contact), _row(2)]});
    expect(find.byKey(const ValueKey('roster.2.no_address')), findsOneWidget);
    expect(find.byKey(const ValueKey('roster.1.no_address')), findsNothing);
    expect(find.byKey(const ValueKey('seat_contact.card')), findsNothing);
    await t.tap(find.byKey(const ValueKey('roster.1.address')));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('seat_contact.card')), findsOneWidget);
    expect(find.textContaining('12 Nile St'), findsOneWidget);

    await pump({'place': 'center', 'items': [_row(3)]});
    expect(find.byKey(const ValueKey('roster.3.no_address')), findsNothing);
    expect(find.byKey(const ValueKey('roster.3.address')), findsNothing);
  });

  testWidgets('the roster lays out with an open address card, ar and en', (t) async {
    for (final lang in ['ar', 'en']) {
      AppConfig.lang = lang;
      t.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(320, 900);
      addTearDown(t.view.reset);
      await t.pumpWidget(layoutHost(
          PackageRosterList(load: () async => packageRosterFromJson({'place': 'home', 'items': [_row(1, contact: _contact), _row(2)]})),
          scale: 1.3,
          scaffold: false));
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.byKey(const ValueKey('roster.1.address')));
      await t.pump(const Duration(milliseconds: 300));
      expect(t.takeException(), isNull, reason: lang);
    }
  });

  // ── the student's side ─────────────────────────────────────────────────────

  TeacherPackage home({Map<String, dynamic>? mine, bool needs = true}) => TeacherPackage.fromJson({
        ...packageJson(),
        'course_id': 4,
        'course': {'id': 4, 'name_ar': 'دورة', 'name_en': 'Course'},
        'mode': 'in_person',
        'place': 'home',
        'needs_contact': needs,
        'schedule': null,
        'review_status': 'approved',
        'status': 'published',
        'my_enrollment': ?mine,
      });

  test('needs_contact and my_enrollment.contact are parsed; an older server says it by the place', () {
    final p = home(mine: {'status': 'active', 'contact': _contact});
    expect((p.needsContact, p.asksAddress), (true, true));
    expect(p.myEnrollment?.contact?.address, '12 Nile St');
    final old = home(needs: false);
    expect((old.needsContact, old.asksAddress), (false, true), reason: 'home place alone');
    final centre = TeacherPackage.fromJson({...packageJson(), 'course_id': 4, 'mode': 'in_person', 'place': 'center'});
    expect(centre.asksAddress, isFalse);
  });

  test('the booking body carries the contact only when there is one', () {
    expect(const SeatContact(name: 'A', phone: '1', address: 'B', areaId: 5).toJson()['area_id'], 5);
  });

  testWidgets('the address box asks for an address, or shows the one given; it lays out ar / en at 320', (t) async {
    for (final lang in ['ar', 'en']) {
      AppConfig.lang = lang;
      for (final c in [null, SeatContact.fromJson(_contact)]) {
        t.view
          ..devicePixelRatio = 1
          ..physicalSize = const Size(320, 700);
        addTearDown(t.view.reset);
        var edits = 0;
        await t.pumpWidget(layoutHost(PackageAddressBox(contact: c, onEdit: () => edits++), scale: 1.3));
        await t.pump(const Duration(milliseconds: 200));
        expect(t.takeException(), isNull, reason: lang);
        expect(find.text(c == null ? 'ip_add_address'.tr : '12 Nile St'), findsOneWidget);
        // the button names its action: add while missing, change afterwards (never the form's title)
        expect(find.text((c == null ? 'tp28_address_add' : 'tp28_address_change').tr), findsOneWidget);
        expect(find.text('ip_address_step'.tr), findsNothing);
        await t.tap(find.byKey(const ValueKey('package.address.edit')));
        expect(edits, 1);
      }
    }
  });

  testWidgets('the package page shows "my address" only on a home package I hold', (t) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 2400);
    addTearDown(t.view.reset);
    Future<void> show(TeacherPackage p) async {
      await t.pumpWidget(layoutHost(PackageView(package: p, onJoin: () {}, onAddress: () {}), scale: 1, scaffold: false));
      await t.pump(const Duration(milliseconds: 300));
      expect(t.takeException(), isNull);
    }

    await show(home());
    expect(find.byKey(const ValueKey('package.address')), findsNothing, reason: 'not booked yet: the form asks at booking');
    await show(home(mine: {'status': 'active'}));
    expect(find.byKey(const ValueKey('package.address')), findsOneWidget);
    expect(find.text('ip_add_address'.tr), findsOneWidget, reason: 'booked before the address was asked');
    await show(home(mine: {'status': 'active', 'contact': _contact}));
    expect(find.textContaining('12 Nile St'), findsOneWidget);
    expect(find.textContaining('At the student\'s home'), findsWidgets, reason: 'the student wording');
  });

  test('the course badge names only the places that exist', () {
    CourseSetup s(String mode, String? place) => CourseSetup.fromJson({'delivery_mode': mode, if (place != null) 'in_person_place': place});
    expect(s('online', 'home').placeBits, isEmpty);
    expect(s('in_person', null).placeBits, ['At the centre']);
    expect(s('in_person', 'center').placeBits, ['At the centre']);
    expect(s('in_person', 'home').placeBits, ['At home']);
    expect(s('both', 'both').placeBits, ['At the centre', 'At home']);
  });
}
