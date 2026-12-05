// VISUAL review renders (tag visual, not a CI suite) of group A2x/f's admin support pages (AdmSupport 045-048):
// 390x844 and 1100x900, Arabic, English for the main state. Compare with D:/platform/redesign-ref/ref/admin/04x_*.png.
//
//   flutter test test/visual/redesign/a2x/f/support_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/admin/governance/audit_log_page.dart';
import 'package:flutter_education_app/features/admin/governance/gov_api.dart';
import 'package:flutter_education_app/features/profile/compalints/complaints_hub_page.dart';
import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart' show a1SignIn;
import '../../../../support/redesign/a2x_f_fakes.dart';
import '../../kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

void main() {
  Future<void> render(WidgetTester tester, String name, Widget Function() build, {bool en = false}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: 'admin');
    mockRequestPlugins();
    final fake = FakeApi({...a2xfSupportRoutes(), ...a2xfAuditRoutes()}, latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(tester, 'a2x_f/$name', build,
        storage: storage, sizes: _sizes, modes: const [false], langs: en ? const ['ar', 'en'] : const ['ar'], grow: false,
        scaffold: false);
  }

  testWidgets('audit log', (t) => render(t, 'audit', () => const AdminAuditLogPage(), en: true));
  testWidgets('audit details', (t) {
    final j = a2xfAuditRoutes()['GET /api/v1/admin/audit-log']!(RequestOptions(path: '')) as Map;
    final row = AuditRow.fromJson(Map<String, dynamic>.from((j['items'] as List).first as Map));
    return render(t, 'audit_details',
        () => a2xfOverlay(const AdminAuditLogPage(), drawer: true, title: 'تفاصيل العملية', body: AuditLogDetails(row: row)));
  });
  testWidgets('support tickets', (t) => render(t, 'support_tickets', () => const ComplaintsHubPage(), en: true));
}
