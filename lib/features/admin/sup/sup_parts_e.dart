// lib/features/admin/sup/sup_parts_e.dart
//
// The small pieces the reference's Sup pages share (group A2x-e: releases, ads, systems, site), drawn with the kit:
//
//   SupGlyph(icon, tone)                    the tinted square of a card or row (`.k-ico`)
//   SupMiniStat(label:, value:)             a light figure box (`.k-stat.light`): the label, the figure under it
//   SupNote(text:, tone:, action:)          a toned notice (`.su-banner`): the mark, the text, one action
//   SupRow(children)                        a list row parted by a hairline (`.su-row`)
//   SupConseq / SupConfirmView              the reference's confirm sheet (`.su-modal`): a toned mark, a title, one
//                                           line, the consequences box, an optional password, two buttons
//   showSupConfirm(…)                       opens it (a sheet on phones, a dialog on wide windows); with
//                                           `password: true` it resolves to the typed password, else to 'ok'
//   SupSplit(main:, side:)                  the page body's two columns on wide windows (`.su-s360`): the main
//                                           column at the start, a fixed side column at the end; stacked on phones
//   SupNumberBox(label:, value:, unit:)     a whole number in a plain well, its unit at the end
//   supGridOf(width, children)              equal cards, as many per row as fit
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../admin_common.dart' show t;

/// The kit tone of a reference tone name.
KitTone supTone(BuildContext context, AppTone tone) => appKitTone(context, tone);

/// The tinted square of a card or row.
class SupGlyph extends StatelessWidget {
  const SupGlyph(this.icon, {super.key, this.tone = AppTone.info, this.size = AppDashSize.ringSm});

  final IconData icon;
  final AppTone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final k = supTone(context, tone);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: k.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: Icon(icon, size: AppIconSize.md, color: k.ink),
    );
  }
}

/// A light figure box: the label on top, the figure under it.
class SupMiniStat extends StatelessWidget {
  const SupMiniStat({super.key, required this.label, required this.value, this.ltr = true});

  final String label, value;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.divider, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        const SizedBox(height: AppSpace.xxs),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(value,
              textDirection: ltr ? TextDirection.ltr : null,
              style: AppType.figure(context).copyWith(color: c.textDark)),
        ),
      ]),
    );
  }
}

/// A toned notice: the mark, the text (an optional bold lead), one action at the end (under it on narrow rows).
class SupNote extends StatelessWidget {
  const SupNote({super.key, required this.text, this.lead, this.tone = AppTone.warning, this.icon, this.action, this.dense = false});

  final String text;
  final String? lead;
  final AppTone tone;
  final IconData? icon;
  final Widget? action;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = supTone(context, tone);
    final style = (dense ? AppType.meta(context) : AppType.body(context)).copyWith(color: c.textDark);
    final label = Text.rich(
      TextSpan(children: [
        if (lead != null) TextSpan(text: '$lead ', style: style.copyWith(fontWeight: FontWeight.w700)),
        TextSpan(text: text),
      ]),
      style: style,
    );
    final mark = Icon(
      icon ??
          switch (tone) {
            AppTone.success => Icons.check_circle_outline_rounded,
            AppTone.info || AppTone.brand || AppTone.neutral => Icons.info_outline_rounded,
            AppTone.danger => Icons.error_outline_rounded,
            _ => Icons.warning_amber_rounded,
          },
      size: dense ? AppIconSize.sm : AppIconSize.md,
      color: k.ink,
    );
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? AppSpace.sm : AppSpace.md, vertical: dense ? AppSpace.xs : AppSpace.sm),
      decoration: BoxDecoration(
        color: Color.alphaBlend(k.tint.withValues(alpha: .6), c.cardBg),
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: k.color.withValues(alpha: .35), width: AppBorder.hairline),
      ),
      // without a button no width is needed, so a card in an equal-height row can hold it
      child: action == null
          ? Row(children: [mark, AppSpace.gapSm, Expanded(child: label)])
          : LayoutBuilder(builder: (context, box) {
        final a = action!;
        if (box.maxWidth >= (dense ? AppWidth.chip * 1.5 : AppWidth.strip)) {
          return Row(children: [
            mark,
            AppSpace.gapSm,
            Expanded(child: label),
            AppSpace.gapSm,
            a,
          ]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          mark,
          AppSpace.gapXs,
          label,
          AppSpace.gapSm,
          a,
        ]);
      }),
    );
  }
}

/// A list row parted from the next by a hairline.
class SupRow extends StatelessWidget {
  const SupRow({super.key, required this.children, this.last = false, this.onTap});

  final List<Widget> children;
  final bool last;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final row = Container(
      constraints: const BoxConstraints(minHeight: AppTouch.min),
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline)),
      ),
      child: Row(children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) AppSpace.gapSm, children[i]],
      ]),
    );
    return onTap == null ? row : InkWell(onTap: onTap, child: row);
  }
}

/// One consequence line of a confirm sheet.
class SupConseq {
  const SupConseq(this.text, {this.tone = AppTone.warning});

  final String text;
  final AppTone tone;
}

/// The consequences box: one toned mark and a line per consequence.
class SupConseqBox extends StatelessWidget {
  const SupConseqBox({super.key, required this.items});

  final List<SupConseq> items;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: c.inputBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.divider, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) AppSpace.gapXs,
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(
              switch (items[i].tone) {
                AppTone.success => Icons.check_rounded,
                AppTone.info || AppTone.brand || AppTone.neutral => Icons.info_outline_rounded,
                _ => Icons.warning_amber_rounded,
              },
              size: AppIconSize.md,
              color: supTone(context, items[i].tone).ink,
            ),
            AppSpace.gapSm,
            Expanded(child: Text(items[i].text, style: AppType.label(context).copyWith(color: c.textDark, height: 1.6))),
          ]),
        ],
      ]),
    );
  }
}

/// The reference's confirm sheet from plain values (the goldens and the layout harness pump it).
class SupConfirmView extends StatelessWidget {
  const SupConfirmView({
    super.key,
    required this.icon,
    required this.title,
    required this.confirmLabel,
    required this.onConfirm,
    required this.onCancel,
    this.message,
    this.consequences = const [],
    this.danger = false,
    this.tone,
    this.password,
    this.passwordFirst = true,
    this.extra,
    this.busy = false,
    this.enabled = true,
  });

  /// The confirm button is on (false: something must be picked or typed first).
  final bool enabled;

  final IconData icon;
  final String title, confirmLabel;
  final String? message;
  final List<SupConseq> consequences;
  final bool danger;

  /// The mark's tone (danger: red, else the gold warning).
  final AppTone? tone;

  /// A password field (the build and rollback sheets).
  final TextEditingController? password;

  /// The password above the consequences (true) or under them.
  final bool passwordFirst;

  /// Anything else between the text and the buttons.
  final Widget? extra;
  final VoidCallback onConfirm, onCancel;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = supTone(context, tone ?? (danger ? AppTone.danger : AppTone.warning));
    final pw = password == null ? null : AppPasswordField(controller: password!, label: 'a2e_password'.tr, required: false);
    final confirm = danger
        ? AppButton.danger(key: const ValueKey('sup_confirm.ok'), label: confirmLabel, busy: busy, expand: true, onPressed: busy || !enabled ? null : onConfirm)
        : AppButton.primary(key: const ValueKey('sup_confirm.ok'), label: confirmLabel, busy: busy, expand: true, onPressed: busy || !enabled ? null : onConfirm);
    final cancel = AppButton.secondary(key: const ValueKey('sup_confirm.cancel'), label: 'cancel'.tr, expand: true, onPressed: onCancel);
    return Padding(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Container(
            width: AppDashSize.avatarSm,
            height: AppDashSize.avatarSm,
            decoration: BoxDecoration(color: k.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
            child: Icon(icon, size: AppIconSize.lg, color: k.ink),
          ),
        ),
        AppSpace.gapMd,
        Text(title, style: AppType.pageTitle(context).copyWith(color: c.textDark)),
        if (message != null && message!.isNotEmpty) ...[
          AppSpace.gapXs,
          Text(message!, style: AppType.body(context).copyWith(color: c.textMedium, height: 1.6)),
        ],
        if (pw != null && passwordFirst) ...[AppSpace.gapMd, pw],
        if (consequences.isNotEmpty) ...[AppSpace.gapMd, SupConseqBox(items: consequences)],
        if (pw != null && !passwordFirst) ...[AppSpace.gapMd, pw],
        if (extra != null) ...[AppSpace.gapMd, extra!],
        AppSpace.gapLg,
        LayoutBuilder(builder: (context, box) {
          if (box.maxWidth >= AppWidth.strip - AppSpace.xxl) {
            return Row(children: [Expanded(child: cancel), AppSpace.gapSm, Expanded(child: confirm)]);
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [confirm, AppSpace.gapSm, cancel]);
        }),
      ]),
    );
  }
}

/// Opens [SupConfirmView]. Resolves to null on Cancel; to the typed password with [password], else to 'ok'.
Future<String?> showSupConfirm(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String confirmLabel,
  String? message,
  List<SupConseq> consequences = const [],
  bool danger = false,
  AppTone? tone,
  bool password = false,
  bool passwordFirst = true,
}) async {
  final ctl = password ? TextEditingController() : null;
  final r = await showAppSheet<String>(
    context,
    (ctx) => SingleChildScrollView(
      child: SupConfirmView(
        icon: icon,
        title: title,
        message: message,
        consequences: consequences,
        danger: danger,
        tone: tone,
        password: ctl,
        passwordFirst: passwordFirst,
        confirmLabel: confirmLabel,
        onCancel: () => Navigator.of(ctx).pop(),
        onConfirm: () {
          if (ctl != null && ctl.text.isEmpty) {
            showAppNotice('a2e_password_needed'.tr, error: true);
            return;
          }
          Navigator.of(ctx).pop(ctl?.text ?? 'ok');
        },
      ),
    ),
    mode: appSheetIsSide(context) ? AppSheetMode.dialog : AppSheetMode.bottom,
    width: AppConfirmDialog.maxWidth + AppSpace.xxl,
  );
  ctl?.dispose();
  return r;
}

/// The body's two columns on wide windows: [main] at the start, [side] (a fixed column) at the end; stacked on
/// phones ([sideFirst] puts the side column on top there).
class SupSplit extends StatelessWidget {
  const SupSplit({super.key, required this.main, required this.side, this.sideFirst = false, this.sideWidth = AppWidth.control});

  final List<Widget> main, side;
  final bool sideFirst;
  final double sideWidth;

  static Widget _col(List<Widget> items) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < items.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.md), items[i]],
      ]);

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < sideWidth * 2 + AppSpace.lg) {
          return _col(sideFirst ? [...side, ...main] : [...main, ...side]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: _col(main)),
          const SizedBox(width: AppSpace.md),
          SizedBox(width: sideWidth, child: _col(side)),
        ]);
      });
}

/// Equal cards, as many per row as fit at [min] wide (at most [max]).
Widget supGridOf(double width, List<Widget> children, {double min = AppWidth.chip * 2, int max = 3, double gap = AppSpace.md}) {
  final cols = ((width + gap) / (min + gap)).floor().clamp(1, max);
  final w = ((width - gap * (cols - 1)) / cols).floorToDouble();
  return Wrap(spacing: gap, runSpacing: gap, children: [for (final x in children) SizedBox(width: w, child: x)]);
}

/// Labelled fields in equal columns while each stays a comfortable width, else under each other (`.su-fg`).
class SupFields extends StatelessWidget {
  const SupFields(this.children, {super.key, this.cols = 3, this.min = AppWidth.chip});

  final List<Widget> children;
  final int cols;
  final double min;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        var per = ((box.maxWidth + AppSpace.sm) / (min + AppSpace.sm)).floor().clamp(1, cols);
        if (per > children.length) per = children.length;
        // a phone card keeps one field to a row
        if (box.maxWidth < AppWidth.strip) per = 1;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < children.length; i += per) ...[
            if (i > 0) AppSpace.gapSm,
            if (per == 1)
              children[i]
            else
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (var j = i; j < i + per; j++) ...[
                  if (j > i) AppSpace.gapSm,
                  Expanded(child: j < children.length ? children[j] : const SizedBox.shrink()),
                ],
              ]),
          ],
        ]);
      });
}

/// A card's content with its actions held at the card's end when a row of cards gives it more height.
class SupFooted extends StatelessWidget {
  const SupFooted({super.key, required this.children, required this.footer});

  final List<Widget> children;
  final Widget footer;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.sm),
            child: Align(alignment: AlignmentDirectional.centerStart, heightFactor: 1, child: footer),
          ),
        ],
      );
}

/// A whole number in a plain well (the reference's `.k-in` with its unit after the figure): no steppers. [onChanged]
/// hears only values inside [min]–[max].
class SupNumberBox extends StatefulWidget {
  const SupNumberBox({super.key, required this.label, required this.value, required this.min, required this.max, required this.onChanged, this.unit, this.helper, this.enabled = true});

  final String label;
  final int value, min, max;
  final ValueChanged<int> onChanged;
  final String? unit, helper;
  final bool enabled;

  @override
  State<SupNumberBox> createState() => _SupNumberBoxState();
}

class _SupNumberBoxState extends State<SupNumberBox> {
  late final _ctl = TextEditingController(text: '${widget.value}');

  @override
  void didUpdateWidget(SupNumberBox old) {
    super.didUpdateWidget(old);
    // a value set from outside (a discard, a reload); what is being typed stays
    if (old.value != widget.value && int.tryParse(_ctl.text) != widget.value) _ctl.text = '${widget.value}';
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = int.tryParse(_ctl.text);
    final ok = v != null && v >= widget.min && v <= widget.max;
    return AppField(
      controller: _ctl,
      label: widget.label,
      keyboard: TextInputType.number,
      inputFormatters: [AppNumberFormatter(decimals: 0, negative: false)],
      enabled: widget.enabled,
      helper: widget.helper,
      errorText: ok || !widget.enabled ? null : appDigits(t('اكتب رقمًا بين ${widget.min} و${widget.max}', 'Type a number between ${widget.min} and ${widget.max}')),
      suffix: widget.unit == null
          ? null
          : Padding(
              padding: const EdgeInsetsDirectional.only(end: AppSpace.md),
              child: Align(widthFactor: 1, child: Text(widget.unit!, style: AppType.label(context))),
            ),
      onChanged: (s) {
        setState(() {});
        final n = int.tryParse(s);
        if (n != null && n >= widget.min && n <= widget.max) widget.onChanged(n);
      },
    );
  }
}

/// A card's title row: the title in the section face, an optional thing at the end.
class SupCardHead extends StatelessWidget {
  const SupCardHead(this.title, {super.key, this.trailing, this.icon, this.step});

  final String title;
  final Widget? trailing;
  final IconData? icon;

  /// A numbered step (the reference's `1 · 2 · 3` circles) before the title.
  final int? step;

  @override
  Widget build(BuildContext context) {
    final head = Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context));
    final lead = icon == null && step == null
        ? head
        : Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[SupGlyph(icon!), AppSpace.gapSm],
            if (step != null) ...[SupStep(step!), AppSpace.gapSm],
            Flexible(child: head),
          ]);
    final end = trailing;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      // the reference's `.k-ch`: the title at the start, the rest at the card's end, under the title when it does not fit
      child: end == null
          ? Align(alignment: AlignmentDirectional.centerStart, child: lead)
          : SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpace.sm,
                runSpacing: AppSpace.xs,
                children: [lead, end],
              ),
            ),
    );
  }
}

/// A plain card with a [SupCardHead] (no icon well, the reference's `.k-card` + `.k-ch`).
class SupBox extends StatelessWidget {
  const SupBox({super.key, required this.title, required this.children, this.trailing, this.icon, this.step});

  final String title;
  final Widget? trailing;
  final IconData? icon;
  final int? step;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          SupCardHead(title, trailing: trailing, icon: icon, step: step),
          ...children,
        ]),
      );
}

/// A step number in the role's filled circle.
class SupStep extends StatelessWidget {
  const SupStep(this.n, {super.key});

  final int n;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: AppIconSize.xl,
      height: AppIconSize.xl,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c.primaryFill, shape: BoxShape.circle),
      child: Text('$n', style: AppType.meta(context).copyWith(color: c.onHero, fontWeight: FontWeight.w800)),
    );
  }
}

/// A status pill on the hero (`.su-pill`): a dot (ok: the success mark, else the warning) and a short label.
class SupStatusPill extends StatelessWidget {
  const SupStatusPill({super.key, required this.label, this.ok = true});

  final String label;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.xs),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
      decoration: BoxDecoration(
        color: c.heroGlass,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
          width: AppSpace.xs,
          height: AppSpace.xs,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: appKitTone(context, ok ? AppTone.success : AppTone.warning).color,
          ),
        ),
        const SizedBox(width: AppSpace.xs),
        Flexible(
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.meta(context).copyWith(color: c.onHero, fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}
