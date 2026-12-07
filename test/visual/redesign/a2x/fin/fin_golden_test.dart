// VISUAL review renders (tag visual, not a CI suite): every state of SupFinance, SupPricing and SupAdmins, one golden
// per reference row and named after it (`010_refund`, …): 390x844 and 1100x900 (the page column beside the 260 px
// sidebar of a 1360 window), Arabic. Sheets are opened by tapping the page's own controls and captured from the root
// overlay. Compare with D:/platform/redesign-ref/ref/super/<nnn>_*.png.
//
//   flutter test test/visual/redesign/a2x/fin/fin_golden_test.dart --update-goldens [--plain-name 012]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_switch.dart';
import 'package:flutter_education_app/features/admin/admin_admins_page.dart';
import 'package:flutter_education_app/features/admin/admin_fees_page.dart';
import 'package:flutter_education_app/features/admin/admin_finance_page.dart';
import 'package:flutter_education_app/features/admin/admin_money_p8.dart';
import 'package:flutter_education_app/features/admin/admin_payment_page.dart';
import 'package:flutter_education_app/features/admin/admin_payouts_page.dart';
import 'package:flutter_education_app/features/admin/admin_view_as_page.dart';
import 'package:flutter_education_app/features/admin/governance/admin_roles_page.dart';
import 'package:flutter_education_app/features/admin/rewards/admin_rewards_page.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_fin.dart';
import 'package:flutter_education_app/features/store/manage/store_manage_pages.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../../../support/redesign/fin_fakes.dart';
import '../../kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Taps the n-th widget with [text] (or [icon]) after bringing it into view.
Future<void> tapText(WidgetTester t, String text, {bool last = false}) => tapOn(t, find.text(text), last: last);

Future<void> tapOn(WidgetTester t, Finder f, {bool last = false}) async {
  // a row a lazy list has not built yet
  for (var i = 0; i < 20 && f.evaluate().isEmpty; i++) {
    await t.drag(find.byType(Scrollable).first, const Offset(0, -300), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 50));
  }
  var one = last ? f.last : f.first;
  final hit = f.hitTestable();
  if (hit.evaluate().isNotEmpty) {
    one = last ? hit.last : hit.first; // already on screen: no scroll, the hero stays in the picture
  } else {
    await t.ensureVisible(one);
  }
  await _settle(t);
  await t.tap(one, warnIfMissed: false);
  await _settle(t);
}

void main() {
  void state(String name, Widget Function() build, {Future<void> Function(WidgetTester)? act, bool sheet = false}) {
    testWidgets(name, (tester) async {
      final storage = await kitGoldenSetUp();
      await a1SignIn(role: 'super-admin');
      mockRequestPlugins();
      final fake = finInstall();
      addTearDown(fake.uninstall);
      await kitRender(tester, name, build,
          storage: storage,
          sizes: _sizes,
          langs: const ['ar'],
          modes: const [false],
          scaffold: false,
          grow: !sheet,
          root: sheet,
          act: act);
    });
  }

  // SupFinance
  Widget money() => const AdminMoneyPage(initialTab: 2, superAdmin: true);
  Widget payouts() => const AdminPayoutsPage();
  Widget payments({int tab = 0}) => AdminFinancePage(initialTab: tab);
  Widget store({int tab = 0}) => StoreAdminHubPage(superAdmin: true, initialTab: tab);
  state('009_money', money);
  state('010_refund', () => payments(tab: 1), sheet: true, act: (t) => tapOn(t, find.byTooltip('استرداد')));
  state('011_payouts', payouts);
  state('012_approve', payouts, sheet: true, act: (t) => tapOn(t, find.byTooltip('موافقة وإرسال')));
  state('013_paid', payouts, sheet: true, act: (t) async {
    await tapOn(t, find.byType(FinMenu).at(3));
    await tapText(t, 'تحديد كمدفوع (يدويًا)', last: true);
  });
  state('014_resolve', payouts, sheet: true, act: (t) => tapText(t, 'تسوية'));
  state('015_payouts_teachers', payouts, act: (t) => tapText(t, 'المعلمون', last: true));
  state('016_payouts_settings', payouts, act: (t) => tapText(t, 'الإعدادات', last: true));
  state('017_payments', payments);
  state('018_payments_reject', payments, sheet: true, act: (t) => tapText(t, 'رفض'));
  state('019_receipt', payments, sheet: true, act: (t) => tapOn(t, find.byTooltip('عرض الإيصال')));
  state('020_payments_history', () => payments(tab: 1), act: (t) async {
    await tapText(t, 'الفلاتر');
    await tapText(t, '30 يومًا', last: true);
    await tapText(t, 'تطبيق');
  });
  state('021_store', store);
  state('022_store_review', () => store(tab: 1));
  state('023_store_reject', () => store(tab: 1), sheet: true, act: (t) => tapText(t, 'رفض'));

  // SupPricing
  Widget fees({int tab = 0}) => AdminFeesPage(superAdmin: true, initialTab: tab);
  Widget methods({int tab = 0}) => AdminPaymentsPage(initialTab: tab);
  Widget rewards() => const AdminRewardsPage();
  state('024_fees', fees);
  state('025_fee_rate', fees, sheet: true, act: (t) => tapOn(t, find.byTooltip('تعديل فيزا')));
  Future<void> policyDraft(WidgetTester t) async {
    await tapText(t, 'على سعر الدورة كاملًا');
  }

  state('026_fees_policy', () => fees(tab: 1), act: policyDraft);
  state('027_policy_confirm', () => fees(tab: 1), sheet: true, act: (t) async {
    await policyDraft(t);
    await tapText(t, 'حفظ السياسة');
  });
  state('028_methods', methods);
  state('029_method_stop', methods, sheet: true, act: (t) => tapOn(t, find.byType(AppSwitch)));
  state('030_subs', () => methods(tab: 1));
  state('031_subs_required', () => methods(tab: 1), sheet: true, act: (t) => tapOn(t, find.byType(AppSwitch)));
  state('032_rewards', rewards);
  state('033_rule', rewards, sheet: true, act: (t) => tapText(t, 'تعديل القاعدة'));
  state('034_coupons', rewards, act: (t) => tapText(t, 'القسائم'));
  state('035_champions', rewards, act: (t) => tapText(t, 'الأبطال'));
  state('036_referrals', rewards, act: (t) => tapText(t, 'الدعوات'));
  state('037_points', rewards, act: (t) => tapText(t, 'النقاط'));

  // SupAdmins
  state('038_admins', () => const AdminAdminsPage());
  state('039_invite', () => const AdminAdminsPage(), sheet: true, act: (t) async {
    await tapText(t, 'دعوة مشرف');
    await t.enterText(find.byKey(const ValueKey('admin_form.name')), 'لمى شاكر');
    await _settle(t);
  });
  state('040_delete', () => const AdminAdminsPage(), sheet: true, act: (t) async {
    await tapOn(t, find.byTooltip('حذف'));
    await t.enterText(find.byKey(const ValueKey('admin_delete.name')), 'فهد القا');
    await _settle(t);
  });
  state('041_mfa_reset', () => const AdminAdminsPage(), sheet: true, act: (t) => tapText(t, 'إعادة ضبط'));
  state('042_roles', () => const AdminRolesPage());
  state('043_role_edit', () => const AdminRolesPage(), sheet: true, act: (t) => tapText(t, 'تعديل الدور'));
  state('044_viewas', () => const AdminViewAsPage());
  state('045_viewas_confirm', () => const AdminViewAsPage(), sheet: true, act: (t) => tapText(t, 'عرض'));
}
