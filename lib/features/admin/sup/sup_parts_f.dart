// lib/features/admin/sup/sup_parts_f.dart
//
// Small pieces of the reference's data / support / content pages (group A2x/f), drawn like the super admin home
// (sup_home_body.dart): a tinted glyph box, mini bars, a stacked share bar with its legend, a label · bar · value
// list, the reference's table (`.su-t`: a header row and hairline rows on a wide card, a card per row on a phone),
// a list row (`.su-row`), a pill-filter row and a tile picker.
//
//   SupGlyph(icon, tone)                 SupMiniBars(values: …, color: …)
//   SupShareBar(parts: [SupPart(…)])     SupBarRows(parts: …)
//   SupTable(columns: [SupCol(…)], rows: n, cell: (r, c) => …)
//   SupListRow(icon: …, title: …, meta: …, end: …)
//   supNumber(15840) → the app's digits with separators           supPair(width, a, b)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;

/// A whole number with thousands separators in the app's digits.
String supNumber(num v) => appNumber(v);

/// The tinted glyph box of a row (44 square, the tone's tint and ink).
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

/// Bars of a series, bottom aligned, oldest first; [color] over a soft wash of itself.
class SupMiniBars extends StatelessWidget {
  const SupMiniBars({super.key, required this.values, required this.color, this.height = AppSpace.xxxl, this.label});

  final List<double> values;
  final Color color;
  final double height;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final max = values.fold<double>(0, (m, v) => v > m ? v : m);
    return Semantics(
      label: '${label ?? ''}: ${values.map(appCompactNumber).join(', ')}',
      container: true,
      child: ExcludeSemantics(
        child: SizedBox(
          height: height,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < values.length; i++) ...[
              if (i > 0) const SizedBox(width: AppSpace.xxs),
              Expanded(
                child: FractionallySizedBox(
                  heightFactor: max <= 0 ? .06 : (values[i] / max).clamp(.06, 1.0),
                  alignment: Alignment.bottomCenter,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [color.withValues(alpha: .7), color],
                      ),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(AppSpace.xxs)),
                    ),
                  ),
                ),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

/// One part of a [SupShareBar] / [SupBarRows].
class SupPart {
  const SupPart(this.label, this.value, this.color);

  final String label;
  final num value;
  final Color color;
}

/// The reference's `.su-gauge` + `.su-leg`: one rounded bar split by share, the legend under it.
class SupShareBar extends StatelessWidget {
  const SupShareBar({super.key, required this.parts});

  final List<SupPart> parts;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final total = parts.fold<num>(0, (s, p) => s + p.value);
    final shown = parts.where((p) => p.value > 0).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Semantics(
        label: shown.map((p) => '${p.label} ${supNumber(p.value)}').join('، '),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: SizedBox(
            height: AppSpace.sm + AppSpace.xxs / 2,
            child: total <= 0
                ? ColoredBox(color: c.kit.track, child: const SizedBox.expand())
                : Row(children: [
                    for (final p in shown) Expanded(flex: (p.value / total * 1000).round().clamp(1, 1000), child: ColoredBox(color: p.color, child: const SizedBox.expand())),
                  ]),
          ),
        ),
      ),
      AppSpace.gapSm,
      Wrap(spacing: AppSpace.md, runSpacing: AppSpace.xs, children: [
        for (final p in parts)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: AppSpace.sm,
              height: AppSpace.sm,
              decoration: BoxDecoration(color: p.color, borderRadius: BorderRadius.circular(AppSpace.xxs)),
            ),
            const SizedBox(width: AppSpace.xs),
            Flexible(child: Text('${p.label} ${supNumber(p.value)}', style: AppType.meta(context).copyWith(color: c.textDark))),
          ]),
      ]),
    ]);
  }
}

/// The admin reference's breakdown: label · a bar against the largest part · the figure.
class SupBarRows extends StatelessWidget {
  const SupBarRows({super.key, required this.parts});

  final List<SupPart> parts;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final max = parts.fold<num>(1, (m, p) => p.value > m ? p.value : m);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      for (final p in parts)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
          child: Row(children: [
            Expanded(
              flex: 3,
              child: Text(p.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark)),
            ),
            Expanded(
              flex: 5,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: SizedBox(
                  height: AppSpace.xs + AppSpace.xxs / 2,
                  child: Stack(children: [
                    Positioned.fill(child: ColoredBox(color: c.kit.track)),
                    FractionallySizedBox(
                      widthFactor: (p.value / max).clamp(.02, 1.0).toDouble(),
                      heightFactor: 1,
                      alignment: AlignmentDirectional.centerStart,
                      child: ColoredBox(color: p.color),
                    ),
                  ]),
                ),
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: AppSpace.xxl),
              child: Text(supNumber(p.value),
                  textAlign: TextAlign.end, style: AppType.row(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
            ),
          ]),
        ),
    ]);
  }
}

/// A column of a [SupTable]: its header, its share of the width, and whether it is the row's name.
class SupCol {
  const SupCol(this.label, {this.flex = 10, this.primary = false, this.ltr = false});

  final String label;
  final int flex;

  /// The row's name: bold on the wide table, the card's title on a phone.
  final bool primary;

  /// An e-mail, a phone, a file name: kept left to right.
  final bool ltr;
}

/// The reference's table (`.su-t`): on a wide card a header row then hairline rows; under [AppWidth.strip] every row
/// becomes a small block (its name in bold, then "label: value" for each other column).
class SupTable extends StatelessWidget {
  const SupTable({super.key, required this.columns, required this.rows, required this.cell, this.onTap, this.boxed = false});

  /// On a phone each row is its own bordered card with dashed lines between its values (the reference's `.su-tbl`).
  final bool boxed;

  final List<SupCol> columns;
  final int rows;

  /// The cell of row [r], column [c]: a Text, a status badge …
  final Widget Function(BuildContext context, int r, int c) cell;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final line = BorderSide(color: c.divider, width: AppBorder.hairline);
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= AppWidth.strip * 1.4;
      Widget wrap(int r, Widget child) => onTap == null
          ? child
          : InkWell(onTap: () => onTap!(r), borderRadius: AppRadius.controlAll, child: child);
      Widget styled(BuildContext context, int r, int i) {
        final col = columns[i];
        final w = cell(context, r, i);
        final style = col.primary
            ? AppType.row(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)
            : AppType.row(context).copyWith(color: c.textDark);
        final t = DefaultTextStyle.merge(style: style, maxLines: 2, overflow: TextOverflow.ellipsis, child: w);
        return col.ltr ? Directionality(textDirection: TextDirection.ltr, child: Align(alignment: AlignmentDirectional.centerStart, child: t)) : t;
      }

      if (wide) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm),
            decoration: BoxDecoration(border: Border(bottom: line)),
            child: Row(children: [
              for (var i = 0; i < columns.length; i++)
                Expanded(
                  flex: columns[i].flex,
                  child: Text(columns[i].label,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600)),
                ),
            ]),
          ),
          for (var r = 0; r < rows; r++)
            wrap(
              r,
              Container(
                constraints: const BoxConstraints(minHeight: AppTouch.min),
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
                decoration: BoxDecoration(border: r == rows - 1 ? null : Border(bottom: line)),
                child: Row(children: [
                  for (var i = 0; i < columns.length; i++)
                    Expanded(
                      flex: columns[i].flex,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(end: AppSpace.xs),
                        child: Align(alignment: AlignmentDirectional.centerStart, child: styled(context, r, i)),
                      ),
                    ),
                ]),
              ),
            ),
        ]);
      }
      final main = columns.indexWhere((x) => x.primary);
      if (boxed) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          for (var r = 0; r < rows; r++) ...[
            if (r > 0) AppSpace.gapSm,
            wrap(
              r,
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.tile),
                  border: Border.all(color: c.kit.line, width: AppBorder.strong),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                  if (main >= 0) Padding(padding: const EdgeInsets.only(bottom: AppSpace.xs), child: styled(context, r, main)),
                  for (final (n, i) in [for (var i = 0; i < columns.length; i++) if (i != main) i].indexed)
                    CustomPaint(
                      painter: n == 0 && main < 0 ? null : _RowDashes(c.kit.line),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs + AppSpace.hair),
                        child: Row(children: [
                          if (columns[i].label.isNotEmpty) ...[Text(columns[i].label, style: AppType.meta(context)), AppSpace.gapSm],
                          Expanded(
                            child: Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: columns[i].ltr
                                  ? Directionality(textDirection: TextDirection.ltr, child: DefaultTextStyle.merge(style: AppType.label(context).copyWith(color: c.textDark), child: cell(context, r, i)))
                                  : DefaultTextStyle.merge(
                                      style: AppType.label(context).copyWith(color: c.textDark), textAlign: TextAlign.end, child: cell(context, r, i)),
                            ),
                          ),
                        ]),
                      ),
                    ),
                ]),
              ),
            ),
          ],
        ]);
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (var r = 0; r < rows; r++)
          wrap(
            r,
            Container(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
              decoration: BoxDecoration(border: r == rows - 1 ? null : Border(bottom: line)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                if (main >= 0) styled(context, r, main),
                for (var i = 0; i < columns.length; i++)
                  if (i != main)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpace.xxs),
                      child: Row(children: [
                        Expanded(
                          flex: 2,
                          child: Text(columns[i].label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                        ),
                        Expanded(flex: 3, child: Align(alignment: AlignmentDirectional.centerStart, child: styled(context, r, i))),
                      ]),
                    ),
              ]),
            ),
          ),
      ]);
    });
  }
}

/// A dashed line over a row's value.
class _RowDashes extends CustomPainter {
  const _RowDashes(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = AppBorder.hairline;
    for (double x = 0; x < size.width; x += AppSpace.xxs * 2) {
      canvas.drawLine(Offset(x, 0), Offset((x + AppSpace.xxs).clamp(0, size.width), 0), p);
    }
  }

  @override
  bool shouldRepaint(_RowDashes old) => old.color != color;
}

/// The reference's list row (`.su-row`): a glyph, the title with its meta line, then the row's end (a tag, a button).
class SupListRow extends StatelessWidget {
  const SupListRow({super.key, required this.title, this.icon, this.tone, this.meta, this.end, this.ltrTitle = false, this.divider = true, this.onTap});

  final String title;
  final IconData? icon;
  final KitTone? tone;
  final String? meta;
  final Widget? end;
  final bool ltrTitle;
  final bool divider;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final row = Container(
      constraints: const BoxConstraints(minHeight: AppTouch.min),
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      decoration: BoxDecoration(
        border: divider ? Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline)) : null,
      ),
      child: Row(children: [
        if (icon != null) ...[SupGlyph(icon!, tone ?? c.kit.primaryTone), const SizedBox(width: AppSpace.sm)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textDirection: ltrTitle ? TextDirection.ltr : null,
                style: AppType.row(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
            if (meta != null && meta!.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xxs),
              Text(meta!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ],
          ]),
        ),
        if (end != null) ...[const SizedBox(width: AppSpace.sm), end!],
      ]),
    );
    return onTap == null ? row : InkWell(onTap: onTap, child: row);
  }
}

/// Two children side by side from [min] wide (equal height), else stacked.
Widget supPair(double width, Widget a, Widget? b, {double min = AppWidth.strip * 1.5}) {
  if (b == null) return a;
  if (width >= min) {
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: a), AppSpace.gapSm, Expanded(child: b)]),
    );
  }
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, AppSpace.gapSm, b]);
}

/// [items] [per] to a row ([per] from the width: three, two or one), equal heights.
Widget supGrid(double width, List<Widget> items, {double cell = AppWidth.control * .8, int max = 3}) {
  final per = (width / cell).floor().clamp(1, max);
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    for (var i = 0; i < items.length; i += per) ...[
      if (i > 0) AppSpace.gapSm,
      if (per == 1)
        items[i]
      else
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var j = i; j < i + per; j++) ...[
              if (j > i) AppSpace.gapSm,
              Expanded(child: j < items.length ? items[j] : const SizedBox.shrink()),
            ],
          ]),
        ),
    ],
  ]);
}
