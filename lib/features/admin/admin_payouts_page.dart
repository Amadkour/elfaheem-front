// lib/features/admin/admin_payouts_page.dart
//   Requests  — approve (auto-transfers Moyasar/Paymob), mark paid (manual), reject, retry, sync, resolve
//   Teachers  — who may withdraw: follow global · allow · block, and which methods
//   Settings  — allow all teachers · allowed methods · minimum · automatic transfer on/off
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/display/app_fonts.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart' show EntityKind;
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:provider/provider.dart';

import '../../utils/widget/primary_button.dart';
import 'package:flutter_education_app/features/profile/teacher/payout/teacher_payouts_screen.dart' as tp show statusLabel;
import 'admin_common.dart';
import 'admin_models.dart';
import 'admin_money_p8.dart' show numText, parseAmountLoose;
import 'sup/sup_kit.dart';
import 'admin_providers.dart';
import 'admin_table_export.dart' show adminWithdrawalsExport, exportFetched;
import 'receipt_viewer.dart';
import 'admin_payouts_sheets.dart';
import 'sup/sup_parts_d.dart' show SupGrid, supDialogMode;
import 'sup/sup_parts_e.dart' show SupCardHead, SupConseq, SupNote, showSupConfirm;
import 'sup/sup_parts_fin.dart';
import 'sup/sup_parts_i.dart' show supInkGradient;
import 'sup/sup_parts_k.dart' show showSupReason;

class AdminPayoutsPage extends StatefulWidget {
  const AdminPayoutsPage({super.key});

  @override
  State<AdminPayoutsPage> createState() => _AdminPayoutsPageState();
}

class _AdminPayoutsPageState extends State<AdminPayoutsPage> {
  final _requests = AdminPayoutRequestsProvider();
  final _teachers = AdminPayoutTeachersProvider();
  final _settings = AdminPayoutSettingsProvider();
  final _visited = <int>{0};
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _requests.refresh();
  }

  @override
  void dispose() {
    _requests.dispose();
    _teachers.dispose();
    _settings.dispose();
    super.dispose();
  }

  /// The request the hero's "approve selected" acts on: the selected one while it is still pending, else the first
  /// pending request on screen (the same confirmation as the row's tick).
  Withdrawal? _selectedPending() {
    final p = _requests;
    final pend = p.visible.where((w) => w.status == 'pending').toList();
    return pend.where((w) => w.id == p.selectedId).firstOrNull ?? pend.firstOrNull;
  }

  Future<void> _approveSelected() async {
    final w = _selectedPending();
    if (w != null) await _approve(context, _requests, w);
  }

  void _go(int i) {
    if (i == _tab) return;
    setState(() {
      _tab = i;
      if (_visited.add(i)) _load(i);
    });
  }

  void _load(int i) {
    switch (i) {
      case 0:
        _requests.refresh();
      case 1:
        _teachers.refresh();
      default:
        _settings.load();
    }
  }

  Future<void> _export() async {
    await exportFetched(
      context,
      fetch: (job) => _requests.fetchEvery(),
      build: adminWithdrawalsExport,
      filters: {if (_requests.status != null) t('الحالة', 'Status'): _requests.status!},
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AdminPayoutRequestsProvider>.value(value: _requests),
        ChangeNotifierProvider<AdminPayoutTeachersProvider>.value(value: _teachers),
        ChangeNotifierProvider<AdminPayoutSettingsProvider>.value(value: _settings),
      ],
      child: ListenableBuilder(
        listenable: _requests,
        builder: (context, _) {
          final waiting = _requests.pendingCount;
          final money0 = (_requests.pendingMoney.entries.toList()..sort((a, b) => a.key.compareTo(b.key))).firstOrNull;
          final paid0 = (_requests.paidThisMonth.entries.toList()..sort((a, b) => a.key.compareTo(b.key))).firstOrNull;
          final oldest = _requests.oldestPending;
          final age = oldest == null ? 0 : AppTime.now().difference(oldest).inDays;
          final settle = _requests.failedCount + _requests.unknownCount;
          return SupPage(
            title: 'admin_teacher_payouts'.tr,
            kicker: 'admin_teacher_payouts'.tr,
            headline: waiting > 0
                ? countText(waiting,
                    ar1: 'طلب سحب واحد ينتظرك',
                    ar2: 'طلبا سحب ينتظرانك',
                    arFew: '{n} طلبات سحب تنتظرك',
                    arMany: '{n} طلب سحب ينتظرك',
                    en1: 'One withdrawal request is waiting for you',
                    en: '{n} withdrawal requests are waiting for you') +
                (age > 0
                    ? countText(age,
                        ar1: '، أقدمها من يوم',
                        ar2: '، أقدمها من يومين',
                        arFew: '، أقدمها من {n} أيام',
                        arMany: '، أقدمها من {n} يومًا',
                        en1: ', the oldest from a day ago',
                        en: ', the oldest from {n} days ago')
                    : '')
                : 'a2_payouts_head_none'.tr,
            line: 'a2_payouts_line'.tr,
            onRefresh: () async => _load(_tab),
            updatedAt: _tab == 0 ? _requests.loadedAt : null,
            actions: [
              SupHeroButton(
                label: 'a2_export'.tr,
                icon: Icons.download_rounded,
                onTap: _tab == 0 && _requests.loaded && _requests.rows.isNotEmpty ? _export : null,
              ),
              // off, not gone, on the other tabs: a hero that shrinks under the finger takes its tabs off a phone's screen
              if (_selectedPending() != null)
                AppButton.primary(label: 'a2f_approve_selected'.tr, icon: Icons.check_rounded, onPressed: _tab == 0 ? _approveSelected : null),
            ],
            stats: [
              AppHeroStat(
                  value: money0 == null ? '0' : finMoney(money0.value, money0.key),
                  label: '${t('بانتظار الاعتماد', 'Awaiting approval')}${t('، ', ', ')}${countText(waiting, ar1: 'طلب واحد', ar2: 'طلبان', arFew: '{n} طلبات', arMany: '{n} طلبًا', en1: 'one request', en: '{n} requests')}',
                  onTap: () => _go(0)),
              AppHeroStat(value: appNumber(settle), label: 'a2f_need_settlement'.tr, onTap: () => _go(0)),
              AppHeroStat(
                  value: appNumber(_requests.unknownCount),
                  label: 'a2f_unconfirmed_transfer'.tr,
                  delta: _requests.unknownCount > 0 ? 'a2f_needs_settlement'.tr : null),
              AppHeroStat(value: paid0 == null ? '0' : finMoney(paid0.value, paid0.key), label: 'a2f_paid_this_month'.tr),
            ],
            tabs: [
              supTab('admin_requests'.tr, count: waiting),
              supTab('admin_teachers'.tr),
              supTab('admin_settings'.tr),
            ],
            tab: _tab,
            onTab: _go,
            body: SupTabStack(
              index: _tab,
              children: [
                const _RequestsView(),
                _visited.contains(1) ? const _TeachersView() : const SizedBox.shrink(),
                _visited.contains(2) ? const _SettingsView() : const SizedBox.shrink(),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Requests
// ═════════════════════════════════════════════════════════════════════════════

AppTone _statusTone(String s) => switch (s) {
      'paid' => AppTone.success,
      'rejected' => AppTone.danger,
      'approved' => AppTone.brand,
      _ => AppTone.warning,
    };

String _stateLabel(String state) => switch (state) {
      'paid' => 'admin_provider_paid'.tr,
      'processing' => 'admin_processing_at_provider'.tr,
      'failed' => 'admin_transfer_failed'.tr,
      'unknown' => 'admin_unconfirmed'.tr,
      _ => '',
    };

AppTone _stateTone(String state) => switch (state) {
      'paid' => AppTone.success,
      'processing' => AppTone.brand,
      'failed' => AppTone.danger,
      'unknown' => AppTone.warning,
      _ => AppTone.neutral,
    };

/// "1,200 EGP": the amount of a withdrawal with the currency the server pays it out in.
String _amountText(Withdrawal w) => finMoney(w.amount, w.currency);

/// The requests (the reference's SupFinance `screen=payouts`): status chips with the waiting count, a search, then a
/// table on a wide screen (the teacher, amount, method, status, requested date, approve / reject / more) with the
/// selected request's details in a side panel; one card per request on a phone (a tap opens the details sheet).
class _RequestsView extends StatefulWidget {
  const _RequestsView();

  @override
  State<_RequestsView> createState() => _RequestsViewState();
}

class _RequestsViewState extends State<_RequestsView> {
  int? _selected;

  static const _statuses = ['pending', 'approved', 'paid', 'rejected'];

  static String _statusText(String s) => switch (s) {
        'pending' => 'admin_pending_3'.tr,
        'approved' => 'admin_approved'.tr,
        'paid' => 'admin_paid_2'.tr,
        _ => 'admin_rejected'.tr,
      };

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminPayoutRequestsProvider>();
    final rows = p.visible;
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= Breakpoints.desktop;
    final phone = width < Breakpoints.mobile;
    final sel = rows.where((w) => w.id == _selected).firstOrNull ?? rows.firstOrNull;

    final chips = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
      for (final st in _statuses)
        AppChoiceChip(
          label: st == 'pending' && p.pendingCount > 0 ? '${_statusText(st)} ${appNumber(p.pendingCount)}' : _statusText(st),
          selected: p.status == st && p.stateFilter == null,
          onTap: () => p.setStatus(st),
        ),
      for (final (st, n) in [('failed', p.failedCount), ('unknown', p.unknownCount)])
        AppChoiceChip(
          label: n > 0 ? '${_stateLabel(st)} ${appNumber(n)}' : _stateLabel(st),
          selected: p.status == 'approved' && p.stateFilter == st,
          onTap: () => p.setStatus('approved', state: st),
        ),
      AppChoiceChip(label: 'a2a_po_all'.tr, selected: p.status == null, onTap: () => p.setStatus(null)),
    ]);
    final search = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppWidth.control),
      child: AppSearchField(hint: t('ابحث باسم المعلّم', 'Search by teacher name'), onChanged: p.setQuery),
    );

    Widget list;
    if (!p.loaded && p.isLoading) {
      list = const AppListSkeleton(items: 4);
    } else if (p.error != null && p.rows.isEmpty) {
      list = AppErrorState(message: p.error!, onRetry: p.refresh);
    } else if (rows.isEmpty) {
      list = AppEmpty(icon: Icons.account_balance_wallet_outlined, title: 'admin_no_requests'.tr);
    } else {
      list = FinTable(
        actionSlots: 3,
        columns: [
          FinCol(t('المعلّم', 'Teacher'), flex: 25, primary: true),
          FinCol(t('المبلغ', 'Amount'), flex: 16),
          FinCol(t('الطريقة', 'Method'), flex: 17),
          FinCol(t('الحالة', 'Status'), flex: 15),
          FinCol(t('تاريخ الطلب', 'Requested'), flex: 14),
        ],
        rows: rows.length,
        selected: (r) => wide && sel?.id == rows[r].id,
        tint: (r) => sel?.id == rows[r].id ? Color.alphaBlend(context.colors.kit.warmTone.tint.withValues(alpha: .55), context.colors.cardBg) : null,
        onTap: (r) {
          final w = rows[r];
          p.selectedId = w.id;
          setState(() => _selected = w.id);
          if (!wide) _showDetails(context, w);
        },
        actions: (context, r) => _rowActions(context, p, rows[r]),
        cell: (context, r, c) {
          final w = rows[r];
          return switch (c) {
            0 => FinPerson(name: _who(w)),
            1 => FinAmount(w.amount, w.currency),
            2 => Text(payoutMethodLabel(w.method)),
            3 => w.state != 'none' && _stateLabel(w.state).isNotEmpty && w.status == 'approved'
                ? AppStatusBadge(label: _stateLabel(w.state), tone: w.state == 'unknown' ? AppTone.danger : _stateTone(w.state), dense: true)
                : AppStatusBadge(label: tp.statusLabel(w.status), tone: _statusTone(w.status), dense: true),
            _ => Text(finDay(w.requestedAt)),
          };
        },
      );
    }
    final more = p.hasMore
        ? Padding(
            padding: const EdgeInsets.only(top: AppSpace.sm),
            child: Center(
              child: p.loadingMore
                  ? const AppBusySpinner()
                  : TextButton(onPressed: p.loadMore, child: Text(t('عرض المزيد', 'Show more'))),
            ),
          )
        : const SizedBox.shrink();
    final main = AppCard(
      padding: EdgeInsets.all(phone ? AppSpace.sm + AppSpace.hair : AppSpace.lg - AppSpace.xxs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        chips,
        AppSpace.gapSm,
        Align(alignment: AlignmentDirectional.centerStart, child: search),
        AppSpace.gapSm,
        list,
        more,
      ]),
    );
    final detail = sel == null ? null : AppCard(child: _RequestDetail(w: sel));
    return ListView(padding: SupPage.bodyPadding(context), children: [
      if (wide && detail != null)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 21, child: main),
          AppSpace.gapMd,
          Expanded(flex: 10, child: detail),
        ])
      else ...[
        main,
        // the selected request under the list, as on the reference's phone
        if (detail != null && phone) ...[AppSpace.gapMd, detail],
      ],
    ]);
  }
}

/// The row's buttons: approve and reject of a waiting request, Settle of an unconfirmed transfer, the rest in a ⋮ menu.
List<Widget> _rowActions(BuildContext context, AdminPayoutRequestsProvider p, Withdrawal w) {
  if (p.busy.contains(w.id)) return const [SizedBox(width: AppTouch.min, child: Center(child: AppBusySpinner()))];
  final actions = _actionsFor(context, p, w);
  final approve = w.status == 'pending' ? actions.where((a) => a.icon == Icons.check_rounded).firstOrNull : null;
  final reject = w.status == 'pending' ? actions.where((a) => a.danger).firstOrNull : null;
  final settle = actions.where((a) => a.icon == Icons.rule_rounded).firstOrNull;
  return [
    if (approve != null) FinSquare(icon: Icons.check_rounded, tooltip: approve.label, tone: AppTone.success, onTap: () => approve.onTap()),
    if (reject != null) FinSquare(icon: Icons.close_rounded, tooltip: reject.label, tone: AppTone.danger, onTap: () => reject.onTap()),
    if (settle != null)
      AppButton.danger(label: t('تسوية', 'Settle'), size: AppButtonSize.sm, dangerOutline: true, onPressed: () => settle.onTap()),
    FinMenu(items: [
      finItem(Icons.info_outline_rounded, t('تفاصيل الطلب', 'Request details'), () => _showDetails(context, w)),
      for (final a in actions)
        if (a != approve && a != reject && a != settle) finItem(a.icon, a.label, () => a.onTap()),
    ]),
  ];
}

/// The request's actions as buttons: the first one filled, the others outlined (a reject in the danger ink).
class _ActionButtons extends StatelessWidget {
  const _ActionButtons({required this.w});
  final Withdrawal w;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminPayoutRequestsProvider>();
    final actions = [for (final a in _actionsFor(context, p, w)) if (a.icon != Icons.receipt_long_rounded) a];
    if (actions.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.sm),
      child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (var i = 0; i < actions.length; i++)
          if (i == 0 && !actions[i].danger)
            AppButton.primary(label: actions[i].label, icon: actions[i].icon == Icons.check_rounded ? Icons.send_rounded : actions[i].icon, onPressed: actions[i].onTap)
          else if (actions[i].danger)
            AppButton.danger(label: actions[i].label, onPressed: actions[i].onTap, dangerOutline: true)
          else
            AppButton.secondary(label: actions[i].label, icon: actions[i].icon, onPressed: actions[i].onTap),
      ]),
    );
  }
}

/// The selected request beside the table (the reference's side panel): the amount on a dark card, the account,
/// method, reference and note, then the actions.
class _RequestDetail extends StatelessWidget {
  const _RequestDetail({required this.w});
  final Withdrawal w;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = context.watch<AdminPayoutRequestsProvider>();
    Widget kv(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs + AppSpace.xxs / 2),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: AppWidth.chip * .6, child: Text(k, style: AppType.meta(context))),
            Expanded(child: Text(v, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700))),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
            child: Text('${'a2a_po_request_of'.tr} ${_who(w)}', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context))),
        AppSpace.gapXs,
        AppStatusBadge(label: tp.statusLabel(w.status), tone: _statusTone(w.status), dense: true),
      ]),
      AppSpace.gapMd,
      Container(
        padding: const EdgeInsets.all(AppSpace.md),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.cardWide),
          gradient: supInkGradient(context),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('a2a_po_amount'.tr, style: AppType.meta(context).copyWith(color: c.onHero.withValues(alpha: .8))),
          const SizedBox(height: AppSpace.xxs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(_amountText(w), style: AppType.figureLarge(context).copyWith(color: c.onHero)),
          ),
          if (w.balanceAfter != null) ...[
            const SizedBox(height: AppSpace.xxs),
            Text('${t('الرصيد بعد التحويل', 'Balance after the transfer')}: ${finMoney(w.balanceAfter!, w.currency)}', style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
          ],
          if (w.state != 'none' && _stateLabel(w.state).isNotEmpty) ...[
            const SizedBox(height: AppSpace.xxs),
            Text(_stateLabel(w.state), style: AppType.meta(context).copyWith(color: c.onHero.withValues(alpha: .8))),
          ],
        ]),
      ),
      AppSpace.gapSm,
      kv('account'.tr, payoutDestinationSummary(w.destination)),
      kv(t('الطريقة', 'Method'), payoutMethodLabel(w.method)),
      kv('a2a_po_number'.tr, 'PO-${w.id}'),
      if (w.providerReference != null) kv('admin_reference'.tr, w.providerReference!),
      if (w.bankReference != null) kv('admin_transfer_ref'.tr, w.bankReference!),
      if (w.note != null) kv('admin_teacher_note'.tr, w.note!),
      if (w.rejectedReason != null) kv('admin_reason'.tr, w.rejectedReason!),
      kv('admin_requested'.tr, finAgo(w.requestedAt)),
      if (w.error != null && w.state != 'paid')
        Container(
          margin: const EdgeInsets.only(top: AppSpace.xs),
          padding: const EdgeInsets.all(AppSpace.xs),
          decoration: BoxDecoration(color: c.dangerTint, borderRadius: AppRadius.chipAll),
          child: Text(w.error!, style: AppType.meta(context).copyWith(color: c.danger)),
        ),
      if (!p.busy.contains(w.id)) _ActionButtons(w: w),
      if (w.receiptUrl != null)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => _openReceipt(context, p, w),
            icon: const Icon(Icons.receipt_long_rounded, size: AppIconSize.sm),
            label: Text('admin_view_receipt'.tr),
          ),
        ),
    ]);
  }
}

List<AppRowAction<Withdrawal>> _actionsFor(BuildContext context, AdminPayoutRequestsProvider p, Withdrawal w) {
  if (p.busy.contains(w.id)) return const [];
  final approvedAuto = w.status == 'approved' && w.provider != null;
  return [
    if (w.status == 'pending')
      AppRowAction(
        icon: Icons.check_rounded,
        label: w.automatic ? 'admin_approve_send'.tr : 'request_approve'.tr,
        onTap: () => _approve(context, p, w),
      ),
    if (w.status == 'pending')
      AppRowAction(icon: Icons.close_rounded, label: 'request_reject'.tr, danger: true, onTap: () => _reject(context, p, w)),
    if (w.status == 'approved' && w.state == 'processing')
      AppRowAction(icon: Icons.sync_rounded, label: 'admin_sync_status'.tr, onTap: () => p.sync(w.id)),
    if (approvedAuto && (w.state == 'failed' || w.state == 'unknown' || w.state == 'none'))
      AppRowAction(icon: Icons.replay_rounded, label: 'retry'.tr, onTap: () => _retry(context, p, w)),
    if (approvedAuto && w.state == 'unknown')
      AppRowAction(icon: Icons.rule_rounded, label: 'admin_resolve'.tr, onTap: () => _resolve(context, p, w)),
    if (w.status == 'approved' && w.state != 'processing')
      AppRowAction(icon: Icons.price_check_rounded, label: 'admin_mark_paid_manual'.tr, onTap: () => _markPaid(context, p, w)),
    if (w.status == 'approved' && w.state != 'processing' && w.state != 'unknown')
      AppRowAction(icon: Icons.close_rounded, label: 'request_reject'.tr, danger: true, onTap: () => _reject(context, p, w)),
    if (w.receiptUrl != null)
      AppRowAction(icon: Icons.receipt_long_rounded, label: 'admin_view_receipt'.tr, onTap: () => _openReceipt(context, p, w)),
  ];
}

String _who(Withdrawal w) => w.teacherName.isEmpty ? '#${w.teacherId}' : w.teacherName;

/// Approve. This moves REAL money for an automatic method, so the question names the teacher, the amount WITH its
/// currency and the method.
Future<void> _approve(BuildContext context, AdminPayoutRequestsProvider p, Withdrawal w) async {
  final amount = _amountText(w);
  final dest = payoutDestinationSummary(w.destination);
  final ok = await showSupConfirm(
    context,
    icon: Icons.send_rounded,
    tone: AppTone.warning,
    title: 'a2k_po_ap_title'.tr.replaceAll('{amount}', amount).replaceAll('{who}', _who(w)),
    message: w.automatic
        ? 'a2k_po_ap_line_auto'.tr.replaceAll('{method}', payoutMethodLabel(w.method))
        : 'a2k_po_ap_line_manual'.tr,
    consequences: [
      if (dest.isNotEmpty) SupConseq('a2k_po_ap_dest'.tr.replaceAll('{dest}', '$dest · ${payoutMethodLabel(w.method)}'), tone: AppTone.success),
      SupConseq(
          w.balanceAfter == null
              ? t('يُخصم المبلغ من رصيد المعلّم', "The amount is taken from the teacher's balance")
              : t('يُخصم من رصيد المعلّم، ويصبح ${finMoney(w.balanceAfter!, w.currency)}', "Taken from the teacher's balance, which becomes ${finMoney(w.balanceAfter!, w.currency)}"),
          tone: AppTone.success),
      if (w.automatic) SupConseq('a2k_po_ap_noundo'.tr, tone: AppTone.danger),
    ],
    confirmLabel: w.automatic ? 'a2k_po_ap_ok_auto'.tr.replaceAll('{amount}', amount) : 'request_approve'.tr,
  );
  if (ok != null) await p.approve(w.id);
}

Future<void> _reject(BuildContext context, AdminPayoutRequestsProvider p, Withdrawal w) async {
  final reason = await showSupReason(
    context,
    title: t('هل ترفض طلب ${_who(w)}؟', "Reject ${_who(w)}'s request?"),
    line: t('يبقى المبلغ ${_amountText(w)} في رصيد المعلّم، ويصله السبب في إشعار.', "${_amountText(w)} stays in the teacher's balance, and the reason reaches them in a notification."),
    confirmLabel: 'request_reject'.tr,
  );
  if (reason != null && reason.isNotEmpty) await p.reject(w.id, reason);
}

Future<void> _retry(BuildContext context, AdminPayoutRequestsProvider p, Withdrawal w) async {
  final head = '${_who(w)} · ${_amountText(w)} · ${payoutMethodLabel(w.method)}';
  final ok = await appConfirm(
    context,
    message: '$head\n\n${w.state == 'unknown' ? 'admin_it_is_re_sent_with_the_same'.tr : 'admin_send_the_transfer_again'.tr}',
  );
  if (ok) await p.retry(w.id);
}

Future<void> _openReceipt(BuildContext context, AdminPayoutRequestsProvider p, Withdrawal w) async {
  final link = await p.receiptLink(w.id);
  if (!context.mounted) return;
  await openReceipt(context, link);
}

Future<void> _markPaid(BuildContext context, AdminPayoutRequestsProvider p, Withdrawal w) async {
  final result = await showFinSheet<_PaidInput>(context, (_) => _MarkPaidDialog(w));
  if (result == null) return;
  // 1) upload the receipt first — if it fails nothing is marked paid
  final uploaded = await p.uploadReceipt(
    w.id,
    fileName: result.fileName,
    filePath: result.filePath,
    bytes: result.bytes,
  );
  if (!uploaded) return;
  // 2) then confirm the transfer
  await p.markPaid(w.id, result.reference);
}

Future<void> _resolve(BuildContext context, AdminPayoutRequestsProvider p, Withdrawal w) async {
  final r = await showAppSheet<_ResolveInput>(
    context,
    (ctx) => SingleChildScrollView(
      child: PayoutResolveView(
        amount: _amountText(w),
        who: _who(w),
        onCancel: () => Navigator.of(ctx).pop(),
        onConfirm: (sent, ref) => Navigator.of(ctx).pop(_ResolveInput(sent, ref)),
      ),
    ),
    mode: supDialogMode(context),
    width: AppConfirmDialog.maxWidth + AppSpace.xxl,
  );
  if (r == null) return;
  if (!r.sent) {
    await p.resolve(w.id, sent: false);
  } else {
    await p.resolve(w.id, sent: true, reference: r.reference);
  }
}

/// Everything about one request that does not fit a row (account, provider status and references, notes, errors).
void _showDetails(BuildContext context, Withdrawal w) {
  final c = context.colors;
  showAppSheet<void>(
    context,
    (ctx) => AppSheetContent(
      title: _who(w),
      children: [
        Wrap(
          spacing: AppSpace.xs,
          runSpacing: AppSpace.xxs,
          children: [
            AppStatusBadge(label: tp.statusLabel(w.status), tone: _statusTone(w.status)),
            AppStatusBadge(label: payoutMethodLabel(w.method), tone: AppTone.neutral),
            if (w.state != 'none' && _stateLabel(w.state).isNotEmpty)
              AppStatusBadge(label: _stateLabel(w.state), tone: _stateTone(w.state)),
          ],
        ),
        AppSpace.gapSm,
        // the teacher's profile stays one tap away
        adminEntityCell(context, EntityKind.teacher, {'id': w.teacherId, 'name': w.teacherName}),
        AppSpace.gapSm,
        KeyValue(t('المبلغ', 'Amount'), _amountText(w)),
        if (w.teacherGmail.isNotEmpty) KeyValue('admin_teachers'.tr, w.teacherGmail),
        KeyValue('account'.tr, payoutDestinationSummary(w.destination)),
        if (w.providerStatus != null) KeyValue('admin_provider'.tr, w.providerStatus!),
        if (w.providerReference != null) KeyValue('admin_reference'.tr, w.providerReference!),
        if (w.bankReference != null) KeyValue('admin_transfer_ref'.tr, w.bankReference!),
        if (w.note != null) KeyValue('admin_teacher_note'.tr, w.note!),
        if (w.rejectedReason != null) KeyValue('admin_reason'.tr, w.rejectedReason!),
        KeyValue('admin_requested'.tr, finAgo(w.requestedAt)),
        if (w.error != null && w.state != 'paid')
          Container(
            margin: const EdgeInsets.only(top: AppSpace.xs),
            padding: const EdgeInsets.all(AppSpace.xs),
            decoration: BoxDecoration(color: c.dangerTint, borderRadius: AppRadius.chipAll),
            child: Text(w.error!, style: AppType.meta(ctx).copyWith(color: c.danger)),
          ),
      ],
    ),
  );
}

class _ResolveInput {
  const _ResolveInput(this.sent, this.reference);

  final bool sent;
  final String reference;
}

class _PaidInput {
  const _PaidInput(this.reference, this.fileName, {this.filePath, this.bytes});

  final String reference;
  final String fileName;
  final String? filePath; // mobile / desktop
  final Uint8List? bytes; // web (no file path there)
}

/// Confirm a manual transfer: transfer reference + required receipt (image / PDF).
class _MarkPaidDialog extends StatefulWidget {
  const _MarkPaidDialog(this.w);

  final Withdrawal w;

  @override
  State<_MarkPaidDialog> createState() => _MarkPaidDialogState();
}

class _MarkPaidDialogState extends State<_MarkPaidDialog> {
  static const _maxBytes = 10 * 1024 * 1024;
  final _ref = TextEditingController();
  PlatformFile? _file;
  Uint8List? _bytes; // web only (no file path there)

  @override
  void dispose() {
    _ref.dispose();
    super.dispose();
  }

  bool get _isPdf => (_file?.extension ?? '').toLowerCase() == 'pdf';

  Future<void> _pick() async {
    // file_picker v12+: pickFile() returns PlatformFile? (null if cancelled).
    final f = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
    );
    if (f == null) return;

    // Web has no file path — the bytes are the only way to read it.
    Uint8List? bytes;
    if (kIsWeb) {
      try {
        bytes = await f.readAsBytes();
      } catch (_) {
        bytes = null;
      }
    }
    if (kIsWeb ? bytes == null : f.path == null) {
      toast('admin_receipt_read_failed'.tr, error: true);
      return;
    }

    // PlatformFile.size was removed in v12 — length is now a method.
    final size = bytes?.length ?? f.lengthSync() ?? await f.length() ?? 0;
    if (size > _maxBytes) {
      toast('admin_receipt_too_large'.tr, error: true);
      return;
    }
    setState(() {
      _file = f;
      _bytes = bytes;
    });
  }

  Widget _preview(PlatformFile f) {
    Widget broken(BuildContext _, Object _, StackTrace? _) =>
        const Center(child: Icon(Icons.broken_image_rounded, size: 40));
    if (kIsWeb) {
      return Image.memory(
        _bytes!,
        fit: BoxFit.cover,
        cacheWidth: 600,
        errorBuilder: broken,
      );
    }
    return Image.file(
      File(f.path!),
      fit: BoxFit.cover,
      cacheWidth: 600,
      errorBuilder: broken,
    );
  }

  void _submit() {
    if (_ref.text.trim().isEmpty) {
      toast('admin_enter_the_reference'.tr, error: true);
      return;
    }
    if (_file == null) {
      toast('admin_receipt_required'.tr, error: true);
      return;
    }
    final f = _file!;
    Navigator.pop(
      context,
      kIsWeb
          ? _PaidInput(_ref.text.trim(), f.name, bytes: _bytes)
          : _PaidInput(_ref.text.trim(), f.name, filePath: f.path),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.w;
    final f = _file;
    return PayoutMarkPaidView(
      amount: _amountText(w),
      who: _who(w),
      destination: payoutDestinationSummary(w.destination),
      method: payoutMethodLabel(w.method),
      reference: _ref,
      fileName: f?.name,
      isPdf: _isPdf,
      // FIXED height inside the view; cacheWidth keeps a 12 MP camera photo from being decoded in full.
      preview: f != null && !_isPdf ? _preview(f) : null,
      onPick: _pick,
      onSubmit: _submit,
      onCancel: () => Navigator.of(context).pop(),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Teachers (who may withdraw)
// ═════════════════════════════════════════════════════════════════════════════

class _TeachersView extends StatelessWidget {
  const _TeachersView();

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminPayoutTeachersProvider>();
    final only = p.only;
    Widget list;
    if (!p.loaded && p.error == null) {
      list = const AppListSkeleton(items: 4, padding: EdgeInsets.zero);
    } else if (p.error != null && p.rows.isEmpty) {
      list = AppErrorState(message: p.error!, onRetry: p.refresh);
    } else if (p.rows.isEmpty) {
      list = AppEmpty(icon: Icons.person_search_rounded, title: 'admin_no_teachers'.tr);
    } else {
      list = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < p.rows.length; i++) _TeacherTile(p.rows[i], last: i == p.rows.length - 1 && !p.hasMore),
        if (p.hasMore)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.sm),
            child: Center(
              child: AppButton.secondary(label: 'a2k_show_more'.tr, busy: p.loadingMore, onPressed: p.loadingMore ? null : p.loadMore),
            ),
          ),
      ]);
    }
    return AppRefresh(
      onRefresh: p.refresh,
      child: ListView(
        padding: SupPage.bodyPadding(context),
        children: [
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SupCardHead('a2k_po_t_head'.tr),
              LayoutBuilder(builder: (context, box) {
                final chips = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                  for (final e in {null: 'filter_all'.tr, 'allowed': 'admin_allowed_2'.tr, 'blocked': 'admin_blocked_2'.tr}.entries)
                    AppChoiceChip(label: e.value, selected: only == e.key, onTap: () => p.setOnly(e.key)),
                ]);
                final search = AppSearchField(hint: 'admin_search_teachers'.tr, onChanged: p.setSearch);
                if (box.maxWidth >= Breakpoints.mobile) {
                  return Row(children: [
                    Expanded(child: chips),
                    AppSpace.gapSm,
                    SizedBox(width: AppWidth.chip * 1.4, child: search),
                  ]);
                }
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [chips, AppSpace.gapSm, search]);
              }),
              AppSpace.gapSm,
              list,
            ]),
          ),
        ],
      ),
    );
  }
}

class _TeacherTile extends StatelessWidget {
  const _TeacherTile(this.row, {this.last = false});

  final Map<String, dynamic> row;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final p = context.read<AdminPayoutTeachersProvider>();
    final override = row['override_enabled']; // true | false | null
    final allowed = asBool(row['effective_allowed']);
    final methods = allowed && row['effective_methods'] is List
        ? (row['effective_methods'] as List).map((e) => payoutMethodLabel('$e')).toList()
        : <String>[];
    return PayoutTeacherRow(
      name: asStr(row['name']),
      email: asStr(row['gmail']),
      methods: methods,
      accounts: asInt(row['accounts_count']),
      permission: override is bool ? override : null,
      last: last,
      onEdit: () => _sheet(context, p),
    );
  }

  Future<void> _sheet(BuildContext context, AdminPayoutTeachersProvider p) {
    const all = ['bank_account', 'instapay', 'moyasar', 'paymob'];
    dynamic enabled = row['override_enabled'];
    bool restrict = row['override_methods'] != null;
    final chosen = <String>{
      ...(row['override_methods'] is List
          ? (row['override_methods'] as List).map((e) => '$e')
          : all),
    };
    bool busy = false;

    return showAdminSheet(context, (ctx) {
      return StatefulBuilder(
        builder: (ctx, setS) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SheetHeader(asStr(row['name'])),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxs, AppSpace.md, AppSpace.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ChoiceRow<dynamic>(
                        label: 'admin_withdrawal_permission'.tr,
                        options: {
                          null: 'admin_follow_global_setting'.tr,
                          true: 'admin_allow'.tr,
                          false: 'admin_block'.tr,
                        },
                        value: enabled,
                        onChanged: (v) => setS(() => enabled = v),
                      ),
                      AppSwitchTile(
                        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
                        title: 'admin_custom_methods_for_this_teacher'.tr,
                        value: restrict,
                        onChanged: (v) => setS(() => restrict = v),
                      ),
                      if (restrict)
                        Wrap(
                          spacing: AppSpace.xs,
                          children: [
                            for (final m in all)
                              FilterChip(
                                label: Text(
                                  payoutMethodLabel(m),
                                  style: TextStyle(fontFamily: AppFonts.family),
                                ),
                                selected: chosen.contains(m),
                                onSelected: (s) => setS(
                                      () => s ? chosen.add(m) : chosen.remove(m),
                                ),
                              ),
                          ],
                        ),
                      const SizedBox(height: AppSpace.md),
                      PrimaryButton(
                        label: 'save'.tr,
                        isLoading: busy,
                        onPressed: () async {
                          if (restrict && chosen.isEmpty) {
                            toast(
                              'admin_pick_at_least_one_method'.tr,
                              error: true,
                            );
                            return;
                          }
                          setS(() => busy = true);
                          // Both keys are always sent: null RESETS a field to "follow the global setting".
                          final ok = await p.save(asInt(row['id']), {
                            'enabled': enabled,
                            'allowed_methods': restrict
                                ? (all.where(chosen.contains).toList())
                                : null,
                          });
                          if (ctx.mounted) {
                            setS(() => busy = false);
                            if (ok) Navigator.pop(ctx);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      );
    });
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Settings
// ═════════════════════════════════════════════════════════════════════════════

class _SettingsView extends StatefulWidget {
  const _SettingsView();

  @override
  State<_SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<_SettingsView> {
  final _min = TextEditingController();
  final _max = TextEditingController();
  String? _filledFrom, _filledMax; // the server's amounts the fields were last filled with
  bool _busy = false; // a save is in flight: the switches ignore taps (no double fire)

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  /// One save at a time; the settings provider replaces its data with the server's answer.
  Future<void> _save(AdminPayoutSettingsProvider p, Map<String, dynamic> body) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await p.save(body);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleAll(AdminPayoutSettingsProvider p, bool v) async {
    final ok = await appConfirm(
      context,
      message: v
          ? t('سيتمكن كل المعلمين من إضافة حساب وطلب سحب أرباحهم. متابعة؟',
              'Every teacher will be able to add an account and withdraw their earnings. Continue?')
          : t('لن يتمكن إلا المعلمون الذين تسمح لهم واحدًا واحدًا من طلب السحب. متابعة؟',
              'Only the teachers you allow one by one will be able to request a withdrawal. Continue?'),
    );
    if (ok) await _save(p, {'payouts_enabled_for_all': v});
  }

  Future<void> _toggleAuto(AdminPayoutSettingsProvider p, bool v) async {
    final ok = await appConfirm(
      context,
      danger: v,
      message: v
          ? t('عند اعتماد طلب سحب عبر Moyasar أو Paymob سيُرسل المال للمعلم تلقائيًا فورًا. تفعيل التحويل التلقائي؟',
              'Approving a Moyasar or Paymob request will send the money to the teacher right away, automatically. Turn automatic transfer on?')
          : t('سيكتفي اعتماد الطلب بتسجيله، وتحوّل المبلغ بنفسك ثم تؤكد التحويل. إيقاف التحويل التلقائي؟',
              'Approving a request will only record it; you transfer the money yourself and then confirm. Turn automatic transfer off?'),
    );
    if (ok) await _save(p, {'payout_auto_enabled': v});
  }

  Future<void> _saveMin(AdminPayoutSettingsProvider p) async {
    final txt = _min.text.trim();
    final v = txt.isEmpty ? null : parseAmountLoose(txt);
    if (txt.isNotEmpty && (v == null || v < 0)) {
      toast('admin_invalid_amount'.tr, error: true);
      return;
    }
    final hasMax = p.data.containsKey('payout_max_amount');
    final maxTxt = _max.text.trim();
    final hi = maxTxt.isEmpty ? null : parseAmountLoose(maxTxt);
    if (hasMax && maxTxt.isNotEmpty && (hi == null || hi <= 0 || (v != null && hi < v))) {
      toast('admin_invalid_amount'.tr, error: true);
      return;
    }
    await _save(p, {'payout_min_amount': v, if (hasMax) 'payout_max_amount': hi});
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminPayoutSettingsProvider>();
    if (p.data.isEmpty) {
      return p.isLoading
          ? const AppLoadingState(shape: AppLoadingShape.form)
          : AppErrorState(message: p.error ?? 'admin_could_not_load'.tr, onRetry: p.load);
    }
    // (re)fill the field whenever the server's value changed: first load, a reload, or the answer to a save
    final serverMin = numText(p.minAmount);
    if (_filledFrom != serverMin) {
      _filledFrom = serverMin;
      _min.text = serverMin;
    }
    final hasMax = p.data.containsKey('payout_max_amount');
    final serverMax = p.data['payout_max_amount'] == null ? '' : numText(asDouble(p.data['payout_max_amount']));
    if (hasMax && _filledMax != serverMax) {
      _filledMax = serverMax;
      _max.text = serverMax;
    }
    final methods = p.methods;
    final minField = AppNumberField(
      controller: _min,
      label: t('أقل مبلغ للسحب', 'Smallest withdrawal'),
      hint: finMoney(p.defaultMin),
      min: 0,
      decimals: 2,
      onSubmitted: (_) => _saveMin(p),
    );
    final rules = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SupCardHead('a2k_po_s_rules'.tr),
        FinSwitchRow(
          title: 'admin_allow_all_teachers_to_withdraw'.tr,
          subtitle: p.all ? 'admin_every_teacher_can_add_an_account_and'.tr : 'admin_off_only_teachers_you_allow_one_by_one'.tr,
          value: p.all,
          onChanged: _busy ? null : (v) => _toggleAll(p, v),
        ),
        FinSwitchRow(
          title: 'admin_automatic_transfer_moyasar_paymob'.tr,
          subtitle: 'admin_on_approval_the_money_is_sent'.tr,
          value: p.auto,
          onChanged: _busy ? null : (v) => _toggleAuto(p, v),
        ),
        AppSpace.gapSm,
        if (hasMax)
          FinPair(
            minField,
            AppNumberField(controller: _max, label: t('أعلى مبلغ في الطلب الواحد', 'Largest amount per request'), min: 0, decimals: 2, onSubmitted: (_) => _saveMin(p)),
          )
        else
          minField,
      ]),
    );
    final methodsCard = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SupCardHead('admin_available_payout_methods'.tr),
        for (var i = 0; i < methods.length; i++)
          FinSwitchRow(
            title: t(asStr(methods[i]['label_ar']), asStr(methods[i]['label_en'])),
            subtitle: asBool(methods[i]['automatic'])
                ? (asBool(methods[i]['configured'])
                    ? t('يُرسَل المبلغ فور الموافقة', 'Sent as soon as you approve')
                    : 'admin_not_configured_on_the_server_falls'.tr)
                : t('تحوّل أنت وترفع الإيصال', 'You transfer it and upload the receipt'),
            badge: !asBool(methods[i]['automatic']) || asBool(methods[i]['configured'])
                ? AppStatusBadge(label: 'a2k_po_ready'.tr, tone: AppTone.success, dense: true)
                : AppStatusBadge(label: 'a2k_po_notready'.tr, tone: AppTone.neutral, dense: true),
            last: i == methods.length - 1,
            value: p.allowed.contains(asStr(methods[i]['id'])),
            onChanged: _busy
                ? null
                : (v) {
                    final next = <String>{...p.allowed};
                    final id = asStr(methods[i]['id']);
                    v ? next.add(id) : next.remove(id);
                    if (next.isEmpty) {
                      toast('admin_keep_at_least_one_method'.tr, error: true);
                      return;
                    }
                    _save(p, {'payout_allowed_methods': next.toList()});
                  },
          ),
      ]),
    );
    return ListView(
      padding: SupPage.bodyPadding(context),
      children: [
        SupGrid(columns: 2, min: AppWidth.strip * 1.5, gap: AppSpace.md, children: [rules, methodsCard]),
        AppSpace.gapMd,
        SupNote(
          text: t('أي تغيير هنا يُطبَّق على الطلبات الجديدة فقط. الطلبات المفتوحة تكمل بالقواعد السابقة.',
              'A change here applies to new requests only. Open requests finish under the earlier rules.'),
          action: AppButton.primary(label: t('احفظ الإعدادات', 'Save settings'), size: AppButtonSize.sm, busy: _busy, onPressed: _busy ? null : () => _saveMin(p)),
        ),
      ],
    );
  }
}
