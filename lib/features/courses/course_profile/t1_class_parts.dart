// lib/features/courses/course_profile/t1_class_parts.dart
//
// The small pieces the teacher's course and Class screens of the redesign share (Tea1Course / Tea1Class.dc.html), from
// plain values. The accent is the area's own role set ([AppAreaScope]), never a fixed colour. Restrained motion only:
//
//   ClColumns(main:, side:)                               the reference's `1fr 340px` grid (a phone: one column)
//   ClHalves(a, b)                                        two equal cards (a phone: one under the other)
//   ClOptionCard(title:, subtitle:, selected:, onTap:)   a radio option on a card (archive access, section mode)
//   ClNote(icon:, title:, text:)                          the tinted "what can this do?" card
//   ClCallout(icon:, text:, action:)                      one tinted line with an optional small action
//   ClCountChip('4')                                      the count beside a card's title
//   ClToggleRow(title:, subtitle:, value:, onChanged:)   a switch row with a hairline under it
//   ClSettingsBox(children)                               a bordered box of setting rows, dashed lines between them
//   ClSettingRow(title:, subtitle:, trailing:)            one of its rows
//   ClStepper(value:, onChanged:, text:)                  − value +
//   ClDashedButton(label:, onTap:)                        "add …" under a list
//   ClDashRule()                                          the dashed line between rows
//   ClLink(label:, onPressed:)                            a card head's text link ("كل الحصص")
//   ClStatTile(value:, label:, tone:)                     a light figure tile
//   ClLink(label:, onPressed:)                            the text link of a card's head
//   ClTag('today', tone)                                  a small tinted word
//   ClBoxButton(icon:, tooltip:, onTap:)                 a row's small boxed icon button
//   ClField / ClLabel(label:, note:)                      a field, its label and the quiet "optional" beside it
//   ClBoxRow(lead:, title:, subtitle:, trailing:)         a bordered row of a drawer (a guest, a link)
//   ClSheet(title:, children:, footer:)                   a drawer / dialog with its buttons held at the bottom
//   ClStepHead(number:, title:)                           a numbered step
//   ClHead(title:, trailing:)                             a card's title row
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/kit_palette.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppPressScale;
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;

/// The gap between the cards of these pages (18 in the reference; 14 on a phone).
double clGap(BuildContext context) => MediaQuery.sizeOf(context).width < Breakpoints.mobile ? AppSpace.sm + AppSpace.xxs / 2 : AppSpace.md + AppSpace.xxs / 2;

Widget _stack(BuildContext context, List<Widget> ws) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, w) in ws.indexed) ...[if (i > 0) SizedBox(height: clGap(context)), w],
    ]);

/// The main column and the 340 px side column; below [from] one column, the main side first.
class ClColumns extends StatelessWidget {
  const ClColumns({super.key, required this.main, required this.side, this.from = 860, this.sideFirst = false});

  final List<Widget> main, side;
  final double from;

  /// One column: the side cards come first (the announcements' composer).
  final bool sideFirst;

  static const double sideWidth = 340;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        if (side.isEmpty || main.isEmpty || box.maxWidth < from) {
          return _stack(context, sideFirst ? [...side, ...main] : [...main, ...side]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: _stack(context, main)),
          SizedBox(width: clGap(context)),
          SizedBox(width: sideWidth, child: _stack(context, side)),
        ]);
      });
}

/// Two equal columns from [from].
class ClHalves extends StatelessWidget {
  const ClHalves({super.key, required this.start, required this.end, this.from = 860});

  final List<Widget> start, end;
  final double from;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        if (start.isEmpty || end.isEmpty || box.maxWidth < from) return _stack(context, [...start, ...end]);
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: _stack(context, start)),
          SizedBox(width: clGap(context)),
          Expanded(child: _stack(context, end)),
        ]);
      });
}

/// A radio option drawn as a card: the selected one wears the role's edge and its tint.
class ClOptionCard extends StatelessWidget {
  const ClOptionCard({super.key, required this.title, required this.selected, this.subtitle, this.onTap, this.icon});

  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: title,
      child: AppPressScale(
        child: Material(
          color: selected ? Color.alphaBlend(set.tint.withValues(alpha: .45), c.cardBg) : c.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.nav),
            side: BorderSide(color: selected ? set.mark : c.kit.line, width: AppBorder.strong),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.primary),
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.sm),
                child: Row(children: [
                  ClRadio(selected: selected),
                  AppSpace.gapSm,
                  if (icon != null) ...[
                    Icon(icon, size: AppIconSize.lg, color: selected ? set.ink : c.textLight),
                    AppSpace.gapSm,
                  ],
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
                      if (subtitle != null && subtitle!.isNotEmpty)
                        Text(subtitle!, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textLight)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The reference's radio: a ring, filled with the role's colour around a small dot when chosen.
class ClRadio extends StatelessWidget {
  const ClRadio({super.key, required this.selected, this.tone});

  final bool selected;
  final KitTone? tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mark = (tone ?? AppAreaScope.of(context).tone).color;
    return Container(
      width: AppIconSize.lg - AppBorder.focus,
      height: AppIconSize.lg - AppBorder.focus,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? mark : c.cardBg,
        border: Border.all(color: selected ? mark : c.kit.fieldEdge, width: AppBorder.focus),
      ),
      child: selected
          ? Container(width: AppSpace.xs, height: AppSpace.xs, decoration: BoxDecoration(shape: BoxShape.circle, color: c.cardBg))
          : null,
    );
  }
}

/// The quiet explanatory card: a title and one short paragraph on the role's tint.
class ClNote extends StatelessWidget {
  const ClNote({super.key, required this.icon, required this.title, required this.text, this.tone});

  final IconData icon;
  final String title, text;
  final KitTone? tone;

  @override
  Widget build(BuildContext context) {
    final t = tone ?? AppAreaScope.of(context).tone;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(color: t.tint, borderRadius: BorderRadius.circular(AppRadius.cardFor(MediaQuery.sizeOf(context).width))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(icon, size: AppIconSize.md, color: t.ink),
          AppSpace.gapXs,
          Expanded(child: Text(title, style: AppType.tileTitle(context).copyWith(color: t.ink))),
        ]),
        AppSpace.gapXs,
        Text(text, style: AppType.body(context).copyWith(color: t.ink)),
      ]),
    );
  }
}

/// One tinted line (sky information, sun warning) with an optional small action at its end.
class ClCallout extends StatelessWidget {
  const ClCallout({super.key, required this.icon, required this.text, this.accent = AppAccent.sky, this.action});

  final IconData icon;
  final String text;
  final AppAccent accent;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = context.colors.kit.accent(accent);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm),
      decoration: BoxDecoration(color: t.tint, borderRadius: BorderRadius.circular(AppRadius.control)),
      child: Row(children: [
        Icon(icon, size: AppIconSize.md, color: t.ink),
        AppSpace.gapXs,
        Expanded(child: Text(text, style: AppType.meta(context).copyWith(color: t.ink, fontWeight: FontWeight.w600))),
        if (action != null) ...[AppSpace.gapXs, ConstrainedBox(constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .34), child: action!)],
      ]),
    );
  }
}

/// The count beside a card's title (the announcements' "4").
class ClCountChip extends StatelessWidget {
  const ClCountChip(this.value, {super.key});

  final String value;

  @override
  Widget build(BuildContext context) {
    final set = AppAreaScope.of(context);
    return Container(
      constraints: const BoxConstraints(minWidth: AppSpace.lg, minHeight: AppSpace.lg),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
      decoration: BoxDecoration(color: set.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Center(
        widthFactor: 1,
        child: Text(value, style: AppType.meta(context).copyWith(color: set.ink, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

/// A switch row: the title, an optional line under it and the kit switch at the end.
class ClToggleRow extends StatelessWidget {
  const ClToggleRow({super.key, required this.title, required this.value, required this.onChanged, this.subtitle});

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) =>
      AppSwitchTile(title: title, subtitle: subtitle, value: value, onChanged: onChanged);
}

/// A bordered box of setting rows with dashed lines between them.
class ClSettingsBox extends StatelessWidget {
  const ClSettingsBox({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, w) in children.indexed) ...[if (i > 0) const ClDashRule(), w],
      ]),
    );
  }
}

/// One setting: the title, its line, and the control at the end (under the text when the row is narrow and the text large).
class ClSettingRow extends StatelessWidget {
  const ClSettingRow({super.key, required this.title, required this.trailing, this.subtitle});

  final String title;
  final String? subtitle;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      child: LayoutBuilder(builder: (context, box) {
        final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(title, style: AppType.bodyStrong(context)),
          if (subtitle != null && subtitle!.isNotEmpty) Text(subtitle!, style: AppType.meta(context).copyWith(color: c.textLight)),
        ]);
        if (box.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 260) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [text, AppSpace.gapXs, trailing]);
        }
        return Row(children: [Expanded(child: text), AppSpace.gapSm, trailing]);
      }),
    );
  }
}

/// − value +, two boxed buttons around the value; null [onChanged] draws it off.
class ClStepper extends StatelessWidget {
  const ClStepper({super.key, required this.value, required this.onChanged, required this.text, this.min = 0, this.max = 999, this.step = 1, this.label});

  final int value, min, max, step;

  /// What the middle shows ("10 دقائق").
  final String text;

  /// The setting's name for screen readers.
  final String? label;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ar = AppConfig.lang == 'ar';
    Widget btn(IconData icon, String tip, int to) {
      final on = onChanged != null && to >= min && to <= max;
      return Tooltip(
        message: tip,
        child: Semantics(
          button: true,
          enabled: on,
          label: label == null ? tip : '$tip، $label',
          excludeSemantics: true,
          child: InkWell(
            onTap: on ? () => onChanged!(to) : null,
            borderRadius: AppRadius.chipAll,
            child: SizedBox(
              width: AppTouch.min - AppSpace.xs,
              height: AppTouch.min,
              child: Center(
                child: Container(
                  width: AppTouch.min - AppSpace.xs - 2,
                  height: AppTouch.min - AppSpace.xs - 2,
                  decoration: BoxDecoration(
                    color: c.cardBg,
                    borderRadius: AppRadius.chipAll,
                    border: Border.all(color: c.kit.line, width: AppBorder.strong),
                  ),
                  child: Icon(icon, size: AppIconSize.sm + 2, color: on ? c.textDark : c.textLight),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Row(mainAxisSize: MainAxisSize.min, children: [
      btn(Icons.remove_rounded, ar ? 'إنقاص' : 'Less', value - step),
      AppSpace.gapXs,
      ConstrainedBox(
        constraints: const BoxConstraints(minWidth: AppSpace.xxl),
        child: Text(text, textAlign: TextAlign.center, maxLines: 1, style: AppType.bodyStrong(context)),
      ),
      AppSpace.gapXs,
      btn(Icons.add_rounded, ar ? 'زيادة' : 'More', value + step),
    ]);
  }
}

/// "+ add …" with a dashed edge, full width under a list.
class ClDashedButton extends StatelessWidget {
  const ClDashedButton({super.key, required this.label, required this.onTap, this.icon = Icons.add_rounded});

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: CustomPaint(
        foregroundPainter: ClDashedEdge(color: c.kit.fieldEdge, radius: AppRadius.control),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.control),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(icon, size: AppIconSize.md, color: set.ink),
                  AppSpace.gapXs,
                  Flexible(child: Text(label, maxLines: 2, style: AppType.label(context).copyWith(color: set.ink, fontWeight: FontWeight.w700))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A dashed rounded edge over its child.
class ClDashedEdge extends CustomPainter {
  const ClDashedEdge({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(AppBorder.strong / 2), Radius.circular(radius)));
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppBorder.strong;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += AppSpace.xs + AppSpace.xxs) {
        canvas.drawPath(m.extractPath(d, d + AppSpace.xs - AppBorder.focus), p);
      }
    }
  }

  @override
  bool shouldRepaint(ClDashedEdge old) => old.color != color || old.radius != radius;
}

/// The dashed line between two rows.
class ClDashRule extends StatelessWidget {
  const ClDashRule({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: AppBorder.hairline,
        width: double.infinity,
        child: CustomPaint(painter: _RulePainter(context.colors.kit.fieldEdge)),
      );
}

class _RulePainter extends CustomPainter {
  const _RulePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = AppBorder.hairline;
    for (var x = 0.0; x < size.width; x += AppSpace.xs) {
      canvas.drawLine(Offset(x, 0), Offset(x + AppSpace.xxs, 0), p);
    }
  }

  @override
  bool shouldRepaint(_RulePainter old) => old.color != color;
}

/// A light figure tile (the report, the manual list).
class ClStatTile extends StatelessWidget {
  const ClStatTile({super.key, required this.value, required this.label, this.tone});

  final String value, label;
  final KitTone? tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm),
      decoration: BoxDecoration(
        color: tone?.tint ?? c.kit.well,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: tone == null ? c.kit.line : tone!.tint, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value, maxLines: 1, style: AppType.figure(context).copyWith(color: tone?.ink)),
        ),
        Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: tone?.ink ?? c.textLight)),
      ]),
    );
  }
}

/// A text link in a card's head ("كل الحصص"): the role's ink, no edge.
class ClLink extends StatelessWidget {
  const ClLink({super.key, required this.label, required this.onPressed, this.danger = false});

  final String label;
  final VoidCallback? onPressed;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = onPressed == null ? c.textLight : danger ? c.kit.error.ink : AppAreaScope.of(context).ink;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.chip),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs, vertical: AppSpace.xxs),
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w700)),
        ),
      ),
    );
  }
}

/// A small tinted word (a lesson's "today", a percentage).
class ClTag extends StatelessWidget {
  const ClTag(this.text, this.tone, {super.key, this.icon});

  final String text;
  final KitTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs / 2),
        decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: AppIconSize.sm, color: tone.ink), const SizedBox(width: AppSpace.xxs)],
          Flexible(
            child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: tone.ink, fontWeight: FontWeight.w700)),
          ),
        ]),
      );
}

/// A small neutral word (an audience, an archived version).
class ClQuietTag extends StatelessWidget {
  const ClQuietTag(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs / 2),
      decoration: BoxDecoration(color: c.kit.track, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w700)),
    );
  }
}

/// A rounded square that leads a row: an icon on the role's tint ([tone]), or a letter on a gradient ([letter]).
class ClLead extends StatelessWidget {
  const ClLead({super.key, this.icon, this.letter, this.tone, this.quiet = false});

  final IconData? icon;
  final String? letter;
  final KitTone? tone;

  /// Neutral: an archived version.
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = tone ?? AppAreaScope.of(context).tone;
    final ink = letter != null ? c.onHero : (quiet ? c.textDark : t.ink);
    return Container(
      width: AppTouch.min - AppSpace.xxs,
      height: AppTouch.min - AppSpace.xxs,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: letter != null ? null : (quiet ? c.kit.track : t.tint),
        gradient: letter == null
            ? null
            : (tone == null
                ? clRoleGradient(context)
                : LinearGradient(begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd, colors: [t.color, t.ink])),
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      child: letter != null
          ? Text(letter!, style: AppType.tileTitle(context).copyWith(color: ink))
          : Icon(icon, size: AppIconSize.md, color: ink),
    );
  }
}

/// The green "accept" pill.
class ClOkPill extends StatelessWidget {
  const ClOkPill({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final ok = context.colors.kit.ok;
    return _ClPill(label: label, onPressed: onPressed, fill: ok.ink, ink: context.colors.onHero, edge: ok.ink);
  }
}

/// The outlined red pill: reject, end, delete.
class ClDangerPill extends StatelessWidget {
  const ClDangerPill({super.key, required this.label, required this.onPressed, this.icon});

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final err = context.colors.kit.error;
    return _ClPill(label: label, icon: icon, onPressed: onPressed, fill: context.colors.cardBg, ink: err.ink, edge: Color.lerp(err.tint, err.color, .25)!);
  }
}

/// The amber pill of a reminder.
class ClSunPill extends StatelessWidget {
  const ClSunPill({super.key, required this.label, required this.onPressed, this.icon});

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final sun = context.colors.kit.accent(AppAccent.sun);
    return _ClPill(label: label, icon: icon, onPressed: onPressed, fill: sun.color, ink: sun.ink, edge: sun.color);
  }
}

class _ClPill extends StatelessWidget {
  const _ClPill({required this.label, required this.onPressed, required this.fill, required this.ink, required this.edge, this.icon});

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Color fill, ink, edge;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: onPressed != null,
        child: AppPressScale(
          child: Material(
            color: fill,
            shape: StadiumBorder(side: BorderSide(color: edge, width: AppBorder.strong)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.xxs),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xxs),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (icon != null) ...[Icon(icon, size: AppIconSize.md, color: ink), AppSpace.gapXs],
                    Flexible(child: Text(label, maxLines: 2, style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w700))),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

/// A filter chip with its count: the chosen one is filled with the role's colour.
class ClFilterChip extends StatelessWidget {
  const ClFilterChip({super.key, required this.label, required this.selected, required this.onTap, this.count, this.icon});

  final String label;
  final int? count;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final ink = selected ? set.btnFg : c.textDark;
    return Material(
      type: MaterialType.transparency,
      child: Semantics(
      button: true,
      selected: selected,
      // The chip is drawn small; the finger gets the full target around it.
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min, minWidth: AppTouch.min),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Ink(
              decoration: ShapeDecoration(
                color: selected ? set.btnA : c.cardBg,
                shape: StadiumBorder(side: BorderSide(color: selected ? set.btnA : c.kit.line, width: AppBorder.strong)),
              ),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[Icon(icon, size: AppIconSize.sm, color: ink), const SizedBox(width: AppSpace.xxs)],
              Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w700))),
              if (count != null) ...[
                const SizedBox(width: AppSpace.xs),
                Text(appNumber(count!), style: AppType.label(context).copyWith(color: ink.withValues(alpha: .75))),
              ],
            ]),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// A drawer's frame: the kit's head, the scrolling body, and the buttons held at the bottom over a hairline.
class ClSheet extends StatelessWidget {
  const ClSheet({super.key, required this.title, required this.children, required this.footer, this.subtitle, this.icon, this.fill = true, this.evenFooter = false, this.busy = false});

  final String title;
  final String? subtitle;
  final IconData? icon;
  final List<Widget> children;

  /// The primary button first (it takes the room), then the quiet ones.
  final List<Widget> footer;

  /// On a wide window the drawer is as tall as the window (false: a dialog, as tall as its content).
  final bool fill;

  /// The footer's buttons share the width (two equal choices).
  final bool evenFooter;

  /// A save is running: the sheet can't be closed.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final head = AppSheetHeader(title, subtitle: subtitle, icon: icon);
    final body = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
    final foot = footer.isEmpty
        ? null
        : Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSheetHeader.kitPadH, vertical: AppSpace.sm),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: c.kit.line, width: AppBorder.hairline))),
            child: LayoutBuilder(builder: (context, fb) {
              if (footer.length > 1 && fb.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 250) {
                return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final (i, w) in footer.indexed) ...[if (i > 0) AppSpace.gapXs, w],
                ]);
              }
              return Row(children: [
                for (final (i, w) in footer.indexed) ...[
                  if (i > 0) AppSpace.gapSm,
                  i == 0 || evenFooter ? Expanded(child: w) : w,
                ],
              ]);
            }),
          );
    return PopScope(canPop: !busy, child: LayoutBuilder(builder: (context, box) {
      if (!box.maxHeight.isFinite) {
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          head,
          Padding(padding: const EdgeInsets.all(AppSheetHeader.kitPadH), child: body),
          ?foot,
        ]);
      }
      final scroll = SingleChildScrollView(padding: const EdgeInsets.all(AppSheetHeader.kitPadH), child: body);
      final tall = fill && appSheetIsSide(context);
      return Column(mainAxisSize: tall ? MainAxisSize.max : MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        head,
        tall ? Expanded(child: scroll) : Flexible(child: scroll),
        ?foot,
      ]);
    }));
  }
}

/// A numbered step: the number in the role's tint, then the question.
class ClStepHead extends StatelessWidget {
  const ClStepHead({super.key, required this.number, required this.title});

  final int number;
  final String title;

  @override
  Widget build(BuildContext context) {
    final set = AppAreaScope.of(context);
    return Row(children: [
      Container(
        width: AppSpace.lg + AppSpace.xxs,
        height: AppSpace.lg + AppSpace.xxs,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: set.tint, shape: BoxShape.circle),
        child: Text(appNumber(number), style: AppType.meta(context).copyWith(color: set.ink, fontWeight: FontWeight.w700)),
      ),
      AppSpace.gapXs,
      Expanded(child: Text(title, style: AppType.tileTitle(context))),
    ]);
  }
}

/// A card's title row: the title (with [count] beside it) and what stands at its end.
class ClHead extends StatelessWidget {
  const ClHead({super.key, required this.title, this.count, this.trailing, this.subtitle});

  final String title;
  final String? subtitle, count;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final name = Row(mainAxisSize: MainAxisSize.min, children: [
      Flexible(child: Semantics(header: true, child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)))),
      if (count != null) ...[AppSpace.gapXs, ClCountChip(count!)],
    ]);
    if (trailing != null && (subtitle ?? '').isEmpty) {
      // on a narrow card (or with large text) what stands at the end drops under the title
      return SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpace.xs,
          runSpacing: AppSpace.xs,
          children: [name, trailing!],
        ),
      );
    }
    return Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            name,
            if (subtitle != null && subtitle!.isNotEmpty)
              Text(subtitle!, style: AppType.meta(context).copyWith(color: context.colors.textLight)),
          ]),
        ),
        if (trailing != null) ...[AppSpace.gapXs, Flexible(flex: 0, child: trailing!)],
      ]);
  }
}

/// The area's role set with the gradient of its avatars and centre cards.
LinearGradient clRoleGradient(BuildContext context) {
  final set = AppAreaScope.of(context);
  return LinearGradient(begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd, colors: [set.btnA, set.btnB]);
}

/// The small boxed icon button of a row (`.t1-ib2`): copy, share, remove.
class ClBoxButton extends StatelessWidget {
  const ClBoxButton({super.key, required this.icon, required this.tooltip, required this.onTap, this.danger = false});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool danger;

  /// The drawn box; the touch target around it is taller.
  static const double side = 36;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = onTap == null ? c.textLight : danger ? c.kit.error.ink : c.textMedium;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: tooltip,
        excludeSemantics: true,
        child: InkWell(
          borderRadius: AppRadius.chipAll,
          onTap: onTap,
          child: SizedBox(
            width: side + AppSpace.xs,
            height: AppTouch.min,
            child: Center(
              child: Container(
                width: side,
                height: side,
                decoration: BoxDecoration(
                  color: c.cardBg,
                  borderRadius: AppRadius.chipAll,
                  border: Border.all(color: c.kit.line, width: AppBorder.strong),
                ),
                child: Icon(icon, size: AppIconSize.sm + 2, color: ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A field with its label above and an optional quiet word beside it ("اختياري").
class ClField extends StatelessWidget {
  const ClField({
    super.key,
    required this.controller,
    required this.label,
    this.note,
    this.hint,
    this.errorText,
    this.maxLines = 1,
    this.minLines,
    this.keyboard,
    this.suffix,
    this.ltr = false,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String? note, hint, errorText;
  final int maxLines;
  final int? minLines;
  final TextInputType? keyboard;
  final Widget? suffix;
  final bool ltr;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ClLabel(label, note: note),
        Semantics(
          label: label,
          child: TextField(
            controller: controller,
            minLines: minLines,
            maxLines: maxLines,
            keyboardType: keyboard,
            textDirection: ltr ? TextDirection.ltr : null,
            onChanged: onChanged,
            style: appFieldTextStyle(context),
            decoration: appFieldDecoration(context, hint: hint, errorText: errorText, suffix: suffix),
          ),
        ),
      ]);
}

/// A field's label (`.k-lbl`) with its quiet word.
class ClLabel extends StatelessWidget {
  const ClLabel(this.text, {super.key, this.note});

  final String text;
  final String? note;

  @override
  Widget build(BuildContext context) => note == null
      ? AppFieldLabel(text)
      : Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xs),
          child: Text.rich(TextSpan(children: [
            TextSpan(text: text, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: context.colors.textDark)),
            TextSpan(text: '  $note', style: AppType.meta(context).copyWith(color: context.colors.textLight)),
          ])),
        );
}

/// A bordered row of a drawer (`.co-gl`): what leads it, its two lines, and its actions.
class ClBoxRow extends StatelessWidget {
  const ClBoxRow({super.key, required this.lead, required this.title, required this.subtitle, this.trailing = const [], this.ltrTitle = false});

  final Widget lead;
  final String title, subtitle;
  final List<Widget> trailing;
  final bool ltrTitle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
      decoration: BoxDecoration(
        borderRadius: AppRadius.controlAll,
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
      ),
      child: Row(children: [
        lead,
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: ltrTitle ? TextDirection.ltr : null,
                style: AppType.bodyStrong(context)),
            if (subtitle.isNotEmpty)
              Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
          ]),
        ),
        ...trailing,
      ]),
    );
  }
}

/// When something happened: "قبل يومين" within a week, the date after it.
String clAgo(DateTime utc) {
  final d = DateTime.now().toUtc().difference(utc);
  final ar = AppConfig.lang == 'ar';
  if (d.inDays > 7) return AppTime.date(utc);
  if (d.inMinutes < 1) return ar ? 'الآن' : 'just now';
  final n = d.inDays > 0
      ? countText(d.inDays, ar1: 'يوم', ar2: 'يومين', arFew: '{n} أيام', arMany: '{n} يومًا', en1: '1 day', en: '{n} days')
      : d.inHours > 0
          ? countText(d.inHours, ar1: 'ساعة', ar2: 'ساعتين', arFew: '{n} ساعات', arMany: '{n} ساعة', en1: '1 hour', en: '{n} hours')
          : countText(d.inMinutes, ar1: 'دقيقة', ar2: 'دقيقتين', arFew: '{n} دقائق', arMany: '{n} دقيقة', en1: '1 minute', en: '{n} minutes');
  return ar ? 'قبل $n' : '$n ago';
}
