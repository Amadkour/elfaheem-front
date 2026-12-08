// lib/features/games/templates/quick_kit/quick_rules.dart — the rules the three quick games share (hubs E3). Pure Dart:
// no widget, no clock.
//
//   quickSacred   an item whose text must stay calm on the screen: never thrown, popped or dropped
//   quickRead     how many seconds a text takes to read (the swipe's heat and the rush's clock are fair to long texts)
//   quickTimes    the multiplier of a run of right answers
//   QuickDeck     the order of the questions: a missed one comes back once, later, and that second try is never reported
//   QuickSpring   one value on a damped spring (cards have weight); no allocation per step
library;

import 'dart:math' as math;

import 'package:flutter_education_app/features/games/core/game_items.dart';

/// What a right answer is worth, times the run's multiplier.
const int kQuickPoints = 100;

/// How long the end card stays when nobody presses.
const double kQuickOutroS = 4;

/// True when [item] may carry the words of the Quran or the Hadith: the draw marked it (its subject or its source), it
/// quotes an ayah (`body.quote`), or one of its texts holds the Quran's own brackets. The app cannot prove that a
/// sentence of a Quran subject has no ayah inside, so every item of such a subject counts.
bool quickSacred(GameItem item) {
  if (item.sacred || item.sourceKind == 'quran' || item.sourceKind == 'hadith' || item.body['quote'] != null) return true;
  bool has(Object? v) => switch (v) {
        String s => s.contains('﴿') || s.contains('@quran:') || s.contains('@hadith:'),
        List l => l.any(has),
        Map m => m.values.any(has),
        _ => false,
      };
  return has(item.prompt.ar) || has(item.prompt.en) || has(item.body['options']) || has(item.body['pairs']);
}

/// Seconds to read [chars] letters and decide: two to think, then eighteen letters a second.
double quickRead(int chars) => 2 + chars / 18;

/// ×1 for the first two right answers, then one more for every two, up to ×5.
int quickTimes(int run) => (1 + run ~/ 2).clamp(1, 5);

/// One turn: the item's index in the session, and whether it is its second time ([again]: nothing is reported).
class QuickTurn {
  const QuickTurn(this.item, this.again, this.serial);
  final int item, serial;
  final bool again;
}

/// What is played next: the questions in the draw's order, a missed one once more after at least [gap] others (or last).
class QuickDeck {
  QuickDeck(Iterable<int> items, {this.gap = 4}) {
    for (final i in items) {
      _queue.add(QuickTurn(i, false, _serial++));
    }
  }

  final int gap;
  final List<QuickTurn> _queue = [];
  int _serial = 0;

  bool get isEmpty => _queue.isEmpty;
  int get length => _queue.length;

  /// The turn [n] places ahead.
  QuickTurn? peek([int n = 0]) => n < _queue.length ? _queue[n] : null;

  /// Takes the questions [gone] names out (the learner hid them).
  void drop(bool Function(int item) gone) => _queue.removeWhere((t) => gone(t.item));

  QuickTurn? next() => _queue.isEmpty ? null : _queue.removeAt(0);

  /// [t] was missed: true when it comes back. A second miss is let go.
  bool miss(QuickTurn t) {
    if (t.again) return false;
    _queue.insert(math.min(gap, _queue.length), QuickTurn(t.item, true, _serial++));
    return true;
  }
}

class QuickSpring {
  QuickSpring({this.value = 0, this.stiffness = 260, this.damping = 24}) : target = value;
  double value, target, velocity = 0;
  final double stiffness, damping;

  /// Moves by [dt]; false once it rests. [unit]: 1 for a share, about 200 for pixels.
  bool step(double dt, {double unit = 1}) {
    // two half steps: steady at 20 frames a second too
    for (var i = 0; i < 2; i++) {
      velocity += ((target - value) * stiffness - velocity * damping) * dt / 2;
      value += velocity * dt / 2;
    }
    if ((value - target).abs() < 0.002 * unit && velocity.abs() < 0.04 * unit) {
      jump(target);
      return false;
    }
    return true;
  }

  void jump(double v) {
    value = target = v;
    velocity = 0;
  }
}
