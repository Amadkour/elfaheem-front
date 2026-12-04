// Group A2x, split a (super admin analytics and money pages): every rebuilt page and sheet at 320x640 and 1400x900,
// ar / en, text x1.3 (no layout error), over the demo data of test/support/redesign/a2x_a_fakes.dart.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/admin/admin_analytics_page.dart';
import 'package:flutter_education_app/features/admin/admin_money_p8.dart' show AdminMoneyPage, RefundSheet;
import 'package:flutter_education_app/features/admin/admin_payouts_page.dart';
import 'package:flutter_education_app/features/admin/admin_recs_page.dart' show RecsWeightsView;
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/admin/admin_finance_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../support/fake_api.dart';
import '../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../support/redesign/a2x_a_fakes.dart';
import '../layout_harness.dart';

void main() {
  late StorageService storage;

  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);

  setUp(() async {
    storage = await a1SignIn(role: 'super-admin');
    mockRequestPlugins();
    AppConfig.lang = 'ar';
    final fake = FakeApi(a2xRoutes(), latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
  });

  Widget host(Widget child) => MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => MyAuthProvider(storage: storage)),
          ChangeNotifierProvider(create: (_) => LangProvider(storage: storage)),
        ],
        child: child,
      );

  Future<void> layout(WidgetTester tester, Widget Function() page, {Future<void> Function(WidgetTester t)? act}) =>
      expectNoLayoutErrors(tester, () => host(page()), scaffold: false, frames: 12, act: act);

  Future<void> Function(WidgetTester) tab(String ar, String en) => (t) async {
        final f = find.text(AppConfig.lang == 'ar' ? ar : en);
        await t.tap(f.last, warnIfMissed: false);
        for (var i = 0; i < 8; i++) {
          await t.pump(const Duration(milliseconds: 50));
        }
      };

  testWidgets('analytics growth', (t) => layout(t, () => AdminAnalyticsPage(data: a2xHome())));
  testWidgets('analytics money', (t) => layout(t, () => AdminAnalyticsPage(data: a2xHome()), act: tab('المال', 'Money')));
  testWidgets('analytics usage', (t) => layout(t, () => AdminAnalyticsPage(data: a2xHome()), act: tab('الاستخدام', 'Usage')));
  testWidgets('recs weights sheet', (t) => layout(
        t,
        () => Material(
          child: RecsWeightsView(
            weights: const {'similar_students': .4, 'content': .3, 'same_teacher': .2, 'popularity': .1},
            onWeight: (_, _) {},
            onReset: () {},
            onSave: () {},
            onCancel: () {},
          ),
        ),
      ));
  testWidgets('money ledger', (t) => layout(t, () => const AdminMoneyPage(initialTab: 2, superAdmin: true)));
  testWidgets('refund sheet', (t) => layout(
        t,
        () => const Material(child: RefundSheet(paymentId: 48199, remaining: 240, currency: 'EGP', superAdmin: true)),
      ));
  testWidgets('payout requests', (t) => layout(t, () => const AdminPayoutsPage()));
  testWidgets('payments pending', (t) => layout(t, () => const AdminFinancePage()));
}
