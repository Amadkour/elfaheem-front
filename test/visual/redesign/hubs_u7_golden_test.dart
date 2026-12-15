// VISUAL review renders of the content manager (U7) against D:/platform/redesign-ref/ref/admin/032, 038-042 and the
// SupPlatform modules: 390x844 and 1360x900, ar / en, light / dark. Not a CI suite.
//
//   flutter test test/visual/redesign/hubs_u7_golden_test.dart --update-goldens [--plain-name reminders]
@Tags(['visual'])
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/admin/admin_providers.dart' show AdminPendingPayoutsProvider;
import 'package:flutter_education_app/features/admin/admin_services_hub.dart';
import 'package:flutter_education_app/features/admin/content/content_bank_page.dart';
import 'package:flutter_education_app/features/admin/content/content_form_page.dart';
import 'package:flutter_education_app/features/admin/content/content_history_page.dart';
import 'package:flutter_education_app/features/admin/content/content_import_page.dart';
import 'package:flutter_education_app/features/admin/content/content_words.dart';
import 'package:flutter_education_app/features/admin/content/question_reports_page.dart';
import 'package:flutter_education_app/features/admin/modules/admin_modules_page.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/hubs/admin_content.dart';
import 'package:flutter_education_app/features/payments/enrollment_request/teacher_transfers_provider.dart';
import 'package:flutter_education_app/features/profile/compalints/complaint_provider.dart';
import 'package:flutter_education_app/features/profile/teacher/switch_device_requests/teacher_device_requests_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../support/fake_api.dart';
import '../../support/hubs_u7_fakes.dart';
import '../../support/redesign/a1_fakes.dart';
import '../../support/redesign/a2x_d_fakes.dart';
import '../../support/redesign/p6_adm_fakes.dart';
import 'kit_golden_harness.dart';

void main() {
  Future<void> render(WidgetTester t, String name, Widget Function(StorageService) page,
      {String role = 'admin', String? tapWide, Map<String, FakeHandler> routes = const {}, Future<void> Function(WidgetTester)? act}) async {
    await kitGoldenSetUp();
    final storage = await a1SignIn(role: role);
    u7Strings();
    mockRequestPlugins();
    final fake = FakeApi({...a1Routes(), ...p6HubRoutes(), ...p6ApprovalRoutes(), ...a2dModuleRoutes(), ...u7Routes(), ...routes}, latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(
      t,
      'u7_$name',
      () => MultiProvider(providers: [
        ChangeNotifierProvider(create: (_) => MyAuthProvider(storage: storage)..loadCachedUser()),
        ChangeNotifierProvider(create: (_) => AdminPendingPayoutsProvider()),
        ChangeNotifierProvider(create: (_) => TeacherTransfersProvider()),
        ChangeNotifierProvider(create: (_) => TeacherDeviceRequestsProvider()),
        ChangeNotifierProvider(create: (_) => ComplaintProvider()),
      ], child: page(storage)),
      storage: storage,
      scaffold: false,
      root: true,
      act: (t) async {
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        if (tapWide != null) {
          final f = find.byKey(ValueKey(tapWide));
          if (f.evaluate().isNotEmpty) {
            await t.ensureVisible(f);
            await t.pump();
            await t.tap(f, warnIfMissed: false);
          }
        }
        await act?.call(t);
      },
    );
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 8));
  }

  testWidgets('tiles', (t) => render(t, 'tiles', (_) => const AdminServicesHub(groupId: 'learning')));
  testWidgets('reminders list', (t) => render(t, 'reminders', (_) => const ContentBankPage.reminders()));
  testWidgets('reminder hadith', (t) => render(t, 'hadith', (_) => const ContentBankPage.reminders(), tapWide: 'content.row.reminders.13'));
  testWidgets('quran notes', (t) => render(t, 'notes', (_) => const ContentBankPage.quranNotes(), tapWide: 'content.row.quranNotes.31'));
  testWidgets('nahw rules', (t) => render(t, 'nahw', (_) => const ContentBankPage.nahw()));
  testWidgets('form reminder', (t) => render(t, 'form_reminder', (_) => ContentFormPage(bank: ContentBank.reminders, lookups: ContentLookups(), row: ContentRow(u7Ayah()))));
  testWidgets('form lesson', (t) => render(t, 'form_lesson', (_) => ContentFormPage(bank: ContentBank.nahwLessons, lookups: ContentLookups(), row: ContentRow(u7Lesson()))));
  testWidgets('import check', (t) => render(t, 'import', (_) => const ContentImportPage(bank: ContentBank.reminders), routes: {
        'POST /api/v1/admin/content/reminders/import': (_) => {
              'rows': 4, 'ok': 2, 'created': 0, 'pending': 1, //
              'errors': [{'row': 4, 'field': 'surah', 'why': 'duplicate'}, {'row': 5, 'field': 'source_ref', 'why': 'empty'}],
              'preview': [{...u7Ayah(), 'id': null}, {...u7Hadith(), 'id': null}],
            },
      }, act: (t) async {
        t.state<ContentImportPageState>(find.byType(ContentImportPage)).takeFile('reminders.xlsx', Uint8List.fromList([1]));
        await t.pump(const Duration(milliseconds: 100));
      }));
  testWidgets('history', (t) => render(t, 'history', (_) => const ContentHistoryPage(), tapWide: 'content.rev.91'));
  testWidgets('reports list', (t) => render(t, 'reports', (_) => const QuestionReportsPage()));
  testWidgets('report open', (t) => render(t, 'report', (_) => const QuestionReportsPage(openId: 41)));
  testWidgets('modules', (t) => render(t, 'modules', (_) => const AdminModulesPage(), role: 'super-admin'));
  testWidgets('packages', (t) => render(t, 'packages', (_) => const AdminServicesHub(groupId: 'approvals'), role: 'super-admin', tapWide: 'inbox.package-11'));
}
