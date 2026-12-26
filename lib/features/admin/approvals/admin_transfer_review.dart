// lib/features/admin/approvals/admin_transfer_review.dart
//
// AdminTransferReview: the admins' review of the bank-transfer / InstaPay proofs waiting (the same queue and the
// same provider as the teacher's TeacherTransfersScreen, which opens this view when an admin or a super admin is
// signed in; a teacher keeps the teacher's list).
//
// Redesign A1 (AdmApprovals transfer / reject, reference rows 033-034): one transfer at a time. The hero names the
// receipt and its amount with Previous / "1 of 5" / Next and the queue's figures; the receipt on a striped canvas
// (zoom in place, open it in a sheet or the browser) beside the student's card (the facts, the price breakdown,
// Reject / Approve and activate). Reject asks for a ready reason or a written one in a framed sheet. On a phone the
// review is a swipe card (right approves, left rejects), as the teacher's list.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_bidi.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/core/share/external_link.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/master_detail/entity_navigator.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart';
import 'package:flutter_education_app/features/payments/enrollment_request/teacher_transfers_provider.dart';
import 'package:flutter_education_app/utils/widget/swipe_request_card.dart' show SwipeRequestCard, showRequestSnack;
import 'package:provider/provider.dart';

import '../adm_hub.dart';
import '../adm_kit.dart';
import '../sup/sup_kit.dart' show SupHeroButton;
import '../sup/sup_parts_e.dart' show SupCardHead;
import '../sup/sup_parts_k.dart';

/// "450 EGP", in the app's digits.
String _money(double v, String currency) => appMoney(v, currencySymbolFor(currency), decimals: v.truncateToDouble() == v ? 0 : 2);

/// The review of the transfers waiting (see the file header). Reads the app-wide [TeacherTransfersProvider].
class AdminTransferReview extends StatefulWidget {
  const AdminTransferReview({super.key});

  @override
  State<AdminTransferReview> createState() => _AdminTransferReviewState();
}

class _AdminTransferReviewState extends State<AdminTransferReview> {
  int _at = 0;

  /// The approval rate and the review time (optional, see adm_hub.dart).
  AdmHubData? _hub;

  @override
  void initState() {
    super.initState();
    AdmHubData.fetch('approvals').then((d) {
      if (mounted && d != null) setState(() => _hub = d);
    });
  }

  static List<String> get _reasons => [
        'transfer_reason_unclear_receipt'.tr,
        'transfer_reason_amount_mismatch'.tr,
        'transfer_reason_invalid_details'.tr,
      ];

  Future<bool> _approve(PendingTransfer x) async {
    final p = context.read<TeacherTransfersProvider>();
    final ok = await p.approve(x.paymentId);
    showRequestSnack(ok ? 'request_approved'.tr : (p.errorMessage ?? 'request_approve_failed'.tr),
        error: !ok, icon: ok ? Icons.check_circle_rounded : Icons.error_outline_rounded);
    return ok;
  }

  Future<bool> _reject(PendingTransfer x) async {
    final reason = await showSupReason(
      context,
      title: 'a2k_tr_reject_title'.tr,
      line: 'a2k_tr_reject_line'.tr,
      confirmLabel: 'a2k_tr_reject_send'.tr,
      reasons: _reasons,
      radio: true,
      framed: true,
      hint: 'a2k_tr_reject_hint'.tr,
    );
    if (reason == null || reason.isEmpty || !mounted) return false;
    final p = context.read<TeacherTransfersProvider>();
    final ok = await p.reject(x.paymentId, reason);
    showRequestSnack(ok ? 'request_rejected'.tr : (p.errorMessage ?? 'request_reject_failed'.tr),
        error: true, icon: ok ? Icons.cancel_rounded : Icons.error_outline_rounded);
    return ok;
  }

  /// A decision from a button on a wide window (no swipe card there): the transfer leaves the queue at once.
  Future<void> _decideNow(PendingTransfer x, bool approve) async {
    final ok = approve ? await _approve(x) : await _reject(x);
    if (ok && mounted) context.read<TeacherTransfersProvider>().removeItem(x.paymentId);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<TeacherTransfersProvider>();
    final items = p.items;
    final n = items.length;
    final at = n == 0 ? 0 : _at.clamp(0, n - 1);
    final x = n == 0 ? null : items[at];
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.desktop;
    final currencies = {for (final t in items) t.currency};
    final total = items.fold<double>(0, (a, t) => a + t.amount);
    final failed = !p.hasLoaded && !p.isLoading && p.errorMessage != null;

    Widget body;
    if (!p.hasLoaded && !failed) {
      body = const AppListSkeleton(items: 3);
    } else if (failed) {
      body = AppErrorState(message: p.errorMessage, onRetry: p.load);
    } else if (x == null) {
      body = AppCard(child: AppEmpty(icon: Icons.task_alt_rounded, title: 'no_pending_requests'.tr));
    } else if (wide) {
      body = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: _ReceiptCard(x: x)),
        const SizedBox(width: AdmSplit.gap),
        SizedBox(
          width: AppWidth.strip,
          child: _StudentCard(
            x: x,
            busy: p.isProcessing(x.paymentId),
            onApprove: () => _decideNow(x, true),
            onReject: () => _decideNow(x, false),
          ),
        ),
      ]);
    } else {
      body = SwipeRequestCard(
        key: ValueKey('transfer-review-${x.paymentId}'),
        itemId: x.paymentId,
        approveLabel: 'a2k_tr_approve'.tr,
        rejectLabel: 'pl_reject'.tr,
        onApprove: () => _approve(x),
        onReject: () => _reject(x),
        onRemoved: () => p.removeItem(x.paymentId),
        builder: (context, ctl) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _ReceiptCard(x: x),
          const SizedBox(height: AdmSplit.gap),
          _StudentCard(x: x, busy: ctl.busy, onApprove: ctl.approve, onReject: ctl.reject),
        ]),
      );
    }

    final c = context.colors;
    final counter = Container(
      height: AppDashSize.glyph - AppSpace.xs,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c.heroGlass, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Text('a2k_tr_of'.tr.replaceAll('{i}', appNumber(at + 1)).replaceAll('{n}', appNumber(n)),
          maxLines: 1, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w600)),
    );
    final rate = _hub?.figure('transfers_approval_rate'), minutes = _hub?.figure('transfers_review_minutes');
    return AdmPage(
      kicker: 'a2k_tr_kicker'.tr,
      title: 'a2k_tr_title'.tr,
      headline: x == null
          ? 'transfer_requests_title'.tr
          : 'a2k_tr_headline'.tr.replaceAll('{name}', x.studentName).replaceAll('{amount}', _money(x.amount, x.currency)),
      subtitle: 'a2k_tr_line'.tr,
      onRefresh: p.load,
      width: AppWidth.full,
      ride: true,
      actions: n < 2
          ? const []
          : [
              SupHeroButton(label: 'a2k_prev'.tr, icon: Icons.chevron_left_rounded, onTap: at > 0 ? () => setState(() => _at = at - 1) : null),
              counter,
              SupHeroButton(label: 'a2k_next'.tr, icon: Icons.chevron_right_rounded, onTap: at < n - 1 ? () => setState(() => _at = at + 1) : null),
            ],
      stats: [
        if (p.hasLoaded) AppHeroStat(value: appNumber(p.total > n ? p.total : n), label: 't1_hm_tr_waiting'.tr),
        if (p.hasLoaded && n > 0 && currencies.length == 1) AppHeroStat(value: _money(total, currencies.first), label: 't1_hm_tr_total'.tr),
        if (rate != null) AppHeroStat(value: appPercent(rate), label: 'ad6_approval_rate'.tr),
        if (minutes != null) AppHeroStat(value: admDuration(minutes), label: 'ad6_review_time'.tr),
      ],
      body: AdmSplit(children: (_, _) => [if (!wide && x != null) const _SwipeHint(), body]),
    );
  }
}

/// Where to swipe on a phone: toward the end approves, toward the start rejects (the swipe card's directions),
/// each arrow pointing the way.
class _SwipeHint extends StatelessWidget {
  const _SwipeHint();

  @override
  Widget build(BuildContext context) {
    final set = AppAreaScope.of(context);
    final style = AppType.meta(context).copyWith(color: set.ink, fontWeight: FontWeight.w600);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
      decoration: BoxDecoration(color: set.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: Row(children: [
      Icon(Icons.arrow_back_rounded, size: AppIconSize.sm, color: style.color),
      const SizedBox(width: AppSpace.xxs),
      Expanded(child: Text('a2k_tr_swipe_reject'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
      Expanded(child: Text('a2k_tr_swipe_approve'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end, style: style)),
      const SizedBox(width: AppSpace.xxs),
      Icon(Icons.arrow_forward_rounded, size: AppIconSize.sm, color: style.color),
    ]));
  }
}

/// The receipt: the title with Zoom (the receipt sheet) and Open (the browser), the receipt on its canvas.
class _ReceiptCard extends StatelessWidget {
  const _ReceiptCard({required this.x});

  final PendingTransfer x;

  @override
  Widget build(BuildContext context) {
    final url = x.proofImageUrl;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        SupCardHead(
          'a2k_tr_receipt'.tr,
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            AdmSquare(icon: Icons.zoom_in_rounded, label: 'a2k_zoom'.tr,
                onTap: url.isEmpty ? null : () => showSupReceipt(context, url: url, subtitle: '${x.studentName}، ${x.transferReference ?? '#${x.paymentId}'}')),
            AdmSquare(icon: Icons.link_rounded, label: 'a2k_open_browser'.tr, onTap: url.isEmpty ? null : () => openExternalLink(url, webOnlyWindowName: '_blank')),
          ]),
        ),
        SupReceiptCanvas(url: url),
      ]),
    );
  }
}

/// The student's side: who, the status, the facts, the price breakdown, then Reject / Approve and activate.
class _StudentCard extends StatelessWidget {
  const _StudentCard({required this.x, required this.busy, required this.onApprove, required this.onReject});

  final PendingTransfer x;
  final bool busy;
  final Future<void> Function() onApprove, onReject;

  /// A name that opens its person or course.
  Widget _open(BuildContext context, EntityRef ref, TextStyle style) => Semantics(
        link: true,
        child: InkWell(
          onTap: () => EntityNavigator.open(context, ref),
          child: Text(ref.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: style),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final f = x.fees;
    final cur = x.currency;
    final price = f?.coursePrice ?? x.coursePrice;
    final rows = <(String, String)>[
      if (price != null) ('a2k_tr_course_price'.tr, _money(price, cur)),
      if (f != null && f.platformFee > 0) ('a2k_tr_platform_fee'.tr, _money(f.platformFee, cur)),
      if (f != null && f.vatOnPlatform > 0) ('a2k_tr_vat'.tr, _money(f.vatOnPlatform, cur)),
      if (f != null && f.gatewayFee > 0) ('a2k_tr_gateway_fee'.tr, _money(f.gatewayFee, cur)),
      ('a2k_tr_due'.tr, _money(x.amount, cur)),
    ];
    final who = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          AdmAvatar(name: x.studentName, url: x.studentImageUrl, seed: x.studentId, size: AppDashSize.ringSm),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              _open(context, EntityRef(EntityKind.student, x.studentId, label: x.studentName), AppType.bodyStrong(context)),
              if ((x.studentPhone ?? '').isNotEmpty)
                Text(phoneText(x.studentPhone!), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              if ((x.studentEmail ?? '').isNotEmpty)
                Text(x.studentEmail!, textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              if ((x.studentLevel ?? '').isNotEmpty)
                Text(x.studentLevel!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
          AppSpace.gapXs,
          AppStatusBadge(label: 'ad6_waiting'.tr, tone: AppTone.warning, dense: true),
        ]),
        AppSpace.gapMd,
        supFactGrid([
          SupFact(
            label: 'a2k_tr_course'.tr,
            value: x.courseName,
            child: _open(context, EntityRef(EntityKind.course, x.courseId, label: x.courseName), AppType.row(context).copyWith(fontWeight: FontWeight.w700)),
          ),
          SupFact(label: 'plan_label'.tr, value: x.plan == null ? '' : PlanKeys.titleKey(x.plan!).tr),
          SupFact(label: 'payment_method_title'.tr, value: x.isBankTransfer ? 'transfer_bank_title'.tr : 'transfer_instapay_title'.tr),
          SupFact(label: 'reference_number'.tr, value: x.transferReference ?? '', ltr: true),
          SupFact(label: 'sender_name_label'.tr, value: x.senderName),
          SupFact(label: 'sender_phone_short'.tr, value: appDigits(x.senderPhone ?? ''), ltr: true),
        ]),
        AppSpace.gapMd,
        SupPriceRows(rows: rows),
        if (f != null && (f.total - x.amount).abs() < .01) ...[
          AppSpace.gapSm,
          AdmNoticeBanner(icon: Icons.check_rounded, text: 'ad6_receipt_matches'.tr, tone: c.kit.ok),
        ],
      ]),
    );
    final decision = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppButton.primary(
          key: const ValueKey('transfer_review.approve'),
          label: 'ad6_approve_student'.tr,
          icon: Icons.check_rounded,
          busy: busy,
          expand: true,
          onPressed: busy ? null : onApprove,
        ),
        AppSpace.gapSm,
        AppButton.danger(
          key: const ValueKey('transfer_review.reject'),
          label: 'ad6_reject_with_reason'.tr,
          icon: Icons.close_rounded,
          dangerOutline: true,
          expand: true,
          onPressed: busy ? null : onReject,
        ),
        AppSpace.gapSm,
        Text('ad6_decision_note'.tr, textAlign: TextAlign.center, style: AppType.meta(context)),
      ]),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      who,
      const SizedBox(height: AdmSplit.gap),
      decision,
    ]);
  }
}

