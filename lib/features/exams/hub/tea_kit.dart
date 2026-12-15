// The pieces the teacher pages of the design repeat (Tea1*/Tea2*.dc.html `t2-*`), over the kit's roles and tokens; plain
// values only:
//
//   TeaHero        kicker, title, line and the actions on ONE row (the primary, then glass ones), four glass figures
//                  under it; a phone keeps the title, the primary and the compact figures
//   TeaGlass       the glass button of a hero
//   TeaSteps       the numbered steps on a hero, joined by short rules
//   TeaSplit       the page's two columns (the side one [side] px wide), one under the other below [from]
//   TeaFigure      the small light figure tile (`.k-stat.light`)
//   TeaOption      a choice card with its check disc (`.t2-opt`)
//   TeaKv          label · value over a dashed rule (`.t2-kv`)
//   TeaNote        a tinted note with its glyph (`.t2-note`)
//   TeaRow         a list row: tinted glyph or avatar, the text, an end widget, a hairline under it (`.t2-li`)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;

final RegExp _latin = RegExp('[A-Za-z]');

/// [s] in the person's digits; a text with Latin letters (a code, a file name, "Excel 2019") keeps its own.
String teaDigits(String s) => s.contains(_latin) ? s : appDigits(s);

/// A score over its maximum ("2 / 3") in the person's digits, the score on the left. Arabic-Indic digits are "Arabic
/// numbers" to the bidi algorithm, so a left-to-right isolate alone still draws "3 / 2": the run is forced (LRO).
String teaFraction(String score, String max) {
  final s = '$score / $max';
  if (AppConfig.lang != 'ar') return s;
  return '${String.fromCharCode(0x2066)}${String.fromCharCode(0x202D)}${appDigits(s)}${String.fromCharCode(0x202C)}${String.fromCharCode(0x2069)}';
}

/// The gap of the design's grids (`.k-grid` 18 wide, `.k-body` 14 on a phone).
double teaGap(BuildContext context) => teaWide(context) ? _gap : _gapPhone;
const double _gap = 18, _gapPhone = 14;

bool teaWide(BuildContext context) => MediaQuery.sizeOf(context).width >= Breakpoints.mobile;

/// One figure of a [TeaHero]: the value as it reads (already in the digit system) and its word.
typedef TeaStat = ({String value, String label});

class TeaHero extends StatelessWidget {
  const TeaHero({
    super.key,
    required this.title,
    this.kicker,
    this.subtitle,
    this.primary,
    this.ghosts = const [],
    this.stats = const [],
    this.below,
    this.phoneGhosts = false,
    this.keepSubtitle = false,
    this.leading,
    this.tail,
  });

  final String title;
  final String? kicker, subtitle;

  /// The one filled action; full width under the title on a phone.
  final Widget? primary;

  /// Glass actions after it. The design hides them on a phone ([phoneGhosts] keeps them).
  final List<Widget> ghosts;
  final List<TeaStat> stats;

  /// Under the head, before the figures (a wizard's steps).
  final Widget? below;
  final bool phoneGhosts;

  /// A phone drops the line when the figures are there; this keeps it.
  final bool keepSubtitle;
  final Widget? leading;

  /// Under the figures (the courses page's tabs).
  final Widget? tail;

  /// The design's button line: the buttons stand on the line's foot, so the row is pushed down by the lines above it.
  static const double _dropTall = AppSpace.xxxl, _dropShort = AppSpace.lg;

  @override
  Widget build(BuildContext context) {
    final wide = teaWide(context);
    final sub = subtitle ?? '';
    final acts = [?primary, if (wide || phoneGhosts) ...ghosts];
    return AppHero(
      kicker: wide ? kicker : null,
      title: title,
      subtitle: wide || stats.isEmpty || keepSubtitle ? subtitle : null,
      leading: leading,
      headAction: wide && acts.isNotEmpty
          ? ConstrainedBox(
              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .46),
              child: Padding(
                padding: EdgeInsets.only(top: kicker != null && sub.isNotEmpty ? _dropTall : _dropShort),
                child: Wrap(alignment: WrapAlignment.end, spacing: AppSpace.xs + AppSpace.hair, runSpacing: AppSpace.xs, children: acts),
              ),
            )
          : null,
      bottom: !wide && acts.isNotEmpty || below != null || stats.isNotEmpty || tail != null
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              if (!wide && acts.length == 1) Align(alignment: AlignmentDirectional.centerStart, child: acts.single),
              if (!wide && acts.length > 1)
                Row(children: [
                  for (var i = 0; i < acts.length; i++) ...[if (i > 0) AppSpace.gapXs, Expanded(child: acts[i])],
                ]),
              if (below != null) ...[if (!wide && acts.isNotEmpty) AppSpace.gapSm, below!],
              if (stats.isNotEmpty) ...[if (!wide && acts.isNotEmpty || below != null) AppSpace.gapSm, TeaStats(stats)],
              if (tail != null) ...[if (!wide && acts.isNotEmpty || below != null || stats.isNotEmpty) AppSpace.gapSm, tail!],
            ])
          : null,
    );
  }
}

/// The hero's glass figures: one row, 18 apart on a wide page, 6 apart and centred on a phone.
class TeaStats extends StatelessWidget {
  const TeaStats(this.stats, {super.key});
  final List<TeaStat> stats;

  static const double _phoneGap = 6, _phoneFigure = 17, _figure = 26, _pad = 14;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wide = teaWide(context);
    Widget tile(TeaStat s) => Semantics(
          container: true,
          child: Container(
            padding: wide ? const EdgeInsets.all(_pad) : const EdgeInsets.symmetric(horizontal: AppSpace.xxs, vertical: AppSpace.xs),
            decoration: BoxDecoration(
              color: c.heroGlass,
              borderRadius: BorderRadius.circular(AppRadius.tile),
              border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
            ),
            child: Column(
              crossAxisAlignment: wide ? CrossAxisAlignment.start : CrossAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: AppOdometer(appDigits(s.value),
                      memoryKey: 'teastat:${s.label}',
                      style: AppType.statFigure(context, wide: wide).copyWith(
                          color: c.onHero, fontSize: wide ? _figure : _phoneFigure, fontWeight: FontWeight.w700, height: 1.3)),
                ),
                Text(s.label,
                    maxLines: wide ? 1 : 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: wide ? TextAlign.start : TextAlign.center,
                    style: (wide ? AppType.meta(context) : AppType.overline(context).copyWith(fontWeight: FontWeight.w400, letterSpacing: 0))
                        .copyWith(color: c.onHeroMuted)),
              ],
            ),
          ),
        );
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < stats.length; i++) ...[
          if (i > 0) SizedBox(width: wide ? _gap : _phoneGap),
          Expanded(child: tile(stats[i])),
        ],
      ]),
    );
  }
}

/// The hero's glass button (`.t2-gw`): 48 high, on-hero ink.
class TeaGlass extends StatelessWidget {
  const TeaGlass({super.key, required this.label, required this.icon, required this.onTap, this.busy = false});
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      child: AppPressScale(
        child: Material(
          color: c.heroGlass,
          shape: StadiumBorder(side: BorderSide(color: c.heroGlassBorder, width: AppBorder.strong)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: busy ? null : onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.ml),
                child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                  busy ? AppBusySpinner(color: c.onHero) : Icon(icon, size: AppIconSize.sm + AppSpace.hair, color: c.onHero),
                  AppSpace.gapXs,
                  Flexible(
                      child: Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.tileTitle(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700, height: 1.2))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum TeaStepState { done, current, todo }

typedef TeaStep = ({String label, TeaStepState state, VoidCallback? onTap});

/// The steps on the hero (`.t2-steps`): a done one is a green disc with its check and no name, the current one a light
/// disc in a halo with its name; on a wide page the ones ahead carry their names too. One line that scrolls.
class TeaSteps extends StatelessWidget {
  const TeaSteps({super.key, required this.steps, this.names = false});
  final List<TeaStep> steps;

  /// On a wide page the done ones keep their names too.
  final bool names;

  static const double _disc = 28, _halo = 5, _rule = 18, _rulePhone = 14;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wide = teaWide(context);
    Widget one(int i) {
      final s = steps[i];
      final done = s.state == TeaStepState.done, now = s.state == TeaStepState.current;
      final name = now || (wide && (names || !done));
      return Semantics(
        button: s.onTap != null,
        selected: now,
        label: '${i + 1}. ${s.label}',
        excludeSemantics: true,
        child: InkWell(
          onTap: s.onTap,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min, minWidth: _disc + _halo * 2),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: _halo),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: _disc,
                  height: _disc,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done ? c.kit.ok.color : (now ? c.onHero : c.heroGlass),
                    border: done || now ? null : Border.all(color: c.heroGlassBorder, width: AppBorder.strong),
                    boxShadow: now ? [BoxShadow(color: c.onHero.withValues(alpha: .15), spreadRadius: _halo)] : null,
                  ),
                  child: done
                      ? Icon(Icons.check_rounded, size: AppIconSize.sm, color: c.onHero)
                      : Text(appNumber(i + 1),
                          style: AppType.meta(context).copyWith(
                              height: 1.2, fontWeight: FontWeight.w700, color: now ? AppAreaScope.of(context).a : c.onHero)),
                ),
                if (name) ...[
                  AppSpace.gapXs,
                  Text(s.label,
                      style: AppType.label(context).copyWith(color: c.onHero.withValues(alpha: now ? 1 : .75), fontWeight: FontWeight.w700)),
                ],
              ]),
            ),
          ),
        ),
      );
    }

    final rule = Container(width: wide ? _rule : _rulePhone, height: AppBorder.focus, color: c.onHero.withValues(alpha: .2));
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [for (var i = 0; i < steps.length; i++) ...[if (i > 0) rule, one(i)]]),
    );
  }
}

/// The main column and the [side] px one at the end (`.k-side2`), stacked below [from].
class TeaSplit extends StatelessWidget {
  const TeaSplit({super.key, required this.main, required this.aside, this.side = 340, this.from = 900});
  final List<Widget> main, aside;
  final double side, from;

  static Widget _column(BuildContext context, List<Widget> w) {
    final gap = teaGap(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < w.length; i++) ...[if (i > 0) SizedBox(height: gap), w[i]],
    ]);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < from || aside.isEmpty || main.isEmpty) return _column(context, [...main, ...aside]);
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: _column(context, main)),
          const SizedBox(width: _gap),
          SizedBox(width: side, child: _column(context, aside)),
        ]);
      });
}

/// Equal cells, [columns] across while each keeps [min] px, rows of one height.
class TeaGrid extends StatelessWidget {
  const TeaGrid({super.key, required this.children, this.columns = 2, this.min = 200, this.gap = AppSpace.sm, this.level = true});
  final List<Widget> children;
  final int columns;

  /// Cells of one height; false for form fields and cells that hold a list (neither has an intrinsic height).
  final bool level;
  final double min, gap;

  Widget _cells(int r, int n) {
    final row = Row(crossAxisAlignment: level ? CrossAxisAlignment.stretch : CrossAxisAlignment.start, children: [
      for (var k = 0; k < n; k++) ...[
        if (k > 0) SizedBox(width: gap),
        Expanded(child: r + k < children.length ? children[r + k] : const SizedBox.shrink()),
      ],
    ]);
    return level ? IntrinsicHeight(child: row) : row;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        var n = ((box.maxWidth + gap) / (min + gap)).floor().clamp(1, columns);
        // four never stand as three and one
        if (n == 3 && children.length == 4) n = 2;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          for (var r = 0; r < children.length; r += n) ...[
            if (r > 0) SizedBox(height: gap),
            if (n == 1)
              children[r]
            else
              _cells(r, n),
          ],
        ]);
      });
}

class TeaFigure extends StatelessWidget {
  const TeaFigure({super.key, required this.value, required this.label});
  final String value, label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpace.xs + AppSpace.hair),
      decoration: BoxDecoration(
        color: c.kit.well,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(appDigits(value), style: AppType.figure(context).copyWith(fontSize: AppSpace.ml, fontWeight: FontWeight.w700, height: 1.3)),
        ),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
      ]),
    );
  }
}

class TeaOption extends StatelessWidget {
  const TeaOption({
    super.key,
    required this.title,
    this.hint,
    this.icon,
    this.tone,
    this.top,
    this.badge,
    required this.selected,
    required this.onTap,
    this.inline = false,
    this.check = true,
    this.minHeight = 0,
    this.trailing,
    this.muted = true,
  });

  final String title;
  final String? hint;
  final IconData? icon;
  final KitTone? tone;

  /// Instead of the glyph (a drawn sheet).
  final Widget? top;
  final Widget? badge;
  final bool selected;

  /// null: cannot be taken now (muted; [hint] says why).
  final VoidCallback? onTap;

  /// The glyph beside the text instead of over it.
  final bool inline;

  /// A pick that acts at once has no check disc.
  final bool check;
  final double minHeight;

  /// Before the check disc of an [inline] one (a Change link).
  final Widget? trailing;

  /// Whether one without [onTap] is drawn muted.
  final bool muted;

  static const double _disc = 24;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final radius = BorderRadius.circular(AppRadius.tile);
    final glyph = icon == null ? null : AppIconBox(icon: icon!, tone: tone);
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(title, style: AppType.tileTitle(context).copyWith(fontSize: AppSpace.md, fontWeight: FontWeight.w700)),
      if ((hint ?? '').isNotEmpty) Text(hint!, style: AppType.meta(context).copyWith(height: 1.6)),
      if (badge != null) ...[AppSpace.gapXs, FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: badge!)],
    ]);
    final disc = Container(
      width: _disc,
      height: _disc,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? set.a : c.cardBg,
        border: Border.all(color: selected ? set.a : c.kit.line, width: AppBorder.strong),
      ),
      child: selected ? Icon(Icons.check_rounded, size: AppIconSize.xs, color: c.onHero) : null,
    );
    final body = inline
        ? Row(children: [
            if (glyph != null) ...[glyph, AppSpace.gapSm],
            Expanded(child: text),
            ?trailing,
            if (check) ...[AppSpace.gapXs, disc],
          ])
        : Stack(children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              if (top != null) ...[top!, AppSpace.gapXs],
              if (glyph != null) ...[glyph, AppSpace.gapXs],
              if (glyph == null && top == null && check) Padding(padding: const EdgeInsetsDirectional.only(end: AppSpace.xl), child: text) else text,
            ]),
            if (check) PositionedDirectional(top: 0, end: 0, child: disc),
          ]);
    return Semantics(
      button: true,
      selected: check && selected,
      enabled: onTap != null,
      child: Opacity(
        opacity: onTap == null && muted ? .6 : 1,
        child: AppPressScale(
          child: Container(
            constraints: BoxConstraints(minHeight: minHeight),
            decoration: BoxDecoration(
              borderRadius: radius,
              color: c.cardBg,
              gradient: selected
                  ? LinearGradient(begin: AlignmentDirectional.topEnd, end: AlignmentDirectional.bottomStart, colors: [Color.lerp(c.cardBg, set.tint, .5)!, c.cardBg])
                  : null,
              border: Border.all(color: selected ? set.a : c.kit.line, width: AppBorder.strong),
              boxShadow: selected ? teaGlow(set.a) : null,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(borderRadius: radius, onTap: onTap, child: Padding(padding: AppSpace.card, child: body)),
            ),
          ),
        ),
      ),
    );
  }
}

/// The soft coloured shadow under a chosen card or row (0 12 26 -14).
List<BoxShadow> teaGlow(Color a) => [BoxShadow(color: a.withValues(alpha: .5), offset: const Offset(0, 12), blurRadius: 26, spreadRadius: -14)];

class TeaKv extends StatelessWidget {
  const TeaKv({super.key, required this.label, required this.value, this.last = false, this.accent = false, this.onTap});
  final String label, value;
  final bool last, accent;
  final VoidCallback? onTap;

  static const double _pad = 7;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: _pad),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // a long label wraps, so the value keeps its room
        ConstrainedBox(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .42),
            child: Text(label, style: AppType.label(context).copyWith(fontWeight: FontWeight.w400))),
        AppSpace.gapSm,
        Expanded(
          child: Text(teaDigits(value),
              textAlign: TextAlign.end,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.label(context).copyWith(
                  color: accent ? AppAreaScope.of(context).ink : context.colors.textDark, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
    final body = last
        ? row
        : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [row, const TeaDash()]);
    return onTap == null ? body : InkWell(onTap: onTap, borderRadius: BorderRadius.circular(AppRadius.chip), child: body);
  }
}

/// A thin dashed rule with no room of its own.
class TeaDash extends StatelessWidget {
  const TeaDash({super.key});

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: AppBorder.hairline, width: double.infinity, child: CustomPaint(painter: _DashPainter(context.colors.kit.line)));
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = size.height;
    const dash = AppSpace.xxs, step = AppSpace.xs - AppBorder.hairline;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, size.height / 2), Offset((x + dash).clamp(0, size.width), size.height / 2), p);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

class TeaNote extends StatelessWidget {
  const TeaNote({super.key, required this.text, this.icon = Icons.info_outline_rounded, this.tone, this.action});
  final String text;
  final IconData icon;

  /// Default: the brand's tint.
  final KitTone? tone;
  final Widget? action;

  static const double _radius = AppRadius.nav;

  @override
  Widget build(BuildContext context) {
    final t = tone ?? context.colors.kit.primaryTone;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm + AppSpace.hair, vertical: AppSpace.sm),
      decoration: BoxDecoration(
        color: Color.lerp(context.colors.cardBg, t.tint, .7),
        borderRadius: BorderRadius.circular(_radius),
        border: Border.all(color: Color.lerp(t.tint, t.color, .2)!, width: AppBorder.hairline),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: AppSpace.hair), child: Icon(icon, size: AppIconSize.md, color: t.ink)),
        AppSpace.gapXs,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(teaDigits(text), style: AppType.label(context).copyWith(color: t.ink, fontWeight: FontWeight.w400, height: 1.7)),
            ?action,
          ]),
        ),
      ]),
    );
  }
}

class TeaRow extends StatelessWidget {
  const TeaRow({super.key, this.icon, this.tone, this.leading, required this.title, this.subtitle, this.trailing, this.onTap, this.last = false});
  final IconData? icon;
  final KitTone? tone;
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool last;

  static const double glyph = 36;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final row = Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      decoration: last ? null : BoxDecoration(border: Border(bottom: BorderSide(color: c.kit.line, width: AppBorder.hairline))),
      child: Row(children: [
        if (leading != null) ...[leading!, AppSpace.gapSm] else if (icon != null) ...[AppIconBox(icon: icon!, tone: tone, size: glyph), AppSpace.gapSm],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(teaDigits(title), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w600)),
            if ((subtitle ?? '').isNotEmpty) Text(teaDigits(subtitle!), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
        ),
        if (trailing != null) ...[AppSpace.gapXs, trailing!],
      ]),
    );
    if (onTap == null) return row;
    return Semantics(button: true, child: InkWell(onTap: onTap, child: row));
  }
}

/// The end of a [TeaRow]: a link word in the area ink.
class TeaLink extends StatelessWidget {
  const TeaLink(this.label, {super.key, this.onTap, this.plain = false});
  final String label;
  final VoidCallback? onTap;

  /// In the text's own ink (a row's end).
  final bool plain;

  @override
  Widget build(BuildContext context) {
    final text = Text(label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppType.label(context).copyWith(color: plain ? context.colors.textDark : AppAreaScope.of(context).ink, fontWeight: FontWeight.w700));
    if (onTap == null) return text;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min, minWidth: AppTouch.min),
          child: Center(widthFactor: 1, child: Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs), child: text)),
        ),
      ),
    );
  }
}

/// A small tag in a tone's tint (`.k-tag`).
class TeaTag extends StatelessWidget {
  const TeaTag(this.label, {super.key, this.tone});
  final String label;

  /// Default: a grey well.
  final KitTone? tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs + AppSpace.hair, vertical: AppSpace.hair),
      decoration: BoxDecoration(color: tone?.tint ?? c.kit.well, borderRadius: BorderRadius.circular(AppRadius.chip)),
      child: Text(teaDigits(label),
          maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: tone?.ink ?? c.textMedium, fontWeight: FontWeight.w700)),
    );
  }
}

/// A round outlined icon button, 36 across inside a full touch target (`.t2-rb`).
class TeaRound extends StatelessWidget {
  const TeaRound({super.key, required this.icon, required this.tooltip, required this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  static const double disc = 36;

  /// The disc alone (the face of a menu button).
  static Widget face(BuildContext context, IconData icon) {
    final c = context.colors;
    return Container(
      width: disc,
      height: disc,
      decoration: BoxDecoration(shape: BoxShape.circle, color: c.cardBg, border: Border.all(color: c.kit.line, width: AppBorder.strong)),
      child: Icon(icon, size: AppIconSize.sm, color: c.textDark),
    );
  }

  @override
  Widget build(BuildContext context) => IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
      icon: Opacity(opacity: onTap == null ? .5 : 1, child: face(context, icon)));
}

/// A labelled box that opens a picker: the value (or the hint, muted) with a glyph before it.
class TeaPick extends StatelessWidget {
  const TeaPick({super.key, required this.label, required this.value, required this.onTap, this.hint = '', this.icon, this.onClear});
  final String label, hint;
  final String? value;
  final IconData? icon;
  final VoidCallback? onTap, onClear;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final v = value ?? '';
    final radius = BorderRadius.circular(AppRadius.nav);
    return Semantics(
      button: true,
      label: label,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppFieldLabel(label),
        Material(
          color: c.cardBg,
          shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.kit.line, width: AppBorder.strong)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min + AppSpace.xxs),
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: AppSpace.md),
                child: Row(children: [
                  if (icon != null) ...[Icon(icon, size: AppIconSize.sm, color: c.textDark), AppSpace.gapXs],
                  Expanded(
                    child: Text(v.isEmpty ? hint : teaDigits(v),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: v.isEmpty ? c.textLight : c.textDark)),
                  ),
                  if (v.isNotEmpty && onClear != null)
                    IconButton(onPressed: onClear, tooltip: MaterialLocalizations.of(context).deleteButtonTooltip, icon: Icon(Icons.close_rounded, size: AppIconSize.sm, color: c.textLight)),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// The full-width light button on a coloured card ([TeaGreenCard]).
class TeaLight extends StatelessWidget {
  const TeaLight({super.key, required this.label, required this.icon, required this.onTap, this.busy = false});
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = c.kit.ok.color;
    return Semantics(
      button: true,
      child: AppPressScale(
        child: Material(
          color: c.onHero,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: busy ? null : onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  busy ? AppBusySpinner(color: ink) : Icon(icon, size: AppIconSize.sm + AppSpace.hair, color: ink),
                  AppSpace.gapXs,
                  Flexible(
                      child: Text(label,
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          style: AppType.tileTitle(context).copyWith(color: ink, fontWeight: FontWeight.w700, height: 1.2))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The solid green card (publish the results): on-hero text over the ok gradient.
class TeaGreenCard extends StatelessWidget {
  const TeaGreenCard({super.key, required this.children});
  final List<Widget> children;

  static const double _pad = 18;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final a = c.kit.ok.color;
    return Container(
      padding: const EdgeInsets.all(_pad),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: teaGlow(a),
        gradient: LinearGradient(begin: AlignmentDirectional.centerEnd, end: AlignmentDirectional.bottomStart, colors: [a, Color.lerp(a, c.onHero, .16)!]),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}

/// The steps in their own dark bar under the hero (Tea2Teach wizards).
class TeaStepsBar extends StatelessWidget {
  const TeaStepsBar({super.key, required this.labels, required this.index, this.onTap});
  final List<String> labels;
  final int index;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) => AppCard(
        variant: AppCardVariant.dark,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
        child: TeaSteps(names: true, steps: [
          for (var i = 0; i < labels.length; i++)
            (
              label: labels[i],
              state: i < index ? TeaStepState.done : (i == index ? TeaStepState.current : TeaStepState.todo),
              onTap: onTap == null ? null : () => onTap!(i),
            ),
        ]),
      );
}

/// The foot of a wizard's card: a rule, Back at the start, the quiet and the filled action at the end.
class TeaFoot extends StatelessWidget {
  const TeaFoot({super.key, this.back, this.quiet, required this.next});
  final Widget? back, quiet;
  final Widget next;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Divider(height: AppSpace.xl, thickness: AppBorder.hairline, color: context.colors.kit.line),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpace.xs,
          runSpacing: AppSpace.xs,
          children: [
            ?back,
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [?quiet, next]),
          ],
        ),
      ]);

  /// Back, drawn the same in every wizard.
  static Widget backButton({Key? key, required String label, VoidCallback? onTap}) =>
      AppButton.secondary(key: key, label: label, icon: Icons.chevron_left_rounded, onPressed: onTap);
}

/// A field with its name above it, the gaps of the design's forms.
class TeaLabeled extends StatelessWidget {
  const TeaLabeled(this.label, this.child, {super.key, this.required = false, this.error});
  final String label;
  final Widget child;
  final bool required;
  final String? error;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppFieldLabel(label, required: required),
        child,
        if (error != null) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(error!, style: AppType.meta(context).copyWith(color: context.colors.danger)),
        ],
      ]);
}

/// A square glyph on its tone's gradient (52, `.t2-gl`).
class TeaGlyph extends StatelessWidget {
  const TeaGlyph({super.key, required this.icon, required this.tone, this.size = big});
  final IconData icon;
  final KitTone tone;
  final double size;

  static const double big = 52;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.nav),
        gradient: LinearGradient(
            begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd, colors: [Color.lerp(tone.color, c.onHero, .18)!, tone.color]),
      ),
      child: Icon(icon, size: AppIconSize.lg, color: c.onHero),
    );
  }
}

/// A small phone with large text: what ends a row goes under it.
bool teaTight(BuildContext context) => MediaQuery.sizeOf(context).width < 290 * MediaQuery.textScalerOf(context).scale(1);

/// A thin row in its own outline (a qualification, a document).
class TeaLine extends StatelessWidget {
  const TeaLine({super.key, required this.icon, required this.title, this.subtitle, this.trailing, this.onTap, this.error});
  final IconData icon;
  final String title;
  final String? subtitle, error;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.cardBg,
      shape: RoundedRectangleBorder(
          side: BorderSide(color: c.kit.line, width: AppBorder.strong), borderRadius: BorderRadius.circular(AppRadius.nav)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
            child: Row(children: [
              Icon(icon, size: AppIconSize.md, color: c.textDark),
              AppSpace.gapSm,
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
                  if ((subtitle ?? '').isNotEmpty) Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                  if ((error ?? '').isNotEmpty) Text(error!, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.kit.error.ink)),
                  if (trailing != null && teaTight(context)) trailing!,
                ]),
              ),
              if (trailing != null && !teaTight(context)) ...[AppSpace.gapXs, trailing!],
            ]),
          ),
        ),
      ),
    );
  }
}

/// A person's photo, or the initial on a coloured disc; the same name always wears the same colour.
class TeaFace extends StatelessWidget {
  const TeaFace({super.key, required this.name, this.url, this.size = TeaRow.glyph});
  final String name;
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    if ((url ?? '').isNotEmpty) return AppAvatar(name: name, url: url, size: size);
    final c = context.colors;
    final kit = c.kit;
    final tones = [kit.ok.color, kit.primaryTone.color, AppAreaScope.of(context).a, kit.warmTone.color, kit.warn.color];
    final clean = name.withoutTitle;
    final a = tones[clean.runes.fold<int>(0, (n, r) => n + r) % tones.length];
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd, colors: [Color.lerp(a, c.onHero, .18)!, a]),
        ),
        child: Text(clean.isEmpty ? '' : clean.characters.first,
            textScaler: TextScaler.noScaling, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
      ),
    );
  }
}
