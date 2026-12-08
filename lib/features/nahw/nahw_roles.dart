// lib/features/nahw/nahw_roles.dart — the grammatical role of a word (إعراب) as a short label under it (Stu2Nahw 138,
// 140). The content has no separate role field, so a label is only ever what the lesson's own text says about a QUOTED
// word («الطِّفْلُ» فاعل مرفوع…): the role's name is cut from that sentence, nothing is worked out here, and a word the text
// does not name gets no label. Pure functions, and [nahwRoleAccent] for the colour.
//
//   nahwNoteRoles     sentence words + a note or an explanation → {word index: role}
//   nahwAskedRole     "أين الفاعل في الجملة…" → "الفاعل": the role a word-tapping question asks for
//   nahwSplitPrompt   a question that carries its sentence → (the question, the sentence, the word it asks about)
library;

import 'package:flutter_education_app/config/theme/kit_palette.dart' show AppAccent;

import 'nahw_models.dart' show nahwNorm;

/// The role names, without harakat. The longest one that starts the text wins.
const List<String> _terms = [
  'فعل ماض', 'فعل مضارع', 'فعل أمر', 'فعل',
  'نائب فاعل', 'فاعل', 'مفعول به', 'مفعول مطلق', 'مفعول لأجله', 'مفعول فيه', 'مفعول معه',
  'مبتدأ', 'خبر', 'اسم مجرور', 'اسم إشارة', 'اسم موصول', 'اسم',
  'مضاف إليه', 'مضاف', 'نعت', 'صفة', 'حال', 'تمييز',
  'بدل بعض من كل', 'بدل اشتمال', 'بدل مطابق', 'بدل', 'توكيد لفظي', 'توكيد معنوي', 'توكيد', 'معطوف',
  'مستثنى', 'منادى', 'ظرف زمان', 'ظرف مكان', 'حرف جر', 'حرف عطف', 'حرف نداء', 'حرف', 'ضمير',
];

/// What "اسم …" and "خبر …" may belong to: «اسم كان», «خبر إنّ».
const Set<String> _sisters = {
  'كان', 'أصبح', 'أضحى', 'ظل', 'أمسى', 'بات', 'صار', 'ليس', 'يكون', 'كانت', 'أصبحت', 'ليست', //
  'إن', 'أن', 'كأن', 'لكن', 'ليت', 'لعل',
};

String _bare(String s) => nahwNorm(s.replaceAll(RegExp(r'[.،؛:؟?!«»()]'), ' '), marks: false);

List<String> _tokens(String s) => [for (final w in s.trim().split(RegExp(r'\s+'))) if (w.isNotEmpty) w];

/// The role named at the start of [text], as the text writes it; null when it names none.
String? nahwRoleAt(String text) {
  final words = _tokens(text.split(RegExp(r'[:،.؛؟()«»]')).first);
  if (words.isEmpty) return null;
  final bare = [for (final w in words) _bare(w)];
  String? best;
  var size = 0;
  for (final term in _terms) {
    final n = term.split(' ').length;
    if (n > size && n <= bare.length && bare.take(n).join(' ') == term) {
      best = words.take(n).join(' ');
      size = n;
    }
  }
  if (size == 1 && (bare[0] == 'اسم' || bare[0] == 'خبر')) {
    if (bare.length > 1 && _sisters.contains(bare[1])) return words.take(2).join(' ');
    // «اسم «كان» مرفوع»: the owner is in quotes
    final q = words.length == 1 ? RegExp(r'^\s*\S+\s*«([^»\s]+)»').firstMatch(text)?.group(1) : null;
    if (q != null && _sisters.contains(_bare(q))) return '${words[0]} $q';
  }
  return best;
}

/// The place of the quoted [word] in the sentence [words]: the word itself, or one with a joined letter before it
/// («القَلَمِ» in «بِالقَلَمِ»). -1 when it is not there or is there twice.
int _place(List<String> words, String word) {
  final want = _bare(word);
  if (want.isEmpty || want.contains(' ')) return -1;
  final bare = [for (final w in words) _bare(w)];
  for (final same in [(String w) => w == want, (String w) => w.length == want.length + 1 && 'وفبكل'.contains(w[0]) && w.endsWith(want)]) {
    final at = [for (var i = 0; i < bare.length; i++) if (same(bare[i])) i];
    if (at.length == 1) return at.single;
    if (at.length > 1) return -1;
  }
  return -1;
}

/// The roles [note] gives to quoted words of the sentence.
Map<int, String> nahwNoteRoles(List<String> words, String note) {
  final out = <int, String>{};
  for (final m in RegExp(r'«([^»]+)»\s*:?').allMatches(note)) {
    final role = nahwRoleAt(note.substring(m.end));
    if (role == null) continue;
    final i = _place(words, m.group(1)!);
    if (i >= 0) out.putIfAbsent(i, () => role);
  }
  return out;
}

/// "أين الفاعل في الجملة: …؟" → "الفاعل". Null when the question does not ask for one role.
String? nahwAskedRole(String prompt) {
  final m = RegExp(r'^(?:أين|ما|ما هو|ما هي|من|حدد|عين|استخرج)\s+(ال.{2,20}?)\s+في(?:\s|:)').firstMatch(nahwNorm(prompt, marks: false));
  final role = m?.group(1);
  if (role == null) return null;
  final plain = [for (final w in role.split(' ')) w.startsWith('ال') ? w.substring(2) : w].join(' ');
  return _terms.contains(plain) ? role : null;
}

/// A question that carries its sentence: on its own line («ما إعراب الكلمة التي بين القوسين؟ ⏎ ظَهَرَ «الهِلَالَانِ» …») or quoted
/// at its end («ما الإعراب الصحيح لكلمة «يَسْمَعَا» في الجملة: «…»؟»). [target] is the index of the word asked about, -1 when the
/// question names none. Null: the prompt is only a question.
({String question, List<String> words, int target})? nahwSplitPrompt(String prompt) {
  final text = prompt.trim();
  String question, sentence;
  final line = text.indexOf('\n');
  if (line > 0) {
    question = text.substring(0, line).trim();
    sentence = text.substring(line + 1).replaceAll('\n', ' ').trim();
  } else {
    final m = RegExp(r'^(.+?):\s*«([^»]+)»\s*[؟?.]?$').firstMatch(text);
    if (m == null) return null;
    question = '${m.group(1)!.trim()}:';
    sentence = m.group(2)!.trim();
  }
  final raw = _tokens(sentence);
  if (raw.length < 2 || !sentence.runes.any((r) => r >= 0x0621 && r <= 0x064A)) return null;
  var target = raw.indexWhere((w) => w.contains('«') && w.contains('»'));
  final words = [for (final w in raw) w.contains('«') && w.contains('»') ? w.replaceAll(RegExp('[«»]'), '') : w];
  if (target < 0) {
    final q = RegExp(r'«([^»]+)»').firstMatch(question)?.group(1);
    if (q != null) target = _place(words, q);
  }
  return (question: question, words: words, target: target);
}

/// A role's colour (Stu2Nahw: the verb is blue, the doer green, the object yellow); never the only sign, its name is there.
AppAccent nahwRoleAccent(String role) {
  final r = _bare(role);
  if (r.contains('فعل')) return AppAccent.sky;
  if (r.contains('فاعل') || r.contains('مبتدأ')) return AppAccent.lime;
  if (r.contains('مفعول') || r.contains('خبر')) return AppAccent.sun;
  if (r.contains('مجرور') || r.contains('مضاف')) return AppAccent.grape;
  return AppAccent.mint;
}
