// Demo data for the grammar hub's tests and renders: the path, the rules due, a drawn set and its result, in the server's
// shapes (../back/docs/hubs/api_nahw.md), with sentences of the real lessons (data/learn_seed/nahw), full tashkeel.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/hubs/nahw_hub.dart';

/// The new strings are folded into assets/translation.json at the merge; until then the tests read both.
void loadNahwStrings() {
  if (translation.isEmpty) translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  for (final n in ['u5', 'u2']) {
    final f = File('docs/hubs/strings/new_$n.json');
    if (f.existsSync()) translation.addAll(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
  }
}

const _titles = [
  [
    ('fil_azmina', 'الفعل الماضي والمضارع والأمر', 'Past, present and imperative verbs'),
    ('jumla_anwa', 'الجملة الاسمية والجملة الفعلية', 'Nominal and verbal sentences'),
    ('mudhakkar_muannath', 'المذكر والمؤنث', 'Masculine and feminine'),
    ('fail', 'الفاعل', 'The doer (subject of the verb)'),
  ],
  [
    ('huruf_jarr', 'حروف الجر والاسم المجرور', 'Prepositions and the genitive noun'),
    ('idafa', 'المضاف والمضاف إليه', 'The genitive construction (idafa)'),
    ('naat', 'النعت (الصفة)', 'The adjective'),
  ],
  [
    ('muthanna', 'إعراب المثنى', 'Case signs of the dual'),
    ('afal_khamsa', 'الأفعال الخمسة', 'The five verbs'),
    ('naib_fail', 'نائب الفاعل', 'The deputy doer (passive subject)'),
  ],
];

Map<String, dynamic> _mastery(String state) => {
      'state': state,
      'box': {'weak': 1, 'learning': 3, 'mastered': 5}[state] ?? 0,
      'percent': {'weak': 20, 'learning': 60, 'mastered': 100}[state] ?? 0,
      'due': state == 'weak',
    };

Map<String, dynamic> nahwRuleJson(int level, int i, {String state = 'new', String summary = ''}) {
  final (key, ar, en) = _titles[level - 1][i];
  final done = state != 'new';
  return {
    'key': key,
    'title_ar': ar,
    'title_en': en,
    'summary': summary,
    'completed': done,
    'mastery': _mastery(state),
    'lessons': [
      {
        'id': level * 10 + i,
        'level_id': level,
        'title_ar': ar,
        'title_en': en,
        'minutes': 6,
        'exercise_count': 10,
        'progress': done ? {'completed': true, 'stars': 3, 'best_score': 9, 'max_score': 10} : null,
      },
    ],
  };
}

/// Level 1 passed, level 2 begun (its test not passed unless [passed]), level 3 locked until then.
Map<String, dynamic> nahwPathJson({String? band = 'primary', int due = 2, bool passed = false, bool review = true}) => {
      'band': band,
      'my_band': 'primary',
      'bands': [
        {'key': 'primary', 'rules': 15},
        {'key': 'middle', 'rules': 10},
        {'key': 'secondary', 'rules': 7},
      ],
      'next': passed ? {'level_id': 3, 'rule_key': 'muthanna', 'lesson_id': 30} : {'level_id': 2, 'rule_key': 'idafa', 'lesson_id': 21},
      'review': review ? {'due': due, 'weak': 1, 'next_at': '2026-12-11T09:00:00'} : null,
      'levels': [
        {
          'id': 1, 'key': 'beginner', 'title_ar': 'المستوى المبتدئ', 'title_en': 'Beginner', 'number': 1, 'in_band': true, //
          'locked': false, 'passed': true, 'total': 4, 'completed': 4, 'mastery': {'mastered': 3, 'weak': 1, 'percent': 75},
          'test': {'available': true, 'questions': 20, 'pass_percent': 70, 'passed': true, 'attempts': 2, 'best_percent': 85},
          'rules': [for (var i = 0; i < 4; i++) nahwRuleJson(1, i, state: i == 3 ? 'weak' : 'mastered')],
          'lessons': const [],
        },
        {
          'id': 2, 'key': 'intermediate', 'title_ar': 'المستوى المتوسط', 'title_en': 'Intermediate', 'number': 2, 'in_band': true, //
          'locked': false, 'passed': passed, 'total': 3, 'completed': 1, 'mastery': {'learning': 1, 'new': 2, 'percent': 0},
          'test': {'available': true, 'questions': 20, 'pass_percent': 70, 'passed': passed, 'attempts': 1, 'best_percent': passed ? 80 : 55},
          'rules': [for (var i = 0; i < 3; i++) nahwRuleJson(2, i, state: i == 0 ? 'learning' : 'new')],
          'lessons': const [],
        },
        {
          'id': 3, 'key': 'advanced', 'title_ar': 'المستوى المتقدم', 'title_en': 'Advanced', 'number': 3, 'in_band': band != 'primary', //
          'locked': !passed, 'passed': false, 'total': 3, 'completed': 0, 'mastery': {'new': 3, 'percent': 0},
          'test': {'available': passed, 'questions': 20, 'pass_percent': 70, 'passed': false, 'attempts': 0, 'best_percent': null},
          'rules': [for (var i = 0; i < 3; i++) nahwRuleJson(3, i)],
          'lessons': const [],
        },
      ],
    };

final nahwQuestionsJson = [
  {
    'key': 'nahw_exercise:120', 'source': 'nahw_exercise', 'ref': '120', 'rule_key': 'huruf_jarr', 'kind': 'choose', //
    'prompt': 'ما معنى الكاف في هذه الجملة؟\nالعِلْمُ كَالنُّورِ',
    'data': {'prompt_en': 'What does the letter kaf mean here?\nالعِلْمُ كَالنُّورِ', 'options': ['التشبيه', 'البداية', 'الملك', 'الوسيلة']},
  },
  {
    'key': 'nahw_exercise:121', 'source': 'nahw_exercise', 'ref': '121', 'rule_key': 'huruf_jarr', 'kind': 'fix', //
    'prompt': 'في الجملة خطأ واحد: حدّده ثم صحّحه.',
    'data': {
      'prompt_en': 'The sentence has one mistake: find it, then correct it.',
      'sentence': 'خَرَجَ التَّلَامِيذُ مِنَ الفَصْلُ',
      'words': ['خَرَجَ', 'التَّلَامِيذُ', 'مِنَ', 'الفَصْلُ'],
      'options': ['الفَصْلُ', 'الفَصْلَ', 'الفَصْلِ'],
    },
  },
  {
    // the same number as the first, from the games bank
    'key': 'game_item:120', 'source': 'game_item', 'ref': '120', 'rule_key': 'fail', 'kind': 'choose', //
    'prompt': 'الاسم بعد حرف الجر مجرور.',
    'data': {'prompt_en': 'The noun after a preposition is genitive.', 'options': ['صواب', 'خطأ'], 'options_en': ['True', 'False']},
  },
];

Map<String, dynamic> nahwDrawJson([String token = 't1']) =>
    {'token': token, 'level': {'id': 2}, 'count': 3, 'pass_percent': 70, 'expires_in_s': 10800, 'questions': nahwQuestionsJson};

/// [score] of 3 right. [changed]: the last question was edited since the draw, so it has no verdict.
Map<String, dynamic> nahwResultJson({int score = 3, bool changed = false, bool review = false, int left = 0}) {
  final results = [
    {
      'key': 'nahw_exercise:120', 'source': 'nahw_exercise', 'ref': '120', 'rule_key': 'huruf_jarr', 'kind': 'choose', 'answered': true, //
      'correct': score >= 1, 'expected': {'index': 0}, 'explanation': 'شبّهنا العلم بالنور، والكاف هي أداة التشبيه.',
    },
    {
      'key': 'nahw_exercise:121', 'source': 'nahw_exercise', 'ref': '121', 'rule_key': 'huruf_jarr', 'kind': 'fix', 'answered': true, //
      'correct': score >= 2, 'expected': {'wrong_index': 3, 'correct': 'الفَصْلِ'}, 'explanation': '«مِنْ» حرف جر، فالاسم بعده مجرور بالكسرة.',
    },
    if (!changed)
      {
        'key': 'game_item:120', 'source': 'game_item', 'ref': '120', 'rule_key': 'fail', 'kind': 'choose', 'answered': true, //
        'correct': score >= 3, 'expected': {'index': 0}, 'explanation': 'كل اسم بعد حرف الجر مجرور.',
      },
  ];
  final max = results.length, pass = score * 100 >= 70 * max;
  return {
    'score': score, 'max_score': max, 'percent': score * 100 ~/ max, 'stars': pass ? 3 : 0, 'passed': pass, 'pass_percent': 70, //
    'results': results,
    'rules': [
      {
        'rule_key': 'huruf_jarr', 'title_ar': 'حروف الجر والاسم المجرور', 'title_en': 'Prepositions and the genitive noun', //
        'correct': score.clamp(0, 2), 'wrong': 2 - score.clamp(0, 2), 'before': _mastery('learning'), 'after': _mastery(score >= 2 ? 'mastered' : 'weak'),
      },
    ],
    if (review) 'review': {'due': left, 'weak': left, 'next_at': null},
    if (!review) ...{
      'level_id': 2,
      'level_passed': pass,
      'next_level': {'id': 3, 'title_ar': 'المستوى المتقدم', 'title_en': 'Advanced', 'number': 3, 'locked': !pass},
    },
  };
}

Map<String, dynamic> nahwReviewJson({bool session = false, bool empty = false}) => {
      'due': empty ? 0 : 2,
      'weak': empty ? 0 : 2,
      'next_at': '2026-12-11T09:00:00',
      'rules': empty
          ? const []
          : [
              nahwRuleJson(1, 3, state: 'weak', summary: 'الفَاعِلُ اسم مرفوع يدل على من قام بالفعل.'),
              nahwRuleJson(2, 0, state: 'learning', summary: 'الاسم بعد حرف الجر مجرور، وعلامة جره الكسرة.'),
            ],
      'session': session && !empty ? {...nahwDrawJson('r1'), 'rule_keys': ['fail', 'huruf_jarr']} : null,
    };

/// The real lesson on prepositions, cut short. [ayah]: an example from the Quran in the server's shape.
Map<String, dynamic> nahwJarrLesson({Map<String, dynamic>? ayah, int reached = 0}) => {
      'id': 20, 'level_id': 2, 'rule_key': 'huruf_jarr', 'title_ar': 'حروف الجر والاسم المجرور', 'title_en': 'Prepositions and the genitive noun', //
      'body_ar': 'حروف الجر صغيرة الحجم قوية الأثر: ما إن تقف قبل الاسم حتى تجرّه فيُكسر آخره.\n'
          'أشهرها: مِنْ، إِلَى، عَنْ، عَلَى، فِي، وثلاثة تلتصق بالكلمة: البَاءُ، اللَّامُ، الكَافُ.\n'
          'والاسم بعدها اسم مجرور، وعلامة جره الكسرة: فِي البَيْتِ.',
      'stage_reached': reached,
      'examples': [
        {'type': 'plain', 'text': 'عَادَ العُمَّالُ مِنَ المَصْنَعِ', 'note': '«المَصْنَعِ» اسم مجرور بـ«مِنْ» وعلامة جره الكسرة.'},
        {'type': 'plain', 'text': 'كَتَبْتُ بِالقَلَمِ', 'note': '«القَلَمِ» اسم مجرور بالباء، والباء هنا للوسيلة.'},
        ?ayah,
      ],
      'mistakes': [
        {'wrong': 'جَلَسْتُ فِي الحَدِيقَةَ', 'right': 'جَلَسْتُ فِي الحَدِيقَةِ', 'why': '«فِي» حرف جر، فالاسم بعده مجرور بالكسرة.'},
        {'wrong': 'هَذَا الكِتَابُ لِالوَلَدِ', 'right': 'هَذَا الكِتَابُ لِلْوَلَدِ', 'why': 'تُحذف ألف (ال) في الكتابة إذا سبقتها اللام.'},
      ],
      'exercises': [
        {
          'id': 203, 'kind': 'case_ending', 'stage': 'practice', 'prompt': 'اضبط آخر الكلمة المحددة.', //
          'data': {
            'prompt_en': 'Choose the right ending of the marked word.',
            'options': ['الشَّجَرَةِ', 'الشَّجَرَةُ', 'الشَّجَرَةَ'],
            'sentence': 'هَبَطَ العُصْفُورُ عَلَى الشجرة',
            'word': 'الشجرة',
          },
          'answer': {'index': 0},
          'explanation': '«الشجرة» اسم مجرور بالكسرة لأن «عَلَى» حرف جر.',
        },
        for (final (i, q) in nahwQuestionsJson.take(2).indexed)
          {
            ...q,
            'id': 204 + i,
            'stage': 'practice',
            'answer': i == 0 ? {'index': 0} : {'wrong_index': 3, 'correct': 'الفَصْلِ'},
            'explanation': i == 0 ? 'شبّهنا العلم بالنور، والكاف هي أداة التشبيه.' : '«مِنْ» حرف جر، فالاسم بعده مجرور بالكسرة.',
          },
      ],
    };

/// A rule as GET /nahw/rules/{key} (and GET /nahw/levels/{id}/rules) answers it: the real lesson on prepositions is
/// its text, examples and mistakes.
Map<String, dynamic> nahwRuleDetailJson(int level, int i, {String state = 'new'}) {
  final lesson = nahwJarrLesson();
  final rule = nahwRuleJson(level, i, state: state, summary: 'الاسم بعد حرف الجر مجرور.');
  return {
    ...rule,
    'lessons': [for (final l in rule['lessons'] as List) {...l as Map<String, dynamic>, 'body_ar': lesson['body_ar']}],
    'examples': lesson['examples'],
    'mistakes': lesson['mistakes'],
    'attribution': null,
  };
}

/// Answers like the server, and keeps what was asked.
class FakeNahwHub extends NahwHubApi {
  FakeNahwHub({this.passed = false, this.emptyReview = false});

  bool passed, emptyReview;
  Map<String, dynamic> result = nahwResultJson();

  /// Thrown by the next calls, first one first.
  final fails = <Object>[];
  final bands = <String?>[];
  final submits = <({String token, List<Map<String, dynamic>> answers})>[];
  final rules = <String?>[];
  int draws = 0;

  /// What GET /nahw/levels/{id}/rules answers (null: it fails, as offline), and how often it was asked.
  List<Map<String, dynamic>>? levelRuleJson;
  int levelRuleCalls = 0;

  /// What GET /nahw/rules/{key} answers by key (a key missing: it fails), and the keys asked.
  Map<String, Map<String, dynamic>> ruleJson = {};
  final ruleCalls = <String>[];

  static const _down = ApiException(statusCode: 0, message: 'offline', type: ApiErrorType.network);

  @override
  Future<List<NahwRule>> levelRules(int levelId, {String? band}) async {
    levelRuleCalls++;
    final l = levelRuleJson;
    if (l == null) throw _down;
    return [for (final r in l) NahwRule.fromJson(r)];
  }

  @override
  Future<NahwRule> rule(String key, {String? band}) async {
    ruleCalls.add(key);
    final r = ruleJson[key];
    if (r == null) throw _down;
    return NahwRule.fromJson(r);
  }

  void _fail() {
    if (fails.isNotEmpty) throw fails.removeAt(0);
  }

  @override
  Future<NahwPath> path({String? band}) async {
    bands.add(band);
    _fail();
    return NahwPath.fromJson(nahwPathJson(band: band ?? 'primary', passed: passed));
  }

  @override
  Future<NahwHubDraw> drawTest(int levelId, {String? band}) async {
    _fail();
    return NahwHubDraw.from(nahwDrawJson('t${++draws}'))!;
  }

  @override
  Future<NahwHubResult> submitTest(int levelId, String token, List<Map<String, dynamic>> answers, {String? band}) async {
    submits.add((token: token, answers: answers));
    _fail();
    return NahwHubResult.fromJson(result);
  }

  @override
  Future<NahwReview> review({int? count, String? ruleKey, bool questions = true}) async {
    if (questions) rules.add(ruleKey);
    _fail();
    return NahwReview.fromJson(nahwReviewJson(session: questions, empty: emptyReview));
  }

  @override
  Future<NahwHubResult> submitReview(String token, List<Map<String, dynamic>> answers) async {
    submits.add((token: token, answers: answers));
    _fail();
    return NahwHubResult.fromJson(result);
  }
}
