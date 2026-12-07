// VISUAL review renders (tag visual, not a CI suite) of the super admin's Sign-in settings (SupPlatform
// `screen=auth`): the page, the channel check sheet and the sign-in-methods confirm, 390x844 and 1100x900, Arabic
// (English for the page). Compare with D:/platform/redesign-ref/ref/super/05[89]*, 060*.
//
//   flutter test test/visual/redesign/a2x/d/auth_golden_test.dart --update-goldens [--plain-name check]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_auth_settings_page.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_d.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart' show mockRequestPlugins;
import '../../../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../../../support/redesign/a2x_d_fakes.dart';
import '../../kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

void main() {
  Future<void> render(WidgetTester tester, String name, Widget Function() build,
      {List<String> langs = const ['ar'], bool grow = true}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    mockRequestPlugins();
    final fake = a2dInstall(a2dAuthRoutes());
    addTearDown(fake.uninstall);
    await kitRender(tester, name, build,
        storage: storage, sizes: _sizes, langs: langs, modes: const [false], scaffold: false, grow: grow);
  }

  // a sheet opens in the root overlay, outside the captured page: its panel is rendered on its own
  Widget panel(Widget Function(BuildContext) child) => Builder(
        builder: (context) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Material(
              color: context.colors.cardBg,
              borderRadius: BorderRadius.circular(AppRadius.sheet),
              child: child(context),
            ),
          ),
        ),
      );

  testWidgets('page', (t) => render(t, 'auth', () => const AdminAuthSettingsPage(), langs: ['ar', 'en']));

  testWidgets('check sheet', (t) => render(t, 'auth_check', grow: false, () => panel((_) => AuthChannelCheckView(
        name: 'verify_way_email'.tr,
        icon: Icons.mail_outline_rounded,
        ready: true,
        link: false,
        channels: {for (final w in const ['telegram', 'email', 'whatsapp', 'sms']) w: 'verify_way_$w'.tr},
        channel: 'email',
        onChannel: (_) {},
        to: TextEditingController(text: 'admin@example.test'),
        email: true,
        onSend: () {},
        onClose: () {},
      ))));
  testWidgets('login confirm', (t) => render(t, 'auth_login_confirm', grow: false, () => panel((_) => SupConfirmView(
        title: 'a2d_auth_login_q'.tr,
        message: 'a2d_auth_login_note'.tr,
        icon: Icons.key_rounded,
        confirmLabel: 'تأكيد التغيير',
        consequences: [
          SupConsequence('a2d_auth_login_c1'.tr, warn: true),
          SupConsequence('a2d_auth_login_c2'.tr),
        ],
        onCancel: () {},
        onConfirm: () {},
      ))));
}
