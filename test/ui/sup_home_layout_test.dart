// The super admin's home (SupHomeBody, the reference's SupHome) at 320x640 and 1400x900, Arabic + English,
// textScaler 1.3: the demo payload with the assistant, an older server's payload and an empty platform, plus the
// worst case (huge figures, long texts, many currencies).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/home_kit.dart';
import 'package:flutter_education_app/features/admin/admin_home_body.dart';
import 'package:flutter_education_app/features/admin/admin_home_data.dart';
import 'package:flutter_education_app/features/admin/admin_income_breakdown.dart';
import 'package:flutter_education_app/features/admin/sup/sup_home_body.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/redesign/a2_fakes.dart';
import 'admin_home_layout_test.dart' show fullPayload, legacyPayload, longName;
import 'layout_harness.dart';

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() => homeAttentionBadge = (_, child) => child);

  final actions = AdminHomeActions(
    openAlert: (_) {},
    openIncome: () {},
    openViewAs: () {},
    openAnalytics: () {},
    openLedger: () {},
    openAssistant: () {},
    inviteAdmin: () {},
    buildRelease: () {},
    sendMessage: () {},
  );

  testWidgets('demo payload with the assistant', (tester) async {
    final data = AdminHomeData.fromOverview(a2Overview());
    await expectNoLayoutErrors(
        tester, () => SupHomeBody(data: data, name: longName, pendingPayouts: 7, assistant: a2Assistant(), actions: actions));
  });

  testWidgets('full D-062 payload, older server, empty platform', (tester) async {
    await expectNoLayoutErrors(
        tester, () => SupHomeBody(data: AdminHomeData.fromOverview(fullPayload()), name: 'A', pendingPayouts: 240, actions: actions));
    await expectNoLayoutErrors(tester, () => SupHomeBody(data: AdminHomeData.fromOverview(legacyPayload()), name: 'A'));
    await expectNoLayoutErrors(tester, () => SupHomeBody(data: AdminHomeData.fromOverview(const {}), name: ''));
  });

  testWidgets('worst case: huge figures, long texts, many currencies', (tester) async {
    final p = fullPayload();
    p['students'] = 2147483647;
    p['teachers'] = 999999999;
    p['admins'] = 99999;
    p['active_students'] = 2147483647;
    p['subscription_income_by_currency'] = {'EGP': 987654321987.55, 'SAR': 1.0};
    p['series'] = [
      for (var i = 0; i < 30; i++)
        {
          'date': '2026-10-${(i + 1).toString().padLeft(2, '0')}',
          'signups': 9999999,
          'enrollments': 99999999,
          'revenue': {'EGP': 987654321987.55, 'SAR': 1.0, 'USD': 2.0},
          'live_sessions': 99999,
          'complaints': 99999,
        },
    ];
    p['alerts'] = [
      for (var i = 0; i < 9; i++)
        {'key': 'k$i', 'severity': i.isEven ? 'danger' : 'warning', 'count': 99999 * (i + 1), 'title': longName * 2, 'hint': longName * 3},
      {'key': 'otp_provider_unconfigured', 'severity': 'warning', 'count': 1},
    ];
    p['realtime'] = {'events_24h': 9999999999};
    const ai = AdminAssistantHealth(questions: 999999999, noAnswerRate: .5, p50Ms: 99999999, daily: [999999, 0, 1, 999999]);
    await expectNoLayoutErrors(tester,
        () => SupHomeBody(data: AdminHomeData.fromOverview(p), name: longName * 3, pendingPayouts: 999999, notice: 'x ' * 200, assistant: ai, actions: actions));
  });

  test('deltas read with a sign, never a glyph the fonts lack', () {
    AppConfig.lang = 'en';
    expect(supDelta(12.4), contains('+12%'));
    expect(supDelta(-4), contains('−4%'));
    expect(supDelta(0.2), isNull);
    expect(supDelta(null), isNull);
  });

  testWidgets('income breakdown sheet: the demo, two currencies with huge sums, and nothing', (tester) async {
    Widget host(Map<String, dynamic> d) => Material(child: IncomeBreakdownView(data: d, onExport: () {}, onLedger: () {}));
    await expectNoLayoutErrors(tester, () => host(a2IncomeBreakdown()));
    final big = a2IncomeBreakdown();
    final row = Map<String, dynamic>.from((big['currencies'] as List).first as Map);
    row.updateAll((k, v) => v is num ? 987654321987.55 : v);
    big['currencies'] = [row, {...row, 'currency': 'EGP'}];
    big['top_courses'] = [
      {'currency': 'SAR', 'name': longName * 3, 'count': 99999, 'collected': 987654321987.55},
    ];
    await expectNoLayoutErrors(tester, () => host(big));
    await expectNoLayoutErrors(tester, () => host(const {}));
  });

  testWidgets('failed jobs sheet: per kind, unknown kind, none', (tester) async {
    await expectNoLayoutErrors(tester,
        () => Material(child: SupJobsSheetView(byKind: {'outbox': 2, 'schedule_run': 1, 'a_new_kind_${'x' * 80}': 99999}, total: 3, onClose: () {})));
    await expectNoLayoutErrors(tester, () => Material(child: SupJobsSheetView(byKind: const {}, total: 0, onClose: () {})));
  });
}
