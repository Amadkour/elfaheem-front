// One shared pointer source for every robot face on screen (D-2230): the first face that attaches adds ONE global
// pointer route, the last one that detaches removes it. It only records where the pointer last was (hover, move,
// press); the faces read that and move their own pupils, nothing here rebuilds a widget.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';

class BotGaze {
  BotGaze._();
  static final BotGaze instance = BotGaze._();

  /// Global position of the last hover / move / press; null before any.
  final ValueNotifier<Offset?> pointer = ValueNotifier<Offset?>(null);

  /// Counts presses; [lastDown] is the position of the latest one (a face winks when it is near).
  final ValueNotifier<int> downCount = ValueNotifier<int>(0);
  Offset? lastDown;

  /// When the pointer last moved or pressed (null: never).
  DateTime? lastAt;

  int _users = 0;

  /// How many faces are attached (tests).
  @visibleForTesting
  int get users => _users;

  void attach() {
    if (_users++ == 0) GestureBinding.instance.pointerRouter.addGlobalRoute(_onEvent);
  }

  void detach() {
    if (_users == 0) return;
    if (--_users == 0) GestureBinding.instance.pointerRouter.removeGlobalRoute(_onEvent);
  }

  void _onEvent(PointerEvent e) {
    if (e is PointerHoverEvent || e is PointerMoveEvent) {
      lastAt = DateTime.now();
      pointer.value = e.position;
    } else if (e is PointerDownEvent) {
      lastAt = DateTime.now();
      lastDown = e.position;
      pointer.value = e.position;
      downCount.value++;
    }
  }
}

/// Where both pupils look: the unit direction from [center] to [pointer] scaled by (2.6, 2.8) and by
/// `min(1, distance / 160)`, in the face's 64-unit box. ONE value: the pupils always move together.
Offset botGazeOffset(Offset center, Offset pointer) {
  final d = pointer - center;
  final dist = d.distance;
  if (dist < 0.001) return Offset.zero;
  final k = (dist / 160).clamp(0.0, 1.0);
  return Offset(d.dx / dist * 2.6 * k, d.dy / dist * 2.8 * k);
}
