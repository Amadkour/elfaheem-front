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
    this.stretch = true,
  });

  final List<Widget> children;
  final int columns;

  /// The width one row of [columns] needs; below it the children stack.
  final double min;
  final double gap;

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
        if (i > 0) SizedBox(height: gap),
        if (per == 1)
          _SupGridCell(width: cellWidth, child: children[i])
        else
          _row([for (var j = i; j < i + per; j++) j < children.length ? children[j] : null], cellWidth),
      ],
    ]);
  }

  Widget _row(List<Widget?> items, double cellWidth) {
    final row = Row(
      crossAxisAlignment: stretch ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
      children: [
        for (var k = 0; k < items.length; k++) ...[
          if (k > 0) SizedBox(width: gap),
          Expanded(child: _SupGridCell(width: cellWidth, child: items[k] ?? const SizedBox.shrink())),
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
        Text(label, style: AppType.label(context).copyWith(color: context.colors.textMedium, fontWeight: FontWeight.w600)),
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
          if (action != null && box.maxWidth >= AppWidth.strip) ...[AppSpace.gapSm, action!],
        ]);
        if (action == null || box.maxWidth >= AppWidth.strip) return row;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [row, AppSpace.gapSm, action!]);
      }),
    );
  }
}

/// One choice of several: a bordered card, the title and one line; the chosen one wears the role's edge, a soft
/// wash and a check mark at its top end.
class SupOptionCard extends StatelessWidget {
  const SupOptionCard({super.key, required this.title, required this.selected, this.subtitle, this.onTap, this.leading, this.badge, this.tag});

  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback? onTap;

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
      label: [title, ?subtitle].join('. '),
      excludeSemantics: true,
      child: Material(
        color: selected ? Color.alphaBlend(tone.tint.withValues(alpha: .55), c.cardBg) : c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: selected ? tone.color : c.divider, width: AppBorder.strong),
        ),
        child: InkWell(
          borderRadius: radius,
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
                    Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text(title, style: AppType.bodyStrong(context)),
                      badge!,
                    ]),
                  if (subtitle != null) ...[
                    const SizedBox(height: AppSpace.xxs),
                    Text(subtitle!, style: AppType.meta(context)),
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
        : AppButton.ghost(
            label: 'a2d_undo'.tr,
            size: AppButtonSize.sm,
            onPressed: busy ? null : onUndo,
          );
    final save = AppButton.primary(
      key: const ValueKey('sup.save_bar.save'),
      label: 'a2d_save'.tr,
      icon: Icons.check_rounded,
      size: AppButtonSize.sm,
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
        child: Theme(
          data: Theme.of(context).copyWith(
            textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: c.onHero)),
          ),
          child: LayoutBuilder(builder: (context, box) {
            final mark = Icon(Icons.warning_amber_rounded, size: AppIconSize.md, color: c.onHero);
            final ghost = undo == null ? null : _OnHeroGhost(child: undo);
            if (box.maxWidth >= AppWidth.strip) {
              return Row(children: [
                mark,
                AppSpace.gapSm,
                Expanded(child: text),
                if (ghost != null) ...[AppSpace.gapXs, ghost],
                AppSpace.gapXs,
                save,
              ]);
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Row(children: [mark, AppSpace.gapSm, Expanded(child: text)]),
              AppSpace.gapSm,
              Row(children: [
                if (ghost != null) ...[Expanded(child: ghost), AppSpace.gapXs],
                Expanded(child: save),
              ]),
            ]);
          }),
        ),
      ),
    );
  }
}

/// A ghost button on the hero ink: the outline and label in the on-hero colours.
class _OnHeroGhost extends StatelessWidget {
  const _OnHeroGhost({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: c.onHero),
        child: IconTheme.merge(
          data: IconThemeData(color: c.onHero),
          child: Theme(
            data: Theme.of(context).copyWith(
              colorScheme: Theme.of(context).colorScheme.copyWith(primary: c.onHero, onSurface: c.onHero),
            ),
            child: child,
          ),
        ),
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

/// One line of "what happens next" in a [showSupConfirm] sheet: a check, or a warning when [warn].
class SupConsequence {
  const SupConsequence(this.text, {this.warn = false});

  final String text;
  final bool warn;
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
    width: AppConfirmDialog.maxWidth + AppSpace.xxl,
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
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md - AppSpace.hair, vertical: AppSpace.sm),
            decoration: BoxDecoration(
              color: c.kit.well,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: c.divider, width: AppBorder.strong),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < widget.consequences.length; i++) ...[
                if (i > 0) AppSpace.gapXs,
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(
                    widget.consequences[i].warn ? Icons.warning_amber_rounded : Icons.check_rounded,
                    size: AppIconSize.sm,
                    color: widget.consequences[i].warn ? c.kit.warn.ink : c.kit.ok.ink,
                  ),
                  AppSpace.gapXs,
                  Expanded(child: Text(widget.consequences[i].text, style: AppType.label(context).copyWith(color: c.textDark, height: 1.6))),
                ]),
              ],
            ]),
          ),
        ],
        if (word != null) ...[
          AppSpace.gapMd,
          Text('a2d_type_to_confirm'.tr.replaceAll('{w}', word),
              style: AppType.label(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w600)),
          const SizedBox(height: AppSpace.xxs + AppSpace.hair),
          TextField(
            key: const ValueKey('sup.confirm.type'),
            controller: _ctl,
            onChanged: (_) => setState(() {}),
            style: AppType.bodyStrong(context).copyWith(color: c.kit.error.ink),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: c.kit.error.tint.withValues(alpha: .4),
              hintText: word,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.control),
                borderSide: BorderSide(color: c.kit.error.color.withValues(alpha: .45), width: AppBorder.focus),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.control),
                borderSide: BorderSide(color: c.kit.error.color, width: AppBorder.focus),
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
