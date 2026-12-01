// lib/features/games/core/game_guard.dart — the crash boundary of a game (v5 G1, review finding 14).
//
//   GameGuard      wraps ONE template. When something under it throws while it is being built, or a Flame game
//                  reports a crash through `GameGuard.maybeOf(context)?.report(e, st)` (core/flame_host.dart does it
//                  for a game `with GuardedFlame` and for a failed `onLoad`), the template is taken off the screen
//                  and [GameCrashView] is shown instead: "Something went wrong", Try again, Leave. The page around it
//                  (app bar, navigation) keeps working. The round is held with `GamePauseReason.guard` meanwhile, so
//                  its timer cannot end it behind the message.
//   GameCrashView  the message with plain values (the layout harness pumps it)
//
// How a build error is caught: Flutter has no error boundary, it swaps the widget that threw for
// `ErrorWidget.builder(details)`. While at least one guard is mounted that builder returns a small "tripwire" widget;
// a tripwire that finds a guard above it tells the guard, and one that finds none draws what the app drew before.
// The builder is put back when the last guard goes.
//
// Reporting: the framework already sends a build error to `FlutterError.onError` (Crashlytics on phones, main.dart);
// `report` sends what it is given there too. Nothing here talks to Crashlytics directly.
library;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_education_app/config/app_config.dart' show translate;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';

class GameGuard extends StatefulWidget {
  const GameGuard({super.key, required this.child, this.session, this.onRetry, this.onLeave, this.name = 'game'});

  final Widget child;

  /// The round under the guard: held while the crash view shows.
  final GameSession? session;

  /// "Try again". With it the owner starts the round again (a new draw); without it the guard builds [child] again
  /// and lets the held round go on.
  final VoidCallback? onRetry;

  /// "Leave". Null = pop the page.
  final VoidCallback? onLeave;

  /// Names the game in the error report (the template's key).
  final String name;

  /// The guard above [context], or null.
  static GameGuardState? maybeOf(BuildContext context) => context.findAncestorStateOfType<GameGuardState>();

  @override
  State<GameGuard> createState() => GameGuardState();
}

class GameGuardState extends State<GameGuard> {
  static int _guards = 0;
  static ErrorWidgetBuilder? _outer;

  static Widget _tripwire(FlutterErrorDetails details) => _GuardTripwire(details: details, outer: _outer);

  Object? _error;
  bool _tripping = false;
  int _attempt = 0;

  /// True while the crash view is shown.
  bool get tripped => _error != null;

  @override
  void initState() {
    super.initState();
    if (_guards++ == 0) {
      _outer = ErrorWidget.builder;
      ErrorWidget.builder = _tripwire;
    }
  }

  @override
  void dispose() {
    if (--_guards == 0) {
      if (identical(ErrorWidget.builder, _tripwire) && _outer != null) ErrorWidget.builder = _outer!;
      _outer = null;
    }
    super.dispose();
  }

  /// A crash the framework did not see (a Flame game's update / render / onLoad, a caught error of the template's own):
  /// reports it and shows the crash view. Safe to call during a frame and more than once.
  void report(Object error, [StackTrace? stack]) {
    if (!mounted || _error != null || _tripping) return;
    FlutterError.reportError(FlutterErrorDetails(
      exception: error,
      stack: stack,
      library: 'games',
      context: ErrorDescription('while playing ${widget.name}'),
    ));
    _trip(error);
  }

  void _trip(Object error) {
    if (!mounted || _error != null || _tripping) return;
    _tripping = true;
    void show() {
      _tripping = false;
      if (!mounted || _error != null) return;
      widget.session?.pause(GamePauseReason.guard);
      setState(() => _error = error);
    }

    // a build or a paint is running: change the tree after this frame
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle || phase == SchedulerPhase.postFrameCallbacks) {
      show();
    } else {
      SchedulerBinding.instance.addPostFrameCallback((_) => show());
      SchedulerBinding.instance.ensureVisualUpdate();
    }
  }

  void _retry() {
    setState(() {
      _error = null;
      _attempt++;
    });
    final again = widget.onRetry;
    if (again != null) {
      again();
    } else {
      widget.session?.resume(GamePauseReason.guard);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return GameCrashView(
        onRetry: _retry,
        onLeave: widget.onLeave ?? () => Navigator.of(context).maybePop(),
      );
    }
    return KeyedSubtree(key: ValueKey(_attempt), child: widget.child);
  }
}

/// Stands where a widget failed to build. Under a guard it draws nothing and trips the guard; elsewhere it is the
/// app's usual error widget.
class _GuardTripwire extends StatefulWidget {
  const _GuardTripwire({required this.details, required this.outer});

  final FlutterErrorDetails details;
  final ErrorWidgetBuilder? outer;

  @override
  State<_GuardTripwire> createState() => _GuardTripwireState();
}

class _GuardTripwireState extends State<_GuardTripwire> {
  GameGuardState? _guard;

  @override
  void initState() {
    super.initState();
    _guard = GameGuard.maybeOf(context);
    _guard?._trip(widget.details.exception);
  }

  @override
  Widget build(BuildContext context) {
    if (_guard != null) return const SizedBox.shrink();
    return widget.outer?.call(widget.details) ?? ErrorWidget(widget.details.exception);
  }
}

/// "Something went wrong" for a game, with Try again and Leave. Fits any box: it scrolls when the box is short.
class GameCrashView extends StatelessWidget {
  const GameCrashView({super.key, this.onRetry, this.onLeave});

  final VoidCallback? onRetry, onLeave;

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const ValueKey('games.guard'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          AppErrorState(title: translate('v5_game_crash_title'), message: translate('v5_game_crash_body')),
          const SizedBox(height: AppSpace.md),
          Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, alignment: WrapAlignment.center, children: [
            if (onRetry != null)
              AppButton.primary(
                key: const ValueKey('games.guard.retry'),
                label: translate('v5_game_try_again'),
                icon: Icons.refresh_rounded,
                onPressed: onRetry,
              ),
            AppButton.secondary(
              key: const ValueKey('games.guard.leave'),
              label: translate('v5_game_leave'),
              onPressed: onLeave,
            ),
          ]),
        ]),
      ),
    );
  }
}
