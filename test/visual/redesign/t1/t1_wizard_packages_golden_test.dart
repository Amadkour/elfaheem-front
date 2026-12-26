// VISUAL review renders of the course wizard's courses -> packages flow (a new personal course sold by package):
// "what I teach", "how I teach", the packages step and the review, Saudi catalog. Not a CI suite.
//
//   flutter test test/visual/redesign/t1/t1_wizard_packages_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/courses/course_setup_views.dart' show CourseSubjectField;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/redesign/t1_wizard_fakes.dart';
import '../kit_golden_harness.dart';

Future<void> _f(WidgetTester t, [int n = 5]) async {
  for (var k = 0; k < n; k++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester t, String key) async {
  final b = find.byKey(ValueKey(key));
  await t.ensureVisible(b);
  await t.pump(const Duration(milliseconds: 100));
  await t.tap(b);
  await _f(t);
}

Map<String, dynamic> _course() => {
      'id': 77,
      'name_ar': 'رياضيات',
      'name_en': 'Mathematics',
      'type': 'live',
      'fees': 0.0,
      'price': 0.0,
      'currency': 'SAR',
      'students_count': 0,
      'is_published': false,
      'sells_by_package': true,
      'delivery_mode': 'online',
      'country_code': 'SA',
      'program_kind': 'subject',
      'subject': {'id': 22, 'name_ar': 'رياضيات', 'name_en': 'Mathematics'},
      'targets': [
        {'stage_id': 11, 'stage_ar': 'الثانوية', 'stage_en': 'Secondary', 'grade_id': null},
      ],
    };

void main() {
  late StorageService storage;
  late MyAuthProvider auth;
  setUp(() async {
    storage = await kitGoldenSetUp();
    AppConfig.disableList = [];
    await storage.saveUser({'id': 7, 'name': 'أ. فهد العتيبي', 'gmail': 'teacher@example.test', 'role': 'teacher'});
    auth = MyAuthProvider(storage: storage)..loadCachedUser();
  });

  Future<void> render(WidgetTester tester, String name, Future<void> Function(WidgetTester) act, {List<Map<String, dynamic>> packages = const []}) async {
    final sa = jsonDecode(File('test/fixtures/wizard/edu_catalog_sa.json').readAsStringSync());
    await t1WizardSetUp(t1WizardApi(extra: {
      'GET /api/v1/edu/countries': (_) => [
            {'code': 'SA', 'name_ar': 'المملكة العربية السعودية', 'name_en': 'Saudi Arabia', 'currency': 'SAR', 'default': true}
          ],
      'GET /api/v1/edu/catalog': (_) => sa,
      'GET /api/v1/categories': (_) => [],
      'GET /api/v1/my-courses': (_) => {'items': [], 'total': 0},
      'POST /api/v1/courses': (_) => _course(),
      'PUT /api/v1/courses/77': (_) => _course(),
      'GET /api/v1/courses/77': (_) => _course(),
      'GET /api/v1/me/courses-packages': (_) => [
            {'course': {'id': 77, 'name_ar': 'رياضيات', 'modes': ['live'], 'sells_by_package': true}, 'packages': packages}
          ],
    }));
    await kitRender(
      tester,
      't1/wizardpk_$name',
      () => t1WizardForm(auth: auth),
      storage: storage,
      sizes: const [Size(390, 844), Size(320, 640), Size(1400, 900)],
      modes: const [false, true],
      langs: const ['ar'],
      scaffold: false,
      act: act,
    );
  }

  Future<void> what(WidgetTester t) async {
    await _tap(t, 'wizard.kind.subject');
    final f = t.widget<CourseSubjectField>(find.byKey(const ValueKey('wizard.subject')));
    f.onSubject(22);
    await _f(t);
  }

  testWidgets('pk first', (t) => render(t, '0_open', (t) async {}));
  testWidgets('pk what', (t) => render(t, '1_what', what));
  testWidgets('pk what error', (t) => render(t, '1_what_err', (t) async {
        await what(t);
        await _tap(t, 'wizard.next');
      }));
}
