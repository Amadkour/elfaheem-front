// lib/design/app_buttons.dart
//
// The buttons of the design system (KIT_SPEC §5.4, the redesign kit):
//
//   AppButton.primary(label: 'save'.tr, onPressed: save, busy: saving)   the area set's button gradient: the ONE
//                             main action of a screen (one filled button above the fold on a student phone screen)
//   AppButton.hot(...)        the forward button (gold, dark ink): only for the action that moves the student on
//   AppButton.secondary(...)  card fill, the kit line, area ink    AppButton.tonal(...)   area tint, area ink
//   AppButton.ghost(...)      card fill, the kit line, area ink    AppButton.danger(...)  card, the kit error ink and edge
//   AppButton.link(...)       reads as a link: text only, area ink (`.k-link`), 4 px at the sides so it lines up with text
//   AppButton.dangerFilled(...)  the solid danger fill, white label: ONLY the confirm of a destructive question (the
//                             button that opens the question is `danger`)
//   AppButton.success(...)   the green fill, white label: accept a request, confirm a transfer (Tea1Home `.tr-acc`)
//   AppButton.onHero(...)    glass on a coloured hero, the on-hero ink (`.k-btn.light`)
//   `glyph` / `trailingGlyph` draw a kit line icon (KitLineIcon) instead of `icon` / `trailingIcon`
//   AppIconButton(icon: Icons.edit, tooltip: 'edit'.tr, onPressed: …, badge: 3)
//   AppSplitButton(label:, icon:, onPressed:, items: [AppSplitItem(...)])   one filled pill with its other ways in a
//                             menu behind the arrow INSIDE it; with one item or none it is a plain primary button
//   AppButtonRow(primary: …, secondary: [...])   the primary at the END in both directions, wraps at 320 px
//
// Geometry: sizes sm / md / lg are 38 / 48 / 56 high (sm keeps a 48 high hit area; lg is a phone's hero action),
// a full pill (AppRadius.pill), 22 px horizontal padding (16 on sm), the label at 15 · 700 (13.5 on sm), icon 20.
// A press squashes (AppJelly, M9) on primary / hot / tonal / secondary, scales on ghost / danger; under a mouse a
// filled button rises 2 px. Keyboard focus draws a crisp 2 px ring in the kit partner OUTSIDE the button. busy (or
// an onPressed that returns a Future, until it completes: D-1937) draws a spinner over the label, which stays laid
// out, so the button never changes width; taps are ignored. A disabled
// filled button is a flat neutral well with muted ink; the unfilled variants fade to 45 %. The label is one line.
// Colour: every variant reads the nearest AppAreaScope (a student area or a role accent; none = home): primary the
// set's button gradient and `btnFg` on `AppShadow.button`; hot the kit's hot gradient and `hotFg`. `accent` is the
// old name of `hot`.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../config/theme/theme_config_provider.dart';
import 'app_badges.dart';
import 'app_charts.dart' show appInk;
import 'app_contrast.dart' show ensureContrast;
import 'app_area.dart';
import 'app_async.dart';
import 'app_gradients.dart' show AppBrandLayer, AppGradientIcon;
import 'app_motion_kit.dart';
import 'kit_line_icons.dart' show KitLineIcon;
import 'app_tokens.dart';
import 'chrome_button.dart' show ChromeGhost;

enum AppButtonVariant {
  primary,
  secondary,
  tonal,
  ghost,

  /// Text only (`.k-link`): "take it all off", "show all".
  link,
  danger,

  /// The confirm button of a destructive question (Tea1Courses / Tea1Home delete dialogs): the solid danger fill.
  dangerFilled,

  /// Go live / join a live class (D-1910 QA): the kit's live orange, white label.
  live,

  /// Accept / confirm (Tea1Home `.tr-acc`): the kit's green, white label.
  success,

  /// A quiet action on a coloured hero (`.k-btn.light`): glass, the on-hero ink.
  onHero,
  @Deprecated('Use AppButtonVariant.hot')
  accent,
  hot,
}

enum AppButtonSize { sm, md, lg }

/// `.k-btn`: 22 px at each end (16 on sm).
const double _padX = 22;

/// `.k-btn`'s `linear-gradient(120deg, a, b, a)`: a bright start, the second stop in the middle, back to the first.
LinearGradient _threeStop(Color a, Color b) =>
    LinearGradient(begin: const Alignment(-1, -0.6), end: const Alignment(1, 0.6), colors: [a, b, a]);

double _heightOf(AppButtonSize s) => switch (s) {
      AppButtonSize.sm => 38,
      AppButtonSize.md => AppTouch.min,
      AppButtonSize.lg => AppTouch.primary,
    };

/// The focus ring every control in the kit draws OUTSIDE itself on keyboard focus: a 2 px gap in the surface colour,
/// then a 2 px line in [ring] (crisp — no blur). Painted as box shadows so it costs no layout and works on any shape.
List<BoxShadow> appFocusRing(BuildContext context, {Color? ring, Color? gap}) {
  final c = context.colors;
  return [
    BoxShadow(color: ring ?? ensureContrast(c.primary, [c.background, c.cardBg], min: 3), spreadRadius: AppBorder.focus * 2),
    BoxShadow(color: gap ?? c.background, spreadRadius: AppBorder.focus),
  ];
}

/// True while focus came from the keyboard (a tap must not light a ring).
bool appKeyboardFocus() => FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

class AppButton extends StatefulWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.glyph,
    this.trailingIcon,
    this.trailingGlyph,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.md,
    this.busy = false,
    this.expand = false,
    this.tooltip,
    this.dangerOutline = false,
  });

  const AppButton.primary({
    Key? key,
    required String label,
    required AppAsyncCallback? onPressed,
    IconData? icon,
    String? glyph,
    IconData? trailingIcon,
    AppButtonSize size = AppButtonSize.md,
    bool busy = false,
    bool expand = false,
    String? tooltip,
  }) : this(
            key: key,
            label: label,
            onPressed: onPressed,
            icon: icon,
            glyph: glyph,
            trailingIcon: trailingIcon,
            size: size,
            busy: busy,
            expand: expand,
            tooltip: tooltip);

  /// The forward button (KIT_SPEC §5.4, P4): the kit's gold hot gradient with the deep ink, only for the action that
  /// moves the student forward. Same parameters as [AppButton.primary].
  const AppButton.hot({
    Key? key,
    required String label,
    required AppAsyncCallback? onPressed,
    IconData? icon,
    String? glyph,
    IconData? trailingIcon,
    AppButtonSize size = AppButtonSize.md,
    bool busy = false,
    bool expand = false,
    String? tooltip,
  }) : this(
            key: key,
            label: label,
            onPressed: onPressed,
            icon: icon,
            glyph: glyph,
            trailingIcon: trailingIcon,
            variant: AppButtonVariant.hot,
            size: size,
            busy: busy,
            expand: expand,
            tooltip: tooltip);

  /// The old name of [AppButton.hot]; draws exactly like it.
  @Deprecated('Use AppButton.hot')
  const AppButton.accent({
    Key? key,
    required String label,
    required AppAsyncCallback? onPressed,
    IconData? icon,
    String? glyph,
    IconData? trailingIcon,
    AppButtonSize size = AppButtonSize.md,
    bool busy = false,
    bool expand = false,
    String? tooltip,
  }) : this(
            key: key,
            label: label,
            onPressed: onPressed,
            icon: icon,
            glyph: glyph,
            trailingIcon: trailingIcon,
            // ignore: deprecated_member_use_from_same_package
            variant: AppButtonVariant.accent,
            size: size,
            busy: busy,
            expand: expand,
            tooltip: tooltip);

  const AppButton.secondary({
    Key? key,
    required String label,
    required AppAsyncCallback? onPressed,
    IconData? icon,
    String? glyph,
    IconData? trailingIcon,
    AppButtonSize size = AppButtonSize.md,
    bool busy = false,
    bool expand = false,
    String? tooltip,
  }) : this(
            key: key,
            label: label,
            onPressed: onPressed,
            icon: icon,
            glyph: glyph,
            trailingIcon: trailingIcon,
            variant: AppButtonVariant.secondary,
            size: size,
            busy: busy,
            expand: expand,
            tooltip: tooltip);

  const AppButton.tonal({
    Key? key,
    required String label,
    required AppAsyncCallback? onPressed,
    IconData? icon,
    String? glyph,
    IconData? trailingIcon,
    AppButtonSize size = AppButtonSize.md,
    bool busy = false,
    bool expand = false,
    String? tooltip,
  }) : this(
            key: key,
            label: label,
            onPressed: onPressed,
            icon: icon,
            glyph: glyph,
            trailingIcon: trailingIcon,
            variant: AppButtonVariant.tonal,
            size: size,
            busy: busy,
            expand: expand,
            tooltip: tooltip);

  const AppButton.ghost({
    Key? key,
    required String label,
    required AppAsyncCallback? onPressed,
    IconData? icon,
    String? glyph,
    IconData? trailingIcon,
    AppButtonSize size = AppButtonSize.md,
    bool busy = false,
    bool expand = false,
    String? tooltip,
  }) : this(
            key: key,
            label: label,
            onPressed: onPressed,
            icon: icon,
            glyph: glyph,
            trailingIcon: trailingIcon,
            variant: AppButtonVariant.ghost,
            size: size,
            busy: busy,
            expand: expand,
            tooltip: tooltip);

  const AppButton.link({
    Key? key,
    required String label,
    required AppAsyncCallback? onPressed,
    IconData? icon,
    String? glyph,
    IconData? trailingIcon,
    AppButtonSize size = AppButtonSize.md,
    bool busy = false,
    bool expand = false,
    String? tooltip,
  }) : this(
            key: key,
            label: label,
            onPressed: onPressed,
            icon: icon,
            glyph: glyph,
            trailingIcon: trailingIcon,
            variant: AppButtonVariant.link,
            size: size,
            busy: busy,
            expand: expand,
            tooltip: tooltip);

  const AppButton.danger({
    Key? key,
    required String label,
    required AppAsyncCallback? onPressed,
    IconData? icon,
    String? glyph,
    IconData? trailingIcon,
    AppButtonSize size = AppButtonSize.md,
    bool busy = false,
    bool expand = false,
    String? tooltip,
    bool dangerOutline = false,
  }) : this(
            key: key,
            label: label,
            onPressed: onPressed,
            icon: icon,
            glyph: glyph,
            trailingIcon: trailingIcon,
            variant: AppButtonVariant.danger,
            size: size,
            busy: busy,
            expand: expand,
            tooltip: tooltip,
            dangerOutline: dangerOutline);

  /// The destructive confirm: the solid danger fill with a white label. Same parameters as [AppButton.primary].
  const AppButton.dangerFilled({
    Key? key,
    required String label,
    required AppAsyncCallback? onPressed,
    IconData? icon,
    String? glyph,
    IconData? trailingIcon,
    AppButtonSize size = AppButtonSize.md,
    bool busy = false,
    bool expand = false,
    String? tooltip,
  }) : this(
            key: key,
            label: label,
            onPressed: onPressed,
            icon: icon,
            glyph: glyph,
            trailingIcon: trailingIcon,
            variant: AppButtonVariant.dangerFilled,
            size: size,
            busy: busy,
            expand: expand,
            tooltip: tooltip);

  /// Go live / join a live class: the live orange fill (D-1910 QA), scales like danger.
  const AppButton.live({
    Key? key,
    required String label,
    required AppAsyncCallback? onPressed,
    IconData? icon,
    String? glyph,
    IconData? trailingIcon,
    AppButtonSize size = AppButtonSize.md,
    bool busy = false,
    bool expand = false,
    String? tooltip,
  }) : this(
            key: key,
            label: label,
            onPressed: onPressed,
            icon: icon,
            glyph: glyph,
            trailingIcon: trailingIcon,
            variant: AppButtonVariant.live,
            size: size,
            busy: busy,
            expand: expand,
            tooltip: tooltip);

  /// Accept a request, confirm a transfer: the green fill with a white label.
  const AppButton.success({
    Key? key,
    required String label,
    required AppAsyncCallback? onPressed,
    IconData? icon,
    String? glyph,
    IconData? trailingIcon,
    AppButtonSize size = AppButtonSize.md,
    bool busy = false,
    bool expand = false,
    String? tooltip,
  }) : this(
            key: key,
            label: label,
            onPressed: onPressed,
            icon: icon,
            glyph: glyph,
            trailingIcon: trailingIcon,
            variant: AppButtonVariant.success,
            size: size,
            busy: busy,
            expand: expand,
            tooltip: tooltip);

  /// A quiet action on a coloured hero: glass with the on-hero ink.
  const AppButton.onHero({
    Key? key,
    required String label,
    required AppAsyncCallback? onPressed,
    IconData? icon,
    String? glyph,
    IconData? trailingIcon,
    AppButtonSize size = AppButtonSize.md,
    bool busy = false,
    bool expand = false,
    String? tooltip,
  }) : this(
            key: key,
            label: label,
            onPressed: onPressed,
            icon: icon,
            glyph: glyph,
            trailingIcon: trailingIcon,
            variant: AppButtonVariant.onHero,
            size: size,
            busy: busy,
            expand: expand,
            tooltip: tooltip);

  final String label;

  /// A returned Future makes the button busy (spinner, taps ignored) until it completes (D-1937).
  final AppAsyncCallback? onPressed;
  final IconData? icon;

  /// A kit line glyph before the label instead of [icon] (`kitLineGlyphs`: 'whatsapp').
  final String? glyph;
  final IconData? trailingIcon;

  /// A kit line glyph after the label instead of [trailingIcon].
  final String? trailingGlyph;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final bool busy;
  final bool expand;
  final String? tooltip;

  /// danger only: paper with a danger hairline and danger ink instead of the solid fill.
  final bool dangerOutline;

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> with AppAsyncGuardMixin {
  bool _pressed = false;
  bool _hover = false;
  bool _focus = false;

  /// The caller's busy or a running onPressed Future (D-1937).
  bool get _busy => widget.busy || guardBusy;

  bool get _enabled => widget.onPressed != null && !_busy;

  void _tap() {
    final f = runGuarded(widget.onPressed);
    if (f != null) unawaited(f);
  }

  AppButtonVariant get _variant =>
      // ignore: deprecated_member_use_from_same_package
      widget.variant == AppButtonVariant.accent ? AppButtonVariant.hot : widget.variant;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final set = AppAreaScope.of(context);
    final v = _variant;
    final filled = v == AppButtonVariant.primary ||
        v == AppButtonVariant.dangerFilled ||
        v == AppButtonVariant.live ||
        v == AppButtonVariant.success ||
        v == AppButtonVariant.hot;
    final h = _heightOf(widget.size);
    final sm = widget.size == AppButtonSize.sm;
    final busy = _busy;
    final disabled = widget.onPressed == null && !busy;
    final lit = _enabled && (_pressed || _hover);
    final down = _enabled && _pressed;
    final hover = _hover && _enabled;
    final error = kit.error;

    Color ink = switch (v) {
      AppButtonVariant.primary => set.btnFg,
      AppButtonVariant.danger => error.ink,
      AppButtonVariant.dangerFilled || AppButtonVariant.live => c.onHero,
      AppButtonVariant.success || AppButtonVariant.onHero => c.onHero,
      AppButtonVariant.secondary || AppButtonVariant.tonal || AppButtonVariant.ghost || AppButtonVariant.link => set.ink,
      _ => kit.hotFg,
    };
    if (disabled && filled) ink = c.textMedium;

    Color? fill;
    Gradient? gradient;
    List<BoxShadow>? shadow;
    BoxBorder? border;
    switch (v) {
      case AppButtonVariant.primary:
        // K1 (R2): the area set's 3-stop gradient `btn_a -> btn_b -> btn_a` at 120 deg (kit.css `.k-btn`); the orange
        // forward fill is the `hot` variant only
        gradient = _threeStop(set.btnA, set.btnB);
        shadow = down ? null : AppShadow.button(context, set.btnB);
      case AppButtonVariant.danger:
        // K1: the design's danger is white with a danger-ink label (`dangerOutline` is kept for callers)
        fill = lit ? error.tint : c.cardBg;
        border = Border.all(color: Color.lerp(error.tint, error.color, .25)!, width: AppBorder.strong);
      case AppButtonVariant.dangerFilled:
        final base = ensureContrast(c.dangerBase, [c.onHero]);
        fill = down
            ? Color.lerp(base, c.kit.deep, 0.22)
            : hover
                ? Color.lerp(base, c.kit.deep, 0.1)
                : base;
        shadow = down ? null : AppShadow.button(context, base);
      case AppButtonVariant.live:
        fill = down
            ? Color.lerp(c.liveBase, c.textDark, 0.22)
            : hover
                ? Color.lerp(c.liveBase, c.textDark, 0.1)
                : c.liveBase;
      case AppButtonVariant.success:
        // the green deepened until the white label reads on it (AA), lifted toward its own lighter end
        final green = ensureContrast(kit.ok.color, [c.onHero]);
        fill = down ? Color.lerp(green, kit.deep, 0.22) : hover ? Color.lerp(green, kit.deep, 0.1) : green;
        shadow = down ? null : AppShadow.button(context, green);
      case AppButtonVariant.onHero:
        fill = lit ? Color.alphaBlend(c.heroGlass, c.heroGlass) : c.heroGlass;
        border = Border.all(color: c.heroGlassBorder, width: AppBorder.strong);
      case AppButtonVariant.secondary:
        fill = down ? Color.lerp(c.cardBg, set.tint, 0.6) : lit ? Color.lerp(c.cardBg, set.tint, 0.3) : c.cardBg;
        border = Border.all(color: lit ? Color.lerp(kit.line, set.ink, 0.3)! : kit.line, width: AppBorder.strong);
      case AppButtonVariant.tonal:
        fill = down ? Color.lerp(set.tint, set.a, 0.14) : lit ? Color.lerp(set.tint, set.a, 0.06) : set.tint;
      case AppButtonVariant.ghost:
        // K1: `.k-btn.ghost` = white, 1.5 line, the area ink
        fill = down ? Color.lerp(c.cardBg, set.tint, 0.6) : lit ? Color.lerp(c.cardBg, set.tint, 0.3) : c.cardBg;
        border = Border.all(color: lit ? Color.lerp(kit.line, set.ink, 0.3)! : kit.line, width: AppBorder.strong);
      case AppButtonVariant.link:
        fill = down ? set.tint : lit ? set.tint.withValues(alpha: .5) : set.tint.withValues(alpha: 0);
      default: // hot (and its old name, accent)
        gradient = _threeStop(kit.hotA, kit.hotB);
        shadow = down ? null : AppShadow.button(context, kit.hotB);
    }
    if (disabled && filled) {
      // a flat neutral well: the brand colour is never washed out (an unreadable half-transparent fill)
      fill = c.inputBg;
      gradient = null;
      shadow = null;
      border = Border.all(color: c.divider, width: AppBorder.hairline);
    }

    final style = AppType.row(context).copyWith(
      color: ink,
      fontWeight: FontWeight.w700,
      fontSize: v == AppButtonVariant.link ? 13.5 : sm ? 13 : 15,
      height: 1.2,
    );
    final radius = BorderRadius.circular(AppRadius.pill);
    final motion = AppMotion.of(context);

    final spinner = AppBusySpinner(color: ink);

    Widget content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.glyph != null) ...[
          KitLineIcon(widget.glyph!, size: AppIconSize.md, color: ink),
          const SizedBox(width: AppSpace.xs),
        ] else if (widget.icon != null) ...[
          Icon(widget.icon, size: AppIconSize.md, color: ink),
          const SizedBox(width: AppSpace.xs),
        ],
        Flexible(child: Text(widget.label, maxLines: 1, overflow: TextOverflow.ellipsis, softWrap: false, style: style)),
        if (widget.trailingGlyph != null) ...[
          const SizedBox(width: AppSpace.xs),
          KitLineIcon(widget.trailingGlyph!, size: AppIconSize.md, color: ink),
        ] else if (widget.trailingIcon != null) ...[
          const SizedBox(width: AppSpace.xs),
          Icon(widget.trailingIcon, size: AppIconSize.md, color: ink),
        ],
      ],
    );
    if (widget.expand) {
      content = Row(mainAxisAlignment: MainAxisAlignment.center, children: [Flexible(child: content)]);
    }

    // busy: the label keeps its place (invisible) under the spinner, so the width never jumps
    final body = Stack(alignment: Alignment.center, children: [
      AnimatedOpacity(opacity: busy ? 0 : 1, duration: motion.fast, curve: AppEase.out, child: content),
      if (busy) spinner,
    ]);

    final focusRing = _focus && _enabled && appKeyboardFocus()
        ? appFocusRing(context, ring: v == AppButtonVariant.danger || v == AppButtonVariant.dangerFilled ? error.color : v == AppButtonVariant.onHero ? c.onHero : kit.partner)
        : null;
    final rise = filled && hover && !down && !motion.off;
    final visual = AnimatedContainer(
      duration: motion.fast,
      curve: AppEase.out,
      height: h,
      transform: Matrix4.translationValues(0, rise ? -AppBorder.focus : 0, 0),
      decoration: BoxDecoration(
        color: gradient == null ? fill : null,
        gradient: gradient,
        borderRadius: radius,
        border: border,
        boxShadow: focusRing ?? shadow,
      ),
      padding: EdgeInsetsDirectional.symmetric(horizontal: v == AppButtonVariant.link ? AppSpace.xxs : sm ? AppSpace.md : _padX),
      child: body,
    );

    final Widget pressed = AppJelly(enabled: _enabled, wide: widget.expand, child: visual);

    Widget out = InkWell(
      onTap: _enabled ? _tap : null,
      onHighlightChanged: (v) => setState(() => _pressed = v),
      onHover: (v) => setState(() => _hover = v),
      onFocusChange: (v) => setState(() => _focus = v),
      borderRadius: radius,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      focusColor: Colors.transparent,
      mouseCursor: _enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.min, minWidth: AppTouch.min),
        child: Center(widthFactor: widget.expand ? null : 1, child: pressed),
      ),
    );

    out = Opacity(opacity: disabled && !filled ? 0.45 : 1, child: Material(type: MaterialType.transparency, child: out));
    out = Semantics(
      button: true,
      enabled: _enabled,
      label: widget.label,
      value: busy ? appBusyText() : null,
      liveRegion: busy ? true : null,
      excludeSemantics: true,
      onTap: _enabled ? _tap : null,
      child: out,
    );
    if (widget.tooltip != null) out = Tooltip(message: widget.tooltip!, child: out);
    return widget.expand ? SizedBox(width: double.infinity, child: out) : out;
  }
}

enum AppIconButtonVariant { standard, tonal, filled }

/// An icon-only button in a 48 px hit area. Standard is the kit's round button (KIT_SPEC §5.4: a 42 px circle on the
/// card with a `kit.line` edge); [onHero] draws it 38 px on the hero glass with the on-hero ink (the phone top bar);
/// tonal (a 40 px square on the primary tint) and filled (on the brand fill) are unchanged. [tooltip] is required: it
/// is the tooltip and the screen reader label.
class AppIconButton extends StatefulWidget {
  const AppIconButton({
    super.key,
    this.icon,
    this.glyph,
    required this.tooltip,
    required this.onPressed,
    this.variant = AppIconButtonVariant.standard,
    this.badge = 0,
    this.busy = false,
    this.onHero = false,
    this.danger = false,
  }) : assert(icon != null || glyph != null);

  final IconData? icon;

  /// A kit line glyph (KitLineIcon) instead of [icon].
  final String? glyph;
  final String tooltip;
  final AppAsyncCallback? onPressed;
  final AppIconButtonVariant variant;

  /// On a hero / the phone top bar: 38 px glass with the on-hero ink (standard variant only).
  final bool onHero;

  /// Delete / remove: the kit error ink and edge on the same round button (standard variant, not on a hero).
  final bool danger;

  /// The visual size of the round standard button on a hero (in its 48 px hit area).
  static const double heroSize = 38;

  /// A count drawn on the top-end corner (0 = none).
  final int badge;

  /// ORed with a running onPressed Future (a returned Future = busy by itself, D-1937).
  final bool busy;

  @override
  State<AppIconButton> createState() => _AppIconButtonState();
}

class _AppIconButtonState extends State<AppIconButton> with AppAsyncGuardMixin {
  bool _hover = false;
  bool _focus = false;
  bool _pressed = false;

  void _tap() {
    final f = runGuarded(widget.onPressed);
    if (f != null) unawaited(f);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final busy = widget.busy || guardBusy;
    final enabled = widget.onPressed != null && !busy;
    final filled = widget.variant == AppIconButtonVariant.filled;
    final tonal = widget.variant == AppIconButtonVariant.tonal;
    final lit = enabled && (_hover || _pressed);
    final round = !filled && !tonal;
    // a light page bar (the gradient kit's wide bar without a hero) takes the plain button: white on white reads nothing
    final hero = round && widget.onHero && !(c.kit.gradient && ChromeGhost.of(context));
    final danger = round && !hero && widget.danger;
    final error = c.kit.error;
    final ink = filled || hero
        ? c.onHero
        : danger
        ? error.ink
        : tonal
            ? ensureContrast(appInk(context, c.primary), [Color.alphaBlend(c.primaryTint, c.cardBg)])
            : lit
                ? c.textDark
                : c.textMedium;
    // D-649: filled wears the brand gradient, tonal (a primary action's icon chip) a subtle tint gradient at rest
    final Gradient? gradient = filled && enabled
        ? null
        : tonal && !lit
            ? AppBrandLayer.iconTint(context)
            : null;
    final Color? fill = filled
        ? c.primary
        : tonal
            ? (lit ? Color.lerp(c.primaryTint, c.primary, 0.08) : c.primaryTint)
            : hero
                ? (lit ? Color.alphaBlend(c.heroGlass, c.heroGlass) : c.heroGlass)
                : danger
                    ? (lit ? error.tint : c.cardBg)
                    : (lit ? Color.alphaBlend(c.kit.well, c.cardBg) : c.cardBg);
    final motion = AppMotion.of(context);
    final side = hero ? AppIconButton.heroSize : round ? AppDashSize.glyph : AppTouch.min - AppSpace.xs;
    final visual = AnimatedContainer(
      duration: motion.fast,
      curve: AppEase.out,
      width: side,
      height: side,
      alignment: Alignment.center,
      // D-650 r2: filled wears the brand fill, its cream end past the centred glyph
      decoration: filled && enabled
          ? AppBrandLayer.buttonFill(
              context,
              hover: lit && !_pressed,
              pressed: _pressed,
              content: AppIconSize.lg,
              borderRadius: AppRadius.chipAll,
              boxShadow: _focus && appKeyboardFocus() ? appFocusRing(context) : null,
            )
          : BoxDecoration(
              color: gradient == null ? fill : null,
              gradient: gradient,
              shape: round ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: round ? null : AppRadius.chipAll,
              border: round
                  ? Border.all(
                      color: hero ? c.heroGlassBorder : danger ? Color.lerp(error.tint, error.color, .25)! : c.kit.line,
                      width: AppBorder.strong)
                  : null,
              boxShadow: _focus && enabled && appKeyboardFocus() ? appFocusRing(context, ring: danger ? error.color : null) : null,
            ),
      child: busy
          ? AppBusySpinner(color: ink)
          // D-650: a tonal (primary action) chip's glyph wears the green → gold family at rest
          : widget.glyph != null
              ? KitLineIcon(widget.glyph!, size: round ? AppIconSize.md : AppIconSize.lg, color: ink)
          : tonal && enabled && !lit
              ? AppGradientIcon(widget.icon!, size: AppIconSize.lg, on: [for (final b in [c.cardBg, c.background]) Color.alphaBlend(c.primaryTint, b)])
              : Icon(widget.icon, size: round ? AppIconSize.md : AppIconSize.lg, color: ink),
    );
    Widget out = SizedBox(
      width: AppTouch.min,
      height: AppTouch.min,
      child: InkWell(
        onTap: enabled ? _tap : null,
        onHighlightChanged: (v) => setState(() => _pressed = v),
        onHover: (v) => setState(() => _hover = v),
        onFocusChange: (v) => setState(() => _focus = v),
        borderRadius: AppRadius.controlAll,
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        focusColor: Colors.transparent,
        mouseCursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: Center(
          child: AppPressScale(
            scale: 0.94,
            enabled: enabled,
            child: widget.badge > 0 ? AppCountBadge(count: widget.badge, child: visual) : visual,
          ),
        ),
      ),
    );
    out = Opacity(
        opacity: widget.onPressed == null && !busy ? 0.45 : 1,
        child: Material(type: MaterialType.transparency, child: out));
    return Tooltip(
      message: widget.tooltip,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: widget.badge > 0 ? '${widget.tooltip}, ${appCountText(widget.badge)}' : widget.tooltip,
        value: busy ? appBusyText() : null,
        liveRegion: busy ? true : null,
        excludeSemantics: true,
        onTap: enabled ? _tap : null,
        child: out,
      ),
    );
  }
}

/// A primary action with its secondary ones. The primary sits at the END in both directions (secondaries first in
/// the children order, which is start-to-end). Wraps onto more lines when the width runs out, so 320 px never overflows.
class AppButtonRow extends StatelessWidget {
  const AppButtonRow({super.key, required this.primary, this.secondary = const []});

  final Widget primary;
  final List<Widget> secondary;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.end,
      runAlignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpace.sm,
      runSpacing: AppSpace.xs,
      children: [...secondary, primary],
    );
  }
}

/// One entry of an [AppSplitButton]'s menu.
class AppSplitItem {
  const AppSplitItem({required this.icon, required this.label, required this.onTap, this.itemKey});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// On the entry's label (tests).
  final Key? itemKey;
}

/// The primary button with its other ways inside it (W32): ONE stadium in the area set's button gradient, the label
/// zone running [onPressed], a hairline, and the arrow zone (a full touch target) opening [items]. The two zones are
/// two controls to a keyboard and a screen reader. With one item or none there is nothing to choose: a plain
/// [AppButton.primary].
class AppSplitButton extends StatelessWidget {
  const AppSplitButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.items,
    this.icon,
    this.mainKey,
    this.menuKey,
    this.menuTooltip,
  });

  final String label;
  final IconData? icon;
  final VoidCallback onPressed;
  final List<AppSplitItem> items;

  /// On the label zone and on the arrow zone (tests).
  final Key? mainKey, menuKey;

  /// The arrow's name for a mouse and a screen reader.
  final String? menuTooltip;

  @override
  Widget build(BuildContext context) {
    if (items.length < 2) return AppButton.primary(key: mainKey, label: label, icon: icon, onPressed: onPressed);
    final set = AppAreaScope.of(context);
    final ink = set.btnFg;
    const pill = Radius.circular(AppRadius.pill);
    final dir = Directionality.of(context);
    final start = const BorderRadiusDirectional.horizontal(start: pill).resolve(dir);
    final end = const BorderRadiusDirectional.horizontal(end: pill).resolve(dir);
    final over = WidgetStateProperty.resolveWith<Color?>((s) => s.contains(WidgetState.pressed)
        ? ink.withValues(alpha: .18)
        : s.contains(WidgetState.focused)
            ? ink.withValues(alpha: .24)
            : s.contains(WidgetState.hovered)
                ? ink.withValues(alpha: .10)
                : null);
    final style = AppType.row(context).copyWith(color: ink, fontWeight: FontWeight.w700, fontSize: 15, height: 1.2);
    return Container(
      constraints: const BoxConstraints(minHeight: AppTouch.min),
      decoration: BoxDecoration(
        gradient: _threeStop(set.btnA, set.btnB),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        boxShadow: AppShadow.button(context, set.btnB),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: SizedBox(
          height: AppTouch.min,
          child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Flexible(
              child: Semantics(
                button: true,
                child: InkWell(
                  key: mainKey,
                  onTap: onPressed,
                  borderRadius: start,
                  overlayColor: over,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(start: AppSpace.ml, end: AppSpace.md),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (icon != null) ...[Icon(icon, size: AppIconSize.md, color: ink), const SizedBox(width: AppSpace.xs)],
                      Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, softWrap: false, style: style)),
                    ]),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
              child: SizedBox(width: AppBorder.hairline, child: ColoredBox(color: ink.withValues(alpha: .38))),
            ),
            Theme(
              data: Theme.of(context).copyWith(splashFactory: NoSplash.splashFactory),
              child: PopupMenuButton<int>(
                key: menuKey,
                tooltip: menuTooltip,
                position: PopupMenuPosition.under,
                shape: RoundedRectangleBorder(borderRadius: AppRadius.cardAll),
                borderRadius: end,
                onSelected: (i) => items[i].onTap(),
                itemBuilder: (_) => [
                  for (final (i, it) in items.indexed)
                    PopupMenuItem(
                      value: i,
                      child: Row(children: [
                        Icon(it.icon, size: AppIconSize.md),
                        const SizedBox(width: AppSpace.sm),
                        Flexible(child: Text(it.label, key: it.itemKey)),
                      ]),
                    ),
                ],
                child: SizedBox(
                  width: AppTouch.min,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(end: AppSpace.xxs),
                    child: Icon(Icons.expand_more_rounded, color: ink, size: AppIconSize.lg),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
