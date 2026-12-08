// lib/features/admin/sup/sup_parts_a.dart — the small pieces of the Super Admin analytics and money pages (group
// A2, split a): the reference's funnel row (a thick gradient bar with its figure and share), the share row (a label,
// a thin bar on a soft track, the figure), the light figure (`.k-stat.light`), the tinted glyph box, two cards side
// by side (`.k-side2`, `.k-g2`) and a grid of figures (`.k-g4`) that folds to two per row on a phone.
// Colours: the page's role set only (context.colors). Nothing loops.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

/// The role set of the page around [context] (the super admin's by default).
KitSet supSet(BuildContext context) => context.colors.kit.role(AppAreaScope.roleOf(context) ?? AppRoleAccent.superAdmin);

/// The role's gradient, from its deep colour to its light one (the reference's gold bars).
LinearGradient supBarGradient(BuildContext context) {
  final s = supSet(context);
  return LinearGradient(
    begin: AlignmentDirectional.centerStart,
    end: AlignmentDirectional.centerEnd,
    // light at the start, deep at the bar's end (the reference)
    colors: [Color.lerp(s.mark, s.tint, .45)!, s.mark],
  );
}

/// A funnel step: the label, a thick bar as long as [share] of the first step, the figure and its note.
class SupFunnelRow extends StatelessWidget {
  const SupFunnelRow({super.key, required this.label, required this.value, required this.share, this.note});

  final String label, value;
  final String? note;

  /// 0..1 of the widest step.
  final double share;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final narrow = MediaQuery.sizeOf(context).width < AppWidth.phoneMax;
    return Semantics(
      label: [label, value, ?note].join(', '),
      container: true,
      child: ExcludeSemantics(
        child: Row(children: [
          SizedBox(
            width: narrow ? AppWidth.chip * .8 : AppWidth.chip,
            child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: c.textDark)),
          ),
          AppSpace.gapSm,
          Expanded(
            child: FractionallySizedBox(
              widthFactor: share.clamp(.08, 1.0),
              alignment: AlignmentDirectional.centerStart,
              child: Container(
                height: AppSpace.xl,
                decoration: BoxDecoration(gradient: supBarGradient(context), borderRadius: BorderRadius.circular(AppRadius.control)),
              ),
            ),
          ),
          AppSpace.gapSm,
          SizedBox(
            width: AppWidth.chip * .6,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(value, style: AppType.figure(context).copyWith(color: c.textDark)),
              ),
              if (note != null && note!.isNotEmpty)
                Text(note!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// A share row: the label, a thin bar on a soft track ([share] 0..1), the figure at the end. [stacked] puts the
/// label and figure above the bar (the reference's "what people use").
class SupShareRow extends StatelessWidget {
  const SupShareRow({super.key, required this.label, required this.value, required this.share, this.stacked = false, this.color});

  final String label, value;
  final double share;
  final bool stacked;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bar = ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: SizedBox(
        height: AppSpace.xs,
        child: Stack(fit: StackFit.expand, children: [
          ColoredBox(color: c.kit.accent(AppAccent.sky).tint),
          FractionallySizedBox(
            widthFactor: share.clamp(.02, 1.0),
            alignment: AlignmentDirectional.centerStart,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                gradient: color == null ? supBarGradient(context) : null,
                color: color,
              ),
            ),
          ),
        ]),
      ),
    );
    final name = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: c.textDark));
    final fig = Text(value, maxLines: 1, style: (stacked ? AppType.meta(context) : AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)));
    return Semantics(
      label: '$label, $value',
      container: true,
      child: ExcludeSemantics(
        child: stacked
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Row(children: [Expanded(child: name), AppSpace.gapXs, Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: fig))]),
                const SizedBox(height: AppSpace.xxs + AppSpace.xxs / 2),
                bar,
              ])
            : Row(children: [
                SizedBox(width: AppWidth.chip * .75, child: name),
                AppSpace.gapSm,
                Expanded(child: bar),
                AppSpace.gapSm,
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: AppSpace.xxl, maxWidth: AppWidth.chip * .6),
                  child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerEnd, child: fig),
                ),
              ]),
      ),
    );
  }
}

/// A light figure (the reference's `.k-stat.light`): an optional small label on top, the figure, a note under.
class SupLightStat extends StatelessWidget {
  const SupLightStat({super.key, required this.value, this.label, this.note, this.caption, this.noteTone});

  final String value;

  /// Above the figure (the money tab) …
  final String? label;

  /// … or under it (the recommendations).
  final String? caption;
  final String? note;

  /// The note's colour (a change up / down); the muted text when null.
  final Color? noteTone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.divider, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        if (label != null) ...[
          Text(label!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          const SizedBox(height: AppSpace.xxs),
        ],
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(value, textDirection: TextDirection.ltr, style: AppType.figureLarge(context).copyWith(color: c.textDark)),
        ),
        if (caption != null) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(caption!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        ],
        if (note != null && note!.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(note!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.meta(context).copyWith(color: noteTone, fontWeight: noteTone == null ? null : FontWeight.w700)),
        ],
      ]),
    );
  }
}

/// The tinted glyph box of a row (the tone's tint and ink).
class SupGlyph extends StatelessWidget {
  const SupGlyph(this.icon, this.tone, {super.key, this.size = AppDashSize.ringSm});

  final IconData icon;
  final KitTone tone;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
        child: Icon(icon, size: AppIconSize.md, color: tone.ink),
      );
}

/// Two cards side by side on a screen from [min] px wide ([flexA] : [flexB], the reference's `.k-side2` is 1.6 : 1),
/// else stacked. Top aligned: a chart inside measures itself, so the pair cannot ask for intrinsic heights.
class SupPair extends StatelessWidget {
  const SupPair({super.key, required this.a, this.b, this.flexA = 1, this.flexB = 1, this.min = AppWidth.strip * 2, this.level = false});

  /// Both cards as tall as the taller one (not for a card that measures itself, such as a chart).
  final bool level;

  final Widget a;
  final Widget? b;
  final int flexA, flexB;
  final double min;

  @override
  Widget build(BuildContext context) {
    final second = b;
    if (second == null) return a;
    if (MediaQuery.sizeOf(context).width >= min) {
      final row = Row(crossAxisAlignment: level ? CrossAxisAlignment.stretch : CrossAxisAlignment.start, children: [
        Expanded(flex: flexA, child: a),
        AppSpace.gapMd,
        Expanded(flex: flexB, child: second),
      ]);
      return level ? IntrinsicHeight(child: row) : row;
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, AppSpace.gapMd, second]);
  }
}

/// Figures [per] to a row on a screen from [min] px wide, two per row under it.
class SupFigureGrid extends StatelessWidget {
  const SupFigureGrid({super.key, required this.children, this.per = 4, this.min = AppWidth.strip * 1.6});

  final List<Widget> children;
  final int per;
  final double min;

  @override
  Widget build(BuildContext context) {
    final n = MediaQuery.sizeOf(context).width >= min ? per : 2;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < children.length; i += n) ...[
        if (i > 0) AppSpace.gapSm,
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var j = i; j < i + n; j++) ...[
              if (j > i) AppSpace.gapSm,
              Expanded(child: j < children.length ? children[j] : const SizedBox.shrink()),
            ],
          ]),
        ),
      ],
    ]);
  }
}

/// A legend entry: a small square in [color] and its label.
class SupLegendDot extends StatelessWidget {
  const SupLegendDot({super.key, required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: AppSpace.sm - AppSpace.xxs / 2,
          height: AppSpace.sm - AppSpace.xxs / 2,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppSpace.xxs)),
        ),
        const SizedBox(width: AppSpace.xs - AppSpace.xxs / 2),
        Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
      ]);
}
