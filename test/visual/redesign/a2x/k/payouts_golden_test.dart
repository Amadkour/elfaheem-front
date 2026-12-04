// VISUAL review renders (tag visual, not a CI suite) of the teacher payouts' sheets and tabs redesigned in split
// A2x/k: approve (SupFinance 012), mark as paid (013), resolve (014), the teachers tab (015) and the settings (016).
// 390x844 and 1100x900. Compare with D:/platform/redesign-ref/ref/super/012-016_SupFinance_*.png.
//
//   flutter test test/visual/redesign/a2x/k/payouts_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_payouts_page.dart';
import 'package:flutter_education_app/features/admin/admin_payouts_sheets.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_e.dart' show SupConfirmView, SupConseq;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../../../support/redesign/a2x_a_fakes.dart' show a2xRoutes;
import '../../../../support/redesign/a2x_k_fakes.dart';
import '../../kit_golden_harness.dart';
import 'sheet_host.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

void main() {
  Future<void> render(WidgetTester tester, String name, Widget Function() build,
      {List<String> langs = const ['ar'], Future<void> Function(WidgetTester)? act}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    mockRequestPlugins();
    final fake = FakeApi({...a2xRoutes(), ...a2kPayoutRoutes()}, latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(tester, name, build,
        storage: storage, sizes: _sizes, modes: const [false], langs: langs, grow: false, scaffold: false, act: act);
  }

  testWidgets('teachers', (t) => render(t, 'payouts_teachers', () => const AdminPayoutsPage(),
      langs: const ['ar', 'en'], act: (t) async => t.tap(find.text('admin_teachers'.tr).first)));
  testWidgets('settings', (t) => render(t, 'payouts_settings', () => const AdminPayoutsPage(),
      act: (t) async => t.tap(find.text('admin_settings'.tr).last)));
  testWidgets('approve', (t) => render(
      t,
      'payouts_approve',
      () => KSheetHost(
            child: SupConfirmView(
              icon: Icons.send_rounded,
              tone: AppTone.brand,
              title: 'a2k_po_ap_title'.tr.replaceAll('{amount}', 'EGP 4,200').replaceAll('{who}', 'نورا القحطاني'),
              message: 'a2k_po_ap_line_auto'.tr.replaceAll('{method}', 'Moyasar'),
              consequences: [
                SupConseq('a2k_po_ap_dest'.tr.replaceAll('{dest}', 'EG•• 4821 · Moyasar'), tone: AppTone.success),
                SupConseq('a2k_po_ap_noundo'.tr, tone: AppTone.danger),
              ],
              confirmLabel: 'a2k_po_ap_ok_auto'.tr.replaceAll('{amount}', 'EGP 4,200'),
              onConfirm: () {},
              onCancel: () {},
            ),
          )));
  testWidgets('mark paid', (t) => render(
      t,
      'payouts_paid',
      () => KSheetHost(
            child: PayoutMarkPaidView(
              amount: 'EGP 4,200',
              who: 'نورا القحطاني',
              destination: 'EG•• 4821',
              method: 'تحويل بنكي',
              reference: TextEditingController(text: 'RJ-2024-118833'),
              onPick: () {},
              onSubmit: () {},
              onCancel: () {},
            ),
          )));
  testWidgets('resolve', (t) => render(
      t,
      'payouts_resolve',
      () => KSheetHost(
            child: PayoutResolveView(amount: 'EGP 3,100', who: 'خالد المطيري', onConfirm: (_, _) {}, onCancel: () {}),
          )));
}
