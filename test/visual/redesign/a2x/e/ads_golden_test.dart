// VISUAL review renders (tag visual, not a CI suite) of the super admin's ads pages, group A2x-e: the ads list (091),
// the approve / paid sheet (092), the teacher ads settings (093), the ad editor (094), the message to everyone (095)
// and its send-confirm sheet (096). 390x844 and 1100x900 (the page beside the 260 px sidebar), Arabic for every
// state, English for the pages. Compare with D:/platform/redesign-ref/ref/super/09{1..6}_SupAds_*.
//
//   flutter test test/visual/redesign/a2x/e/ads_golden_test.dart --update-goldens [--plain-name list]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_send_message_page.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_e.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_e_ads.dart';
import 'package:flutter_education_app/features/ads/admin_ad_editor_page.dart';
import 'package:flutter_education_app/features/ads/ads_pages.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../../../support/redesign/a2x_e_ads_fakes.dart';
import '../../kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

/// A sheet as it opens: the bottom sheet on a phone, the centred dialog on a wide window.
Widget _sheet(Widget child, {bool side = false}) => Builder(builder: (context) {
      final c = context.colors;
      final wide = MediaQuery.sizeOf(context).width >= 600;
      final panel = Material(
        color: c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: wide ? BorderRadius.circular(AppRadius.sheet) : const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
        ),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(child: child),
      );
      return ColoredBox(
        color: appScrimColor(context),
        child: wide
            ? Align(
                alignment: side ? AlignmentDirectional.centerEnd : Alignment.center,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.lg),
                  child: SizedBox(width: AppConfirmDialog.maxWidth + AppSpace.xxl, child: panel),
                ),
              )
            : Align(alignment: Alignment.bottomCenter, child: panel),
      );
    });

void main() {
  Future<void> render(WidgetTester tester, String name, Widget Function() build, {List<String> langs = const ['ar', 'en'], bool grow = true}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    mockRequestPlugins();
    final fake = FakeApi(a2eAdsRoutes(), latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(tester, name, build, storage: storage, sizes: _sizes, langs: langs, modes: const [false], grow: grow, scaffold: false);
  }

  testWidgets('ads list', (t) => render(t, 'ads_list', () => const AdminAdsPage()));

  testWidgets('ads approve sheet', (t) => render(
        t,
        'ads_approve',
        () => _sheet(SupAdApproveView(ad: a2eAds().first, paid: null, onPaid: (_) {}, onConfirm: () {}, onCancel: () {})),
        langs: const ['ar'],
        grow: false,
      ));

  testWidgets('ads settings sheet', (t) => render(
        t,
        'ads_settings',
        () => _sheet(
          SupAdSettingsView(
            currency: 'EGP',
            enabled: true,
            approval: true,
            price: TextEditingController(text: '15'),
            days: TextEditingController(text: '30'),
            onEnabled: (_) {},
            onApproval: (_) {},
            onSave: () {},
            onCancel: () {},
          ),
          side: true,
        ),
        langs: const ['ar'],
        grow: false,
      ));

  testWidgets('ads editor', (t) => render(
        t,
        'ads_editor',
        () => AdminAdEditorPage(ad: a2eAds()[1], courses: const [{'id': 21, 'title': 'الفيزياء ٣ ث'}]),
      ));

  testWidgets('ads broadcast', (t) => render(t, 'ads_broadcast', () => const AdminSendMessagePage()));

  testWidgets('ads send confirm', (t) => render(
        t,
        'ads_send',
        () => _sheet(SupConfirmView(
          icon: Icons.send_rounded,
          title: 'ترسل الرسالة إلى 15840 شخصًا الآن؟',
          message: '«الفصل الثاني يبدأ الأحد»، نافذة مع زر',
          consequences: const [
            SupConseq('تظهر النافذة مرة واحدة، عند أول فتح للتطبيق', tone: AppTone.info),
            SupConseq('يعمل الإرسال في الخلفية، والجمهور الكبير يستغرق بضع دقائق', tone: AppTone.info),
          ],
          confirmLabel: 'إرسال إلى 15840',
          onConfirm: () {},
          onCancel: () {},
        )),
        langs: const ['ar'],
        grow: false,
      ));
}
