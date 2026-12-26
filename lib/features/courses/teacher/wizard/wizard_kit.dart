// features/courses/teacher/wizard/wizard_kit.dart — the small pieces the course wizard's steps are drawn with
// (Tea1Wizard.dc.html): a section head, a radio option card, a price-plan card, the six code boxes, the week strip,
// a slot row, a review row, the progress band under the hero and the pinned Back / Next bar. All take plain values.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/assistant_quiet.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_steps.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrency, AppCurrencyX;

/// The box of a choice: a chosen one fades from the area tint to the card, with the area's edge and a soft ring.
BoxDecoration wzChoice(BuildContext context, bool on) {
  final c = context.colors;
  final set = AppAreaScope.of(context);
  return BoxDecoration(
    color: c.cardBg,
    gradient: on
        ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c.cardBg, Color.lerp(c.cardBg, set.tint, .6)!])
        : null,
    borderRadius: BorderRadius.circular(AppRadius.tile),
    border: Border.all(color: on ? set.a : c.kit.line, width: AppBorder.strong),
    boxShadow: on ? [BoxShadow(color: set.a.withValues(alpha: .12), spreadRadius: AppSpace.hair)] : null,
  );
}

/// The quiet tint a note sits on.
Color wzSoft(BuildContext context) => Color.lerp(context.colors.cardBg, AppAreaScope.of(context).tint, .6)!;

/// Shows a controller's Latin digits in the app's digits and writes what is typed back in Latin, so the form keeps
/// parsing its own controllers.
class WzDigits {
  WzDigits(this.source) : view = TextEditingController(text: show(source.text)) {
    source.addListener(_down);
    view.addListener(_up);
  }

  final TextEditingController source, view;

  static String show(String s) => AppDigits.arabicIndic ? appDigits(s).replaceAll('.', '٫') : s;

  static List<TextInputFormatter> formatters(int decimals) => [
        AppNumberFormatter(decimals: decimals, negative: false),
        TextInputFormatter.withFunction((_, n) => n.copyWith(text: show(n.text))),
      ];

  void _down() {
    if (AppNumberFormatter.latin(view.text) != source.text) view.text = show(source.text);
  }

  void _up() {
    final t = AppNumberFormatter.latin(view.text);
    if (t != source.text) source.text = t;
  }

  void dispose() {
    source.removeListener(_down);
    view.dispose();
  }
}

/// A step card's head: the glyph in the area ink, the title, [trailing] at the end.
class WzHead extends StatelessWidget {
  const WzHead({super.key, required this.icon, required this.title, this.trailing, this.note});

  final IconData icon;
  final String title;
  final Widget? trailing;

  /// A quiet word after the title ("optional").
  final String? note;

  /// Below this width the trailing piece moves under the title.
  static const double narrow = 260;

  @override
  Widget build(BuildContext context) {
    final set = AppAreaScope.of(context);
    final head = Row(children: [
      Icon(icon, size: AppIconSize.md, color: set.ink),
      const SizedBox(width: AppSpace.xs),
      Expanded(
        child: Semantics(
          header: true,
          child: Text.rich(
            TextSpan(text: title, children: [
              if (note != null) TextSpan(text: '  $note', style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600)),
            ]),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppType.section(context),
          ),
        ),
      ),
    ]);
    final end = trailing;
    if (end == null) return head;
    // the trailing piece (a button, a note) sits at the end of the title's line when it fits, under it when it does not
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < MediaQuery.textScalerOf(context).scale(narrow)) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          head,
          const SizedBox(height: AppSpace.xs),
          Align(alignment: AlignmentDirectional.centerStart, child: end),
        ]);
      }
      return Row(children: [Expanded(child: head), const SizedBox(width: AppSpace.xs), end]);
    });
  }
}

/// A radio card: a title and one line, the radio at the start, the chosen one on the area tint with the area edge.
/// [child] opens under the text (a private course's code).
class WzOption extends StatelessWidget {
  const WzOption({super.key, required this.selected, required this.title, required this.onTap, this.subtitle, this.icon, this.child});

  final bool selected;
  final String title;
  final String? subtitle;
  final IconData? icon;
  final VoidCallback onTap;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final radius = BorderRadius.circular(AppRadius.tile);
    final body = Padding(
      padding: AppSpace.card,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
            size: AppIconSize.lg, color: selected ? set.a : c.kit.line),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Flexible(child: Text(title, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700))),
              if (icon != null) ...[const SizedBox(width: AppSpace.xxs), Icon(icon, size: AppIconSize.sm, color: c.textDark)],
            ]),
            if (subtitle != null) ...[
              const SizedBox(height: AppSpace.xxs),
              Text(subtitle!, style: AppType.meta(context)),
            ],
            if (child != null) ...[const SizedBox(height: AppSpace.sm), child!],
          ]),
        ),
      ]),
    );
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: AnimatedContainer(
        duration: AppMotion.of(context).fast,
        decoration: wzChoice(context, selected),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(borderRadius: radius, onTap: onTap, child: body),
        ),
      ),
    );
  }
}

/// One subscription plan: its name and a tag (Main / Optional), the price field, the per-month line and the "default
/// plan" radio.
class WzPlan extends StatelessWidget {
  const WzPlan({
    super.key,
    required this.title,
    required this.tag,
    required this.field,
    required this.isDefault,
    required this.onDefault,
    this.hint = '',
    this.main = false,
  });

  final String title, tag, hint;
  final bool main, isDefault;
  final Widget field;
  final VoidCallback onDefault;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    return AnimatedContainer(
      duration: AppMotion.of(context).fast,
      padding: AppSpace.card,
      decoration: wzChoice(context, isDefault),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: Text(title, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700))),
          const SizedBox(width: AppSpace.xs),
          AppStatusBadge(label: tag, tone: main ? AppTone.brand : AppTone.neutral, dense: true),
        ]),
        const SizedBox(height: AppSpace.sm),
        field,
        if (hint.isNotEmpty) ...[const SizedBox(height: AppSpace.xs), Text(hint, style: AppType.meta(context))],
        const SizedBox(height: AppSpace.xs),
        Semantics(
          button: true,
          selected: isDefault,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.chip),
            onTap: onDefault,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Row(children: [
                Icon(isDefault ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                    size: AppIconSize.lg, color: isDefault ? set.a : c.kit.line),
                const SizedBox(width: AppSpace.xs),
                Expanded(
                  child: Text('t1_wz_default_plan'.tr,
                      style: AppType.label(context).copyWith(color: isDefault ? set.ink : c.textMedium, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// The six boxes of an entry code (empty boxes while it is shorter).
class WzCodeBoxes extends StatelessWidget {
  const WzCodeBoxes({super.key, required this.code, this.focused = false});

  final String code;
  final bool focused;

  static const int length = 6;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    // boxes read left to right in either language: a code is digits, not text
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(children: [
        for (var i = 0; i < length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpace.xs),
          Expanded(
            child: AspectRatio(
              aspectRatio: 0.85,
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.cardBg,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  border: Border.all(color: focused && i == code.length ? set.a : c.kit.line, width: AppBorder.strong),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(i < code.length ? appDigits(code[i]) : '', style: AppType.figure(context)),
                ),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}

/// The seven weekdays in the language's order; a day with a slot is filled and shows its time.
class WzWeekStrip extends StatelessWidget {
  const WzWeekStrip({super.key, required this.days});

  /// (name, time or null) in display order.
  final List<(String, String?)> days;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    // Tea1Wizard: tall day tiles; a day with a class on the area gradient with its time in a glass pill, an empty
    // day on the input well with a dashed edge
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (var i = 0; i < days.length; i++) ...[
        if (i > 0) const SizedBox(width: AppSpace.xs),
        Expanded(
          child: Semantics(
            label: days[i].$2 == null ? days[i].$1 : '${days[i].$1} ${days[i].$2}',
            excludeSemantics: true,
            child: () {
              final on = days[i].$2 != null;
              final tile = Container(
                constraints: const BoxConstraints(minHeight: AppTouch.primary * 1.8),
                padding: const EdgeInsets.symmetric(vertical: AppSpace.sm, horizontal: AppSpace.xxs),
                decoration: BoxDecoration(
                  gradient: on ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [set.a, set.b]) : null,
                  color: on ? null : c.inputBg,
                  borderRadius: BorderRadius.circular(AppRadius.tile),
                  boxShadow: on ? AppShadow.card(context) : null,
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(days[i].$1,
                        maxLines: 1,
                        style: AppType.label(context).copyWith(color: on ? c.onHero : c.textMedium, fontWeight: on ? FontWeight.w700 : FontWeight.w500)),
                  ),
                  if (on) ...[
                    const SizedBox(height: AppSpace.xs),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
                      decoration: BoxDecoration(color: c.onHero.withValues(alpha: .2), borderRadius: BorderRadius.circular(AppRadius.pill)),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(days[i].$2!, maxLines: 1, style: AppType.meta(context).copyWith(color: c.onHero, fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ],
                ]),
              );
              return on ? tile : WzDashedBox(child: tile);
            }(),
          ),
        ),
      ],
    ]);
  }
}

/// A weekly slot: the day in a tinted box, the range, the length, edit and delete.
class WzSlotRow extends StatelessWidget {
  const WzSlotRow({super.key, required this.day, required this.range, required this.length, required this.onEdit, required this.onDelete});

  final String day, range, length;
  final VoidCallback onEdit, onDelete;

  /// Below this width the buttons drop under the text.
  static const double narrow = 290;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    Widget action(IconData icon, String label, VoidCallback tap, Color color) => Semantics(
          button: true,
          label: label,
          child: Tooltip(
            message: label,
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.control),
              onTap: tap,
              child: Container(
                width: AppTouch.min,
                height: AppTouch.min,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  border: Border.all(color: c.kit.line, width: AppBorder.strong),
                ),
                child: Icon(icon, size: AppIconSize.md, color: color),
              ),
            ),
          ),
        );
    final dayBox = Container(
      constraints: const BoxConstraints(minWidth: AppTouch.primary + AppSpace.md),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm),
      decoration: BoxDecoration(color: set.tint, borderRadius: BorderRadius.circular(AppRadius.control)),
      child: Text(day, maxLines: 1, textAlign: TextAlign.center, style: AppType.label(context).copyWith(color: set.ink, fontWeight: FontWeight.w600)),
    );
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(range, maxLines: 1, style: AppType.tileTitle(context))),
      Text(length, style: AppType.meta(context)),
    ]);
    final edit = action(Icons.edit_outlined, 't1_wz_edit'.tr, onEdit, c.textMedium);
    final del = action(Icons.delete_outline_rounded, 't1_wz_delete'.tr, onDelete, c.danger);
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
      ),
      // one line when it fits; on a narrow card the two buttons drop under the text
      child: LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < MediaQuery.textScalerOf(context).scale(narrow)) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [dayBox, const SizedBox(width: AppSpace.sm), Expanded(child: text)]),
            const SizedBox(height: AppSpace.xs),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [edit, const SizedBox(width: AppSpace.xs), del]),
          ]);
        }
        return Row(children: [
          dayBox,
          const SizedBox(width: AppSpace.sm),
          Expanded(child: text),
          const SizedBox(width: AppSpace.xs),
          edit,
          const SizedBox(width: AppSpace.xs),
          del,
        ]);
      }),
    );
  }
}

/// A review row: the step's glyph, its name, what was entered, and "Edit".
class WzSummaryRow extends StatelessWidget {
  const WzSummaryRow({super.key, required this.icon, required this.label, required this.text, required this.onEdit, this.ok});

  final IconData icon;
  final String label, text;
  final VoidCallback onEdit;

  /// null: no mark; false: the step still needs something.
  final bool? ok;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.tile);
    return Semantics(
      button: true,
      label: '$label: $text. ${'t1_wz_edit'.tr}',
      excludeSemantics: true,
      child: Material(
        color: c.cardBg,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: ok == false ? c.kit.warn.color.withValues(alpha: .6) : c.kit.line, width: AppBorder.strong)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onEdit,
          child: Padding(
            padding: AppSpace.card,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              AppIconBox(icon: icon),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(label, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: AppSpace.xxs),
                  Text(text, maxLines: 4, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                ]),
              ),
              const SizedBox(width: AppSpace.xs),
              Text('t1_wz_edit'.tr, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A choice card of the first step (the kind of program, how it is taught, where it happens): its sign in a rounded
/// tile, the name and one line, at least two primary touch heights tall. The chosen one: a 2 px primary edge on an 8 %
/// primary fill, with a tick at the top end. [onTap] null: the choice is closed (a course with students cannot become
/// or stop being a Quran program).
class WzKindCard extends StatelessWidget {
  const WzKindCard({super.key, required this.icon, required this.title, required this.subtitle, required this.selected, this.onTap});

  final IconData icon;
  final String title, subtitle;
  final bool selected;
  final VoidCallback? onTap;

  /// The sign's tile.
  static const double disc = AppSpace.xxl;

  /// The card's least height: two primary touch targets.
  static const double minHeight = AppTouch.primary * 2;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.tile);
    final sign = AnimatedContainer(
      duration: AppMotion.of(context).fast,
      width: disc,
      height: disc,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.control),
        color: selected ? c.primary : c.primary.withValues(alpha: .08),
      ),
      child: Icon(icon, size: AppIconSize.lg, color: selected ? c.onHero : c.primary),
    );
    final body = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding: AppSpace.card,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            sign,
            const Spacer(),
            AnimatedSwitcher(
              duration: AppMotion.of(context).fast,
              child: Icon(
                selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                key: ValueKey(selected),
                size: AppIconSize.lg,
                color: selected ? c.primary : c.kit.line,
              ),
            ),
          ]),
          const SizedBox(height: AppSpace.sm),
          Text(title, style: AppType.section(context).copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: AppSpace.xxs),
          Text(subtitle, style: AppType.meta(context)),
        ]),
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      inMutuallyExclusiveGroup: true,
      child: Opacity(
        opacity: onTap == null && !selected ? .5 : 1,
        child: AnimatedContainer(
          duration: AppMotion.of(context).fast,
          decoration: BoxDecoration(
            color: selected ? Color.alphaBlend(c.primary.withValues(alpha: .08), c.cardBg) : c.cardBg,
            borderRadius: radius,
            border: Border.all(color: selected ? c.primary : c.kit.line, width: selected ? AppBorder.focus : AppBorder.strong),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(borderRadius: radius, onTap: onTap, child: body),
          ),
        ),
      ),
    );
  }
}

/// A folded card of the review's "More options": its glyph, name and what it holds; a tap opens [child] under it.
/// [warn]: something in it stops the save (the head says so in the warning tone).
class WzFold extends StatelessWidget {
  const WzFold({
    super.key,
    required this.icon,
    required this.title,
    required this.summary,
    required this.open,
    required this.onToggle,
    required this.child,
    this.warn = false,
  });

  final IconData icon;
  final String title, summary;
  final bool open, warn;
  final VoidCallback onToggle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final motion = AppMotion.of(context);
    final radius = BorderRadius.circular(AppRadius.tile);
    final edge = warn ? c.kit.warn.color.withValues(alpha: .6) : (open ? AppAreaScope.of(context).a.withValues(alpha: .45) : c.kit.line);
    return Material(
      color: c.cardBg,
      shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: edge, width: AppBorder.strong)),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Semantics(
          button: true,
          expanded: open,
          label: '$title: $summary',
          excludeSemantics: true,
          child: InkWell(
            onTap: onToggle,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Padding(
                padding: AppSpace.card,
                child: Row(children: [
                  AppIconBox(icon: icon, tone: warn ? c.kit.warn : null),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(title, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: AppSpace.xxs),
                      Text(summary, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                    ]),
                  ),
                  const SizedBox(width: AppSpace.xs),
                  AnimatedRotation(
                    turns: open ? .5 : 0,
                    duration: motion.base,
                    curve: Curves.easeOutCubic,
                    child: Icon(Icons.expand_more_rounded, size: AppIconSize.lg, color: c.textMedium),
                  ),
                ]),
              ),
            ),
          ),
        ),
        // the body unrolls from under the head (a size transition, so a parent that measures twice stays calm)
        AnimatedSwitcher(
          duration: motion.base,
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, a) => SizeTransition(sizeFactor: a, axisAlignment: -1, child: FadeTransition(opacity: a, child: child)),
          child: open
              ? Container(
                  key: const ValueKey('open'),
                  decoration: BoxDecoration(border: Border(top: BorderSide(color: c.kit.line, width: AppBorder.hairline))),
                  padding: AppSpace.card,
                  child: child,
                )
              : const SizedBox(key: ValueKey('closed'), width: double.infinity),
        ),
      ]),
    );
  }
}

/// The band under the hero's title: "Step 1 of 7: Basics", "Next: Pricing" and the progress bar.
class WzBand extends StatelessWidget {
  const WzBand({super.key, required this.step});

  final CourseWizardStep step;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w600);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Wrap(alignment: WrapAlignment.spaceBetween, spacing: AppSpace.sm, runSpacing: AppSpace.xxs, children: [
        Text(wizardStepLine(step), style: style),
        Text(wizardNextLine(step), style: style.copyWith(color: c.onHero.withValues(alpha: 0.72), fontWeight: FontWeight.w500)),
      ]),
      const SizedBox(height: AppSpace.xs),
      Semantics(
        label: wizardStepLine(step),
        excludeSemantics: true,
        child: AppProgressBar(value: (step.index + 1).toDouble(), max: CourseWizardStep.values.length.toDouble(), height: AppSpace.xs, color: c.onHero, track: c.onHero.withValues(alpha: 0.24)),
      ),
    ]);
  }
}

/// The bar pinned under the scroll: [secondary] buttons then the [primary] one, on paper under a hairline.
class WzBar extends StatelessWidget {
  const WzBar({super.key, required this.primary, this.secondary = const []});

  final Widget primary;
  final List<Widget> secondary;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bottom = MediaQuery.of(context).padding.bottom;
    return AssistantQuiet(child: Container(
      padding: EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.sm + bottom),
      decoration: BoxDecoration(color: c.cardBg, border: Border(top: BorderSide(color: c.divider, width: AppBorder.hairline))),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: AppWidth.wide.inside(MediaQuery.of(context).size.width)),
          child: Row(children: [
            for (final s in secondary) ...[s, const SizedBox(width: AppSpace.sm)],
            Expanded(flex: 2, child: primary),
          ]),
        ),
      ),
    ));
  }
}

/// A number field with its unit at the end ("450  SAR", "15  %", "10  days"); [big] sets the figure large (a plan's
/// price).
class WzUnitField extends StatefulWidget {
  const WzUnitField({
    super.key,
    required this.controller,
    required this.label,
    required this.unit,
    this.decimals = false,
    this.big = false,
    this.validator,
  });

  final TextEditingController controller;

  /// What a screen reader says (the field shows no label of its own).
  final String label;
  final String unit;
  final bool decimals, big;

  /// Gets the Latin digits.
  final FormFieldValidator<String>? validator;

  @override
  State<WzUnitField> createState() => _WzUnitFieldState();
}

class _WzUnitFieldState extends State<WzUnitField> {
  late WzDigits _d = WzDigits(widget.controller);

  @override
  void didUpdateWidget(WzUnitField old) {
    super.didUpdateWidget(old);
    if (!identical(old.controller, widget.controller)) {
      _d.dispose();
      _d = WzDigits(widget.controller);
    }
  }

  @override
  void dispose() {
    _d.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = widget.big ? AppType.section(context).copyWith(fontWeight: FontWeight.w700) : AppType.bodyStrong(context);
    final edge = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.control),
      borderSide: BorderSide(color: c.kit.line, width: AppBorder.strong),
    );
    return Semantics(
      label: widget.label,
      textField: true,
      child: TextFormField(
        controller: _d.view,
        validator: widget.validator == null ? null : (v) => widget.validator!(v == null ? null : AppNumberFormatter.latin(v)),
        keyboardType: TextInputType.numberWithOptions(decimal: widget.decimals),
        inputFormatters: WzDigits.formatters(widget.decimals ? 2 : 0),
        style: style,
        decoration: InputDecoration(
          filled: true,
          fillColor: c.cardBg,
          border: edge,
          enabledBorder: edge,
          focusedBorder: edge.copyWith(borderSide: BorderSide(color: AppAreaScope.of(context).a, width: AppBorder.focus)),
          suffixText: appDigits(widget.unit),
          suffixStyle: AppType.meta(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

/// A compact stepper: minus, the figure (typed or stepped), plus.
class WzStepper extends StatefulWidget {
  const WzStepper({super.key, required this.controller, required this.label, this.decimals = 0});

  final TextEditingController controller;
  final String label;
  final int decimals;

  @override
  State<WzStepper> createState() => _WzStepperState();
}

class _WzStepperState extends State<WzStepper> {
  late final WzDigits _d = WzDigits(widget.controller);

  static const double _box = 40, _field = 64;

  @override
  void dispose() {
    _d.dispose();
    super.dispose();
  }

  void _step(int by) {
    final v = (double.tryParse(widget.controller.text) ?? 0) + by;
    widget.controller.text = appNumberText(v < 0 ? 0 : v, widget.decimals);
  }

  Widget _button(BuildContext context, IconData icon, String label, VoidCallback onTap) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: '$label ${widget.label}',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.control),
        onTap: onTap,
        child: SizedBox.square(
          dimension: AppTouch.min,
          child: Center(
            child: Container(
              width: _box,
              height: _box,
              decoration: BoxDecoration(
                color: c.cardBg,
                borderRadius: BorderRadius.circular(AppRadius.control),
                border: Border.all(color: c.kit.line, width: AppBorder.strong),
              ),
              child: Icon(icon, size: AppIconSize.md, color: c.textDark),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ar = AppConfig.lang == 'ar';
    return Row(mainAxisSize: MainAxisSize.min, children: [
      _button(context, Icons.remove_rounded, ar ? 'أنقص' : 'Less', () => _step(-1)),
      SizedBox(
        width: _field,
        child: Semantics(
          label: widget.label,
          textField: true,
          child: TextField(
            controller: _d.view,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.numberWithOptions(decimal: widget.decimals > 0),
            inputFormatters: WzDigits.formatters(widget.decimals),
            style: AppType.section(context).copyWith(fontWeight: FontWeight.w700),
            decoration: const InputDecoration(
              filled: false,
              isDense: true,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(vertical: AppSpace.xs),
            ),
          ),
        ),
      ),
      _button(context, Icons.add_rounded, ar ? 'زد' : 'More', () => _step(1)),
    ]);
  }
}

/// The currency as a compact dropdown at the end of the plans' head ("Saudi riyal (SAR)").
class WzCurrencyMenu extends StatelessWidget {
  const WzCurrencyMenu({super.key, required this.selected, required this.onChanged});

  final AppCurrency selected;
  final ValueChanged<AppCurrency> onChanged;

  static String _name(AppCurrency cur) => '${cur.labelKey.tr} (${cur.code})';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PopupMenuButton<AppCurrency>(
      key: const ValueKey('wizard.currency'),
      tooltip: 'currency_label'.tr,
      initialValue: selected,
      onSelected: onChanged,
      color: c.cardBg,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.cardAll, side: BorderSide(color: c.divider, width: AppBorder.hairline)),
      itemBuilder: (_) => [for (final cur in AppCurrency.values) PopupMenuItem(value: cur, child: Text(_name(cur)))],
      child: Container(
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
        decoration: BoxDecoration(
          color: c.cardBg,
          borderRadius: BorderRadius.circular(AppRadius.control),
          border: Border.all(color: c.kit.line, width: AppBorder.strong),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: Text(_name(selected),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: AppSpace.sm),
          Icon(Icons.expand_more_rounded, size: AppIconSize.md, color: c.textDark),
        ]),
      ),
    );
  }
}

/// Three equal pieces across from [from] px (the plans), one under the other below it.
class WzThree extends StatelessWidget {
  const WzThree({super.key, required this.children});

  final List<Widget> children;

  /// The narrowest box that takes three across.
  static const double from = 600;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < from) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.sm), children[i]],
          ]);
        }
        // start-aligned, not stretched: a text field's intrinsic height is not its laid-out height
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(width: AppSpace.sm), Expanded(child: children[i])],
        ]);
      });
}

/// A soft note on the area tint with an info glyph (under the plans).
class WzNote extends StatelessWidget {
  const WzNote({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final set = AppAreaScope.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
      decoration: BoxDecoration(color: wzSoft(context), borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ExcludeSemantics(child: Icon(Icons.info_outline_rounded, size: AppIconSize.md, color: set.ink)),
        const SizedBox(width: AppSpace.sm),
        Expanded(child: Text(text, style: AppType.label(context).copyWith(color: context.colors.textDark, fontWeight: FontWeight.w500))),
      ]),
    );
  }
}

/// A rounded dashed outline around [child] (the "add" buttons and the empty week days of Tea1Wizard).
class WzDashedBox extends StatelessWidget {
  const WzDashedBox({super.key, required this.child, this.color, this.radius = AppRadius.tile});

  final Widget child;
  final Color? color;
  final double radius;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(foregroundPainter: _DashedOutline(color ?? context.colors.kit.line, radius), child: child);
}

class _DashedOutline extends CustomPainter {
  _DashedOutline(this.color, this.radius);

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(AppBorder.strong / 2);
    final path = Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppBorder.strong;
    const dash = AppSpace.xs, gap = AppSpace.xxs;
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += dash + gap) {
        canvas.drawPath(m.extractPath(d, (d + dash).clamp(0, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedOutline old) => old.color != color || old.radius != radius;
}

/// The full-width dashed "+ Add …" button under a list (tools, prerequisites, certificates).
class WzAddButton extends StatelessWidget {
  const WzAddButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final set = AppAreaScope.of(context);
    final radius = BorderRadius.circular(AppRadius.tile);
    return Semantics(
      button: true,
      child: WzDashedBox(
        color: set.a.withValues(alpha: .45),
        child: Material(
          color: set.tint.withValues(alpha: .5),
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.add_rounded, size: AppIconSize.md, color: set.ink),
                  const SizedBox(width: AppSpace.xs),
                  Flexible(child: Text(label, style: AppType.label(context).copyWith(color: set.ink, fontWeight: FontWeight.w700))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One item of a list the teacher builds (a tool, a prerequisite, a certificate): a glyph, the text and a remove ×.
class WzItemRow extends StatelessWidget {
  const WzItemRow({super.key, required this.icon, required this.text, required this.onRemove});

  final IconData icon;
  final String text;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsetsDirectional.only(start: AppSpace.md, end: AppSpace.xxs),
      constraints: const BoxConstraints(minHeight: AppTouch.min + AppSpace.xs),
      decoration: BoxDecoration(
        color: c.inputBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
      ),
      child: Row(children: [
        ExcludeSemantics(child: Icon(icon, size: AppIconSize.md, color: c.textMedium)),
        const SizedBox(width: AppSpace.sm),
        Expanded(child: Text(text, style: AppType.label(context).copyWith(color: c.textDark))),
        IconButton(
          tooltip: '${'remove'.tr} $text',
          onPressed: onRemove,
          icon: Icon(Icons.close_rounded, size: AppIconSize.md, color: c.textMedium),
        ),
      ]),
    );
  }
}

/// A topic word: a pill on the area tint with a remove ×.
class WzTagPill extends StatelessWidget {
  const WzTagPill({super.key, required this.text, required this.onRemove});

  final String text;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final set = AppAreaScope.of(context);
    final radius = BorderRadius.circular(AppRadius.pill);
    return Material(
      color: set.tint,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onRemove,
        child: Semantics(
          button: true,
          label: '${'remove'.tr} $text',
          excludeSemantics: true,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(child: Text(text, style: AppType.label(context).copyWith(color: set.ink))),
                const SizedBox(width: AppSpace.xs),
                Icon(Icons.close_rounded, size: AppIconSize.sm, color: set.ink),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A small paper preview of the course certificate: a double gold frame, the certificate's name in the display face
/// and "completed the course …" under a rule, with a seal at the corner.
class WzCertPreview extends StatelessWidget {
  const WzCertPreview({super.key, required this.title, required this.course});

  final String title;
  final String course;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final gold = c.kit.accent(AppAccent.sun).color;
    final set = AppAreaScope.of(context);
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.all(AppSpace.xxs),
        decoration: BoxDecoration(
          color: c.cardBg,
          borderRadius: BorderRadius.circular(AppRadius.tile),
          border: Border.all(color: gold, width: AppBorder.focus),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.xl),
          decoration: BoxDecoration(
            color: Color.alphaBlend(gold.withValues(alpha: .05), c.cardBg),
            borderRadius: BorderRadius.circular(AppRadius.tile - AppSpace.xxs),
            border: Border.all(color: gold.withValues(alpha: .5), width: AppBorder.strong),
          ),
          child: Stack(clipBehavior: Clip.none, children: [
            Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: AppType.headline(context).copyWith(color: set.ink)),
              const SizedBox(height: AppSpace.sm),
              Center(child: SizedBox(width: AppWidth.control / 2, child: Divider(color: gold, thickness: AppBorder.strong))),
              const SizedBox(height: AppSpace.xs),
              if (course.isNotEmpty)
                Text('${'t1_wz_cert_done'.tr} $course', textAlign: TextAlign.center, style: AppType.meta(context)),
            ]),
            PositionedDirectional(
              start: -AppSpace.sm,
              bottom: -AppSpace.lg,
              child: Container(
                width: AppIconSize.lg + AppSpace.md,
                height: AppIconSize.lg + AppSpace.md,
                decoration: BoxDecoration(shape: BoxShape.circle, color: gold, border: Border.all(color: c.cardBg, width: AppBorder.focus)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
