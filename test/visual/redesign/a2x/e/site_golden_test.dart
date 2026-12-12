// VISUAL review renders (tag visual, not a CI suite) of the super admin's website pages (group A2x-e, the reference's
// SupSite): the home page's tabs (sections, reviews, protection, theme) and its publish sheet; About & terms (about,
// privacy & terms, older versions) and the publish-version sheet. 390x844 and 1100x900, Arabic (English for the main
// states). Compare with D:/platform/redesign-ref/ref/super/07{5..9}_SupSite_* and 08{0..3}_SupSite_*.
//
//   flutter test test/visual/redesign/a2x/e/site_golden_test.dart --update-goldens [--plain-name landing]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_content_page.dart';
import 'package:flutter_education_app/features/admin/admin_legal_page.dart';
import 'package:flutter_education_app/features/admin/landing/admin_landing_page.dart';
import 'package:flutter_education_app/features/admin/landing/landing_admin_api.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_e.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../../../support/redesign/a2x_e_site_fakes.dart';
import '../../kit_golden_harness.dart';

void main() {
  Future<void> page(WidgetTester tester, String name, Widget Function() build, {bool en = false}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    mockRequestPlugins();
    final fake =FakeApi(a2eSiteRoutes(), latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(tester, 'site_$name', build,
        storage: storage,
        sizes: const [Size(390, 844), Size(1100, 900)],
        langs: en ? const ['ar', 'en'] : const ['ar'],
        modes: const [false],
        scaffold: false);
  }

  Future<void> sheet(WidgetTester tester, String name, Widget Function() build) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    await kitRender(
      tester,
      'site_$name',
      () => Builder(
        builder: (context) => Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppConfirmDialog.maxWidth + AppSpace.xxl),
            child: Material(
              color: context.colors.cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
              child: build(),
            ),
          ),
        ),
      ),
      storage: storage,
      sizes: const [Size(390, 844), Size(1100, 900)],
      langs: const ['ar'],
      modes: const [false],
      grow: false,
      scaffold: false,
    );
  }

  testWidgets('site landing', (t) => page(t, 'landing', () => const AdminLandingPage(), en: true));
  testWidgets('site reviews', (t) => page(t, 'reviews', () => const AdminLandingPage(initialTab: 1)));
  testWidgets('site protection', (t) => page(t, 'protection', () => const AdminLandingPage(initialTab: 2)));
  testWidgets('site theme', (t) => page(t, 'theme', () => const AdminLandingPage(initialTab: 3)));
  testWidgets('site publish sheet', (t) {
    final o = LandingOverview.fromJson(a2eLanding());
    return sheet(
      t,
      'publish',
      () => SupConfirmView(
        icon: Icons.rocket_launch_outlined,
        title: 'a2e_site_publish_title'.tr,
        message: 'a2e_site_publish_line'.tr,
        confirmLabel: 'a2e_site_publish_now'.tr,
        consequences: landingPublishConsequences(
          saved: o,
          rate: const LandingRateLimit(enabled: true, perMinute: 90),
          reviews: o.testimonials.reversed.toList(),
          rateDirty: true,
          listDirty: true,
          heroDirty: true,
          content: o.content,
        ),
        onConfirm: () {},
        onCancel: () {},
      ),
    );
  });
  testWidgets('site legal', (t) => page(t, 'legal', () => const AdminContentPage(), en: true));
  testWidgets('site terms', (t) => page(t, 'terms', () => const AdminContentPage(initialTab: 1)));
  testWidgets('site old', (t) => page(t, 'old', () => const AdminContentPage(initialTab: 2)));
  testWidgets('site terms sheet', (t) => sheet(
        t,
        'terms_sheet',
        () => SupConfirmView(
          icon: Icons.publish_rounded,
          title: legalPublishTitle('سياسة الخصوصية', '4'),
          message: 'يقرؤه الجميع في التطبيق فورًا، وعلى الموقع عند بنائه التالي.',
          consequences: legalPublishConsequences(from: '3', effective: DateTime(2026, 12), keepsHistory: true, affectedUsers: 20581),
          confirmLabel: legalPublishLabel('4'),
          onConfirm: _noop,
          onCancel: _noop,
        ),
      ));
}

void _noop() {}
