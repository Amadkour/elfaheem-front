import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() {
    AppDigits.configure(null);
    AppTime.configurePlatform(timeFormat: '12h');
    AppTime.nowOverride = null;
  });

  test('default is Arabic-Indic, only in Arabic', () {
    AppDigits.configure(null);
    expect(AppDigits.mode, 'arabic_indic');
    AppDigits.configure('weird');
    expect(AppDigits.mode, 'arabic_indic');
    AppConfig.lang = 'ar';
    expect(appDigits('5% 12'), '٥٪ ١٢');
    AppConfig.lang = 'en';
    expect(appDigits('5% 12'), '5% 12');
  });

  test('time formatters, both languages and both modes', () {
    AppConfig.lang = 'ar';
    AppTime.configurePlatform(timeFormat: '12h');
    final d = DateTime.utc(2026, 1, 5, 14, 0);
    expect(AppTime.clockOf(d), '٤:٠٠');
    expect(AppTime.friendly(d), '٤\u00A0المساء');
    expect(AppTime.friendly(DateTime.utc(2026, 1, 5, 7, 30)), '٩:٣٠\u00A0الصباح');
    expect(AppTime.time(d), '٤:٠٠\u00A0م');
    expect(countText(3, ar1: 'a', arFew: '{n} أيام', en1: 'x', en: 'y'), '٣ أيام');
    AppConfig.lang = 'en';
    expect(AppTime.friendly(d), '4\u00A0PM');
    expect(AppTime.clockOf(d), '4:00');
    expect(AppTime.time(d), '4:00\u00A0PM');
    AppConfig.lang = 'ar';
    AppTime.configurePlatform(timeFormat: '24h');
    expect(AppTime.clockOf(d), '١٦:٠٠');
    expect(AppTime.friendly(d), '١٦:٠٠');
  });

  test('latin mode unchanged, clock override', () {
    AppConfig.lang = 'ar';
    AppDigits.configure('latin');
    AppTime.configurePlatform(timeFormat: '12h');
    expect(AppTime.time(DateTime.utc(2026, 1, 5, 14)), '4:00\u00A0م');
    AppTime.nowOverride = () => DateTime.utc(2026, 1, 1, 5);
    expect(AppTime.now(), DateTime.utc(2026, 1, 1, 5));
  });
}
