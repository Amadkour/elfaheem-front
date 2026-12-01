// lib/features/games/core/deferred_hold.dart — the round waits for a template's deferred part (v5 fix round).
//
// rocket_shooter and soldier load their game as a `deferred` library. On the web that download can take seconds:
// while it runs the round is held with [GamePauseReason.loading] (no countdown, no `elapsedMs`), so a slow network
// never ends a round by its timer. A failed download goes to the play page's [GameGuard] (its crash view: Try again
// / Leave) and the round stays held; without a guard (a preview, a test) the loader draws its own error.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show loadDeferred;
import 'package:flutter_education_app/features/games/core/game_guard.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';

mixin DeferredRoundHold<T extends StatefulWidget> on State<T> {
  /// The round to hold.
  GameSession get holdSession;

  bool ready = false, failed = false;
  bool _holding = false;

  /// Loads [load] (registered as [id]); the round is held until it is there (also when it has not started yet).
  void loadHeld(String id, Future<void> Function() load) {
    failed = false;
    _holding = true;
    holdSession.pause(GamePauseReason.loading);
    loadDeferred(id, load).then((_) {
      if (!mounted) return;
      _release();
      setState(() => ready = true);
    }, onError: (Object e, StackTrace st) {
      if (!mounted) return;
      final guard = GameGuard.maybeOf(context);
      if (guard != null) {
        guard.report(e, st);
      } else {
        setState(() => failed = true);
      }
    });
  }

  void _release() {
    if (!_holding) return;
    _holding = false;
    holdSession.resume(GamePauseReason.loading);
  }

  @override
  void dispose() {
    // a loader that goes away never leaves the round held by it (the guard's crash view holds it with its own reason)
    _release();
    super.dispose();
  }
}
