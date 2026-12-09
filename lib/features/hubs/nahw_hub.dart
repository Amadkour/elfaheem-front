// lib/features/hubs/nahw_hub.dart — the grammar hub: the path of rules, a rule's page, the level test and the review of
// weak rules. Server: B5, ../back/docs/hubs/api_nahw.md. Lessons and their exercises stay on features/nahw (NahwApi,
// NahwLesson); a lesson's rule, examples and mistakes are `NahwLesson.extras` ([NahwLessonExtras]).
//
//   GET  /api/v1/nahw/path?band=                 NahwPath
//   GET  /api/v1/nahw/rules/{key}                NahwRule (with lessons, examples, mistakes)
//   GET  /api/v1/nahw/levels/{id}/rules          every rule of a level as above (the "Learn the rules" step)
//   POST /api/v1/nahw/levels/{id}/test/draw · …/test/submit
//   GET  /api/v1/me/nahw/review · POST /api/v1/me/nahw/review/submit
//
// A drawn question has NO answer (the server grades): draw it with [NahwHubQuestion.toExercise], collect the student's
// NahwResponse, send [NahwHubQuestion.answer]. For the result page `toExercise(expected: result.expected)` is the same
// exercise with its right answer filled in. Do not use `NahwExercise.supported` on a drawn question: use
// [NahwHubQuestion.supported].
//
// The path and the rules are kept for offline reading; tests and reviews need the network. Kill switches:
// `student_tab_nahw` (all), `nahw.tests`, `nahw.review`.
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/offline/sync/offline_reads.dart';
import 'package:flutter_education_app/features/nahw/nahw_models.dart';

import 'hubs_json.dart';
import 'quran_hub.dart' show QuranAttribution;

const String kNahwTestsFeature = 'nahw.tests';
const String kNahwReviewFeature = 'nahw.review';
bool nahwTestsOff() => AppConfig.disableList.contains(kNahwTestsFeature);
bool nahwReviewOff() => AppConfig.disableList.contains(kNahwReviewFeature);

/// The stage picker's keys, youngest first.
const List<String> kNahwBands = ['kg', 'primary', 'middle', 'secondary', 'university'];

/// Where I stand on a rule: [state] `new` | `weak` | `learning` | `mastered`, [box] 0–5.
class NahwMastery {
  const NahwMastery({this.state = 'new', this.box = 0, this.percent = 0, this.correct = 0, this.wrong = 0, this.due = false, this.dueAt});

  factory NahwMastery.fromJson(Object? v) {
    final m = hubMap(v);
    return NahwMastery(
      state: hubStrN(m['state']) ?? 'new',
      box: hubInt(m['box']),
      percent: hubInt(m['percent'], hubInt(m['box']) * 20),
      correct: hubInt(m['correct']),
      wrong: hubInt(m['wrong']),
      due: m['due'] == true,
      dueAt: hubUtc(m['due_at']),
    );
  }

  final String state;
  final int box, percent, correct, wrong;
  final bool due;
  final DateTime? dueAt;
}

/// A worked example: plain (`text`, `note`) or an ayah, drawn from [words] with [wordIndex] marked and its [role].
class NahwExample {
  const NahwExample({
    this.quran = false,
    this.lessonId,
    this.text = '',
    this.note = '',
    this.surah = 0,
    this.ayah = 0,
    this.surahName = const HubText('', ''),
    this.words = const [],
    this.wordIndex = -1,
    this.word = '',
    this.role = '',
    this.sourceRef = '',
  });

  factory NahwExample.fromJson(Map<String, dynamic> m) => NahwExample(
        quran: m['type'] == 'quran',
        lessonId: hubIntN(m['lesson_id']),
        text: hubStr(m['text']),
        note: hubStr(m['note']),
        surah: hubInt(m['surah']),
        ayah: hubInt(m['ayah']),
        surahName: HubText.fields(m, 'surah_name'),
        words: hubStrs(m['words']),
        wordIndex: hubInt(m['word_index'], -1),
        word: hubStr(m['word']),
        role: hubStr(m['role']),
        sourceRef: hubStr(m['source_ref']),
      );

  final bool quran;
  final int? lessonId;

  /// Shown exactly as sent.
  final String text;
  final String note;
  final int surah, ayah;
  final HubText surahName;
  final List<String> words;
  final int wordIndex;
  final String word, role, sourceRef;
}

typedef NahwMistake = ({String wrong, String right, String why});

/// What a lesson (or a rule) teaches with: examples, common mistakes, and the Quran source when one is an ayah.
class NahwLessonExtras {
  const NahwLessonExtras({this.ruleKey, this.examples = const [], this.mistakes = const [], this.attribution});

  factory NahwLessonExtras.fromJson(Object? v) {
    final m = hubMap(v);
    return NahwLessonExtras(
      ruleKey: hubStrN(m['rule_key']),
      examples: [for (final e in hubMaps(m['examples'])) NahwExample.fromJson(e)],
      mistakes: [for (final e in hubMaps(m['mistakes'])) (wrong: hubStr(e['wrong']), right: hubStr(e['right']), why: hubStr(e['why']))],
      attribution: QuranAttribution.from(m['attribution']),
    );
  }

  final String? ruleKey;
  final List<NahwExample> examples;
  final List<NahwMistake> mistakes;

  /// Show it whenever it is not null.
  final QuranAttribution? attribution;

  bool get isEmpty => examples.isEmpty && mistakes.isEmpty;
}

class NahwRule {
  const NahwRule({
    required this.key,
    required this.title,
    this.summary = '',
    this.band,
    this.level = 1,
    this.completed = false,
    this.mastery = const NahwMastery(),
    this.lessons = const [],
    this.extras = const NahwLessonExtras(),
    this.pathLevel,
    this.questions = 0,
    this.bankQuestions = 0,
    this.previousKey,
    this.nextKey,
  });

  factory NahwRule.fromJson(Object? v) {
    final m = hubMap(v);
    return NahwRule(
      key: hubStr(m['key']),
      title: HubText.fields(m, 'title'),
      summary: hubStr(m['summary']),
      band: hubStrN(m['band']),
      level: hubInt(m['level'], 1),
      completed: m['completed'] == true,
      mastery: NahwMastery.fromJson(m['mastery']),
      lessons: [for (final l in hubMaps(m['lessons'])) NahwLessonRef.from(l)],
      extras: NahwLessonExtras.fromJson(m),
      pathLevel: m['path_level'] is Map ? NahwPathLevel.fromJson(hubMap(m['path_level'])) : null,
      questions: hubInt(m['questions']),
      bankQuestions: hubInt(m['bank_questions']),
      previousKey: hubStrN(m['previous_key']),
      nextKey: hubStrN(m['next_key']),
    );
  }

  final String key;
  final HubText title;
  final String summary;
  final String? band;
  final int level;
  final bool completed;
  final NahwMastery mastery;
  final List<NahwLessonRef> lessons;

  // the rule's own page only (GET /nahw/rules/{key})
  final NahwLessonExtras extras;
  final NahwPathLevel? pathLevel;

  /// All the questions on it, and how many of them the games can ask.
  final int questions, bankQuestions;
  final String? previousKey, nextKey;
}

/// A level's test as the path shows it.
class NahwLevelTest {
  const NahwLevelTest({this.available = false, this.questions = 20, this.passPercent = 70, this.passed = false, this.attempts = 0, this.bestPercent});

  factory NahwLevelTest.fromJson(Object? v) {
    final m = hubMap(v);
    return NahwLevelTest(
      available: m['available'] == true,
      questions: hubInt(m['questions'], 20),
      passPercent: hubInt(m['pass_percent'], 70),
      passed: m['passed'] == true,
      attempts: hubInt(m['attempts']),
      bestPercent: hubIntN(m['best_percent']),
    );
  }

  /// False: locked, switched off, or too few questions.
  final bool available, passed;
  final int questions, passPercent, attempts;
  final int? bestPercent;
}

class NahwPathLevel {
  const NahwPathLevel({
    required this.id,
    required this.title,
    this.key = '',
    this.number = 1,
    this.inBand = false,
    this.locked = false,
    this.passed = false,
    this.total = 0,
    this.completed = 0,
    this.mastery = const {},
    this.percent = 0,
    this.test = const NahwLevelTest(),
    this.rules = const [],
    this.lessons = const [],
  });

  factory NahwPathLevel.fromJson(Map<String, dynamic> m) {
    final mas = hubMap(m['mastery']);
    return NahwPathLevel(
      id: hubInt(m['id']),
      key: hubStr(m['key']),
      title: HubText.fields(m, 'title'),
      number: hubInt(m['number'], 1),
      inBand: m['in_band'] == true,
      locked: m['locked'] == true,
      passed: m['passed'] == true,
      total: hubInt(m['total']),
      completed: hubInt(m['completed']),
      mastery: {for (final k in const ['new', 'weak', 'learning', 'mastered']) k: hubInt(mas[k])},
      percent: hubInt(mas['percent']),
      test: NahwLevelTest.fromJson(m['test']),
      rules: [for (final r in hubMaps(m['rules'])) NahwRule.fromJson(r)],
      lessons: [for (final l in hubMaps(m['lessons'])) NahwLessonRef.from(l)],
    );
  }

  final int id, number, total, completed;
  final String key;
  final HubText title;

  /// Part of the chosen stage.
  final bool inBand;

  /// A level opens when the one before it is [passed] (its test, or every lesson of it).
  final bool locked, passed;

  /// `new` | `weak` | `learning` | `mastered` → rules.
  final Map<String, int> mastery;
  final int percent;
  final NahwLevelTest test;
  final List<NahwRule> rules;

  /// Lessons that teach no rule: after the rules, often empty.
  final List<NahwLessonRef> lessons;
}

/// The review card: rules due now, and when the next one is.
class NahwReviewCount {
  const NahwReviewCount({this.due = 0, this.weak = 0, this.nextAt});

  static NahwReviewCount? from(Object? v) {
    if (v is! Map) return null;
    final m = hubMap(v);
    return NahwReviewCount(due: hubInt(m['due']), weak: hubInt(m['weak']), nextAt: hubUtc(m['next_at']));
  }

  final int due, weak;
  final DateTime? nextAt;
}

/// `GET /nahw/path`.
class NahwPath {
  const NahwPath({this.band, this.myBand, this.bands = const [], this.next, this.review, this.levels = const []});

  factory NahwPath.fromJson(Object? v) {
    final m = hubMap(v), n = hubMap(m['next']);
    return NahwPath(
      band: hubStrN(m['band']),
      myBand: hubStrN(m['my_band']),
      bands: [for (final b in hubMaps(m['bands'])) (key: hubStr(b['key']), rules: hubInt(b['rules']))],
      next: n.isEmpty ? null : (levelId: hubInt(n['level_id']), ruleKey: hubStrN(n['rule_key']), lessonId: hubInt(n['lesson_id'])),
      review: NahwReviewCount.from(m['review']),
      levels: [for (final l in hubMaps(m['levels'])) NahwPathLevel.fromJson(l)],
    );
  }

  /// The stage used (null = unknown: from the first level), and the student's own.
  final String? band, myBand;
  final List<({String key, int rules})> bands;

  /// The first lesson not finished in the stage.
  final ({int levelId, String? ruleKey, int lessonId})? next;

  /// Null = `nahw.review` is off.
  final NahwReviewCount? review;

  /// ALL the levels; [NahwPathLevel.inBand] marks the stage's own.
  final List<NahwPathLevel> levels;
}

// ── tests and reviews ────────────────────────────────────────────────────────

/// One drawn question (a lesson exercise or a question of the games bank).
class NahwHubQuestion {
  const NahwHubQuestion({
    required this.key,
    required this.source,
    required this.ref,
    required this.kind,
    required this.prompt,
    this.ruleKey,
    this.data = const {},
    this.difficulty = 1,
  });

  factory NahwHubQuestion.fromJson(Map<String, dynamic> m) => NahwHubQuestion(
        key: hubStr(m['key']),
        source: hubStr(m['source']),
        ref: hubStr(m['ref']),
        ruleKey: hubStrN(m['rule_key']),
        kind: hubStr(m['kind']),
        prompt: hubStr(m['prompt']),
        data: hubMap(m['data']),
        difficulty: hubInt(m['difficulty'], 1),
      );

  final String key;

  /// What "hide this question" takes: `nahw_exercise` | `game_item`, and the id.
  final String source, ref;
  final String? ruleKey;

  /// `choose` | `fill` | `classify` | `case_ending` | `fix`.
  final String kind;
  final String prompt;
  final Map<String, dynamic> data;
  final int difficulty;

  /// The exercise to draw, without an answer or ([expected]: a result's) with it. In the English app a bank question
  /// keeps its English options (`options_en`).
  NahwExercise toExercise({Object? expected, String explanation = ''}) {
    final en = data['options_en'];
    return NahwExercise(
      id: int.tryParse(ref) ?? 0,
      kind: kind,
      prompt: prompt,
      promptEn: hubStr(data['prompt_en']),
      data: AppConfig.lang != 'ar' && en is List && en.length == hubStrs(data['options']).length ? {...data, 'options': en} : data,
      answer: hubMap(expected),
      explanation: explanation,
      stage: 'test',
    );
  }

  /// Can be drawn and answered by this app.
  bool get supported {
    final e = toExercise();
    return switch (kind) {
      'choose' || 'case_ending' => e.options.length >= 2,
      'fill' => e.options.isNotEmpty || e.text.isNotEmpty,
      'classify' => e.items.isNotEmpty && e.categories.isNotEmpty,
      'fix' => e.words.length >= 2,
      _ => false,
    };
  }

  /// One item of `answers`.
  Map<String, dynamic> answer(NahwResponse r) => {'key': key, ...hubMap(r.toJson(toExercise()))};
}

/// A drawn test or review session.
class NahwHubDraw {
  const NahwHubDraw({required this.token, this.questions = const [], this.passPercent = 70, this.expiresInS = 10800, this.ruleKeys = const [], this.levelId});

  static NahwHubDraw? from(Object? v) {
    if (v is! Map) return null;
    final m = hubMap(v);
    return NahwHubDraw(
      token: hubStr(m['token']),
      questions: [for (final q in hubMaps(m['questions']).map(NahwHubQuestion.fromJson)) if (q.supported) q],
      passPercent: hubInt(m['pass_percent'], 70),
      expiresInS: hubInt(m['expires_in_s'], 10800),
      ruleKeys: hubStrs(m['rule_keys']),
      levelId: hubIntN(hubMap(m['level'])['id']),
    );
  }

  final String token;
  final List<NahwHubQuestion> questions;
  final int passPercent, expiresInS;

  /// A review's rules.
  final List<String> ruleKeys;

  /// A test's level.
  final int? levelId;
}

class NahwHubAnswer {
  const NahwHubAnswer({required this.key, this.source = '', this.ref = '', this.ruleKey, this.kind = '', this.answered = true, this.correct = false, this.excluded = false, this.expected, this.explanation = ''});

  factory NahwHubAnswer.fromJson(Map<String, dynamic> m) => NahwHubAnswer(
        key: hubStr(m['key']),
        source: hubStr(m['source']),
        ref: hubStr(m['ref']),
        ruleKey: hubStrN(m['rule_key']),
        kind: hubStr(m['kind']),
        answered: m['answered'] != false,
        correct: m['correct'] == true,
        excluded: m['excluded'] == true,
        expected: m['expected'],
        explanation: hubStr(m['explanation']),
      );

  final String key, source, ref, kind, explanation;
  final String? ruleKey;
  final bool answered, correct;

  /// Hidden by the student during the test and not answered: it is not in `max_score`.
  final bool excluded;

  /// The right answer as in NahwResult.expected.
  final Object? expected;
}

/// How a rule moved.
class NahwRuleMove {
  const NahwRuleMove({required this.ruleKey, required this.title, this.correct = 0, this.wrong = 0, this.before = const NahwMastery(), this.after = const NahwMastery()});

  factory NahwRuleMove.fromJson(Map<String, dynamic> m) => NahwRuleMove(
        ruleKey: hubStr(m['rule_key']),
        title: HubText.fields(m, 'title'),
        correct: hubInt(m['correct']),
        wrong: hubInt(m['wrong']),
        before: NahwMastery.fromJson(m['before']),
        after: NahwMastery.fromJson(m['after']),
      );

  final String ruleKey;
  final HubText title;
  final int correct, wrong;
  final NahwMastery before, after;
}

/// A submitted test or review.
class NahwHubResult {
  const NahwHubResult({
    this.duplicate = false,
    this.score = 0,
    this.maxScore = 0,
    this.percent = 0,
    this.stars = 0,
    this.passed = false,
    this.passPercent = 70,
    this.levelId,
    this.levelPassed = false,
    this.nextLevel,
    this.rules = const [],
    this.results = const [],
    this.review,
  });

  factory NahwHubResult.fromJson(Object? v) {
    final m = hubMap(v), n = hubMap(m['next_level']);
    return NahwHubResult(
      duplicate: m['duplicate'] == true,
      score: hubInt(m['score']),
      maxScore: hubInt(m['max_score']),
      percent: hubInt(m['percent']),
      stars: hubInt(m['stars']).clamp(0, 3),
      passed: m['passed'] == true,
      passPercent: hubInt(m['pass_percent'], 70),
      levelId: hubIntN(m['level_id']),
      levelPassed: m['level_passed'] == true,
      nextLevel: n.isEmpty ? null : NahwPathLevel.fromJson(n),
      rules: [for (final r in hubMaps(m['rules'])) NahwRuleMove.fromJson(r)],
      results: [for (final r in hubMaps(m['results'])) NahwHubAnswer.fromJson(r)],
      review: NahwReviewCount.from(m['review']),
    );
  }

  final bool duplicate, passed, levelPassed;
  final int score, maxScore, percent, stars, passPercent;

  /// A test only.
  final int? levelId;
  final NahwPathLevel? nextLevel;
  final List<NahwRuleMove> rules;
  final List<NahwHubAnswer> results;

  /// A review only: what is left.
  final NahwReviewCount? review;
}

/// `GET /me/nahw/review`.
class NahwReview {
  const NahwReview({this.count = const NahwReviewCount(), this.rules = const [], this.session});

  factory NahwReview.fromJson(Object? v) {
    final m = hubMap(v);
    return NahwReview(
      count: NahwReviewCount.from(m) ?? const NahwReviewCount(),
      rules: [for (final r in hubMaps(m['rules'])) NahwRule.fromJson(r)],
      session: NahwHubDraw.from(m['session']),
    );
  }

  final NahwReviewCount count;

  /// The due rules, weakest first.
  final List<NahwRule> rules;

  /// Null when nothing is due.
  final NahwHubDraw? session;
}

// ── calls ────────────────────────────────────────────────────────────────────

class NahwHubApi {
  NahwHubApi({ApiClient? api}) : _api = api ?? ApiClient();
  final ApiClient _api;

  /// [band]: the stage picker's choice ([kNahwBands]); null = the student's own.
  Future<NahwPath> path({String? band}) async => NahwPath.fromJson(
      await readThrough('nahw.hub.path.${band ?? ''}', () => _api.get('/api/v1/nahw/path', queryParams: {'band': ?band})));

  Future<NahwRule> rule(String key, {String? band}) async => NahwRule.fromJson(await readThrough(
      'nahw.hub.rule.$key.${band ?? ''}', () => _api.get('/api/v1/nahw/rules/$key', queryParams: {'band': ?band})));

  /// Every rule of a level, each as [rule] answers it, in the path's order (the "Learn the rules" step before the
  /// test reads them in one request). 404 `nahw_level_not_found`.
  Future<List<NahwRule>> levelRules(int levelId, {String? band}) async {
    final m = hubMap(await readThrough('nahw.hub.level_rules.$levelId.${band ?? ''}',
        () => _api.get('/api/v1/nahw/levels/$levelId/rules', queryParams: {'band': ?band})));
    return [for (final r in hubMaps(m['rules'])) NahwRule.fromJson(r)];
  }

  /// [band] = the path's. 403 `nahw_level_locked`, 409 `nahw_no_questions`.
  Future<NahwHubDraw> drawTest(int levelId, {String? band}) async =>
      NahwHubDraw.from(await _api.post('/api/v1/nahw/levels/$levelId/test/draw', body: {'band': ?band})) ?? const NahwHubDraw(token: '');

  /// [answers] = `question.answer(response)` of each answered one; a question left out is wrong. The same token again
  /// answers the first result (`duplicate`), so a retry is safe.
  Future<NahwHubResult> submitTest(int levelId, String token, List<Map<String, dynamic>> answers, {String? band}) async =>
      NahwHubResult.fromJson(await _api.post('/api/v1/nahw/levels/$levelId/test/submit', body: {'token': token, 'band': ?band, 'answers': answers}));

  /// [count] 1–20. [ruleKey]: practise that rule now, due or not. [questions] false = the card's numbers only.
  Future<NahwReview> review({int? count, String? ruleKey, bool questions = true}) async => NahwReview.fromJson(
      await _api.get('/api/v1/me/nahw/review', queryParams: {'count': ?count, 'rule_key': ?ruleKey, if (!questions) 'questions': false}));

  /// Questions left out do not count.
  Future<NahwHubResult> submitReview(String token, List<Map<String, dynamic>> answers) async =>
      NahwHubResult.fromJson(await _api.post('/api/v1/me/nahw/review/submit', body: {'token': token, 'answers': answers}));
}
