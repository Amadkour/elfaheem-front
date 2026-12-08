// VISUAL review renders (tag visual, not a CI suite) of the super admin's Analytics (AdminAnalyticsPage) with demo
// data near the reference's numbers: 390x844 and 1100x900 (the page column beside the sidebar), Arabic for every
// state, English for the main one. Compare with D:/platform/redesign-ref/ref/super/005–008_SupHome_*.png.
//
//   flutter test test/visual/redesign/a2x/a/analytics_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/admin/admin_analytics_page.dart';
import 'package:flutter_education_app/features/admin/admin_recs_page.dart' show RecsWeightsView;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../../../support/redesign/a2x_a_fakes.dart';
import '../../kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

Future<void> _tab(WidgetTester t, String ar, String en) async {
  final f = find.text(ar);
  await t.tap((f.evaluate().isNotEmpty ? f : find.text(en)).last);
}

void main() {
  Future<void> page(WidgetTester tester, String name, {String? ar, String? en, List<String> langs = const ['ar'], bool extra = false}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    mockRequestPlugins();
    final fake = FakeApi(a2xRoutes(), latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(
      tester,
      name,
      () => AdminAnalyticsPage(data: a2xHome(extra: extra)),
      storage: storage,
      sizes: _sizes,
      langs: langs,
      modes: const [false],
      scaffold: false,
      act: ar == null ? null : (t) => _tab(t, ar, en!),
    );
  }

  testWidgets('growth', (t) => page(t, 'a2a_analytics_growth', langs: const ['ar', 'en']));
  testWidgets('money', (t) => page(t, 'a2a_analytics_money', ar: 'المال', en: 'Money'));
  testWidgets('usage', (t) => page(t, 'a2a_analytics_usage', ar: 'الاستخدام', en: 'Usage'));

  // with the overview's optional `analytics`: the reference's own sections
  testWidgets('full growth', (t) => page(t, 'a2a_analytics_full_growth', extra: true));
  testWidgets('full money', (t) => page(t, 'a2a_analytics_full_money', extra: true, ar: 'المال', en: 'Money'));
  testWidgets('full usage', (t) => page(t, 'a2a_analytics_full_usage', extra: true, ar: 'الاستخدام', en: 'Usage'));

  testWidgets('weights sheet', (tester) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'super-admin');
    await kitRender(
      tester,
      'a2a_analytics_weights',
      () => Builder(
        builder: (context) => Align(
          alignment: AlignmentDirectional.centerEnd,
          child: SizedBox(
            width: 390,
            child: Material(
              color: Theme.of(context).colorScheme.surface,
              child: RecsWeightsView(
                weights: const {'similar_students': .4, 'content': .3, 'same_teacher': .2, 'popularity': .1},
                onWeight: (_, _) {},
                onReset: () {},
                onSave: () {},
                onCancel: () {},
              ),
            ),
          ),
        ),
      ),
      storage: storage,
      sizes: const [Size(390, 844)],
      modes: const [false],
      grow: false,
    );
  });
}
