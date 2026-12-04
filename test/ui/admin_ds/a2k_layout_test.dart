// Layout checks (320x640 and 1400x900, ar/en, text scale 1.3) of the pages and pieces redesigned in split A2x/k:
// parent link requests and a request's page, the requirements and their editor, and the rest of the split's pages.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/admin/admin_parent_requests_page.dart';
import 'package:flutter_education_app/features/admin/admin_requirements_page.dart';
import 'package:flutter_education_app/features/parent/parent_link_providers.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_k.dart';
import 'package:flutter_education_app/features/payments/enrollment_request/teacher_transfers_provider.dart';
import 'package:flutter_education_app/features/payments/enrollment_request/teacher_transfers_screen.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/store/manage/store_manage_pages.dart';
import 'package:flutter_education_app/features/admin/admin_payouts_page.dart';
import 'package:flutter_education_app/features/admin/admin_admins_page.dart';
import 'package:flutter_education_app/features/admin/admin_payouts_sheets.dart';
import '../../support/redesign/a2x_a_fakes.dart' show a2xRoutes;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_api.dart';
import '../../support/redesign/a2x_k_fakes.dart';
import '../layout_harness.dart';

void main() {
  late StorageService storage;

  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = await StorageService.getInstance();
    mockRequestPlugins();
    AppConfig.lang = 'ar';
  });

  Future<void> layout(WidgetTester tester, Map<String, FakeHandler> routes, Widget Function() page) {
    final fake = FakeApi(routes, latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    return expectNoLayoutErrors(
      tester,
      () => ChangeNotifierProvider(create: (_) => LangProvider(storage: storage), child: page()),
      scaffold: false,
      frames: 12,
    );
  }

  testWidgets('parent link requests', (t) => layout(t, a2kLinkRoutes(), () => const AdminParentRequestsPage()));
  testWidgets('parent link request page', (t) => layout(t, a2kLinkRoutes(),
      () => ChangeNotifierProvider(create: (_) => AdminParentLinkProvider(), child: const ParentRequestDetailPage(id: 5))));
  testWidgets('requirements', (t) => layout(t, a2kRequirementRoutes(), () => const AdminRequirementsPage()));
  testWidgets('requirement editor', (t) => layout(t, a2kRequirementRoutes(),
      () => Scaffold(body: SingleChildScrollView(child: RequirementEditor(onSaved: () {}, onDelete: () {})))));
  testWidgets('transfer review (admin)', (t) async {
    await storage.saveUser({'id': 1, 'name': 'سلمان', 'role': 'admin'});
    await layout(t, a2kTransferRoutes(), () => MultiProvider(providers: [
          ChangeNotifierProvider(create: (_) => MyAuthProvider(storage: storage)..loadCachedUser()),
          ChangeNotifierProvider(create: (_) => TeacherTransfersProvider()),
        ], child: const TeacherTransfersScreen()));
  });
  testWidgets('reason sheet', (t) => layout(t, const {}, () => Scaffold(
      body: SupReasonView(
          title: 'رفض التحويل', confirmLabel: 'ارفض وابعت السبب', line: 'اختار سبب جاهز أو اكتب سببك.',
          reasons: const ['صورة الإيصال مش واضحة', 'المبلغ مش مطابق'], radio: true, framed: true, onConfirm: (_) {}, onCancel: () {}))));
  testWidgets('reason sheet (chips)', (t) => layout(t, const {}, () => Scaffold(
      body: SupReasonView(
          title: 'ترفض التحويل؟', confirmLabel: 'رفض', reasons: const ['صورة الإيصال مش واضحة', 'المبلغ مش مطابق'],
          onConfirm: (_) {}, onCancel: () {}))));
  testWidgets('store hub (orders)', (t) => layout(t, a2kStoreRoutes(), () => const StoreAdminHubPage(superAdmin: true)));
  testWidgets('store hub (review)', (t) => layout(t, a2kStoreRoutes(), () => const StoreAdminHubPage(superAdmin: true, initialTab: 1)));
  testWidgets('payouts resolve sheet', (t) => layout(t, const {}, () => Scaffold(
      body: SingleChildScrollView(child: PayoutResolveView(amount: 'EGP 3,100', who: 'خالد المطيري', onConfirm: (_, _) {}, onCancel: () {})))));
  testWidgets('payouts mark paid sheet', (t) => layout(t, const {}, () => Scaffold(
      body: PayoutMarkPaidView(
          amount: 'EGP 4,200', who: 'نورا القحطاني', destination: 'EG•• 4821', method: 'تحويل بنكي', fileName: 'receipt-very-long-name-2026-11-20.pdf',
          isPdf: true, reference: TextEditingController(), onPick: () {}, onSubmit: () {}, onCancel: () {}))));
  testWidgets('payouts teacher row', (t) => layout(t, const {}, () => Scaffold(
      body: PayoutTeacherRow(name: 'نورا عبد الرحمن القحطاني الطويلة', email: 'a.very.long.teacher.email@example.com',
          methods: const ['تحويل تلقائي عبر Moyasar', 'تحويل بنكي يدوي', 'InstaPay'], accounts: 12, permission: null, onEdit: () {}))));
  for (final tab in ['admin_teachers', 'admin_settings']) {
    testWidgets('payouts tab $tab', (t) async {
      final fake = FakeApi({...a2xRoutes(), ...a2kPayoutRoutes()}, latency: const Duration(milliseconds: 10))..install();
      addTearDown(fake.uninstall);
      await expectNoLayoutErrors(t, () => ChangeNotifierProvider(create: (_) => LangProvider(storage: storage), child: const AdminPayoutsPage()),
          scaffold: false, frames: 12, act: (t) => t.tap(find.text(tab.tr).first));
    });
  }
  testWidgets('admin form (add, edit)', (t) async {
    await layout(t, const {}, () => Scaffold(body: AdminForm(provider: AdminAdminsProvider())));
    await layout(t, const {}, () => Scaffold(
        body: AdminForm(provider: AdminAdminsProvider(), existing: const {
          'id': 4, 'name': 'فهد عبد الرحمن القحطاني', 'gmail': 'a.very.long.admin.email@example.com', 'is_active': true, 'role': 'admin'})));
  });
  testWidgets('admin delete sheet', (t) => layout(t, const {}, () => Scaffold(
      body: SingleChildScrollView(
          child: AdminDeleteView(name: 'فهد عبد الرحمن القحطاني', typed: TextEditingController(), onConfirm: () {}, onCancel: () {})))));
  testWidgets('receipt sheet', (t) => layout(t, const {}, () => const Scaffold(body: SupReceiptView(url: '', subtitle: 'ريم الحربي، FT2611847'))));
}
