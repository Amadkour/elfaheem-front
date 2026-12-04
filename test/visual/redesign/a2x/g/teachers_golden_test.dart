// VISUAL review renders (tag visual, not a CI suite) of the admin's teacher pages: a teacher's detail with the
// management open (an account waiting for approval), the review queue and the required documents. Compare with
// D:/platform/redesign-ref/ref/admin/015–020.
//
//   flutter test test/visual/redesign/a2x/g/teachers_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/design/master_detail/entity_detail_page.dart';
import 'package:flutter_education_app/features/admin/admin_required_documents_page.dart';
import 'package:flutter_education_app/features/teachers/teacher_review_admin.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../../../support/redesign/a2x_g_fakes.dart';
import '../../../../ui/master_detail/md_support.dart';
import '../../kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 30; i++) {
    await t.pump(const Duration(milliseconds: 60));
  }
}

Future<void> _render(WidgetTester tester, String name, Widget Function() build,
    {List<String> langs = const ['ar', 'en'], bool grow = false, Future<void> Function(WidgetTester t)? act}) async {
  final storage = await kitGoldenSetUp();
  await a1SignIn();
  mockRequestPlugins();
  final fake = FakeApi({
    ...gTeacherRoutes(),
    ...entityRoutes(),
    'GET /api/v1/entities/teachers/*': (o) {
      final r = entitiesHandler(o);
      if (r is! Map) return r;
      return Map<String, dynamic>.from(r)..['can'] = {'manage': true, 'message': true, 'see_money': true};
    },
  }, latency: const Duration(milliseconds: 10))
    ..install();
  addTearDown(fake.uninstall);
  await kitRender(tester, 'g/$name', build,
      storage: storage, sizes: _sizes, modes: const [false], langs: langs, grow: grow, scaffold: false, act: act ?? _settle);
}

void main() {
  testWidgets('g teacher detail waiting', (t) => _render(t, 'teacher_detail',
      () => const EntityDetailPage(entity: EntityRef(EntityKind.teacher, 201)), grow: true, act: (t) async {
    await _settle(t);
    final manage = find.byKey(const ValueKey('md.manage'), skipOffstage: false);
    if (manage.evaluate().isNotEmpty) {
      await t.ensureVisible(manage);
      await t.tap(manage);
    }
    await _settle(t);
  }));
  testWidgets('g teacher review', (t) => _render(t, 'teacher_review', () => const TeacherReviewPage()));
  testWidgets('g required documents', (t) => _render(t, 'required_documents', () => const AdminRequiredDocumentsPage()));
}
