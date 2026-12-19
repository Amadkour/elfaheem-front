// lib/design/app_tabs.dart
//
// Tabs of the design system (D-612).
//
//   AppTabs(items: [AppTabItem('Open', count: 3), AppTabItem('Done')], index: i, onChanged: (v) => setState(() => i = v))
//   AppUnderlineTabs(...)   the lighter variant for sections of a page (same API)
//
// AppTabs is the kit's segmented pill (KIT_SPEC §5.5): a track in `kit.track`, a 4 px inset and gap, and a card-coloured
// pill with a soft shadow that slides to the chosen tab with a small overshoot (AppMorphPill, M13); labels 13.5 · 700 (kit.css `.k-seg`: pad 4, 38 high pills, radius 19 inside a 22 track),
// the chosen one in textDark. AppUnderlineTabs draws the labels in ink with a 2 px rule in the area set's ink under
// the chosen one. When the tabs do not fit, the strip scrolls
// horizontally and keeps the selected tab in view; with `expand` the tabs share the width when they fit. On web /
// desktop the arrow keys move the selection (the arrow that points "forward" follows the text direction) and the
// strip shows the focus ring. Each tab is a selected / unselected button for screen readers.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/theme/theme_config_provider.dart';
import '../core/app_digits.dart';
import 'app_area.dart';
import 'app_badges.dart';
import 'app_gradients.dart' show AppGradients;
import 'app_motion_kit.dart' show AppMorphPill;
import 'app_tokens.dart';
import 'kit_line_icons.dart' show KitLineIcon;

class AppTabItem {
  const AppTabItem(this.label, {this.icon, this.count, this.glyph, this.dimmed = false});

  /// Not useful yet: still opens, its label only lighter (the exam workspace: التصحيح before the exam ends).
  final bool dimmed;

  /// A kit line glyph (KitLineIcon) instead of [icon].
  final String? glyph;

  final String label;
  final IconData? icon;
  final int? count;
}

class AppTabs extends StatelessWidget {
  const AppTabs(
      {super.key, required this.items, required this.index, required this.onChanged, this.expand = false, this.hug = false, this.narrow = false, this.coralCount = false, this.onHero = false});

  /// On a coloured hero: a glass track, on-hero labels, the chosen pill in the card colour.
  final bool onHero;

  /// The count bubbles are the coral live badge (Stu1Comm inbox) instead of the area tint.
  final bool coralCount;

  final List<AppTabItem> items;
  final int index;
  final ValueChanged<int> onChanged;
  final bool expand;

  /// The track as wide as its pills (at the start) instead of the full width: a small period switch in a card's
  /// header ([AppSectionCard.tabs]). Only while the pills fit; a strip that scrolls keeps the full width.
  final bool hug;

  /// On a wide row the track keeps a strip's width ([AppWidth.strip]) at the start instead of the full width (a page's
  /// two or three tabs under a wide hero); on a phone it fills the row as before.
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final strip = _TabStrip(items: items, index: index, onChanged: onChanged, expand: expand, underline: false, hug: hug, coralCount: coralCount, onHero: onHero);
    if (!narrow) return strip;
    return LayoutBuilder(builder: (context, box) {
      // four tabs or more get a chip's width more, so none hides behind the scroll
      final width = items.length > 3 ? AppWidth.strip + AppWidth.chip : AppWidth.strip;
      if (box.maxWidth <= width) return strip;
      return Align(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: 1,
        heightFactor: 1,
        child: SizedBox(width: width, child: strip),
      );
    });
  }
}

class AppUnderlineTabs extends StatelessWidget {
  const AppUnderlineTabs({super.key, required this.items, required this.index, required this.onChanged, this.expand = false});

  final List<AppTabItem> items;
  final int index;
  final ValueChanged<int> onChanged;
  final bool expand;

  @override
  Widget build(BuildContext context) =>
      _TabStrip(items: items, index: index, onChanged: onChanged, expand: expand, underline: true);
}

class _TabStrip extends StatefulWidget {
  const _TabStrip({
    required this.items,
    required this.index,
    required this.onChanged,
    required this.expand,
    required this.underline,
    this.hug = false,
    this.coralCount = false,
    this.onHero = false,
  });

  final List<AppTabItem> items;
  final int index;
  final ValueChanged<int> onChanged;
  final bool expand;
  final bool underline;
  final bool hug;
  final bool coralCount;
  final bool onHero;

  @override
  State<_TabStrip> createState() => _TabStripState();
}

class _TabStripState extends State<_TabStrip> {
  late List<GlobalKey> _keys = List.generate(widget.items.length, (_) => GlobalKey());

  @override
  void didUpdateWidget(_TabStrip old) {
    super.didUpdateWidget(old);
    if (_keys.length != widget.items.length) _keys = List.generate(widget.items.length, (_) => GlobalKey());
    if (old.index != widget.index) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || widget.index >= _keys.length) return;
        final ctx = _keys[widget.index].currentContext;
        final box = ctx?.findRenderObject();
        // the strip's own scroll only: Scrollable.ensureVisible would also move the page the tabs sit on
        final strip = ctx == null ? null : Scrollable.maybeOf(ctx);
        if (box != null && strip != null && strip.position.axis == Axis.horizontal) {
          strip.position.ensureVisible(box, duration: AppMotion.of(context).base, curve: AppMotion.curve, alignment: 0.5);
        }
      });
    }
  }

  static const double _gap = AppSpace.xs;

  /// A line glyph beside its label (`.k-seg button svg`).
  static const double _glyph = AppIconSize.sm, _glyphGap = AppSpace.xxs;

  /// The gap between two pills.
  static const double _pillGap = AppSpace.xxs;

  /// The pill track's inset around the pills.
  static const double _trackPad = AppSpace.xxs;

  /// The ink rule under the chosen underline tab.
  static const double _rule = 2;

  /// The smallest count bubble (a round one-digit pill).
  static const double _bubble = AppIconSize.md;

  /// `.k-seg button`: the chosen pill is 38 high inside the 4 px inset.
  static const double _pillH = 38;

  /// The strip's height: the pill track's 38 + 2 x 4, the underline tabs' 48 target.
  double get _stripH => widget.underline ? AppTouch.min : _pillH + 2 * _trackPad;

  TextStyle _style(BuildContext context) => AppType.label(context).copyWith(fontWeight: FontWeight.w700, fontSize: 13.5, height: 1.2);

  double _textWidth(BuildContext context, String text, TextStyle style) {
    final p = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    return p.width.ceilToDouble() + 1;
  }

  double _countWidth(BuildContext context, int n) {
    final s = AppType.overline(context);
    return (_textWidth(context, appCountText(n), s) + AppSpace.xs + 2).clamp(_bubble, double.infinity);
  }

  double _natural(BuildContext context, AppTabItem it, TextStyle style) {
    var w = AppSpace.sm * 2 + _textWidth(context, appCountLabel(it.label), style);
    if (it.glyph != null) w += _glyph + _glyphGap;
    if (it.glyph == null && it.icon != null) w += AppIconSize.md + _gap;
    if (it.count != null) w += _gap + _countWidth(context, it.count!);
    return w < AppTouch.min ? AppTouch.min : w;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    int? next;
    if (e.logicalKey == LogicalKeyboardKey.arrowRight) {
      next = widget.index + (rtl ? -1 : 1);
    } else if (e.logicalKey == LogicalKeyboardKey.arrowLeft) {
      next = widget.index + (rtl ? 1 : -1);
    } else if (e.logicalKey == LogicalKeyboardKey.home) {
      next = 0;
    } else if (e.logicalKey == LogicalKeyboardKey.end) {
      next = widget.items.length - 1;
    }
    if (next == null) return KeyEventResult.ignored;
    if (next < 0 || next >= widget.items.length) return KeyEventResult.handled;
    widget.onChanged(next);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final items = widget.items;
    if (items.isEmpty) return const SizedBox.shrink();
    if (_keys.length != items.length) _keys = List.generate(items.length, (_) => GlobalKey());
    final style = _style(context);
    final underline = widget.underline;
    final pad = underline ? 0.0 : _trackPad;
    final index = widget.index.clamp(0, items.length - 1);
    final motion = AppMotion.of(context);
    final set = AppAreaScope.of(context);
    // D-1935: on the brand's own tabs the chosen tab's icon, count and rule wear the orange accent
    final spark = c.kit.sparkFor(set);
    final gap = underline ? 0.0 : _pillGap;

    return LayoutBuilder(builder: (context, box) {
      final widths = [for (final it in items) _natural(context, it, style)];
      final gaps = gap * (items.length - 1);
      final total = widths.fold<double>(0, (a, b) => a + b) + gaps;
      final avail = box.hasBoundedWidth ? box.maxWidth - pad * 2 - (underline ? 0 : 2 * AppBorder.hairline) : total;
      if (widget.expand && total < avail) {
        final each = (avail - gaps) / items.length;
        for (var i = 0; i < widths.length; i++) {
          widths[i] = each > widths[i] ? each : widths[i];
        }
      }
      final offsets = <double>[];
      var acc = 0.0;
      for (final w in widths) {
        offsets.add(acc);
        acc += w + gap;
      }
      final contentW = acc - gap;

      Widget tab(int i) {
        final it = items[i];
        final sel = i == index;
        final ink = widget.onHero
            ? (sel ? set.ink : c.onHero)
            : sel
                ? c.textDark
                : it.dimmed
                    ? Color.lerp(c.textLight, c.background, 0.4)!
                    : c.textMedium;
        final ts = style.copyWith(color: ink);
        // the segment pill is 38 high inside the 4 px inset (46 strip), but its target stays 48: the box is laid out
        // 48 high and may overhang the strip by a pixel on each side
        return SizedBox(
          width: widths[i],
          height: _stripH,
          child: OverflowBox(
            minHeight: AppTouch.min,
            maxHeight: AppTouch.min,
            child: Semantics(
          button: true,
          selected: sel,
          label: it.count == null ? appCountLabel(it.label) : '${it.label}, ${appDigits('${it.count}')}',
          excludeSemantics: true,
          onTap: () => widget.onChanged(i),
          child: SizedBox(
            key: _keys[i],
            width: widths[i],
            height: AppTouch.min,
            child: InkWell(
              onTap: () => widget.onChanged(i),
              borderRadius: BorderRadius.circular(underline ? AppRadius.chip : AppRadius.pill),
              splashFactory: NoSplash.splashFactory,
              mouseCursor: SystemMouseCursors.click,
              child: Center(
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (it.glyph != null) ...[
                    KitLineIcon(it.glyph!, size: _glyph, color: ink),
                    const SizedBox(width: _glyphGap),
                  ] else if (it.icon != null) ...[
                    Icon(it.icon!, size: AppIconSize.md, color: sel ? (spark?.ink ?? set.ink) : ink),
                    const SizedBox(width: _gap),
                  ],
                  // Flexible: on a split strip (three tabs at 316 px) a label that is a hair too wide ellipsizes
                  // instead of overflowing the tab
                  Flexible(child: Text(appCountLabel(it.label), maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: ts)),
                  if (it.count != null) ...[
                    const SizedBox(width: _gap),
                    AnimatedContainer(
                      duration: motion.base,
                      constraints: const BoxConstraints(minWidth: _bubble, minHeight: _bubble),
                      // no `alignment`: it would make the bubble fill the tab's whole height
                      padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpace.xxs + 1, vertical: 2),
                      decoration: BoxDecoration(
                        color: widget.coralCount ? context.colors.live : (sel && spark != null ? spark.tint : set.tint),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(appCountText(it.count!),
                          maxLines: 1,
                          textAlign: TextAlign.center,
                          style: AppType.overline(context)
                              .copyWith(color: widget.coralCount ? context.colors.onHero : (sel && spark != null ? spark.ink : set.ink), letterSpacing: 0)),
                    ),
                  ],
                ]),
              ),
            ),
          ),
            ),
          ),
        );
      }

      final row = Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0 && gap > 0) SizedBox(width: gap),
          tab(i),
        ],
      ]);
      final strip = SizedBox(
        width: contentW,
        height: _stripH,
        child: underline
            ? Stack(children: [
                AnimatedPositionedDirectional(
                  duration: motion.base,
                  curve: AppMotion.curve,
                  start: offsets[index],
                  width: widths[index],
                  bottom: 0,
                  height: _rule,
                  child: ExcludeSemantics(
                    child: DecoratedBox(
                        key: const ValueKey('app.tabs.rule'),
                        decoration: BoxDecoration(
                            // the petrol -> orange rule from the reading start (D-1935); else the set's ink
                            color: spark == null ? set.ink : null,
                            gradient: spark == null ? null : AppGradients.spark(context),
                            borderRadius: BorderRadius.circular(_rule / 2))),
                  ),
                ),
                row,
              ])
            // the kit's sliding pill (M13): the card colour with a soft shadow, behind the row of labels
            : AppMorphPill(
                count: items.length,
                index: index,
                widths: widths,
                gap: gap,
                inset: const EdgeInsets.symmetric(vertical: _trackPad),
                color: c.cardBg,
                shadow: AppShadow.pill(context),
                child: row,
              ),
      );

      final fits = contentW <= avail + 0.5;
      final hug = widget.hug && fits && !widget.expand;
      final body = hug
          ? strip
          : fits
              ? Align(alignment: AlignmentDirectional.centerStart, child: strip)
              : SingleChildScrollView(scrollDirection: Axis.horizontal, child: strip);

      final track = Focus(
        onKeyEvent: _onKey,
        child: Builder(builder: (context) {
          final focused = Focus.of(context).hasFocus;
          final edge = focused
              ? (widget.onHero ? c.onHero : c.kit.partner)
              : underline
                  ? c.kit.line
                  : widget.onHero
                      ? c.heroGlassBorder
                      : c.kit.track;
          final width = focused ? AppBorder.focus : AppBorder.hairline;
          return AnimatedContainer(
            duration: motion.fast,
            // the border sits inside this height: leave room for the focus border so every tab keeps a full
            // 48 px target and the bar does not jump when it takes focus
            height: underline ? AppTouch.min + AppBorder.focus : _stripH + 2 * AppBorder.hairline,
            padding: EdgeInsetsDirectional.symmetric(horizontal: pad),
            decoration: underline
                ? BoxDecoration(border: Border(bottom: BorderSide(color: edge, width: width)))
                : BoxDecoration(
                    color: widget.onHero ? c.heroGlass : c.kit.track,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(color: edge, width: width),
                  ),
            child: body,
          );
        }),
      );
      return hug ? Align(alignment: AlignmentDirectional.centerStart, widthFactor: 1, heightFactor: 1, child: track) : track;
    });
  }
}
