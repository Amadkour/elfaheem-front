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
  'عايزين', 'عاوزين', 'بتوع', 'بتاعتك', 'بتاعتي', 'برضه', 'برضو', 'امبارح', 'إمبارح', 'عاوزة',
  // Egyptian money: prices here are «ر.س» / «ريال»
  'جنيه', 'جنيهات',
  // Levantine
  'لسا', 'هلق', 'هلأ', 'شو', 'هيك', 'كتير', 'منيح',
  // Loan words with an Arabic equivalent
  'سكشن', 'أونلاين', 'بروجكتر',
  // The loan word for a course: the product says "دورة".
  'كورس', 'كورسات', 'كورسك', 'كورساتك', 'كورساتي',
];

const _prefixes = ['', 'و', 'ف', 'ب', 'ل', 'ك', 'ال', 'وال', 'بال', 'لل', 'فال', 'كال', 'ول', 'وب'];

/// Keys that name the Egyptian pound itself (an admin prices a course for Egypt, InstaPay works in EGP only): the
/// currency's own name, never a price shown to a Saudi student.
const _namesEgp = {
  'currency_egp', 'egp_currency', 'admin_instapay_is_only_shown_for_egp_courses', 'apm_instapay_egp_note',
};

/// Correct words that only look like a prefix plus «دي» / «ده»: لديّ (I have), ودّي (I'd like) and ودّه (he'd like).
const _fusha = {'لدي', 'ودي', 'وده'};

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
      if (_namesEgp.contains(key)) return;
      final bad = _word.allMatches(ar).map((m) => m.group(0)!).where(forbidden.contains).toSet();
      if (bad.isNotEmpty) hits.add('$key: ${bad.join(' ')}');
    });
    expect(hits, isEmpty, reason: 'not Saudi (Egyptian / Levantine / loan word):\n${hits.join('\n')}');
  });

  test('no Egyptian pound outside the keys that name that currency', () {
    final data = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    final pound = RegExp(r'جنيه|ج\.\s?م(?![ء-ي])');
    final hits = {
      for (final e in data.entries)
        if (e.value is Map && pound.hasMatch('${(e.value as Map)['ar'] ?? ''}')) e.key,
    };
    expect(hits.difference(_namesEgp), isEmpty, reason: 'write «ر.س» or «ريال»');
    expect(_namesEgp.difference(hits), isEmpty, reason: 'no longer needed in _namesEgp');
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
