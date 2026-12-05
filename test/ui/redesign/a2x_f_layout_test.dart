// Group A2x/f's new widgets through the layout harness (320x640 and 1400x900, ar/en, textScaler 1.3): the data
// center parts (SupTable, SupShareBar, SupBarRows, SupMiniBars, the export design body, the import result), the
// exports cards, the course trash rows and forms, the audit log row and details.
import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/export/export_studio_api.dart';
import 'package:flutter_education_app/features/admin/admin_datacenter_page.dart';
import 'package:flutter_education_app/features/admin/governance/audit_log_page.dart';
import 'package:flutter_education_app/features/admin/governance/gov_api.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_f.dart';
import 'package:flutter_education_app/features/courses/admin/course_trash/trash_models.dart';
import 'package:flutter_education_app/features/courses/admin/course_trash/trash_widgets.dart';
import 'package:flutter_education_app/features/exports/export_links_page.dart';
import 'package:flutter_education_app/features/exports/export_schedules_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart' show FakeHandler;
import '../../support/redesign/a2x_f_fakes.dart';
import '../layout_harness.dart';

const _long = 'مقدمة شاملة في الرياضيات التطبيقية والإحصاء الحيوي للمرحلة الثانوية مع تمارين محلولة ومراجعات أسبوعية';

Map<String, dynamic> _get(Map<String, FakeHandler> routes, String key) =>
    Map<String, dynamic>.from(routes[key]!(RequestOptions(path: '')) as Map);

void main() {
  final data = a2xfDataRoutes(), trash = a2xfTrashRoutes(), audit = a2xfAuditRoutes();

  testWidgets('sup parts: table, share bar, bar rows, mini bars', (tester) async {
    final parts = [
      SupPart('طلاب', 15840, Colors.transparent),
      SupPart(_long, 1620, Colors.transparent),
      SupPart('أولياء أمور', 3, Colors.transparent),
    ];
    await expectNoLayoutErrors(
      tester,
      () => Builder(builder: (context) {
        final colored = [for (final (i, p) in parts.indexed) SupPart(p.label, p.value, i.isEven ? context.colors.primary : context.colors.warning)];
        return ListView(children: [
          SupShareBar(parts: colored),
          SupBarRows(parts: colored),
          SupMiniBars(values: const [3, 8, 0, 12, 5, 9, 14], color: context.colors.primary, label: _long),
          SupTable(
            columns: const [SupCol('الاسم', primary: true), SupCol('البريد', flex: 16, ltr: true), SupCol('الحالة')],
            rows: 3,
            cell: (context, r, c) => Text(c == 0 ? _long : c == 1 ? 'a.very.long.address.$r@alfheemacademy.com' : 'نشط'),
            onTap: (_) {},
          ),
          SupListRow(title: _long, icon: Icons.history_rounded, meta: _long, end: const Text('منذ يوم')),
        ]);
      }),
    );
  });

  testWidgets('data center: export design body and import result', (tester) async {
    final users = a2xfUsers();
    final r = a2xfImportResult();
    await expectNoLayoutErrors(
      tester,
      () => ListView(children: [
        DataExportDesignBody(
          state: DataExportDesign.fromServer({
            'config': {'title': _long, 'footer': _long, 'columns': ['name', 'email', 'role', 'status', 'created_at']},
            'columns': users['columns'],
          }),
          onPreview: () {},
          onLogo: () {},
        ),
        DataImportResultView(
            created: 42, linked: 68, errors: List.of(r['errors'] as List).cast(), credentials: List.of(r['credentials'] as List).cast()),
      ]),
    );
  });

  testWidgets('exports: schedule and link cards', (tester) async {
    final schedules = [for (final j in _get(data, 'GET /api/v1/exports/schedules')['items'] as List) ExportScheduleInfo.fromJson(j)];
    final links = [for (final j in _get(data, 'GET /api/v1/exports/links')['items'] as List) ExportLinkInfo.fromJson(j)];
    final now = DateTime.utc(2026, 11, 24, 12);
    await expectNoLayoutErrors(
      tester,
      () => ListView(children: [
        for (final s in schedules)
          ExportScheduleCard(info: s, datasetTitle: _long, onToggle: () {}, onRunNow: () {}, onRuns: () {}, onEdit: () {}, onDelete: () {}),
        for (final l in links) ExportLinkCard(info: l, nowUtc: now, url: 'https://alfheemacademy.com/x/abc', onCopy: () {}, onRevoke: () {}, divider: true),
      ]),
    );
  });

  testWidgets('course trash: rows, timeline, restore and purge forms', (tester) async {
    final list = _get(trash, 'GET /api/v1/admin/course-trash');
    final items = [for (final j in list['items'] as List) TrashItem.fromJson(j)];
    final purged = [
      for (final j in (trash['GET /api/v1/admin/course-trash']!(RequestOptions(path: '', queryParameters: {'state': 'purged'})) as Map)['items']
          as List)
        PurgedItem.fromJson(j),
    ];
    final d = TrashDetail.fromJson(_get(trash, 'GET /api/v1/admin/course-trash/41'));
    await expectNoLayoutErrors(
      tester,
      () => ListView(children: [
        for (final it in items) TrashCourseCard(item: it, onTap: () {}, onRestore: () {}, onPurge: () {}),
        for (final it in purged) TrashPurgedCard(item: it, divider: true),
        TrashRestoreForm(item: d.item, onCancel: () {}, onConfirm: (_) {}),
        TrashPurgeForm(courseId: 41, name: _long, plan: d.plan, onCancel: () {}, onConfirm: (_) {}),
      ]),
    );
  });

  testWidgets('audit log: rows and details', (tester) async {
    final rows = [for (final j in _get(audit, 'GET /api/v1/admin/audit-log')['items'] as List) AuditRow.fromJson(Map<String, dynamic>.from(j))];
    await expectNoLayoutErrors(
      tester,
      () => ListView(children: [
        for (final r in rows) AuditLogTile(row: r, onTap: () {}),
        AuditLogDetails(row: rows.first),
        AppCard(child: AuditLogDetails(row: rows[4])),
      ]),
    );
  });
}
