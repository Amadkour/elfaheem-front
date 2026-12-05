// Review renders of the student wallet sheets (Stu2Money sheet=buy / plan / plan+short / help), each as its own widget
// at 390x844 and 1360x900, next to D:/platform/redesign-ref/ref/student/180_* 181_* 182_* 190_*. Not a CI suite.
//
//   flutter test test/visual/redesign/sa/stu_wallet_sheets_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/payments/points/live_plan_sheet.dart';
import 'package:flutter_education_app/features/payments/points/points_api.dart';
import 'package:flutter_education_app/features/payments/points/points_wallet_page.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_test/flutter_test.dart';

import '../kit_golden_harness.dart';
import '../sd/sd_demo.dart';

LivePlan _plan({int balance = 1240}) => LivePlan.fromJson({
      'needed': true,
      'active': false,
      'price_points': 300,
      'days': 30,
      'free_minutes': 40,
      'balance': balance,
      'can_afford': balance >= 300,
      'auto_renew': true,
    });

Widget _planSheet({required LivePlan plan, required DateTime nowUtc, bool insufficient = false, VoidCallback? onSubscribe, VoidCallback? onWallet, ValueChanged<bool>? onAutoRenew}) =>
    SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxs, AppSpace.md, AppSpace.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppSheetHeader(t('باقة الاجتماعات', 'Meetings plan')),
        LivePlanView(plan: plan, nowUtc: nowUtc, insufficient: insufficient, onSubscribe: onSubscribe, onWallet: onWallet, onAutoRenew: onAutoRenew),
      ]),
    );

void main() {
  late StorageService storage;
  setUpAll(() async => storage = await kitGoldenSetUp());

  Widget sheet(Widget child) => SdArea(
        area: AppArea.money,
        child: Builder(
          builder: (context) => Align(
            alignment: Alignment.bottomCenter,
            child: Material(
              color: context.colors.cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
              child: Padding(padding: const EdgeInsets.only(top: AppSpace.md), child: child),
            ),
          ),
        ),
      );

  testWidgets('buy points', (tester) async {
    await kitRender(
        tester, 'stu_sheet_buy',
        () => sheet(TopupForm(wallet: sdWallet(), submit: (a, b, c, d) async => null, checkout: (_) async => throw 0)),
        storage: storage, modes: const [false], grow: false);
  });

  testWidgets('buy points, bank transfer', (tester) async {
    await kitRender(
      tester, 'stu_sheet_buy_transfer',
      () => sheet(TopupForm(wallet: sdWallet(), submit: (a, b, c, d) async => null, checkout: (_) async => throw 0)),
      storage: storage, modes: const [false], grow: false, langs: const ['ar'],
      act: (t) async => t.tap(find.byKey(const ValueKey('topup_form.method.bank_transfer'))),
    );
  });

  testWidgets('meetings plan', (tester) async {
    await kitRender(tester, 'stu_sheet_plan',
        () => sheet(_planSheet(plan: _plan(), nowUtc: sdNow, onSubscribe: () {}, onWallet: () {}, onAutoRenew: (_) {})),
        storage: storage, modes: const [false], grow: false);
  });

  testWidgets('meetings plan, short of points', (tester) async {
    await kitRender(
        tester, 'stu_sheet_plan_short',
        () => sheet(_planSheet(
            plan: _plan(balance: 240), nowUtc: sdNow, insufficient: true, onSubscribe: () {}, onWallet: () {}, onAutoRenew: (_) {})),
        storage: storage, modes: const [false], grow: false, langs: const ['ar']);
  });

  testWidgets('help', (tester) async {
    await kitRender(tester, 'stu_sheet_help', () => sheet(WalletHelpSheet(wallet: sdWallet())),
        storage: storage, modes: const [false], grow: false);
  });
}
