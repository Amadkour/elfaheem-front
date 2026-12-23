// lib/design/app_header.dart — THE page header (D-360, D-612): one surface, one back button, one collapse.
//
//   BasePage(
//     appBar: AppHeader(title: 'Students', subtitle: 'All departments', actions: [IconButton(…)], bottom: TabBar(…)),
//     child: ListView(…),
//   )
//
// A floating bar (D-648, after the Spike admin reference): one white rounded card ([ChromeCard]) inset by the page
// gutter, of the shell's top-bar height — the back button inside it, the title in the editorial page-title face in
// ink, the page's actions and the app-wide tools as ghosts. A page's own accent ([color], an exam's colour) draws a
// thin strip along the card's top. No gradient, no rule under it: the card is the edge.
//
// The page needs no slivers: a Scaffold reports its body's scrolling to whatever sits inside it, so AppHeader shrinks
// when the page scrolls down and grows when it scrolls up, on any scrollable. A page too short to scroll stays open.
// Body-level headers (AppPageHeader, OrgPageHeader) share the same behaviour through [AppHeaderCollapse].
//
// Below 700 px (KIT_SPEC §6.2, the reference's `.k-mtop`): a flush bar in the kit's top-bar colour at 94 %, 58 high,
// the title in the section face in the on-hero ink, the back button (or the app mark) as glass at the start, and at
// most TWO actions at the end — a third and later fold into one "more" menu, which then counts as the second. The
// actions sit on a [ChromeBar], so the chrome buttons draw as glass and plain icon / text buttons take the on-hero
// ink. Tabs and a page's accent strip sit under the bar on the canvas. The API is unchanged.
//
// The gradient kit (K8, the v11 design: AdmStudents 006, Tea1Home): a page pushed inside a tab has NO coloured title
// band of its own. From 700 px it wears [AppKitPageBar], the shell's own light top bar (68 high, the page colour at
// 88 % over a 12 px blur, a hairline under it): the back button, the crumb (the subtitle, else the tab's label) in
// 12 / 600 over the title in 20 / 700, the page's actions and the app-wide tools as ghosts at the end. The page's
// hero starts right under it, as it does under the shell's bar on a tab's first page.
library;

import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/display/app_fonts.dart';

import 'app_back_button.dart';
import 'app_gradients.dart' show AppGradients;
import 'chrome_button.dart' show ChromeBar, ChromeCard, ChromeGhost, ChromeIconButton;
import 'stu_home_tokens.dart' show StuHome, StuHomeType;
import 'app_fold_head.dart' show AppFieldPaint, AppCarveClipper, AppCarveAccent, appBarDepth, appBarJoin;
import 'app_focus_mode.dart';
import 'app_refresh.dart' show AppRefreshAction;
import 'app_responsive.dart';
import 'app_shell_nav.dart' show ShellChrome, ShellScope;
import 'app_hero.dart' show AppHeroBarFill, AppHeroBarInfo, appHeroBarOf;
import 'shell_pins.dart' show ShellPinButton, shellPageBuilderOf;
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'sync_status_chip.dart' show SyncStatusChip;
import '../features/guest/guest_state.dart' show GuestState;
import 'app_tokens.dart';

/// Drives a header's collapse from the enclosing Scaffold's scrolling: [builder] gets 0 (open) … 1 (compact).
/// Stays compact while focus mode is on.
class AppHeaderCollapse extends StatefulWidget {
  const AppHeaderCollapse({super.key, required this.builder, this.child});

  final Widget Function(BuildContext context, Animation<double> collapse, Widget? child) builder;
  final Widget? child;

  /// Scrolled distance in one direction before the header reacts: a resting finger must not flicker it.
  static const double threshold = 14;

  /// A list must be able to scroll at least this far to collapse a header.
  static const double minScrollable = 140;

  @override
  State<AppHeaderCollapse> createState() => _AppHeaderCollapseState();
}

class _AppHeaderCollapseState extends State<AppHeaderCollapse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);
  ScrollNotificationObserverState? _observer;
  double _travel = 0;
  bool _target = false;

  @override
  void initState() {
    super.initState();
    AppFocusMode.instance.addListener(_applyFocus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = ScrollNotificationObserver.maybeOf(context);
    if (!identical(next, _observer)) {
      _observer?.removeListener(_onScroll);
      _observer = next;
      _observer?.addListener(_onScroll);
    }
    _applyFocus(animate: false);
  }

  bool get _focused => AppFocusMode.activeIn(context);

  void _applyFocus({bool animate = true}) {
    if (!mounted) return;
    if (_focused) {
      _set(true, animate: animate);
    } else if (_target && _c.value == 1 && _travel == 0) {
      _set(false, animate: animate);
    }
  }

  void _set(bool collapsed, {bool animate = true}) {
    if (_target == collapsed && (_c.isAnimating || _c.value == (collapsed ? 1 : 0))) return;
    _target = collapsed;
    final to = collapsed ? 1.0 : 0.0;
    final d = AppMotion.of(context).base;
    if (!animate || d == Duration.zero) {
      _c.value = to;
    } else {
      _c.animateTo(to, duration: d, curve: AppMotion.curve);
    }
  }

  void _onScroll(ScrollNotification n) {
    if (!mounted || _focused || n.metrics.axis != Axis.vertical || n.depth > 1) return;
    final m = n.metrics;
    // the content fits even with the header compact: nothing can bring it back by scrolling, so open it now
    if (m.maxScrollExtent <= 0) {
      _travel = 0;
      if (_target) _set(false);
      return;
    }
    if (m.pixels <= AppHeaderCollapse.threshold) {
      _travel = 0;
      if (_target) _set(false);
      return;
    }
    if (m.outOfRange) return;
    final double delta;
    if (n is ScrollUpdateNotification) {
      delta = n.scrollDelta ?? 0;
    } else if (n is UserScrollNotification && n.direction == ScrollDirection.idle) {
      _travel = 0;
      return;
    } else {
      return;
    }
    if (delta == 0) return;
    if (_travel != 0 && delta.sign != _travel.sign) _travel = 0;
    _travel += delta;
    if (_travel > AppHeaderCollapse.threshold && !_target && m.maxScrollExtent >= AppHeaderCollapse.minScrollable) {
      _set(true);
    } else if (_travel < -AppHeaderCollapse.threshold && _target) {
      _set(false);
    }
  }

  @override
  void dispose() {
    AppFocusMode.instance.removeListener(_applyFocus);
    _observer?.removeListener(_onScroll);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _c, widget.child);
}

/// The thin brand line on top of a header: solid primary (emerald), never the gradient's teal sweep. [color] is a
/// page's own accent (an exam's colour).
class AppHeaderStrip extends StatelessWidget {
  const AppHeaderStrip({super.key, this.color});

  final Color? color;

  /// Kept thin: a rule, not a band.
  static const double height = 2;

  @override
  Widget build(BuildContext context) {
    // D-1935: with no page accent, the petrol -> orange line from the reading start when the palette has one
    final spark = color == null ? AppGradients.spark(context) : null;
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: spark == null
            ? ColoredBox(color: color ?? context.colors.primary)
            : DecoratedBox(
                key: const ValueKey('app.header.strip'),
                decoration: BoxDecoration(gradient: spark),
              ),
      ),
    );
  }
}

/// The warm hairline that closes a header.
class AppHeaderRule extends StatelessWidget {
  const AppHeaderRule({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          height: AppBorder.hairline,
          width: double.infinity,
          child: ColoredBox(color: context.colors.divider),
        ),
      );
}

/// The unified header. Goes in `BasePage.appBar` / `Scaffold.appBar`.
/// A title this short shrinks (FittedBox) rather than ellipsises beside the phone bar's tools.
const int _shortTitle = 14;

class AppHeader extends StatelessWidget implements PreferredSizeWidget {
  const AppHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.showBack = true,
    this.onBack,
    this.leading,
    this.actions = const [],
    this.bottom,
    this.color,
    this.seed = 0,
    this.compact = false,
    this.onRefresh,
  });

  /// The page's reload (D-2862): drawn FIRST among the actions in the refresh colour, on phones too, and never folded
  /// into "more".
  final Future<void> Function()? onRefresh;

  List<Widget> get _actionsWithRefresh =>
      onRefresh == null ? actions : [AppRefreshAction(onRefresh: onRefresh!), ...actions];

  /// Tool screens (editors, designers): always the compact height, every pixel goes to the work area.
  final bool compact;

  final String title;
  final String? subtitle;

  /// Draws [AppBackButton] at the start.
  final bool showBack;
  final VoidCallback? onBack;

  /// Replaces the back button (a close icon, a menu). It sits on the canvas: draw it in ink, or as a [ChromePlate].
  final Widget? leading;

  /// Icon buttons or text buttons. They sit on a paper tray at the end of the title row.
  final List<Widget> actions;

  /// Tabs under the title row; they never collapse.
  final PreferredSizeWidget? bottom;

  /// The accent strip's colour (the brand primary by default).
  final Color? color;

  /// Kept for existing callers: the header no longer draws a gradient, so the seed changes nothing.
  final int seed;

  static const double compactHeight = 56;

  /// The most actions the phone bar shows; more fold into one "more" menu (KIT_SPEC §6.2).
  static const int maxPhoneActions = 2;

  /// The open bar: the shell's top bar height, so a pushed page's bar matches the tab's (D-648).
  static const double openHeight = ChromeCard.barHeight;
  static const double openHeightWithSubtitle = 84;

  /// The upper limit a Scaffold gives its app bar: the header draws itself shorter than this and the body follows.
  /// It covers text scale 1.3 (the header scales its own heights).
  @override
  Size get preferredSize =>
      Size.fromHeight(openHeightWithSubtitle * 1.6 + AppSpace.lg + AppSpace.xs + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!compact && ShellChrome.ownsHeaderOf(context)) return _foldedIntoShell(context);
    if (MediaQuery.sizeOf(context).width < Breakpoints.mobile) return _phoneBar(context);
    if (c.kit.gradient) {
      // K8: the shell's light bar, no coloured band (see the file header)
      final sub = subtitle;
      return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (color != null) AppHeaderStrip(color: color),
        AppKitPageBar(
          title: title,
          kicker: sub != null && sub.isNotEmpty ? sub : appShellTabCrumb(context),
          leading: leading ?? (showBack ? AppBackButton(onPressed: onBack) : null),
          trailing: _Tools(actions: _actionsWithRefresh, title: title),
        ),
        if (bottom != null) ColoredBox(color: c.background, child: _HeaderTabs(child: bottom!)),
      ]);
    }
    final top = MediaQuery.paddingOf(context).top;
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    final sub = subtitle;
    final hasSub = sub != null && sub.isNotEmpty;
    final open = (hasSub ? openHeightWithSubtitle : openHeight) * scale;
    final shutHeight = compactHeight * (1 + (scale - 1) * 0.5);
    // the fallback: a title in the other script (a design or course name) still draws in full
    final titleOpen = AppType.pageTitle(context).copyWith(fontFamilyFallback: AppFonts.fallback, color: c.onHero);
    final titleCompact = AppType.section(context).copyWith(fontFamilyFallback: AppFonts.fallback, color: c.onHero);
    final tabs = bottom;
    final theme = Theme.of(context);
    final onHeroButtons = theme.copyWith(
      iconTheme: theme.iconTheme.copyWith(color: c.onHero),
      iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: c.onHero)),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: c.onHero)),
    );
    // D-1900: the page's head is the window's green field, one piece with the sidebar beside it; tabs stay on the
    // canvas under it, and without tabs the head's carve hangs under the band
    Widget paint(BuildContext context, Animation<double> collapse) => RepaintBoundary(
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          child: Material(
            type: MaterialType.transparency,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Stack(clipBehavior: Clip.none, children: [
              AppFieldPaint(
              child: Padding(
              padding: EdgeInsets.only(top: top),
              child: ChromeBar(
                child: Theme(
                data: onHeroButtons,
                child: IconTheme.merge(
                data: IconThemeData(color: c.onHero),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                // a page's own accent (an exam's colour) keeps its strip along the card's top
                if (color != null) AppHeaderStrip(color: color),
                AnimatedBuilder(
                  animation: collapse,
                  builder: (context, _) {
                    final t = collapse.value;
                    return SizedBox(
                      height: lerpDouble(open, shutHeight, t),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpace.xxs),
                        child: Row(children: [
                          if (leading != null)
                            leading!
                          else if (showBack)
                            AppBackButton(onPressed: onBack, onHero: true)
                          else
                            const SizedBox(width: AppSpace.sm),
                          const SizedBox(width: AppSpace.xxs),
                          Expanded(
                            child: _TitleBlock(
                              title: title,
                              subtitle: hasSub ? sub : null,
                              style: TextStyle.lerp(titleOpen, titleCompact, t)!,
                              collapse: t,
                              subColor: c.onHeroMuted,
                            ),
                          ),
                          _Tools(actions: _actionsWithRefresh, title: title),
                        ]),
                      ),
                    );
                  },
                ),
              ]),
              ),
              ),
              ),
              ),
              ),
              if (tabs == null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: AnimatedBuilder(animation: collapse, builder: (context, _) => _HeadCarve(fold: collapse.value)),
                ),
              ]),
              if (tabs != null) ColoredBox(color: c.background, child: _HeaderTabs(child: tabs)),
            ]),
          ),
        ),
      );
    if (compact) return paint(context, kAlwaysCompleteAnimation);
    return AppHeaderCollapse(builder: (context, collapse, _) => paint(context, collapse));
  }
}

/// The carve under a wide page head (D-1900): the S edge, its gold line and, beside a sidebar, the rounded corner
/// into it — hanging under the band, over the page's top.
class _HeadCarve extends StatelessWidget {
  const _HeadCarve({required this.fold});

  /// 0 at the page's top (a hero under the head: only the corner by the sidebar), 1 scrolled (the S, line, shade).
  final double fold;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final shell = ShellScope.maybeOf(context);
    final join = shell != null && shell.sideChrome > 0 && !shell.fullScreen ? appBarJoin : 0.0;
    // the waves always (the owner's sketch, D-1900 v3); [fold] only lights the gold line
    final depth = appBarDepth(wide: true);
    return IgnorePointer(
      child: Transform.translate(
        // laid just under the band (the box sits at the band's bottom, then moves down by its own height)
        offset: Offset(0, depth + join),
        child: SizedBox(
          height: depth + join,
          child: CustomPaint(
            foregroundPainter: AppCarveAccent(
                    depth: depth,
                    join: join,
                    rtl: rtl,
                    phase: 0,
                    ink: context.colors.kit.warmOnDark,
                    opacity: 0.6 + 0.4 * fold,
                    travel: 0.5,
                  ),
            child: ClipPath(
              clipper: AppCarveClipper(depth: depth, join: join, rtl: rtl),
              child: const AppFieldPaint(child: SizedBox.expand()),
            ),
          ),
        ),
      ),
    );
  }
}

/// The phone's flush top bar (KIT_SPEC §6.2): at most [AppHeader.maxPhoneActions] actions, the rest in "more".
extension on AppHeader {
  Widget _phoneBar(BuildContext context) {
    // v11 P5: over a page that opens on a full-bleed hero the bar wears the hero's colour, as on a wide screen
    final route = context.colors.kit.gradient && color == null && bottom == null ? ModalRoute.of(context) : null;
    if (route == null) return _phoneBarOver(context, null);
    return ValueListenableBuilder<AppHeroBarInfo?>(
        valueListenable: appHeroBarOf(route), builder: (context, hero, _) => _phoneBarOver(context, hero));
  }

  Widget _phoneBarOver(BuildContext context, AppHeroBarInfo? hero) {
    final c = context.colors;
    Widget fill(Widget child) => hero == null ? AppFieldPaint(child: child) : AppHeroBarFill(hero: hero, child: child);
    final top = MediaQuery.paddingOf(context).top;
    final sub = subtitle;
    final hasSub = sub != null && sub.isNotEmpty;
    final tabs = bottom;
    // the page's actions, then its pin (only where a pin is possible): two stand, a third and later fold into "more"
    final all = [..._actionsWithRefresh, if (_pinShown(context, title)) ShellPinButton(title: title)];
    const max = AppHeader.maxPhoneActions;
    final inline = all.length <= max ? all : all.sublist(0, max - 1);
    final folded = all.length <= max ? const <Widget>[] : all.sublist(max - 1);
    final lead = leading ?? (showBack ? AppBackButton(onPressed: onBack, onHero: true) : const _PhoneMark());
    final theme = Theme.of(context);
    final onHeroButtons = theme.copyWith(
      iconTheme: theme.iconTheme.copyWith(color: c.onHero),
      iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: c.onHero)),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: c.onHero)),
    );
    final bar = AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: fill(
        Material(
        key: const ValueKey('app.header.phone'),
        type: MaterialType.transparency,
        child: Padding(
          padding: EdgeInsets.only(top: top),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppDashSize.topBarPhone),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpace.xxs),
              child: ChromeBar(
                child: Theme(
                  data: onHeroButtons,
                  child: IconTheme.merge(
                    data: IconThemeData(color: c.onHero),
                    child: DefaultTextStyle.merge(
                      style: TextStyle(color: c.onHero),
                      child: Row(children: [
                        lead,
                        const SizedBox(width: AppSpace.xxs),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Semantics(
                                header: true,
                                // a short title (a tab's word) shrinks to stay whole beside the page's tools; a long
                                // one (a course name) keeps its ellipsis
                                child: Builder(builder: (context) {
                                  final text = Text(title,
                                      maxLines: 1,
                                      overflow: title.trim().length <= _shortTitle ? TextOverflow.visible : TextOverflow.ellipsis,
                                      softWrap: false,
                                      style: AppType.section(context)
                                          .copyWith(color: c.onHero, fontFamilyFallback: AppFonts.fallback));
                                  return title.trim().length <= _shortTitle
                                      ? FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: text)
                                      : text;
                                }),
                              ),
                              if (hasSub)
                                Text(sub,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
                            ],
                          ),
                        ),
                        ...inline,
                        if (folded.isNotEmpty) _MoreActions(actions: folded),
                        // the offline / waiting-writes chip: draws nothing while online and quiet (QA_PHASE7 W-7)
                        if (!GuestState.active) const SyncStatusChip(),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      ),
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Material(
        color: c.background,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (color == null && tabs == null && hero == null && !c.kit.gradient)
            // the owner's sketch (D-1900 v3): the bar's waves hang under it, over the page's top. A gradient kit's
            // heads end straight (v11): a wave would be a second gradient, a seam under the bar
            Stack(clipBehavior: Clip.none, children: [
              bar,
              const Positioned(left: 0, right: 0, bottom: 0, child: _PhoneWave()),
            ])
          else
            bar,
          if (color != null) AppHeaderStrip(color: color),
          if (tabs != null) _HeaderTabs(child: tabs),
        ]),
      ),
    );
  }
}

/// The phone bar's waves under it (D-1900 v3): the field under the waves, their gold line, laid just below the bar.
class _PhoneWave extends StatelessWidget {
  const _PhoneWave();

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final depth = appBarDepth(wide: false);
    return IgnorePointer(
      child: Transform.translate(
        offset: Offset(0, depth),
        child: SizedBox(
          height: depth,
          child: CustomPaint(
            foregroundPainter: AppCarveAccent(
              depth: depth,
              join: 0,
              rtl: rtl,
              phase: 0,
              ink: context.colors.kit.warmOnDark,
              opacity: 1,
              travel: 0.5,
            ),
            child: ClipPath(
              clipper: AppCarveClipper(depth: depth, rtl: rtl),
              child: const AppFieldPaint(child: SizedBox.expand()),
            ),
          ),
        ),
      ),
    );
  }
}

/// True where [ShellPinButton] draws: a page opened inside a role tab (not a tab's first page, not outside a shell).
bool _pinShown(BuildContext context, String title) {
  final tabs = ShellScope.maybeOf(context);
  final route = ModalRoute.of(context);
  if (tabs == null || tabs.pins == null || route == null || title.trim().isEmpty) return false;
  final tab = tabs.holding(route);
  return tab != null && !tab.pinned && !identical(tab.root, route) && shellPageBuilderOf(route) != null;
}

/// The app mark at the start of the phone bar when the page has no back button.
class _PhoneMark extends StatelessWidget {
  const _PhoneMark();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.only(start: AppSpace.xs, end: AppSpace.xxs),
        child: ExcludeSemantics(
          // the white + orange mark: the bar is a hero surface
          child: SizedBox(
            width: AppIconSize.xl,
            height: AppIconSize.xl,
            child: Image.asset(
              'assets/images/logo_mark_on_dark.png',
              fit: BoxFit.contain,
              errorBuilder: (context, _, _) =>
                  Icon(Icons.school_rounded, color: context.colors.onHero, size: AppIconSize.lg),
            ),
          ),
        ),
      );
}

/// The phone bar's "more": one glass button opening a small menu of the actions that did not fit. A tap on one of
/// them runs it and closes the menu.
class _MoreActions extends StatefulWidget {
  const _MoreActions({required this.actions});

  final List<Widget> actions;

  @override
  State<_MoreActions> createState() => _MoreActionsState();
}

class _MoreActionsState extends State<_MoreActions> {
  final _menu = MenuController();

  void _closeSoon() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _menu.isOpen) _menu.close();
      });

  @override
  Widget build(BuildContext context) => MenuAnchor(
        controller: _menu,
        menuChildren: [
          Padding(
            padding: const EdgeInsets.all(AppSpace.xxs),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              for (final a in widget.actions) Listener(onPointerUp: (_) => _closeSoon(), child: a),
            ]),
          ),
        ],
        builder: (context, controller, _) => ChromeIconButton(
          key: const ValueKey('app.header.more'),
          icon: Icons.more_vert_rounded,
          label: 'more'.tr,
          onTap: () => controller.isOpen ? controller.close() : controller.open(),
        ),
      );
}

/// A tab's first page under the shell's bar: the title is already up there, so only tabs and actions remain.
extension on AppHeader {
  Widget _foldedIntoShell(BuildContext context) {
    final c = context.colors;
    final tabs = bottom;
    if (tabs == null && actions.isEmpty && leading == null) return const SizedBox.shrink();
    // only a page's own buttons are left (the shell's bar holds its title): the strip is a piece of the bar's field
    // with the carve hanging under it, so a hero below runs on from the bar with no canvas band between (D-1921)
    if (tabs == null) {
      return Material(
        type: MaterialType.transparency,
        child: Stack(clipBehavior: Clip.none, children: [
          AppFieldPaint(
            child: IconTheme.merge(
              data: IconThemeData(color: c.onHero),
              // the shell bar's carve hangs over the page's top: the buttons sit under it
              child: Padding(
                padding: EdgeInsets.only(top: appBarDepth(wide: true)),
                child: Row(children: [
                ?leading,
                const Expanded(child: SizedBox(height: AppTouch.min)),
                ...actions,
                const SizedBox(width: AppSpace.xs),
                ]),
              ),
            ),
          ),
          const Positioned(left: 0, right: 0, bottom: 0, child: _HeadCarve(fold: 0)),
        ]),
      );
    }
    return Material(
      color: c.background,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          ?leading,
          Expanded(child: SizedBox(height: tabs.preferredSize.height, child: _HeaderTabs(child: tabs))),
          ...actions,
          const SizedBox(width: AppSpace.xs),
        ]),
        const AppHeaderRule(),
      ]),
    );
  }
}

class _TitleBlock extends StatelessWidget {
  const _TitleBlock({
    required this.title,
    required this.subtitle,
    required this.style,
    required this.collapse,
    this.subColor,
  });

  final String title;
  final String? subtitle;
  final TextStyle style;
  final double collapse;

  /// The subtitle's ink (on the green head: the on-hero muted ink); null = the theme's.
  final Color? subColor;

  @override
  Widget build(BuildContext context) {
    final sub = subtitle;
    // the subtitle is gone by the middle of the collapse, so it never crowds the shrinking title
    final subShare = (1 - collapse * 2).clamp(0.0, 1.0);
    return ClipRect(
      child: OverflowBox(
        alignment: AlignmentDirectional.centerStart,
        minHeight: 0,
        maxHeight: double.infinity,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(
            header: true,
            child: Text(title, maxLines: collapse < 0.4 ? 2 : 1, overflow: TextOverflow.ellipsis, style: style),
          ),
          if (sub != null && subShare > 0)
            ClipRect(
              child: Align(
                alignment: AlignmentDirectional.topStart,
                heightFactor: subShare,
                child: Opacity(
                  opacity: subShare,
                  child: Padding(
                    padding: const EdgeInsets.only(top: AppSpace.xxs),
                    child: Text(sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.meta(context).copyWith(color: subColor)),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// The label of the shell tab a pushed page lives in (the crumb over its title on the kit bar); null outside a shell.
String? appShellTabCrumb(BuildContext context) {
  final label = ShellScope.maybeOf(context)?.active?.label;
  return label == null || label.isEmpty ? null : label.tr;
}

/// The kit's page bar (K8): the shell's light top bar for a page pushed inside a tab — [leading] (the back button),
/// [kicker] in 12 / 600 muted over [title] in 20 / 700, [trailing] (actions, tools) at the end, drawn as ghosts.
/// 68 high (a large text scale grows it), padding 28 at the ends, the page colour at 88 % over a 12 px blur and a
/// hairline under it.
class AppKitPageBar extends StatelessWidget {
  const AppKitPageBar({super.key, required this.title, this.kicker, this.leading, this.trailing});

  final String title;
  final String? kicker;
  final Widget? leading;
  final Widget? trailing;

  /// The design's bar blur.
  static const double blur = 12;

  @override
  Widget build(BuildContext context) {
    // a page that opens on a full-bleed hero: the bar wears the hero's colour, one block (the owner, v11 P5)
    final route = ModalRoute.of(context);
    if (route == null) return _bar(context, null);
    return ValueListenableBuilder<AppHeroBarInfo?>(valueListenable: appHeroBarOf(route), builder: (context, hero, _) => _bar(context, hero));
  }

  /// The bar; [hero] non-null = over that hero, in its colour with the on-hero inks and glass controls.
  Widget _bar(BuildContext context, AppHeroBarInfo? hero) {
    final c = context.colors;
    final onHero = hero != null;
    final top = MediaQuery.paddingOf(context).top;
    final k = kicker;
    // over a hero the back button is the same glass plate as the bar's tools
    final l = leading;
    final lead = onHero && l is AppBackButton ? AppBackButton(onPressed: l.onPressed, onHero: true) : l;
    Widget fill(Widget child) {
      if (hero == null) {
        return ChromeGhost(
            child: ClipRect(child: BackdropFilter(filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur), child: child)));
      }
      // a page's own icon / text buttons take the on-hero ink (chrome buttons draw as glass on a ChromeBar)
      final theme = Theme.of(context);
      return ChromeBar(
        child: AppHeroBarFill(
          hero: hero,
          child: Theme(
            data: theme.copyWith(
              iconTheme: theme.iconTheme.copyWith(color: c.onHero),
              iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: c.onHero)),
              textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: c.onHero)),
            ),
            child: IconTheme.merge(data: IconThemeData(color: c.onHero), child: child),
          ),
        ),
      );
    }
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: fill(Container(
              key: const ValueKey('app.header.kit_bar'),
              constraints: BoxConstraints(minHeight: StuHome.topBarWide + top),
              padding: EdgeInsetsDirectional.only(
                  // a back button's 48 target overhangs the 28 inset by its plate's own margin
                  start: lead != null ? StuHome.topBarPadWide - AppSpace.sm : StuHome.topBarPadWide,
                  end: StuHome.topBarPadWide - AppSpace.xxs,
                  top: top),
              // over a hero the fill is the hero's own (no rule: the bar and the hero are one block)
              decoration: onHero
                  ? null
                  : BoxDecoration(
                      color: c.background.withValues(alpha: 0.88),
                      border: Border(bottom: BorderSide(color: c.kit.line, width: AppBorder.hairline)),
                    ),
              child: Row(children: [
                if (lead != null) ...[lead, const SizedBox(width: AppSpace.xs)],
                Expanded(
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (k != null && k.isNotEmpty)
                      Text(k,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: StuHomeType.topSmall(context).copyWith(
                              color: onHero ? c.onHeroMuted : c.textMedium, fontWeight: FontWeight.w600, fontFamilyFallback: AppFonts.fallback)),
                    Semantics(
                      header: true,
                      child: Text(title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: StuHomeType.topTitleWide(context).copyWith(
                              color: onHero ? c.onHero : c.textDark, height: 1.3, fontFamilyFallback: AppFonts.fallback)),
                    ),
                  ]),
                ),
                if (trailing != null)
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: trailing,
                    ),
                  ),
              ]),
            )),
    );
  }
}

/// In this order at the end of every header: the page's actions, the app-wide actions, the focus toggle last.
class _Tools extends StatelessWidget {
  const _Tools({required this.actions, required this.title});

  final List<Widget> actions;

  /// The page's title: the name its pin takes (D-1170).
  final String title;

  @override
  Widget build(BuildContext context) {
    final global = MediaQuery.sizeOf(context).width >= Breakpoints.desktop ? ShellChrome.toolsOf(context) : null;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (actions.isNotEmpty) ...[
        // inside the floating bar the actions stand bare: the card is their tray (D-648)
        ...actions,
        const SizedBox(width: AppSpace.xs),
      ],
      // the app-wide tools (calendar, messages, assistant, bell) draw as paper chips on the canvas, like the rest
      if (global != null) global(context),
      // no app-wide tools here (a phone, a page above the shell): the offline / waiting-writes chip still shows on
      // every header while it has something to say (QA_PHASE7 W-7); it draws nothing while online and quiet
      if (global == null && !GuestState.active) const SyncStatusChip(),
      // pins this page to the dashboard's tabs (only on a page opened inside a tab, D-1170)
      ShellPinButton(title: title),
      const AppFocusToggle(),
      const SizedBox(width: AppSpace.xs),
    ]);
  }
}

/// The paper tray that holds a header's actions: the card surface with a warm hairline, so the icon buttons inside
/// read as one group of chips, whatever their own colours.
class AppHeaderTray extends StatelessWidget {
  const AppHeaderTray({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.cardBg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.controlAll,
        side: BorderSide(color: c.divider, width: AppBorder.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

/// Tabs under the title: labels in ink, the chosen one under a 2 px ink rule (the underline tabs of the kit).
class _HeaderTabs extends StatelessWidget {
  const _HeaderTabs({required this.child});

  final PreferredSizeWidget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        tabBarTheme: theme.tabBarTheme.copyWith(
          labelColor: c.textDark,
          unselectedLabelColor: c.textMedium,
          // D-1935: the chosen tab's rule in the orange accent when the palette has one
          indicatorColor: c.kit.spark?.color ?? c.textDark,
          indicatorSize: TabBarIndicatorSize.label,
          dividerColor: Colors.transparent,
          overlayColor: WidgetStatePropertyAll(c.textDark.withValues(alpha: 0.06)),
        ),
      ),
      child: SizedBox(height: child.preferredSize.height, child: child),
    );
  }
}

/// Where a page's floating bar sits (D-648): in from the sides by the page gutter, and from the top by the gutter on
/// wide pages (level with the shell's sidebar card) or a hair on phones, where every pixel of height counts.
EdgeInsets appBarCardMargin(double width) {
  final g = AppSpace.gutter(width);
  return EdgeInsets.fromLTRB(g, width < AppWidth.phoneMax ? AppSpace.xs : g, g, AppSpace.xs);
}
