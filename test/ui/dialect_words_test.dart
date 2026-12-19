// NextBrain's Arabic is polite, clear فصحى (NB_REVIEW_2 §1.7, R2-G): no Saudi, Egyptian or Levantine colloquial in
// assets/translation.json. This test keeps the word list from coming back. Add a word here when a review finds one.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Whole words (with the usual one-letter / "ال" prefixes) that mark a dialect.
const _dialect = <String>[
  // Saudi / Gulf
  'الحين', 'للحين', 'وش', 'ايش', 'إيش', 'جوال', 'جوالات', 'جوالي', 'جوالك', 'هلا', 'حيّاك', 'حياك', 'شغال', 'شغّال',
  'شغالة', 'شغّالة', 'ابغى', 'أبغى', 'تبي', 'يبي', 'شلون', 'ليش', 'شوي', 'وين', 'تقدر', 'تقدرين', 'نسيتها', 'كمّل', 'ودّك',
  // Egyptian
  'دلوقتي', 'دولقتي', 'دلوقت', 'لسه', 'لسة', 'لسا', 'عشان', 'علشان', 'مفيش', 'مافيش', 'كده', 'كدا', 'كدة', 'إزاي',
  'ازاي', 'ده', 'دي', 'اللي', 'اللى', 'أوي', 'اوي', 'بقى', 'بقا', 'تاني', 'تانية', 'بتاع', 'بتاعك', 'عايز',
  'عاوز', 'النهارده', 'بكرة', 'مستني', 'مستنية', 'ليه', 'معندكش', 'أيوه', 'إيه', 'بعدين', 'شوية', 'دقايق', 'رسايل',
  'نتايج', 'فلوس', 'إيميل', 'ايميل', 'موبايل',
  'برجاء', 'افتكرتها', 'مقفول', 'معلمينك', 'لقت',
  // Colloquial passives (ان- / اتـ- forms) and "we can"
  'نقدر', 'ينعرض', 'ينحفظ', 'تتسجل', 'تنربطون', 'ينحسب', 'ينحذف', 'تنبني',
  // Loan words with an Arabic equivalent
  'سكشن', 'أونلاين', 'بروجكتر',
  // The loan word for a course: the product says "دورة".
  'كورس', 'كورسات', 'كورسك', 'كورساتك', 'كورساتي',
];

const _prefixes = ['', 'و', 'ف', 'ب', 'ل', 'ك', 'ال', 'وال', 'بال', 'لل', 'فال', 'كال', 'ول', 'وب'];

/// Correct words that only look like a prefix plus «دي»: لديّ (I have) and ودّي (amicable).
const _fusha = {'لدي', 'ودي'};

final _word = RegExp(r'[ء-ي]+');
final _marks = RegExp(r'[ً-ٰٟ]');

void main() {
  test('no colloquial word in any Arabic value of translation.json', () {
    final forbidden = {
      for (final w in _dialect) for (final p in _prefixes) '$p${w.replaceAll(_marks, '')}',
    }..removeAll(_fusha);
    final data = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    final hits = <String>[];
    data.forEach((key, value) {
      if (value is! Map) return;
      final ar = '${value['ar'] ?? ''}'.replaceAll(_marks, '');
      final bad = _word.allMatches(ar).map((m) => m.group(0)!).where(forbidden.contains).toSet();
      if (bad.isNotEmpty) hits.add('$key: ${bad.join(' ')}');
    });
    expect(hits, isEmpty, reason: 'colloquial Arabic (use polite فصحى):\n${hits.join('\n')}');
  });

  test('every key has both languages', () {
    final data = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    final missing = [
      for (final e in data.entries)
        if (e.value is Map && (('${(e.value as Map)['ar'] ?? ''}').isEmpty || ('${(e.value as Map)['en'] ?? ''}').isEmpty)) e.key,
    ];
    expect(missing, isEmpty);
  });
}
