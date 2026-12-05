// VISUAL review renders (tag visual, not a CI suite) of the admin approvals pages left for split k (reference rows
// 033-034 transfer review and reject, 037 certificates, 038 publish queue), 390x844 and 1100x900, Arabic (English
// for the main ones).
//
//   flutter test test/visual/redesign/a2x/k/approvals_golden_test.dart --update-goldens [--plain-name transfer]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/design/app_kit.dart' show AppRoleAccent;
import 'package:flutter_education_app/features/admin/sup/sup_parts_k.dart';
import 'package:flutter_education_app/features/payments/enrollment_request/teacher_transfers_provider.dart';
import 'package:flutter_education_app/features/payments/enrollment_request/teacher_transfers_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart';
import '../../../../support/redesign/a2x_k_fakes.dart';
import '../../kit_golden_harness.dart';
import 'sheet_host.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

void main() {
  Future<void> render(WidgetTester tester, String name, Widget Function() build, Map<String, FakeHandler> routes,
      {List<String> langs = const ['ar'], String role = 'admin'}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: role);
    mockRequestPlugins();
    final fake = FakeApi(routes, latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(tester, name, build, storage: storage, sizes: _sizes, modes: const [false], langs: langs, grow: false, scaffold: false);
  }

  testWidgets('transfer', (t) => render(
      t,
      'transfer',
      () => ChangeNotifierProvider(create: (_) => TeacherTransfersProvider(), child: const TeacherTransfersScreen()),
      a2kTransferRoutes(),
      langs: ['ar', 'en']));
  testWidgets('transfer reject', (t) => render(
      t,
      'transfer_reject',
      () => KSheetHost(
            role: AppRoleAccent.admin,
            child: SupReasonView(
              title: 'a2k_tr_reject_title'.tr,
              line: 'a2k_tr_reject_line'.tr,
              confirmLabel: 'a2k_tr_reject_send'.tr,
              reasons: ['transfer_reason_unclear_receipt'.tr, 'transfer_reason_amount_mismatch'.tr, 'transfer_reason_invalid_details'.tr],
              radio: true,
              framed: true,
              hint: 'a2k_tr_reject_hint'.tr,
              onConfirm: (_) {},
              onCancel: () {},
            ),
          ),
      a2kTransferRoutes()));
}
