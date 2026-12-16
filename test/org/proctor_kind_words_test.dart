// Every proctor event kind the engine can warn on has words in both languages: a warning banner never shows a raw
// code such as `companion_lost` (bug of 2026-12-16: «التنبيه ٢ من ٣ — companion_lost»).
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/exam_taking_screen.dart' show integrityReasonText;
import 'package:flutter_education_app/features/exams/proctor/proctor_words.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => AppConfig.lang = 'en');

  test('every warnable kind has Arabic and English words', () {
    expect(kProctorWarnKinds, containsAll(['companion_lost', 'camera_off', 'mic_off', 'looking_away', 'tab_switch']));
    for (final lang in ['ar', 'en']) {
      AppConfig.lang = lang;
      for (final k in [...kProctorWarnKinds, 'companion_back']) {
        final words = proctorKindLabel(k);
        expect(words, isNot(k), reason: '$lang: $k has no words');
        expect(words.contains('_'), isFalse, reason: '$lang: $k reads as a code: $words');
        final banner = warnBannerText(k, 2, 3);
        expect(banner, contains(words), reason: '$lang: the banner of $k shows its words');
        expect(integrityReasonText(k), words);
      }
    }
  });

  test('the companion words', () {
    expect(proctorKindLabel('companion_lost'), 'Your phone lost its connection');
    expect(proctorKindLabel('companion_back'), 'Your phone is connected again');
    AppConfig.lang = 'ar';
    expect(proctorKindLabel('companion_lost'), 'انقطع اتصال هاتفك');
    expect(warnBannerText('companion_lost', 2, 3), contains('انقطع اتصال هاتفك'));
  });

  test('a kind this app does not know yet still reads as words', () {
    expect(warnBannerText('brand_new_kind', 1, 3), isNot(contains('brand_new_kind')));
    expect(proctorWarnLabel('brand_new_kind'), 'A proctoring warning');
    expect(proctorLockReasonText('brand_new_kind'), isNull, reason: 'the lock reason still leaves an unknown code out');
  });
}
