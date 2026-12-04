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
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/core/share/external_link.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/master_detail/entity_chip.dart' show EntityGuardedChip;
import 'package:flutter_education_app/design/master_detail/entity_specs.dart' show mdAgo;
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart';
import 'package:flutter_education_app/features/payments/enrollment_request/teacher_transfers_provider.dart';
import 'package:flutter_education_app/utils/widget/swipe_request_card.dart' show SwipeRequestCard, showRequestSnack;
import 'package:provider/provider.dart';

import '../adm_kit.dart' show AdmPage;
import '../sup/sup_kit.dart' show SupHeroButton, SupPage;
import '../sup/sup_parts_e.dart' show SupCardHead;
import '../sup/sup_parts_k.dart';

/// "450.00 SAR".
String _money(double v, String currency) => '${v.toStringAsFixed(v.truncateToDouble() == v ? 0 : 2)} $currency';

/// The review of the transfers waiting (see the file header). Reads the app-wide [TeacherTransfersProvider].
class AdminTransferReview extends StatefulWidget {
  const AdminTransferReview({super.key});

  @override
  State<AdminTransferReview> createState() => _AdminTransferReviewState();
}

class _AdminTransferReviewState extends State<AdminTransferReview> {
  int _at = 0;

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
      body = AppEmpty(icon: Icons.task_alt_rounded, title: 'no_pending_requests'.tr);
    } else if (wide) {
      body = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(flex: 3, child: _ReceiptCard(x: x)),
        AppSpace.gapMd,
        Expanded(
          flex: 2,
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
          AppSpace.gapMd,
          _StudentCard(x: x, busy: ctl.busy, onApprove: ctl.approve, onReject: ctl.reject),
        ]),
      );
    }

    final c = context.colors;
    final counter = Container(
      constraints: const BoxConstraints(minHeight: AppTouch.min),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c.heroGlass, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Text('a2k_tr_of'.tr.replaceAll('{i}', '${at + 1}').replaceAll('{n}', '$n'),
          maxLines: 1, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w600)),
    );
    return AdmPage(
      kicker: 'a2k_tr_kicker'.tr,
      title: 'a2k_tr_title'.tr,
      headline: x == null
          ? 'transfer_requests_title'.tr
          : 'a2k_tr_headline'.tr.replaceAll('{name}', x.studentName).replaceAll('{amount}', _money(x.amount, x.currency)),
      subtitle: 'a2k_tr_line'.tr,
      onRefresh: p.load,
      width: AppWidth.wide,
      actions: n < 2
          ? const []
          : [
              SupHeroButton(label: 'a2k_prev'.tr, icon: Icons.arrow_back_rounded, onTap: at > 0 ? () => setState(() => _at = at - 1) : null),
              counter,
              SupHeroButton(label: 'a2k_next'.tr, icon: Icons.arrow_forward_rounded, onTap: at < n - 1 ? () => setState(() => _at = at + 1) : null),
            ],
      stats: [
        if (p.hasLoaded) AppHeroStat(value: '${p.total > n ? p.total : n}', label: 't1_hm_tr_waiting'.tr),
        if (p.hasLoaded && n > 0 && currencies.length == 1) AppHeroStat(value: _money(total, currencies.first), label: 't1_hm_tr_total'.tr),
        if (x != null) AppHeroStat(value: mdAgo(x.submittedAt.toUtc()), label: 'a2k_tr_sent'.tr),
      ],
      body: ListView(padding: SupPage.bodyPadding(context), children: [
        if (!wide && x != null) ...[const _SwipeHint(), AppSpace.gapSm],
        body,
      ]),
    );
  }
}

/// Where to swipe on a phone: toward the end approves, toward the start rejects (the swipe card's directions),
/// each arrow pointing the way.
class _SwipeHint extends StatelessWidget {
  const _SwipeHint();

  @override
  Widget build(BuildContext context) {
    final style = AppType.meta(context);
    return Row(children: [
      Icon(Icons.arrow_back_rounded, size: AppIconSize.sm, color: style.color),
      const SizedBox(width: AppSpace.xxs),
      Expanded(child: Text('a2k_tr_swipe_reject'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
      Expanded(child: Text('a2k_tr_swipe_approve'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end, style: style)),
      const SizedBox(width: AppSpace.xxs),
      Icon(Icons.arrow_forward_rounded, size: AppIconSize.sm, color: style.color),
    ]);
  }
}

/// The receipt: the title with Zoom (the receipt sheet) and Open (the browser), the receipt on its canvas.
class _ReceiptCard extends StatelessWidget {
  const _ReceiptCard({required this.x});

  final PendingTransfer x;

  @override
  Widget build(BuildContext context) {
    final url = x.proofImageUrl;
    Widget tool(IconData icon, String tip, VoidCallback? onTap) => AppIconButton(icon: icon, tooltip: tip, onPressed: onTap);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        SupCardHead(
          'a2k_tr_receipt'.tr,
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            tool(Icons.zoom_in_rounded, 'a2k_zoom'.tr,
                url.isEmpty ? null : () => showSupReceipt(context, url: url, subtitle: '${x.studentName}، ${x.transferReference ?? '#${x.paymentId}'}')),
            AppSpace.gapXs,
            tool(Icons.link_rounded, 'a2k_open_browser'.tr, url.isEmpty ? null : () => openExternalLink(url, webOnlyWindowName: '_blank')),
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
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          AppAvatar(name: x.studentName, size: AppTouch.min),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              // D-290: a teacher and an admin both read this queue, so the server says per mention whether it opens
              EntityGuardedChip(EntityRef(EntityKind.student, x.studentId, label: x.studentName), maxWidth: AppWidth.chip),
              if ((x.studentPhone ?? '').isNotEmpty)
                Text(x.studentPhone!, textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
          AppSpace.gapXs,
          AppStatusBadge(label: 'pl_status_pending'.tr, tone: AppTone.warning, dense: true),
        ]),
        AppSpace.gapMd,
        supFactGrid([
          SupFact(
            label: 'a2k_tr_course'.tr,
            value: x.courseName,
            child: EntityGuardedChip(EntityRef(EntityKind.course, x.courseId, label: x.courseName), maxWidth: AppWidth.chip),
          ),
          SupFact(label: 'plan_label'.tr, value: x.plan == null ? '' : PlanKeys.titleKey(x.plan!).tr),
          SupFact(label: 'payment_method_title'.tr, value: x.isBankTransfer ? 'transfer_bank_title'.tr : 'transfer_instapay_title'.tr),
          SupFact(label: 'reference_number'.tr, value: x.transferReference ?? '', ltr: true),
          SupFact(label: 'sender_name_label'.tr, value: x.senderName),
          SupFact(label: 'sender_phone_short'.tr, value: x.senderPhone ?? '', ltr: true),
        ]),
        AppSpace.gapMd,
        SupPriceRows(rows: rows),
        AppSpace.gapLg,
        Row(children: [
          Expanded(
            child: AppButton.danger(
              key: const ValueKey('transfer_review.reject'),
              label: 'pl_reject'.tr,
              icon: Icons.close_rounded,
              dangerOutline: true,
              expand: true,
              onPressed: busy ? null : onReject,
            ),
          ),
          AppSpace.gapSm,
          Expanded(
            flex: 2,
            child: AppButton.primary(
              key: const ValueKey('transfer_review.approve'),
              label: 'a2k_tr_approve'.tr,
              icon: Icons.check_rounded,
              busy: busy,
              expand: true,
              onPressed: busy ? null : onApprove,
            ),
          ),
        ]),
        AppSpace.gapSm,
        Text('a2k_tr_approve_note'.tr, textAlign: TextAlign.center, style: AppType.meta(context).copyWith(color: c.textMedium)),
      ]),
    );
  }
}

