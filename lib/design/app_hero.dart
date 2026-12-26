// lib/design/app_hero.dart
//
// The redesign hero (KIT_SPEC §5.2): a full-bleed band in the area's (or role's) radial gradient with three drifting
// shapes behind it, a gold kicker line, an editorial title (one key word may carry the squiggle), a subtitle, and
// optional stats, actions, a trailing block (wide), a head action (every width) and a bottom row. The page body rides up over its lower edge
// through AppHeroOverlap.
//
//   AppHero(title:, subtitle:, kicker:, squiggle:, leading:, stats: [AppHeroStat(...)], actions: [...])
//   AppHeroSurface(child: ...)               only the background (for widgets that lay out their own hero)
//   AppHeroOverlap(hero: AppHero(...), body: Column(...))   the body starts `overlap` px above the hero's bottom
//
// The old Data Lab call `AppHero(title:, subtitle:, icon:, stats: [AppHeroStat(icon:, value:, label:)])` still works.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_education_app/config/theme/kit_palette.dart' show KitSet;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/display/app_fonts.dart' show AppFonts;

import 'app_area.dart';
import 'app_fold_head.dart'
    show AppFieldPaint, AppCarveClipper, AppCarveAccent, AppEllipseTransform, appBarDepth, appBarJoin, appEdgeSweep;
import 'app_shell_nav.dart' show ShellScope;
import 'app_contrast.dart' show passesContrast;
import 'app_motion_kit.dart';
import 'app_page_bleed.dart' show appBleedBar, appBleedCarve, appBleedGradient;
import 'app_responsive.dart' show Breakpoints;
import 'app_tokens.dart';
import 'stu_home_tokens.dart';

bool _wideOf(BuildContext context) => MediaQuery.sizeOf(context).width >= Breakpoints.mobile;

/// The hero's background: the radial gradient of [set] (default the area scope's) and, with [shapes], the drifting
/// shapes, clipped to [borderRadius].
class AppHeroSurface extends StatelessWidget {
  const AppHeroSurface({
    super.key,
    required this.child,
    this.set,
    this.shapes = true,
    this.scroll,
    this.borderRadius = BorderRadius.zero,
  });

  final Widget child;
  final KitSet? set;
  final bool shapes;
  final ScrollController? scroll;
  final BorderRadiusGeometry borderRadius;

  /// The hero gradient of [set]: the light at the reading start, top. A gradient kit draws the design's
  /// `radial-gradient(120% 160% at 85% -30%, …)` over the hero's own box.
  static RadialGradient gradientOf(BuildContext context, KitSet set) {
    final dir = Directionality.maybeOf(context) == TextDirection.rtl ? 1.0 : -1.0;
    final center = Alignment(dir * 0.7, -1.6);
    if (context.colors.kit.gradient) {
      return RadialGradient(
        center: center,
        radius: 1,
        colors: set.heroStops,
        stops: set.heroStopsAt,
        transform: AppEllipseTransform(center, 1.2, 1.6),
      );
    }
    return RadialGradient(center: center, radius: 1.4, colors: set.heroStops, stops: const [0, .45, 1]);
  }

  @override
  Widget build(BuildContext context) {
    final s = set ?? AppAreaScope.of(context);
    // D-1900: a full-bleed hero is the brand's field — inside the shell (one piece with the sidebar) and on a page
    // pushed over it alike, so a page never changes colour by how it was opened; a rounded hero card keeps its own
    // gradient. v11: under a gradient kit there is no window field: every hero paints its own gradient
    final gradient = context.colors.kit.gradient;
    final field = borderRadius == BorderRadius.zero && !gradient;
    // a full-bleed gradient hero in a card page runs into the gutters beside the card, as wide as the bar above it
    final bleed = borderRadius == BorderRadius.zero && gradient;
    final surface = ClipRRect(
      borderRadius: borderRadius,
      child: Stack(children: [
        if (!bleed)
          Positioned.fill(
            child: field
                ? const AppFieldPaint(child: SizedBox.expand())
                : DecoratedBox(decoration: BoxDecoration(gradient: gradientOf(context, s))),
          ),
        if (shapes) Positioned.fill(child: AppDriftShapes(set: s, scroll: scroll, compact: !_wideOf(context))),
        child,
      ]),
    );
    // every full-bleed hero, also one a page builds by hand (the Games / Quran / Nahw switch, parent, teacher home),
    // tells the bar above it what to wear
    return bleed ? _HeroBarClaim(set: s, child: appBleedGradient(context, gradient: gradientOf(context, s), child: surface)) : surface;
  }
}

/// A page's full-bleed hero as the bar above it needs it: its colour set and its size (the bar continues the hero's
/// gradient and shapes from above the hero's top edge).
@immutable
class AppHeroBarInfo {
  const AppHeroBarInfo({required this.set, required this.height, required this.width});

  final KitSet set;
  final double height, width;

  @override
  bool operator ==(Object other) => other is AppHeroBarInfo && other.set == set && other.height == height && other.width == width;

  @override
  int get hashCode => Object.hash(set, height, width);
}

/// The hero a route shows, as its claims set it: [AppHero] claims its own route; the bar above it — the shell's top
/// bar over a tab's first page, a pushed page's [AppKitPageBar] — listens.
class _HeroBarNote extends ValueNotifier<AppHeroBarInfo?> {
  _HeroBarNote() : super(null);

  Object? owner;
}

final Expando<_HeroBarNote> _heroBars = Expando('appHeroBars');

/// The full-bleed hero on [route] (null = none), for the bar above it (the owner, v11 P5: "the top bar takes the top
/// component's colour when the page has one").
ValueListenable<AppHeroBarInfo?> appHeroBarOf(Route<dynamic> route) => _heroBars[route] ??= _HeroBarNote();

/// The bar over a page whose first block is a full-bleed [AppHero] (the owner, v11 P5): the bar wears the hero's
/// colour so the two read as one block. Under a gradient kit it paints the hero's own gradient as if the hero
/// began right under it at its own height (its bottom row meets the hero's top row); the flat kit paints its
/// piece of the window's field, as the hero does.
class AppHeroBarFill extends StatelessWidget {
  const AppHeroBarFill({super.key, required this.hero, required this.child, this.bleed = false});

  final AppHeroBarInfo hero;
  final Widget child;

  /// The bar sits inside the page's card: in a wide card page it runs into the gutters beside the card, as its hero does.
  final bool bleed;

  @override
  Widget build(BuildContext context) {
    if (!context.colors.kit.gradient) return AppFieldPaint(child: child);
    final gradient = AppHeroSurface.gradientOf(context, hero.set);
    final content = Stack(children: [
      // the hero's shapes start above its top edge: the bar draws that part, so they are whole
      Positioned.fill(
        child: ClipRect(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: hero.width,
              height: 0,
              child: AppDriftShapes(set: hero.set, compact: !_wideOf(context), clip: Clip.none),
            ),
          ),
        ),
      ),
      child,
    ]);
    if (bleed) return appBleedBar(context, gradient: gradient, heroHeight: hero.height, child: content);
    return CustomPaint(painter: _HeroBarPainter(gradient, hero.height), child: content);
  }
}

/// A dark bar pinned inside its page that takes the page's hero colour under a gradient kit ([AppHeroBarFill], as wide
/// as the hero in a wide card page), else the window's field.
class AppHeroBarFollow extends StatelessWidget {
  const AppHeroBarFollow({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final route = context.colors.kit.gradient ? ModalRoute.of(context) : null;
    if (route == null) return AppFieldPaint(child: child);
    return ValueListenableBuilder<AppHeroBarInfo?>(
      valueListenable: appHeroBarOf(route),
      builder: (context, hero, _) => hero == null ? AppFieldPaint(child: child) : AppHeroBarFill(hero: hero, bleed: true, child: child),
    );
  }
}

class _HeroBarPainter extends CustomPainter {
  _HeroBarPainter(this.gradient, this.heroHeight);

  final Gradient gradient;
  final double heroHeight;

  @override
  void paint(Canvas canvas, Size size) {
    final hero = Rect.fromLTWH(0, size.height, size.width, math.max(heroHeight, 1));
    canvas.drawRect(Offset.zero & size, Paint()..shader = gradient.createShader(hero));
  }

  @override
  bool shouldRepaint(_HeroBarPainter old) => old.gradient != gradient || old.heroHeight != heroHeight;
}

/// Tells the route this full-bleed hero is on (and how tall it is), so the bar above it wears the hero's colour
/// ([AppHeroBarFill]); a hero outside a route claims nothing.
class _HeroBarClaim extends StatefulWidget {
  const _HeroBarClaim({required this.set, required this.child});

  final KitSet set;
  final Widget child;

  @override
  State<_HeroBarClaim> createState() => _HeroBarClaimState();
}

class _HeroBarClaimState extends State<_HeroBarClaim> {
  _HeroBarNote? _note;
  Size _size = Size.zero;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    final note = route == null ? null : appHeroBarOf(route) as _HeroBarNote;
    if (identical(note, _note)) return;
    _release();
    _note = note;
    _claimSoon();
  }

  @override
  void didUpdateWidget(_HeroBarClaim old) {
    super.didUpdateWidget(old);
    if (old.set != widget.set) _claimSoon();
  }

  void _sized(Size s) {
    if (s == _size) return;
    _size = s;
    _claimSoon();
  }

  void _claimSoon() {
    if (_note == null || _size.height <= 0) return;
    // the bars listening are being built in this frame: they hear it right after it
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final note = _note;
      if (!mounted || note == null) return;
      note.owner = this;
      note.value = AppHeroBarInfo(set: widget.set, height: _size.height, width: _size.width);
    });
  }

  void _release() {
    final note = _note;
    if (note == null) return;
    // the tree is locked while this state is disposed: the bar hears it right after the frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!identical(note.owner, this)) return; // a newer hero claimed the route meanwhile
      note.owner = null;
      note.value = null;
    });
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _SizeProbe(onSize: _sized, child: widget.child);
}

/// Reports its child's laid-out size whenever it changes.
class _SizeProbe extends SingleChildRenderObjectWidget {
  const _SizeProbe({required this.onSize, super.child});

  final ValueChanged<Size> onSize;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSizeProbe(onSize);

  @override
  void updateRenderObject(BuildContext context, _RenderSizeProbe renderObject) => renderObject.onSize = onSize;
}

class _RenderSizeProbe extends RenderProxyBox {
  _RenderSizeProbe(this.onSize);

  ValueChanged<Size> onSize;

  @override
  void performLayout() {
    super.performLayout();
    onSize(size);
  }
}

/// A full-bleed page head's carved bottom (D-1900): [child] (an [AppHeroSurface] or any band painting the field) is
/// clipped by the S edge, the gold line runs along it and, beside a sidebar, the edge turns down into the sidebar
/// with a rounded corner. The edge cuts into the head's own bottom: add [roomOf] to the content's bottom padding so
/// nothing is clipped. Rounded hero CARDS do not use it. Under a gradient kit (v11) the head's edge is straight:
/// [child] is returned as it is and [roomOf], [depthOf] and [joinOf] are 0.
///
///   AppCarvedHead(child: AppHeroSurface(child: Padding(padding: EdgeInsets.only(bottom: gap + AppCarvedHead.roomOf(context)), ...)))
class AppCarvedHead extends StatelessWidget {
  const AppCarvedHead({super.key, required this.child, this.wide, this.join, this.depth, this.joinSize});

  final Widget child;

  /// Default: the window is at least [Breakpoints.mobile] wide.
  final bool? wide;

  /// Default: the rounded corner into the sidebar while a sidebar is beside the page ([joinOf]).
  final bool? join;

  /// A bar-like head's own depth / corner (the org page head: [AppHeroMetrics.carveBarWide] and
  /// [AppHeroMetrics.carveJoinBar]); default: the hero's ([depthOf], [joinOf]).
  final double? depth, joinSize;

  /// How deep the S reaches.
  static double depthOf(BuildContext context, {bool? wide}) => context.colors.kit.gradient
      ? 0
      : appEdgeSweep
          ? appBarDepth(wide: wide ?? _wideOf(context))
          : (wide ?? _wideOf(context)) ? AppHeroMetrics.carveHeroWide : AppHeroMetrics.carveHeroPhone;

  /// The corner into the sidebar: only while the shell draws one beside the page.
  static double joinOf(BuildContext context) {
    if (context.colors.kit.gradient) return 0;
    final shell = ShellScope.maybeOf(context);
    return shell != null && shell.sideChrome > 0 && !shell.fullScreen
        ? (appEdgeSweep ? appBarJoin : AppHeroMetrics.carveJoin)
        : 0.0;
  }

  /// The room the carve takes off the head's bottom.
  static double roomOf(BuildContext context, {bool? wide, bool? join}) =>
      depthOf(context, wide: wide) + ((join ?? true) ? joinOf(context) : 0.0);

  @override
  Widget build(BuildContext context) {
    if (context.colors.kit.gradient) return child;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final depth = this.depth ?? depthOf(context, wide: wide);
    final j = (join ?? true) && joinOf(context) > 0 ? (joinSize ?? joinOf(context)) : 0.0;
    return CustomPaint(
      foregroundPainter: AppCarveAccent(
        depth: depth,
        join: j,
        rtl: rtl,
        phase: 0,
        ink: context.colors.kit.warmOnDark,
        opacity: 1,
        travel: 0.5,
      ),
      // on a wide card page the head runs edge to edge: the room paints the gutters beside it (D-1900 v8)
      child: appBleedCarve(context, depth: depth, join: j, rtl: rtl, child: child) ??
          ClipPath(clipper: AppCarveClipper(depth: depth, join: j, rtl: rtl), child: child),
    );
  }
}

/// What a hero figure's change means: good, bad, or only information.
enum AppHeroDelta { up, down, neutral }

/// One figure on a hero: a glass tile, the value rolls in (AppOdometer), the label under it.
class AppHeroStat extends StatelessWidget {
  const AppHeroStat({super.key, this.icon, required this.value, required this.label, this.delta, this.deltaTone, this.onTap, this.chip = false});

  final IconData? icon;

  /// The glyph in its own glass box before the figure and the label (Stu2Analysis `.an-st`), instead of a small icon
  /// beside the figure.
  final bool chip;
  final String value, label;

  /// A signed, already formatted change ("+3"), in [deltaTone].
  final String? delta;

  /// The change's colour (SupFinance `.su-delta`): up = the light ok tone, down = the light error tone, neutral = the
  /// muted on-hero ink. Null: down for a text that starts with a minus, else up. Pass it when a fall is good news.
  final AppHeroDelta? deltaTone;

  /// The tone in use.
  AppHeroDelta get deltaToneUsed => deltaTone ?? (_minus.hasMatch(delta ?? '') ? AppHeroDelta.down : AppHeroDelta.up);

  /// A leading minus, after any direction marks.
  static final RegExp _minus = RegExp('^[\\u200E\\u200F\\u061C\\u2066-\\u2069\\s]*[-\\u2212]');
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wide = _wideOf(context);
    final radius = BorderRadius.circular(AppRadius.tile);
    if (chip && icon != null && wide) {
      final boxed = Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm, horizontal: AppSpace.sm),
        decoration: BoxDecoration(
          color: c.heroGlass,
          borderRadius: radius,
          border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
        ),
        child: Row(children: [
          Container(
            width: AppDashSize.glyph - AppSpace.xxs,
            height: AppDashSize.glyph - AppSpace.xxs,
            decoration: BoxDecoration(color: c.heroGlass, borderRadius: BorderRadius.circular(AppRadius.glyph)),
            child: Icon(icon, size: AppIconSize.md, color: c.onHeroMuted),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: AppOdometer(value,
                    memoryKey: 'herostat:$label', style: AppType.statFigure(context, wide: wide).copyWith(color: c.onHero)),
              ),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
            ]),
          ),
        ]),
      );
      if (onTap == null) return Semantics(container: true, child: boxed);
      return Material(type: MaterialType.transparency, child: InkWell(borderRadius: radius, onTap: onTap, child: boxed));
    }
    final tile = Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm, horizontal: AppSpace.sm),
      decoration: BoxDecoration(
        color: c.heroGlass,
        borderRadius: radius,
        border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          if (icon != null) ...[
            Icon(icon, size: AppIconSize.sm, color: c.onHeroMuted),
            const SizedBox(width: AppSpace.xxs),
          ],
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: AppOdometer(value,
                  memoryKey: 'herostat:$label', style: AppType.statFigure(context, wide: wide).copyWith(color: c.onHero)),
            ),
          ),
        ]),
        const SizedBox(height: AppSpace.xxs),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
        // the change sits on its own line under the label, so a long delta never squeezes the figure (320 px, 1.3)
        if (delta != null && delta!.isNotEmpty)
          Text(delta!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.meta(context)
                  .copyWith(
                      color: switch (deltaToneUsed) {
                        AppHeroDelta.up => Color.lerp(c.kit.ok.color, c.onHero, .35),
                        AppHeroDelta.down => Color.lerp(c.kit.error.color, c.onHero, .6),
                        AppHeroDelta.neutral => c.onHeroMuted,
                      },
                      fontWeight: FontWeight.w700)),
      ]),
    );
    if (onTap == null) return Semantics(container: true, child: tile);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(borderRadius: radius, onTap: onTap, child: tile),
    );
  }
}

/// Tells a hero laid out by [AppHeroOverlap] how far the body rides up over it.
class _OverlapInfo extends InheritedWidget {
  const _OverlapInfo({required this.overlap, required super.child});

  final double overlap;

  @override
  bool updateShouldNotify(_OverlapInfo old) => old.overlap != overlap;
}

/// The page's hero band (see the file header).
class AppHero extends StatelessWidget {
  const AppHero({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.stats = const [],
    this.kicker,
    this.kickerPill = false,
    this.squiggle,
    this.leading,
    this.leadingWide,
    this.leadingBox,
    this.aboveTitle,
    this.belowTitle,
    this.titleTag,
    this.actions = const [],
    this.trailing,
    this.headAction,
    this.bottom,
    this.set,
    this.statsOnPhone,
    this.overlap = true,
    this.wipe = true,
    this.scroll,
    this.surface = true,
  });

  final String title;
  final String? subtitle;

  /// Drawn only when [leading] is null and the page is wide.
  final IconData? icon;
  final List<AppHeroStat> stats;

  /// The small line above the title ("Good morning, Faisal").
  final String? kicker;

  /// The kicker drawn as a glass pill (an exam or course name above a result title) instead of the bare line.
  final bool kickerPill;

  /// ONE word of [title]; that word gets the squiggle (M7). Not found in the title: ignored.
  final String? squiggle;

  /// An avatar or a book cover before the text.
  final Widget? leading;

  /// A larger [leading] box on wide screens (the profile's 96 px avatar); null = [leadingSize].
  final double? leadingWide;

  /// The [leading] box when it is not the square [leadingSize] (a mascot: Stu2Games `.gm-owl`).
  final Size? leadingBox;

  /// In the text column beside [leading]: a block over the title (a speech bubble) and one under it (pills).
  final Widget? aboveTitle, belowTitle;

  /// At most 2 buttons under the text.
  final List<Widget> actions;

  /// Wide only: a block on the end side (a countdown, an activity card).
  final Widget? trailing;

  /// A small control at the end of the title row (an icon button, a menu), on phones and wide pages alike; it sits
  /// after the text column, before the wide glyph. Keep it compact (one [AppTouch.min] square or a small chip).
  final Widget? headAction;

  /// A small tag right after the title (a role); it drops under a title that fills the line.
  final Widget? titleTag;

  /// Under everything, full width, still on the gradient (a search pill, a notice).
  final Widget? bottom;

  /// Default: the area scope's set.
  final KitSet? set;

  /// Default: false under an area scope (student), true otherwise.
  final bool? statsOnPhone;

  /// Adds the bottom room the body rides up over (inside [AppHeroOverlap]).
  final bool overlap;

  /// M6 on first show (student areas only).
  final bool wipe;

  /// For the shapes' parallax.
  final ScrollController? scroll;

  /// False: the content only, on a surface someone else paints (AppFoldHead's one container, D-1900).
  final bool surface;

  /// The leading box: 56 on phones, 72 from 700 px.
  static double leadingSize(bool wide) => wide ? AppDashSize.avatar : AppDashSize.avatarSm;

  /// The kicker's ink on [set]: the gold line only where it reads at 4.5:1 on every stop of the hero (the green
  /// heroes, teacher); on a light stop (sun, lime, sky, the gold heroes, …) it is the on-hero ink instead.
  static Color kickerInk(BuildContext context, KitSet set) {
    final c = context.colors;
    // v11 (the design's #FFD9A8): under a gradient kit the greeting is the warm ink always, a 20 px display line
    // (large text, 3:1) -- the exemption is recorded in docs/DECISIONS.md
    if (c.kit.gradient) return c.kit.warmOnDark;
    return passesContrast(c.kit.warmOnDark, set.heroStops) ? c.kit.warmOnDark : c.onHero;
  }

  /// [style] on the font's own line height (CSS `line-height: normal`): the design's greeting sets none, and Aref
  /// Ruqaa's line is taller than the kicker's 1.3. A browser takes Ruqaa's Windows ascent + descent (1221 + 439 of
  /// 1000), which Flutter's natural height leaves out.
  static const _ruqaa = AppFonts.ruqaaFamily, _ruqaaNormal = 1.66;

  static TextStyle _naturalHeight(TextStyle style, Color color) => TextStyle(
        height: style.fontFamily == _ruqaa ? _ruqaaNormal : null,
        fontFamily: style.fontFamily,
        fontFamilyFallback: style.fontFamilyFallback,
        fontSize: style.fontSize,
        fontWeight: style.fontWeight,
        fontStyle: style.fontStyle,
        letterSpacing: style.letterSpacing,
        color: color,
      );

  /// [squiggleInk]: the kit's squiggle accent ([KitColors.decoB], v11; it was the kicker's ink, D-1910).
  Widget _title(BuildContext context, TextStyle style, Color squiggleInk) {
    final word = squiggle?.trim();
    final at = word == null || word.isEmpty ? -1 : title.indexOf(word);
    final text = at < 0
        ? Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: style)
        : Text.rich(
            TextSpan(children: [
              if (at > 0) TextSpan(text: title.substring(0, at)),
              WidgetSpan(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                child: AppSquiggle(color: squiggleInk, child: Text(word!, style: style)),
              ),
              if (at + word.length < title.length) TextSpan(text: title.substring(at + word.length)),
            ]),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: style,
          );
    return Semantics(header: true, label: title, child: ExcludeSemantics(child: text));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = set ?? AppAreaScope.of(context);
    final wide = _wideOf(context);
    final playful = AppAreaScope.playful(context);
    final ride = overlap ? context.dependOnInheritedWidgetOfExactType<_OverlapInfo>()?.overlap : null;
    // D-1900: the carved S edge (and, beside a sidebar, the rounded corner into it) under the content
    final carve = surface ? AppCarvedHead.roomOf(context) : 0.0;
    final bottomPad = (ride != null ? AppHeroMetrics.padBottom(ride) : (wide ? AppSpace.lg : AppSpace.md)) + carve;
    // a student area's hero takes the design's measures (StuHome .k-hero: 28 28 96 / 14 16 72)
    final stu = wide ? StuHome.heroPadWide : StuHome.heroPadPhone;
    final EdgeInsetsGeometry pad = playful
        ? stu.copyWith(bottom: (ride != null ? stu.bottom : bottomPad - carve) + carve)
        : EdgeInsetsDirectional.fromSTEB(
            wide ? AppSpace.lg : AppSpace.md,
            wide ? AppHeroMetrics.padTopWide : AppHeroMetrics.padTopPhone,
            wide ? AppSpace.lg : AppSpace.md,
            bottomPad,
          );

    var titleStyle = (wide ? AppType.display(context) : AppType.headline(context)).copyWith(color: c.onHero);
    if (playful) {
      // the design's size, weight and line height on the heading face
      final t = wide ? StuHomeType.heroTitleWide(context) : StuHomeType.heroTitlePhone(context);
      titleStyle = titleStyle.copyWith(fontSize: t.fontSize, fontWeight: t.fontWeight, height: t.height);
    }
    final sub = subtitle;
    final textCol = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      if (aboveTitle != null) ...[aboveTitle!, const SizedBox(height: AppSpace.xs)],
      if (kicker != null && kicker!.isNotEmpty) ...[
        if (kickerPill)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
            decoration: BoxDecoration(color: c.heroGlass, borderRadius: BorderRadius.circular(AppRadius.pill)),
            child: Text(kicker!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w600)),
          )
        else
          Text(kicker!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: playful ? _naturalHeight(AppType.kicker(context), kickerInk(context, s))
                  : AppType.kicker(context).copyWith(color: kickerInk(context, s))),
        SizedBox(height: kickerPill ? AppSpace.xs : (playful ? StuHome.heroGreetGap : AppSpace.xxs)),
      ],
      if (titleTag == null)
        _title(context, titleStyle, c.kit.decoB)
      else
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [_title(context, titleStyle, c.kit.decoB), titleTag!]),
      if (sub != null && sub.isNotEmpty) ...[
        SizedBox(height: playful ? StuHome.heroSubGap : AppSpace.xs),
        Text(sub,
            maxLines: !wide && playful ? 1 : 2,
            overflow: TextOverflow.ellipsis,
            style: playful
                ? StuHomeType.heroSub(context).copyWith(color: c.onHero.withValues(alpha: .8))
                : AppType.body(context).copyWith(color: c.onHeroMuted)),
      ],
      if (belowTitle != null) ...[const SizedBox(height: AppSpace.xs), belowTitle!],
    ]);

    final lead = leading;
    final glyph = lead == null && wide && icon != null
        ? ExcludeSemantics(
            child: Container(
              width: AppDashSize.avatarSm,
              height: AppDashSize.avatarSm,
              decoration: BoxDecoration(
                color: c.heroGlass,
                borderRadius: BorderRadius.circular(AppRadius.tile),
                border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
              ),
              child: Icon(icon, color: c.onHero, size: AppIconSize.lg),
            ),
          )
        : null;

    Widget head = Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      if (lead != null) ...[
        if (leadingBox != null)
          SizedBox.fromSize(size: leadingBox, child: lead)
        else
          SizedBox.square(dimension: wide ? (leadingWide ?? leadingSize(wide)) : leadingSize(wide), child: lead),
        SizedBox(width: wide ? AppSpace.md : AppSpace.sm),
      ],
      Expanded(child: textCol),
      if (headAction != null) ...[SizedBox(width: wide ? AppSpace.md : AppSpace.xs), headAction!],
      if (glyph != null) ...[const SizedBox(width: AppSpace.md), glyph],
    ]);

    final showStats = stats.isNotEmpty && (wide || (statsOnPhone ?? !playful));
    final children = <Widget>[head];
    if (showStats && wide) {
      children
        ..add(const SizedBox(height: AppSpace.md))
        ..add(_Stats(stats: stats.take(4).toList(), wide: wide));
    }
    if (actions.isNotEmpty) {
      final a = actions.take(2).toList();
      children.add(const SizedBox(height: AppSpace.md));
      children.add(wide
          ? Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: a)
          // one action keeps its own width at the start (`.k-hero .k-btn`); two stack full width
          : a.length == 1
              ? Align(alignment: AlignmentDirectional.centerStart, child: a.single)
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var i = 0; i < a.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.xs), a[i]],
                ]));
    }

    // on a phone what the page is for comes first, the figures after it (`.k-hero` in one column)
    if (showStats && !wide) {
      children
        ..add(const SizedBox(height: AppSpace.md))
        ..add(_Stats(stats: stats.take(4).toList(), wide: wide));
    }

    Widget body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: children);
    if (wide && trailing != null) {
      final main = body;
      body = LayoutBuilder(
        // a student hero sets the block on the text's bottom line (StuHome .sh-hero-row: align-items flex-end)
        builder: (context, box) => Row(crossAxisAlignment: playful ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
          Expanded(child: main),
          SizedBox(width: playful ? StuHome.countFromText : AppSpace.lg),
          ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth * .4), child: trailing),
        ]),
      );
    }
    if (bottom != null) {
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        body,
        SizedBox(height: playful ? StuHome.statTopGap : AppSpace.md),
        bottom!,
      ]);
    }

    final content = Padding(padding: pad, child: DefaultTextStyle.merge(style: TextStyle(color: c.onHero), child: body));
    Widget hero = content;
    // inside the shell the surface is the window's green field (AppHeroSurface)
    if (surface) {
      // a tab's first page: the shell's top bar above wears this hero's colour (one block, the owner's v11 P5)
      hero = AppCarvedHead(child: AppHeroSurface(set: s, scroll: scroll, child: content));
    }
    if (wipe) hero = AppWipe(group: 'hero', child: hero);
    return hero;
  }
}

/// The figures: one row, or two across; the tiles of a row are as tall as the tallest (one with a delta line).
class _Stats extends StatelessWidget {
  const _Stats({required this.stats, required this.wide});

  final List<AppHeroStat> stats;
  final bool wide;

  static const double _oneRowMin = 340; // v7: a 390 phone (358 inside) shows four across, as the reference heroes do

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final oneRow = wide || (stats.length == 4 && box.maxWidth >= _oneRowMin) || stats.length == 1;
        if (oneRow) {
          return IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < stats.length; i++) ...[
                if (i > 0) const SizedBox(width: AppSpace.xs),
                Expanded(child: stats[i]),
              ],
            ]),
          );
        }
        final rows = (stats.length / 2).ceil();
        return Column(mainAxisSize: MainAxisSize.min, children: [
          for (var r = 0; r < rows; r++) ...[
            if (r > 0) const SizedBox(height: AppSpace.xs),
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: stats[r * 2]),
                const SizedBox(width: AppSpace.xs),
                Expanded(child: r * 2 + 1 < stats.length ? stats[r * 2 + 1] : const SizedBox.shrink()),
              ]),
            ),
          ],
        ]);
      });
}

/// Lays [hero] out, then [body] starting [overlap] px above the hero's bottom edge. Both stay inside its bounds, so
/// a tap on the overlapped part of the first card reaches it. A two-child RenderBox, not a Transform.
class AppHeroOverlap extends StatelessWidget {
  const AppHeroOverlap({super.key, required this.hero, required this.body, this.overlap});

  final Widget hero;
  final Widget body;

  /// Default: [AppHeroMetrics.overlapWide] from 700 px; below it [AppHeroMetrics.overlapStudentPhone] under an area
  /// scope, else [AppHeroMetrics.overlapPhone].
  final double? overlap;

  static double defaultOverlap(BuildContext context) {
    if (_wideOf(context)) return AppHeroMetrics.overlapWide;
    return AppAreaScope.playful(context) ? AppHeroMetrics.overlapStudentPhone : AppHeroMetrics.overlapPhone;
  }

  @override
  Widget build(BuildContext context) {
    final o = overlap ?? defaultOverlap(context);
    return _OverlapLayout(overlap: o, children: [_OverlapInfo(overlap: o, child: hero), body]);
  }
}

class _OverlapLayout extends MultiChildRenderObjectWidget {
  const _OverlapLayout({required this.overlap, required super.children});

  final double overlap;

  @override
  RenderAppHeroOverlap createRenderObject(BuildContext context) => RenderAppHeroOverlap(overlap: overlap);

  @override
  void updateRenderObject(BuildContext context, RenderAppHeroOverlap renderObject) => renderObject.overlap = overlap;
}

class _OverlapParentData extends ContainerBoxParentData<RenderBox> {}

/// The render box of [AppHeroOverlap]: child 0 is the hero, child 1 the body.
class RenderAppHeroOverlap extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _OverlapParentData>, RenderBoxContainerDefaultsMixin<RenderBox, _OverlapParentData> {
  RenderAppHeroOverlap({required double overlap}) : _overlap = overlap;

  double _overlap;
  double get overlap => _overlap;
  set overlap(double v) {
    if (v == _overlap) return;
    _overlap = v;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _OverlapParentData) child.parentData = _OverlapParentData();
  }

  RenderBox? get _hero => firstChild;
  RenderBox? get _body => _hero == null ? null : childAfter(_hero!);

  Size _layout(BoxConstraints constraints, {required bool dry}) {
    final w = constraints.maxWidth.isFinite ? constraints.maxWidth : constraints.minWidth;
    final childC = BoxConstraints(minWidth: w, maxWidth: w);
    final hero = _hero, body = _body;
    final hs = hero == null ? Size.zero : (dry ? hero.getDryLayout(childC) : (hero..layout(childC, parentUsesSize: true)).size);
    final top = math.max(0.0, hs.height - _overlap);
    final bs = body == null ? Size.zero : (dry ? body.getDryLayout(childC) : (body..layout(childC, parentUsesSize: true)).size);
    if (!dry) {
      if (hero != null) (hero.parentData! as _OverlapParentData).offset = Offset.zero;
      if (body != null) (body.parentData! as _OverlapParentData).offset = Offset(0, top);
    }
    return constraints.constrain(Size(w, math.max(hs.height, top + bs.height)));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => _layout(constraints, dry: true);

  @override
  void performLayout() => size = _layout(constraints, dry: false);

  @override
  double computeMinIntrinsicWidth(double height) =>
      math.max(_hero?.getMinIntrinsicWidth(height) ?? 0, _body?.getMinIntrinsicWidth(height) ?? 0);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      math.max(_hero?.getMaxIntrinsicWidth(height) ?? 0, _body?.getMaxIntrinsicWidth(height) ?? 0);

  double _h(double width, double Function(RenderBox, double) f) {
    final hh = _hero == null ? 0.0 : f(_hero!, width);
    final bh = _body == null ? 0.0 : f(_body!, width);
    return math.max(hh, math.max(0.0, hh - _overlap) + bh);
  }

  @override
  double computeMinIntrinsicHeight(double width) => _h(width, (c, w) => c.getMinIntrinsicHeight(w));

  @override
  double computeMaxIntrinsicHeight(double width) => _h(width, (c, w) => c.getMaxIntrinsicHeight(w));

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  // the body (painted last, on top) is hit first
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
