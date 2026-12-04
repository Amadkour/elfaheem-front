// VISUAL review renders (tag visual, not a CI suite) of group A2x/f's data pages: the data center (super 097-098,
// admin 049 / 051), exports (super 099-101, admin 050 / 052) and the course trash (super 102-105): 390x844 and
// 1100x900 (the page column beside the 260 px sidebar), Arabic for every state, English for the main ones.
// Compare with D:/platform/redesign-ref/ref/{super,admin}/NNN_*.png.
//
//   flutter test test/visual/redesign/a2x/f/data_pages_golden_test.dart --update-goldens [--plain-name trash]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_datacenter_page.dart';
import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter_education_app/features/courses/admin/course_trash/trash_models.dart';
import 'package:flutter_education_app/features/courses/admin/course_trash/trash_page.dart';
import 'package:flutter_education_app/features/courses/admin/course_trash/trash_widgets.dart';
import 'package:flutter_education_app/features/exports/exports_center_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../../../support/redesign/a2x_f_fakes.dart';
import '../../kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

void main() {
  Future<void> render(
    WidgetTester tester,
    String name,
    Widget Function() build, {
    String role = 'super-admin',
    bool en = false,
    Future<void> Function(WidgetTester)? act,
  }) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: role);
    mockRequestPlugins();
    final fake = FakeApi({...a2xfDataRoutes(), ...a2xfTrashRoutes()}, latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(tester, 'a2x_f/$name', build,
        storage: storage, sizes: _sizes, modes: const [false], langs: en ? const ['ar', 'en'] : const ['ar'], grow: false,
        scaffold: false, act: act);
  }

  Future<void> tapText(WidgetTester t, String text) async {
    // the tab, not a figure of the same name above it
    await t.tap(find.text(text).last);
    await t.pump(const Duration(milliseconds: 400));
  }

  testWidgets('datacenter super', (t) => render(t, 'datacenter_super', () => const DataCenterPage(), en: true));
  testWidgets('datacenter design sheet', (t) {
    final st = DataExportDesign.fromServer({
      'config': {'title': 'تقرير الطلاب، نوفمبر', 'footer': 'سري', 'columns': ['name', 'email', 'role', 'status', 'created_at']},
      'columns': a2xfUsers()['columns'],
    });
    return render(
        t,
        'datacenter_design',
        () => a2xfOverlay(const DataCenterPage(),
            title: 'تصميم التصدير',
            body: DataExportDesignBody(state: st, onPreview: () {}, onLogo: () {}),
            actions: [
              AppButton.primary(label: 'تصدير 15,840 صف', icon: Icons.file_download_outlined, onPressed: () {}),
              AppButton.secondary(label: 'حفظ التصميم', onPressed: () {}),
            ]));
  });
  testWidgets('datacenter import result', (t) {
    final r = a2xfImportResult();
    return render(
        t,
        'datacenter_import',
        role: 'admin',
        () => a2xfOverlay(const DataCenterPage(),
            drawer: false,
            icon: Icons.check_rounded,
            title: 'استوردنا 42 ولي أمر',
            body: DataImportResultView(
                created: 42, linked: 68, errors: List.of(r['errors'] as List).cast(), credentials: List.of(r['credentials'] as List).cast()),
            actions: [
              AppButton.primary(label: 'انسخ الكل', icon: Icons.copy_rounded, onPressed: () {}),
              AppButton.secondary(label: 'إغلاق', onPressed: () {}),
            ]));
  });
  testWidgets('datacenter admin', (t) => render(t, 'datacenter_admin', () => const DataCenterPage(), role: 'admin'));
  testWidgets('exports super log', (t) => render(t, 'exports_log', () => const ExportsCenterPage(admin: true), en: true));
  testWidgets('exports super schedules',
      (t) => render(t, 'exports_sch', () => const ExportsCenterPage(admin: true), act: (t) => tapText(t, 'المجدولة')));
  testWidgets('exports super links',
      (t) => render(t, 'exports_links', () => const ExportsCenterPage(admin: true), act: (t) => tapText(t, 'روابط المشاركة')));
  testWidgets('exports admin', (t) => render(t, 'exports_admin', () => const ExportsCenterPage(admin: true), role: 'admin'));
  testWidgets('trash list', (t) => render(t, 'trash', () => const CourseTrashPage(), en: true));
  testWidgets('trash gone',
      (t) => render(t, 'trash_gone', () => const CourseTrashPage(), act: (t) => tapText(t, 'محذوفة نهائيًا')));
  testWidgets('trash restore', (t) {
    final it = TrashItem.fromJson(a2xfTrashRoutes()['GET /api/v1/admin/course-trash/41']!(RequestOptions(path: '')));
    return render(
        t,
        'trash_restore',
        () => a2xfOverlay(const CourseTrashPage(),
            drawer: false,
            icon: Icons.undo_rounded,
            title: 'ترجع «${it.name}»؟',
            body: TrashRestoreForm(item: it, onCancel: () {}, onConfirm: (_) {})));
  });
  testWidgets('trash purge', (t) {
    final d = TrashDetail.fromJson(a2xfTrashRoutes()['GET /api/v1/admin/course-trash/41']!(RequestOptions(path: '')));
    return render(
        t,
        'trash_purge',
        () => a2xfOverlay(const CourseTrashPage(),
            drawer: false,
            icon: Icons.delete_outline_rounded,
            title: 'تحذف «${d.item.name}» نهائيًا؟',
            body: TrashPurgeForm(courseId: 41, name: d.item.name, plan: d.plan, onCancel: () {}, onConfirm: (_) {})));
  });
}
