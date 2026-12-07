// VISUAL review renders (tag visual, not a CI suite) of the super admin's General settings page (SupPlatform
// `screen=settings`): the five tabs and the save confirm sheet, 390x844 and 1100x900 (the page column beside the
// sidebar), Arabic (English for the main tab). Compare with D:/platform/redesign-ref/ref/super/04[6-9]*, 05[01]*.
//
//   flutter test test/visual/redesign/a2x/d/settings_golden_test.dart --update-goldens [--plain-name region]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_platform_settings_page.dart';
import 'package:flutter_education_app/features/admin/sup/sup_home_body.dart' show supMoney;
import 'package:flutter_education_app/features/admin/sup/sup_parts_d.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart' show mockRequestPlugins;
import '../../../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../../../support/redesign/a2x_d_fakes.dart';
import '../../kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

void main() {
  Future<void> render(WidgetTester tester, String name, Widget Function() build,
      {List<String> langs = const ['ar'], Future<void> Function(WidgetTester)? act, bool grow = true}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    mockRequestPlugins();
    final fake = a2dInstall();
    addTearDown(fake.uninstall);
    await kitRender(tester, name, build,
        storage: storage, sizes: _sizes, langs: langs, modes: const [false], scaffold: false, act: act, grow: grow);
  }

  testWidgets('accounts', (t) => render(t, 'settings_acc', () => const AdminPlatformSettingsPage(), langs: ['ar', 'en']));
  testWidgets('unsaved', (t) => render(t, 'settings_dirty', grow: false, () => const AdminPlatformSettingsPage(), act: (t) async {
        final chip = find.byKey(const ValueKey('account_fee.parent.approval'));
        if (chip.evaluate().isEmpty) return;
        await t.ensureVisible(chip);
        await t.tap(chip);
      }));
  // the sheet opens in the root overlay, outside the captured page: its panel is rendered on its own
  testWidgets('save sheet', (t) => render(t, 'settings_save', grow: false, () => Builder(
        builder: (context) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Material(
              color: context.colors.cardBg,
              borderRadius: BorderRadius.circular(AppRadius.sheet),
              child: SupConfirmView(
                title: 'a2d_save_acc_title'.tr,
                message: 'a2d_save_acc_msg'.tr,
                confirmLabel: 'a2d_save'.tr,
                consequences: [
                  SupConsequence('a2d_new_paid_approval'.tr.replaceAll('{who}', 'a2d_who_teacher'.tr).replaceAll('{fee}', supMoney(200, 'EGP'))),
                  SupConsequence('a2d_existing_kept'.tr),
                  SupConsequence('a2d_mid_signup_pay'.tr.replaceAll('{who}', 'a2d_whos_teacher'.tr), warn: true),
                ],
                onCancel: () {},
                onConfirm: () {},
              ),
            ),
          ),
        ),
      )));
  testWidgets('region', (t) => render(t, 'settings_region', () => const AdminPlatformSettingsPage(initialTab: 1)));
  testWidgets('devices', (t) => render(t, 'settings_dev', () => const AdminPlatformSettingsPage(initialTab: 2)));
  testWidgets('parents', (t) => render(t, 'settings_parents', () => const AdminPlatformSettingsPage(initialTab: 3)));
  testWidgets('study', (t) => render(t, 'settings_study', () => const AdminPlatformSettingsPage(initialTab: 4)));
}
