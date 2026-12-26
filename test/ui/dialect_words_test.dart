// Alfaheem speaks polite, simple SAUDI Arabic (sync/translation_alfaheem.json holds its wording per key), so Saudi
// words are right here: «الحين», «تقدر», «وش», «اللي», «عشان», «دقايق». What must not come back is Egyptian or
// Levantine colloquial, a loan word that has an Arabic one, and «كورس» (the product says «دورة»).
// The upstream copy of this test checks formal فصحى instead; this file is Alfaheem's own (sync/keep_paths.txt).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Whole words (with the usual one-letter / "ال" prefixes) that are not Saudi.
const _dialect = <String>[
  // Egyptian
  'دلوقتي', 'دولقتي', 'دلوقت', 'لسه', 'لسة', 'علشان', 'مفيش', 'مافيش', 'كده', 'كدا', 'كدة', 'إزاي', 'ازاي', 'ده',
  'دي', 'اللى', 'أوي', 'اوي', 'بقى', 'بقا', 'تاني', 'تانية', 'بتاع', 'بتاعك', 'بتاعت', 'عايز', 'عاوز', 'عايزة',
  'النهارده', 'النهاردة', 'مستني', 'مستنية', 'معندكش', 'أيوه', 'ايوه', 'إيه', 'فلوس', 'موبايل', 'برجاء',
  'افتكرتها', 'مقفول', 'لقت', 'ازيك', 'إزيك', 'كويس', 'كويسة', 'أوضة', 'اوضة',
  // Levantine
  'لسا', 'هلق', 'هلأ', 'شو', 'هيك', 'كتير', 'منيح',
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
  test('no Egyptian, Levantine or loan word in any Arabic value of translation.json', () {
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
    expect(hits, isEmpty, reason: 'not Saudi (Egyptian / Levantine / loan word):\n${hits.join('\n')}');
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
