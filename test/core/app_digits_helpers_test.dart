import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() {
    AppDigits.configure(null);
    AppConfig.lang = 'ar';
  });

  test('Arabic: every helper draws Arabic-Indic digits', () {
    AppConfig.lang = 'ar';
    AppDigits.configure('arabic_indic');
    expect(appNumber(24810), '٢٤٬٨١٠');
    expect(appPercent(84), '٨٤٪');
    expect(appCompact(25000), '٢٥ ألف');
    expect(appCompact(4200000), '٤٫٢ مليون');
    expect(appCompact(184), '١٨٤');
    expect(appMoney(1200, 'ج.م'), '١٬٢٠٠ ج.م');
  });

  test('English: Latin digits and K / M', () {
    AppConfig.lang = 'en';
    expect(appNumber(24810), '24,810');
    expect(appPercent(84), '84%');
    expect(appCompact(25000), '25K');
    expect(appCompact(4200000), '4.2M');
    expect(appNumber(7.25, decimals: 1), '7.3');
  });
}
