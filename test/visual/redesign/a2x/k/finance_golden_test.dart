// VISUAL review renders (tag visual, not a CI suite) of the super admin's finance pieces left for split k: the
// payments' reject and receipt sheets (reference rows 018-019), the store orders and review (021-023) and the
// payouts' dialogs and tabs (012-016), 390x844 and 1100x900, Arabic (English for the main ones).
//
//   flutter test test/visual/redesign/a2x/k/finance_golden_test.dart --update-goldens [--plain-name receipt]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/features/admin/sup/sup_parts_k.dart';
import 'package:flutter_education_app/features/store/manage/store_manage_pages.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart';
import '../../../../support/redesign/a2x_k_fakes.dart';
import '../../kit_golden_harness.dart';
import 'sheet_host.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

void main() {
  Future<void> render(WidgetTester tester, String name, Widget Function() build,
      {Map<String, FakeHandler>? routes, List<String> langs = const ['ar'], Future<void> Function(WidgetTester)? act}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    mockRequestPlugins();
    final fake = FakeApi(routes ?? a2kTransferRoutes(), latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(tester, name, build,
        storage: storage, sizes: _sizes, modes: const [false], langs: langs, grow: false, scaffold: false, act: act);
  }

  testWidgets('payment reject', (t) => render(
      t,
      'payment_reject',
      () => KSheetHost(
            child: SupReasonView(
              title: 'a2k_pay_reject_q'.tr.replaceAll('{name}', 'ريم الحربي'),
              line: 'a2k_pay_reject_line'.tr,
              confirmLabel: 'a2k_pay_reject_ok'.tr,
              reasons: const ['الإيصال غير واضح', 'المبلغ غير مطابق', 'لم يصلنا التحويل'],
              onConfirm: (_) {},
              onCancel: () {},
            ),
          )));
  testWidgets('payment receipt', (t) => render(
      t, 'payment_receipt', () => const KSheetHost(child: SupReceiptView(url: '', subtitle: 'ريم الحربي، FT2611847'))));
  testWidgets('store orders', (t) => render(t, 'store_orders', () => const StoreAdminHubPage(superAdmin: true), routes: a2kStoreRoutes(), langs: ['ar', 'en']));
  testWidgets('store review', (t) => render(t, 'store_review', () => const StoreAdminHubPage(superAdmin: true, initialTab: 1), routes: a2kStoreRoutes()));
  testWidgets('store reject', (t) => render(
      t,
      'store_reject',
      () => KSheetHost(
            child: SupReasonView(
              title: 'a2k_store_reject_q'.tr.replaceAll('{title}', 'ملخص قوانين نيوتن'),
              line: 'a2k_store_reject_line'.tr,
              confirmLabel: 'a2k_store_reject_ok'.tr,
              hint: 'a2k_store_reject_hint'.tr,
              onConfirm: (_) {},
              onCancel: () {},
            ),
          )));
}
