// The teacher payouts' sheets and rows from plain values (the reference's SupFinance 012-016): the "did the money
// leave?" resolve sheet, the manual "mark as paid" side sheet, a teacher's permission row and the settings' two
// cards. The page (admin_payouts_page.dart) owns the providers, the file picker and the requests; the goldens and
// the layout harness pump these views directly.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;

import 'sup/sup_parts_e.dart' show SupConfirmView, SupNote;
import 'sup/sup_parts_e_ads.dart' show SupOption;
import 'sup/sup_parts_i.dart' show SupSheetFrame;

/// Resolve a transfer the provider never confirmed: "yes, it left" (with the provider's reference) or "no".
class PayoutResolveView extends StatefulWidget {
  const PayoutResolveView({
    super.key,
    required this.amount,
    required this.who,
    required this.onConfirm,
    required this.onCancel,
    this.busy = false,
  });

  final String amount, who;
  final void Function(bool sent, String reference) onConfirm;
  final VoidCallback onCancel;
  final bool busy;

  @override
  State<PayoutResolveView> createState() => _PayoutResolveViewState();
}

class _PayoutResolveViewState extends State<PayoutResolveView> {
  final _ref = TextEditingController();
  bool _sent = true;

  @override
  void dispose() {
    _ref.dispose();
    super.dispose();
  }

  void _confirm() {
    final ref = _ref.text.trim();
    if (_sent && ref.isEmpty) {
      showAppNotice('admin_enter_the_reference'.tr, error: true);
      return;
    }
    widget.onConfirm(_sent, _sent ? ref : '');
  }

  @override
  Widget build(BuildContext context) {
    return SupConfirmView(
      icon: Icons.warning_amber_rounded,
      danger: true,
      title: 'a2k_po_rs_title'.tr,
      message: 'a2k_po_rs_line'.tr.replaceAll('{amount}', widget.amount).replaceAll('{who}', widget.who),
      confirmLabel: 'a2k_po_rs_ok'.tr,
      busy: widget.busy,
      onCancel: widget.onCancel,
      onConfirm: _confirm,
      extra: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        SupOption(
          key: const ValueKey('po_resolve.sent'),
          title: 'a2k_po_rs_yes'.tr,
          subtitle: 'a2k_po_rs_yes_sub'.tr,
          selected: _sent,
          onTap: () => setState(() => _sent = true),
        ),
        AppSpace.gapSm,
        SupOption(
          key: const ValueKey('po_resolve.not_sent'),
          title: 'a2k_po_rs_no'.tr,
          subtitle: 'a2k_po_rs_no_sub'.tr,
          selected: !_sent,
          onTap: () => setState(() => _sent = false),
        ),
        if (_sent) ...[
          AppSpace.gapMd,
          AppField(controller: _ref, label: 'a2k_po_ref'.tr, ltr: true, required: true),
        ],
      ]),
    );
  }
}

/// The manual "mark as paid" side sheet: the request's amount on top, the reference, the receipt drop area and a
/// warning. The file itself is picked and held by the page ([onPick], [fileName], [preview]).
class PayoutMarkPaidView extends StatelessWidget {
  const PayoutMarkPaidView({
    super.key,
    required this.amount,
    required this.who,
    required this.method,
    required this.reference,
    required this.onPick,
    required this.onSubmit,
    required this.onCancel,
    this.destination,
    this.fileName,
    this.isPdf = false,
    this.preview,
  });

  final String amount, who, method;
  final String? destination, fileName;
  final bool isPdf;
  final TextEditingController reference;
  final Widget? preview;
  final VoidCallback onPick, onSubmit, onCancel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = appKitTone(context, AppTone.warning);
    final dest = destination == null || destination!.isEmpty ? who : '$who، $destination';
    return SupSheetFrame(
      title: 'a2k_po_paid_title'.tr,
      subtitle: 'a2k_po_paid_sub'.tr,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Container(
          padding: const EdgeInsets.all(AppSpace.md),
          decoration: BoxDecoration(
            color: c.kit.well,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: c.divider, width: AppBorder.hairline),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(dest, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            AppSpace.gapXs,
            Text(amount, style: AppType.headline(context).copyWith(color: c.textDark)),
          ]),
        ),
        AppSpace.gapMd,
        AppFieldLabel('a2k_po_method'.tr),
        Container(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          alignment: AlignmentDirectional.centerStart,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
          decoration: BoxDecoration(
            color: c.kit.well,
            borderRadius: BorderRadius.circular(AppRadius.control),
            border: Border.all(color: c.divider, width: AppBorder.hairline),
          ),
          child: Text(method, style: AppType.body(context).copyWith(color: c.textDark)),
        ),
        AppSpace.gapMd,
        AppField(
          key: const ValueKey('po_paid.ref'),
          controller: reference,
          label: 'a2k_po_ref'.tr,
          helper: 'a2k_po_ref_help'.tr,
          ltr: true,
          required: true,
        ),
        AppSpace.gapMd,
        AppFieldLabel('a2k_po_receipt'.tr),
        Semantics(
          button: true,
          label: fileName ?? 'a2k_po_drop'.tr,
          child: InkWell(
            key: const ValueKey('po_paid.pick'),
            onTap: onPick,
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: Container(
              padding: const EdgeInsets.all(AppSpace.lg),
              decoration: BoxDecoration(
                color: fileName == null ? k.tint : c.cardBg,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: fileName == null ? k.color : c.divider, width: AppBorder.strong),
              ),
              child: fileName == null
                  ? Column(mainAxisSize: MainAxisSize.min, children: [
                      Container(
                        width: AppDashSize.avatarSm,
                        height: AppDashSize.avatarSm,
                        decoration: BoxDecoration(color: c.cardBg, borderRadius: BorderRadius.circular(AppRadius.tile)),
                        child: Icon(Icons.upload_rounded, color: k.ink),
                      ),
                      AppSpace.gapSm,
                      Text('a2k_po_drop'.tr, textAlign: TextAlign.center, style: AppType.label(context).copyWith(color: c.textDark)),
                      Text('a2k_po_drop_hint'.tr, textAlign: TextAlign.center, style: AppType.meta(context)),
                    ])
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                      Row(children: [
                        Icon(isPdf ? Icons.picture_as_pdf_rounded : Icons.image_rounded, color: c.primary),
                        AppSpace.gapXs,
                        Expanded(
                          child: Text(fileName!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textDirection: TextDirection.ltr,
                              style: AppType.label(context).copyWith(color: c.textDark)),
                        ),
                        AppSpace.gapXs,
                        Flexible(child: Text('admin_change_receipt'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.primary))),
                      ]),
                      if (preview != null) ...[
                        AppSpace.gapSm,
                        ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.chip),
                          child: SizedBox(height: AppDashSize.ring * 2, child: preview),
                        ),
                      ],
                    ]),
            ),
          ),
        ),
        AppSpace.gapMd,
        SupNote(text: 'a2k_po_paid_warn'.tr, tone: AppTone.warning, icon: Icons.warning_amber_rounded, dense: true),
      ]),
      actions: [
        Expanded(
          flex: 3,
          child: AppButton.primary(
            key: const ValueKey('po_paid.ok'),
            label: 'admin_confirm_transfer'.tr,
            icon: Icons.check_rounded,
            expand: true,
            onPressed: onSubmit,
          ),
        ),
        Expanded(flex: 2, child: AppButton.secondary(label: 'cancel'.tr, expand: true, onPressed: onCancel)),
      ],
    );
  }
}

/// One teacher in the "who may withdraw" list: avatar, name, the methods and accounts, the permission and Edit.
class PayoutTeacherRow extends StatelessWidget {
  const PayoutTeacherRow({
    super.key,
    required this.name,
    required this.methods,
    required this.accounts,
    required this.permission,
    required this.onEdit,
    this.email,
    this.last = false,
  });

  final String name;
  final String? email;
  final List<String> methods;
  final int accounts;

  /// true allowed, false blocked, null follows the global switch.
  final bool? permission;
  final VoidCallback onEdit;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final acc = accounts <= 0
        ? 'a2k_po_t_noacc'.tr
        : countText(accounts,
            ar1: 'حساب واحد', ar2: 'حسابين', arFew: '{n} حسابات', arMany: '{n} حساب', en1: 'one account', en: '{n} accounts');
    final line = '${methods.isEmpty ? 'a2k_po_t_nomethod'.tr : methods.join('، ')} · $acc';
    final badge = AppStatusBadge(
      label: permission == null ? 'admin_follows_global'.tr : (permission! ? 'admin_allowed'.tr : 'admin_blocked'.tr),
      tone: permission == null ? AppTone.neutral : (permission! ? AppTone.success : AppTone.danger),
      dense: true,
    );
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.mobile;
    return InkWell(
      onTap: onEdit,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline)),
        ),
        child: Row(children: [
          AppAvatar(name: name, size: AppDashSize.ringSm),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark)),
              Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              if (!phone && email != null && email!.isNotEmpty)
                Text(email!, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: AppType.meta(context)),
              if (phone) ...[AppSpace.gapXs, badge],
            ]),
          ),
          if (!phone) ...[AppSpace.gapSm, badge],
          AppSpace.gapXs,
          AppIconButton(icon: Icons.edit_outlined, tooltip: 'a2k_edit'.tr, onPressed: onEdit),
        ]),
      ),
    );
  }
}
