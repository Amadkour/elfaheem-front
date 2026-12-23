// lib/design/app_refresh.dart — pull-to-refresh, ONE way for every list screen.
//
//   AppRefresh(onRefresh: provider.load, child: ListView(...))
//       the Material RefreshIndicator in the theme's colours (emerald on paper). Every scrollable inside accepts the
//       pull even when its content is shorter than the screen (the scroll physics get an AlwaysScrollableScrollPhysics
//       parent).
//   AppRefresh(scrollable: false, child: Column(...))
//       the child has no scroll view of its own: it is laid out inside one that fills the viewport
//       (`fill: true` gives it exactly the viewport height — for a child with an Expanded inside).
//   AppRefresh(enabled: reload != null, onRefresh: ..., child: ...)
//       `enabled: false` keeps the same widget tree but ignores the pull, so a page whose refresh comes and goes
//       keeps its scroll position and form state (no subtree is rebuilt from scratch when it switches).
//   AppRefreshAction(onRefresh: provider.load)
//       the small refresh IconButton for an app bar, in its OWN colour ([refreshInk]: the brand orange, on paper and on a
//       petrol bar alike), a 48 px target, on phones too (D-2862). While it runs, the icon gives way
//       to a small spinner. `always: false` hides it where the touch pull is enough.
//   AppHeader / ScreenAppBar / AppPageHeader (onRefresh: provider.load)
//       the page's bar draws that button first among its actions; a page passes `onRefresh:` and nothing else.
//   Every one of them (button, chrome button, pull) runs through AppReloadScope.run: inside a BasePage or a shell the
//   page's loading look stands over the body until the reload's requests are answered (app_reload.dart, D-2862).
//
// Layout test: test/ui/app_refresh_layout_test.dart.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../config/theme/theme_config_provider.dart';
import 'app_contrast.dart';
import 'app_reload.dart' show AppReloadScope;
import 'app_tokens.dart';
import 'chrome_button.dart' show ChromeBar;

class AppRefresh extends StatelessWidget {
  const AppRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
    this.scrollable = true,
    this.fill = false,
    this.edgeOffset = 0,
    this.enabled = true,
  });

  final Future<void> Function() onRefresh;
  final Widget child;

  /// false: [child] has no scroll view — AppRefresh wraps it in one.
  final bool scrollable;

  /// With `scrollable: false`: give the child exactly the viewport height (bounded) instead of "at least".
  final bool fill;

  final double edgeOffset;

  /// false: the pull does nothing, and the tree stays exactly the same shape as when it is on.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final base = ScrollConfiguration.of(context);
    final physics = AlwaysScrollableScrollPhysics(parent: base.getScrollPhysics(context));
    final body = scrollable
        ? child
        : CustomScrollView(
            physics: physics,
            slivers: [SliverFillRemaining(hasScrollBody: fill, child: child)],
          );
    return RefreshIndicator(
      color: c.primary,
      backgroundColor: c.cardBg,
      strokeWidth: AppBorder.focus,
      edgeOffset: edgeOffset,
      // the page's loading look comes on while it reloads (app_reload.dart)
      onRefresh: () => AppReloadScope.run(context, onRefresh),
      notificationPredicate: enabled ? defaultScrollNotificationPredicate : _never,
      child: ScrollConfiguration(behavior: base.copyWith(physics: physics), child: body),
    );
  }
}

bool _never(ScrollNotification _) => false;

/// The refresh button's own colour (D-2862): the brand orange (`accent2`) on paper, the brand orange on a hero /
/// petrol bar too, each moved until it reads (3:1) on the surfaces it can sit on. [onHero] null reads the nearest
/// [ChromeBar] (every hero bar and the phone bar are one).
Color refreshInk(BuildContext context, {bool? onHero}) {
  final c = context.colors;
  final hero = onHero ?? ChromeBar.of(context);
  if (hero) return ensureContrast(c.accent2, [c.kit.topBar, c.primary], min: 3);
  return ensureContrast(c.accent2, [c.background, c.cardBg], min: 3);
}

/// The app-bar refresh button, in [refreshInk]; visible on every platform (the pull gesture stays too).
class AppRefreshAction extends StatefulWidget {
  const AppRefreshAction({super.key, required this.onRefresh, this.always = true, this.color, this.size = AppIconSize.lg});

  final Future<void> Function() onRefresh;
  final bool always;

  /// The icon's ink; [refreshInk] by default.
  final Color? color;
  final double size;

  /// Whether this platform needs the button: no touch pull with a mouse.
  static bool get wanted =>
      kIsWeb || !(defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  @override
  State<AppRefreshAction> createState() => _AppRefreshActionState();
}

class _AppRefreshActionState extends State<AppRefreshAction> {
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    try {
      await AppReloadScope.run(context, widget.onRefresh);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.always && !AppRefreshAction.wanted) return const SizedBox.shrink();
    final color = widget.color ?? refreshInk(context);
    return IconButton(
      tooltip: 'refresh'.tr,
      constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
      onPressed: _busy ? null : _run,
      icon: AnimatedSwitcher(
        duration: AppMotion.of(context).fast,
        switchInCurve: AppMotion.curve,
        switchOutCurve: AppMotion.curve,
        child: _busy
            ? SizedBox.square(
                key: const ValueKey('app.refresh.busy'),
                dimension: AppIconSize.sm,
                child: CircularProgressIndicator(strokeWidth: AppBorder.focus, color: color),
              )
            : Icon(Icons.refresh_rounded, key: const ValueKey('app.refresh.icon'), size: widget.size, color: color),
      ),
    );
  }
}
