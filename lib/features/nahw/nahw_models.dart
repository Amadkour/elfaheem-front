// lib/features/nahw/nahw_models.dart — Arabic grammar (nahw) models and on-device grading (Learning Hub Phase 6,
// D-1349; server D-1343..D-1345). Tolerant readers: a missing field is a safe default, never a crash.
//
//   NahwLevel / NahwLessonRef / NahwProgress    GET /nahw/levels (and the parent's view of a child): levels beginner →
//                                               advanced, each with its lessons and my progress per lesson
//   NahwLesson / NahwExercise                   GET /nahw/lessons/{id}: the reading text and the exercises WITH their
//                                               answers (the device grades, so a lesson works offline)
//   NahwResponse / nahwGrade                    what the student picked and its score: choose 1 point, fill 1 point,
//                                               classify 1 point per item; an unknown kind is skipped (not counted)
//
// V5 G8 (server nahw_service.py / nahw_grade.py): the lesson is a path. Every exercise has a `stage` (example ->
// practice -> test); the lesson carries `stage_reached` (0..3) and `stages` [NahwStage]. Two more kinds:
// `case_ending` (a sentence, the target word, the same word with different endings: pick the right one) and `fix`
// (the sentence's words, one is wrong: tap it and give its correct form, or rewrite the sentence). A stage is
// submitted as `answers: [{exercise_id, ...}]` (NahwResponse.toAnswer) and the server grades it; [nahwLocalResults]
// grades the same way on the device so a result shows at once (and offline), the server's NahwResult list wins.
// Arabic text is compared like the server: canonical mark order, no tatweel, single spaces, WITH the tashkeel when
// the stored answer has harakat (a case ending is the point), without it otherwise ([nahwSameText]).
library;

import 'package:flutter_education_app/features/hubs/nahw_hub.dart' show NahwLessonExtras;
import 'package:flutter_education_app/features/learn_kit/learn_kit.dart' show learnText;

int _int(dynamic v, [int d = 0]) => v is num ? v.toInt() : int.tryParse('$v') ?? d;

Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

/// A list field of a payload; anything else (a string, a number, null) is no list.
List<dynamic> _list(dynamic v) => v is List ? v : const [];

List<Map<String, dynamic>> _maps(dynamic v) => v is List ? [for (final x in v) if (x is Map) Map<String, dynamic>.from(x)] : const [];

/// A student's result on one lesson.
class NahwProgress {
  const NahwProgress({
    required this.lessonId,
    this.bestScore = 0,
    this.maxScore = 0,
    this.attempts = 0,
    this.completed = false,
    this.stageReached,
  });

  final int lessonId;
  final int bestScore;
  final int maxScore;
  final int attempts;

  /// Reached 60 % once.
  final bool completed;

  /// The last stage finished (`example` | `practice` | `test`), null = none.
  final String? stageReached;

  int get percent => maxScore <= 0 ? 0 : ((bestScore / maxScore) * 100).round().clamp(0, 100);

  static NahwProgress? from(dynamic v) {
    if (v is! Map) return null;
    final m = Map<String, dynamic>.from(v);
    return NahwProgress(
      lessonId: _int(m['lesson_id']),
      bestScore: _int(m['best_score']),
      maxScore: _int(m['max_score']),
      attempts: _int(m['attempts']),
      completed: m['completed'] == true,
      stageReached: m['stage_reached'] is String ? m['stage_reached'] as String : null,
    );
  }
}

/// A lesson as listed under its level.
class NahwLessonRef {
  const NahwLessonRef({
    required this.id,
    required this.levelId,
    required this.titleAr,
    this.titleEn = '',
    this.exerciseCount = 0,
    this.progress,
    this.minutes = 0,
    this.bodyAr = '',
  });

  /// The reading text, when the answer carries it (a rule's page: GET /nahw/rules/{key}); '' otherwise.
  final String bodyAr;

  /// How long the lesson takes, an estimate (0: not told).
  final int minutes;

  final int id;
  final int levelId;
  final String titleAr;
  final String titleEn;
  final int exerciseCount;
  final NahwProgress? progress;

  String get title => learnText(titleAr, titleEn);

  static NahwLessonRef from(Map<String, dynamic> m) => NahwLessonRef(
        id: _int(m['id']),
        levelId: _int(m['level_id']),
        titleAr: '${m['title_ar'] ?? ''}',
        titleEn: '${m['title_en'] ?? ''}',
        exerciseCount: _int(m['exercise_count']),
        minutes: _int(m['minutes']),
        progress: NahwProgress.from(m['progress']),
        bodyAr: '${m['body_ar'] ?? ''}',
      );
}

class NahwLevel {
  const NahwLevel({
    required this.id,
    required this.key,
    required this.titleAr,
    this.titleEn = '',
    this.stageId,
    this.gradeId,
    this.total = 0,
    this.completed = 0,
    this.lessons = const [],
  });

  final int id;
  final String key;
  final String titleAr;
  final String titleEn;

  /// The stage / grade the level is linked to (null = for everyone).
  final int? stageId;
  final int? gradeId;
  final int total;
  final int completed;
  final List<NahwLessonRef> lessons;

  String get title => learnText(titleAr, titleEn);

  /// 0..1 of the lessons completed.
  double get fraction => total <= 0 ? 0 : (completed / total).clamp(0, 1).toDouble();

  static NahwLevel from(Map<String, dynamic> m) {
    final lessons = [for (final l in _maps(m['lessons'])) NahwLessonRef.from(l)];
    return NahwLevel(
      id: _int(m['id']),
      key: '${m['key'] ?? ''}',
      titleAr: '${m['title_ar'] ?? ''}',
      titleEn: '${m['title_en'] ?? ''}',
      stageId: m['stage_id'] == null ? null : _int(m['stage_id']),
      gradeId: m['grade_id'] == null ? null : _int(m['grade_id']),
      total: m['total'] == null ? lessons.length : _int(m['total']),
      completed: m['completed'] == null ? lessons.where((l) => l.progress?.completed == true).length : _int(m['completed']),
      lessons: lessons,
    );
  }

  static List<NahwLevel> listFrom(dynamic v) => [for (final l in _maps(_map(v)['levels'])) NahwLevel.from(l)];
}

/// A category of a classify exercise.
class NahwCategory {
  const NahwCategory(this.key, this.labelAr, this.labelEn);
  final String key;
  final String labelAr;
  final String labelEn;
  String get label => learnText(labelAr, labelEn);
}

class NahwExercise {
  const NahwExercise({
    required this.id,
    required this.kind,
    required this.prompt,
    this.promptEn = '',
    this.data = const {},
    this.answer = const {},
    this.explanation = '',
    this.stage = 'practice',
  });

  final int id;

  /// `choose` | `fill` | `classify` | `case_ending` | `fix` (`order` and any other kind are skipped).
  final String kind;
  final String prompt;
  final String promptEn;
  final Map<String, dynamic> data;
  final Map<String, dynamic> answer;
  final String explanation;

  /// `example` | `practice` | `test` (V5 G8; missing = practice).
  final String stage;

  static const kinds = {'choose', 'fill', 'classify', 'case_ending', 'fix'};

  bool get supported =>
      kinds.contains(kind) &&
      switch (kind) {
        // a right option outside the list could never be picked
        'choose' => options.isNotEmpty && answer['index'] is num && answerIndex >= 0 && answerIndex < options.length,
        'case_ending' => options.length >= 2 && answerIndex >= 0 && answerIndex < options.length,
        // the right word has to be one of the words offered
        'fill' => (answer['text'] ?? '').toString().trim().isNotEmpty && options.any((o) => nahwSameText(o, '${answer['text']}')),
        'fix' => words.length >= 2 && fixIndex >= 0 && fixIndex < words.length && fixCorrect.isNotEmpty,
        _ => items.isNotEmpty && categories.isNotEmpty && answerItems.length == items.length,
      };

  /// choose / case_ending: the right option.
  int get answerIndex => _int(answer['index'], -1);

  /// case_ending / fix: the sentence.
  String get sentence => '${data['sentence'] ?? ''}'.trim().isNotEmpty ? '${data['sentence']}'.trim() : words.join(' ');

  /// case_ending: the word whose ending is asked (empty: the options' bare word is looked for in the sentence).
  String get targetWord => '${data['word'] ?? ''}'.trim();

  /// fix: the sentence's words in order.
  List<String> get words => [for (final w in _list(data['words'])) '$w'];

  /// fix: the wrong word's place and its correct form.
  int get fixIndex => _int(answer['wrong_index'], -1);
  String get fixCorrect => '${answer['correct'] ?? ''}'.trim();

  /// fix: the corrected sentence (the stored one, else the words with the wrong one replaced).
  String get fixedSentence {
    final s = '${answer['sentence'] ?? ''}'.trim();
    if (s.isNotEmpty) return s;
    final w = [...words];
    if (fixIndex >= 0 && fixIndex < w.length) w[fixIndex] = fixCorrect;
    return w.join(' ');
  }

  String get title => learnText(prompt, promptEn);

  /// choose / fill: the choices.
  List<String> get options => [for (final o in _list(data['options'])) '$o'];

  /// fill: the sentence with `___` where the answer goes.
  String get text => '${data['text'] ?? ''}';

  /// classify: the words / sentences to sort.
  List<String> get items => [for (final i in _list(data['items'])) i is Map ? '${i['text'] ?? ''}' : '$i'];

  List<NahwCategory> get categories => [
        for (final c in _maps(data['categories'])) NahwCategory('${c['key'] ?? ''}', '${c['label_ar'] ?? ''}', '${c['label_en'] ?? ''}'),
      ];

  List<String> get answerItems => [for (final a in _list(answer['items'])) '$a'];

  int get maxScore => kind == 'classify' ? items.length : 1;

  static NahwExercise from(Map<String, dynamic> m) {
    final data = _map(m['data']);
    return NahwExercise(
      id: _int(m['id']),
      kind: '${m['kind'] ?? ''}',
      prompt: '${m['prompt'] ?? ''}',
      promptEn: '${data['prompt_en'] ?? ''}',
      data: data,
      answer: _map(m['answer']),
      explanation: '${m['explanation'] ?? ''}',
      stage: nahwStageKeys.contains(m['stage']) ? '${m['stage']}' : 'practice',
    );
  }
}

/// The three exercise stages, in order (stage numbers 1..3).
const nahwStageKeys = ['example', 'practice', 'test'];

/// One stage of a lesson's path, as the server says it.
class NahwStage {
  const NahwStage({
    required this.stage,
    required this.key,
    this.count = 0,
    this.skipped = false,
    this.locked = false,
    this.passed = false,
    this.stars = 0,
  });

  /// 1..3.
  final int stage;

  /// `example` | `practice` | `test`.
  final String key;
  final int count;

  /// No exercises in it: passed by itself and not shown.
  final bool skipped;

  /// The previous stage is not finished yet.
  final bool locked;
  final bool passed;

  /// 0..3.
  final int stars;

  static NahwStage from(Map<String, dynamic> m) => NahwStage(
        stage: _int(m['stage']),
        key: '${m['key'] ?? ''}',
        count: _int(m['count']),
        skipped: m['skipped'] == true,
        locked: m['locked'] == true,
        passed: m['passed'] == true,
        stars: _int(m['stars']).clamp(0, 3),
      );

  static List<NahwStage> listFrom(dynamic v) => [
        for (final s in _maps(v).map(NahwStage.from))
          if (nahwStageKeys.contains(s.key)) s,
      ];

  /// The server's rule when an older payload has no `stages`: an empty stage is skipped, a stage opens once the one
  /// before it is finished.
  static List<NahwStage> derive(Map<String, int> counts, int reached) {
    final total = counts.values.fold(0, (a, b) => a + b);
    return [
      for (var n = 1; n <= nahwStageKeys.length; n++)
        NahwStage(
          stage: n,
          key: nahwStageKeys[n - 1],
          count: counts[nahwStageKeys[n - 1]] ?? 0,
          skipped: total > 0 && (counts[nahwStageKeys[n - 1]] ?? 0) == 0,
          locked: n > reached + 1,
          passed: n <= reached,
        ),
    ];
  }
}

/// How many stages count as finished from a stored `stage_reached` (the empty stages after it are skipped too).
int nahwReachedFrom(String? stageReached, bool completed, Map<String, int> counts) {
  var r = nahwStageKeys.indexOf(stageReached ?? '') + 1;
  if (completed) r = nahwStageKeys.length;
  if (counts.values.fold(0, (a, b) => a + b) > 0) {
    while (r < nahwStageKeys.length && (counts[nahwStageKeys[r]] ?? 0) == 0) {
      r++;
    }
  }
  return r;
}

class NahwLesson {
  const NahwLesson({
    required this.id,
    required this.levelId,
    required this.titleAr,
    this.titleEn = '',
    this.bodyAr = '',
    this.exercises = const [],
    this.progress,
    this.stageReached = 0,
    this.stages = const [],
    this.extras = const NahwLessonExtras(),
  });

  /// The rule it teaches, its examples (an ayah among them) and the common mistakes (hubs B5).
  final NahwLessonExtras extras;

  final int id;
  final int levelId;
  final String titleAr;
  final String titleEn;

  /// The reading text (Arabic: the subject is Arabic grammar).
  final String bodyAr;

  /// Only the kinds the app can grade.
  final List<NahwExercise> exercises;
  final NahwProgress? progress;

  /// How many stages are finished (0..3).
  final int stageReached;

  /// example, practice, test (always three; [visibleStages] drops the skipped ones).
  final List<NahwStage> stages;

  String get title => learnText(titleAr, titleEn);

  int get maxScore => exercises.fold(0, (s, e) => s + e.maxScore);

  /// The exercises of one stage, in the lesson's order.
  List<NahwExercise> stageExercises(String key) => [for (final e in exercises) if (e.stage == key) e];

  List<NahwStage> get visibleStages => [for (final s in stages) if (!s.skipped) s];

  NahwStage? stage(String key) => stages.where((s) => s.key == key).firstOrNull;

  /// The first open stage not passed yet (null = every stage done).
  NahwStage? get nextStage => visibleStages.where((s) => !s.passed && !s.locked).firstOrNull;

  /// The lesson without the exercises the student hid: an emptied stage is skipped, the rest of the path stays.
  NahwLesson without(Set<int> ids) {
    final left = [for (final e in exercises) if (!ids.contains(e.id)) e];
    final counts = {for (final k in nahwStageKeys) k: left.where((e) => e.stage == k).length};
    final old = {for (final s in stages) s.key: s};
    var reached = stageReached;
    while (left.isNotEmpty && reached < nahwStageKeys.length && (counts[nahwStageKeys[reached]] ?? 0) == 0) {
      reached++;
    }
    return NahwLesson(
      id: id,
      levelId: levelId,
      titleAr: titleAr,
      titleEn: titleEn,
      bodyAr: bodyAr,
      exercises: left,
      progress: progress,
      stageReached: reached,
      stages: [
        for (final s in NahwStage.derive(counts, reached))
          NahwStage(stage: s.stage, key: s.key, count: s.count, skipped: s.skipped, locked: s.locked, passed: s.passed, stars: old[s.key]?.stars ?? 0),
      ],
      extras: extras,
    );
  }

  /// The same lesson with the path the server answered after a stage.
  NahwLesson withStages(int reached, List<NahwStage> next, {NahwProgress? progress}) => NahwLesson(
        id: id,
        levelId: levelId,
        titleAr: titleAr,
        titleEn: titleEn,
        bodyAr: bodyAr,
        exercises: exercises,
        progress: progress ?? this.progress,
        stageReached: reached.clamp(0, 3),
        stages: next.length == nahwStageKeys.length ? next : stages,
        extras: extras,
      );

  static NahwLesson from(dynamic v) {
    final m = _map(v);
    final exercises = [
      for (final e in _maps(m['exercises']).map(NahwExercise.from))
        if (e.supported) e,
    ];
    final progress = NahwProgress.from(m['progress']);
    final counts = {for (final k in nahwStageKeys) k: exercises.where((e) => e.stage == k).length};
    // inside 0..3 before the path is worked out from it (a negative reach would lock the first stage)
    final reached = (m['stage_reached'] is num
            ? _int(m['stage_reached'])
            : nahwReachedFrom(progress?.stageReached, progress?.completed ?? false, counts))
        .clamp(0, nahwStageKeys.length);
    final stages = NahwStage.listFrom(m['stages']);
    return NahwLesson(
      id: _int(m['id']),
      levelId: _int(m['level_id']),
      titleAr: '${m['title_ar'] ?? ''}',
      titleEn: '${m['title_en'] ?? ''}',
      bodyAr: '${m['body_ar'] ?? ''}',
      exercises: exercises,
      progress: progress,
      stageReached: reached.clamp(0, 3),
      stages: stages.length == nahwStageKeys.length ? stages : NahwStage.derive(counts, reached),
      extras: NahwLessonExtras.fromJson(m),
    );
  }
}

/// What the student picked on one exercise: choose / case_ending → [choice] (option index), fill → [choice] (option
/// index) or [text] (typed), classify → [items] (a category key per item, null = not sorted yet), fix → [wrongIndex]
/// + [choice] (an option) or [text] (typed), or [sentence] (the whole sentence rewritten).
class NahwResponse {
  const NahwResponse({this.choice, this.text, this.items = const [], this.wrongIndex, this.sentence});

  final int? choice;
  final String? text;
  final List<String?> items;

  /// fix: the word tapped as wrong.
  final int? wrongIndex;

  /// fix (rebuild mode): the sentence written again.
  final String? sentence;

  NahwResponse withChoice(int i) => NahwResponse(choice: i, text: text, items: items, wrongIndex: wrongIndex, sentence: sentence);

  NahwResponse withItem(int index, String key, int count) {
    final next = List<String?>.filled(count, null);
    for (var i = 0; i < count && i < items.length; i++) {
      next[i] = items[i];
    }
    next[index] = key;
    return NahwResponse(choice: choice, text: text, items: next, wrongIndex: wrongIndex, sentence: sentence);
  }

  /// classify: [index] back to the unsorted words.
  NahwResponse withoutItem(int index, int count) {
    final next = List<String?>.filled(count, null);
    for (var i = 0; i < count && i < items.length; i++) {
      next[i] = i == index ? null : items[i];
    }
    return NahwResponse(choice: choice, text: text, items: next, wrongIndex: wrongIndex, sentence: sentence);
  }

  /// fix: a word tapped (the picked correction starts again).
  NahwResponse withWrong(int i) => NahwResponse(wrongIndex: i);

  /// fix / fill: the typed text (the picked option is dropped).
  NahwResponse withText(String v) => NahwResponse(text: v, items: items, wrongIndex: wrongIndex);

  /// fix: the rewritten sentence (rebuild mode).
  NahwResponse withSentence(String v) => NahwResponse(sentence: v);

  /// fix: the correction given (an option or the typed text).
  String fixGiven(NahwExercise e) {
    final o = e.options;
    return choice != null && choice! < o.length ? o[choice!] : (text ?? '').trim();
  }

  /// Ready to check.
  bool complete(NahwExercise e) => switch (e.kind) {
        'choose' || 'case_ending' => choice != null,
        'fill' => choice != null || (text ?? '').trim().isNotEmpty,
        'classify' => items.length == e.items.length && items.every((k) => k != null),
        'fix' => (sentence ?? '').trim().isNotEmpty || (wrongIndex != null && fixGiven(e).isNotEmpty),
        _ => false,
      };

  /// The answer as the server reads it (nahw_grade.py), without the exercise id.
  Object? toJson(NahwExercise e) => switch (e.kind) {
        'choose' || 'case_ending' => {'index': choice},
        'fill' => {'text': choice != null && choice! < e.options.length ? e.options[choice!] : (text ?? '').trim()},
        'classify' => {'items': items},
        'fix' => (sentence ?? '').trim().isNotEmpty
            ? {'sentence': sentence!.trim()}
            : {'wrong_index': wrongIndex, 'correct': fixGiven(e)},
        _ => null,
      };

  /// One item of an attempt's `answers` (V5 G8): `{exercise_id, …per kind}`.
  Map<String, dynamic> toAnswer(NahwExercise e) => {
        'exercise_id': e.id,
        ...?(toJson(e) as Map<String, dynamic>?),
      };
}

/// The worked answer of [e] (the example stage shows it filled in and marked).
NahwResponse nahwWorkedResponse(NahwExercise e) => switch (e.kind) {
      'choose' || 'case_ending' => NahwResponse(choice: e.answerIndex),
      'fill' => NahwResponse(
          choice: (() {
            final i = e.options.indexWhere((o) => nahwNorm(o) == nahwNorm('${e.answer['text'] ?? ''}'));
            return i < 0 ? null : i;
          })(),
          text: '${e.answer['text'] ?? ''}'),
      'classify' => NahwResponse(items: [...e.answerItems]),
      'fix' => NahwResponse(
          wrongIndex: e.fixIndex,
          choice: (() {
            final i = e.options.indexWhere((o) => nahwNorm(o) == nahwNorm(e.fixCorrect));
            return i < 0 ? null : i;
          })(),
          text: e.fixCorrect),
      _ => const NahwResponse(),
    };

class NahwGrade {
  const NahwGrade(this.score, this.max, {this.itemsRight = const []});
  final int score;
  final int max;

  /// classify: right / wrong per item.
  final List<bool> itemsRight;

  bool get correct => score == max;
}

// ── Arabic text as the server compares it (nahw_grade.py) ─────────────────────

/// fathatan … sukun (U+064B..U+0652): their canonical combining classes rise with the code point, so sorting a run
/// of them by code point is the NFC order (shadda + fatha typed either way compare equal).
bool _isHaraka(int c) => c >= 0x064B && c <= 0x0652;

/// Every Arabic mark the server drops when the stored answer has no harakat.
bool _isMark(int c) =>
    (c >= 0x0610 && c <= 0x061A) || (c >= 0x064B && c <= 0x065F) || c == 0x0670 || (c >= 0x06D6 && c <= 0x06ED);

const int _tatweel = 0x0640;

/// Canonical mark order, no tatweel, single spaces; `marks: false` also drops the tashkeel.
String nahwNorm(String text, {bool marks = true}) {
  final out = <int>[];
  final run = <int>[];
  void flush() {
    run.sort();
    out.addAll(run);
    run.clear();
  }

  for (final c in text.runes) {
    if (c == _tatweel) continue;
    if (!marks && _isMark(c)) continue;
    if (_isHaraka(c)) {
      run.add(c);
      continue;
    }
    flush();
    out.add(c);
  }
  flush();
  return String.fromCharCodes(out).trim().replaceAll(RegExp(r'\s+'), ' ');
}

/// The text carries a haraka (U+064B..U+0652).
bool nahwHasHarakat(String text) => text.runes.any(_isHaraka);

/// [given] equals [stored]: with the tashkeel when [stored] has harakat (or [withMarks] says so), else without.
bool nahwSameText(String given, String stored, {bool? withMarks}) {
  final m = withMarks ?? nahwHasHarakat(stored);
  final want = nahwNorm(stored, marks: m);
  return want.isNotEmpty && nahwNorm(given, marks: m) == want;
}

/// Grades [r] on the device against the answer the lesson carries.
NahwGrade nahwGrade(NahwExercise e, NahwResponse r) {
  switch (e.kind) {
    case 'choose':
      return NahwGrade(r.choice == _int(e.answer['index'], -1) ? 1 : 0, 1);
    case 'case_ending':
      if (r.choice != null) return NahwGrade(r.choice == e.answerIndex ? 1 : 0, 1);
      final i = e.answerIndex;
      return NahwGrade(i >= 0 && i < e.options.length && nahwSameText(r.text ?? '', e.options[i], withMarks: true) ? 1 : 0, 1);
    case 'fill':
      final got = r.choice != null && r.choice! < e.options.length ? e.options[r.choice!] : (r.text ?? '');
      return NahwGrade(nahwSameText(got, '${e.answer['text'] ?? ''}') ? 1 : 0, 1);
    case 'classify':
      final want = e.answerItems;
      final right = [for (var i = 0; i < want.length; i++) i < r.items.length && r.items[i] == want[i]];
      return NahwGrade(right.where((x) => x).length, want.length, itemsRight: right);
    case 'fix':
      if ((r.sentence ?? '').trim().isNotEmpty) return NahwGrade(nahwSameText(r.sentence!, e.fixedSentence) ? 1 : 0, 1);
      return NahwGrade(r.wrongIndex == e.fixIndex && nahwSameText(r.fixGiven(e), e.fixCorrect) ? 1 : 0, 1);
  }
  return const NahwGrade(0, 0);
}

/// One exercise's verdict after a stage (the server's `results` item, or the device's own).
class NahwResult {
  const NahwResult({
    required this.exerciseId,
    this.kind = '',
    this.answered = true,
    this.correct = false,
    this.expected,
    this.explanation = '',
    this.graded = true,
    this.leftOut = false,
  });

  /// The student hid it during the test: not in the score, neither right nor wrong ([graded] is false too).
  final bool leftOut;

  /// False: no verdict came for it (the question was changed meanwhile): neither right nor wrong, and not in the score.
  final bool graded;

  final int exerciseId;
  final String kind;
  final bool answered;
  final bool correct;

  /// The right answer in the server's shape (choose {index}, fill {text}, classify {items}, case_ending {index, text},
  /// fix {wrong_index, correct, sentence}).
  final Object? expected;
  final String explanation;

  static NahwResult from(Map<String, dynamic> m) => NahwResult(
        exerciseId: _int(m['exercise_id']),
        kind: '${m['kind'] ?? ''}',
        answered: m['answered'] != false,
        correct: m['correct'] == true,
        graded: m['correct'] is bool,
        expected: m['expected'],
        explanation: '${m['explanation'] ?? ''}',
      );

  static List<NahwResult> listFrom(dynamic v) => [for (final m in _maps(v)) NahwResult.from(m)];
}

/// The server's rule on the device: one point per exercise (a classify counts when every item is right).
List<NahwResult> nahwLocalResults(List<NahwExercise> exercises, Map<int, NahwResponse> responses) => [
      for (final e in exercises)
        NahwResult(
          exerciseId: e.id,
          kind: e.kind,
          answered: responses.containsKey(e.id),
          correct: responses[e.id] != null && nahwGrade(e, responses[e.id]!).correct,
          expected: nahwExpected(e),
          explanation: e.explanation,
        ),
    ];

/// The right answer of [e] in the server's `expected` shape.
Object? nahwExpected(NahwExercise e) => switch (e.kind) {
      'case_ending' => {'index': e.answerIndex, 'text': e.answerIndex >= 0 && e.answerIndex < e.options.length ? e.options[e.answerIndex] : null},
      'fix' => {'wrong_index': e.fixIndex, 'correct': e.fixCorrect, 'sentence': e.fixedSentence},
      _ => e.answer,
    };

/// The pass mark of a stage (the server's PASS_RATIO).
const double kNahwPassRatio = 0.6;

bool nahwPassed(int score, int max) => max > 0 && score >= kNahwPassRatio * max;
