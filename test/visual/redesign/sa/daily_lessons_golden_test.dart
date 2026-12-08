// Review renders of the student's daily lessons (Stu2Quran screen=daily: today, the review round, review done, off)
// with the CAST demo data, 390x844 and 1360x900, next to D:/platform/redesign-ref/ref/student/131_* … 135_*.
// Not a CI suite.
//
//   flutter test test/visual/redesign/sa/daily_lessons_golden_test.dart --update-goldens [--plain-name daily]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/self_learning/self_learning_page.dart';
import 'package:flutter_education_app/features/self_learning/sl_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../kit_golden_harness.dart';

late StorageService _storage;

Map<String, dynamic> _q(int id, String subject, String prompt, List<String> options, int answer) => {
      'id': id,
      'subject': subject,
      'kind': 'question',
      'title': 'مراجعة',
      'question': {'prompt': prompt, 'options': options, 'answer': answer, 'explanation': ''},
      'published': true,
    };

SlState demoDaily() => SlState.from({
      'enabled': true,
      'can_toggle': true,
      'subjects': ['quran', 'tajweed', 'fiqh', 'nahw'],
      'today': {
        'lessons': [
          {
            'id': 11,
            'subject': 'tajweed',
            'kind': 'lesson',
            'title': 'الإخفاء الحقيقي',
            'body': 'إذا جاء بعد النون الساكنة أو التنوين حرف من حروف الإخفاء، ننطق النون مخفاة مع غنّة بمقدار حركتين.\n'
                '«مِن شَرِّ مَا خَلَقَ»\n'
                'مثال: النون في «مِن» جاء بعدها الشين، فنخفيها مع غنّة.\n'
                '«الَّذِينَ هُمْ عَن صَلَاتِهِمْ سَاهُونَ»',
            'published': true,
          },
        ],
        'reviews': [
          _q(21, 'tajweed', 'ما حكم النون الساكنة في: «مِن شَرٍّ»؟', ['إظهار', 'إخفاء', 'إدغام', 'إقلاب'], 1),
          _q(22, 'quran', 'كم عدد آيات سورة الفاتحة؟', ['خمس', 'ست', 'سبع', 'ثمان'], 2),
          _q(23, 'nahw', 'أي الكلمات فعل؟', ['قلم', 'جلسَ'], 1),
        ],
      },
      'progress': {
        'learned': 48,
        'due': 10,
        'streak_days': 5,
        'per_subject': {
          'quran': {'learned': 12, 'due': 3, 'lessons': 40},
          'tajweed': {'learned': 13, 'due': 2, 'lessons': 29},
          'fiqh': {'learned': 5, 'due': 1, 'lessons': 28},
          'nahw': {'learned': 18, 'due': 4, 'lessons': 10},
        },
      },
    });

Widget _daily([SlState? s]) => SdArea(
      area: AppArea.quran,
      child: SlDailyView(
        state: s ?? demoDaily(),
        submit: (id, choice, _) async => SlReviewResult(right: choice == (id == 21 ? 1 : (id == 22 ? 2 : 1))),
        onGotIt: (_) {},
        onBack: () {},
      ),
    );

Future<void> _tapKey(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  setUpAll(() async => _storage = await kitGoldenSetUp());

  testWidgets('daily', (tester) async {
    await kitRender(tester, 'sa_daily', _daily, storage: _storage, modes: const [false]);
  });

  testWidgets('daily lesson', (tester) async {
    await kitRender(tester, 'sa_daily_lesson', _daily,
        storage: _storage, langs: const ['ar'], modes: const [false], act: (tester) => _tapKey(tester, 'sl.lesson.11'));
  });

  testWidgets('daily review', (tester) async {
    await kitRender(tester, 'sa_daily_review', _daily,
        storage: _storage, langs: const ['ar'], modes: const [false], act: (tester) => _tapKey(tester, 'sl.review.start'));
  });

  testWidgets('daily review done', (tester) async {
    await kitRender(tester, 'sa_daily_done', _daily, storage: _storage, langs: const ['ar'], sizes: const [Size(390, 844)], modes: const [false],
        act: (tester) async {
      await _tapKey(tester, 'sl.review.start');
      for (final pick in ['إخفاء']) {
        await tester.tap(find.text(pick));
        await tester.pump(const Duration(milliseconds: 400));
        await _tapKey(tester, 'learn.feedback.action');
        await tester.pump(const Duration(seconds: 1));
      }
    });
  });

  testWidgets('daily off', (tester) async {
    await kitRender(tester, 'sa_daily_off', () => _daily(SlState.off), storage: _storage, langs: const ['ar'], modes: const [false]);
  });

}
