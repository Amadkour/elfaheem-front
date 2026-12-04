// VISUAL review renders (tag visual, not a CI suite) of the super admin's releases pages (group A2x-e) with demo data
// near the reference's numbers: 390x844 and 1100x900, Arabic (English for the main states). Compare with
// D:/platform/redesign-ref/ref/super/08{4..9}_SupReleases_* and 090_*.
//
//   flutter test test/visual/redesign/a2x/e/rel_golden_test.dart --update-goldens [--plain-name versions]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_app_versions_page.dart';
import 'package:flutter_education_app/features/admin/admin_update_policy.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_e.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../../../support/redesign/a2x_e_rel_fakes.dart';
import '../../kit_golden_harness.dart';

/// A sheet as it opens: a bottom sheet on a phone, a centred dialog on a wide window, over the scrim.
Widget sheetFrame(Widget child) => Builder(builder: (context) {
      final c = context.colors;
      final wide = MediaQuery.sizeOf(context).width >= 600;
      return ColoredBox(
        color: appScrimColor(context),
        child: Align(
          alignment: wide ? Alignment.center : Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: wide ? 488 : double.infinity),
            child: Material(
              color: c.cardBg,
              borderRadius: wide ? BorderRadius.circular(28) : const BorderRadius.vertical(top: Radius.circular(28)),
              child: child,
            ),
          ),
        ),
      );
    });

void main() {
  Future<void> render(WidgetTester tester, String name, Widget Function() build,
      {bool en = false, bool grow = true, Map<String, FakeHandler> routes = const {}}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    final fake = FakeApi({
      'GET /app/': (_) => a2eRelHistory(),
      'GET /api/app/': (_) => a2eRelHistory(),
      ...routes,
    }, latency: const Duration(milliseconds: 10))
      ..install();
    addTearDown(fake.uninstall);
    await kitRender(tester, name, build,
        storage: storage,
        sizes: const [Size(390, 844), Size(1100, 900)],
        langs: en ? const ['ar', 'en'] : const ['ar'],
        modes: const [false],
        grow: grow,
        scaffold: false);
  }

  testWidgets('rel versions', (t) async {
    await render(t, 'rel_versions', () => AdminAppVersionsPage(provider: AdminUpdatePolicyProvider()..items = a2eRelPolicies()), en: true);
  });

  testWidgets('rel prompt', (t) async {
    final all = a2eRelPolicies();
    await render(
      t,
      'rel_prompt',
      () => UpdatePolicyEditorPage(
        policy: all.first,
        all: all,
        history: a2eRelHistory(),
        onSave: (_) async => null,
        onSaveFor: (_, _) async => null,
      ),
      en: true,
    );
  });

  testWidgets('rel force sheet', (t) async {
    await render(
      t,
      'rel_force',
      () => sheetFrame(SupConfirmView(
        icon: Icons.lock_outline_rounded,
        danger: true,
        title: 'تخلي 3.8.0 إصدار إجباري؟',
        message: 'كل من على أندرويد بإصدار أقدم بيتوقف التطبيق عنده لين يحدّث.',
        consequences: const [
          SupConseq('اللي على إصدار أقدم من 3.8.0 بيتحجبون أول ما يفتحون التطبيق', tone: AppTone.danger),
          SupConseq('ما يقدرون يأجلون الرسالة، لازم يحدّثون'),
          SupConseq('الأفضل تسويه بعد آخر حصة في اليوم', tone: AppTone.success),
        ],
        confirmLabel: 'إيه، خله إجباري',
        onConfirm: () {},
        onCancel: () {},
      )),
      grow: false,
    );
  });
}
