// VISUAL review renders of the admin pages against D:/platform/redesign-ref/ref/admin/021-052: 390x844 and 1360x900,
// Arabic, light. Not a CI suite.
//
//   flutter test test/visual/redesign/p6/adm_golden_test.dart --update-goldens [--plain-name hub]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/app_data_table.dart' show AppDataTable;
import 'package:flutter_education_app/design/app_tabs.dart' show AppUnderlineTabs;
import 'package:flutter_education_app/features/admin/admin_account_approval.dart';
import 'package:flutter_education_app/features/admin/admin_categories_page.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show isSuperNow;
import 'package:flutter_education_app/features/admin/admin_global_search.dart';
import 'package:flutter_education_app/features/admin/admin_recents.dart';
import 'package:flutter_education_app/features/admin/admin_courses_page.dart';
import 'package:flutter_education_app/features/admin/admin_parent_requests_page.dart';
import 'package:flutter_education_app/features/admin/admin_parents_page.dart';
import 'package:flutter_education_app/features/admin/admin_providers.dart' show AdminPendingPayoutsProvider;
import 'package:flutter_education_app/features/admin/admin_requirements_page.dart';
import 'package:flutter_education_app/features/admin/admin_send_message_page.dart';
import 'package:flutter_education_app/features/admin/admin_services_hub.dart';
import 'package:flutter_education_app/features/admin/approvals/admin_device_requests_page.dart';
import 'package:flutter_education_app/features/admin/approvals/admin_transfer_review.dart';
import 'package:flutter_education_app/features/admin/content/admin_store_review_page.dart';
import 'package:flutter_education_app/features/admin/admin_datacenter_page.dart';
import 'package:flutter_education_app/features/admin/data/admin_export_drawer.dart';
import 'package:flutter_education_app/features/admin/data/admin_exports_page.dart';
import 'package:flutter_education_app/features/admin/governance/audit_log_page.dart';
import 'package:flutter_education_app/features/admin/help/admin_help_page.dart';
import 'package:flutter_education_app/features/admin/governance/cert_queue_page.dart';
import 'package:flutter_education_app/features/admin/governance/publish_queue_page.dart';
import 'package:flutter_education_app/features/admin/support/admin_sessions_page.dart';
import 'package:flutter_education_app/features/admin/support/admin_tickets_page.dart';
import 'package:flutter_education_app/features/games/admin/games_admin_page.dart';
import 'package:flutter_education_app/features/payments/enrollment_request/teacher_transfers_provider.dart';
import 'package:flutter_education_app/features/profile/compalints/complaint_provider.dart';
import 'package:flutter_education_app/features/profile/teacher/switch_device_requests/teacher_device_requests_provider.dart';
import 'package:flutter_education_app/features/quran/admin/quran_admin_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../support/fake_api.dart';
import '../../../support/redesign/a1_fakes.dart';
import '../../../support/redesign/a2x_f_fakes.dart';
import '../../../support/redesign/a2x_h_fakes.dart';
import '../../../support/redesign/a2x_j_fakes.dart';
import '../../../support/redesign/a2x_k_fakes.dart';
import '../../../support/redesign/a2x_l_content_fakes.dart';
import '../../../support/redesign/a2x_l_fakes.dart';
import '../../../support/redesign/a2x_m_queues_fakes.dart';
import '../../../support/redesign/p6_adm_fakes.dart';
import '../kit_golden_harness.dart';

Widget _providers(Widget child) => MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AdminPendingPayoutsProvider()),
        ChangeNotifierProvider(create: (_) => TeacherTransfersProvider()),
        ChangeNotifierProvider(create: (_) => TeacherDeviceRequestsProvider()),
        ChangeNotifierProvider(create: (_) => ComplaintProvider()),
      ],
      child: child,
    );

/// Opens the palette over an empty page once the first frame is up.
class _SearchHost extends StatefulWidget {
  const _SearchHost();
  @override
  State<_SearchHost> createState() => _SearchHostState();
}

class _SearchHostState extends State<_SearchHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final k in ['svc_datacenter', 'enrollment_requests']) {
        AdminRecents.instance.record(k);
      }
      showAdminGlobalSearch(context,
        pages: [
          AdminSearchPage(label: 'مدفوعات المعلمين', group: 'المالية', desc: 'ريم', icon: Icons.send_outlined, waiting: 7, onOpen: () {}),
          AdminSearchPage(label: 'الرسوم وسياستها', group: 'المالية', desc: 'ريم', icon: Icons.percent_rounded, onOpen: () {}),
        ].take(isSuperNow(context) ? 2 : 0).toList(),
        onOpenHit: (_) {},
        search: (_) async => parseAdminSearch({
              'groups': [
                {
                  'kind': 'students',
                  'total': 3,
                  'items': [
                    {'id': 1, 'label': 'ريم الحلبي', 'sub': 'reem.halaby@mail.com', 'status': 'active'},
                    {'id': 2, 'label': 'ريم عطية', 'sub': 'reem.a@mail.com', 'status': 'inactive'},
                    {'id': 3, 'label': 'ريماس قرني', 'sub': 'rimas.q@mail.com', 'status': 'active'},
                  ],
                },
                {
                  'kind': 'teachers',
                  'total': 1,
                  'items': [
                    {'id': 4, 'label': 'أ. ريم السباعي', 'sub': 'reem.s@mail.com', 'status': 'pending'},
                  ],
                },
                {
                  'kind': 'courses',
                  'total': 1,
                  'items': [
                    {'id': 5, 'label': 'الكيمياء العضوية مع أ. ريم', 'sub': 'أ. ريم السباعي', 'status': 'published'},
                  ],
                },
                {
                  'kind': 'payments',
                  'total': 9,
                  'items': [
                    {'id': 48213, 'label': 'دفعة #٤٨٢١٣: ريم الحلبي', 'sub': '٤٥٠ ج.م', 'status': 'pending'},
                  ],
                },
              ],
            }));
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: SizedBox.expand());
}

void main() {
  late StorageService storage;

  Future<void> render(WidgetTester tester, String name, Widget Function() build,
      {String role = 'admin', bool grow = true, List<Size> sizes = kitGoldenSizes, Map<String, FakeHandler> routes = const {}, bool root = false, Future<void> Function(WidgetTester)? act}) async {
    storage = await kitGoldenSetUp();
    await a1SignIn(role: role);
    mockRequestPlugins();
    final fake = FakeApi({...a1Routes(), ...p6HubRoutes(), ...routes}, latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(tester, 'p6/$name', () => _providers(build()),
        storage: storage, modes: const [false], langs: const ['ar'], sizes: sizes, grow: grow, scaffold: false, root: root, act: act);
  }

  for (final g in ['people', 'learning', 'support']) {
    testWidgets('hub $g', (t) => render(t, 'hub_$g', () => AdminServicesHub(groupId: g)));
  }

  for (final role in ['admin', 'super-admin']) {
    testWidgets('search $role', (t) => render(t, 'search_$role', () => Navigator(onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => const _SearchHost())), role: role, root: true, grow: false, sizes: const [Size(390, 844), Size(1360, 900)], act: (t) async {
          await t.pumpAndSettle();
          await t.enterText(find.byType(TextField).last, 'ريم');
          await t.pump(const Duration(milliseconds: 400));
          await t.pumpAndSettle(const Duration(milliseconds: 50));
        }));
  }

  Widget nav(Widget w) => Navigator(onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => w));
  const list = [Size(390, 1400), Size(1100, 900)];
  Map<String, FakeHandler> courses() {
    final base = a2hRoutes();
    return {
      ...base,
      'GET /api/v1/entities/courses/*': (o) =>
          o.uri.path.endsWith('/students') ? a2jFixture('entity_course_students') : a2jFixture('entity_course'),
      for (final e in base.entries)
        if (e.key.startsWith('GET /api/v1/admin/courses/')) e.key: (o) => {...(e.value(o) as Map), ...p6CourseExtras()},
    };
  }

  testWidgets('courses list', (t) => render(t, 'courses', () => const AdminCoursesPage(), sizes: list, grow: false, routes: courses(), act: (t) async {
        await t.tap(find.bySemanticsLabel('ad6_pick'.tr).at(1), warnIfMissed: false);
        await t.pumpAndSettle();
      }));
  testWidgets('courses form', (t) => render(t, 'courses_form', () => nav(const AdminCoursesPage(autoAdd: true)), sizes: list, grow: false, routes: courses()));
  for (final tab in ['a2j_cd_overview', 'a2j_cd_students', 'a2j_cd_manage']) {
    testWidgets('courses detail $tab',
        (t) => render(t, 'courses_$tab', () => nav(const AdminCoursesPage()), sizes: const [Size(390, 1400), Size(1100, 1400)], grow: false, routes: courses(), act: (t) async {
              await t.tap(find.text('الرياضيات: الدوال الأسية').first);
              await t.pumpAndSettle(const Duration(milliseconds: 50));
              await t.tap(find.descendant(of: find.byType(AppUnderlineTabs), matching: find.textContaining(tab.tr)).first);
              await t.pumpAndSettle(const Duration(milliseconds: 50));
            }));
  }

  const tall = [Size(390, 1400), Size(1100, 900)];
  testWidgets('parents', (t) => render(t, 'parents', () => const AdminParentsPage(), sizes: tall, grow: false, routes: a2lParentRoutes()));
  testWidgets('parents open', (t) => render(t, 'parents_open', () => nav(const AdminParentsPage()), sizes: tall, grow: false, routes: a2lParentRoutes(), act: (t) async {
        await t.tap(find.byKey(AppDataTable.rowKey(501)).first);
        await t.pumpAndSettle(const Duration(milliseconds: 50));
      }));
  testWidgets('links', (t) => render(t, 'links', () => const AdminParentRequestsPage(), sizes: tall, grow: false, routes: {...a2kLinkRoutes()}));
  testWidgets('links reject', (t) => render(t, 'links_reject', () => const AdminParentRequestsPage(), sizes: const [Size(1100, 1100)], grow: false, routes: {...a2kLinkRoutes()}, act: (t) async {
        await t.tap(find.text('pl_reject'.tr).last);
        await t.pumpAndSettle();
      }));

  Map<String, FakeHandler> inbox() => {...a1Routes(), ...a2mCertRoutes(), ...a2mPublishRoutes(), ...a2kLinkRoutes(), ...p6ApprovalRoutes(), ...a2kTransferRoutes()};
  const desk = [Size(390, 1600), Size(1100, 1000)];
  testWidgets('inbox', (t) => render(t, 'inbox', () => const AdminServicesHub(groupId: 'approvals'), sizes: desk, grow: false, routes: inbox()));
  testWidgets('transfer', (t) => render(t, 'transfer', () => const AdminTransferReview(), sizes: desk, grow: false, routes: inbox(), act: (t) async {
        t.element(find.byType(AdminTransferReview)).read<TeacherTransfersProvider>().load();
        await t.pumpAndSettle(const Duration(milliseconds: 50));
      }));
  testWidgets('accounts', (t) => render(t, 'accounts', () => const AdminPendingAccountsPage(), sizes: desk, grow: false, routes: inbox()));
  testWidgets('devices', (t) => render(t, 'devices', () => const AdminDeviceRequestsPage(), sizes: desk, grow: false, routes: inbox()));
  testWidgets('certs', (t) => render(t, 'certs', () => const AdminCertificateQueuePage(), sizes: desk, grow: false, routes: inbox()));
  testWidgets('publish', (t) => render(t, 'publish', () => const AdminPublishQueuePage(), sizes: desk, grow: false, routes: inbox()));

  Map<String, FakeHandler> cats() => {
        'GET /api/v1/admin/categories': (_) => p6Categories(),
        'GET /api/v1/entities/categories/*': (o) => o.uri.path.endsWith('/courses') ? p6CategoryCourses() : p6CategoryEntity(),
      };
  testWidgets('cats', (t) => render(t, 'cats', () => const AdminCategoriesPage(), sizes: tall, grow: false, routes: cats()));
  testWidgets('cats open', (t) => render(t, 'cats_open', () => nav(const AdminCategoriesPage()), sizes: tall, grow: false, routes: cats(), act: (t) async {
        await t.tap(find.text('الرياضيات').first);
        await t.pumpAndSettle(const Duration(milliseconds: 50));
      }));

  const support = [Size(390, 1700), Size(1100, 1150)];
  testWidgets('tickets', (t) => render(t, 'tickets', () => const AdminTicketsPage(), sizes: support, grow: false, routes: p6SupportRoutes()));
  testWidgets('tickets pane', (t) => render(t, 'tickets_pane', () => nav(const AdminTicketsPage(openId: 4182)), sizes: support, grow: false, routes: p6SupportRoutes()));
  testWidgets('sessions', (t) => render(t, 'sessions', () => const AdminSessionsPage(), sizes: support, grow: false, routes: p6SupportRoutes()));
  testWidgets('audit', (t) => render(t, 'audit', () => const AdminAuditLogPage(), sizes: support, grow: false, routes: a2xfAuditRoutes()));

  testWidgets('content quran', (t) => render(t, 'quran', () => const QuranAdminPage(), role: 'super-admin', sizes: support, grow: false, routes: a2lQuranRoutes()));
  testWidgets('content games', (t) => render(t, 'games', () => const GamesAdminPage(), role: 'super-admin', sizes: support, grow: false, routes: a2lGamesRoutes()));
  testWidgets('content help', (t) => render(t, 'help', () => const AdminHelpPage(api: A2lHelpApi()), role: 'super-admin', sizes: support, grow: false));
  testWidgets('data center', (t) => render(t, 'datacenter', () => const DataCenterPage(), sizes: support, grow: false, routes: p6DataRoutes()));
  testWidgets('data parents', (t) => render(t, 'datacenter_parents', () => const DataCenterPage(), sizes: support, grow: false, routes: p6DataRoutes(), act: (t) async {
        await t.tap(find.byKey(const ValueKey('dc.set.parents')));
        await t.pumpAndSettle(const Duration(milliseconds: 50));
      }));
  testWidgets('data drawer', (t) {
    final st = DataExportDesign.fromServer({
      'config': {'title': 'الطلاب النشطون', 'subtitle': 'نوفمبر', 'footer': 'سري، للاستخدام الداخلي', 'columns': ['name', 'email', 'status']},
      'columns': a2xfUsers()['columns'],
    });
    return render(t, 'datacenter_export', () => a2xfOverlay(const DataCenterPage(),
        title: 'تصدير: الطلاب',
        width: 760,
        body: AdmExportDesignBody(state: st, rows: List.of(a2xfUsers()['items'] as List).cast(), total: 1248, onPreview: () {}, onLogo: () {}),
        actions: [AdmExportFoot(onExport: () {}, onSave: () {})]), sizes: const [Size(390, 1800), Size(1100, 1100)], grow: false, routes: p6DataRoutes());
  });
  testWidgets('data import', (t) {
    final r = a2xfImportResult();
    return render(t, 'datacenter_import', () => a2xfOverlay(const DataCenterPage(),
        drawer: false,
        icon: Icons.check_rounded,
        title: 'a2f_imp_title'.tr.replaceAll('{n}', appNumber(42)),
        body: DataImportResultView(
            created: 42, linked: 68, errors: List.of(r['errors'] as List).cast(), credentials: List.of(r['credentials'] as List).cast()),
        actions: [DataImportFoot(onCopy: () {}, onExcel: () {})]), sizes: const [Size(390, 900), Size(1100, 900)], grow: false, routes: p6DataRoutes());
  });
  testWidgets('data exports', (t) => render(t, 'exports', () => const AdminExportsPage(), sizes: const [Size(390, 2300), Size(1100, 1400)], grow: false, routes: p6DataRoutes()));
  testWidgets('content store', (t) => render(t, 'store', () => const AdminStoreReviewPage(), role: 'super-admin', sizes: support, grow: false, routes: p6StoreRoutes()));

  testWidgets('msg', (t) => render(t, 'msg', () => nav(const AdminSendMessagePage(student: null)),
          sizes: const [Size(390, 2600), Size(1100, 1500)], grow: false, routes: p6MessageRoutes(), act: (t) async {
        await t.tap(find.byKey(const ValueKey('admin.msg.display.dialog_action')));
        await t.pump(const Duration(milliseconds: 300));
        final f = find.byType(EditableText);
        await t.enterText(f.at(0), 'افتح الدورة');
        await t.enterText(f.at(1), 'حصة مراجعة إضافية يوم الخميس');
        await t.enterText(f.at(2), 'ستقدّم أ. نورة حصة مراجعة للوحدة الثالثة يوم الخميس الساعة ٨ مساءً. الحضور مهم قبل اختبار الدوال.');
        await t.pump(const Duration(milliseconds: 300));
      }));
  testWidgets('notices', (t) => render(t, 'notices', () => nav(const AdminRequirementsPage()),
      sizes: const [Size(390, 1500), Size(1100, 1200)], grow: false, routes: p6NoticeRoutes()));
}
