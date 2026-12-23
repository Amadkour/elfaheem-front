// A home package's address (D-2480): the teacher's roster shows it (or says it is missing), a centre row has none.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart' show PackageRosterList;
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

Map<String, dynamic> _row(int id, {Map<String, dynamic>? contact}) => {
      'id': id,
      'student': {'user_id': id, 'name': 'Student $id'},
      'status': 'active',
      if (contact != null) 'contact': contact,
    };

const _contact = {'name': 'Student 1', 'phone': '+201000000000', 'address': '12 Nile St', 'landmark': 'Blue gate', 'area_id': 5};

void main() {
  setUp(() => AppConfig.lang = 'en');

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
}
