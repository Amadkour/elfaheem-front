// lib/features/admin/sup/sup_parts_d.dart
//
// The pieces the Super Admin's platform pages draw (SupPlatform: settings, modules, sign-in, levels), next to the
// SupPage frame of `sup_kit.dart`:
//
//   SupGlyph(icon, tone)                     a tinted glyph box (the reference's `.k-ico`)
//   SupSaveDock(bar:, child:)                the body with the sticky "unsaved changes" bar over its foot
//   SupSaveBar(count:, onSave:, onUndo:)     the bar itself (`.pl-save`): how many edits, Undo, Save
//   showSupConfirm(context, …)               the confirm sheet (`.su-modal`): a mark, a question, what happens next,
//                                            an optional word to type, Cancel · Confirm
//   SupSwitchRow(title:, subtitle:, …)       a setting with a switch (`.su-sw`)
//   SupField(label:, child:, helper:)        a label over a field and a helper line (`.su-field`)
//   SupGrid(children:, columns:)             cards or fields side by side on a wide body, stacked on a phone
//   SupBanner(tone:, lead:, text:)           a tinted notice (`.su-banner`)
//   SupOptionCard(title:, subtitle:, …)      one choice of several (`.su-opt`)
//   SupSegment(options:, value:, …)         two or three values in one track (`.su-seg`)
//   SupDarkPanel(child:)                     a dark card in the hero's gradient
//   SupTag(label, tone:)                     a short tag (`.k-tag`)
//   SupSheet(title:, children:, footer:)     a sheet with a footer that stays in sight (`.k-drawer`)
//   SupStatusDot(label:, color:)             a dot and a status word (`.pl-st`)
//   SupBox(text:, onTap:)                    a field-like box that opens a picker (`.k-in` with a chevron)
//
// Motion: M9 on the buttons (the kit's), M14 on the sheet and the bar's entrance; nothing loops.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';
import '../admin_common.dart' show t;
import 'sup_kit.dart' show SupHeroButton;

/// A tinted glyph box: [icon] in the tone's ink on its tint.
class SupGlyph extends StatelessWidget {
  const SupGlyph(this.icon, this.tone, {super.key, this.size = AppDashSize.glyph});

  final IconData icon;
  final KitTone tone;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.glyph)),
        child: Icon(icon, size: AppIconSize.md, color: tone.ink),
      );
}

/// The role accent's tone (the super admin's gold on a Super Admin page).
/// A question is a centred dialog on a wide window (never the side drawer) and a bottom sheet on a phone.
AppSheetMode supDialogMode(BuildContext context) => appSheetIsSide(context) ? AppSheetMode.dialog : AppSheetMode.bottom;

KitTone supRoleTone(BuildContext context) {
  final r = context.colors.kit.role(AppAreaScope.roleOf(context) ?? AppRoleAccent.superAdmin);
  return KitTone(r.a, r.tint, r.ink);
}

/// [children] [columns] to a row from [min] px wide, else one per row; each row as tall as its tallest child.
class SupGrid extends StatelessWidget {
  const SupGrid({
    super.key,
    required this.children,
    this.columns = 2,
    this.min = AppWidth.strip,
    this.gap = AppSpace.md,
    this.runGap,
    this.stretch = true,
    this.flex,
  });

  final List<Widget> children;
  final int columns;

  /// The width one row of [columns] needs; below it the children stack.
  final double min;
  final double gap;

  /// The gap between rows ([gap] by default; fields that carry their own bottom room pass 0).
  final double? runGap;

  /// The share of each column, in order (equal by default).
  final List<int>? flex;

  /// The children of a row share its height (cards); false keeps their own (fields).
  final bool stretch;

  @override
  Widget build(BuildContext context) {
    // inside another grid's row (an IntrinsicHeight, where a LayoutBuilder cannot answer), the width comes from the
    // row: the cell's width less a card's padding
    final cell = _SupGridCell.maybeOf(context);
    if (cell != null) return _grid(cell - 2 * SupPanel.pad);
    return LayoutBuilder(builder: (context, box) => _grid(box.maxWidth));
  }

  Widget _grid(double width) {
    final per = width >= min ? columns : 1;
    final cellWidth = (width - gap * (per - 1)) / per;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < children.length; i += per) ...[
        if (i > 0) SizedBox(height: runGap ?? gap),
        if (per == 1)
          _SupGridCell(width: cellWidth, child: children[i])
        else
          _row([for (var j = i; j < i + per; j++) j < children.length ? children[j] : null], cellWidth),
      ],
    ]);
  }

  /// Column [k]'s width when the columns share unequally.
  double _share(int k, double even, int n) {
    final f = flex;
    if (f == null) return even;
    return even * n * f[k] / f.take(n).fold<int>(0, (a, b) => a + b);
  }

  Widget _row(List<Widget?> items, double cellWidth) {
    final row = Row(
      crossAxisAlignment: stretch ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
      children: [
        for (var k = 0; k < items.length; k++) ...[
          if (k > 0) SizedBox(width: gap),
          Expanded(
            flex: flex?[k] ?? 1,
            child: _SupGridCell(width: _share(k, cellWidth, items.length), child: items[k] ?? const SizedBox.shrink()),
          ),
        ],
      ],
    );
    return stretch ? IntrinsicHeight(child: row) : row;
  }
}

/// The width of a [SupGrid] cell, for a grid inside it.
class _SupGridCell extends InheritedWidget {
  const _SupGridCell({required this.width, required super.child});

  final double width;

  static double? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_SupGridCell>()?.width;

  @override
  bool updateShouldNotify(_SupGridCell old) => old.width != width;
}

/// A card of a platform page: the title in the section face, an optional end piece, the body under it.
class SupPanel extends StatelessWidget {
  const SupPanel({super.key, this.title, this.trailing, required this.children, this.gap = AppSpace.sm});

  final String? title;
  final Widget? trailing;
  final List<Widget> children;
  final double gap;

  /// The card's padding on every side.
  static const double pad = AppSpace.lg - AppSpace.xxs;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(pad),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          if (title != null || trailing != null) ...[
            Row(children: [
              Expanded(
                child: Text(title ?? '', style: AppType.section(context), maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
              if (trailing != null) ...[AppSpace.gapSm, trailing!],
            ]),
            SizedBox(height: gap),
          ],
          for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(height: gap), children[i]],
        ]),
      );
}

/// A setting with a switch: the title, one line under it, the switch at the end; a hairline under every row but the
/// last ([last]).
class SupSwitchRow extends StatelessWidget {
  const SupSwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.leading,
    this.last = false,
    this.badges = const [],
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Widget? leading;
  final bool last;

  /// Small status pills under the line.
  final List<Widget> badges;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sub = subtitle;
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline)),
        ),
        child: Row(children: [
          if (leading != null) ...[leading!, AppSpace.gapSm],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: AppType.bodyStrong(context)),
              if (sub != null && sub.isNotEmpty) ...[
                const SizedBox(height: AppSpace.hair),
                Text(sub, style: AppType.meta(context)),
              ],
              if (badges.isNotEmpty) ...[
                const SizedBox(height: AppSpace.xxs),
                Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: badges),
              ],
            ]),
          ),
          AppSpace.gapSm,
          AppSwitch(value: value, onChanged: onChanged, semanticLabel: title),
        ]),
      ),
    );
  }
}

/// A label over [child] and an optional helper line under it.
class SupField extends StatelessWidget {
  const SupField({super.key, required this.label, required this.child, this.helper});

  final String label;
  final Widget child;
  final String? helper;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(label, style: AppType.label(context).copyWith(color: context.colors.textDark, fontWeight: FontWeight.w600)),
        const SizedBox(height: AppSpace.xxs + AppSpace.hair),
        child,
        if (helper != null && helper!.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xxs + AppSpace.hair),
          Text(helper!, style: AppType.meta(context)),
        ],
      ]);
}

/// A field-like box: the value (or a muted [placeholder]), an optional end [tag], a chevron when it opens a picker.
class SupBox extends StatelessWidget {
  const SupBox({super.key, required this.text, this.onTap, this.placeholder = false, this.tag, this.icon, this.ltr = false});

  final String text;
  final VoidCallback? onTap;
  final bool placeholder;
  final Widget? tag;
  final IconData? icon;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.control);
    return Semantics(
      button: onTap != null,
      label: text,
      excludeSemantics: true,
      child: Material(
        color: c.inputBg,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.divider, width: AppBorder.strong)),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm + AppSpace.hair, vertical: AppSpace.xs),
              child: Row(children: [
                if (icon != null) ...[Icon(icon, size: AppIconSize.sm, color: c.textLight), AppSpace.gapXs],
                Expanded(
                  child: Text(
                    text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textDirection: ltr ? TextDirection.ltr : null,
                    textAlign: ltr && AppConfig.lang == 'ar' ? TextAlign.right : TextAlign.start,
                    style: placeholder
                        ? AppType.body(context).copyWith(color: c.textLight)
                        : AppType.bodyStrong(context).copyWith(color: c.textDark),
                  ),
                ),
                if (tag != null) ...[AppSpace.gapXs, Flexible(child: tag!)],
                if (onTap != null) ...[
                  AppSpace.gapXs,
                  Icon(Icons.keyboard_arrow_down_rounded, size: AppIconSize.md, color: c.textLight),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The tone of a [SupBanner].
enum SupBannerTone { info, warn, bad, ok }

/// A tinted notice: an icon, a bold [lead] and the [text], an optional [action] at the end.
class SupBanner extends StatelessWidget {
  const SupBanner({super.key, required this.text, this.lead, this.tone = SupBannerTone.info, this.icon, this.action});

  final String text;
  final String? lead;
  final SupBannerTone tone;
  final IconData? icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = switch (tone) {
      SupBannerTone.warn => c.kit.warn,
      SupBannerTone.bad => c.kit.error,
      SupBannerTone.ok => c.kit.ok,
      SupBannerTone.info => c.kit.accent(AppAccent.sky),
    };
    final mark = icon ??
        switch (tone) {
          SupBannerTone.ok => Icons.check_circle_outline_rounded,
          SupBannerTone.info => Icons.help_outline_rounded,
          _ => Icons.warning_amber_rounded,
        };
    final label = Text.rich(
      TextSpan(children: [
        if (lead != null) TextSpan(text: '$lead ', style: const TextStyle(fontWeight: FontWeight.w700)),
        TextSpan(text: text),
      ]),
      style: AppType.body(context).copyWith(color: k.ink, height: 1.6),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
      decoration: BoxDecoration(
        color: k.tint,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: k.color.withValues(alpha: .35), width: AppBorder.strong),
      ),
      // no LayoutBuilder without an action: the banner then also sits inside an equal-height SupGrid row
      child: action == null
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(mark, size: AppIconSize.md, color: k.ink),
              AppSpace.gapSm,
              Expanded(child: label),
            ])
          : LayoutBuilder(builder: (context, box) {
        final row = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(mark, size: AppIconSize.md, color: k.ink),
          AppSpace.gapSm,
          Expanded(child: label),
          if (action != null && box.maxWidth >= AppWidth.strip - AppSpace.xl) ...[AppSpace.gapSm, action!],
        ]);
        if (action == null || box.maxWidth >= AppWidth.strip - AppSpace.xl) return row;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [row, AppSpace.gapSm, action!]);
      }),
    );
  }
}

/// One choice of several: a bordered card, the title and one line; the chosen one wears the role's edge, a soft
/// wash, a ring and a check mark at its top end. [badge] follows the title, [points] are its gains and losses.
class SupOptionCard extends StatelessWidget {
  const SupOptionCard({
    super.key,
    required this.title,
    required this.selected,
    this.subtitle,
    this.onTap,
    this.leading,
    this.badge,
    this.tag,
    this.points = const [],
  });

  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback? onTap;
  /// Short lines with a bullet: (text, true for a gain, false for a loss).
  final List<(String, bool)> points;

  /// A mark before the title (a gateway's initial, a role's glyph); a small tag beside the title.
  final Widget? leading, badge;

  /// Drawn in place of the title (a role's tag that already says the name).
  final Widget? tag;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = supRoleTone(context);
    final radius = BorderRadius.circular(AppRadius.tile);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: [title, ?subtitle, for (final p in points) p.$1].join('. '),
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: selected ? [BoxShadow(color: tone.color.withValues(alpha: .18), spreadRadius: AppSpace.hair + 1)] : null,
        ),
        child: Material(
          color: c.cardBg,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: selected ? tone.color : c.divider, width: AppBorder.strong),
          ),
          child: Ink(
            decoration: BoxDecoration(
              gradient: selected
                  ? LinearGradient(
                      begin: AlignmentDirectional.topStart,
                      end: AlignmentDirectional.bottomEnd,
                      stops: const [.4, 1],
                      colors: [c.cardBg, Color.alphaBlend(tone.tint.withValues(alpha: .7), c.cardBg)],
                    )
                  : null,
            ),
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.md - AppSpace.hair),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (leading != null) ...[leading!, AppSpace.gapSm],
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      if (tag != null)
                        tag!
                      else if (badge == null)
                        Text(title, style: AppType.bodyStrong(context))
                      else
                        Wrap(
                          spacing: AppSpace.xs,
                          runSpacing: AppSpace.xxs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [Text(title, style: AppType.bodyStrong(context)), badge!],
                        ),
                      if (subtitle != null) ...[
                        const SizedBox(height: AppSpace.xxs),
                        Text(subtitle!, style: AppType.meta(context)),
                      ],
                      for (final (text, gain) in points) ...[
                        const SizedBox(height: AppSpace.xxs),
                        _point(context, text, gain ? c.kit.ok.ink : c.kit.error.ink),
                      ],
                    ]),
                  ),
                  AppSpace.gapXs,
                  AnimatedOpacity(
                    opacity: selected ? 1 : 0,
                    duration: AppMotion.of(context).fast,
                    child: Container(
                      width: AppIconSize.md,
                      height: AppIconSize.md,
                      decoration: BoxDecoration(color: tone.color, shape: BoxShape.circle),
                      child: Icon(Icons.check_rounded, size: AppIconSize.xs, color: c.onHero),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _point(BuildContext context, String text, Color ink) =>
      Row(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs, right: AppSpace.xxs, left: AppSpace.xxs),
          child: Container(
            width: AppSpace.xxs,
            height: AppSpace.xxs,
            decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
          ),
        ),
        AppSpace.gapXs,
        Flexible(child: Text(text, style: AppType.meta(context).copyWith(color: ink))),
      ]);
}

/// A small switch between two or three values (`.su-seg`): the pills sit in one track as wide as their words and go on
/// a second line when they do not fit. It measures nothing, so it also sits inside an equal-height [SupGrid] row.
/// [onHero]: the glass track of a hero.
class SupSegment<T> extends StatelessWidget {
  const SupSegment({super.key, required this.options, required this.value, required this.onChanged, this.onHero = false});

  /// value → shown text, in order.
  final Map<T, String> options;
  final T value;
  final ValueChanged<T>? onChanged;
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.pill);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: 1,
      heightFactor: 1,
      child: Container(
        padding: const EdgeInsets.all(AppSpace.xxs),
        decoration: BoxDecoration(
          color: onHero ? c.heroGlass : c.kit.track,
          borderRadius: BorderRadius.circular(AppRadius.sheet),
          border: onHero ? Border.all(color: c.heroGlassBorder, width: AppBorder.hairline) : null,
        ),
        child: Wrap(spacing: AppSpace.hair, children: [
          for (final e in options.entries)
            Semantics(
              button: true,
              inMutuallyExclusiveGroup: true,
              checked: e.key == value,
              enabled: onChanged != null,
              label: e.value,
              excludeSemantics: true,
              child: Material(
                color: e.key == value ? c.cardBg : Colors.transparent,
                elevation: e.key == value ? 1 : 0,
                shadowColor: c.textDark.withValues(alpha: .25),
                borderRadius: radius,
                child: InkWell(
                  borderRadius: radius,
                  onTap: onChanged == null || e.key == value ? null : () => onChanged!(e.key),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.xs),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
                      child: Center(
                        widthFactor: 1,
                        heightFactor: 1,
                        child: Text(
                          e.value,
                          style: AppType.label(context).copyWith(
                            color: e.key == value
                                ? c.textDark
                                : onHero
                                    ? c.onHero
                                    : c.textMedium,
                            fontWeight: e.key == value ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// A dark card in the hero's own gradient (the platform clock, what one live session uses).
class SupDarkPanel extends StatelessWidget {
  const SupDarkPanel({super.key, required this.child, this.padding = const EdgeInsets.all(AppSpace.lg)});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.cardWide);
    final set = AppAreaScope.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: radius,
        color: set.heroA,
        gradient: RadialGradient(
          center: const AlignmentDirectional(-.7, -1.2).resolve(Directionality.of(context)),
          radius: 1.5,
          colors: [set.heroStops.first, set.heroStops[set.heroStops.length ~/ 2], set.heroStops.last],
          stops: const [0, .5, 1],
        ),
        boxShadow: AppElevation.of(context, 2),
      ),
      child: child,
    );
  }
}

/// A short tag at the end of a label or a card's header (`.k-tag`): [tone] null = the quiet grey one.
class SupTag extends StatelessWidget {
  const SupTag(this.label, {super.key, this.tone});

  final String label;
  final KitTone? tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs + AppSpace.hair, vertical: AppSpace.hair + AppBorder.hairline),
      decoration: BoxDecoration(color: tone?.tint ?? c.kit.track, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Text(label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.meta(context).copyWith(color: tone?.ink ?? c.textMedium, fontWeight: FontWeight.w700)),
    );
  }
}

/// A coloured dot and a status word ("Connected", "Not connected").
class SupStatusDot extends StatelessWidget {
  const SupStatusDot({super.key, required this.label, required this.tone});

  final String label;
  final KitTone tone;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: AppSpace.xs,
          height: AppSpace.xs,
          decoration: BoxDecoration(color: tone.color, shape: BoxShape.circle),
        ),
        const SizedBox(width: AppSpace.xxs + AppSpace.hair),
        Flexible(
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.meta(context).copyWith(color: tone.ink, fontWeight: FontWeight.w700)),
        ),
      ]);
}

/// "3 unsaved changes".
String supUnsavedText(int n) => countText(n,
    ar1: 'تعديل واحد لم يُحفظ',
    ar2: 'تعديلان لم يُحفظا',
    arFew: '{n} تعديلات لم تُحفظ',
    arMany: '{n} تعديلًا لم يُحفظ',
    en1: '1 unsaved change',
    en: '{n} unsaved changes');

/// The sticky bar of a form with unsaved changes: a warning mark, how many edits and what they apply to, Undo and
/// Save. On the role's hero ink; on a phone the buttons share the row under the text.
class SupSaveBar extends StatelessWidget {
  const SupSaveBar({super.key, required this.count, required this.onSave, this.onUndo, this.busy = false, this.note});

  final int count;
  final VoidCallback? onSave;
  final VoidCallback? onUndo;
  final bool busy;

  /// The second line (what the changes apply to).
  final String? note;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hero = c.kit.role(AppAreaScope.roleOf(context) ?? AppRoleAccent.superAdmin);
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(supUnsavedText(count), style: AppType.bodyStrong(context).copyWith(color: c.onHero)),
      Text(note ?? 'a2d_save_note'.tr, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
    ]);
    final undo = onUndo == null
        ? null
        : SupHeroButton(label: 'a2d_undo'.tr, onTap: busy ? null : onUndo);
    final save = AppButton.primary(
      key: const ValueKey('sup.save_bar.save'),
      label: 'a2d_save'.tr,
      icon: Icons.check_rounded,
      size: AppButtonSize.sm,
      expand: MediaQuery.sizeOf(context).width < AppWidth.strip,
      busy: busy,
      onPressed: busy ? null : onSave,
    );
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
        decoration: BoxDecoration(
          color: hero.heroA,
          borderRadius: BorderRadius.circular(AppRadius.cardWide - AppSpace.xxs),
          boxShadow: AppElevation.of(context, 3),
        ),
        child: LayoutBuilder(builder: (context, box) {
            final mark = Icon(Icons.warning_amber_rounded, size: AppIconSize.md, color: c.onHero);
            if (box.maxWidth >= AppWidth.strip) {
              return Row(children: [
                mark,
                AppSpace.gapSm,
                Expanded(child: text),
                if (undo != null) ...[AppSpace.gapXs, undo],
                AppSpace.gapXs,
                save,
              ]);
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Row(children: [mark, AppSpace.gapSm, Expanded(child: text)]),
              AppSpace.gapSm,
              Row(children: [
                if (undo != null) ...[Expanded(child: undo), AppSpace.gapXs],
                Expanded(child: save),
              ]),
            ]);
          }),
      ),
    );
  }
}

/// A scrolling body with the sticky save bar over its foot: [bar] slides up when it is not null. The body must leave
/// room at its end ([SupPage.bodyPadding] with `fab: true`).
class SupSaveDock extends StatelessWidget {
  const SupSaveDock({super.key, required this.child, this.bar});

  final Widget child;
  final Widget? bar;

  @override
  Widget build(BuildContext context) {
    final g = AppSpace.gutter(MediaQuery.sizeOf(context).width);
    final m = AppMotion.of(context);
    return Stack(children: [
      Positioned.fill(child: child),
      PositionedDirectional(
        start: g,
        end: g,
        bottom: AppSpace.md,
        child: AnimatedSwitcher(
          duration: m.base,
          transitionBuilder: (w, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(position: Tween(begin: const Offset(0, .3), end: Offset.zero).animate(a), child: w),
          ),
          child: bar ?? const SizedBox.shrink(),
        ),
      ),
    ]);
  }
}

/// The confirm dialog's width on a wide window (`.su-modal`).
const double supDialogWidth = AppWidth.strip + AppSpace.xxl - AppSpace.xs;

/// One line of "what happens next" in a [showSupConfirm] sheet: a check, or a warning when [warn].
class SupConsequence {
  const SupConsequence(this.text, {this.warn = false});

  final String text;
  final bool warn;
}

/// What happens next, line by line, in a soft box: a check, or a warning mark ([danger]: in the red ink).
class SupConsequenceBox extends StatelessWidget {
  const SupConsequenceBox(this.lines, {super.key, this.danger = false});

  final List<SupConsequence> lines;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md - AppSpace.hair, vertical: AppSpace.sm),
      decoration: BoxDecoration(
        color: c.kit.well,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: c.divider, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (final (i, l) in lines.indexed) ...[
          if (i > 0) AppSpace.gapXs,
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(
              l.warn ? Icons.warning_amber_rounded : Icons.check_rounded,
              size: AppIconSize.sm,
              color: l.warn ? (danger ? c.kit.error.ink : c.kit.warn.ink) : c.kit.ok.ink,
            ),
            AppSpace.gapXs,
            Expanded(child: Text(l.text, style: AppType.label(context).copyWith(color: c.textDark, height: 1.6))),
          ]),
        ],
      ]),
    );
  }
}

/// The confirm sheet: a tinted mark, the question, one line, what happens next, an optional word to type (a
/// destructive action), Cancel and Confirm. A centred dialog on a wide window, a bottom sheet on a phone. True only
/// on Confirm.
Future<bool> showSupConfirm(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String? message,
  List<SupConsequence> consequences = const [],
  IconData icon = Icons.check_rounded,
  bool danger = false,
  String? typeWord,
}) async {
  final r = await showAppSheet<bool>(
    context,
    (ctx) => SupConfirmView(
      title: title,
      message: message,
      consequences: consequences,
      icon: icon,
      danger: danger,
      typeWord: typeWord,
      confirmLabel: confirmLabel,
      onCancel: () => Navigator.of(ctx).pop(false),
      onConfirm: () => Navigator.of(ctx).pop(true),
    ),
    mode: supDialogMode(context),
    width: supDialogWidth,
  );
  return r == true;
}

/// The confirm sheet's panel from plain values (the layout tests pump it).
class SupConfirmView extends StatefulWidget {
  const SupConfirmView({
    super.key,
    required this.title,
    required this.confirmLabel,
    required this.onCancel,
    required this.onConfirm,
    this.message,
    this.consequences = const [],
    this.icon = Icons.check_rounded,
    this.danger = false,
    this.typeWord,
    this.typed,
  });

  final String title;
  final String? message;
  final List<SupConsequence> consequences;
  final IconData icon;
  final bool danger;
  final String? typeWord;
  final String confirmLabel;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  /// A preview's typed text (the golden of the half-typed word).
  final String? typed;

  @override
  State<SupConfirmView> createState() => _SupConfirmViewState();
}

class _SupConfirmViewState extends State<SupConfirmView> {
  late final _ctl = TextEditingController(text: widget.typed ?? '');

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = widget.danger ? c.kit.error : supRoleTone(context);
    final word = widget.typeWord;
    final ready = word == null || _ctl.text.trim() == word;
    final wide = MediaQuery.sizeOf(context).width >= AppWidth.phoneMax;
    final cancel = AppButton.secondary(label: 'a2d_cancel'.tr, expand: true, onPressed: widget.onCancel);
    final confirm = widget.danger
        ? AppButton.danger(
            key: const ValueKey('sup.confirm.ok'),
            label: widget.confirmLabel,
            expand: true,
            onPressed: ready ? widget.onConfirm : null)
        : AppButton.primary(
            key: const ValueKey('sup.confirm.ok'),
            label: widget.confirmLabel,
            expand: true,
            onPressed: ready ? widget.onConfirm : null);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Container(
            width: AppDashSize.avatarSm - AppSpace.hair,
            height: AppDashSize.avatarSm - AppSpace.hair,
            decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
            child: Icon(widget.icon, size: AppIconSize.lg, color: tone.ink),
          ),
        ),
        AppSpace.gapMd,
        Semantics(header: true, child: Text(widget.title, style: AppType.pageTitle(context))),
        if (widget.message != null) ...[
          AppSpace.gapXs,
          Text(widget.message!, style: AppType.body(context).copyWith(color: c.textMedium, height: 1.7)),
        ],
        if (widget.consequences.isNotEmpty) ...[
          AppSpace.gapMd,
          SupConsequenceBox(widget.consequences, danger: widget.danger),
        ],
        if (word != null) ...[
          AppSpace.gapMd,
          Text('a2d_type_to_confirm'.tr.replaceAll('{w}', word),
              style: AppType.label(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w600)),
          const SizedBox(height: AppSpace.xxs + AppSpace.hair),
          SupDashedBox(
            color: c.kit.error.color.withValues(alpha: .5),
            child: TextField(
              key: const ValueKey('sup.confirm.type'),
              controller: _ctl,
              onChanged: (_) => setState(() {}),
              style: AppType.bodyStrong(context).copyWith(color: c.kit.error.ink),
              decoration: InputDecoration(
                filled: true,
                fillColor: c.kit.error.tint.withValues(alpha: .4),
                hintText: word,
                hintStyle: AppType.body(context).copyWith(color: c.textLight),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: AppSpace.md - AppSpace.hair, vertical: AppSpace.sm + AppSpace.hair),
                enabledBorder: OutlineInputBorder(borderRadius: AppRadius.controlAll, borderSide: BorderSide.none),
                focusedBorder: OutlineInputBorder(
                  borderRadius: AppRadius.controlAll,
                  borderSide: BorderSide(color: c.kit.error.color, width: AppBorder.focus),
                ),
              ),
            ),
          ),
        ],
        AppSpace.gapLg,
        if (wide)
          Row(children: [Expanded(child: cancel), AppSpace.gapSm, Expanded(child: confirm)])
        else
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [confirm, AppSpace.gapXs, cancel]),
      ]),
    );
  }
}

/// A side or bottom sheet's panel: the header, the scrolling fields and a footer that stays in sight (`.k-drawer`).
class SupSheet extends StatelessWidget {
  const SupSheet({super.key, required this.title, required this.children, this.subtitle, this.footer = const [], this.fill = false});

  /// A side sheet: the footer stays at the panel's foot however short the fields are.
  final bool fill;
  final String title;
  final String? subtitle;
  final List<Widget> children;

  /// The buttons, the main one first; they size to their words at the reading start.
  final List<Widget> footer;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) => _panel(context, bounded: box.maxHeight.isFinite));
  }

  Widget _panel(BuildContext context, {required bool bounded}) {
    final c = context.colors;
    const pad = EdgeInsets.all(AppSheetHeader.kitPadH);
    final fields = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: children);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppSheetHeader(title, subtitle: subtitle),
      if (bounded)
        Flexible(fit: fill ? FlexFit.tight : FlexFit.loose, child: SingleChildScrollView(padding: pad, child: fields))
      else
        Padding(padding: pad, child: fields),
      if (footer.isNotEmpty)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSheetHeader.kitPadH, vertical: AppSpace.sm + AppSpace.hair),
          decoration: BoxDecoration(
            color: c.cardBg,
            border: Border(top: BorderSide(color: c.divider, width: AppBorder.hairline)),
          ),
          child: SafeArea(
            top: false,
            child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: footer),
          ),
        ),
    ]);
  }
}

/// [child] inside a dashed, rounded edge (the word typed to confirm).
class SupDashedBox extends StatelessWidget {
  const SupDashedBox({super.key, required this.color, required this.child, this.radius = AppRadius.control});

  final Color color;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(foregroundPainter: _DashedRect(color, radius), child: child);
}

class _DashedRect extends CustomPainter {
  _DashedRect(this.color, this.radius);

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(AppBorder.focus / 2), Radius.circular(radius)));
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppBorder.focus;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += AppSpace.sm - AppSpace.hair) {
        canvas.drawPath(m.extractPath(d, d + AppSpace.xxs + AppSpace.hair), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRect old) => old.color != color || old.radius != radius;
}

/// A dashed hairline between the lines of a row card.
class SupDashedLine extends StatelessWidget {
  const SupDashedLine({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: AppBorder.hairline,
        width: double.infinity,
        child: CustomPaint(painter: _DashedLine(context.colors.divider)),
      );
}

class _DashedLine extends CustomPainter {
  _DashedLine(this.color);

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
  bool shouldRepaint(_DashedLine old) => old.color != color;
}

/// The currencies the platform's countries use: code → (Arabic, English).
const supCurrencies = {
  'EGP': ('جنيه مصري', 'Egyptian pound'),
  'SAR': ('ريال سعودي', 'Saudi riyal'),
  'AED': ('درهم إماراتي', 'UAE dirham'),
  'KWD': ('دينار كويتي', 'Kuwaiti dinar'),
  'QAR': ('ريال قطري', 'Qatari riyal'),
  'BHD': ('دينار بحريني', 'Bahraini dinar'),
  'OMR': ('ريال عُماني', 'Omani rial'),
  'JOD': ('دينار أردني', 'Jordanian dinar'),
  'USD': ('دولار أمريكي', 'US dollar'),
  'EUR': ('يورو', 'Euro'),
};

/// "Egyptian pound"; a code outside the list shows as itself.
String supCurrencyName(String code) {
  final n = supCurrencies[code];
  return n == null ? code : t(n.$1, n.$2);
}
