// lib/features/admin/sup/sup_kit.dart
//
// The redesign frame of every Super Admin page (group A2, the reference's `Sup*` screens): the super-admin role scope,
// a hero band (gold kicker, one editorial headline, one line, at most two hero buttons, up to four glass figures),
// the page's segmented tabs on the hero's lower edge, then the page's own body, which scrolls the hero away.
//
//   SupPage(
//     title: 'a2_fees_title'.tr,                    the top bar (a pushed page) and the screen reader's page name
//     kicker: 'a2_fees_kicker'.tr, headline: …, line: …,
//     actions: [SupHeroButton(label: …, icon: …, onTap: …)],
//     stats: [AppHeroStat(value: '3', label: …)],
//     tabs: [AppTabItem('Rates'), AppTabItem('Policy')], tab: i, onTab: (v) => setState(() => i = v),
//     onRefresh: reload, dirty: _dirty, helpPageId: 'admin.payments',
//     body: ListView(padding: SupPage.bodyPadding(context), children: […]),
//   )
//
// The body is laid out under the hero inside a NestedScrollView: a body that scrolls through the primary scroll
// controller (a plain ListView, a data table's list) carries the hero away with it on every platform; the kept-alive
// tabs of a SupTabStack scroll on their own under the hero.
//
// Motion (DESIGN_SYSTEM §1.3, roles): M9 on the hero buttons, M10 on the figures (AppHeroStat), M13 in the tabs and
// M14 in the sheets; nothing loops (the hero's shapes draw their end state outside a student area).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppJelly;
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/chrome_button.dart' show ChromeBar;
import 'package:flutter_education_app/design/app_shell_nav.dart' show ShellChrome;
import 'package:flutter_education_app/features/help/help_info_button.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';


/// The Super Admin page frame (see the file header).
class SupPage extends StatelessWidget {
  const SupPage({
    super.key,
    required this.title,
    required this.headline,
    required this.body,
    this.kicker,
    this.line,
    this.actions = const [],
    this.stats = const [],
    this.tabs,
    this.tab = 0,
    this.onTab,
    this.onRefresh,
    this.dirty = false,
    this.helpPageId,
    this.floatingActionButton,
    this.width = AppWidth.wide,
    this.showBack = true,
    this.heroBottom,
    this.updatedAt,
    this.role = AppRoleAccent.superAdmin,
    this.pageKey,
    this.leading,
    this.titleTag,
    this.chips = const [],
    this.overlap,
    this.ride = false,
  });

  /// The page's first block (a tabless page): it starts over the hero's lower edge and scrolls away with it.
  final Widget? overlap;

  /// The body rides up over the hero's lower edge (the design's `.k-body`, 66 px, 62 on phones). Only for a body whose
  /// first block is a card and whose padding is [bodyPadding]: text on the canvas would land on the dark hero.
  final bool ride;

  /// An avatar before the hero's text (the account page).
  final Widget? leading;

  /// A tag right after the headline (the person's role).
  final Widget? titleTag;

  /// Small chips right under the hero's text (a role, a status), before the buttons and the figures.
  final List<Widget> chips;

  /// The page's BasePage key: a `ValueKey('<feature id>')` keeps the page's kill switch ("coming soon").
  final Key? pageKey;

  /// The role accent of the hero and cards: the super admin's gold by default; the admin pages (group A1) pass the
  /// signed-in person's accent, so a plain admin sees the admin accent on the pages both roles share.
  final AppRoleAccent role;

  /// The page's name: the top bar of a pushed page.
  final String title;

  /// The page's content; it scrolls by itself.
  final Widget body;

  /// The gold line above the headline (the page's group or name).
  final String? kicker;

  /// ONE sentence: what this page is for, or what is waiting.
  final String headline;

  /// At most one line under the headline.
  final String? line;

  /// At most two hero buttons ([SupHeroButton], or one `AppButton.primary` for the page's main action), plus an
  /// optional [SupMoreButton].
  final List<Widget> actions;

  /// Up to four figures on the hero.
  final List<AppHeroStat> stats;

  /// The page's sections as a segmented pill on the hero's lower edge.
  final List<AppTabItem>? tabs;
  final int tab;
  final ValueChanged<int>? onTab;

  final FutureOr<void> Function()? onRefresh;

  /// True while a form holds unsaved changes: Back asks first.
  final bool dirty;
  final String? helpPageId;
  final Widget? floatingActionButton;

  /// The body's width role (D-304).
  final AppWidth width;

  /// False for a page shown as a shell tab.
  final bool showBack;

  /// When the data was loaded: a quiet "Updated …" line under the hero's text.
  final DateTime? updatedAt;

  /// Extra content on the hero under the tabs (a period switch, a search pill).
  final Widget? heroBottom;

  /// The body's padding: the page gutter on the sides, a section gap at the top and bottom ([edge]: the first cards
  /// start on the hero's lower edge, under its tabs).
  static EdgeInsets bodyPadding(BuildContext context, {bool fab = false, bool edge = false}) {
    final g = AppSpace.gutter(MediaQuery.sizeOf(context).width);
    return EdgeInsets.fromLTRB(g, edge ? 0 : AppSpace.md, g, fab ? AppSpace.xxl + AppSpace.xl : AppSpace.xl);
  }

  @override
  Widget build(BuildContext context) {
    final nav = Navigator.of(context);
    final inShell = ShellChrome.ownsHeaderOf(context);
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final reload = onRefresh;
    final Future<void> Function()? refresh = reload == null ? null : () async => await reload();

    final heroActions = actions.take(3).toList();
    // every figure in the app's digits, whatever the page built it from
    final stats = [
      for (final s in this.stats)
        AppHeroStat(key: s.key, icon: s.icon, value: appDigits(s.value), label: s.label, delta: s.delta == null ? null : appDigits(s.delta!), onTap: s.onTap, chip: s.chip),
    ];
    final tabItems = tabs;
    // the reference's order on a phone: the text, the buttons (sharing the row), the figures, then the tabs
    final phoneStats = !wide && stats.isNotEmpty;
    final bottom = <Widget>[
      if (chips.isNotEmpty) Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: chips),
      if (!wide && heroActions.isNotEmpty)
        // the buttons size to their words (the reference); two that do not fit side by side stack, so a label is
        // never cut short
        Wrap(
          spacing: AppSpace.xs,
          runSpacing: AppSpace.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: heroActions,
        ),
      if (phoneStats) supHeroStatGrid(stats, 2),
      if (wide && ride && stats.isNotEmpty) supHeroStatGrid(stats, stats.length.clamp(1, 4), gap: AppSpace.md + AppSpace.hair),
      if (tabItems != null && tabItems.length > 1)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppTabs(
            items: tabItems,
            index: tab.clamp(0, tabItems.length - 1),
            onChanged: (i) => onTab?.call(i),
            hug: true,
          ),
        ),
      ?heroBottom,
    ];
    final at = updatedAt;
    final lineText = [
      if (line != null && line!.isNotEmpty) line!,
      if (at != null) appUpdatedText(at, DateTime.now()),
    ].join(' · ');

    // the room under the hero's content that the body rides over (the design's 96 / 84 px bottom padding)
    final rideRoom = (wide ? AppHeroMetrics.overlapWide : AppHeroMetrics.overlapPhone) +
        AppSpace.hair * 3 -
        (bottom.isEmpty ? AppSpace.md : 0);

    final hero = AppHero(
      title: headline,
      subtitle: lineText.isEmpty ? null : lineText,
      kicker: kicker,
      leading: leading,
      titleTag: titleTag,
      stats: phoneStats || ride ? const [] : stats,
      statsOnPhone: true,
      overlap: overlap != null,
      wipe: false,
      // wide: the buttons sit at the end of the title row, so the figures run the hero's full width (the reference)
      headAction: wide && heroActions.isNotEmpty
          ? Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: heroActions)
          : null,
      bottom: bottom.isEmpty && !ride
          ? null
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < bottom.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.sm), bottom[i]],
              if (ride) SizedBox(height: rideRoom),
            ]),
    );
    // how much of the hero lies behind the body: the overlap plus the body's own top padding
    final cut = ride ? (wide ? AppHeroMetrics.overlapWide : AppHeroMetrics.overlapPhone) + AppSpace.md : 0.0;

    final over = overlap;
    final g = AppSpace.gutter(MediaQuery.sizeOf(context).width);
    final head = over == null
        ? hero
        : AppHeroOverlap(
            hero: hero,
            body: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: width.max),
                child: Padding(padding: EdgeInsets.symmetric(horizontal: g), child: over),
              ),
            ),
          );

    // The body's sliver is only as tall as what the hero leaves on screen (a phone at a large text size: a few
    // pixels) and grows as the hero scrolls away. A table under a line (Column + Expanded) would overflow there and
    // build no rows, so the body is laid out at least half as tall as the scroll view (a desktop body that already
    // has more keeps its own height, the table's pager in sight); what falls below the screen's edge is clipped until
    // the hero scrolls away.
    Widget nested(Widget head, Widget Function(Widget body) under) => LayoutBuilder(
          builder: (context, outer) => NestedScrollView(
            headerSliverBuilder: (context, _) => [SliverToBoxAdapter(child: head)],
            body: Builder(
              builder: (context) => PrimaryScrollController(
                controller: PrimaryScrollController.of(context),
                automaticallyInheritForPlatforms: TargetPlatform.values.toSet(),
                child: LayoutBuilder(
                  builder: (context, c) => under(OverflowBox(
                    alignment: AlignmentDirectional.topCenter,
                    minWidth: 0,
                    maxWidth: c.maxWidth < width.max ? c.maxWidth : width.max,
                    minHeight: 0,
                    maxHeight: outer.maxHeight.isFinite && outer.maxHeight / 2 > c.maxHeight ? outer.maxHeight / 2 : c.maxHeight,
                    child: body,
                  )),
                ),
              ),
            ),
          ),
        );
    final scroll = ride ? _HeroRide(hero: hero, cut: cut, builder: nested) : nested(head, (b) => b);

    final appBar = inShell
        ? null
        : AppHeader(
            title: title,
            showBack: showBack && nav.canPop(),
            onBack: () => nav.maybePop(),
            // a phone header carries the shell's tools (the references' `mtools`: search, bell, the avatar's menu
            // with help and refresh); a wide one keeps refresh and help beside the title
            actions: wide
                ? [
                    if (refresh != null && AppRefreshAction.wanted) AppRefreshAction(onRefresh: refresh),
                    if (helpPageId != null) HelpInfoButton(pageId: helpPageId!),
                  ]
                : [ShellPhoneTools(helpPageId: helpPageId, onRefresh: refresh)],
          );

    Widget page = BasePage(
      key: pageKey,
      appBar: appBar,
      floatingActionButton: floatingActionButton,
      // always the same tree, on or off: a refresh that comes and goes must not rebuild the form under it
      child: AppRefresh(enabled: refresh != null, onRefresh: refresh ?? _noRefresh, child: scroll),
    );
    if (inShell && helpPageId != null) {
      // the shell's bar carries the title; the page's help sits on the hero's top end
      page = Stack(children: [
        page,
        PositionedDirectional(
          top: AppSpace.xs,
          end: AppSpace.xs,
          child: ChromeBar(child: HelpInfoButton(pageId: helpPageId!)),
        ),
      ]);
    }
    return AppUnsavedGuard(
      dirty: dirty,
      child: AppAreaScope.role(role: role, child: page),
    );
  }
}

/// A hero the body rides over inside a NestedScrollView: the head's sliver is the hero less its last [cut] px, and the
/// body paints those px itself behind its first card (a header sliver paints over the body, never under it). The strip
/// leaves with the body's own scroll.
class _HeroRide extends StatefulWidget {
  const _HeroRide({required this.hero, required this.cut, required this.builder});

  final Widget hero;
  final double cut;
  final Widget Function(Widget head, Widget Function(Widget body) under) builder;

  @override
  State<_HeroRide> createState() => _HeroRideState();
}

class _HeroRideState extends State<_HeroRide> {
  /// The whole hero's height, known after its first layout.
  final _height = ValueNotifier<double>(0);
  final _scrolled = ValueNotifier<double>(0);

  @override
  void dispose() {
    _height.dispose();
    _scrolled.dispose();
    super.dispose();
  }

  void _sized(double h) {
    if (h == _height.value) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _height.value = h;
    });
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth == 0 && n.metrics.axis == Axis.vertical) _scrolled.value = n.metrics.pixels.clamp(0.0, widget.cut);
    return false;
  }

  @override
  Widget build(BuildContext context) => widget.builder(
        _HeroTrim(cut: widget.cut, onHeight: _sized, child: widget.hero),
        (body) => Stack(clipBehavior: Clip.none, children: [
          PositionedDirectional(
            top: 0,
            start: 0,
            end: 0,
            height: widget.cut,
            child: IgnorePointer(
              child: ListenableBuilder(
                listenable: Listenable.merge([_height, _scrolled]),
                builder: (context, _) => _height.value <= 0
                    ? const SizedBox.shrink()
                    : ClipRect(
                        child: Transform.translate(
                          offset: Offset(0, -_scrolled.value),
                          child: ClipRect(
                            child: OverflowBox(
                              alignment: Alignment.bottomCenter,
                              minHeight: _height.value,
                              maxHeight: _height.value,
                              child: const AppHeroSurface(child: SizedBox.expand()),
                            ),
                          ),
                        ),
                      ),
              ),
            ),
          ),
          Positioned.fill(child: NotificationListener<ScrollNotification>(onNotification: _onScroll, child: body)),
        ]),
      );
}

/// Lays its child out whole and takes (and shows) all but its last [cut] px.
class _HeroTrim extends SingleChildRenderObjectWidget {
  const _HeroTrim({required this.cut, required this.onHeight, super.child});

  final double cut;
  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderHeroTrim(cut, onHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderHeroTrim renderObject) => renderObject
    ..onHeight = onHeight
    ..cut = cut;
}

class _RenderHeroTrim extends RenderProxyBox {
  _RenderHeroTrim(this._cut, this.onHeight);

  ValueChanged<double> onHeight;
  double _cut;
  set cut(double v) {
    if (v == _cut) return;
    _cut = v;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final ch = child;
    if (ch == null) {
      size = constraints.smallest;
      return;
    }
    ch.layout(constraints, parentUsesSize: true);
    onHeight(ch.size.height);
    size = constraints.constrain(Size(ch.size.width, (ch.size.height - _cut).clamp(0.0, double.infinity)));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child != null) context.pushClipRect(needsCompositing, offset, Offset.zero & size, super.paint);
  }
}

/// The hero's figures [per] to a row (the phone's 2 × 2 grid under the buttons).
Widget supHeroStatGrid(List<AppHeroStat> stats, int per, {double gap = AppSpace.xs}) => Column(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < stats.length; i += per) ...[
        if (i > 0) AppSpace.gapXs,
        // equal tiles: one of them may carry a second line
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var j = i; j < i + per; j++) ...[
              if (j > i) SizedBox(width: gap),
              Expanded(child: j < stats.length ? stats[j] : const SizedBox.shrink()),
            ],
          ]),
        ),
      ],
    ]);

/// A button on the hero: glass with the on-hero ink (the reference's `.k-btn.light`), jelly press (M9).
/// [hot]: the page's one forward action (the design's `.k-btn.hot`).
class SupHeroButton extends StatelessWidget {
  const SupHeroButton({super.key, required this.label, required this.onTap, this.icon, this.busy = false, this.hot = false});

  final bool hot;

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    if (hot) {
      return AppButton.hot(
          label: label, icon: icon, busy: busy, expand: MediaQuery.sizeOf(context).width < Breakpoints.mobile, onPressed: onTap);
    }
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.pill);
    final enabled = onTap != null && !busy;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: AppJelly(
        enabled: enabled,
        child: Opacity(
          opacity: enabled || busy ? 1 : .55,
          child: Material(
            color: c.heroGlass,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(color: c.heroGlassBorder, width: AppBorder.hairline),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: enabled ? onTap : null,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppTouch.min),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (busy)
                      SizedBox.square(
                        dimension: AppIconSize.sm,
                        child: CircularProgressIndicator(strokeWidth: AppBorder.focus, color: c.onHero),
                      )
                    else if (icon != null)
                      Icon(icon, size: AppIconSize.md, color: c.onHero),
                    if (busy || icon != null) const SizedBox(width: AppSpace.xs),
                    Flexible(
                      child: Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w600)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A card of a Super Admin page: the title in the section face, an optional chip or link at the end, the body under.
class SupCard extends StatelessWidget {
  const SupCard({super.key, required this.title, required this.child, this.icon, this.trailing, this.subtitle});

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final role = AppAreaScope.roleOf(context) ?? AppRoleAccent.superAdmin;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          if (icon != null) ...[
            Container(
              width: AppTouch.min,
              height: AppTouch.min,
              decoration: BoxDecoration(color: c.kit.role(role).tint, borderRadius: AppRadius.cardAll),
              child: Icon(icon, size: AppIconSize.lg, color: c.kit.role(role).ink),
            ),
            const SizedBox(width: AppSpace.sm),
          ],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: AppType.section(context), maxLines: 2, overflow: TextOverflow.ellipsis),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: AppSpace.xxs),
                Text(subtitle!, style: AppType.meta(context)),
              ],
            ]),
          ),
          if (trailing != null) ...[const SizedBox(width: AppSpace.sm), Flexible(child: Align(alignment: AlignmentDirectional.centerEnd, heightFactor: 1, child: trailing!))],
        ]),
        const SizedBox(height: AppSpace.sm),
        child,
      ]),
    );
  }
}

/// A short tab label with an optional count: the design's tabs (`AppTabItem` with a count when it is not zero).
AppTabItem supTab(String label, {int? count, IconData? icon}) =>
    AppTabItem(label, icon: icon, count: count == null || count == 0 ? null : count);

/// The tabs of a [SupPage] kept alive side by side (an IndexedStack, so an edit in one tab survives a visit to
/// another). Each tab scrolls with its own controller: a Scrollable keeps its position when its controller changes,
/// so a kept-alive tab can never be handed the page's nested controller, and sharing it among every tab would scroll
/// them all together. The hero stays in place while a tab scrolls under it.
class SupTabStack extends StatefulWidget {
  const SupTabStack({super.key, required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<SupTabStack> createState() => _SupTabStackState();
}

class _SupTabStackState extends State<SupTabStack> {
  final _own = <ScrollController>[];

  ScrollController _ownAt(int i) {
    while (_own.length <= i) {
      _own.add(ScrollController());
    }
    return _own[i];
  }

  @override
  void dispose() {
    for (final c in _own) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final index = widget.index.clamp(0, widget.children.length - 1);
    return IndexedStack(index: index, sizing: StackFit.expand, children: [
      for (var i = 0; i < widget.children.length; i++)
        PrimaryScrollController(
          controller: _ownAt(i),
          automaticallyInheritForPlatforms: TargetPlatform.values.toSet(),
          child: widget.children[i],
        ),
    ]);
  }
}

/// One entry of [SupMoreButton].
class SupMenuItem {
  const SupMenuItem({required this.label, required this.icon, required this.onTap});

  final String label;
  final IconData icon;
  final VoidCallback onTap;
}

/// The hero's "more" button: a glass circle that opens the page's secondary tools.
class SupMoreButton extends StatelessWidget {
  const SupMoreButton({super.key, required this.items});

  final List<SupMenuItem> items;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PopupMenuButton<int>(
      tooltip: 'a2_more'.tr,
      onSelected: (i) => items[i].onTap(),
      itemBuilder: (_) => [
        for (var i = 0; i < items.length; i++)
          PopupMenuItem(
            value: i,
            child: Row(children: [
              Icon(items[i].icon, size: AppIconSize.md),
              const SizedBox(width: AppSpace.sm),
              Flexible(child: Text(items[i].label)),
            ]),
          ),
      ],
      child: Container(
        width: AppTouch.min,
        height: AppTouch.min,
        decoration: BoxDecoration(
          color: c.heroGlass,
          shape: BoxShape.circle,
          border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
        ),
        child: Icon(Icons.more_horiz_rounded, color: c.onHero, size: AppIconSize.md),
      ),
    );
  }
}

Future<void> _noRefresh() async {}
