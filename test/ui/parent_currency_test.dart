// The parent reads an amount in the currency the teacher's and the student's package pages write («ر.س», never the
// loose word «ريال»), so the three sides show one amount.
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/parent/pay/pa_package_card.dart' show paPackagePrice;
import 'package:flutter_education_app/features/parent/pay/pa_payments_page.dart' show paCurrency;
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => AppConfig.lang = 'ar');

  test('Arabic: the riyal is «ر.س», the pound «ج.م»; English keeps the code', () {
    AppConfig.lang = 'ar';
    expect(paCurrency('SAR'), 'ر.س');
    expect(paCurrency('sar'), 'ر.س');
    expect(paCurrency('EGP'), 'ج.م');
    expect(paCurrency('KWD'), 'KWD');
    expect(paPackagePrice(450, 'SAR'), endsWith(' ر.س'));
    AppConfig.lang = 'en';
    expect(paCurrency('SAR'), 'SAR');
    expect(paPackagePrice(450, 'SAR'), '450 SAR');
  });
}
