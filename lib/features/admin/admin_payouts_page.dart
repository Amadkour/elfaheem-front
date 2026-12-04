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
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/display/app_fonts.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart' show EntityKind;
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:provider/provider.dart';

import '../../utils/widget/outline_button.dart';
import '../../utils/widget/primary_button.dart';
import 'package:flutter_education_app/features/profile/teacher/payout/teacher_payouts_screen.dart' as tp show statusLabel;
import 'admin_common.dart';
import 'admin_list.dart';
import 'admin_models.dart';
import 'admin_money_p8.dart' show numText, parseAmountLoose;
import 'sup/sup_kit.dart';
import 'admin_providers.dart';
import 'admin_table_export.dart' show adminWithdrawalsExport, exportFetched;
import 'receipt_viewer.dart';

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
                    en: '{n} withdrawal requests are waiting for you')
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
            ],
            stats: [
              AppHeroStat(value: '$waiting', label: 'a2_payouts_waiting'.tr, onTap: () => _go(0)),
              if (money0 != null) AppHeroStat(value: money(money0.value, money0.key), label: 'a2_payouts_money'.tr),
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
String _amountText(Withdrawal w) => money(w.amount, w.currency);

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
    final table = width >= Breakpoints.mobile;
    final sel = rows.where((w) => w.id == _selected).firstOrNull ?? rows.firstOrNull;

    final chips = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
      for (final st in _statuses)
        AppChoiceChip(
          label: st == 'pending' && p.pendingCount > 0 ? '${_statusText(st)} ${p.pendingCount}' : _statusText(st),
          selected: p.status == st,
          onTap: () => p.setStatus(st),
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
    } else if (table) {
      final head = AppType.meta(context).copyWith(fontWeight: FontWeight.w700);
      list = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
          child: Row(children: [
            Expanded(flex: 24, child: Text('admin_teachers'.tr, style: head)),
            Expanded(flex: 14, child: Text(t('المبلغ', 'Amount'), style: head)),
            Expanded(flex: 14, child: Text(t('الطريقة', 'Method'), style: head)),
            Expanded(flex: 12, child: Text(t('الحالة', 'Status'), style: head)),
            Expanded(flex: 11, child: Text('admin_requested'.tr, style: head)),
            const SizedBox(width: AppTouch.min * 3),
          ]),
        ),
        for (final w in rows)
          _RequestRow(
            w: w,
            selected: wide && sel?.id == w.id,
            onTap: () => wide ? setState(() => _selected = w.id) : _showDetails(context, w),
          ),
      ]);
    } else {
      list = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final w in rows) ...[_RequestCard(w: w, onTap: () => _showDetails(context, w)), AppSpace.gapSm],
      ]);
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
    final head = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [chips, AppSpace.gapSm, search]);
    final main = table
        ? AppCard(
            padding: EdgeInsets.zero,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, AppSpace.xs), child: head),
              Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs), child: list),
              more,
              AppSpace.gapSm,
            ]),
          )
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [head, AppSpace.gapMd, list, more]);
    return ListView(padding: SupPage.bodyPadding(context), children: [
      if (wide && sel != null)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 18, child: main),
          AppSpace.gapMd,
          Expanded(flex: 9, child: AppCard(child: _RequestDetail(w: sel))),
        ])
      else
        main,
    ]);
  }
}

/// The teacher's initial in a tinted circle.
Widget _initial(BuildContext context, Withdrawal w) => AppAvatar(name: _who(w), size: AppTouch.min - AppSpace.xxs);

/// One request in the wide table.
class _RequestRow extends StatelessWidget {
  const _RequestRow({required this.w, required this.selected, required this.onTap});
  final Withdrawal w;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = context.watch<AdminPayoutRequestsProvider>();
    final actions = _actionsFor(context, p, w);
    final approve = actions.where((a) => a.icon == Icons.check_rounded).firstOrNull;
    final reject = w.status == 'pending' ? actions.where((a) => a.danger).firstOrNull : null;
    final rest = [for (final a in actions) if (a != approve && a != reject) a];
    Widget square(AppRowAction<Withdrawal>? a, IconData icon, Color ink) => SizedBox(
          width: AppTouch.min,
          child: a == null
              ? const SizedBox.shrink()
              : IconButton(
                  tooltip: a.label,
                  onPressed: () => a.onTap(),
                  icon: Icon(icon, size: AppIconSize.sm, color: ink),
                  style: IconButton.styleFrom(
                    side: BorderSide(color: c.divider, width: AppBorder.hairline),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.control)),
                  ),
                ),
        );
    return Material(
      color: selected ? c.kit.warmTone.tint.withValues(alpha: .5) : c.cardBg.withValues(alpha: 0),
      borderRadius: BorderRadius.circular(AppRadius.tile),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.tile),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: c.divider, width: AppBorder.hairline))),
          child: Row(children: [
            Expanded(
              flex: 24,
              child: Row(children: [
                _initial(context, w),
                AppSpace.gapXs,
                Expanded(
                  child: Text(_who(w),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                ),
              ]),
            ),
            Expanded(
              flex: 14,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(_amountText(w), textDirection: TextDirection.ltr, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
            Expanded(flex: 14, child: Text(payoutMethodLabel(w.method), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.body(context))),
            Expanded(
              flex: 12,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: w.state != 'none' && _stateLabel(w.state).isNotEmpty && w.status == 'approved'
                    ? AppStatusBadge(label: _stateLabel(w.state), tone: _stateTone(w.state), dense: true)
                    : AppStatusBadge(label: tp.statusLabel(w.status), tone: _statusTone(w.status), dense: true),
              ),
            ),
            Expanded(flex: 11, child: Text(AppTime.date(DateTime.tryParse(w.requestedAt ?? '') ?? DateTime.now()), style: AppType.meta(context))),
            if (p.busy.contains(w.id))
              const SizedBox(width: AppTouch.min * 3, child: Center(child: AppBusySpinner()))
            else ...[
              square(approve, Icons.check_rounded, c.success),
              square(reject, Icons.close_rounded, c.danger),
              SizedBox(
                width: AppTouch.min,
                child: rest.isEmpty
                    ? const SizedBox.shrink()
                    : PopupMenuButton<int>(
                        tooltip: 'a2_more'.tr,
                        icon: Icon(Icons.more_vert_rounded, size: AppIconSize.sm, color: c.textMedium),
                        onSelected: (i) => rest[i].onTap(),
                        itemBuilder: (_) => [
                          for (var i = 0; i < rest.length; i++)
                            PopupMenuItem(
                              value: i,
                              child: Row(children: [
                                Icon(rest[i].icon, size: AppIconSize.md, color: rest[i].danger ? c.danger : null),
                                AppSpace.gapSm,
                                Flexible(child: Text(rest[i].label)),
                              ]),
                            ),
                        ],
                      ),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

/// One request on a phone: who, how much, how and when, the status, then its actions.
class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.w, required this.onTap});
  final Withdrawal w;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = context.watch<AdminPayoutRequestsProvider>();
    return AppCard(
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          _initial(context, w),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_who(w), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
              Text('${payoutMethodLabel(w.method)} · ${AppTime.date(DateTime.tryParse(w.requestedAt ?? '') ?? DateTime.now())}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
          AppSpace.gapXs,
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppWidth.chip * .75),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(_amountText(w), textDirection: TextDirection.ltr, style: AppType.figure(context).copyWith(color: c.textDark)),
            ),
          ),
        ]),
        AppSpace.gapSm,
        Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
          AppStatusBadge(label: tp.statusLabel(w.status), tone: _statusTone(w.status), dense: true),
          if (w.state != 'none' && _stateLabel(w.state).isNotEmpty)
            AppStatusBadge(label: _stateLabel(w.state), tone: _stateTone(w.state), dense: true),
          if (p.busy.contains(w.id)) AppStatusBadge(label: t('جارٍ التنفيذ…', 'Working…'), tone: AppTone.info, dense: true),
        ]),
        _ActionButtons(w: w),
      ]),
    );
  }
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
    final set = c.kit.role(AppRoleAccent.superAdmin);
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
      // the teacher's profile (and e-mail) stays one tap away
      Padding(
        padding: const EdgeInsets.only(top: AppSpace.xs),
        child: adminEntityCell(context, EntityKind.teacher, {'id': w.teacherId, 'name': w.teacherName}),
      ),
      if (w.teacherGmail.isNotEmpty)
        Text(w.teacherGmail, textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
      AppSpace.gapMd,
      Container(
        padding: const EdgeInsets.all(AppSpace.md),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.cardWide),
          gradient: LinearGradient(colors: set.heroStops.take(2).toList(), begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('a2a_po_amount'.tr, style: AppType.meta(context).copyWith(color: c.onHero.withValues(alpha: .8))),
          const SizedBox(height: AppSpace.xxs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(_amountText(w), textDirection: TextDirection.ltr, style: AppType.figureLarge(context).copyWith(color: c.onHero)),
          ),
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
      kv('admin_requested'.tr, shortDateTime(w.requestedAt)),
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
  final head = '${_who(w)} · ${_amountText(w)} · ${payoutMethodLabel(w.method)}';
  final body = w.automatic
      ? trp('admin_approving_sends_right_now_via_continue', {
          'amount': _amountText(w),
          'method': payoutMethodLabel(w.method),
        })
      : 'admin_approve_this_request_you_will_transfer'.tr;
  final ok = await appConfirm(context, message: '$head\n\n$body', confirmLabel: 'request_approve'.tr);
  if (ok) await p.approve(w.id);
}

Future<void> _reject(BuildContext context, AdminPayoutRequestsProvider p, Withdrawal w) async {
  final reason = await askText(context, title: 'rejection_reason_title'.tr, multiline: true);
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
  final result = await showDialog<_PaidInput>(
    context: context,
    builder: (_) => const _MarkPaidDialog(),
  );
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
  final r = await showDialog<_ResolveInput>(
    context: context,
    builder: (_) => const _ResolveDialog(),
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
        KeyValue(t('المبلغ', 'Amount'), _amountText(w)),
        if (w.teacherGmail.isNotEmpty) KeyValue('admin_teachers'.tr, w.teacherGmail),
        KeyValue('account'.tr, payoutDestinationSummary(w.destination)),
        if (w.providerStatus != null) KeyValue('admin_provider'.tr, w.providerStatus!),
        if (w.providerReference != null) KeyValue('admin_reference'.tr, w.providerReference!),
        if (w.bankReference != null) KeyValue('admin_transfer_ref'.tr, w.bankReference!),
        if (w.note != null) KeyValue('admin_teacher_note'.tr, w.note!),
        if (w.rejectedReason != null) KeyValue('admin_reason'.tr, w.rejectedReason!),
        KeyValue('admin_requested'.tr, shortDateTime(w.requestedAt)),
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

/// The controller lives in this State so it is disposed only after the dialog's
/// closing animation has finished (disposing it right after `showDialog` returns
/// caused "TextEditingController was used after being disposed").
class _ResolveDialog extends StatefulWidget {
  const _ResolveDialog();

  @override
  State<_ResolveDialog> createState() => _ResolveDialogState();
}

class _ResolveDialogState extends State<_ResolveDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: dir,
      child: AlertDialog(
        scrollable: true,
        title: Text(
          'admin_resolve_unconfirmed_transfer'.tr,
          style: TextStyle(fontFamily: AppFonts.family),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'admin_check_the_provider_dashboard_did_the'.tr,
              style: TextStyle(fontFamily: AppFonts.family),
            ),
            const SizedBox(height: AppSpace.sm),
            TextField(
              controller: _ctrl,
              decoration: InputDecoration(
                hintText: 'admin_reference_if_sent'.tr,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('exam_cancel'.tr),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(context, const _ResolveInput(false, '')),
            child: Text('admin_not_sent'.tr),
          ),
          TextButton(
            onPressed: () {
              final ref = _ctrl.text.trim();
              if (ref.isEmpty) {
                toast('admin_enter_the_reference'.tr, error: true);
                return;
              }
              Navigator.pop(context, _ResolveInput(true, ref));
            },
            child: Text('admin_sent'.tr),
          ),
        ],
      ),
    );
  }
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
  const _MarkPaidDialog();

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
    final c = context.colors;
    return Directionality(
      textDirection: dir,
      child: AlertDialog(
        title: Text(
          'admin_transfer_reference_bank_instapay'.tr,
          style: TextStyle(fontFamily: AppFonts.family),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _ref,
                decoration: InputDecoration(hintText: 'admin_transfer_ref'.tr),
              ),
              const SizedBox(height: AppSpace.md),
              Row(
                children: [
                  OutlineButton(
                    color: context.colors.primary,
                    icon: Icons.attach_file_rounded,
                    label: _file == null
                        ? 'admin_attach_receipt'.tr
                        : 'admin_change_receipt'.tr,

                    onPressed: _pick,
                  ),
                ],
              ),
              if (_file != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.xs),
                  child: Row(
                    children: [
                      Icon(
                        _isPdf
                            ? Icons.picture_as_pdf_rounded
                            : Icons.image_rounded,
                        color: c.primary,
                      ),
                      const SizedBox(width: AppSpace.xs),
                      Expanded(
                        child: Text(
                          _file!.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textDirection: TextDirection.ltr,
                          style: AppType.meta(context),
                        ),
                      ),
                    ],
                  ),
                ),
              if (_file != null && !_isPdf)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.xs),
                  // FIXED size on purpose: AlertDialog measures its content with IntrinsicWidth, and an
                  // Image with width: double.infinity (or a full-resolution photo decode) there is what
                  // blanked the screen. cacheWidth keeps a 12 MP camera photo from being decoded in full.
                  child: SizedBox(
                    width: 232,
                    height: 140,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.chip),
                      child: _preview(_file!),
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('exam_cancel'.tr),
          ),
          TextButton(
            onPressed: _submit,
            child: Text('admin_confirm_transfer'.tr),
          ),
        ],
      ),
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
    return PagedList<AdminPayoutTeachersProvider>(
      header: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xs),
            child: SearchBox(
              hint: 'admin_search_teachers'.tr,
              onChanged: p.setSearch,
            ),
          ),
          FilterChips<String>(
            value: p.only ?? 'all',
            options: {
              'all': 'filter_all'.tr,
              'allowed': 'admin_allowed_2'.tr,
              'blocked': 'admin_blocked_2'.tr,
            },
            onChanged: (v) => p.setOnly(v == 'all' ? null : v),
          ),
          const SizedBox(height: AppSpace.xs),
        ],
      ),
      emptyText: 'admin_no_teachers'.tr,
      itemBuilder: (ctx, row) => _TeacherTile(row),
    );
  }
}

class _TeacherTile extends StatelessWidget {
  const _TeacherTile(this.row);

  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = context.read<AdminPayoutTeachersProvider>();
    final allowed = asBool(row['effective_allowed']);
    final override = row['override_enabled']; // true | false | null
    final methods = (row['effective_methods'] is List)
        ? (row['effective_methods'] as List).map((e) => '$e').toList()
        : <String>[];

    return RowCard(
      onTap: () => _sheet(context, p),
      child: Row(
        children: [
          Icon(
            allowed ? Icons.check_circle_rounded : Icons.block_rounded,
            color: allowed ? c.success : c.danger,
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  asStr(row['name']),
                  style: TextStyle(
                    fontFamily: AppFonts.family,
                    fontWeight: FontWeight.w800,
                    color: c.textDark,
                  ),
                ),
                Text(
                  asStr(row['gmail']),
                  textDirection: TextDirection.ltr,
                  style: AppType.meta(context).copyWith(color: c.textLight),
                ),
                const SizedBox(height: AppSpace.xxs),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    StatusChip(
                      override == null
                          ? 'admin_follows_global'.tr
                          : (override == true
                          ? 'admin_allowed'.tr
                          : 'admin_blocked'.tr),
                      override == null
                          ? c.textLight
                          : (override == true ? c.success : c.danger),
                    ),
                    if (allowed)
                      StatusChip(
                        '${methods.length} ${'admin_methods'.tr}',
                        c.primary,
                      ),
                    StatusChip(
                      '${asInt(row['accounts_count'])} ${'admin_accounts'.tr}',
                      c.charcoal,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: c.textLight),
        ],
      ),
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
                          spacing: 8,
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
  String? _filledFrom; // the server's minimum the field was last filled with
  bool _busy = false; // a save is in flight: the switches ignore taps (no double fire)

  @override
  void dispose() {
    _min.dispose();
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
    await _save(p, {'payout_min_amount': v});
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
    final gutter = AppSpace.gutter(MediaQuery.sizeOf(context).width);

    return ListView(
      padding: EdgeInsetsDirectional.fromSTEB(gutter, AppSpace.md, gutter, AppSpace.lg),
      children: [
        AppCard(
          child: Column(
            children: [
              AppSwitchTile(
                title: 'admin_allow_all_teachers_to_withdraw'.tr,
                subtitle: p.all
                    ? 'admin_every_teacher_can_add_an_account_and'.tr
                    : 'admin_off_only_teachers_you_allow_one_by_one'.tr,
                value: p.all,
                onChanged: _busy ? null : (v) => _toggleAll(p, v),
              ),
              const Divider(),
              AppSwitchTile(
                title: 'admin_automatic_transfer_moyasar_paymob'.tr,
                subtitle: 'admin_on_approval_the_money_is_sent'.tr,
                value: p.auto,
                onChanged: _busy ? null : (v) => _toggleAuto(p, v),
              ),
            ],
          ),
        ),
        AppSpace.gapMd,
        AppSection(
          title: 'admin_available_payout_methods'.tr,
          child: AppCard(
            child: Column(
              children: [
                for (final m in p.methods)
                  AppSwitchTile(
                    title: t(asStr(m['label_ar']), asStr(m['label_en'])),
                    subtitle: asBool(m['automatic'])
                        ? (asBool(m['configured'])
                            ? '${'admin_ready'.tr} • ${asStr(m['currency'])}'
                            : 'admin_not_configured_on_the_server_falls'.tr)
                        : null,
                    value: p.allowed.contains(asStr(m['id'])),
                    onChanged: _busy
                        ? null
                        : (v) {
                            final next = <String>{...p.allowed};
                            v ? next.add(asStr(m['id'])) : next.remove(asStr(m['id']));
                            if (next.isEmpty) {
                              toast('admin_keep_at_least_one_method'.tr, error: true);
                              return;
                            }
                            _save(p, {'payout_allowed_methods': next.toList()});
                          },
                  ),
              ],
            ),
          ),
        ),
        AppSpace.gapMd,
        AppSection(
          title: 'admin_minimum_withdrawal'.tr,
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppNumberField(
                  controller: _min,
                  label: '${'admin_amount_empty_default'.tr} ${money(p.defaultMin)})',
                  min: 0,
                  decimals: 2,
                  onSubmitted: (_) => _saveMin(p),
                ),
                AppSpace.gapSm,
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: AppButton.primary(
                    label: 'save'.tr,
                    busy: _busy,
                    onPressed: _busy ? null : () => _saveMin(p),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
