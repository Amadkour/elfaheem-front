// VISUAL review renders (tag visual, not a CI suite) of the super admin's home (SupHomeBody) with demo data near the
// reference's numbers: 390x844 (phone) and 1100x900 (the content beside the 260 px sidebar of a 1360 window), Arabic
// and English, light. Compare with D:/platform/redesign-ref/ref/super/001_SupHome_screen-home.{phone,web}.png.
//
//   flutter test test/visual/redesign/a2/sup_home_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_keyboard.dart' show AppCommandPaletteScope;
import 'package:flutter_education_app/features/admin/admin_home_body.dart';
import 'package:flutter_education_app/features/admin/admin_home_data.dart';
import 'package:flutter_education_app/features/admin/admin_income_breakdown.dart';
import 'package:flutter_education_app/features/admin/sup/sup_home_body.dart' show SupJobsSheetView;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../../support/redesign/a2_fakes.dart';
import '../kit_golden_harness.dart';

void main() {
  testWidgets('a2 sup home', (tester) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    final data = AdminHomeData.fromOverview(a2Overview());
    final actions = AdminHomeActions(
      openAlert: (_) {},
      openStudents: () {},
      openIncome: () {},
      openViewAs: () {},
      openAnalytics: () {},
      openLedger: () {},
      openAssistant: () {},
      inviteAdmin: () {},
      buildRelease: () {},
      sendMessage: () {},
    );
    await kitRender(
      tester,
      'a2_sup_home',
      () => AppCommandPaletteScope(
        onOpen: () {},
        child: AdminHomeBody(
        data: data,
        name: 'م. سلطان',
        pendingPayouts: 7,
        assistant: a2Assistant(),
        actions: actions,
        updatedAt: DateTime.now().subtract(const Duration(minutes: 1)),
        ),
      ),
      storage: storage,
      sizes: const [Size(390, 844), Size(1100, 900)],
      modes: const [false],
      scaffold: false,
    );
  });

  testWidgets('a2 sup income sheet', (tester) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    await kitRender(
      tester,
      'a2_sup_income',
      () => Builder(
        builder: (context) => Align(
          alignment: AlignmentDirectional.centerEnd,
          child: SizedBox(
            width: MediaQuery.sizeOf(context).width < 500 ? 390 : 520,
            child: Material(
              color: Theme.of(context).colorScheme.surface,
              child: IncomeBreakdownView(data: a2IncomeBreakdown(), onExport: () {}, onLedger: () {}),
            ),
          ),
        ),
      ),
      storage: storage,
      sizes: const [Size(390, 1500), Size(1100, 1400)],
      modes: const [false],
      grow: false,
      scaffold: false,
    );
  });

  testWidgets('a2 sup jobs sheet', (tester) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    await kitRender(
      tester,
      'a2_sup_jobs',
      () => Builder(
        builder: (context) => Material(
          color: Theme.of(context).colorScheme.surface,
          child: SupJobsSheetView(
            byKind: const {'outbox': 2, 'schedule_run': 1},
            total: 3,
            jobs: const [
              {'id': 'outbox:1', 'kind': 'outbox', 'title': 'إرسال بريد التحقق', 'reason': 'انتهت مهلة الاتصال', 'failed_at': '2026-12-01T13:12:00Z', 'count': 2, 'can_retry': true, 'detail': 'SMTP timeout'},
              {'id': 'export:9', 'kind': 'export', 'title': 'تصدير مجدول: تقرير الحضور الأسبوعي', 'reason': 'الملف أكبر من الحد المسموح', 'count': 1, 'can_retry': true, 'detail': 'File too large'},
            ],
            onRetry: (_) async {},
            onClose: () {},
          ),
        ),
      ),
      storage: storage,
      sizes: const [Size(390, 844)],
      modes: const [false],
      grow: false,
      scaffold: false,
    );
  });
}
