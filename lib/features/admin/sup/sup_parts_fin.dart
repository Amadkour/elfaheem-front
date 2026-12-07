// lib/features/admin/sup/sup_parts_fin.dart
//
// Pieces the money, pricing and admins pages share (the reference's SupFinance, SupPricing, SupAdmins):
//
//   finMoney(4200, 'EGP')                         "٤٬٢٠٠ ج.م" / "4,200 EGP" (platform_settings.digits)
//   FinAmount(4200, 'EGP', note: …)               the figure with the currency in a small warm tag
//   FinSquare(icon:, tooltip:, onTap:, tone:)     the bordered square icon button of a row
//   FinTable(columns:, rows:, cell:, actions:)    the reference's `.k-table`: a header and hairline rows on a wide card,
//                                                 one bordered card per row (dashed "label: value" lines) on a phone
//   FinPerson(name:, line:, badge:)               the avatar with the name and one line
//   FinReceipt(title:, amount:, picture:)         a transfer receipt on ruled paper
//   FinBook(title:)                               a drawn book cover
//   FinTimeline(items:)                           "when | dot | what, who" rows (admin activity, View-as sessions)
//   FinMenu(items:)                               the row's ⋮ in the same square
//   FinSwitchRow(title:, badge:, …)               a switch row with the badge beside the title
//   FinSheet(title:, body:, actions:)             a side drawer / bottom sheet: head, body, a foot at the very bottom
//   FinTint(child:)                               the tinted summary card on top of a drawer
//   FinDrop(…)                                    the dashed "choose a file" area
//   finAgo(iso)                                   "الآن", "قبل ساعتين", "أمس", "٢١ نوفمبر"
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show AppConfig, Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber, appPercent;
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrency, AppCurrencyX;

import '../admin_common.dart' show t;
import '../admin_list.dart' show AdminAvatar;
import 'sup_kit.dart' show SupMenuItem;
import 'sup_parts_d.dart' show supRoleTone;

/// The currency as people read it: "ج.م" in Arabic, the code in English.
String finCurrency(String? code) {
  final c = (code ?? '').trim().toUpperCase();
  if (c.isEmpty || c == '—' || AppConfig.lang != 'ar') return c == '—' ? '' : c;
  for (final v in AppCurrency.values) {
    if (v.code == c && v != AppCurrency.usd) return v.symbol;
  }
  return c;
}

/// An amount with its separators and, when it has a fraction, two decimals ("٤٬٢٠٠", "٢٦٢٫٦٠").
String finNumber(num v, {bool cents = false}) =>
    cents || v != v.roundToDouble() ? appNumber(v, decimals: 2, fixed: true) : appNumber(v);

/// [finNumber] with the currency ("٤٬٢٠٠ ج.م").
String finMoney(num v, [String? currency, bool cents = false]) {
  final c = finCurrency(currency);
  return c.isEmpty ? finNumber(v, cents: cents) : '${finNumber(v, cents: cents)} $c';
}

/// Parses a server time (naive = UTC).
DateTime? finTime(String? iso) {
  if (iso == null || iso.isEmpty) return null;
  final zoned = iso.endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(iso);
  return DateTime.tryParse(zoned ? iso : '${iso}Z');
}

/// How long ago, in words: now, minutes, hours of today, yesterday, up to six days, else the date (the year only when it is not this one).
String finAgo(String? iso, {String empty = '—'}) {
  final d = finTime(iso);
  if (d == null) return empty;
  final now = AppTime.now();
  final gap = now.difference(d);
  final a = AppTime.toZone(d), n = AppTime.toZone(now);
  final days = DateTime.utc(n.year, n.month, n.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
  if (!gap.isNegative && gap.inMinutes < 2) return t('الآن', 'Now');
  if (!gap.isNegative && gap.inMinutes < 60) {
    return countText(gap.inMinutes, ar1: 'قبل دقيقة', ar2: 'قبل دقيقتين', arFew: 'قبل {n} دقائق', arMany: 'قبل {n} دقيقة', en1: '1 min ago', en: '{n} min ago');
  }
  if (!gap.isNegative && gap.inHours < 6) {
    return countText(gap.inHours, ar1: 'قبل ساعة', ar2: 'قبل ساعتين', arFew: 'قبل {n} ساعات', arMany: 'قبل {n} ساعة', en1: '1 hour ago', en: '{n} hours ago');
  }
  if (days == 0) return '${t('اليوم', 'Today')} ${AppTime.time(d)}';
  if (days == 1) return t('أمس', 'Yesterday');
  if (days > 1 && days < 7) {
    return countText(days, ar1: 'أمس', ar2: 'قبل يومين', arFew: 'قبل {n} أيام', arMany: 'قبل {n} يومًا', en1: 'Yesterday', en: '{n} days ago');
  }
  return finDay(iso, empty: empty);
}

/// "٢٠ نوفمبر"; with the year when it is not this one.
String finDay(String? iso, {String empty = '—'}) {
  final d = finTime(iso);
  if (d == null) return empty;
  return AppTime.date(d, pattern: AppTime.toZone(d).year == AppTime.toZone(AppTime.now()).year ? 'd MMMM' : 'd MMM y');
}

/// A name without its title ("أ. نورة" → "نورة"): the avatar's initial comes from the name itself.
String finBareName(String name) => name.trim().replaceFirst(RegExp(r'^(أ|د|م|أ\.د)\.\s*'), '');

/// An amount: the figure in bold, the currency in a small warm tag, an optional quiet [note] after it.
class FinAmount extends StatelessWidget {
  const FinAmount(this.value, this.currency, {super.key, this.note, this.stacked = false});

  final num value;
  final String? currency, note;

  /// The note on its own line under the figure (a table cell).
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cur = finCurrency(currency);
    final tone = c.kit.warn;
    final noteText = note == null ? null : Text(note!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context));
    final row = Wrap(spacing: AppSpace.xxs + AppSpace.xxs / 2, runSpacing: AppSpace.xxs / 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
      Text(finNumber(value), style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
      if (cur.isNotEmpty)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs - AppSpace.hair, vertical: AppSpace.xxs / 2),
          decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.chip - AppSpace.hair)),
          child: Text(cur, style: AppType.overline(context).copyWith(color: appInkOn(context, tone.ink, tone.tint), letterSpacing: 0)),
        ),
      if (noteText != null && !stacked) noteText,
    ]);
    if (noteText == null || !stacked) return row;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [row, noteText]);
  }
}

/// The bordered square icon button of a row ([tone] danger: the red glyph and edge; success: the green glyph).
class FinSquare extends StatelessWidget {
  const FinSquare({super.key, required this.icon, required this.tooltip, this.onTap, this.tone = AppTone.neutral});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final AppTone tone;

  static const double box = AppTouch.min - AppSpace.sm;

  /// The drawn square (36 px) inside its hit area.
  static Widget face(BuildContext context, IconData icon, {AppTone tone = AppTone.neutral, bool off = false}) {
    final c = context.colors;
    final ink = switch (tone) { AppTone.danger => c.danger, AppTone.success => c.kit.ok.ink, _ => c.textDark };
    return Container(
      width: box,
      height: box,
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: tone == AppTone.danger ? c.danger.withValues(alpha: .35) : c.kit.line, width: AppBorder.hairline),
      ),
      child: Icon(icon, size: AppIconSize.sm, color: off ? c.textLight : ink),
    );
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: AppDashSize.glyph, minHeight: AppTouch.min),
        style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
        icon: face(context, icon, tone: tone, off: onTap == null),
      );
}

/// One entry of a [FinMenu] or the hero's ⋮.
SupMenuItem finItem(IconData icon, String label, VoidCallback onTap) => SupMenuItem(icon: icon, label: label, onTap: onTap);

/// A row's ⋮ menu in the same square as [FinSquare].
class FinMenu extends StatelessWidget {
  const FinMenu({super.key, required this.items});

  final List<SupMenuItem> items;

  @override
  Widget build(BuildContext context) => PopupMenuButton<int>(
        tooltip: 'a2_more'.tr,
        padding: EdgeInsets.zero,
        onSelected: (i) => items[i].onTap(),
        itemBuilder: (_) => [
          for (var i = 0; i < items.length; i++)
            PopupMenuItem(
              value: i,
              child: Row(children: [
                Icon(items[i].icon, size: AppIconSize.md),
                AppSpace.gapSm,
                Flexible(child: Text(items[i].label)),
              ]),
            ),
        ],
        child: SizedBox(
          width: AppDashSize.glyph,
          height: AppTouch.min,
          child: Center(child: FinSquare.face(context, Icons.more_vert_rounded)),
        ),
      );
}

/// A setting with its switch: an optional glyph, the title with [badge] beside it, one line, then [below] (fields that
/// belong to it).
class FinSwitchRow extends StatelessWidget {
  const FinSwitchRow({super.key, required this.title, required this.value, required this.onChanged, this.subtitle, this.leading, this.badge, this.below, this.last = false});

  final String title;
  final String? subtitle;
  final bool value, last;
  final ValueChanged<bool>? onChanged;
  final Widget? leading, badge, below;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        MergeSemantics(
          child: Row(children: [
            if (leading != null) ...[leading!, AppSpace.gapSm],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(title, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                  ?badge,
                ]),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.hair),
                  Text(subtitle!, style: AppType.meta(context)),
                ],
              ]),
            ),
            AppSpace.gapSm,
            AppSwitch(value: value, onChanged: onChanged, semanticLabel: title),
          ]),
        ),
        if (below != null) ...[AppSpace.gapSm, below!],
      ]),
    );
  }
}

/// A drawer (wide windows) or bottom sheet (phones): the title, one line and Close; the body; the buttons at the foot,
/// as wide as their labels, the main one first.
class FinSheet extends StatelessWidget {
  const FinSheet({super.key, required this.title, required this.body, this.subtitle, this.actions = const []});

  final String title;
  final String? subtitle;
  final Widget body;
  final List<Widget> actions;

  /// The drawer's width (the reference's 520).
  static const double width = AppWidth.strip + AppSpace.xxl + AppSpace.xl;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final line = BorderSide(color: c.divider, width: AppBorder.hairline);
    final side = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final scroll = SingleChildScrollView(
      padding: EdgeInsets.all(side ? AppSpace.lg : AppSpace.md),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: body,
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: side ? MainAxisSize.max : MainAxisSize.min, children: [
      Container(
        padding: EdgeInsetsDirectional.fromSTEB(side ? AppSpace.lg : AppSpace.md, side ? AppSpace.md : AppSpace.xs, AppSpace.sm, AppSpace.sm),
        decoration: BoxDecoration(border: Border(bottom: line)),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Semantics(header: true, child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context))),
              if (subtitle != null && subtitle!.isNotEmpty) Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
          AppIconButton(icon: Icons.close_rounded, tooltip: 'close'.tr, onPressed: () => Navigator.of(context).maybePop()),
        ]),
      ),
      if (side) Expanded(child: scroll) else Flexible(child: scroll),
      if (actions.isNotEmpty)
        Container(
          padding: EdgeInsets.symmetric(horizontal: side ? AppSpace.lg : AppSpace.md, vertical: AppSpace.sm + AppSpace.hair),
          decoration: BoxDecoration(border: Border(top: line)),
          child: Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: actions),
        ),
    ]);
  }
}

/// Opens a [FinSheet]: a drawer on wide windows, a bottom sheet on phones.
Future<T?> showFinSheet<T>(BuildContext context, WidgetBuilder builder) =>
    showAppSheet<T>(context, builder, mode: AppSheetMode.side, width: FinSheet.width);

/// The tinted summary card on top of a drawer.
class FinTint extends StatelessWidget {
  const FinTint({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sky = c.kit.accent(AppAccent.sky).tint;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [c.cardBg, Color.alphaBlend(sky.withValues(alpha: .6), c.cardBg)],
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
        ),
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: c.kit.line, width: AppBorder.hairline),
        boxShadow: AppElevation.of(context, 1),
      ),
      child: child,
    );
  }
}

/// The dashed "choose a file" area: the mark, the call and the hint; with [child] (a chosen file) it is a plain card.
class FinDrop extends StatelessWidget {
  const FinDrop({super.key, required this.title, required this.onTap, this.hint, this.child});

  final String title;
  final String? hint;
  final VoidCallback onTap;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit.warn;
    final radius = BorderRadius.circular(AppRadius.card);
    return Semantics(
      button: true,
      label: title,
      child: CustomPaint(
        foregroundPainter: child == null ? _DashBox(k.color) : null,
        child: Material(
          color: child == null ? k.tint.withValues(alpha: .5) : c.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: child == null ? BorderSide.none : BorderSide(color: c.kit.line, width: AppBorder.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.all(child == null ? AppSpace.lg : AppSpace.md),
              child: child ??
                  Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: AppDashSize.avatarSm,
                      height: AppDashSize.avatarSm,
                      decoration: BoxDecoration(color: k.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
                      child: Icon(Icons.upload_rounded, color: k.ink),
                    ),
                    AppSpace.gapSm,
                    Text(title, textAlign: TextAlign.center, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                    if (hint != null) ...[const SizedBox(height: AppSpace.xxs), Text(hint!, textAlign: TextAlign.center, style: AppType.meta(context))],
                  ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashBox extends CustomPainter {
  const _DashBox(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppBorder.strong;
    final path = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(.75), const Radius.circular(AppRadius.card)));
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, d + 5), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashBox old) => old.color != color;
}

/// Two fields side by side, under each other on a phone (no LayoutBuilder: it also sits in equal-height rows).
class FinPair extends StatelessWidget {
  const FinPair(this.a, this.b, {super.key, this.always = false});

  final Widget a, b;

  /// Side by side on a phone too (two short numbers).
  final bool always;

  @override
  Widget build(BuildContext context) => always || MediaQuery.sizeOf(context).width >= Breakpoints.mobile
      ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), AppSpace.gapSm, Expanded(child: b)])
      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [a, AppSpace.gapMd, b]);
}

/// A small phone at a large text size: a row's tags go under the name.
bool finTight(BuildContext context) => MediaQuery.sizeOf(context).width < MediaQuery.textScalerOf(context).scale(AppWidth.control - AppSpace.lg);

/// A person in a row: the avatar, the name (with an optional [badge] beside it) and one line.
class FinPerson extends StatelessWidget {
  const FinPerson({super.key, required this.name, this.line, this.url, this.badge, this.ltr = false, this.size = AppDashSize.glyph - AppSpace.xxs});

  final String name;
  final String? line, url;
  final Widget? badge;
  final bool ltr;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(children: [
      AdminAvatar(name: finBareName(name), url: url, size: size),
      const SizedBox(width: AppSpace.sm - AppSpace.hair),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          // the badge goes under a name that fills the line
          Wrap(spacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(name.isEmpty ? '—' : name,
                maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
            ?badge,
          ]),
          if (line != null && line!.isNotEmpty)
            Text(line!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: ltr ? TextDirection.ltr : null,
                textAlign: ltr && Directionality.of(context) == TextDirection.rtl ? TextAlign.right : null,
                style: AppType.meta(context)),
        ]),
      ),
    ]);
  }
}

/// A column of a [FinTable].
class FinCol {
  const FinCol(this.label, {this.flex = 10, this.primary = false});

  final String label;
  final int flex;

  /// The row's name: bold on the table, the card's head on a phone.
  final bool primary;
}

/// The reference's table (`.k-table`, see the file header).
class FinTable extends StatelessWidget {
  const FinTable({
    super.key,
    required this.columns,
    required this.rows,
    required this.cell,
    this.actions,
    this.actionSlots = 1,
    this.onTap,
    this.selected,
    this.tint,
    this.minWidth = AppWidth.strip * 1.4,
  });

  final List<FinCol> columns;
  final int rows;

  /// The cell of row [r], column [c]. A null cell is left out of the phone card.
  final Widget? Function(BuildContext context, int r, int c) cell;

  /// The row's buttons ([FinSquare]s), at the row's end and the card head's end.
  final List<Widget> Function(BuildContext context, int r)? actions;

  /// How many buttons the widest row has (the actions column's width).
  final int actionSlots;
  final ValueChanged<int>? onTap;
  final bool Function(int r)? selected;

  /// A row card's fill on a phone (null = the card surface).
  final Color? Function(int r)? tint;

  /// The width from which the table is a table.
  final double minWidth;

  static const double _slot = AppDashSize.glyph;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final line = BorderSide(color: c.divider, width: AppBorder.hairline);
    Widget styled(Widget w, FinCol col) => DefaultTextStyle.merge(
          style: AppType.label(context).copyWith(color: c.textDark, fontWeight: col.primary ? FontWeight.w700 : FontWeight.w500),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          child: w,
        );
    Widget buttons(int r) => Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.end, children: [
          ...actions!(context, r),
        ]);
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth >= minWidth) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.kit.line, width: AppBorder.hairline))),
            child: Row(children: [
              for (final col in columns)
                Expanded(
                  flex: col.flex,
                  child: Text(col.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600)),
                ),
              if (actions != null) SizedBox(width: _slot * actionSlots),
            ]),
          ),
          for (var r = 0; r < rows; r++)
            Material(
              color: selected?.call(r) ?? false ? c.kit.warmTone.tint.withValues(alpha: .55) : c.cardBg.withValues(alpha: 0),
              borderRadius: AppRadius.controlAll,
              child: InkWell(
                borderRadius: AppRadius.controlAll,
                onTap: onTap == null ? null : () => onTap!(r),
                child: Container(
                  constraints: const BoxConstraints(minHeight: AppTouch.min + AppSpace.sm),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs + AppSpace.hair),
                  decoration: BoxDecoration(border: Border(bottom: line)),
                  child: Row(children: [
                    for (var i = 0; i < columns.length; i++)
                      Expanded(
                        flex: columns[i].flex,
                        child: Padding(
                          padding: const EdgeInsetsDirectional.only(end: AppSpace.xs),
                          child: Align(alignment: AlignmentDirectional.centerStart, child: styled(cell(context, r, i) ?? const Text('—'), columns[i])),
                        ),
                      ),
                    if (actions != null) SizedBox(width: _slot * actionSlots, child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerEnd, child: buttons(r))),
                  ]),
                ),
              ),
            ),
        ]);
      }
      final main = columns.indexWhere((x) => x.primary);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (var r = 0; r < rows; r++) ...[
          if (r > 0) AppSpace.gapSm,
          Material(
            color: tint?.call(r) ?? c.cardBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.tile),
              side: BorderSide(color: c.kit.line, width: AppBorder.hairline),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap == null ? null : () => onTap!(r),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm + AppSpace.hair, vertical: AppSpace.xs),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.xxs),
                    child: Row(children: [
                      Expanded(child: main < 0 ? const SizedBox.shrink() : styled(cell(context, r, main) ?? const Text('—'), columns[main])),
                      if (actions != null) buttons(r),
                    ]),
                  ),
                  for (var i = 0; i < columns.length; i++)
                    if (i != main)
                      if (cell(context, r, i) case final w?) ...[
                        const FinDashLine(),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs + AppSpace.hair),
                          child: Row(children: [
                            Expanded(flex: 2, child: Text(columns[i].label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
                            AppSpace.gapXs,
                            Expanded(flex: 3, child: Align(alignment: AlignmentDirectional.centerEnd, child: styled(w, columns[i]))),
                          ]),
                        ),
                      ],
                ]),
              ),
            ),
          ),
        ],
      ]);
    });
  }
}

/// A dashed hairline.
class FinDashLine extends StatelessWidget {
  const FinDashLine({super.key});

  @override
  Widget build(BuildContext context) =>
      ExcludeSemantics(child: CustomPaint(size: const Size(double.infinity, 1), painter: _DashPainter(context.colors.kit.line)));
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = AppBorder.hairline;
    for (var x = 0.0; x < size.width; x += 6) {
      canvas.drawLine(Offset(x, .5), Offset(x + 3, .5), p);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/// A transfer receipt on ruled paper: what it is, the student's picture (or quiet lines when the server holds none) and
/// the amount at its foot; [onZoom] draws the magnifier on the corner.
class FinReceipt extends StatelessWidget {
  const FinReceipt({super.key, required this.title, this.amount, this.picture, this.onZoom, this.height = AppSpace.xxxl * 2 + AppSpace.lg, this.bars = 3});

  final String title;
  final String? amount;

  /// The picture itself (already zoomable when it should be); null = the quiet lines.
  final Widget? picture;
  final VoidCallback? onZoom;
  final double height;
  final int bars;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const widths = [.75, .45, .62, .4, .66];
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: _RulesPainter(c.divider.withValues(alpha: .7)),
        child: Stack(children: [
          if (picture != null) Positioned.fill(child: picture!),
          if (picture == null)
            Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                AppSpace.gapXs,
                for (var i = 0; i < bars; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.xxs + AppSpace.hair),
                    child: FractionallySizedBox(
                      widthFactor: widths[i % widths.length],
                      child: Container(height: AppSpace.xxs + AppSpace.hair, decoration: BoxDecoration(color: c.kit.line, borderRadius: BorderRadius.circular(AppRadius.pill))),
                    ),
                  ),
              ]),
            ),
          if (amount != null)
            PositionedDirectional(
              start: AppSpace.sm,
              bottom: AppSpace.sm,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
                decoration: BoxDecoration(color: picture == null ? null : c.cardBg.withValues(alpha: .9), borderRadius: AppRadius.chipAll),
                child: Text(amount!, style: AppType.figure(context).copyWith(color: c.kit.ok.ink)),
              ),
            ),
          if (onZoom != null)
            PositionedDirectional(
              end: 0,
              bottom: 0,
              child: IconButton(
                tooltip: t('عرض الإيصال', 'View the receipt'),
                onPressed: onZoom,
                icon: Container(
                  width: AppIconSize.xl,
                  height: AppIconSize.xl,
                  decoration: BoxDecoration(color: c.heroShade.withValues(alpha: .85), borderRadius: BorderRadius.circular(AppRadius.control - AppSpace.hair)),
                  child: Icon(Icons.search_rounded, size: AppIconSize.sm, color: c.onHero),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

class _RulesPainter extends CustomPainter {
  const _RulesPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = AppBorder.hairline;
    for (var y = AppSpace.lg; y < size.height; y += AppSpace.lg - AppSpace.hair) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_RulesPainter old) => old.color != color;
}

/// A drawn book cover (an item without a picture): the title on one of the kit's accents, darker at the spine.
class FinBook extends StatelessWidget {
  const FinBook({super.key, required this.title, this.seed = 0, this.width = AppDashSize.disc});

  final String title;
  final int seed;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const accents = [AppAccent.grape, AppAccent.sky, AppAccent.pink];
    final k = c.kit.accent(accents[seed % accents.length]);
    final base = Color.lerp(k.color, c.heroShade, .18)!;
    return Container(
      width: width,
      height: width * 4 / 3,
      padding: const EdgeInsets.all(AppSpace.xxs + AppSpace.hair),
      alignment: AlignmentDirectional.bottomStart,
      decoration: BoxDecoration(
        borderRadius: AppRadius.chipAll,
        gradient: LinearGradient(begin: AlignmentDirectional.centerStart, end: AlignmentDirectional.centerEnd, stops: const [0, .08, .1, 1], colors: [
          Color.lerp(base, c.heroShade, .35)!,
          Color.lerp(base, c.heroShade, .35)!,
          base,
          Color.lerp(base, c.heroShade, .2)!,
        ]),
        boxShadow: AppElevation.of(context, 2),
      ),
      child: Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.overline(context).copyWith(color: c.onHero, letterSpacing: 0, fontWeight: FontWeight.w700)),
    );
  }
}

/// One row of a [FinTimeline].
typedef FinMoment = ({String when, String title, String? line, AppTone? tone});

/// When (a narrow first column), an optional tone dot, what happened and who, parted by dashed lines.
class FinTimeline extends StatelessWidget {
  const FinTimeline({super.key, required this.items});

  final List<FinMoment> items;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < items.length; i++) ...[
        if (i > 0) const FinDashLine(),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: AppWidth.chip * .52, child: Text(items[i].when, style: AppType.meta(context))),
            if (items[i].tone case final tone?) ...[
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.xxs + AppSpace.hair),
                child: Container(
                  width: AppSpace.xs,
                  height: AppSpace.xs,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: appKitTone(context, tone).color),
                ),
              ),
              AppSpace.gapSm,
            ],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(items[i].title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
                if (items[i].line != null && items[i].line!.isNotEmpty)
                  Text(items[i].line!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              ]),
            ),
          ]),
        ),
      ],
    ]);
  }
}

/// A percent with up to two decimals ("٢٫٤٪" / "2.4%").
String finPct(num? v) => v == null ? '—' : appPercent(v, decimals: 2);

/// A main column with a side card as tall as it on a wide body; the side card under it on a narrow one. The side card
/// scrolls inside itself when it is the taller one (large text).
class FinSide extends StatelessWidget {
  const FinSide({super.key, required this.main, required this.side, this.width = AppWidth.control, this.min = AppWidth.strip * 1.9});

  final Widget main, side;
  final double width, min;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < min) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [main, AppSpace.gapMd, side]);
        }
        return Stack(children: [
          Padding(
            padding: EdgeInsetsDirectional.only(end: width + AppSpace.md),
            child: ConstrainedBox(constraints: const BoxConstraints(minHeight: AppWidth.control), child: main),
          ),
          PositionedDirectional(
            top: 0,
            bottom: 0,
            end: 0,
            width: width,
            child: LayoutBuilder(
              builder: (context, b) => SingleChildScrollView(
                clipBehavior: Clip.none,
                physics: const ClampingScrollPhysics(),
                child: ConstrainedBox(constraints: BoxConstraints(minHeight: b.maxHeight), child: side),
              ),
            ),
          ),
        ]);
      });
}

/// The ink of a text link on a super admin card (the role's accent).
Color supRoleInk(BuildContext context) => supRoleTone(context).ink;

/// A role's name as a tag: the super admin on the warm gradient, an admin and a student in sky, a developer and a
/// teacher in grape, a custom role and a parent in green.
class FinRoleTag extends StatelessWidget {
  const FinRoleTag({super.key, required this.role, required this.label});

  /// super-admin, admin, developer, custom, student, teacher, parent (a role's key or a user's role).
  final String role;
  final String label;

  @override
  Widget build(BuildContext context) {
    final k = context.colors.kit;
    final top = role == 'super-admin' || role == 'super_admin';
    final tone = switch (role) {
      'admin' || 'student' => k.accent(AppAccent.sky),
      'developer' || 'teacher' => k.accent(AppAccent.grape),
      _ => k.ok,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm - AppSpace.hair, vertical: AppSpace.xxs),
      decoration: BoxDecoration(
        color: top ? null : tone.tint,
        gradient: top ? LinearGradient(begin: AlignmentDirectional.centerStart, end: AlignmentDirectional.centerEnd, colors: [k.hotA, k.hotB]) : null,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.overline(context).copyWith(letterSpacing: 0, fontWeight: FontWeight.w700, color: top ? k.hotFg : appInkOn(context, tone.ink, tone.tint))),
    );
  }
}

/// "Type the name to confirm": the label and a dashed red field.
class FinTypeName extends StatelessWidget {
  const FinTypeName({super.key, required this.controller, required this.label, required this.word, this.fieldKey});

  final TextEditingController controller;
  final String label, word;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit.error;
    const none = OutlineInputBorder(borderSide: BorderSide.none, borderRadius: BorderRadius.all(Radius.circular(AppRadius.card)));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(label, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
      AppSpace.gapSm,
      CustomPaint(
        foregroundPainter: _DashBox(k.color.withValues(alpha: .45)),
        child: TextField(
          key: fieldKey,
          controller: controller,
          style: AppType.bodyStrong(context).copyWith(color: k.ink),
          decoration: InputDecoration(
            filled: true,
            fillColor: k.tint.withValues(alpha: .4),
            hintText: word,
            hintStyle: AppType.body(context).copyWith(color: k.ink.withValues(alpha: .45)),
            contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm + AppSpace.hair),
            border: none,
            enabledBorder: none,
            focusedBorder: none,
          ),
        ),
      ),
    ]);
  }
}
