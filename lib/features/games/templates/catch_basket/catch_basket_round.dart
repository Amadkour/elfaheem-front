// lib/features/games/templates/catch_basket/catch_basket_round.dart — the waves of Catch Basket (hubs E1), pure.
//
//   CatchMode        one     a question with one right answer (mcq, true_false): a catch ends the wave
//                    many    a select_all item: catch every right one, ONE answer (the picks) is sent at the end
//                    sort    one group of a classify item ("catch the words that are مرفوع"): every catch is an answer
//   CatchOption      one thing that falls: the value it reports, its text, whether the basket wants it, and what it
//                    really is (`note`, a sort wave: shown when the wrong word was caught)
//   CatchWave        the item, what is asked, the options, and the trace answer of a catch
//   planCatchWaves   the waves in the draw's order. A classify item is one wave per group that has a word, then (the
//                    i'rab items, whose words carry a `case`) one wave per case that has a word. The game drops the
//                    words that were already settled from the later groups.
//   catchPace / catchTier / catchMultiplier   how the round gets faster and richer, and what a combo is worth
//
// The trace (CONTRACT §5): `mcq` an option index, `true_false` 1 / 0, `select_all` the sorted picks, `classify`
// [token, bucket] for a group and [token, bucket, case] for a case.
library;

import 'dart:math' as math;

import 'package:flutter_education_app/features/games/core/game_items.dart';

/// The lives of a round when the level sets none.
const int kCatchLives = 3;

/// The most things one wave rains (CONTRACT §3: mcq 2..6, select_all 3..8, classify up to 12 words).
const int kCatchMaxOptions = 12;

/// The arcade points (never the graded score).
const int kCatchPoints = 100;
const int kCatchStarPoints = 25;
const int kCatchPerfectPoints = 200;

/// The run of right catches from which the basket is wide and golden.
const int kCatchHotFrom = 3;

enum CatchMode { one, many, sort }

class CatchOption {
  const CatchOption(this.value, this.text, {required this.correct, this.note = '', this.bucket = 0});

  /// What a catch reports: an option or token index, or 1 / 0 for true / false.
  final int value;
  final String text;
  final bool correct;

  /// The group the word really belongs to (a sort wave).
  final String note;

  /// The token's own bucket index (a case wave reports it).
  final int bucket;
}

class CatchWave {
  const CatchWave({
    required this.item,
    required this.mode,
    required this.prompt,
    required this.options,
    this.target = '',
    this.targetIndex = 0,
    this.cases = false,
    this.explain = '',
  });

  /// The item's position in the draw (the trace's `i`).
  final int item;
  final CatchMode mode;
  final String prompt;

  /// The group a sort wave asks for.
  final String target;
  final int targetIndex;

  /// A sort wave over the item's `cases`, not its buckets.
  final bool cases;

  /// Why the answer is right (the item's explanation, may be empty).
  final String explain;

  /// In screen order (the draw's `show`).
  final List<CatchOption> options;

  int get rightCount => options.where((o) => o.correct).length;

  /// The words of a sort wave are settled per axis: a word's bucket and its case are two units.
  String unitOf(CatchOption o) => '$item:${cases ? 'c' : 'b'}${o.value}';

  /// The trace answer of catching [o] (`one` and `sort`).
  Object answerOf(CatchOption o) => mode != CatchMode.sort ? o.value : (cases ? [o.value, o.bucket, targetIndex] : [o.value, targetIndex]);

  /// The trace answer of a `many` wave: the picked values, sorted.
  List<int> picksAnswer(Iterable<int> picked) => picked.toSet().toList()..sort();
}

String _text(Object? v, String lang) {
  if (v is Map && v.containsKey('text')) return _text(v['text'], lang);
  return v is Map ? GameText.from(v).of(lang) : isolateMath('${v ?? ''}');
}

bool _sacred(GameItem i) => i.sacred || i.sourceKind == 'quran' || i.sourceKind == 'hadith';

/// True when Catch Basket can play [item]. Sacred text never falls.
bool catchPlays(GameItem item) {
  if (_sacred(item)) return false;
  final b = item.body;
  switch (item.type) {
    case ItemType.trueFalse:
      return b['answer'] is bool || b['answer'] is num;
    case ItemType.mcq:
      final n = (b['options'] as List?)?.length ?? 0;
      final a = b['answer'];
      return n >= 2 && a is num && a >= 0 && a < n;
    case ItemType.selectAll:
      final n = (b['options'] as List?)?.length ?? 0;
      return n >= 2 && item.intList('answers').any((a) => a >= 0 && a < n);
    case ItemType.classify:
      final tokens = b['tokens'], buckets = b['buckets'];
      if (tokens is! List || buckets is! List || tokens.isEmpty || buckets.isEmpty) return false;
      final keys = {for (final k in buckets) if (k is Map) k['key']};
      return tokens.any((t) => t is Map && keys.contains(t['bucket']));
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

CatchWave _question(GameItem item, String lang, String yes, String no) {
  final b = item.body;
  final prompt = item.prompt.of(lang), explain = item.explain.of(lang);
  if (item.type == ItemType.trueFalse) {
    final ans = b['answer'] == true || b['answer'] == 1;
    return CatchWave(item: item.n, mode: CatchMode.one, prompt: prompt, explain: explain, options: [
      CatchOption(1, yes, correct: ans),
      CatchOption(0, no, correct: !ans),
    ]);
  }
  final options = b['options'] as List;
  final many = item.type == ItemType.selectAll;
  final right = many ? item.intList('answers').toSet() : {(b['answer'] as num).toInt()};
  final order = _order(item, options.length);
  final shown = order.take(kCatchMaxOptions).toList();
  // a right one is never cut off
  for (final r in right) {
    if (r < 0 || r >= options.length || shown.contains(r)) continue;
    final at = shown.lastIndexWhere((i) => !right.contains(i));
    if (at >= 0) shown[at] = r;
  }
  return CatchWave(
    item: item.n,
    mode: many ? CatchMode.many : CatchMode.one,
    prompt: prompt,
    explain: explain,
    options: [for (final i in shown) CatchOption(i, _text(options[i], lang), correct: right.contains(i))],
  );
}

Iterable<CatchWave> _groups(GameItem item, String lang) sync* {
  final b = item.body;
  final tokens = b['tokens'] as List;
  final buckets = [for (final k in b['buckets'] as List) if (k is Map) k];
  final cases = [for (final k in (b['cases'] as List? ?? const [])) if (k is Map) k];
  final keys = [for (final k in buckets) k['key']], caseKeys = [for (final k in cases) k['key']];
  String label(Map k) => _text(k['label'] ?? k['key'], lang);
  final order = _order(item, tokens.length);
  final prompt = item.prompt.of(lang), explain = item.explain.of(lang);
  for (final byCase in [false, true]) {
    final groups = byCase ? cases : buckets, groupKeys = byCase ? caseKeys : keys;
    int groupOf(int i) {
      final t = tokens[i];
      return t is Map ? groupKeys.indexOf(t[byCase ? 'case' : 'bucket']) : -1;
    }

    final playable = [for (final i in order) if (groupOf(i) >= 0 && keys.contains((tokens[i] as Map)['bucket'])) i];
    for (var g = 0; g < groups.length; g++) {
      if (!playable.any((i) => groupOf(i) == g)) continue;
      // the groups before g are over: their words fall no more
      final left = [for (final i in playable) if (groupOf(i) >= g) i];
      final shown = left.take(kCatchMaxOptions).toList();
      for (final i in left.skip(kCatchMaxOptions)) {
        if (groupOf(i) != g) continue;
        final at = shown.lastIndexWhere((x) => groupOf(x) != g);
        if (at >= 0) shown[at] = i;
      }
      yield CatchWave(
        item: item.n,
        mode: CatchMode.sort,
        prompt: prompt,
        explain: explain,
        target: label(groups[g]),
        targetIndex: g,
        cases: byCase,
        options: [
          for (final i in shown)
            CatchOption(i, _text((tokens[i] as Map)['text'], lang),
                correct: groupOf(i) == g, note: label(groups[groupOf(i)]), bucket: keys.indexOf((tokens[i] as Map)['bucket'])),
        ],
      );
    }
  }
}

/// The waves of a round, in the draw's order. [yes] / [no] are the words of a true / false item.
List<CatchWave> planCatchWaves(List<GameItem> items, {required String lang, required String yes, required String no}) => [
      for (final it in items)
        if (catchPlays(it))
          if (it.type == ItemType.classify) ..._groups(it, lang) else _question(it, lang, yes, no),
    ];

/// The combo's multiplier: the run of right catches, at most 5.
int catchMultiplier(int combo) => math.max(1, math.min(combo, 5));

/// How fast wave [index] (0-based) falls, as a factor of the base pace: the level's `speed` (1..5) and a rise of 7 % a
/// wave, capped. [slow] = Reduce motion.
double catchPace(int index, {int speed = 3, bool slow = false}) =>
    (0.7 + 0.1 * speed.clamp(1, 5)) * (1 + 0.07 * math.min(index, 10)) * (slow ? 0.7 : 1.0);

/// How rich wave [index] is: 0 a plain rain, 1 the fruit sways and stars fall, 2 uneven speeds, pairs and the slow
/// clock, 3 long zigzags.
int catchTier(int index) => index < 1 ? 0 : (index < 3 ? 1 : (index < 5 ? 2 : 3));

/// The seconds the question is shown before anything falls: longer for a longer question.
double catchReadTime(CatchWave w) => (0.9 + 0.02 * (w.mode == CatchMode.sort ? w.target.length + 8 : w.prompt.length)).clamp(1.0, 2.8);
