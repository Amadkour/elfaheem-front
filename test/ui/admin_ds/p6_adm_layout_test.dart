// Layout checks (320x640 and 1400x900, ar/en, text scale 1.3) of the admin pages matched to the design in P6: their
// tables, panes, boxes and rows are drawn by the pages themselves over the fake server.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/admin/admin_categories_page.dart';
import 'package:flutter_education_app/features/admin/admin_datacenter_page.dart';
import 'package:flutter_education_app/features/admin/admin_providers.dart' show AdminPendingPayoutsProvider;
import 'package:flutter_education_app/features/admin/admin_requirements_page.dart';
import 'package:flutter_education_app/features/admin/admin_send_message_page.dart';
import 'package:flutter_education_app/features/admin/admin_services_hub.dart';
import 'package:flutter_education_app/features/admin/approvals/admin_device_requests_page.dart';
import 'package:flutter_education_app/features/admin/content/admin_store_review_page.dart';
import 'package:flutter_education_app/features/admin/data/admin_export_drawer.dart';
import 'package:flutter_education_app/features/admin/data/admin_exports_page.dart';
import 'package:flutter_education_app/features/admin/governance/audit_log_page.dart';
import 'package:flutter_education_app/features/admin/support/admin_sessions_page.dart';
import 'package:flutter_education_app/features/admin/support/admin_tickets_page.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/payments/enrollment_request/teacher_transfers_provider.dart';
import 'package:flutter_education_app/features/profile/compalints/complaint_provider.dart';
import 'package:flutter_education_app/features/profile/teacher/switch_device_requests/teacher_device_requests_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../support/fake_api.dart';
import '../../support/redesign/a1_fakes.dart';
import '../../support/redesign/a2x_f_fakes.dart';
import '../../support/redesign/a2x_k_fakes.dart';
import '../../support/redesign/a2x_m_queues_fakes.dart';
import '../../support/redesign/p6_adm_fakes.dart';
import '../../visual/redesign/kit_golden_harness.dart' show kitGoldenSetUp;
import '../layout_harness.dart';

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);

  Future<void> layout(WidgetTester tester, Map<String, FakeHandler> routes, Widget Function() page,
      {String role = 'admin', Future<void> Function(WidgetTester)? act}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: role);
    mockRequestPlugins();
    final fake = FakeApi({...a1Routes(), ...p6HubRoutes(), ...routes}, latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await expectNoLayoutErrors(
      tester,
      () => MultiProvider(providers: [
        ChangeNotifierProvider(create: (_) => LangProvider(storage: storage)),
        ChangeNotifierProvider(create: (_) => MyAuthProvider(storage: storage)..loadCachedUser()),
        ChangeNotifierProvider(create: (_) => AdminPendingPayoutsProvider()),
        ChangeNotifierProvider(create: (_) => TeacherTransfersProvider()),
        ChangeNotifierProvider(create: (_) => TeacherDeviceRequestsProvider()),
        ChangeNotifierProvider(create: (_) => ComplaintProvider()),
      ], child: page()),
      scaffold: false,
      frames: 12,
      act: act,
    );
  }

  Map<String, FakeHandler> inbox() =>
      {...a2mCertRoutes(), ...a2mPublishRoutes(), ...a2kLinkRoutes(), ...p6ApprovalRoutes(), ...a2kTransferRoutes()};

  for (final g in ['people', 'learning', 'support']) {
    testWidgets('hub $g', (t) => layout(t, const {}, () => AdminServicesHub(groupId: g)));
  }
  testWidgets('approvals inbox', (t) => layout(t, inbox(), () => const AdminServicesHub(groupId: 'approvals')));
  testWidgets('device requests', (t) => layout(t, inbox(), () => const AdminDeviceRequestsPage()));
  testWidgets('categories', (t) => layout(t, {'GET /api/v1/admin/categories': (_) => p6Categories()}, () => const AdminCategoriesPage()));
  testWidgets('message', (t) => layout(t, p6MessageRoutes(), () => const AdminSendMessagePage(), act: (t) async {
        final f = find.byKey(const ValueKey('admin.msg.display.dialog_action'), skipOffstage: false);
        if (f.evaluate().isEmpty) return; // below the fold of the smallest phone: its list has not built it
        await Scrollable.ensureVisible(t.element(f));
        await t.pump();
        await t.tap(f, warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 300));
      }));
  testWidgets('notices', (t) => layout(t, p6NoticeRoutes(), () => const AdminRequirementsPage()));
  testWidgets('tickets', (t) => layout(t, p6SupportRoutes(), () => const AdminTicketsPage()));
  testWidgets('tickets, one open', (t) => layout(t, p6SupportRoutes(), () => const AdminTicketsPage(openId: 4182)));
  testWidgets('sessions', (t) => layout(t, p6SupportRoutes(), () => const AdminSessionsPage()));
  testWidgets('audit', (t) => layout(t, a2xfAuditRoutes(), () => const AdminAuditLogPage()));
  testWidgets('store review', (t) => layout(t, p6StoreRoutes(), () => const AdminStoreReviewPage(), role: 'super-admin'));
  testWidgets('data centre', (t) => layout(t, p6DataRoutes(), () => const DataCenterPage()));
  testWidgets('the export drawer', (t) async {
    final users = a2xfUsers();
    await expectNoLayoutErrors(t, () => ListView(children: [
          AdmExportDesignBody(
            state: DataExportDesign.fromServer({'config': {'title': 'الطلاب النشطون في هذا الفصل الدراسي', 'footer': 'سري'}, 'columns': users['columns']}),
            rows: List.of(users['items'] as List).cast(),
            total: 1248,
            onPreview: () {},
            onLogo: () {},
          ),
          AdmExportFoot(onExport: () {}, onSave: () {}),
          DataImportFoot(onCopy: () {}, onExcel: () {}),
        ]));
  });
  testWidgets('exports', (t) => layout(t, p6DataRoutes(), () => const AdminExportsPage()));
}
