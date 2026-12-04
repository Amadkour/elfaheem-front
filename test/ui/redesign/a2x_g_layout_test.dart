// Layout of the redesign split v7/sup2-g pieces (admin students and teachers): the parts in sup_parts_g.dart, the
// filters sheet, the new-account sheet and the student detail's enrol / grant sheets — no overflow at 320x640 and
// 1400x900, Arabic + English, text x1.3.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show LangProvider;
import 'package:flutter_education_app/core/entities/entity_models.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/features/admin/admin_filters.dart';
import 'package:flutter_education_app/features/admin/admin_models.dart';
import 'package:flutter_education_app/features/admin/admin_providers.dart';
import 'package:flutter_education_app/features/admin/admin_required_documents_page.dart';
import 'package:flutter_education_app/features/admin/admin_student_manage.dart';
import 'package:flutter_education_app/features/admin/admin_users_page.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_g.dart';
import 'package:flutter_education_app/features/teachers/teacher_review_admin.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../support/fake_api.dart';
import '../../support/redesign/a2x_g_fakes.dart';
import '../admin_ds/people_support.dart';
import '../layout_harness.dart';
import '../master_detail/md_support.dart';

const _long = 'اسم طويل جدًا لطالب يختبر التفاف السطر في كل مكان ممكن من الصفحة';

Widget _scroll(List<Widget> children) => SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    );

void main() {
  Future<void> run(WidgetTester tester, Widget Function() build, {bool teachers = false, Future<void> Function(WidgetTester t)? act}) async {
    final api = FakeApi({...peopleRoutes(), ...(teachers ? gTeacherRoutes() : gRoutes())}, latency: const Duration(milliseconds: 10));
    final auth = await peopleSetUp(api);
    await expectNoLayoutErrors(
      tester,
      () => peopleProviders(auth, ChangeNotifierProvider(create: (_) => LangProvider(storage: peopleStorage), child: build())),
      frames: 4,
      act: act,
    );
  }

  testWidgets('the parts lay out with long text', (tester) async {
    await run(
      tester,
      () => _scroll([
        const AdmPersonCell(name: _long, line: 'someone.with.a.very.long.address@mail.example.com', lineLtr: true),
        AdmNoticeBanner(icon: Icons.group_outlined, text: _long, link: 'راجعهم', onTap: () {}),
        Wrap(children: [AdmFiltersChip(label: 'الفلاتر', count: 12, onTap: () {})]),
        const AdmFactGrid(facts: [
          AdmFact(label: 'الدولة', value: _long),
          AdmFact(label: 'مرات الدخول', value: '412'),
          AdmFact(label: 'البريد', value: 'موثّق', plain: true),
        ]),
        const AdmSecHeading(title: 'الأجهزة', note: _long),
        AdmListLine(icon: Icons.phone_iphone_rounded, title: _long, line: _long, trailing: IconButton(onPressed: () {}, icon: const Icon(Icons.delete))),
        AdmDangerZone(title: 'منطقة الخطر', line: _long, actions: [
          FilledButton(onPressed: () {}, child: const Text('تعطيل الحساب')),
          FilledButton(onPressed: () {}, child: const Text('حذف')),
        ]),
        AdmOption(title: _long, line: _long, selected: true, onTap: () {}, leading: const AdmCourseCover(seed: 3)),
        const AdmSheetHead(icon: Icons.add, title: _long),
        AdmSubHero(
          title: 'الاشتراك',
          facts: const [('الباقة', 'سنوي'), ('من', '26 أغسطس 2026'), ('حتى', _long)],
          actions: [AdmHeroSolidButton(label: 'منح اشتراك', icon: Icons.add, onTap: () {})],
        ),
        const AdmSubHero(title: 'الاشتراك', facts: [], empty: 'لا يوجد اشتراك'),
      ]),
    );
  });

  testWidgets('the filters and new-account sheets lay out', (tester) async {
    await run(
      tester,
      () => AdminFilterSheet(
        host: AdminUsersProvider('student')..adv.addAll({'status': 'active', 'verified': true}),
        specs: adminUserFilterSpecs('student'),
        sort: adminUserSort,
        title: 'فلتر الطلاب',
      ),
    );
    await run(tester, () => AdminUserFormSheet(provider: AdminUsersProvider('student')));
  });

  testWidgets('the enrol and grant sheets lay out', (tester) async {
    await run(
      tester,
      () => AdminEnrollSheet(
        student: _long,
        courses: [
          for (var i = 0; i < 6; i++)
            AdminCourse({'id': i, 'name': '$_long $i', 'teacher_name': 'أ. $_long', 'students_count': i * 37}),
        ],
      ),
    );
    final d = gStudentDetail(100);
    await run(
      tester,
      () => AdminGrantSheet(
        provider: AdminUsersProvider('student'),
        user: AdminUser(d),
        current: SubInfo((d['subscriptions'] as List).first as Map<String, dynamic>),
      ),
    );
  });

  testWidgets('the teacher pages lay out: review queue, required documents, a waiting account', (tester) async {
    await run(tester, () => const TeacherReviewPage(), teachers: true);
    await run(tester, () => const AdminRequiredDocumentsPage(), teachers: true);
    await run(
      tester,
      () => const SingleChildScrollView(
        child: _Manage(),
      ),
      teachers: true,
      act: (t) => t.tap(find.byKey(const ValueKey('md.manage'))),
    );
  });
}

/// A waiting teacher's management (opened by the test's tap on Manage).
class _Manage extends StatelessWidget {
  const _Manage();

  @override
  Widget build(BuildContext context) {
    final j = teacherSummary(201)..['can'] = {'manage': true, 'message': true, 'see_money': true};
    return AdminTeacherManage(summary: EntitySummary.fromJson(j, kind: EntityKind.teacher, id: 201));
  }
}

