// One money text for the student, the teacher and the parent («ر.س» after the number in Arabic, "SAR" before it in
// English), and a price that came without a currency reads in riyals, never in pounds.
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_market.dart';
import 'package:flutter_education_app/core/money_text.dart';
import 'package:flutter_education_app/features/booking/booking_models.dart' show bkMoney;
import 'package:flutter_education_app/features/parent/pay/pa_package_card.dart' show paPackagePrice;
import 'package:flutter_education_app/features/payments/enrollment/enrollment_widgets.dart' show enrollMoney;
import 'package:flutter_education_app/features/teachers/teachers_models.dart' show packageMoneyText, packagePriceLabel;
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(AppMarket.resetForTest);
  tearDown(() => AppConfig.lang = 'ar');

  test('every side writes the same amount', () {
    for (final lang in ['ar', 'en']) {
      AppConfig.lang = lang;
      for (final v in [450.0, 1250.0, 12.5]) {
        final want = moneyLabel(v, 'SAR');
        expect(packagePriceLabel(v, 'SAR'), want);
        expect(packageMoneyText(v, 'SAR'), want);
        expect(paPackagePrice(v, 'SAR'), want);
        expect(bkMoney(v, 'SAR'), want);
        expect(enrollMoney(v, currencySymbolFor('SAR')), want);
      }
    }
  });

  test('Arabic: the mark after the number; English: the code before it', () {
    AppConfig.lang = 'ar';
    expect(moneyLabel(450, 'sar'), endsWith(' ر.س'));
    expect(moneyLabel(450, 'KWD'), endsWith(' KWD'));
    AppConfig.lang = 'en';
    expect(moneyLabel(450, 'SAR'), 'SAR 450');
    expect(moneyLabel(1250.5, 'SAR'), 'SAR 1,250.50');
    expect(moneyLabel(45, 'SAR', cents: true), 'SAR 45.00');
    expect(moneyLabel(450, 'USD'), r'$450');
    expect(moneyWithMark(450, ''), '450');
  });

  test('no currency from the server: the riyal', () {
    AppConfig.lang = 'en';
    for (final none in ['', ' ']) {
      expect(packagePriceLabel(450, none), 'SAR 450');
      expect(paPackagePrice(450, none), 'SAR 450');
      expect(bkMoney(450, none), 'SAR 450');
    }
    expect(bkMoney(450, null), 'SAR 450');
  });
}
