// lib/features/games/templates/soldier/soldier_round.dart — the rounds of Soldier (v5 G4), pure.
//
//   SoldierOption       one word to shoot: the value it reports in the trace, its text, whether it is right
//   SoldierRound        one item of the draw as a round. `boss` = the words fly as drones round a boss; `multi` = a
//                       select_all item (several right words, ONE answer sent at the end: the list of the picks)
//   planSoldierRounds   the order of play: the choose items one by one, a boss after every [bossEvery] - 1 rounds.
//                       A boss takes the next select_all item; with none left it takes a question of three or more
//                       options (one right drone). Left-over select_all items are bosses at the end.
//   soldierLevel / soldierPace / soldierWordLife / soldierRoundTime
//                       the difficulty: three right answers a level; every level the words move faster, stay a
//                       shorter time and the round's clock is shorter
//   soldierFacingOf / soldierWalkFrame
//                       the character: which of the four sides it shows for a direction, and the frame of the walk
//
// Nothing here draws or keeps time. The trace (CONTRACT §5): `mcq` an option index, `true_false` 1 / 0, `select_all`
// the sorted list of the picked option indices, sent once. A round whose clock ran out sends nothing for a choose
// item (an item without an entry scores 0).
library;

import 'dart:math' as math;

import 'package:flutter_education_app/features/games/core/game_items.dart';

/// A boss round comes after this many rounds (the server's `boss_every` default).
const int kSoldierBossEvery = 5;

/// The most words one round shows (CONTRACT §3: mcq 2..6, select_all 3..8).
const int kSoldierMaxOptions = 8;

/// The arcade points of one right hit, before the combo.
const int kSoldierHitPoints = 100;
const int kSoldierBossPoints = 150;
const int kSoldierBossBonus = 500;

/// The frames of one walk cycle (two steps).
const int kSoldierWalkFrames = 8;

/// Right answers a level.
const int kSoldierLevelEvery = 3;
const int kSoldierMaxLevel = 9;

class SoldierOption {
  const SoldierOption(this.value, this.text, {required this.correct});

  /// What a hit reports: the option's canonical index, or 1 / 0 for true / false.
  final int value;
  final String text;
  final bool correct;
}

class SoldierRound {
  const SoldierRound({required this.item, required this.prompt, required this.options, this.boss = false, this.multi = false});

  /// The item's position in the draw (the trace's `i`).
  final int item;
  final String prompt;

  /// In screen order (the draw's `show`).
  final List<SoldierOption> options;
  final bool boss, multi;

  int get rightCount => options.where((o) => o.correct).length;

  /// The trace answer of a select_all round: the picked values, sorted.
  List<int> multiAnswer(Iterable<int> picked) => picked.toSet().toList()..sort();
}

/// True when Soldier can play [item].
bool soldierPlays(GameItem item) {
  switch (item.type) {
    case ItemType.trueFalse:
      return item.body['answer'] is bool || item.body['answer'] is num;
    case ItemType.mcq:
      final n = (item.body['options'] as List?)?.length ?? 0;
      final a = item.body['answer'];
      return n >= 2 && a is num && a >= 0 && a < n;
    case ItemType.selectAll:
      final n = (item.body['options'] as List?)?.length ?? 0;
      return n >= 2 && (item.body['answers'] as List? ?? const []).isNotEmpty;
    default:
      return false;
  }
}

SoldierRound _round(GameItem item, String lang, String yes, String no, {required bool boss}) {
  final b = item.body;
  final prompt = item.prompt.of(lang);
  if (item.type == ItemType.trueFalse) {
    final ans = b['answer'] == true || b['answer'] == 1;
    return SoldierRound(item: item.n, prompt: prompt, boss: boss, options: [
      SoldierOption(1, yes, correct: ans),
      SoldierOption(0, no, correct: !ans),
    ]);
  }
  String text(Object? o) {
    final v = o is Map ? o['text'] : o;
    if (v is Map) return GameText.from(v).of(lang);
    return isolateMath('${v ?? ''}');
  }

  final texts = [for (final o in (b['options'] as List)) text(o)];
  final multi = item.type == ItemType.selectAll;
  final right = multi ? item.intList('answers').toSet() : {(b['answer'] as num).toInt()};
  final seen = <int>{};
  final order = [
    for (final i in item.show)
      if (i >= 0 && i < texts.length && seen.add(i)) i,
  ];
  // a `show` that forgot an option still shows it
  for (var i = 0; i < texts.length; i++) {
    if (seen.add(i)) order.add(i);
  }
  final shown = order.take(kSoldierMaxOptions).toList();
  // never cut a right word off the field
  for (final r in right) {
    if (r < 0 || r >= texts.length || shown.contains(r)) continue;
    final at = shown.lastIndexWhere((i) => !right.contains(i));
    if (at >= 0) shown[at] = r;
  }
  return SoldierRound(
    item: item.n,
    prompt: prompt,
    boss: boss || multi,
    multi: multi,
    options: [for (final i in shown) SoldierOption(i, texts[i], correct: right.contains(i))],
  );
}

/// The rounds of a level, in the order they are played. [yes] / [no] are the words of a true / false item; [from] rounds
/// are already out (GameSession.replan).
List<SoldierRound> planSoldierRounds(List<GameItem> items,
    {required String lang, required String yes, required String no, int bossEvery = kSoldierBossEvery, int from = 0}) {
  final choose = [
    for (final it in items)
      if (it.type != ItemType.selectAll && soldierPlays(it)) it,
  ];
  final multi = [
    for (final it in items)
      if (it.type == ItemType.selectAll && soldierPlays(it)) it,
  ];
  final out = <SoldierRound>[];
  var c = 0, m = 0;
  while (c < choose.length || m < multi.length) {
    final bossTurn = bossEvery > 0 && (from + out.length + 1) % bossEvery == 0;
    if (m < multi.length && (bossTurn || c >= choose.length)) {
      out.add(_round(multi[m++], lang, yes, no, boss: true));
      continue;
    }
    final it = choose[c++];
    final wide = it.type == ItemType.mcq && ((it.body['options'] as List?)?.length ?? 0) >= 3;
    out.add(_round(it, lang, yes, no, boss: bossTurn && wide));
  }
  return out;
}

/// The combo's multiplier: the run of right hits, at most 5.
int soldierMultiplier(int combo) => math.max(1, math.min(combo, 5));

/// The level after [right] right answers (1-based).
int soldierLevel(int right) => 1 + math.min(math.max(right, 0) ~/ kSoldierLevelEvery, kSoldierMaxLevel - 1);

/// How fast things move at [level], as a factor of the base pace: the level's `speed` setting (1..5) and a rise of
/// 7 % a level. [slow] = Reduce motion.
double soldierPace(int level, {int speed = 3, bool slow = false}) =>
    (0.7 + 0.1 * speed.clamp(1, 5)) * (1 + 0.07 * (level.clamp(1, kSoldierMaxLevel) - 1)) * (slow ? 0.75 : 1.0);

/// Seconds a word stays before it goes and comes back somewhere else.
double soldierWordLife(int level, {int speed = 3, bool slow = false}) =>
    math.max(2.4, 6.2 - 0.42 * (level.clamp(1, kSoldierMaxLevel) - 1) - 0.5 * (speed.clamp(1, 5) - 3)) * (slow ? 1.4 : 1.0);

/// Seconds a round lasts before it counts as missed. A boss gets half as much again.
double soldierRoundTime(int level, {int speed = 3, bool slow = false, bool boss = false}) =>
    math.max(9.0, 21 - 1.3 * (level.clamp(1, kSoldierMaxLevel) - 1) - 1.6 * (speed.clamp(1, 5) - 3)) *
    (slow ? 1.4 : 1.0) *
    (boss ? 1.5 : 1.0);

/// The four sides the character is drawn from.
enum SoldierFacing { down, up, left, right }

/// The side shown for the direction ([dx], [dy]) in screen axes (y grows downwards). Near a diagonal the side
/// already shown is [keep]t, so the character does not flip back and forth.
SoldierFacing soldierFacingOf(double dx, double dy, [SoldierFacing keep = SoldierFacing.down]) {
  final ax = dx.abs(), ay = dy.abs();
  if (ax < 1e-6 && ay < 1e-6) return keep;
  final h = dx < 0 ? SoldierFacing.left : SoldierFacing.right;
  final v = dy < 0 ? SoldierFacing.up : SoldierFacing.down;
  if (ax > ay * 1.25) return h;
  if (ay > ax * 1.25) return v;
  return keep == h || keep == v ? keep : (ax >= ay ? h : v);
}

/// The frame (0..[kSoldierWalkFrames] - 1) of the walk at [phase] (0..1 = two steps).
int soldierWalkFrame(double phase) => (phase * kSoldierWalkFrames).floor() % kSoldierWalkFrames;
