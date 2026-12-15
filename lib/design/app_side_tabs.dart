// lib/design/app_side_tabs.dart
//
// THE side tabs of a desk page (COURSE_PROFILE_PLAN §1.4; the teacher's course desk first): a few big tabs in one of
// three shapes, picked from the PAGE width (a LayoutBuilder, never MediaQuery: the app shell's sidebar takes room).
//
//   rail      1000 and up   start side, 240 wide: icon tile + label + one-line hint + count / live dot; the open
//                           item is a solid primary pill with on-hero ink
//   compact   700 – 999     start side, 88 wide: the icon above the label, the count on the icon's corner
//   dock      under 700     bottom, equal segments 64 high (above five items: a sideways list, segments max(64, width / 5.5),
//                           the open one scrolled into view, a fade on the end side) + the safe area: the icon above a label that is fitted
//                           down, never cut (320 px with textScaler 1.3)
//
//   AppSideTabs(items:, selectedId:, onSelected:, mode:)     the tabs alone (a screen places them itself)
//   AppSideTabsFrame(items:, selectedId:, onSelected:, child:) the tabs + the page body, side by side or docked
//
// Items are plain values (AppSideTabItem). An item whose featureKey is switched off disappears; with one item (or
// none) left nothing is drawn and the frame shows the body alone. Keyboard: the arrow keys move between items,
// Enter / Space opens the focused one; every item carries Semantics(selected:). The live dot is the only loop and
// goes through syncMotionLoop (HomePulseDot), so Reduce motion parks it.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';

import 'app_badges.dart' show AppCountBadge;
import 'app_tokens.dart';
import 'home_kit.dart' show HomePulseDot;

/// The three shapes of [AppSideTabs].
enum AppSideTabsMode {
  rail,
  compact,
  dock;

  /// The shape for a page [width] wide.
  static AppSideTabsMode forWidth(double width) => width >= AppSideTab.railFrom
      ? rail
      : width >= AppSideTab.compactFrom
          ? compact
          : dock;

  bool get vertical => this != dock;
}

/// One tab: plain values.
class AppSideTabItem {
  const AppSideTabItem({
    required this.id,
    required this.label,
    required this.icon,
    this.hint,
    this.count = 0,
    this.alert = false,
    this.live = false,
    this.featureKey,
  });

  final String id;

  /// A short label (it is fitted down in the compact rail and the dock).
  final String label;
  final IconData icon;

  /// The rail's one-line hint (also the tooltip of the compact rail and the dock).
  final String? hint;

  /// A count bubble (0 draws none).
  final int count;

  /// A small dot: something waits here (drawn when there is no count).
  final bool alert;

  /// The pulsing live dot.
  final bool live;

  /// A kill-switch key: switched off, the item disappears.
  final String? featureKey;

  bool get visible => featureKey == null || !AppConfig.disableList.contains(featureKey);
}

/// The items that are shown.
List<AppSideTabItem> appSideTabsVisible(List<AppSideTabItem> items) => [for (final i in items) if (i.visible) i];

/// The tabs alone. [mode] null: picked from the width this widget is given.
class AppSideTabs extends StatefulWidget {
  const AppSideTabs({
    super.key,
    required this.items,
    required this.selectedId,
    required this.onSelected,
    this.mode,
  });

  final List<AppSideTabItem> items;
  final String selectedId;
  final ValueChanged<String> onSelected;
  final AppSideTabsMode? mode;

  @override
  State<AppSideTabs> createState() => _AppSideTabsState();
}

class _AppSideTabsState extends State<AppSideTabs> {
  final Map<String, FocusNode> _nodes = {};

  FocusNode _node(String id) => _nodes.putIfAbsent(id, () => FocusNode(debugLabel: 'side-tab $id'));

  @override
  void didUpdateWidget(AppSideTabs old) {
    super.didUpdateWidget(old);
    final ids = {for (final i in widget.items) i.id};
    for (final id in _nodes.keys.where((k) => !ids.contains(k)).toList()) {
      _nodes.remove(id)!.dispose();
    }
  }

  @override
  void dispose() {
    for (final n in _nodes.values) {
      n.dispose();
    }
    super.dispose();
  }

  KeyEventResult _onKey(List<AppSideTabItem> shown, AppSideTabsMode mode, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final at = shown.indexWhere((i) => _nodes[i.id]?.hasFocus ?? false);
    if (at < 0) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter || k == LogicalKeyboardKey.space) {
      if (e is KeyDownEvent) widget.onSelected(shown[at].id);
      return KeyEventResult.handled;
    }
    final rtl = Directionality.of(context) == TextDirection.rtl;
    int? step;
    if (mode.vertical) {
      if (k == LogicalKeyboardKey.arrowDown) step = 1;
      if (k == LogicalKeyboardKey.arrowUp) step = -1;
    } else {
      if (k == LogicalKeyboardKey.arrowRight) step = rtl ? -1 : 1;
      if (k == LogicalKeyboardKey.arrowLeft) step = rtl ? 1 : -1;
    }
    if (step == null) return KeyEventResult.ignored;
    final to = (at + step).clamp(0, shown.length - 1);
    _node(shown[to].id).requestFocus();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final shown = appSideTabsVisible(widget.items);
    if (shown.length < 2) return const SizedBox.shrink();
    Widget draw(AppSideTabsMode mode) => Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: (_, e) => _onKey(shown, mode, e),
          child: switch (mode) {
            AppSideTabsMode.rail || AppSideTabsMode.compact => _Rail(
                items: shown,
                selectedId: widget.selectedId,
                onSelected: widget.onSelected,
                compact: mode == AppSideTabsMode.compact,
                node: _node,
              ),
            AppSideTabsMode.dock =>
              _Dock(items: shown, selectedId: widget.selectedId, onSelected: widget.onSelected, node: _node),
          },
        );
    final fixed = widget.mode;
    if (fixed != null) return draw(fixed);
    return LayoutBuilder(builder: (context, box) => draw(AppSideTabsMode.forWidth(box.maxWidth)));
  }
}

/// The tabs + the page body: the rail / compact rail pinned at the start side, or the dock under the body. The
/// shape follows the width this frame is given ([mode] forces one). With one tab left only [child] is drawn.
class AppSideTabsFrame extends StatelessWidget {
  const AppSideTabsFrame({
    super.key,
    required this.items,
    required this.selectedId,
    required this.onSelected,
    required this.child,
    this.mode,
  });

  final List<AppSideTabItem> items;
  final String selectedId;
  final ValueChanged<String> onSelected;
  final Widget child;
  final AppSideTabsMode? mode;

  @override
  Widget build(BuildContext context) {
    if (appSideTabsVisible(items).length < 2) return child;
    return LayoutBuilder(builder: (context, box) {
      final m = mode ?? AppSideTabsMode.forWidth(box.maxWidth);
      final tabs = AppSideTabs(items: items, selectedId: selectedId, onSelected: onSelected, mode: m);
      if (m == AppSideTabsMode.dock) {
        return Column(children: [Expanded(child: child), tabs]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SingleChildScrollView(padding: const EdgeInsetsDirectional.only(bottom: AppSpace.md), child: tabs),
        const SizedBox(width: AppSpace.lg),
        Expanded(child: child),
      ]);
    });
  }
}

// ---------------------------------------------------------------------------------------------------------------
// rail + compact rail

class _Rail extends StatelessWidget {
  const _Rail({
    required this.items,
    required this.selectedId,
    required this.onSelected,
    required this.compact,
    required this.node,
  });

  final List<AppSideTabItem> items;
  final String selectedId;
  final ValueChanged<String> onSelected;
  final bool compact;
  final FocusNode Function(String id) node;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: compact ? AppSideTab.compactW : AppSideTab.railW,
      padding: const EdgeInsets.all(AppSpace.xs),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: AppRadius.cardAll,
        border: Border.fromBorderSide(AppShadow.cardEdge(context)),
        boxShadow: AppShadow.card(context),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpace.xxs),
          _RailItem(
            item: items[i],
            selected: items[i].id == selectedId,
            compact: compact,
            focusNode: node(items[i].id),
            onTap: () => onSelected(items[i].id),
          ),
        ],
      ]),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.item,
    required this.selected,
    required this.compact,
    required this.focusNode,
    required this.onTap,
  });

  final AppSideTabItem item;
  final bool selected;
  final bool compact;
  final FocusNode focusNode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = selected ? c.onHero : c.textDark;
    final muted = selected ? c.onHeroMuted : c.textMedium;
    final radius = BorderRadius.circular(AppRadius.nav);
    final tile = _IconTile(item: item, selected: selected, withMarks: compact);
    final Widget body;
    if (compact) {
      body = Column(mainAxisSize: MainAxisSize.min, children: [
        tile,
        const SizedBox(height: AppSpace.xxs),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(item.label,
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.center,
              style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w600)),
        ),
      ]);
    } else {
      body = Row(children: [
        tile,
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.label,
                maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: ink)),
            if (item.hint != null && item.hint!.isNotEmpty)
              Text(item.hint!,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: muted)),
          ]),
        ),
        ..._marks(context, item, selected),
      ]);
    }
    final cell = MergeSemantics(
      child: Semantics(
        selected: selected,
        button: true,
        inMutuallyExclusiveGroup: true,
        child: Material(
          color: selected ? c.primaryFill : Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            focusNode: focusNode,
            borderRadius: radius,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppSideTab.itemH),
              child: Padding(
                padding: compact
                    ? const EdgeInsets.symmetric(horizontal: AppSpace.xxs, vertical: AppSpace.xs)
                    : const EdgeInsetsDirectional.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
                child: Center(widthFactor: compact ? null : 1, child: body),
              ),
            ),
          ),
        ),
      ),
    );
    final tip = item.hint;
    return compact && tip != null && tip.isNotEmpty
        ? Tooltip(message: tip, excludeFromSemantics: true, child: cell)
        : cell;
  }
}

/// The rail's trailing marks: live dot, then the count (or the alert dot).
List<Widget> _marks(BuildContext context, AppSideTabItem item, bool selected) {
  final c = context.colors;
  return [
    if (item.live) ...[
      const SizedBox(width: AppSpace.xs),
      _LiveDot(onHero: selected),
    ],
    if (item.count > 0) ...[
      const SizedBox(width: AppSpace.xs),
      AppCountBadge(count: item.count, ringColor: selected ? c.primaryFill : c.cardBg),
    ] else if (item.alert) ...[
      const SizedBox(width: AppSpace.xs),
      _AlertDot(ring: selected ? c.primaryFill : c.cardBg),
    ],
  ];
}

/// The icon tile; with [withMarks] the count / alert sits on its top-end corner and the live dot on its top-start.
class _IconTile extends StatelessWidget {
  const _IconTile({required this.item, required this.selected, required this.withMarks});

  final AppSideTabItem item;
  final bool selected;
  final bool withMarks;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget tile = Container(
      width: AppSideTab.tile,
      height: AppSideTab.tile,
      decoration: BoxDecoration(
        color: selected ? c.heroGlass : c.kit.track,
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      child: Icon(item.icon, size: AppIconSize.md, color: selected ? c.onHero : c.textDark),
    );
    if (!withMarks) return tile;
    final ring = selected ? c.primaryFill : c.cardBg;
    if (item.count > 0) {
      tile = AppCountBadge(count: item.count, ringColor: ring, child: tile);
    } else if (item.alert) {
      tile = Stack(clipBehavior: Clip.none, children: [
        tile,
        PositionedDirectional(top: -AppSpace.hair, end: -AppSpace.hair, child: _AlertDot(ring: ring)),
      ]);
    }
    if (item.live) {
      tile = Stack(clipBehavior: Clip.none, children: [
        tile,
        PositionedDirectional(top: -AppSpace.xs, start: -AppSpace.xs, child: _LiveDot(onHero: selected)),
      ]);
    }
    return tile;
  }
}

class _AlertDot extends StatelessWidget {
  const _AlertDot({required this.ring});

  final Color ring;

  @override
  Widget build(BuildContext context) => Container(
        width: AppSpace.sm,
        height: AppSpace.sm,
        decoration: BoxDecoration(
          color: context.colors.kit.liveFill,
          shape: BoxShape.circle,
          border: Border.all(color: ring, width: AppBorder.focus),
        ),
      );
}

class _LiveDot extends StatelessWidget {
  const _LiveDot({required this.onHero});

  final bool onHero;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'kit_live_now'.tr,
        child: HomePulseDot(color: onHero ? context.colors.onHero : null, size: AppSpace.xs),
      );
}

// ---------------------------------------------------------------------------------------------------------------
// dock

class _Dock extends StatefulWidget {
  const _Dock({required this.items, required this.selectedId, required this.onSelected, required this.node});

  final List<AppSideTabItem> items;
  final String selectedId;
  final ValueChanged<String> onSelected;
  final FocusNode Function(String id) node;

  /// Above this many items the dock scrolls sideways instead of squeezing equal segments.
  static const int fitMax = 5;

  @override
  State<_Dock> createState() => _DockState();
}

class _DockState extends State<_Dock> {
  final ScrollController _scroll = ScrollController();
  final Map<String, GlobalKey> _keys = {};

  GlobalKey _key(String id) => _keys.putIfAbsent(id, GlobalKey.new);

  @override
  void initState() {
    super.initState();
    _reveal(animate: false);
  }

  @override
  void didUpdateWidget(_Dock old) {
    super.didUpdateWidget(old);
    if (old.selectedId != widget.selectedId) _reveal(animate: true);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Scroll the selected segment into view (after the frame, when it has a place).
  void _reveal({required bool animate}) {
    if (widget.items.length <= _Dock.fitMax) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _keys[widget.selectedId]?.currentContext;
      if (ctx == null || !ctx.mounted) return;
      Scrollable.ensureVisible(ctx,
          alignment: 0.5, duration: animate ? AppMotion.of(context).base : Duration.zero, curve: AppMotion.curve);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final safe = MediaQuery.paddingOf(context).bottom;
    final items = widget.items;
    Widget cell(AppSideTabItem i) => _DockItem(
          item: i,
          selected: i.id == widget.selectedId,
          focusNode: widget.node(i.id),
          onTap: () => widget.onSelected(i.id),
        );
    final Widget row;
    if (items.length <= _Dock.fitMax) {
      row = Row(children: [for (final i in items) Expanded(child: cell(i))]);
    } else {
      row = LayoutBuilder(builder: (context, box) {
        final seg = math.max(AppSideTab.dockH, box.maxWidth / 5.5);
        return Stack(children: [
          SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final i in items) SizedBox(key: _key(i.id), width: seg, child: cell(i)),
            ]),
          ),
          // a fade on the end side: more tabs wait beyond it
          PositionedDirectional(
            top: 0,
            bottom: 0,
            end: 0,
            width: AppSpace.lg,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.centerStart,
                    end: AlignmentDirectional.centerEnd,
                    colors: [c.cardBg.withValues(alpha: 0), c.cardBg],
                  ),
                ),
              ),
            ),
          ),
        ]);
      });
    }
    return Container(
      decoration: BoxDecoration(
        color: c.cardBg,
        border: Border(top: BorderSide(color: c.divider, width: AppBorder.hairline)),
        boxShadow: AppShadow.card(context),
      ),
      padding: EdgeInsets.only(bottom: safe),
      child: SizedBox(height: AppSideTab.dockH, child: row),
    );
  }
}

class _DockItem extends StatelessWidget {
  const _DockItem({required this.item, required this.selected, required this.focusNode, required this.onTap});

  final AppSideTabItem item;
  final bool selected;
  final FocusNode focusNode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ring = c.cardBg;
    Widget icon = Container(
      width: AppHeroMetrics.navPillW,
      height: AppHeroMetrics.navPillH,
      decoration: BoxDecoration(
        color: selected ? c.primaryFill : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Icon(item.icon, size: AppIconSize.md, color: selected ? c.onHero : c.textMedium),
    );
    if (item.count > 0) {
      icon = AppCountBadge(count: item.count, ringColor: ring, child: icon);
    } else if (item.alert) {
      icon = Stack(clipBehavior: Clip.none, children: [
        icon,
        PositionedDirectional(top: -AppSpace.hair, end: AppSpace.xs, child: _AlertDot(ring: ring)),
      ]);
    }
    if (item.live) {
      icon = Stack(clipBehavior: Clip.none, children: [
        icon,
        PositionedDirectional(top: -AppSpace.xs, start: -AppSpace.xxs, child: const _LiveDot(onHero: false)),
      ]);
    }
    final cell = MergeSemantics(
      child: Semantics(
        selected: selected,
        button: true,
        inMutuallyExclusiveGroup: true,
        child: InkWell(
          focusNode: focusNode,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs, vertical: AppSpace.xxs),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              icon,
              const SizedBox(height: AppSpace.xxs),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(item.label,
                      maxLines: 1,
                      softWrap: false,
                      textAlign: TextAlign.center,
                      style: AppType.label(context).copyWith(
                          color: selected ? c.primary : c.textMedium,
                          fontWeight: selected ? FontWeight.w600 : FontWeight.w500)),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
    final tip = item.hint;
    return tip != null && tip.isNotEmpty ? Tooltip(message: tip, excludeFromSemantics: true, child: cell) : cell;
  }
}
