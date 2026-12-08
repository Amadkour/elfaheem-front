// lib/features/parent/parent_report_widgets.dart
// Visual building blocks of the parent report, in the Warm Editorial kit (no chart package):
//   PlSection        a paper card with an editorial title and one plain line under it
//   PlInsightTile    one finding: a tone well and the sentence
//   PlBarRow         label · bar (fills once) · value
//   PlWeekdayStrip   seven day squares whose depth is the activity
library;


import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppFill;

import 'pa_kit.dart';
import 'parent_widgets.dart';

// ── colours by meaning ────────────────────────────────────────────────────────
Color plTierColor(BuildContext context, String tier) {
  final c = context.colors;
  switch (tier) {
    case 'excellent':
      return c.success;
    case 'good':
      return c.primary;
    case 'fair':
      return c.warning;
    case 'attention':
      return c.danger;
    default:
      return c.textLight;
  }
}

Color plLevelColor(BuildContext context, String level) {
  final c = context.colors;
  return level == 'good' ? c.success : (level == 'warn' ? c.warning : c.primary);
}

IconData plLevelIcon(String level) =>
    level == 'good' ? Icons.check_circle_rounded : (level == 'warn' ? Icons.warning_amber_rounded : Icons.info_rounded);

/// Percent colour: green ≥ 75, blue ≥ 50, orange ≥ 30, red below.
Color plPctColor(BuildContext context, num v) {
  final c = context.colors;
  return v >= 75 ? c.success : (v >= 50 ? c.primary : (v >= 30 ? c.warning : c.danger));
}

// ═════════════════════════════════════════════════════════════════════════════
//  Section card with a one-line plain explanation
// ═════════════════════════════════════════════════════════════════════════════
class PlSection extends StatelessWidget {
  const PlSection({super.key, required this.icon, required this.title, this.hint, required this.child, this.trailing, this.flush = false});

  /// No gap of its own under the card (a page that spaces its cards itself).
  final bool flush;

  final IconData icon;
  final String title;
  final String? hint;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    // the redesign's section head (Pa2Reports): the icon box, the title and its line under it, then the body
    return AppCard(
      margin: flush ? null : const EdgeInsets.only(bottom: AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          paIconBox(icon),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(header: true, child: Text(title, style: AppType.section(context))),
              if (hint != null) Text(hint!, style: AppType.meta(context)),
            ]),
          ),
          ?trailing,
        ]),
        const SizedBox(height: AppSpace.md),
        child,
      ]),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Insight row
// ═════════════════════════════════════════════════════════════════════════════
class PlInsightTile extends StatelessWidget {
  const PlInsightTile({super.key, required this.level, required this.text, this.icon});

  final String level, text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    // a tinted tile: green is good news, the warning tone wants a look (Pa2Reports "أهم الملاحظات")
    final kit = context.colors.kit;
    final tone = switch (level) { 'good' => kit.ok, 'warn' || 'bad' => kit.warn, _ => kit.primaryTone };
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: Row(children: [
        Container(
          width: AppSpace.xxl - AppSpace.sm,
          height: AppSpace.xxl - AppSpace.sm,
          decoration: BoxDecoration(color: context.colors.cardBg, borderRadius: BorderRadius.circular(AppRadius.glyph)),
          child: Icon(icon ?? plLevelIcon(level), size: AppIconSize.sm, color: tone.ink),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(child: Text(text, style: AppType.row(context).copyWith(color: tone.ink, fontWeight: FontWeight.w600))),
      ]),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Horizontal bar row  (label · bar · value)
// ═════════════════════════════════════════════════════════════════════════════
class PlBarRow extends StatelessWidget {
  const PlBarRow({super.key, required this.icon, required this.label, required this.fraction, required this.value, this.color, this.highlight = false});

  final IconData icon;
  final String label, value;
  final double fraction; // 0..1
  final Color? color;
  final bool highlight;

  static const double _labelWidth = AppSpace.xxxl + AppSpace.md;
  static const double _valueWidth = AppSpace.xl + AppSpace.xs;
  static const double _bar = AppSpace.xs + AppBorder.focus;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final col = color ?? c.primary;
    final fill = highlight ? col : Color.alphaBlend(col.withValues(alpha: 0.45), c.cardBg);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs + AppBorder.hairline),
      child: Row(children: [
        Icon(icon, size: AppIconSize.sm, color: highlight ? appInk(context, col) : c.textLight),
        const SizedBox(width: AppSpace.xs),
        SizedBox(
          width: _labelWidth,
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: AppType.label(context).copyWith(color: c.textDark, fontWeight: highlight ? FontWeight.w600 : FontWeight.w400)),
        ),
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            return Container(
              height: _bar,
              alignment: AlignmentDirectional.centerStart,
              decoration: BoxDecoration(color: appTintOn(context, col), borderRadius: BorderRadius.circular(AppRadius.pill)),
              child: AppFill(
                value: fraction.clamp(0.0, 1.0).toDouble(),
                builder: (_, v) => Container(
                  width: box.maxWidth * v,
                  height: _bar,
                  decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(AppRadius.pill)),
                ),
              ),
            );
          }),
        ),
        const SizedBox(width: AppSpace.xs),
        SizedBox(
          width: _valueWidth,
          child: Text(value, textAlign: TextAlign.end, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600, fontFeatures: const [FontFeature.tabularFigures()])),
        ),
      ]),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Weekday strip (7 squares whose depth = activity)
// ═════════════════════════════════════════════════════════════════════════════
const _dayAr = ['إثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة', 'سبت', 'أحد'];
const _dayEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String plDayName(int weekday0) => (plIsAr ? _dayAr : _dayEn)[weekday0 % 7]; // Monday = 0

class PlWeekdayStrip extends StatelessWidget {
  const PlWeekdayStrip({super.key, required this.counts, required this.weekStart});

  final List<int> counts; // Monday = 0
  final int weekStart;

  static const double _cell = AppSpace.xl + AppSpace.xxs;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final maxV = counts.fold<int>(0, (a, b) => a > b ? a : b);
    final order = [for (var i = 0; i < 7; i++) (weekStart + i) % 7];
    return Row(children: [
      for (final d in order)
        Expanded(
          child: Builder(builder: (context) {
            final share = maxV == 0 ? 0.0 : counts[d] / maxV;
            // the depth of the primary over the card: an empty day is the input well, the busiest the full primary
            final fill = counts[d] == 0 ? c.inputBg : Color.alphaBlend(c.primary.withValues(alpha: 0.2 + 0.8 * share), c.cardBg);
            return Column(children: [
              Container(
                height: _cell,
                margin: const EdgeInsets.symmetric(horizontal: AppBorder.focus),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(AppRadius.chip)),
                child: counts[d] == 0
                    ? null
                    : Text(appNumber(counts[d]), style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: appInkOnFill(context, fill))),
              ),
              const SizedBox(height: AppSpace.xxs),
              Text(plDayName(d), style: AppType.overline(context).copyWith(fontWeight: FontWeight.w400, letterSpacing: 0), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]);
          }),
        ),
    ]);
  }
}

