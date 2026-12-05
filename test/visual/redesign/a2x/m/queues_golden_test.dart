// VISUAL review renders (tag visual, not a CI suite) of the admins' approval queues (D-2010): reference rows 038
// (courses waiting to be published) and 037 (certificate requests waiting on their teachers), 390x844 and 1100x900,
// Arabic in every state, English for the main one.
//
//   flutter test test/visual/redesign/a2x/m/queues_golden_test.dart --update-goldens [--plain-name courses]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/admin/governance/cert_queue_page.dart';
import 'package:flutter_education_app/features/admin/governance/publish_queue_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart';
import '../../../../support/redesign/a2x_m_queues_fakes.dart';
import '../../kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1100, 900)];

void main() {
  Future<void> render(WidgetTester tester, String name, Widget Function() build, Map<String, FakeHandler> routes,
      {List<String> langs = const ['ar'], String role = 'admin'}) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn(role: role);
    mockRequestPlugins();
    final fake = FakeApi(routes, latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(tester, name, build,
        storage: storage, sizes: _sizes, modes: const [false], langs: langs, grow: false, scaffold: false);
  }

  testWidgets('courses', (t) => render(t, 'courses', () => const AdminPublishQueuePage(), a2mPublishRoutes(), langs: ['ar', 'en']));
  testWidgets('courses empty', (t) => render(t, 'courses_empty', () => const AdminPublishQueuePage(), a2mPublishRoutes(empty: true)));
  testWidgets('courses review off', (t) => render(t, 'courses_off', () => const AdminPublishQueuePage(),
      a2mPublishRoutes(empty: true, on: false), role: 'super-admin'));
  testWidgets('certs', (t) => render(t, 'certs', () => const AdminCertificateQueuePage(), a2mCertRoutes(), langs: ['ar', 'en']));
  testWidgets('certs empty', (t) => render(t, 'certs_empty', () => const AdminCertificateQueuePage(), a2mCertRoutes(empty: true)));
}
