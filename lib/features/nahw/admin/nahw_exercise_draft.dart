// lib/features/nahw/admin/nahw_exercise_draft.dart — one nahw exercise as the admin editor holds it (6.R #8, D-1349):
// typed fields per kind, the payload the server takes, the first thing missing, and the learn-kit exercise the preview
// draws. Plain Dart; the shapes are the server's `check_exercise` (back features/nahw/nahw_service.py):
//
//   choose    data {options: [text ≥ 2]}                                answer {index}
//   fill      data {text: "… ___ …", options: [text ≥ 2]}              answer {text} (one of the options)
//   classify  data {categories: [{key, label_ar, label_en} ≥ 2],       answer {items: [category key per item]}
//                   items: [{text} ≥ 1]}
//   case_ending  data {sentence, word?, options: [the same word with    answer {index}
//                   different endings ≥ 2]}                             (V5 G8)
//   fix       data {sentence, words: [the sentence's words ≥ 2],        answer {wrong_index, correct} (V5 G8)
//                   options?: [≥ 2, one is `correct`]}
//
// Every exercise has a `stage` (example | practice | test) and an explanation (the server answers 400
// explanation_required without one). `order` is not offered (the app skips it). `data.prompt_en` carries the English
// prompt; any other data key the exercise already had is kept as it was.
library;

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

import '../nahw_models.dart';

const kNahwEditableKinds = ['choose', 'fill', 'classify', 'case_ending', 'fix'];

String nahwKindName(String kind) => switch (kind) {
      'choose' => t('اختيار من متعدد', 'Multiple choice'),
      'fill' => t('أكمل الفراغ', 'Fill the gap'),
      'classify' => t('صنّف', 'Classify'),
      'case_ending' => t('ضبط آخر الكلمة', 'Word ending'),
      'fix' => t('صحّح الخطأ', 'Fix the mistake'),
      'order' => t('ترتيب (لا يظهر في التطبيق)', 'Order (not shown in the app)'),
      _ => kind,
    };

String nahwStageName(String stage) => switch (stage) {
      'example' => t('مثال محلول', 'Worked example'),
      'test' => t('اختبار', 'Test'),
      _ => t('تدريب', 'Practice'),
    };

/// The same word with each of the three short endings on its last letter (damma, fatha, kasra): the usual options
/// of a case_ending exercise, to edit.
List<String> nahwSuggestEndings(String word) {
  final bare = nahwNorm(word, marks: false);
  if (bare.isEmpty) return const [];
  return [for (final m in const [0x064F, 0x064E, 0x0650]) '$bare${String.fromCharCode(m)}'];
}

class NahwCategoryDraft {
  NahwCategoryDraft({required this.key, this.labelAr = '', this.labelEn = ''});

  final String key;
  String labelAr;
  String labelEn;
}

class NahwItemDraft {
  NahwItemDraft({this.text = '', this.category});

  String text;

  /// The category's key (null = not chosen yet).
  String? category;
}

class NahwExerciseDraft {
  NahwExerciseDraft({
    this.id,
    this.kind = 'choose',
    this.prompt = '',
    this.promptEn = '',
    this.explanation = '',
    this.sort = 0,
    this.stage = 'practice',
    this.difficulty = 1,
    this.text = '',
    this.sentence = '',
    this.word = '',
    this.wrongIndex,
    this.correct = '',
    List<String>? options,
    this.answerIndex,
    List<NahwCategoryDraft>? categories,
    List<NahwItemDraft>? items,
    Map<String, dynamic>? extraData,
  })  : options = options ?? ['', ''],
        categories = categories ?? [NahwCategoryDraft(key: 'c1'), NahwCategoryDraft(key: 'c2')],
        items = items ?? [NahwItemDraft()],
        extraData = extraData ?? {};

  /// Null: a new exercise.
  final int? id;
  String kind;
  String prompt;
  String promptEn;
  String explanation;
  int sort;

  /// `example` | `practice` | `test`.
  String stage;

  /// 1 (easy) to 5.
  int difficulty;

  /// fill: the sentence, `___` where the answer goes.
  String text;

  /// case_ending / fix: the sentence.
  String sentence;

  /// case_ending: the word whose ending is asked (optional: else the options' bare word is looked for).
  String word;

  /// fix: the wrong word's place in [words] and its correct form.
  int? wrongIndex;
  String correct;

  /// fix: the sentence's words.
  List<String> get words => sentence.trim().isEmpty ? const [] : sentence.trim().split(RegExp(r'\s+'));

  /// choose / fill.
  List<String> options;

  /// choose / fill: the right option.
  int? answerIndex;

  /// classify.
  List<NahwCategoryDraft> categories;
  List<NahwItemDraft> items;

  /// The exercise's other data keys, sent back unchanged.
  final Map<String, dynamic> extraData;

  static List<String> _texts(dynamic v) => v is List ? [for (final x in v) '$x'] : <String>[];

  factory NahwExerciseDraft.from(Map<String, dynamic> m) {
    final data = m['data'] is Map ? Map<String, dynamic>.from(m['data'] as Map) : <String, dynamic>{};
    final answer = m['answer'] is Map ? Map<String, dynamic>.from(m['answer'] as Map) : <String, dynamic>{};
    final kind = '${m['kind'] ?? 'choose'}';
    final options = _texts(data['options']);
    int? index;
    if ((kind == 'choose' || kind == 'case_ending') && answer['index'] is num) index = (answer['index'] as num).toInt();
    if (kind == 'fill') {
      final i = options.indexWhere((o) => o.trim() == '${answer['text'] ?? ''}'.trim());
      index = i < 0 ? null : i;
    }
    final cats = [
      for (final c in (data['categories'] is List ? data['categories'] as List : const []))
        if (c is Map) NahwCategoryDraft(key: '${c['key'] ?? ''}', labelAr: '${c['label_ar'] ?? ''}', labelEn: '${c['label_en'] ?? ''}'),
    ];
    final want = _texts(answer['items']);
    final rawItems = data['items'] is List ? data['items'] as List : const [];
    final items = [
      for (var i = 0; i < rawItems.length; i++)
        NahwItemDraft(
          text: rawItems[i] is Map ? '${(rawItems[i] as Map)['text'] ?? ''}' : '${rawItems[i]}',
          category: i < want.length && want[i].isNotEmpty ? want[i] : null,
        ),
    ];
    final extra = Map<String, dynamic>.from(data)
      ..remove('prompt_en')
      ..remove('options')
      ..remove('text')
      ..remove('categories')
      ..remove('items')
      ..remove('sentence')
      ..remove('word')
      ..remove('words');
    final words = _texts(data['words']);
    final sentence = '${data['sentence'] ?? ''}'.trim().isNotEmpty ? '${data['sentence']}'.trim() : words.join(' ');
    return NahwExerciseDraft(
      id: m['id'] is num ? (m['id'] as num).toInt() : null,
      kind: kind,
      prompt: '${m['prompt'] ?? ''}',
      promptEn: '${data['prompt_en'] ?? ''}',
      explanation: '${m['explanation'] ?? ''}',
      sort: m['sort'] is num ? (m['sort'] as num).toInt() : 0,
      stage: const ['example', 'practice', 'test'].contains(m['stage']) ? '${m['stage']}' : 'practice',
      difficulty: m['difficulty'] is num ? (m['difficulty'] as num).toInt().clamp(1, 5) : 1,
      text: '${data['text'] ?? ''}',
      sentence: sentence,
      word: '${data['word'] ?? ''}',
      wrongIndex: kind == 'fix' && answer['wrong_index'] is num ? (answer['wrong_index'] as num).toInt() : null,
      correct: kind == 'fix' ? '${answer['correct'] ?? ''}' : '',
      options: options.length < 2 ? [...options, for (var i = options.length; i < 2; i++) ''] : options,
      answerIndex: index,
      categories: cats.length < 2 ? null : cats,
      items: items.isEmpty ? null : items,
      extraData: extra,
    );
  }

  bool get editable => kNahwEditableKinds.contains(kind);

  /// A key no category of this exercise uses yet.
  String nextCategoryKey() {
    var n = categories.length + 1;
    while (categories.any((c) => c.key == 'c$n')) {
      n++;
    }
    return 'c$n';
  }

  List<String> get _cleanOptions => [for (final o in options) o.trim()];

  /// fix: the options the student picks from (none = the student types the word).
  List<String> get _fixOptions => [for (final o in options) if (o.trim().isNotEmpty) o.trim()];

  /// The first thing missing, in the app's language; null = ready to save.
  String? problem() {
    if (!editable) return t('هذا النوع لا يُعدَّل من هنا', 'This kind cannot be edited here');
    if (prompt.trim().isEmpty) return t('اكتب نص السؤال', 'Write the question');
    final p = _kindProblem();
    if (p != null) return p;
    if (explanation.trim().isEmpty) {
      return t('اكتب الشرح: يراه الطالب بعد كل إجابة', 'Write the explanation: the student sees it after every answer');
    }
    return null;
  }

  String? _kindProblem() {
    switch (kind) {
      case 'case_ending':
        if (sentence.trim().isEmpty) return t('اكتب الجملة', 'Write the sentence');
        final o = _cleanOptions;
        if (o.length < 2 || o.any((x) => x.isEmpty)) return t('اكتب الكلمة بحركتين على الأقل', 'Write the word with at least two endings');
        if ({for (final x in o) nahwNorm(x)}.length != o.length) return t('لا تكرر الضبط نفسه', 'Do not repeat an ending');
        if ({for (final x in o) nahwNorm(x, marks: false)}.length != 1) {
          return t('الخيارات كلمة واحدة لا يختلف إلا ضبطها', 'The options are one word: only its marks differ');
        }
        if (answerIndex == null || answerIndex! < 0 || answerIndex! >= o.length) return t('اختر الضبط الصحيح', 'Choose the right ending');
      case 'fix':
        final w = words;
        if (w.length < 2) return t('اكتب جملة من كلمتين على الأقل', 'Write a sentence of two words or more');
        if (wrongIndex == null || wrongIndex! < 0 || wrongIndex! >= w.length) return t('اضغط الكلمة الخطأ في الجملة', 'Tap the wrong word in the sentence');
        if (correct.trim().isEmpty) return t('اكتب الكلمة الصحيحة', 'Write the correct word');
        if (nahwNorm(correct) == nahwNorm(w[wrongIndex!])) return t('الكلمة الصحيحة هي نفس الكلمة الخطأ', 'The correct word is the same as the wrong one');
        final o = _fixOptions;
        if (o.length == 1) return t('اكتب خيارين على الأقل أو اترك الخيارات فارغة', 'Write two options or more, or leave them all empty');
        if (o.length > 1 && !o.contains(correct.trim())) return t('اجعل الكلمة الصحيحة أحد الخيارات', 'Make the correct word one of the options');
      case 'choose':
      case 'fill':
        final o = _cleanOptions;
        if (o.length < 2 || o.any((x) => x.isEmpty)) return t('اكتب خيارين على الأقل ولا تترك خياراً فارغاً', 'Write at least two options and leave none empty');
        if (o.toSet().length != o.length) return t('لا تكرر الخيار نفسه', 'Do not repeat an option');
        if (answerIndex == null || answerIndex! < 0 || answerIndex! >= o.length) return t('اختر الإجابة الصحيحة', 'Choose the right answer');
        if (kind == 'fill' && text.trim().isNotEmpty && !text.contains('___')) {
          return t('ضع ___ في الجملة مكان الإجابة', 'Put ___ in the sentence where the answer goes');
        }
      case 'classify':
        if (categories.length < 2 || categories.any((c) => c.labelAr.trim().isEmpty)) {
          return t('اكتب اسمين للأقسام على الأقل', 'Name at least two categories');
        }
        if (items.isEmpty || items.any((i) => i.text.trim().isEmpty)) return t('اكتب كل الكلمات المطلوب تصنيفها', 'Write every word to sort');
        final keys = {for (final c in categories) c.key};
        if (items.any((i) => i.category == null || !keys.contains(i.category))) {
          return t('اختر القسم الصحيح لكل كلمة', 'Choose the right category for every word');
        }
    }
    return null;
  }

  /// The body of POST …/exercises and PUT /exercises/{id}.
  Map<String, dynamic> toJson() {
    final data = <String, dynamic>{...extraData, if (promptEn.trim().isNotEmpty) 'prompt_en': promptEn.trim()};
    Map<String, dynamic> answer = {};
    switch (kind) {
      case 'choose':
        data['options'] = _cleanOptions;
        answer = {'index': answerIndex};
      case 'fill':
        final o = _cleanOptions;
        if (text.trim().isNotEmpty) data['text'] = text.trim();
        data['options'] = o;
        answer = {'text': answerIndex != null && answerIndex! >= 0 && answerIndex! < o.length ? o[answerIndex!] : ''};
      case 'classify':
        data['categories'] = [
          for (final c in categories)
            {'key': c.key, 'label_ar': c.labelAr.trim(), 'label_en': c.labelEn.trim()},
        ];
        data['items'] = [for (final i in items) {'text': i.text.trim()}];
        answer = {'items': [for (final i in items) i.category ?? '']};
      case 'case_ending':
        data['sentence'] = sentence.trim();
        if (word.trim().isNotEmpty) data['word'] = word.trim();
        data['options'] = _cleanOptions;
        answer = {'index': answerIndex};
      case 'fix':
        data['sentence'] = sentence.trim();
        data['words'] = words;
        if (_fixOptions.length > 1) data['options'] = _fixOptions;
        answer = {'wrong_index': wrongIndex, 'correct': correct.trim()};
    }
    return {
      'kind': kind,
      'prompt': prompt.trim(),
      'data': data,
      'answer': answer,
      'explanation': explanation.trim(),
      'sort': sort,
      'stage': stage,
      'difficulty': difficulty,
    };
  }

  /// What the preview draws (the student's own widget, so the admin sees exactly what the student will).
  NahwExercise toExercise() => NahwExercise.from({...toJson(), 'id': id ?? 0});
}
