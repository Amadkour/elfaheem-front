// lib/features/admin/sup/sup_parts_e_ads.dart
//
// The super admin's ads pieces from the reference (SupAds 091–096), from plain values so the goldens and the layout
// harness pump them:
//
//   SupOption(title:, subtitle:, selected:, onTap:)   a choice card (`.su-opt` / `.ad-aud`): one of a few, no default
//   SupInputBox(label:, value:, onTap:)              a tappable field that opens a picker (dates, targets)
//   SupAdBanner(ad)                                  the ad's poster: its picture, or a gradient of two kit accents;
//                                                    the kind tag and the title in light ink
//   SupAdCard(ad:, …)                                one ad of the list (`.ad-card`): poster, owner + cost, status,
//                                                    performance, Approve · Edit · Reject while it waits
//   SupAdApproveView(…)                              "The ad costs X. Has the teacher paid?" (two options, no default)
//   SupAdSettingsView(…)                             the teacher ads settings panel
//   SupPhoneFrame(child:)                            the in-app preview's phone
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_contrast.dart' show ensureContrast;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/org/org_ui.dart' show orgFileUrl;

import 'sup_parts_e.dart';

// ── ad values ───────────────────────────────────────────────────────────────

int _int(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

/// "7 days" in the app's language.
String supAdDaysText(int n) =>
    countText(n, ar1: 'يوم واحد', ar2: 'يومين', arFew: '{n} أيام', arMany: '{n} يوم', en1: '1 day', en: '{n} days');

/// The ad's days between its start and end (null without both).
int? supAdDays(Map<String, dynamic> a) {
  final s = DateTime.tryParse('${a['starts_at'] ?? ''}'), e = DateTime.tryParse('${a['ends_at'] ?? ''}');
  if (s == null || e == null || !e.isAfter(s)) return null;
  return (e.difference(s).inHours / 24).ceil().clamp(1, 365);
}

/// True when an approved ad's end has passed.
bool supAdEnded(Map<String, dynamic> a, [DateTime? now]) {
  final e = DateTime.tryParse('${a['ends_at'] ?? ''}');
  return e != null && e.isBefore(now ?? DateTime.now());
}

/// A number without a trailing ".0", as a field holds it.
String supAdNum(Object? v) {
  if (v is! num) return '${v ?? ''}';
  return v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(2);
}

/// An amount as it reads: grouped digits, and the currency when the server sends one.
String supAdMoney(num v, Object? currency) {
  final s = appNumber(v, decimals: v == v.roundToDouble() ? 0 : 2);
  final code = '${currency ?? ''}'.trim();
  if (code.isEmpty) return s;
  return '$s ${AppConfig.lang != 'ar' ? code : switch (code.toUpperCase()) { 'SAR' => 'ر.س', 'EGP' => 'ج.م', _ => code }}';
}

/// The cost line: "7 days × 15 = 105", "30 days × 15, paid", "No cost".
String supAdCostLine(Map<String, dynamic> a) {
  final cost = a['cost'];
  if (cost is! num || cost <= 0) return 'a2e_ads_no_cost'.tr;
  final cur = a['currency'];
  final days = supAdDays(a);
  final paid = a['paid'] == true;
  if (days == null) return paid ? '${supAdMoney(cost, cur)}${'a2e_ads_comma'.tr}${'a2e_ads_paid'.tr}' : supAdMoney(cost, cur);
  final each = '${supAdDaysText(days)} × ${supAdMoney(cost / days, cur)}';
  return paid ? '$each${'a2e_ads_comma'.tr}${'a2e_ads_paid'.tr}' : '$each = ${supAdMoney(cost, cur)}';
}

/// The kind of an ad: its label and mark.
(String, IconData) supAdKind(Map<String, dynamic> a) => switch ('${a['media_type'] ?? 'image'}') {
      'video' => ('a2e_ads_kind_video'.tr, Icons.videocam_outlined),
      'link' => ('a2e_ads_kind_link'.tr, Icons.link_rounded),
      _ => ('a2e_ads_kind_image'.tr, Icons.image_outlined),
    };

/// The status of an ad as the list shows it: waiting, live, ended, off, rejected.
(String, AppTone) supAdStatus(Map<String, dynamic> a) {
  final s = '${a['status'] ?? ''}';
  if (s == 'pending') return ('a2e_ads_st_wait'.tr, AppTone.warning);
  if (s == 'rejected') return ('a2e_ads_st_rejected'.tr, AppTone.danger);
  if (supAdEnded(a)) return ('a2e_ads_st_ended'.tr, AppTone.neutral);
  if (a['is_active'] == false) return ('a2e_ads_st_off'.tr, AppTone.neutral);
  return ('a2e_ads_st_live'.tr, AppTone.success);
}

/// Who placed the ad: the teacher's name, or the platform.
String supAdOwner(Map<String, dynamic> a) {
  final o = a['owner'];
  if (a['owner_kind'] == 'teacher' && o is Map && '${o['name'] ?? ''}'.isNotEmpty) return '${o['name']}';
  return 'a2e_ads_platform'.tr;
}

/// "48,200 views, 3,100 taps", or a dash before anyone saw it.
String supAdPerf(Map<String, dynamic> a) {
  final v = _int(a['impressions']), k = _int(a['clicks']);
  if (v == 0 && k == 0) return '—';
  return '${appNumber(v)} ${'a2e_ads_views_unit'.tr}${'a2e_ads_comma'.tr}${appNumber(k)} ${'a2e_ads_taps_unit'.tr}';
}

// ── pieces ──────────────────────────────────────────────────────────────────

/// A choice card: the title, a line or a figure under it; the chosen one wears the role's tint and a ring.
class SupOption extends StatelessWidget {
  const SupOption({super.key, required this.title, required this.selected, required this.onTap, this.subtitle, this.figure, this.figureUnit, this.icon});

  final String title;

  /// An optional glyph in a tinted well above the title.
  final IconData? icon;
  final String? subtitle, figure, figureUnit;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = supTone(context, AppTone.brand);
    return Semantics(
      selected: selected,
      button: true,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: selected ? k.tint.withValues(alpha: .55) : c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.tile),
          side: BorderSide(color: selected ? k.color : c.divider, width: selected ? AppBorder.strong : AppBorder.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.sm),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[
                  Container(
                    width: AppIconSize.xl + AppSpace.xs,
                    height: AppIconSize.xl + AppSpace.xs,
                    decoration: BoxDecoration(color: k.tint, borderRadius: BorderRadius.circular(AppRadius.control)),
                    child: Icon(icon, size: AppIconSize.md, color: k.ink),
                  ),
                  const SizedBox(height: AppSpace.xs),
                ],
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
                if (figure != null) ...[
                  const SizedBox(height: AppSpace.xxs),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(figure!, style: AppType.figure(context).copyWith(color: selected ? k.ink : c.textDark)),
                  ),
                  if (figureUnit != null) Text(figureUnit!, style: AppType.meta(context)),
                ],
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.xxs),
                  Text(subtitle!, style: AppType.meta(context)),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A field that opens a picker: its label above, the value in an input box, a chevron / mark at the end.
class SupInputBox extends StatelessWidget {
  const SupInputBox({super.key, required this.label, required this.value, this.onTap, this.icon = Icons.expand_more_rounded, this.placeholder = false});

  final String label, value;
  final VoidCallback? onTap;
  final IconData icon;
  final bool placeholder;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppFieldLabel(label),
      Material(
        color: c.inputBg,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.controlAll,
          side: BorderSide(color: c.divider, width: AppBorder.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
              child: Row(children: [
                Expanded(
                  child: Text(value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.body(context).copyWith(color: placeholder ? c.textLight : c.textDark)),
                ),
                Icon(icon, size: AppIconSize.md, color: c.textMedium),
              ]),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// The two colours of a poster without a picture: one of the kit's accents into a partner, both deep enough for light
/// text.
List<Color> supAdGradient(BuildContext context, Map<String, dynamic> ad) {
  final k = context.colors.kit;
  const pairs = [(AppAccent.grape, AppAccent.pink), (AppAccent.sky, AppAccent.mint), (AppAccent.sun, AppAccent.pink), (AppAccent.mint, AppAccent.sky)];
  final id = _int(ad['id']);
  final (a, b) = pairs[(id == 0 ? '${ad['title'] ?? ''}'.length : id) % pairs.length];
  Color deep(AppAccent x) => ensureContrast(k.accent(x).color, [context.colors.onHero], min: 3.6);
  return [deep(a), deep(b)];
}

/// The ad's poster: its picture (when it has one), else its block tone with a quiet disc; the kind tag and the title
/// at the bottom.
class SupAdBanner extends StatelessWidget {
  const SupAdBanner({super.key, required this.ad, this.compactTitle = false, this.menu});

  final Map<String, dynamic> ad;
  final bool compactTitle;

  /// A small button at the poster's top end (the card's "more" menu).
  final Widget? menu;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final media = '${ad['media_url'] ?? ''}';
    final picture = media.isNotEmpty && ad['media_type'] == 'image';
    final ink = c.onHero; // a poster is always a dark ground with light text (the reference)
    final (kind, kindIcon) = supAdKind(ad);
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.tile),
      child: SizedBox(
        // the same poster height in every column (the reference's 150)
        height: AppWidth.chip - AppSpace.xxs,
        child: Stack(fit: StackFit.expand, children: [
          if (picture)
            ColoredBox(color: c.kit.deep)
          else
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: AlignmentDirectional.topStart,
                  end: AlignmentDirectional.bottomEnd,
                  colors: supAdGradient(context, ad),
                ),
              ),
            ),
          if (picture)
            Image.network(orgFileUrl(media), fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink())
          else
            PositionedDirectional(
              top: -AppSpace.xxxl,
              start: -AppSpace.xxl,
              child: Container(
                width: AppWidth.chip,
                height: AppWidth.chip,
                decoration: BoxDecoration(color: c.onHero.withValues(alpha: .14), shape: BoxShape.circle),
              ),
            ),
          if (picture)
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [c.heroShade.withValues(alpha: 0), c.heroShade.withValues(alpha: .75)],
                  stops: const [.35, 1],
                ),
              ),
            ),
          if (menu != null) PositionedDirectional(top: 0, end: 0, child: menu!),
          PositionedDirectional(
            start: AppSpace.md,
            end: AppSpace.md,
            bottom: AppSpace.sm,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: c.heroGlass,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.hair),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(kindIcon, size: AppIconSize.xs, color: ink),
                    const SizedBox(width: AppSpace.xxs),
                    Flexible(child: Text(kind, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: ink, fontWeight: FontWeight.w600))),
                  ]),
                ),
              ),
              const SizedBox(height: AppSpace.xxs),
              Text('${ad['title'] ?? ''}',
                  maxLines: compactTitle ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.bodyStrong(context).copyWith(color: ink, height: 1.35, fontWeight: FontWeight.w700)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// One ad of the super admin's list.
class SupAdCard extends StatelessWidget {
  const SupAdCard({
    super.key,
    required this.ad,
    this.onOpen,
    this.onApprove,
    this.onReject,
    this.onDelete,
    this.busy = false,
  });

  final Map<String, dynamic> ad;
  final VoidCallback? onOpen, onApprove, onReject, onDelete;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (status, tone) = supAdStatus(ad);
    final pending = ad['status'] == 'pending';
    return AppCard(
      key: ValueKey('sup_ad.${ad['id']}'),
      onTap: onOpen,
      padding: const EdgeInsets.all(AppSpace.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        SupAdBanner(ad: ad),
        AppSpace.gapSm,
        Row(children: [
          Expanded(
            flex: 4,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(supAdOwner(ad), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
              Text(supAdCostLine(ad), style: AppType.meta(context)),
            ]),
          ),
          AppSpace.gapXs,
          Flexible(flex: 3, child: Align(alignment: AlignmentDirectional.centerEnd, child: AppStatusBadge(label: status, tone: tone, dense: true))),
        ]),
        Row(children: [
          Expanded(child: Text(supAdPerf(ad), style: AppType.meta(context))),
          if (onDelete != null)
            PopupMenuButton<int>(
              tooltip: 'a2_more'.tr,
              icon: Icon(Icons.more_horiz_rounded, size: AppIconSize.md, color: c.textLight),
              onSelected: (_) => onDelete!(),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 0,
                  child: Row(children: [
                    Icon(Icons.delete_outline_rounded, size: AppIconSize.md, color: c.danger),
                    AppSpace.gapSm,
                    Text('a2e_ads_delete'.tr),
                  ]),
                ),
              ],
            ),
        ]),
        if ('${ad['review_note'] ?? ''}'.isNotEmpty && ad['status'] == 'rejected') ...[
          AppSpace.gapXs,
          Text('${ad['review_note']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.danger)),
        ],
        if (pending) ...[
          AppSpace.gapXs,
          Row(children: [
            Expanded(
              child: AppButton.primary(
                key: ValueKey('sup_ad.${ad['id']}.approve'),
                label: 'a2e_ads_approve'.tr,
                size: AppButtonSize.sm,
                busy: busy,
                expand: true,
                onPressed: busy ? null : onApprove,
              ),
            ),
            AppSpace.gapXs,
            AppButton.secondary(label: 'a2e_ads_edit'.tr, size: AppButtonSize.sm, onPressed: busy ? null : onOpen),
            AppSpace.gapXs,
            AppButton.danger(
              key: ValueKey('sup_ad.${ad['id']}.reject'),
              label: 'a2e_ads_reject'.tr,
              size: AppButtonSize.sm,
              dangerOutline: true,
              onPressed: busy ? null : onReject,
            ),
          ]),
        ],
      ]),
    );
  }
}

/// "The ad costs X. Has the teacher paid?": two options and no default; Approve stays off until one is picked.
class SupAdApproveView extends StatelessWidget {
  const SupAdApproveView({
    super.key,
    required this.ad,
    required this.paid,
    required this.onPaid,
    required this.onConfirm,
    required this.onCancel,
  });

  final Map<String, dynamic> ad;
  final bool? paid;
  final ValueChanged<bool> onPaid;
  final VoidCallback onConfirm, onCancel;

  @override
  Widget build(BuildContext context) {
    final cost = supAdMoney(ad['cost'] is num ? ad['cost'] as num : 0, ad['currency']);
    final days = supAdDays(ad);
    final line = [
      supAdOwner(ad),
      '«${ad['title'] ?? ''}»',
      if (days != null) supAdDaysText(days),
    ].join('a2e_ads_comma'.tr);
    return SupConfirmView(
      icon: Icons.payments_outlined,
      title: 'a2e_ads_cost_q'.tr.replaceAll('{cost}', cost),
      message: line,
      confirmLabel: 'a2e_ads_approve_publish'.tr,
      consequences: [SupConseq('a2e_ads_must_pick'.tr, tone: AppTone.warning)],
      extra: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SupOption(
          key: const ValueKey('sup_ad.paid.yes'),
          title: 'a2e_ads_paid_yes'.tr,
          subtitle: 'a2e_ads_paid_yes_m'.tr.replaceAll('{cost}', cost),
          selected: paid == true,
          onTap: () => onPaid(true),
        ),
        AppSpace.gapSm,
        SupOption(
          key: const ValueKey('sup_ad.paid.no'),
          title: 'a2e_ads_paid_no'.tr,
          subtitle: 'a2e_ads_paid_no_m'.tr,
          selected: paid == false,
          onTap: () => onPaid(false),
        ),
      ]),
      onCancel: onCancel,
      onConfirm: paid == null ? () => showAppNotice('a2e_ads_must_pick'.tr, error: true) : onConfirm,
    );
  }
}

/// The teacher ads settings: two switches, the price per day and the longest run, what a teacher sees before sending.
class SupAdSettingsView extends StatelessWidget {
  const SupAdSettingsView({
    super.key,
    required this.enabled,
    required this.approval,
    required this.price,
    required this.days,
    required this.onEnabled,
    required this.onApproval,
    required this.onSave,
    required this.onCancel,
    this.onChanged,
    this.priceError,
    this.daysError,
    this.currency,
    this.busy = false,
  });

  /// The currency the price is in, when the server sends one.
  final String? currency;

  final bool enabled, approval, busy;
  final TextEditingController price, days;
  final ValueChanged<bool> onEnabled, onApproval;
  final VoidCallback onSave, onCancel;
  final VoidCallback? onChanged;
  final String? priceError, daysError;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = double.tryParse(price.text.trim()) ?? 0;
    final maxDays = int.tryParse(days.text.trim()) ?? 30;
    final sample = maxDays.clamp(1, 14);
    Widget unit(String s) => Padding(
          padding: const EdgeInsetsDirectional.only(end: AppSpace.md),
          child: Center(widthFactor: 1, child: Text(s, style: AppType.label(context).copyWith(color: c.textMedium))),
        );
    final cur = currency == null || currency!.isEmpty ? null : supAdMoney(0, currency).split(' ').last;
    final fields = [
      AppField(
        key: const ValueKey('sup_ads.set.price'),
        controller: price,
        label: 'a2e_ads_price_day'.tr,
        helper: 'a2e_ads_price_help'.tr,
        keyboard: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [AppNumberFormatter(decimals: 2, negative: false)],
        suffix: cur == null ? null : unit(cur),
        errorText: priceError,
        onChanged: (_) => onChanged?.call(),
      ),
      AppField(
        key: const ValueKey('sup_ads.set.days'),
        controller: days,
        label: 'a2e_ads_max_days'.tr,
        helper: 'a2e_ads_days_help'.tr,
        keyboard: TextInputType.number,
        inputFormatters: [AppNumberFormatter(decimals: 0, negative: false)],
        errorText: daysError,
        onChanged: (_) => onChanged?.call(),
      ),
    ];
    return Padding(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: Text('a2e_ads_tset_title'.tr, style: AppType.headline(context).copyWith(color: c.textDark))),
          AppIconButton(icon: Icons.close_rounded, tooltip: 'close'.tr, onPressed: onCancel),
        ]),
        AppSpace.gapMd,
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
          decoration: BoxDecoration(
            color: c.cardBg,
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: c.divider, width: AppBorder.hairline),
          ),
          child: Column(children: [
            AppSwitchTile(
              key: const ValueKey('sup_ads.set.enabled'),
              title: 'a2e_ads_allow'.tr,
              subtitle: 'a2e_ads_allow_m'.tr,
              value: enabled,
              onChanged: onEnabled,
            ),
            Divider(height: AppBorder.hairline, color: c.divider),
            AppSwitchTile(
              key: const ValueKey('sup_ads.set.approval'),
              title: 'a2e_ads_review'.tr,
              subtitle: 'a2e_ads_review_m'.tr,
              value: approval,
              onChanged: onApproval,
            ),
          ]),
        ),
        AppSpace.gapMd,
        SupFields(fields, cols: 2),
        AppSpace.gapMd,
        Container(
          padding: const EdgeInsets.all(AppSpace.md),
          decoration: BoxDecoration(color: supTone(context, AppTone.gold).tint.withValues(alpha: .6), borderRadius: BorderRadius.circular(AppRadius.tile)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('a2e_ads_teacher_sees'.tr, style: AppType.meta(context)),
            const SizedBox(height: AppSpace.xxs),
            Text(
              p <= 0
                  ? 'a2e_ads_no_cost'.tr
                  : '${supAdDaysText(sample)} × ${supAdMoney(p, currency)} = ${supAdMoney(sample * p, currency)}',
              style: AppType.bodyStrong(context).copyWith(color: c.textDark),
            ),
          ]),
        ),
        AppSpace.gapLg,
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: [
          AppButton.primary(
            key: const ValueKey('sup_ads.set.save'),
            label: 'save'.tr,
            icon: Icons.check_rounded,
            busy: busy,
            onPressed: busy ? null : onSave,
          ),
          AppButton.secondary(label: 'cancel'.tr, onPressed: onCancel),
        ]),
      ]),
    );
  }
}

/// The in-app preview's phone: a rounded dark frame, the screen inside it.
class SupPhoneFrame extends StatelessWidget {
  const SupPhoneFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppWidth.chip * 1.6),
        child: Container(
          padding: const EdgeInsets.all(AppSpace.xs),
          decoration: BoxDecoration(color: c.textDark, borderRadius: BorderRadius.circular(AppRadius.hero + AppSpace.xs)),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.hero),
            child: ColoredBox(
              color: c.background,
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const SizedBox(height: AppSpace.xs),
                Center(
                  child: Container(
                    width: AppWidth.chip / 2,
                    height: AppSpace.md,
                    decoration: BoxDecoration(color: c.textDark, borderRadius: BorderRadius.circular(AppRadius.pill)),
                  ),
                ),
                child,
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
