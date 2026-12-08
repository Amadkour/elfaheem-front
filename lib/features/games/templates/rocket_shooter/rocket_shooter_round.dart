// lib/features/games/templates/rocket_shooter/rocket_shooter_round.dart — the waves of Rocket Shooter (v5 G3), pure.
//
//   ShooterOption       one thing to shoot: the value it reports in the trace, its text, whether it is right
//   ShooterWave         one item of the draw as a wave. `boss` = the options are the weak points of a boss; `multi` =
//                       a select_all item (several right options, one answer sent at the end: the list of the picks)
//   planShooterWaves    the order of play: the choose items one by one, a boss after every [bossEvery] - 1 waves.
//                       A boss takes the next select_all item; with none left it takes a question of three or more
//                       options (one weak point). Left-over select_all items are bosses at the end.
//   shooterMultiplier   the combo's share of the arcade points (x1 .. x5)
//   shooterGun / shooterGunFor / shooterNextGunRun   the gun (1..3): the one kept, the one a run of right answers
//                       earns inside the round (Hubs U1)
//   shooterPowerFor     which bubble a wave brings: a shield, slow time or none
//   shooterKeepGun / shooterKeptGun   the kept gun of a session, set by whoever starts the round
//
// Nothing here draws or keeps time. The trace (CONTRACT §5): `mcq` an option index, `true_false` 1 / 0, `select_all`
// the sorted list of the picked option indices, sent once.
library;

import 'dart:math' as math;

import 'package:flutter_education_app/features/games/core/game_items.dart';

/// A boss wave comes after this many waves (the server's `boss_every` default).
const int kShooterBossEvery = 5;

/// The lives of a round when the level sets none.
const int kShooterLives = 3;

/// The most options one wave shows (CONTRACT §3: mcq 2..6, select_all 3..8).
const int kShooterMaxOptions = 8;

/// The arcade points of one right hit, before the combo.
const int kShooterHitPoints = 100;
const int kShooterBossPoints = 150;
const int kShooterBossBonus = 500;

class ShooterOption {
  const ShooterOption(this.value, this.text, {required this.correct});

  /// What a hit reports: the option's canonical index, or 1 / 0 for true / false.
  final int value;
  final String text;
  final bool correct;
}

class ShooterWave {
  const ShooterWave({required this.item, required this.prompt, required this.options, this.boss = false, this.multi = false});

  /// The item's position in the draw (the trace's `i`).
  final int item;
  final String prompt;

  /// In screen order (the draw's `show`).
  final List<ShooterOption> options;
  final bool boss, multi;

  int get rightCount => options.where((o) => o.correct).length;

  /// The trace answer of a select_all wave: the picked values, sorted.
  List<int> multiAnswer(Iterable<int> picked) => picked.toSet().toList()..sort();
}

/// True when Rocket Shooter can play [item].
bool shooterPlays(GameItem item) {
  switch (item.type) {
    case ItemType.trueFalse:
      return item.body['answer'] is bool || item.body['answer'] is num;
    case ItemType.mcq:
      final n = (item.body['options'] as List?)?.length ?? 0;
      final a = item.body['answer'];
      // an answer outside the options would be a wave no shot can clear
      return n >= 2 && a is num && a >= 0 && a < n;
    case ItemType.selectAll:
      final n = (item.body['options'] as List?)?.length ?? 0;
      return n >= 2 && item.intList('answers').any((a) => a >= 0 && a < n);
    default:
      return false;
  }
}

ShooterWave _wave(GameItem item, String lang, String yes, String no, {required bool boss}) {
  final b = item.body;
  final prompt = item.prompt.of(lang);
  if (item.type == ItemType.trueFalse) {
    final ans = b['answer'] == true || b['answer'] == 1;
    return ShooterWave(item: item.n, prompt: prompt, boss: boss, options: [
      ShooterOption(1, yes, correct: ans),
      ShooterOption(0, no, correct: !ans),
    ]);
  }
  final texts = [for (final o in (b['options'] as List)) isolateMath('${o is Map ? o['text'] : o}')];
  final multi = item.type == ItemType.selectAll;
  final right = multi ? item.intList('answers').toSet() : {(b['answer'] as num).toInt()};
  final seen = <int>{};
  final order = [for (final i in item.show) if (i >= 0 && i < texts.length && seen.add(i)) i];
  // a `show` that forgot an option still shows it
  for (var i = 0; i < texts.length; i++) {
    if (seen.add(i)) order.add(i);
  }
  final shown = order.take(kShooterMaxOptions).toList();
  // never cut a right option off the sky (Soldier's rule)
  for (final r in right) {
    if (r < 0 || r >= texts.length || shown.contains(r)) continue;
    final at = shown.lastIndexWhere((i) => !right.contains(i));
    if (at >= 0) shown[at] = r;
  }
  return ShooterWave(
    item: item.n,
    prompt: prompt,
    boss: boss || multi,
    multi: multi,
    options: [for (final i in shown) ShooterOption(i, texts[i], correct: right.contains(i))],
  );
}

/// The waves of a round, in the order they are played. [yes] / [no] are the words of a true / false item.
List<ShooterWave> planShooterWaves(List<GameItem> items,
    {required String lang, required String yes, required String no, int bossEvery = kShooterBossEvery}) {
  final choose = [for (final it in items) if (it.type != ItemType.selectAll && shooterPlays(it)) it];
  final multi = [for (final it in items) if (it.type == ItemType.selectAll && shooterPlays(it)) it];
  final out = <ShooterWave>[];
  var c = 0, m = 0;
  while (c < choose.length || m < multi.length) {
    final bossTurn = bossEvery > 0 && (out.length + 1) % bossEvery == 0;
    if (m < multi.length && (bossTurn || c >= choose.length)) {
      out.add(_wave(multi[m++], lang, yes, no, boss: true));
      continue;
    }
    final it = choose[c++];
    final wide = it.type == ItemType.mcq && ((it.body['options'] as List?)?.length ?? 0) >= 3;
    out.add(_wave(it, lang, yes, no, boss: bossTurn && wide));
  }
  return out;
}

/// The combo's multiplier: the run of right hits, at most 5.
int shooterMultiplier(int combo) => math.max(1, math.min(combo, 5));

/// How fast wave [index] (0-based) falls, as a factor of the base pace: the level's `speed` (1..5) and a rise of 8 %
/// a wave, capped. [slow] = Reduce motion.
double shooterPace(int index, {int speed = 3, bool slow = false}) =>
    (0.64 + 0.12 * speed.clamp(1, 5)) * (1 + 0.08 * math.min(index, 12)) * (slow ? 0.72 : 1.0);

// ─────────────────────────────────────────────────────────────────────────────
//  Hubs U1: the guns and the power-ups (pure)
// ─────────────────────────────────────────────────────────────────────────────

/// The upgrade key of the guns in a draw's `upgrades` and a play's `upgrades_unlocked`.
const String kShooterGunKey = 'gun';

/// 1 = one bolt, 2 = twin bolts, 3 = a triple spread.
const int kShooterGunMax = 3;

/// Right answers in a row, inside one round, that give gun 2 and gun 3 (the server's rule; it decides what is kept).
const List<int> kShooterGunRuns = [5, 10];

/// A gun level out of anything a draw may carry: 1..3, 1 when absent or not a number.
int shooterGun(Object? level) => level is num ? level.toInt().clamp(1, kShooterGunMax) : 1;

/// The gun of a round that started on [kept] and whose best run of right answers is [bestRun]. Never under [kept].
int shooterGunFor(int kept, int bestRun) {
  var g = 1;
  for (final r in kShooterGunRuns) {
    if (bestRun >= r) g++;
  }
  return math.max(shooterGun(kept), g);
}

/// The run that gives the gun after [gun]; null at the top.
int? shooterNextGunRun(int gun) => gun >= kShooterGunMax ? null : kShooterGunRuns[gun.clamp(1, kShooterGunMax) - 1];

/// How often a volley of [gun] may follow the last one, as a share of gun 1's wait.
double shooterGunCooldown(int gun) => const [1.0, 0.85, 0.72][gun.clamp(1, kShooterGunMax) - 1];

/// What a bubble gives: `shield` takes the next lost heart, `slow` halves the fall for a while.
enum ShooterPower { shield, slow }

/// Seconds a `slow` lasts, and how much of the pace is left meanwhile.
const double kShooterSlowSeconds = 6;
const double kShooterSlowFactor = 0.5;

/// The power-up bubble of wave [index] (0-based), or null. One every third question, never beside a boss. A learner
/// who lost a heart and holds no shield gets the shield first; otherwise slow and shield take turns.
ShooterPower? shooterPowerFor(int index, {required bool boss, required int lives, required int maxLives, required bool shield}) {
  if (boss || index % 3 != 1) return null;
  if (!shield && lives < maxLives) return ShooterPower.shield;
  if (shield) return ShooterPower.slow;
  return (index ~/ 3).isEven ? ShooterPower.slow : ShooterPower.shield;
}

final Expando<int> _keptGun = Expando<int>('shooter.gun');

/// Tells the round of [session] (a GameSession) which gun the learner keeps: [upgrades] is the draw's `upgrades`
/// (`{gun: 2}`) or a level. Call it before the template builds; without it the round starts on gun 1.
void shooterKeepGun(Object session, Object? upgrades) =>
    _keptGun[session] = shooterGun(upgrades is Map ? upgrades[kShooterGunKey] : upgrades);

/// The gun [session] starts with (1 when nothing was kept).
int shooterKeptGun(Object session) => _keptGun[session] ?? 1;
