// lib/features/games/core/flame_host.dart — the one place a Flame game is drawn (Games v4 T11).
//
//   FlameHost   wraps Flame's GameWidget for any FlameGame: pauses the engine while the app is in the background or
//               the route is covered (TickerMode off), tells the game about Reduce motion through [onReduceMotion]
//               (the game parks decorative effects, like syncMotionLoop does for widgets), carries a Semantics label,
//               and fills its constraints (a Flame canvas has no intrinsic size, so no overflow is possible)
//   tiltStream  accelerometer values as (x, y) for tilt games; an empty stream on web and desktop
//
// v5 G1:
//   - `session:` the engine also stops while the round is paused (the pause sheet, the back guard's question, the
//     crash view), so nothing moves behind a dialog;
//   - GuardedFlame  a mixin for the game: an exception in `update` or `render` stops the game instead of throwing
//     every frame, and is handed to the GameGuard above the host (core/game_guard.dart), which shows "Something
//     went wrong / Try again / Leave". A failed `onLoad` goes the same way. Every new Flame game is
//     `class X extends FlameGame with GuardedFlame` and puts its own per-frame code in `step(dt)` / `paint(canvas)`
//     (NOT in `update` / `render`: an override of those in the game class runs outside the mixin's try). The
//     components are covered either way; anything else goes through `guard(() { … })`.
library;

import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'game_guard.dart';
import 'game_session.dart';

/// Makes a Flame game crash-proof: the first exception of the components, of [step] or of [paint] freezes the game
/// and is reported once through [onGameError] (the host points it at the [GameGuard]); without a handler it goes to
/// FlutterError. The game overrides [step] and [paint], not `update` and `render`.
mixin GuardedFlame on FlameGame {
  void Function(Object error, StackTrace stack)? onGameError;
  bool _crashed = false;

  /// True after the game threw: it no longer updates or draws.
  bool get crashed => _crashed;

  /// The game's own work of one frame, after its components updated.
  void step(double dt) {}

  /// The game's own drawing of one frame, over its components.
  void paint(Canvas canvas) {}

  /// Runs [body] under the guard (a timer, a gesture callback, a custom order of drawing).
  void guard(void Function() body) {
    if (_crashed) return;
    try {
      body();
    } catch (e, st) {
      _crash(e, st);
    }
  }

  @override
  void update(double dt) {
    if (_crashed) return;
    try {
      super.update(dt);
      step(dt);
    } catch (e, st) {
      _crash(e, st);
    }
  }

  @override
  void render(Canvas canvas) {
    if (_crashed) return;
    final saves = canvas.getSaveCount();
    try {
      super.render(canvas);
      paint(canvas);
    } catch (e, st) {
      // leave the canvas as the frame expects it, whatever the game had pushed
      canvas.restoreToCount(saves);
      _crash(e, st);
    }
  }

  void _crash(Object e, StackTrace st) {
    if (_crashed) return;
    _crashed = true;
    final report = onGameError;
    if (report != null) {
      report(e, st);
    } else {
      FlutterError.reportError(FlutterErrorDetails(
          exception: e, stack: st, library: 'games', context: ErrorDescription('while running a Flame game')));
    }
  }
}

class FlameHost extends StatefulWidget {
  const FlameHost({
    super.key,
    required this.game,
    required this.semanticLabel,
    this.onReduceMotion,
    this.session,
  });

  /// The round: the engine is paused while it is (`GameSession.paused`).
  final GameSession? session;

  final FlameGame game;
  final String semanticLabel;

  /// Called with the current Reduce motion state when the host is first built and each time it changes.
  final ValueChanged<bool>? onReduceMotion;

  @override
  State<FlameHost> createState() => _FlameHostState();
}

class _FlameHostState extends State<FlameHost> with WidgetsBindingObserver {
  bool _appActive = true;
  bool _routeActive = true;
  bool? _reduced;
  GameGuardState? _guard;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.session?.addListener(_apply);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.session?.removeListener(_apply);
    _unbind(widget.game);
    super.dispose();
  }

  void _bind() {
    final game = widget.game;
    if (game is GuardedFlame) game.onGameError = _guard == null ? null : _crashed;
  }

  void _unbind(FlameGame game) {
    if (game is GuardedFlame) game.onGameError = null;
  }

  void _crashed(Object e, StackTrace st) => _guard?.report(e, st);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    _apply();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _routeActive = TickerMode.valuesOf(context).enabled;
    _guard = GameGuard.maybeOf(context);
    _bind();
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduced != _reduced) {
      _reduced = reduced;
      widget.onReduceMotion?.call(reduced);
    }
    _apply();
  }

  @override
  void didUpdateWidget(FlameHost old) {
    super.didUpdateWidget(old);
    if (old.session != widget.session) {
      old.session?.removeListener(_apply);
      widget.session?.addListener(_apply);
      _apply();
    }
    if (old.game != widget.game) {
      _unbind(old.game);
      _bind();
      widget.onReduceMotion?.call(_reduced ?? false);
      _apply();
    }
  }

  void _apply() {
    final game = widget.game;
    if (_appActive && _routeActive && !(widget.session?.paused ?? false)) {
      // every answer comes through here: a game that draws its images again on a resume must not do it while it runs
      if (game.paused) game.resumeEngine();
    } else {
      game.pauseEngine();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: widget.semanticLabel,
      child: ExcludeSemantics(
        child: SizedBox.expand(
          child: GameWidget<FlameGame>(
            game: widget.game,
            // a failed onLoad: the guard shows its view (without a guard Flame keeps its own behaviour)
            errorBuilder: _guard == null
                ? null
                : (context, error) {
                    _guard?.report(error);
                    return const SizedBox.shrink();
                  },
          ),
        ),
      ),
    );
  }
}

/// Tilt as (x, y) from the accelerometer, a few updates a second apart enough for a game; empty where there is
/// no sensor access (web, desktop).
Stream<({double x, double y})> tiltStream() {
  if (kIsWeb) return const Stream.empty();
  switch (defaultTargetPlatform) {
    case TargetPlatform.android:
    case TargetPlatform.iOS:
      return accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval)
          .map((e) => (x: e.x, y: e.y))
          .handleError((_) {});
    default:
      return const Stream.empty();
  }
}
