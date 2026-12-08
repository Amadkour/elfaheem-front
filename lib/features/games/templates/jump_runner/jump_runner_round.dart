// lib/features/games/templates/jump_runner/jump_runner_round.dart — the steps of Jump Runner (hubs E2), pure.
//
//   RunMode         pick    a question with one right answer (mcq, true_false)
//                   sort    one word of a classify item: its group (or its case) is the right gate
//                   word    one empty place of a sequence item: the right word is the next one of the sentence
//   RunOption       one gate sign: the value it reports, its text, whether it is right
//   RunStep         one thing to choose: the item, what is asked, the signs, the trace answer of a sign
//   planRunSteps    the steps in the draw's order: a classify item is one step per word (then one per word that has a
//                   case), a sequence item one step per empty place
//   splitGates      the signs of a step over the gates: at most 2 at once while more are left (so one height is always
//                   free to say "not here"), the last gate may fill all three
//   planSection     what stands on the road before a step's gates (obstacles and coins), by how rich the round is. Every
//                   piece leaves room for a jump, a landing and the next decision
//   runPace / runTier / runMultiplier / runHold   how the round gets faster and richer, what a combo is worth, how long
//                   the signs wait to be read
//
// The trace (CONTRACT §5): `mcq` an option index, `true_false` 1 / 0, `classify` [token, bucket] and
// [token, bucket, case], `sequence` [slot, token].
library;

import 'dart:math' as math;

import 'package:flutter_education_app/features/games/core/game_items.dart';

/// The lives of a round when the level sets none.
const int kRunLives = 3;

/// The heights of a gate: the road, an island, a higher island.
const int kRunLanes = 3;

/// The most signs one step shows (CONTRACT §3: mcq 2..6).
const int kRunMaxOptions = 6;

/// The arcade points (never the graded score).
const int kRunPoints = 100;
const int kRunCoinPoints = 10;
const int kRunPerfectPoints = 200;

/// The run of right answers from which the owl is golden and pulls the coins in.
const int kRunHotFrom = 3;

enum RunMode { pick, sort, word }

class RunOption {
  const RunOption(this.value, this.text, {required this.correct});

  /// What it reports: an option, bucket, case or token index, or 1 / 0 for true / false.
  final int value;
  final String text;
  final bool correct;
}

class RunStep {
  const RunStep({
    required this.item,
    required this.mode,
    required this.prompt,
    required this.options,
    this.focus = '',
    this.unit = 0,
    this.bucket,
    this.words = const [],
    this.blanks = const {},
    this.first = true,
    this.last = true,
    this.explain = '',
  });

  /// The item's position in the draw (the trace's `i`).
  final int item;
  final RunMode mode;
  final String prompt;

  /// The word a sort step asks for.
  final String focus;

  /// The token of a sort step, the place of a word step.
  final int unit;

  /// A case step of a classify item reports the word's own bucket with the case.
  final int? bucket;

  /// The sentence of a word step, and its empty places that are still to come (this one included).
  final List<String> words;
  final Set<int> blanks;

  /// The first / last step of its item: a later one has a shorter road before it.
  final bool first, last;

  /// Why the answer is right (the item's explanation, may be empty).
  final String explain;
  final List<RunOption> options;

  RunOption get right => options.firstWhere((o) => o.correct);

  /// The trace answer of running through [o].
  Object answerOf(RunOption o) => switch (mode) {
        RunMode.pick => o.value,
        RunMode.sort => bucket == null ? [unit, o.value] : [unit, bucket!, o.value],
        RunMode.word => [unit, o.value],
      };
}

String _text(Object? v, String lang) {
  if (v is Map && v.containsKey('text')) return _text(v['text'], lang);
  return v is Map ? GameText.from(v).of(lang) : isolateMath('${v ?? ''}');
}

bool _sacred(GameItem i) => i.sacred || i.sourceKind == 'quran' || i.sourceKind == 'hadith';

int _keyAt(Object? groups, Object? key) => groups is List ? groups.indexWhere((g) => g is Map && g['key'] == key) : -1;

/// True when Jump Runner can play [item]. Sacred text is never run through.
bool runPlays(GameItem item) {
  if (_sacred(item)) return false;
  final b = item.body;
  switch (item.type) {
    case ItemType.trueFalse:
      return b['answer'] is bool || b['answer'] is num;
    case ItemType.mcq:
      final n = (b['options'] as List?)?.length ?? 0;
      final a = b['answer'];
      return n >= 2 && a is num && a >= 0 && a < n;
    case ItemType.classify:
      final tokens = b['tokens'], buckets = b['buckets'];
      return tokens is List && buckets is List && buckets.length >= 2 && tokens.any((t) => t is Map && _keyAt(buckets, t['bucket']) >= 0);
    case ItemType.sequence:
      final tokens = b['tokens'], extra = b['extra'], blanks = b['blanks'];
      if (tokens is! List || blanks is! List || blanks.isEmpty) return false;
      return tokens.length + (extra is List ? extra.length : 0) >= 2 && item.intList('blanks').every((s) => s >= 0 && s < tokens.length);
    default:
      return false;
  }
}

/// The indices 0..n-1 in the draw's screen order; a `show` that forgot one still shows it.
List<int> _order(GameItem item, int n) {
  final seen = <int>{};
  final order = [for (final i in item.show) if (i >= 0 && i < n && seen.add(i)) i];
  for (var i = 0; i < n; i++) {
    if (seen.add(i)) order.add(i);
  }
  return order;
}

/// At most [most] of [all], the right one always among them, in their order.
List<int> _keep(List<int> all, int right, int most) {
  final shown = all.take(most).toList();
  if (all.contains(right) && !shown.contains(right)) shown[shown.length - 1] = right;
  return shown;
}

RunStep _question(GameItem item, String lang, String yes, String no) {
  final b = item.body;
  final prompt = item.prompt.of(lang), explain = item.explain.of(lang);
  if (item.type == ItemType.trueFalse) {
    final ans = b['answer'] == true || b['answer'] == 1;
    return RunStep(item: item.n, mode: RunMode.pick, prompt: prompt, explain: explain, options: [
      RunOption(1, yes, correct: ans),
      RunOption(0, no, correct: !ans),
    ]);
  }
  final options = b['options'] as List, right = (b['answer'] as num).toInt();
  return RunStep(item: item.n, mode: RunMode.pick, prompt: prompt, explain: explain, options: [
    for (final i in _keep(_order(item, options.length), right, kRunMaxOptions)) RunOption(i, _text(options[i], lang), correct: i == right),
  ]);
}

Iterable<RunStep> _sort(GameItem item, String lang) sync* {
  final b = item.body;
  final tokens = b['tokens'] as List, buckets = b['buckets'] as List, cases = b['cases'];
  final order = [for (final i in _order(item, tokens.length)) if (tokens[i] is Map && _keyAt(buckets, (tokens[i] as Map)['bucket']) >= 0) i];
  final rows = <(int, bool)>[
    for (final i in order) (i, false),
    if (cases is List && cases.length >= 2)
      for (final i in order) if (_keyAt(cases, (tokens[i] as Map)['case']) >= 0) (i, true),
  ];
  for (var k = 0; k < rows.length; k++) {
    final (i, byCase) = rows[k];
    final t = tokens[i] as Map, groups = byCase ? cases as List : buckets;
    final right = _keyAt(groups, t[byCase ? 'case' : 'bucket']);
    // from three groups on: the right one and two others, which change from word to word
    final all = [for (var g = 0; g < groups.length; g++) if (groups[g] is Map) g];
    final others = [for (final g in all) if (g != right) g];
    final shown = others.length < kRunLanes ? all : ([right, others[i % others.length], others[(i + 1) % others.length]]..sort());
    yield RunStep(
      item: item.n,
      mode: RunMode.sort,
      prompt: item.prompt.of(lang),
      explain: k == rows.length - 1 ? item.explain.of(lang) : '',
      focus: _text(t['text'], lang),
      unit: i,
      bucket: byCase ? _keyAt(buckets, t['bucket']) : null,
      first: k == 0,
      last: k == rows.length - 1,
      options: [for (final g in shown) RunOption(g, _text((groups[g] as Map)['label'] ?? (groups[g] as Map)['key'], lang), correct: g == right)],
    );
  }
}

Iterable<RunStep> _words(GameItem item, String lang) sync* {
  final b = item.body;
  final tokens = [for (final t in b['tokens'] as List) _text(t, lang)];
  final extra = [for (final t in (b['extra'] as List? ?? const [])) _text(t, lang)];
  final n = tokens.length, eq = item.intList('eq'), blanks = item.intList('blanks')..sort();
  String word(int i) => i < n ? tokens[i] : extra[i - n];
  bool same(int a, int s) => a == s || (a < n && (eq.length >= n ? eq[a] == eq[s] : tokens[a] == tokens[s])) || word(a) == tokens[s];
  final pool = _order(item, n + extra.length).where((i) => i >= n || blanks.contains(i)).toList();
  for (var k = 0; k < blanks.length; k++) {
    final slot = blanks[k];
    // the words still to come and the extras first; a word that is already in its place only when nothing else is left
    final later = [for (final i in pool) if (!same(i, slot) && (i >= n || i > slot)) i];
    final done = [for (final i in pool) if (!same(i, slot) && i < slot) i];
    final others = <int>[];
    final texts = <String>{tokens[slot]};
    final want = k == 0 && item.n == 0 ? 1 : kRunLanes - 1;
    for (final i in [for (var j = 0; j < later.length; j++) later[(j + k) % later.length], ...done.reversed]) {
      if (others.length >= want) break;
      if (texts.add(word(i))) others.add(i);
    }
    final shown = pool.where((i) => i == slot || others.contains(i)).toList();
    if (!shown.contains(slot)) shown.add(slot);
    yield RunStep(
      item: item.n,
      mode: RunMode.word,
      prompt: item.prompt.of(lang),
      explain: k == blanks.length - 1 ? item.explain.of(lang) : '',
      unit: slot,
      words: tokens,
      blanks: blanks.skip(k).toSet(),
      first: k == 0,
      last: k == blanks.length - 1,
      options: [for (final i in shown) RunOption(i, word(i), correct: i == slot)],
    );
  }
}

/// The steps of a round, in the draw's order. [yes] / [no] are the words of a true / false item.
List<RunStep> planRunSteps(List<GameItem> items, {required String lang, required String yes, required String no}) => [
      for (final it in items)
        if (runPlays(it))
          ...switch (it.type) {
            ItemType.classify => _sort(it, lang),
            ItemType.sequence => _words(it, lang),
            _ => [_question(it, lang, yes, no)],
          },
    ];

/// [n] signs over the gates: 2 -> [2], 3 -> [3], 4 -> [2, 2], 5 -> [2, 3], 6 -> [2, 2, 2].
List<int> splitGates(int n) {
  final out = <int>[];
  while (n > kRunLanes) {
    out.add(2);
    n -= 2;
  }
  if (n > 0) out.add(n);
  return out;
}

/// The combo's multiplier: the run of right answers, at most 5.
int runMultiplier(int combo) => math.max(1, math.min(combo, 5));

/// How fast the owl runs at step [index] (0-based) with [combo], as a factor of the base pace: the level's `speed`
/// (1..5), 4 % a step and 4 % a combo step, capped. [slow] = Reduce motion.
double runPace(int index, {int combo = 0, int speed = 3, bool slow = false}) =>
    math.min(1.6, (0.76 + 0.08 * speed.clamp(1, 5)) * (1 + 0.04 * math.min(index, 8)) * (1 + 0.04 * math.min(combo, 5))) * (slow ? 0.72 : 1.0);

/// How rich step [index] is: 0 one thing to jump over, 1 tall stacks and low clouds, 2 paper planes and a shield, 3 all
/// of it, closer together.
int runTier(int index) => index < 1 ? 0 : (index < 3 ? 1 : (index < 6 ? 2 : 3));

/// The seconds the signs of a gate wait in front of the owl to be read. [again]: the same signs were just shown.
double runHold(Iterable<RunOption> signs, {bool again = false}) {
  final chars = signs.fold<int>(0, (s, o) => s + o.text.length);
  return (0.9 + 0.045 * chars).clamp(1.1, 3.0) * (again ? 0.62 : 1);
}

/// The seconds the question is there before the first thing on the road.
double runReadTime(RunStep s) => s.first ? (0.8 + 0.018 * s.prompt.length).clamp(1.0, 2.4) : 0.35;

// ─────────────────────────────────────────────────────────────────────────────
//  The road
// ─────────────────────────────────────────────────────────────────────────────

/// What can stand on the road. The first three are jumped over, the last two ducked under (or jumped over high).
enum RunThing {
  books,
  pencils,
  tower,
  cloud,
  plane;

  bool get duck => this == cloud || this == plane;
}

/// One thing of a section, [at] seconds after its start. [coins]: 0 none, 1 an arc over it, 2 a row under it / after it.
class RunPiece {
  const RunPiece(this.thing, this.at, {this.coins = 0});
  final RunThing thing;
  final double at;
  final int coins;
}

class RunSection {
  const RunSection(this.pieces, this.length, {this.shield});
  final List<RunPiece> pieces;

  /// Seconds.
  final double length;

  /// When a shield flies by (seconds), or null.
  final double? shield;
}

/// The least seconds between two things: a held jump, its landing and a breath.
const double kRunGap = 1.02;

RunSection planSection(int index, RunStep step, math.Random rng) {
  final tier = runTier(index);
  final lead = runReadTime(step);
  final count = step.first ? const [1, 2, 3, 4][tier] : (tier == 0 ? 0 : (index.isOdd ? 1 : (tier == 3 ? 1 : 0)));
  final gap = math.max(kRunGap, 1.4 - 0.12 * tier);
  final kinds = switch (tier) {
    0 => const [RunThing.books],
    1 => const [RunThing.books, RunThing.pencils, RunThing.cloud],
    2 => const [RunThing.books, RunThing.pencils, RunThing.tower, RunThing.cloud, RunThing.plane],
    _ => RunThing.values,
  };
  final pieces = <RunPiece>[];
  var at = lead;
  RunThing? last;
  for (var i = 0; i < count; i++) {
    var thing = kinds[rng.nextInt(kinds.length)];
    if (thing == last) thing = kinds[(kinds.indexOf(thing) + 1) % kinds.length];
    pieces.add(RunPiece(thing, at, coins: thing.duck ? 2 : 1 + rng.nextInt(2)));
    last = thing;
    at += gap + (tier >= 2 ? 0.0 : 0.15) * rng.nextDouble();
  }
  return RunSection(pieces, count == 0 ? lead : at - gap * 0.45, shield: step.first && tier >= 2 && index.isEven ? lead * 0.5 : null);
}
