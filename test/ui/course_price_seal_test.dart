// The price seal (D-2311): free, paid, discounted and a long price fit the medallion at 320x640 and 1400x900, ar / en,
// textScaler 1.3; the screen reader hears one label.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/course_price_seal.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrency;
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

void main() {
  setUp(() => AppConfig.lang = 'ar');

  testWidgets('seals fit', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => const Wrap(spacing: 8, runSpacing: 8, children: [
        CoursePriceSeal(amount: 0, currency: AppCurrency.egp),
        CoursePriceSeal(amount: 450, currency: AppCurrency.egp),
        CoursePriceSeal(amount: 12450, currency: AppCurrency.egp, original: 15000),
        CoursePriceSeal(amount: 12450.5, currency: AppCurrency.usd, original: 15000.75, compact: true),
        CoursePriceSeal(amount: 99, currency: AppCurrency.sar, compact: true),
      ]),
    );
  });

  test('label', () {
    AppConfig.lang = 'en';
    const s = CoursePriceSeal(amount: 450, currency: AppCurrency.usd, original: 600);
    expect(s.semanticLabel(), contains('450'));
    expect(s.semanticLabel(), contains('600'));
    expect(const CoursePriceSeal(amount: 0, currency: AppCurrency.usd).semanticLabel(), isNotEmpty);
  });
}
