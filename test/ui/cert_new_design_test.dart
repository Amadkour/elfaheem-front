// The certificate's new-design page (Tea2Certs wizard): no overflow, the choices reach the create call, and the page turns
// into the studio once the design exists.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/certificates/studio/cert_new_design.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import 'layout_harness.dart';

void main() {
  late FakeApi fake;
  final bodies = <Map<String, dynamic>>[];
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    AppConfig.lang = 'en';
    bodies.clear();
    fake = FakeApi({
      'POST /api/v1/certificate-designs/draft': (r) {
        bodies.add((r.data as Map).cast<String, dynamic>());
        return {'id': 31, 'name': 'x', 'orientation': 'portrait', 'fields': <Object>[], 'can_edit': true};
      },
    }, latency: Duration.zero)
      ..install();
  });
  tearDown(() => fake.uninstall());

  Widget page() => CertNewDesignPage(studio: (id) => Text('studio $id'), readyDesigns: () => const Text('gallery'));

  testWidgets('no overflow', (tester) async {
    await expectNoLayoutErrors(tester, page, scaffold: false, frames: 6);
    await expectNoLayoutErrors(tester, () => const SizedBox(width: 200, child: CertDraftSketch(style: 'modern', landscape: false)), frames: 4);
  });

  testWidgets('the choices go into the draft, then the studio opens in place', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1360, 1300);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(layoutHost(page(), scaffold: false, scale: 1));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const ValueKey('cert-new-portrait')));
    await tester.tap(find.byKey(const ValueKey('cert-new-style-dark')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('cert-new-go')));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(bodies.single['orientation'], 'portrait');
    expect(bodies.single['style'], 'dark');
    expect(find.text('studio 31'), findsOneWidget);
  });

  testWidgets('the ready designs are one tap away', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1360, 1300);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(layoutHost(page(), scaffold: false, scale: 1));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const ValueKey('cert-new-ready')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('gallery'), findsOneWidget);
  });
}
