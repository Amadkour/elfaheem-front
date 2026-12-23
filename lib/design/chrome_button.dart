// lib/design/chrome_button.dart
// The one look of the small action buttons in the app's chrome — the desktop / tablet top bar (calendar, assistant,
// bell), the home header (Meet now, calendar, bell on phones) and the page headers: never a loud orange / red fill
// (M7). A button finds out by itself where it sits: inside [ChromeBar] (the forest home hero, a hero band) it is a
// translucent cream plate on it; anywhere else it is a GHOST on the canvas (D-630: seven white boxed chips along a
// top bar were noise) — no plate, no border, the ink icon, a soft ink tint on hover / press and the focus ring.
//
//   ChromeIconButton(icon: Icons.event_rounded, label: 'my_calendar'.tr, onTap: …, badge: 3)
//   ChromePlate(onTap: …, child: Icon(…))     the bare plate (AppBackButton is one with the back arrow)
//   ChromeGhost(child: …)                      the buttons inside draw as GHOSTS: no plate and no hairline until
//                                              hovered / pressed, the count a small dot-sized pill (the desktop top
//                                              bar and the sidebar header, D-631)
//
// Every button is a real button for screen readers and the keyboard (Semantics + focus + Enter / Space), with a
// tooltip, keeps a 48 × 48 target around its round plate, and presses with a little depth (zero under Reduce
// motion).
//
// The redesign (KIT_SPEC §5.4, §6.2): every plate is a circle. On the shell's top bar ([ChromeGhost]) it is the
// reference's `.k-ib`: 42 px, the card colour, the kit's line at 1.5, the text ink. On a hero band ([ChromeBar], the
// phone top bar) it is 38 px of glass with the glass hairline and the on-hero ink. Its count is the kit's live red,
// hanging off the plate's top-end edge.
library;

import 'package:flutter/material.dart';

import '../config/theme/theme_config_provider.dart';
import '../core/app_digits.dart';
import 'app_tokens.dart';
import 'kit_line_icons.dart';

/// Marks its subtree as the shell's top bar (the hero-coloured band): [ChromeIconButton]s inside it draw as glass.
class ChromeBar extends InheritedWidget {
  const ChromeBar({super.key, required super.child, this.large = false});

  /// The wide shell's top bar (D-1900 v3): bigger plates and icons.
  final bool large;

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ChromeBar>() != null;

  /// True inside a [large] bar.
  static bool largeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ChromeBar>()?.large ?? false;

  @override
  bool updateShouldNotify(ChromeBar oldWidget) => false;
}

/// Marks its subtree as a surface whose chrome buttons are ghosts (the shell's paper top bar, D-631).
class ChromeGhost extends InheritedWidget {
  const ChromeGhost({super.key, required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ChromeGhost>() != null;

  @override
  bool updateShouldNotify(ChromeGhost oldWidget) => false;
}

/// The floating chrome card (D-648, the Spike-style shell): the sidebar, the top bar and every pushed page's header
/// are one white rounded card on the canvas — the card surface, the card radius, a whisper of shadow (a hairline in
/// dark mode, where a shadow does not show) and no rule under it. Its own [Material] carries the ink of the buttons
/// inside, and the chrome buttons inside draw as ghosts ([ChromeGhost]).
///
///   ChromeCard(margin: EdgeInsets.all(AppSpace.lg), child: Row(…))
class ChromeCard extends StatelessWidget {
  const ChromeCard({super.key, required this.child, this.margin = EdgeInsets.zero, this.height, this.padding});

  final Widget child;

  /// The inset from the window / the neighbouring chrome (the page gutter).
  final EdgeInsetsGeometry margin;

  /// A fixed height (the shell's top bar); null = the child's.
  final double? height;
  final EdgeInsetsGeometry? padding;

  /// The bar height every floating top bar shares: a touch target with its breathing room.
  static const double barHeight = AppTouch.min + AppSpace.md;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.card);
    Widget body = ChromeGhost(child: child);
    if (padding != null) body = Padding(padding: padding!, child: body);
    if (height != null) body = SizedBox(height: height, child: body);
    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: BoxDecoration(borderRadius: radius, boxShadow: AppElevation.of(context, 1)),
        child: Material(
          color: c.cardBg,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: c.isDark ? BorderSide(color: c.divider, width: AppBorder.hairline) : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: body,
        ),
      ),
    );
  }
}

/// "9+" style count for the small badges.
String chromeBadgeText(int n) => appDigits(n > 99 ? '99+' : '$n');

/// The chip itself: a round plate centred in a 48 × 48 target — the `.k-ib` circle on the shell's top bar
/// ([ChromeGhost]), glass on a hero ([onHero], or inside a [ChromeBar]), a ghost on the bare canvas — with the press
/// depth of the kit and a focus ring. [overlay] (a count) hangs off the plate's top-end edge, outside its clip.
class ChromePlate extends StatefulWidget {
  const ChromePlate(
      {super.key, required this.child, required this.onTap, this.onHero, this.onHighlightChanged, this.overlay});

  final Widget child;
  final VoidCallback? onTap;

  /// Glass on a hero surface; null reads the nearest [ChromeBar].
  final bool? onHero;
  final ValueChanged<bool>? onHighlightChanged;

  /// Drawn over the plate's top-end corner (a count badge); null = none.
  final Widget? overlay;

  /// The ghost's plate inside the target.
  static const double size = AppTouch.min - AppSpace.xs;

  /// The `.k-ib` plate on the shell's top bar.
  static const double barSize = size + AppBorder.focus;

  /// The glass plate on a hero band (the phone top bar).
  static const double heroSize = size - AppBorder.focus;

  /// How far an [overlay] hangs past the plate's top-end edge.
  static const double overlayOut = 3;

  /// The plate's diameter where it sits.
  static double sizeOf(BuildContext context, {required bool onHero}) =>
      onHero ? heroSize : (ChromeGhost.of(context) ? barSize : size);

  /// The plate's surface and ink where it sits (a ghost's plate and border are transparent).
  static ({Color plate, Color border, Color ink}) colorsOf(BuildContext context, {required bool onHero}) {
    final c = context.colors;
    if (onHero) return (plate: c.heroGlass, border: c.heroGlassBorder, ink: c.onHero);
    // the shell's top bar ([ChromeGhost]): the `.k-ib` circle
    if (ChromeGhost.of(context)) return (plate: c.cardBg, border: c.kit.line, ink: c.textDark);
    // off a hero and off the bar every button is a ghost (D-630)
    return (plate: Colors.transparent, border: Colors.transparent, ink: c.textDark);
  }

  /// The colour a count badge is ringed with so it parts from what is under it.
  static Color badgeRing(BuildContext context, {required bool onHero}) =>
      onHero ? context.colors.kit.topBar : (ChromeGhost.of(context) ? context.colors.cardBg : context.colors.background);

  @override
  State<ChromePlate> createState() => _ChromePlateState();
}

class _ChromePlateState extends State<ChromePlate> {
  bool _down = false;
  bool _focused = false;

  void _press(bool down) {
    if (_down != down) setState(() => _down = down);
    widget.onHighlightChanged?.call(down);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final onHero = widget.onHero ?? ChromeBar.of(context);
    final k = ChromePlate.colorsOf(context, onHero: onHero);
    final large = onHero && ChromeBar.largeOf(context);
    final d = large ? AppTouch.min : ChromePlate.sizeOf(context, onHero: onHero);
    final edge = !onHero && ChromeGhost.of(context) ? AppBorder.strong : AppBorder.hairline;
    // hover / press: a soft wash of the ink
    final wash = k.ink.withValues(alpha: c.isDark || onHero ? 0.14 : 0.08);
    final overlay = widget.overlay;
    return SizedBox(
      width: large ? AppTouch.primary : AppTouch.min,
      height: large ? AppTouch.primary : AppTouch.min,
      child: Center(
        child: AnimatedScale(
          scale: _down ? 0.94 : 1,
          duration: AppMotion.of(context).fast,
          curve: AppMotion.curve,
          child: Stack(clipBehavior: Clip.none, children: [
            Material(
              color: k.plate,
              shape: CircleBorder(
                side: _focused
                    ? BorderSide(color: onHero ? k.ink : c.primary, width: AppBorder.focus)
                    : BorderSide(color: k.border, width: edge),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: widget.onTap,
                onHighlightChanged: _press,
                onFocusChange: (f) => setState(() => _focused = f),
                customBorder: const CircleBorder(),
                hoverColor: wash,
                highlightColor: wash,
                splashColor: wash,
                focusColor: wash,
                mouseCursor: widget.onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
                child: SizedBox.square(
                  dimension: d,
                  // a button with nothing to do looks it on purpose: the ink at the disabled emphasis, never a faint
                  // look-alike of an enabled one (a busy button's spinner keeps its own ink)
                  child: IconTheme.merge(
                    data: IconThemeData(color: widget.onTap == null ? k.ink.withValues(alpha: 0.38) : k.ink, size: large ? AppIconSize.lg + AppSpace.xxs : AppIconSize.md),
                    child: Center(child: widget.child),
                  ),
                ),
              ),
            ),
            if (overlay != null)
              // the design's dot hangs 3 px off the plate's physical top-left, in both directions
              if (c.kit.gradient)
                Positioned(top: -ChromePlate.overlayOut, left: -ChromePlate.overlayOut, child: overlay)
              else
                PositionedDirectional(top: -ChromePlate.overlayOut, end: -ChromePlate.overlayOut, child: overlay),
          ]),
        ),
      ),
    );
  }
}

class ChromeIconButton extends StatelessWidget {
  const ChromeIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge = 0,
    this.busy = false,
    this.tone,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  /// A count drawn on the corner (0 = none); it is also read out after the label.
  final int badge;

  /// Shows a small spinner instead of the icon (and ignores taps).
  final bool busy;

  /// The icon's own ink (the refresh button's orange, D-2862); null = the plate's ink.
  final Color? tone;

  /// The kit line glyph the design draws for a top-bar icon (gradient kit only); null keeps the Material icon.
  static String? _glyphOf(ThemeConfigProvider c, IconData icon) {
    if (!c.kit.gradient) return null;
    if (icon == Icons.forum_rounded) return 'chat';
    if (icon == Icons.notifications_rounded) return 'bell';
    if (icon == Icons.auto_awesome_rounded) return 'ai';
    return kitLineGlyphForIcon(icon);
  }

  /// The count's smallest size.
  static const double _badgeMin = AppIconSize.sm + AppBorder.focus;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final onBar = ChromeBar.of(context);
    final k = ChromePlate.colorsOf(context, onHero: onBar);
    final semantic = badge > 0 ? '$label, ${chromeBadgeText(badge)}' : label;
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: semantic,
        child: ChromePlate(
          onHero: onBar,
          onTap: busy ? null : onTap,
          overlay: badge > 0
              ? Container(
                  constraints: BoxConstraints(
                      minWidth: c.kit.gradient ? 18 : _badgeMin, minHeight: c.kit.gradient ? 18 : _badgeMin),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c.kit.gradient ? c.kit.live.color : c.kit.liveFill,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    // ringed with what is under it, so it parts from the plate
                    border: Border.all(color: ChromePlate.badgeRing(context, onHero: onBar), width: AppBorder.focus),
                  ),
                  child: ExcludeSemantics(
                    child: Text(
                      chromeBadgeText(badge),
                      maxLines: 1,
                      style: AppType.overline(context).copyWith(
                          color: c.onHero,
                          fontSize: c.kit.gradient ? 10.5 : null,
                          height: c.kit.gradient ? 1.1 : 1.2,
                          letterSpacing: 0,
                          fontWeight: c.kit.gradient ? FontWeight.w700 : FontWeight.w600),
                    ),
                  ),
                )
              : null,
          child: busy
              ? SizedBox.square(
                  dimension: AppIconSize.sm,
                  child: CircularProgressIndicator(strokeWidth: AppBorder.focus, color: tone ?? k.ink),
                )
              : _glyphOf(c, icon) == null
                  ? Icon(icon, color: onTap == null ? null : tone)
                  // the design draws these three as line icons (kit I map)
                  : Builder(builder: (context) {
                      final t = IconTheme.of(context);
                      return KitLineIcon(_glyphOf(c, icon)!, size: t.size ?? AppIconSize.md, color: (onTap == null ? null : tone) ?? t.color ?? k.ink);
                    }),
        ),
      ),
    );
  }
}
