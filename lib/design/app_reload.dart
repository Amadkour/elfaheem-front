// lib/design/app_reload.dart — a refresh you can SEE (D-2862): every refresh shows the page's loading look.
//
//   AppReloadScope(child: page)          // BasePage and the wide shells put one around the header AND the body
//   AppReloadBody(child: body)           // ... and this around the body; a page may pass its own first-load look:
//   AppReloadBody(loading: const MyPageSkeleton(), child: body)    (BasePage(reloadLoading: …) does the same)
//   AppReloadScope.run(context, onRefresh)   // what AppRefreshAction, the shell's chrome refresh and AppRefresh's
//                                            // pull call: nobody else needs to
//
// While a run is on, the body stays mounted under the loading look (hidden, not rebuilt: its scroll position, tabs,
// form fields and providers stay as they were, and no request is made twice), the loading look stands over it, and
// it goes when (1) the callback returned, (2) every API request started since the tap has its answer
// ([NetActivity.settled]: a callback that only starts its loads still waits for them) and (3) [AppMotion.reloadMin]
// has passed, so a fast answer never just flickers. Without a scope the run still waits for (1) and (2), so the
// button's spinner lasts as long as the reload.
//
// The loading look is the page's own when it passes one, else the kit's list skeleton ([AppListSkeleton]) at the
// page's content width. Its shimmer is parked under Reduce motion ([AppShimmer] → syncMotionLoop).
//
// Test: test/ui/app_reload_test.dart.
library;

import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../core/net_activity.dart';
import 'app_kit.dart' show AppListSkeleton;
import 'app_tokens.dart';

/// The reload state of one page.
class AppReloadController extends ChangeNotifier {
  bool _showing = false;
  Future<void>? _running;
  int _generation = 0;

  /// The loading look is on.
  bool get showing => _showing;

  /// Runs [onRefresh] with the loading look on; a second call while one runs joins it.
  Future<void> run(Future<void> Function() onRefresh) {
    final running = _running;
    if (running != null) return running;
    final gen = ++_generation;
    _set(true);
    final done = AppReloadScope.untilLoaded(onRefresh).whenComplete(() {
      if (gen != _generation) return;
      _running = null;
      _set(false);
    });
    return _running = done;
  }

  /// The page moved on (another tab): drop the loading look; a run still going ends quietly.
  void reset() {
    _generation++;
    _running = null;
    _set(false);
  }

  void _set(bool v) {
    if (_showing == v) return;
    _showing = v;
    notifyListeners();
  }
}

class AppReloadScope extends StatefulWidget {
  const AppReloadScope({super.key, required this.child, this.epoch});

  final Widget child;

  /// When this changes (the open tab of a shell), a loading look still on is dropped.
  final Object? epoch;

  /// The nearest page's reload state; null outside one. Reads without depending.
  static AppReloadController? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_ReloadInherited>()?.controller;

  /// Runs [onRefresh] through the nearest page's scope (its loading look comes on), or on its own without one.
  static Future<void> run(BuildContext context, Future<void> Function() onRefresh) {
    final scope = maybeOf(context);
    return scope != null ? scope.run(onRefresh) : untilLoaded(onRefresh, least: false);
  }

  /// [onRefresh], then the requests it started; with [least], at least [AppMotion.reloadMin] in all. The minimum
  /// passes BEFORE the requests are checked, so a load that starts its first request a moment late is still caught.
  static Future<void> untilLoaded(Future<void> Function() onRefresh, {bool least = true}) async {
    final mark = NetActivity.mark;
    final minimum = least ? Future<void>.delayed(AppMotion.reloadMin) : null;
    try {
      await onRefresh();
    } finally {
      await minimum;
      await NetActivity.settled(mark);
    }
  }

  @override
  State<AppReloadScope> createState() => _AppReloadScopeState();
}

class _AppReloadScopeState extends State<AppReloadScope> {
  final _controller = AppReloadController();

  @override
  void didUpdateWidget(AppReloadScope old) {
    super.didUpdateWidget(old);
    if (old.epoch != widget.epoch) _controller.reset();
  }

  @override
  void dispose() {
    _controller.reset();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _ReloadInherited(controller: _controller, child: widget.child);
}

class _ReloadInherited extends InheritedWidget {
  const _ReloadInherited({required this.controller, required super.child});

  final AppReloadController controller;

  @override
  bool updateShouldNotify(_ReloadInherited old) => old.controller != controller;
}

/// A page body that gives way to its loading look while the page's scope reloads.
class AppReloadBody extends StatelessWidget {
  const AppReloadBody({super.key, required this.child, this.loading});

  final Widget child;

  /// The page's own first-load look; null = the kit's list skeleton.
  final Widget? loading;

  @override
  Widget build(BuildContext context) {
    final controller = context.dependOnInheritedWidgetOfExactType<_ReloadInherited>()?.controller;
    if (controller == null) return child;
    // ONE shape always (a Stack, the body first), so the body's state survives every reload
    return ListenableBuilder(
      listenable: controller,
      child: child,
      builder: (context, body) {
        final on = controller.showing;
        return Stack(fit: StackFit.passthrough, children: [
          Visibility(
            visible: !on,
            maintainState: true,
            maintainAnimation: true,
            maintainSize: true,
            child: body!,
          ),
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: AppMotion.of(context).fast,
              switchInCurve: AppMotion.curve,
              switchOutCurve: AppMotion.curve,
              child: on ? _ReloadLook(key: const ValueKey('app.reload.loading'), loading: loading) : const SizedBox.shrink(),
            ),
          ),
        ]);
      },
    );
  }
}

class _ReloadLook extends StatelessWidget {
  const _ReloadLook({super.key, this.loading});

  final Widget? loading;

  /// One skeleton row with its gap, to fill the body's height.
  static const double _row = AppTouch.min + AppSpace.md + AppSpace.sm;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        label: 'refreshing'.tr,
        child: ClipRect(
          child: loading ??
              LayoutBuilder(builder: (context, box) {
                final rows = box.hasBoundedHeight ? (box.maxHeight / _row).ceil().clamp(3, 12) : 6;
                return Align(
                  alignment: AlignmentDirectional.topCenter,
                  child: SizedBox(
                    width: AppWidth.content.inside(box.maxWidth),
                    child: AppListSkeleton(items: rows, padding: const EdgeInsets.only(top: AppSpace.md)),
                  ),
                );
              }),
        ),
      );
}
