// Review renders of the app subscription page (Stu2Money screen=subscribe: choose, review, rejected, active) over
// FakeApi, 390x844 and 1360x900, next to D:/platform/redesign-ref/ref/student/183_* … 187_*. Not a CI suite.
//
//   flutter test test/visual/redesign/sa/stu_subscribe_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/payments/subscription/subscription_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_api.dart';
import '../kit_golden_harness.dart';

late StorageService _storage;

Map<String, dynamic> _status(String state) => {
      'required': true,
      'has_access': state == 'active',
      'platform_required': true,
      'reason': 'platform',
      if (state == 'active') 'active': {'ends_at': '2027-02-25T00:00:00'},
      if (state == 'review') 'pending': {'id': 4, 'plan_code': 'q1'},
      if (state == 'rejected') 'last': {'status': 'rejected', 'rejection_reason': 'The receipt is not clear'},
      'plans': [
        {'code': 'm1', 'name_ar': 'شهر', 'name_en': 'One month', 'price': 49, 'currency': 'EGP', 'duration_days': 30},
        {'code': 'q1', 'name_ar': '٣ شهور', 'name_en': '3 months', 'price': 129, 'currency': 'EGP', 'duration_days': 90},
        {'code': 'y1', 'name_ar': 'سنة', 'name_en': 'One year', 'price': 449, 'currency': 'EGP', 'duration_days': 365},
      ],
    };

void main() {
  setUpAll(() async => _storage = await kitGoldenSetUp());

  for (final state in ['choose', 'review', 'rejected', 'active']) {
    testWidgets('subscribe $state', (tester) async {
      final fake = FakeApi({
        'GET /api/v1/subscriptions/status': (_) => _status(state),
        'GET /api/v1/subscriptions/transfer-details': (_) => {
              'bank_transfer_enabled': true,
              'instapay_enabled': true,
              'bank_name': 'Banque Misr',
              'account_name': 'NextBrain Education',
              'iban': 'EG380019000500000000263180002',
            },
      }, latency: Duration.zero);
      mockRequestPlugins();
      fake.install();
      addTearDown(fake.uninstall);
      await kitRender(tester, 'stu_subscribe_$state', () => const SubscriptionScreen(),
          storage: _storage, modes: const [false], langs: state == 'choose' ? const ['ar', 'en'] : const ['ar'], scaffold: false, act: (t) async {
        // the status call is real async work over FakeApi
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
      });
      // the page's own timers (help, refresh) run out before the test ends
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 1));
    });
  }
}
