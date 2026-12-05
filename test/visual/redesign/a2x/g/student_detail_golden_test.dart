// VISUAL review renders (tag visual, not a CI suite) of a student's detail as the admin sees it (the entity detail
// with the admin's management: subscription & payments, account & devices, controls) and its sheets (enrol in a
// course, grant a subscription). Compare with D:/platform/redesign-ref/ref/admin/006–009, 012 and 013.
//
//   flutter test test/visual/redesign/a2x/g/student_detail_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/design/master_detail/entity_detail_page.dart';
import 'package:flutter_education_app/features/admin/admin_models.dart';
import 'package:flutter_education_app/features/admin/admin_providers.dart';
import 'package:flutter_education_app/features/admin/admin_student_manage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../../../support/redesign/a2x_g_fakes.dart';
import '../../../../ui/master_detail/md_support.dart';
import '../../kit_golden_harness.dart';

Future<void> _render(WidgetTester tester, String name, Widget Function() build,
    {List<String> langs = const ['ar'], required List<Size> sizes, bool grow = false}) async {
  final storage = await kitGoldenSetUp();
  await a1SignIn();
  mockRequestPlugins();
  final fake = FakeApi(gDetailRoutes(entityRoutes(), entitiesHandler), latency: const Duration(milliseconds: 10))..install();
  addTearDown(fake.uninstall);
  await kitRender(tester, 'g/$name', build,
      storage: storage, sizes: sizes, modes: const [false], langs: langs, grow: grow, scaffold: false, act: (t) async {
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 60));
    }
  });
}

Widget _sheet(Widget child) => Builder(
      builder: (context) => Align(
        alignment: Alignment.bottomCenter,
        child: SizedBox(
          width: 390,
          child: Material(color: Theme.of(context).colorScheme.surface, child: child),
        ),
      ),
    );

AdminCourse _course(int id, String name, String teacher, int students) =>
    AdminCourse({'id': id, 'name': name, 'teacher_name': teacher, 'students_count': students});

final _courses = [
  _course(3, 'الأحياء: الخلية والوراثة', 'أ. ماجد الشهري', 188),
  _course(4, 'الكيمياء العضوية', 'أ. ريم السبيعي', 214),
  _course(5, 'مراجعة شاملة', 'أ. نورة القحطاني', 540),
  _course(6, 'النحو: المرفوعات', 'أ. هند الدوسري', 96),
  _course(7, 'Python للمبتدئين', 'أ. خالد الغامدي', 302),
];

void main() {
  testWidgets('g student detail', (t) => _render(t, 'student_detail',
      () => const EntityDetailPage(entity: EntityRef(EntityKind.student, 100)),
      langs: const ['ar', 'en'], sizes: const [Size(390, 844), Size(1100, 900)], grow: true));
  testWidgets('g student enroll', (t) => _render(t, 'student_enroll',
      () => _sheet(AdminEnrollSheet(courses: _courses, student: 'ريم الحربي')), sizes: const [Size(390, 844)]));
  testWidgets('g student grant', (t) => _render(t, 'student_grant',
      () => _sheet(AdminGrantSheet(provider: AdminUsersProvider('student'), user: AdminUser(gStudentDetail(100)),
          current: SubInfo(gStudentDetail(100)['subscriptions'][0] as Map<String, dynamic>))),
      langs: const ['ar', 'en'], sizes: const [Size(390, 844)]));
}
