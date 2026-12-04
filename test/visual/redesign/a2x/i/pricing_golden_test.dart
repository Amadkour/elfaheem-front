// VISUAL review renders (tag visual, not a CI suite) of the super admin's pricing pages (SupPricing): fees (rates,
// the rate sheet, policy, the policy confirm), 390x844 and 1100x900, Arabic (English for the main tabs). Compare
// with D:/platform/redesign-ref/ref/super/02[4-9]*, 03[0-7]*.
//
//   flutter test test/visual/redesign/a2x/i/pricing_golden_test.dart --update-goldens [--plain-name rates]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_fee_rates.dart';
import 'package:flutter_education_app/features/admin/admin_fees_page.dart';
import 'package:flutter_education_app/features/admin/admin_payment_page.dart';
import 'package:flutter_education_app/features/admin/rewards/admin_rewards_page.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_d.dart' show SupConfirmView, SupConsequence;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../../support/fake_api.dart' show mockRequestPlugins;
import '../../../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../../../support/redesign/a2x_i_fakes.dart';
import '../../kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

/// A sheet's panel on its own (the sheet opens in the root overlay, outside the captured page).
Widget panel(Widget child, {double width = 480}) => Builder(
      builder: (context) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width, maxHeight: 760),
          child: Material(
            color: context.colors.cardBg,
            borderRadius: BorderRadius.circular(AppRadius.sheet),
            clipBehavior: Clip.antiAlias,
            child: child,
          ),
        ),
      ),
    );

void main() {
  Future<void> render(WidgetTester tester, String name, Widget Function() build,
      {List<String> langs = const ['ar'], Future<void> Function(WidgetTester)? act, bool grow = true}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    mockRequestPlugins();
    final fake = a2iInstall();
    addTearDown(fake.uninstall);
    await kitRender(tester, name, build,
        storage: storage, sizes: _sizes, langs: langs, modes: const [false], scaffold: false, act: act, grow: grow);
  }

  testWidgets('fees rates', (t) => render(t, 'fees_rates', () => const AdminFeesPage(superAdmin: true), langs: ['ar', 'en']));
  testWidgets('fees policy', (t) => render(t, 'fees_policy', () => const AdminFeesPage(superAdmin: true, initialTab: 1), langs: ['ar', 'en']));
  testWidgets('fees rate sheet', (t) => render(t, 'fees_rate_sheet', grow: false, () {
        final p = AdminFeeRatesProvider();
        return ChangeNotifierProvider.value(
          value: p..load(),
          child: Consumer<AdminFeeRatesProvider>(
            builder: (context, p, _) => !p.loaded
                ? const SizedBox()
                : panel(FeeRateSheet(
                    provider: p,
                    m: p.items[1],
                    name: 'فيزا',
                    kind: FeeRateKind.gateway,
                    base: feeExamplePrice,
                    onSave: ({double? percent, double? fixed, bool reset = false}) async => true,
                  )),
          ),
        );
      }));
  testWidgets('fees policy confirm', (t) => render(t, 'fees_policy_confirm', grow: false, () => panel(SupConfirmView(
        title: 'a2i_pol_confirm_title'.tr,
        message: 'a2i_pol_confirm_msg'.tr,
        icon: Icons.percent_rounded,
        confirmLabel: 'a2i_pol_confirm_ok'.tr,
        consequences: [
          SupConsequence('a2i_pol_split_line'.tr.replaceAll('{s}', '40').replaceAll('{t}', '60')),
          SupConsequence('الضريبة: على رسوم المنصة'),
          SupConsequence('a2i_pol_prices_change'.tr, warn: true),
        ],
        onCancel: () {},
        onConfirm: () {},
      ))));
  testWidgets('methods', (t) => render(t, 'methods', () => const AdminPaymentsPage(), langs: ['ar', 'en']));
  testWidgets('methods subs', (t) => render(t, 'methods_subs', () => const AdminPaymentsPage(initialTab: 1)));
  testWidgets('methods stop confirm', (t) => render(t, 'methods_stop', grow: false, () => panel(SupConfirmView(
        danger: true,
        icon: Icons.credit_card_rounded,
        title: 'a2i_stop_title'.tr.replaceAll('{m}', 'البطاقات'),
        message: 'a2i_stop_msg'.tr.replaceAll('{m}', 'البطاقات'),
        confirmLabel: 'a2i_stop_ok'.tr.replaceAll('{m}', 'البطاقات'),
        consequences: [
          SupConsequence('a2i_stop_gone'.tr.replaceAll('{m}', 'البطاقات'), warn: true),
          SupConsequence('a2i_stop_kept'.tr),
          SupConsequence('a2i_stop_back'.tr),
        ],
        onCancel: () {},
        onConfirm: () {},
      ))));
  testWidgets('rewards rules', (t) => render(t, 'rewards_rules', () => const AdminRewardsPage(), langs: ['ar', 'en']));
  testWidgets('rewards coupons', (t) => render(t, 'rewards_coupons', () => const AdminRewardsPage(), act: (t) async {
        await t.tap(find.text('القسائم').first);
      }));
  testWidgets('rewards points', (t) => render(t, 'rewards_points', () => const AdminRewardsPage(), act: (t) async {
        await t.tap(find.text('النقاط').first);
      }));
}
