// lib/features/admin/approvals/admin_request.dart
//
// One request of the approvals inbox, whatever queue it came from: plain values for the row and the pane, and its two
// decisions. The queues themselves are read in admin_approvals_inbox.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';

import '../adm_kit.dart';
import '../sup/sup_parts_k.dart' show SupReceiptCanvas, showSupReceipt;

/// The kinds of request the inbox gathers, in the order of its chips.
enum AdmRequestKind { account, transfer, subscription, points, device, certificate, course, package, center, parentLink }

/// One request of the inbox (plain values and its two decisions).
class AdmRequest {
  const AdmRequest({
    required this.kind,
    required this.id,
    required this.title,
    this.subtitle = '',
    this.at,
    this.amount,
    this.facts = const [],
    this.changes = const [],
    this.receipt,
    this.amountMatches = false,
    this.approveLabel,
    this.approve,
    this.reject,
  });

  final AdmRequestKind kind;
  final int id;
  final String title;
  final String subtitle;
  final DateTime? at;

  /// Already formatted ("450 EGP"): what has a price.
  final String? amount;

  /// The pane's facts (label, value); empty values are left out.
  final List<(String, String)> facts;

  /// What an edit changes: (field, the value on show, the value asked for).
  final List<(String, String, String)> changes;

  /// The payment proof, when the request carries one.
  final String? receipt;

  /// What was paid is what the plan and its fees cost.
  final bool amountMatches;
  final String? approveLabel;

  /// Both throw when the server refuses. Both null: this admin may not decide (no buttons are drawn).
  final Future<void> Function()? approve;
  final Future<void> Function(String reason)? reject;

  String get key => '${kind.name}-$id';

  bool get isMoney => switch (kind) {
        AdmRequestKind.transfer || AdmRequestKind.subscription || AdmRequestKind.points => true,
        _ => false,
      };

  /// Older than three days: the tag on the row and the hero's figure.
  bool isOld(DateTime now) => at != null && now.difference(at!).inDays >= 3;
}

String admRequestKindLabel(AdmRequestKind k) => switch (k) {
      AdmRequestKind.account => 'a1_kind_account'.tr,
      AdmRequestKind.transfer => 'a1_kind_transfer'.tr,
      AdmRequestKind.subscription => 'ad6_kind_subscription'.tr,
      AdmRequestKind.points => 'ad6_kind_points'.tr,
      AdmRequestKind.device => 'a1_kind_device'.tr,
      AdmRequestKind.certificate => 'a1_kind_certificate'.tr,
      AdmRequestKind.parentLink => 'a1_kind_parent_link'.tr,
      AdmRequestKind.course => 'ow_kind_course'.tr,
      AdmRequestKind.package => 'cm_kind_package'.tr,
      AdmRequestKind.center => 'ctr_kind'.tr,
    };

IconData admRequestKindIcon(AdmRequestKind k) => switch (k) {
      AdmRequestKind.account => Icons.people_outline_rounded,
      AdmRequestKind.transfer => Icons.receipt_long_rounded,
      AdmRequestKind.subscription => Icons.card_membership_rounded,
      AdmRequestKind.points => Icons.bolt_rounded,
      AdmRequestKind.device => Icons.phonelink_setup_rounded,
      AdmRequestKind.certificate => Icons.workspace_premium_rounded,
      AdmRequestKind.parentLink => Icons.link_rounded,
      AdmRequestKind.course => Icons.menu_book_rounded,
      AdmRequestKind.package => Icons.inventory_2_outlined,
      AdmRequestKind.center => Icons.storefront_outlined,
    };

KitTone admRequestKindTone(BuildContext context, AdmRequestKind k) {
  final kit = context.colors.kit;
  return switch (k) {
    AdmRequestKind.account => kit.warmTone,
    AdmRequestKind.transfer => kit.accent(AppAccent.sky),
    AdmRequestKind.subscription => kit.accent(AppAccent.sun),
    AdmRequestKind.points => kit.accent(AppAccent.grape),
    AdmRequestKind.device => kit.accent(AppAccent.pink),
    AdmRequestKind.certificate => kit.ok,
    AdmRequestKind.parentLink || AdmRequestKind.course => kit.accent(AppAccent.mint),
    AdmRequestKind.package => kit.accent(AppAccent.grape),
    AdmRequestKind.center => kit.accent(AppAccent.sky),
  };
}

/// "2 days ago" / "قبل يومين": the age of a request.
String admAgeText(DateTime? at, DateTime now) {
  if (at == null) return '';
  final d = now.difference(at);
  if (d.inDays >= 1) {
    return countText(d.inDays, ar1: 'قبل يوم', ar2: 'قبل يومين', arFew: 'قبل {n} أيام', arMany: 'قبل {n} يومًا', en1: '1 day ago', en: '{n} days ago');
  }
  if (d.inHours >= 1) {
    return countText(d.inHours,
        ar1: 'قبل ساعة', ar2: 'قبل ساعتين', arFew: 'قبل {n} ساعات', arMany: 'قبل {n} ساعة', en1: '1 hour ago', en: '{n} hours ago');
  }
  if (d.inMinutes >= 2) {
    return countText(d.inMinutes,
        ar1: 'قبل دقيقة', ar2: 'قبل دقيقتين', arFew: 'قبل {n} دقائق', arMany: 'قبل {n} دقيقة', en1: '1 minute ago', en: '{n} minutes ago');
  }
  return 'a1_just_now'.tr;
}

/// The row of the list: the kind's mark, the name with the kind, how old it is (red past 3 days) over the amount.
class AdmRequestRow extends StatelessWidget {
  const AdmRequestRow({super.key, required this.request, required this.now, this.selected = false, this.onTap});

  final AdmRequest request;
  final DateTime now;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final r = request;
    return AdmPickRow(
      leading: AdmGlyph(admRequestKindIcon(r.kind), admRequestKindTone(context, r.kind)),
      title: r.title,
      tags: [AppStatusBadge(label: admRequestKindLabel(r.kind), dense: true)],
      line: r.subtitle,
      selected: selected,
      onTap: onTap,
      end: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
        if (r.at != null)
          AppStatusBadge(
            label: r.isOld(now) ? 'a1_older_3d'.tr : admAgeText(r.at, now),
            tone: r.isOld(now) ? AppTone.danger : AppTone.neutral,
            dense: true,
          ),
        if (r.amount != null) ...[
          const SizedBox(height: AppSpace.xxs),
          FittedBox(fit: BoxFit.scaleDown, child: Text(r.amount!, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700))),
        ],
      ]),
    );
  }
}

/// The open request: its receipt when it has one, the facts, what a decision does, and the decision.
class AdmRequestPane extends StatefulWidget {
  const AdmRequestPane({super.key, required this.request, required this.now, required this.onDecide, required this.onFull, this.onClose});

  final AdmRequest request;
  final DateTime now;
  final VoidCallback? onClose;

  /// The queue's own page.
  final VoidCallback onFull;
  final Future<void> Function(bool approve) onDecide;

  @override
  State<AdmRequestPane> createState() => _AdmRequestPaneState();
}

class _AdmRequestPaneState extends State<AdmRequestPane> {
  bool _busy = false;

  Future<void> _go(bool approve) async {
    setState(() => _busy = true);
    await widget.onDecide(approve);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    final receipt = r.receipt ?? '';
    final age = admAgeText(r.at, widget.now);
    final facts = [
      for (final f in r.facts)
        if (f.$2.trim().isNotEmpty)
          AdmFact(
            label: f.$1,
            value: f.$2.contains('@') ? f.$2 : appDigits(f.$2),
            ltr: f.$2.contains('@') || f.$2.startsWith('+'),
          ),
    ];
    return AdmPane(
      leading: AdmGlyph(admRequestKindIcon(r.kind), admRequestKindTone(context, r.kind)),
      title: r.title,
      subtitle: [admRequestKindLabel(r.kind), if (age.isNotEmpty) age].join('، '),
      onClose: widget.onClose,
      children: [
        if (receipt.isNotEmpty)
          Stack(children: [
            SupReceiptCanvas(url: receipt, height: AppWidth.chip * 1.7, hint: false),
            PositionedDirectional(
              end: AppSpace.sm,
              bottom: AppSpace.sm,
              child: AdmSquare(icon: Icons.zoom_in_rounded, label: 'a2k_zoom'.tr, onTap: () => showSupReceipt(context, url: receipt, subtitle: r.title)),
            ),
          ]),
        if (r.amountMatches) AdmNoticeBanner(icon: Icons.check_rounded, text: 'ad6_amount_matches'.tr, tone: context.colors.kit.ok),
        if (facts.isNotEmpty) AdmFactGrid(facts: facts),
        for (final x in r.changes)
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text(x.$1, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpace.xxs),
            AdmBeforeAfter(before: appDigits(x.$2), after: appDigits(x.$3)),
          ]),
        Text(switch (r.kind) { AdmRequestKind.package => 'cm_note_package', AdmRequestKind.center => 'ctr_kind_note', _ => 'ad6_note_${r.kind.name}' }.tr, style: AppType.meta(context)),
        Align(alignment: AlignmentDirectional.centerStart, child: AdmLink(label: 'ad6_open_full'.tr, onTap: widget.onFull)),
        if (r.approve == null && r.reject == null)
          Text('cm_who_decides'.tr, key: const ValueKey('inbox.who'), style: AppType.meta(context))
        else
          AdmDecision(children: [
            Row(children: [
              Expanded(
                child: AppButton.primary(
                  key: const ValueKey('inbox.approve'),
                  label: r.approveLabel ?? 'ad6_approve'.tr,
                  icon: Icons.check_rounded,
                  expand: true,
                  busy: _busy,
                  onPressed: _busy || r.approve == null ? null : () => _go(true),
                ),
              ),
              AppSpace.gapXs,
              AppButton.danger(
                key: const ValueKey('inbox.reject'),
                label: 'pl_reject'.tr,
                icon: Icons.close_rounded,
                dangerOutline: true,
                onPressed: _busy || r.reject == null ? null : () => _go(false),
              ),
            ]),
          ]),
      ],
    );
  }
}
