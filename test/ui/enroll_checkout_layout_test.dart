// S13: the checkout's review card, payment card and coupon / invite cards draw with no overflow on a 320 px phone and
// a wide window, Arabic and English, text scale 1.3. Over FakeApi, through the real EnrollmentScreen.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/home/student/models.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_screen.dart';
import 'package:flutter_education_app/features/rewards/my_rewards_page.dart' show MyRewardsView;
import 'package:flutter_education_app/features/rewards/rewards_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import 'layout_harness.dart';

void main() {
  testWidgets('the checkout (review + payment cards): no layout errors', (tester) async {
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    final api = FakeApi({
      'GET /api/v1/payments/transfer-status': (_) => <String, dynamic>{},
      'GET /api/v1/payment-methods': (_) => <Object>[],
      'GET /api/v1/config': (_) => {
            'provider': 'paymob',
            'currency': 'EGP',
            'payment_methods': [
              {'type': 'card', 'label': 'Card', 'enabled': true},
              {'type': 'bank_transfer', 'label': 'Bank transfer', 'enabled': true},
            ],
          },
      'GET /api/v1/payments/price-options': (_) => {
            'currency': 'EGP',
            'default_plan': 'monthly',
            'options': [
              {'plan': 'monthly', 'duration_days': 30, 'price': 199, 'final_price': 199},
              {'plan': 'yearly', 'duration_days': 365, 'price': 1990, 'final_price': 1790},
            ],
          },
      'GET /api/v1/payments/fees/preview': (_) => {'course_price': 199, 'total': 204},
    }, latency: const Duration(milliseconds: 10))
      ..install();
    addTearDown(api.uninstall);
    final course = CourseModel.fromJson({
      'id': 41,
      'name_ar': 'الرياضيات ٢ ث',
      'name_en': 'Maths 2',
      'is_enrolled': false,
      'is_published': true,
      'fees': 199,
      'type': 'live',
      'teacher': {'id': 7, 'name': 'Mr Majed Alshehri', 'created_at': '2026-01-01T00:00:00'},
    });
    await expectNoLayoutErrors(tester, () => EnrollmentScreen(course: course), frames: 8);
  });

  for (final part in ['invite', 'locked']) testWidgets('the $part card: no layout errors', (tester) async {
    final data = MyRewards.fromJson({
      'coupons': [
        if (part == 'locked') {
          'id': 3,
          'code': 'WEEKLY15',
          'kind': 'percent',
          'value': 15,
          'status': 'locked',
          'unlock': {'need': 2, 'have': 1, 'deadline': '2026-12-01T09:00:00'},
        },
      ],
      if (part == 'invite') 'referral': {
        'link': 'https://nextbrain.site/i/faisal77',
        'username': 'faisal77',
        'pending': 1,
        'qualified': 2,
        'tiers': [
          {'rule_id': 1, 'threshold': 3, 'reward_kind': 'coupon_percent', 'value': 10, 'count': 2},
        ],
      },
    });
    await expectNoLayoutErrors(
      tester,
      () => MyRewardsView(data: data, tab: 0, now: DateTime.utc(2026, 11, 25, 9), fixedClock: true, onShare: (_) {}, onUse: (_) {}),
    );
  });
}
