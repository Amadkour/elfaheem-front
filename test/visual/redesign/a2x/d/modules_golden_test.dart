// VISUAL review renders (tag visual, not a CI suite) of the super admin's Modules page (SupPlatform
// `screen=modules`): the four tabs and the emergency-stop confirm sheet, 390x844 and 1100x900, Arabic (English for
// the main tab). Compare with D:/platform/redesign-ref/ref/super/05[2-7]*.
//
//   flutter test test/visual/redesign/a2x/d/modules_golden_test.dart --update-goldens [--plain-name kill]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/modules/admin_modules_page.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_d.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart' show mockRequestPlugins;
import '../../../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../../../support/redesign/a2x_d_fakes.dart';
import '../../kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

void main() {
  Future<void> render(WidgetTester tester, String name, Widget Function() build,
      {List<String> langs = const ['ar'], bool grow = true, bool root = false, Future<void> Function(WidgetTester)? act}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    mockRequestPlugins();
    final fake = a2dInstall(a2dModuleRoutes());
    addTearDown(fake.uninstall);
    await kitRender(tester, name, build,
        storage: storage, sizes: _sizes, langs: langs, modes: const [false], scaffold: false, grow: grow, root: root, act: act);
  }

  testWidgets('modules', (t) => render(t, 'modules_mod', () => const AdminModulesPage(), langs: ['ar', 'en']));
  testWidgets('features', (t) => render(t, 'modules_feat', () => const AdminModulesPage(initialTab: 1)));
  testWidgets('feature sheet', (t) => render(t, 'modules_feat_sheet', () => const AdminModulesPage(initialTab: 1),
      grow: false, root: true, act: (t) async {
        final row = find.byKey(const ValueKey('features.row.student_tab_games'), skipOffstage: false);
        // the list is lazy: the search brings the row up
        await t.enterText(find.byType(EditableText).first, 'student_tab_games');
        await t.pump(const Duration(milliseconds: 400));
        await t.ensureVisible(row);
        await t.tap(row);
        await t.pump(const Duration(milliseconds: 600));
      }));
  testWidgets('unsaved', (t) => render(t, 'modules_dirty', () => const AdminModulesPage(), grow: false, act: (t) async {
        final sw = find.byKey(const ValueKey('modules.on.self_learning'), skipOffstage: false);
        await t.ensureVisible(sw);
        await t.tap(sw);
      }));
  testWidgets('kill', (t) => render(t, 'modules_kill', () => const AdminModulesPage(initialTab: 2)));
  testWidgets('ai', (t) => render(t, 'modules_ai', () => const AdminModulesPage(initialTab: 3)));
  // the sheet opens in the root overlay, outside the captured page: its panel is rendered on its own
  testWidgets('kill sheet', (t) => render(t, 'modules_kill_sheet', grow: false, () => Builder(
        builder: (context) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Material(
              color: context.colors.cardBg,
              borderRadius: BorderRadius.circular(AppRadius.sheet),
              child: SupConfirmView(
                title: supKillQuestion('a2d_kill_payments'.tr),
                message: 'a2d_kill_payments_d'.tr,
                icon: Icons.bolt_rounded,
                danger: true,
                typeWord: 'a2d_kill_word'.tr,
                typed: 'a2d_kill_word'.tr.substring(0, 3),
                confirmLabel: 'a2d_kill_now'.tr,
                consequences: [
                  SupConsequence('a2d_kill_c1'.tr, warn: true),
                  SupConsequence('a2d_kill_c2'.tr, warn: true),
                  SupConsequence('a2d_kill_c3'.tr),
                ],
                onCancel: () {},
                onConfirm: () {},
              ),
            ),
          ),
        ),
      )));
}
