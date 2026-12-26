// A new price starts in the platform market's currency (the theme response's `default_country`).
import 'package:flutter_education_app/core/app_market.dart';
import 'package:flutter_education_app/features/home/student/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(AppMarket.resetForTest);
  tearDown(AppMarket.resetForTest);

  test('a Saudi platform starts a new course in SAR', () {
    AppMarket.configure('SA');
    expect(AppMarket.country, 'SA');
    expect(AppMarket.currencyCode, 'SAR');
    expect(AppCurrencyX.market, AppCurrency.sar);
    expect(AppMarket.dialCode, '+966');
    expect(AppMarket.weekStart, DateTime.sunday);
  });

  test('a row without a currency reads in the market currency, a stated one is kept', () {
    AppMarket.configure('sa');
    expect(AppCurrencyX.fromCode(null), AppCurrency.sar);
    expect(AppCurrencyX.fromCode(''), AppCurrency.sar);
    expect(AppCurrencyX.fromCode('egp'), AppCurrency.egp);
    expect(AppCurrencyX.fromCode('USD'), AppCurrency.usd);
    expect(AppCurrencyX.fromCode('KWD'), AppCurrency.sar);
  });

  test('before the server answers, and for a market with no course currency, the built-in one (SAR)', () {
    expect(AppMarket.country, 'SA');
    expect(AppCurrencyX.market, AppCurrency.sar);
    expect(AppMarket.currencyCode, 'SAR');
    expect(AppMarket.weekStart, isNull);
    AppMarket.configure('AE');
    expect(AppMarket.currencyCode, 'SAR');
    AppMarket.configure(null);
    expect(AppMarket.country, 'AE');
    AppMarket.configure('Saudi');
    expect(AppMarket.country, 'AE');
  });
}
