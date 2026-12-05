// VISUAL review renders (tag visual, not a CI suite) of the super admin's admins sheets redesigned in split A2x/k:
// add an admin (SupAdmins 039), delete (040), reset two-step verification (041), the View-as question (045) and the
// exam feedback settings (no reference row).
// 390x844 and 1100x900. Compare with D:/platform/redesign-ref/ref/super/039-045_SupAdmins_*.png.
//
//   flutter test test/visual/redesign/a2x/k/admins_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_admins_page.dart';
import 'package:flutter_education_app/features/admin/admin_feedback_settings.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_e.dart' show SupConfirmView, SupConseq;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart' show a1SignIn, a1Routes;
import '../../kit_golden_harness.dart';
import '../../../../ui/admin_ds/cfg_support.dart' show cfgRoutes;
import 'sheet_host.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

void main() {
  Future<void> render(WidgetTester tester, String name, Widget Function() build,
      {List<String> langs = const ['ar'], Map<String, FakeHandler>? routes}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    mockRequestPlugins();
    final fake = FakeApi(routes ?? a1Routes(), latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(tester, name, build,
        storage: storage, sizes: _sizes, modes: const [false], langs: langs, grow: false, scaffold: false);
  }

  testWidgets('invite', (t) => render(t, 'admins_invite', () => KSheetHost(child: AdminForm(provider: AdminAdminsProvider())),
      langs: const ['ar', 'en']));
  testWidgets('edit', (t) => render(
      t,
      'admins_edit',
      () => KSheetHost(
            child: AdminForm(provider: AdminAdminsProvider(), existing: const {
              'id': 4,
              'name': 'فهد القحطاني',
              'gmail': 'fahd@example.com',
              'username': 'fahd',
              'is_active': true,
              'role': 'admin',
            }),
          )));
  testWidgets('delete', (t) => render(
      t,
      'admins_delete',
      () => KSheetHost(
            child: AdminDeleteView(name: 'فهد القحطاني', typed: TextEditingController(text: 'فهد القحطا'), onConfirm: () {}, onCancel: () {}),
          )));
  testWidgets('mfa reset', (t) => render(
      t,
      'admins_mfa',
      () => const KSheetHost(
            child: SupConfirmView(
              icon: Icons.lock_outline_rounded,
              tone: AppTone.info,
              title: 'تعيد ضبط التحقق بخطوتين لـ "نورة السالم"؟',
              message: 'التطبيق المربوط وأكواد الاسترداد هيتمسحوا وهيخرج من كل الأجهزة. ولو دوره محتاج التحقق، هيظبطه تاني في الدخول الجاي.',
              consequences: [SupConseq('اعملها بس بعد ما تتأكد من هويته بمكالمة أو وش لوش')],
              confirmLabel: 'إعادة الضبط',
              onConfirm: _none,
              onCancel: _none,
            ),
          )));
  testWidgets('view as confirm', (t) => render(
      t,
      'viewas_confirm',
      () => KSheetHost(
            child: SupConfirmView(
              icon: Icons.visibility_outlined,
              tone: AppTone.warning,
              title: 'a2k_va_title'.tr.replaceAll('{name}', 'ريم الحربي'),
              message: 'a2k_va_line'.tr,
              consequences: [SupConseq('a2k_va_c1'.tr, tone: AppTone.success), SupConseq('a2k_va_c2'.tr)],
              confirmLabel: 'a2k_va_ok'.tr.replaceAll('{name}', 'ريم'),
              onConfirm: () {},
              onCancel: () {},
            ),
          )));
  testWidgets('feedback settings', (t) => render(t, 'feedback_settings', () => const AdminFeedbackSettingsPage(),
      routes: {...a1Routes(), ...cfgRoutes()}, langs: const ['ar', 'en']));
}

void _none() {}
