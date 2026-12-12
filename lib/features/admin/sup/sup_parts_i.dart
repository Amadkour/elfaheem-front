// lib/features/admin/sup/sup_parts_i.dart
//
// Pieces of the reference's pricing and people pages (group A2x/i: SupPricing, SupAdmins, SupAccount), next to the
// SupPage frame of `sup_kit.dart`:
//
//   SupRateCard(icon:, tone:, title:, value:, line:, onEdit:)   a rate with its glyph, big value and an edit button
//   SupInkCard(title:, children:)                               the reference's dark card (`.k-card.dark`)
//   SupCalcRow(label:, value:)                                  one dashed line of a worked example on that card
//   SupCountTile(value:, label:)                                a small light figure box (`.su-mini`)
//   SupSheetFrame(title:, subtitle:, body:, actions:)           a side sheet: a header with Close, the body, a foot
//   FeeExample.of(…)                                            the fee math of one example payment (fee_service.py)
//
// Motion: M9 on the buttons (the kit's), M14 on the sheets; nothing loops.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/design/app_kit.dart';

import 'sup_parts_fin.dart' show FinSquare;

/// An amount with two decimals and separators ("1,262.60").
String supAmount(num v) => appNumber(v, decimals: 2, fixed: true);

/// A rate: 15 → "15", 2.4 → "2.4".
String supRate(num? v) {
  if (v == null) return '—';
  return appNumber(v, decimals: 2);
}

/// One rate of the platform: the tinted glyph, the title and an edit button on one row, the big value, one line.
class SupRateCard extends StatelessWidget {
  const SupRateCard({
    super.key,
    required this.icon,
    required this.tone,
    required this.title,
    required this.value,
    this.line,
    this.badge,
    this.onEdit,
  });

  final IconData icon;
  final KitTone tone;
  final String title;
  final String value;
  final String? line;
  final Widget? badge;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.lg - AppSpace.xxs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Container(
            width: AppDashSize.glyph,
            height: AppDashSize.glyph,
            decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.glyph)),
            child: Icon(icon, size: AppIconSize.md, color: tone.ink),
          ),
          AppSpace.gapSm,
          Expanded(
            child: Text(title,
                maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
          ),
          if (onEdit != null) FinSquare(icon: Icons.edit_outlined, tooltip: '${'a2i_edit'.tr} $title', onTap: onEdit),
        ]),
        AppSpace.gapSm,
        Row(children: [
          Flexible(
            child: Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.figureLarge(context).copyWith(color: c.textDark)),
          ),
          if (badge != null) ...[AppSpace.gapXs, badge!],
        ]),
        if (line != null && line!.isNotEmpty) ...[
          AppSpace.gapXs,
          Text(line!, style: AppType.meta(context)),
        ],
      ]),
    );
  }
}

/// The reference's dark card: the role's hero gradient, an optional small kicker, the title, then [children].
class SupInkCard extends StatelessWidget {
  const SupInkCard({super.key, required this.title, required this.children, this.kicker, this.titleStyle});

  final String title;
  final String? kicker;
  final List<Widget> children;
  final TextStyle? titleStyle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpace.lg - AppSpace.xxs),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.cardWide),
        gradient: supInkGradient(context),
        boxShadow: AppElevation.of(context, 2),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: c.onHero),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          if (kicker != null) Text(kicker!, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
          Text(title, style: titleStyle ?? AppType.section(context).copyWith(color: c.onHero)),
          AppSpace.gapSm,
          ...children,
        ]),
      ),
    );
  }
}

/// One line of a worked example on a [SupInkCard]: the label at the start, the amount at the end, a dashed line under
/// it; [total] draws the amount large in [tone] (the warm or the ok colour on the dark card).
class SupCalcRow extends StatelessWidget {
  const SupCalcRow({super.key, required this.label, required this.value, this.total = false, this.tone, this.last = false});

  final String label;
  final String value;
  final bool total;
  final Color? tone;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm - AppSpace.hair),
      child: Row(children: [
        Expanded(
          child: Text(label,
              style: total
                  ? AppType.bodyStrong(context).copyWith(color: c.onHero)
                  : AppType.label(context).copyWith(color: c.onHeroMuted)),
        ),
        AppSpace.gapSm,
        Text(value,
            style: total
                ? AppType.figure(context).copyWith(color: tone ?? c.onHero)
                : AppType.bodyStrong(context).copyWith(color: c.onHero)),
      ]),
    );
    if (last) return row;
    return CustomPaint(painter: _DashedLine(c.heroGlassBorder), child: row);
  }
}

class _DashedLine extends CustomPainter {
  _DashedLine(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = AppBorder.hairline;
    const dash = AppSpace.xxs + AppSpace.hair, gap = AppSpace.xxs;
    for (var x = 0.0; x < size.width; x += dash + gap) {
      canvas.drawLine(Offset(x, size.height), Offset((x + dash).clamp(0, size.width), size.height), p);
    }
  }

  @override
  bool shouldRepaint(_DashedLine old) => old.color != color;
}

/// A small light figure box: the value large, the label under it.
class SupCountTile extends StatelessWidget {
  const SupCountTile({super.key, required this.value, required this.label, this.tone});

  final String value;
  final String label;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md - AppSpace.xxs, vertical: AppSpace.sm),
      decoration: BoxDecoration(
        color: c.kit.well,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.figure(context).copyWith(color: tone ?? c.textDark)),
        Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
      ]),
    );
  }
}

/// A side sheet's frame (the reference's `.su-drawer`): the title with one line under it and Close, a hairline, the
/// scrolling [body], then the [actions] at the foot over a hairline.
class SupSheetFrame extends StatelessWidget {
  const SupSheetFrame({super.key, required this.title, required this.body, this.subtitle, this.actions = const []});

  final String title;
  final String? subtitle;
  final Widget body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final line = BorderSide(color: c.divider, width: AppBorder.hairline);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Container(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.lg, AppSpace.md, AppSpace.sm, AppSpace.md),
        decoration: BoxDecoration(border: Border(bottom: line)),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Semantics(header: true, child: Text(title, style: AppType.section(context))),
              if (subtitle != null && subtitle!.isNotEmpty) Text(subtitle!, style: AppType.meta(context)),
            ]),
          ),
          AppIconButton(icon: Icons.close_rounded, tooltip: 'close'.tr, onPressed: () => Navigator.of(context).maybePop()),
        ]),
      ),
      Flexible(child: SingleChildScrollView(padding: const EdgeInsets.all(AppSpace.lg), child: body)),
      if (actions.isNotEmpty)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
          decoration: BoxDecoration(border: Border(top: line)),
          child: Row(children: [
            for (var i = 0; i < actions.length; i++) ...[if (i > 0) AppSpace.gapSm, actions[i]],
          ]),
        ),
    ]);
  }
}

/// A box of "what happens" lines: a warning mark or a check before each.
class SupOutcomeBox extends StatelessWidget {
  const SupOutcomeBox({super.key, required this.lines});

  /// (text, warn)
  final List<(String, bool)> lines;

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
        for (var i = 0; i < lines.length; i++) ...[
          if (i > 0) AppSpace.gapXs,
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(lines[i].$2 ? Icons.warning_amber_rounded : Icons.check_rounded,
                size: AppIconSize.sm, color: lines[i].$2 ? c.kit.warn.ink : c.kit.ok.ink),
            AppSpace.gapXs,
            Expanded(child: Text(lines[i].$1, style: AppType.label(context).copyWith(color: c.textDark, height: 1.6))),
          ]),
        ],
      ]),
    );
  }
}

/// The fee math of one example payment, as `services/fee_service.py` does it (the platform's part of the fee is
/// split by the policy; the gateway fee is always the student's; teacher VAT is on the teacher's part).
class FeeExample {
  const FeeExample({
    required this.price,
    required this.studentFee,
    required this.teacherFee,
    required this.vat,
    required this.teacherVat,
    required this.gateway,
  });

  final double price, studentFee, teacherFee, vat, teacherVat, gateway;

  double get studentPays => _r(price + studentFee + vat + gateway);
  double get teacherGets => _r(price - teacherFee - teacherVat);

  static double _r(double v) => (v * 100).roundToDouble() / 100;

  factory FeeExample.of({
    required double price,
    required double platformPercent,
    double platformFixed = 0,
    double vatPercent = 0,
    double teacherVatPercent = 0,
    String bearer = 'both',
    double studentShare = .5,
    String vatOn = 'fee',
    double gatewayPercent = 0,
    double gatewayFixed = 0,
  }) {
    final full = _r(price * platformPercent / 100 + platformFixed);
    final (double s, double t) = switch (bearer) {
      'student' => (full, 0.0),
      'teacher' => (0.0, full),
      'split' => (_r(full * studentShare.clamp(0, 1)), _r(full - _r(full * studentShare.clamp(0, 1)))),
      _ => (full, _r(price * platformPercent / 100)),
    };
    final vat = switch (vatOn) {
      'none' => 0.0,
      'price' => _r((price + s) * vatPercent / 100),
      _ => _r(s * vatPercent / 100),
    };
    return FeeExample(
      price: price,
      studentFee: s,
      teacherFee: t,
      vat: vat,
      teacherVat: _r(t * teacherVatPercent / 100),
      gateway: _r(price * gatewayPercent / 100 + gatewayFixed),
    );
  }
}

/// The dark cards' gradient: the page hero's own colour with its warm corner light, so a card reads as a piece of it.
LinearGradient supInkGradient(BuildContext context) {
  final k = context.colors.kit;
  final end = k.role(AppRoleAccent.superAdmin).heroEnd;
  return LinearGradient(
    begin: AlignmentDirectional.topStart,
    end: AlignmentDirectional.bottomEnd,
    colors: [Color.alphaBlend(k.warmOnDark.withValues(alpha: .34), end), end, end],
    stops: const [0, .5, 1],
  );
}
