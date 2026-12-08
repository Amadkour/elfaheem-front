// lib/features/admin/admin_subscriptions_page.dart
//  • master switch  (default OFF = the app is free)
//  • monthly / yearly price
//  • subscription requests: approve / reject / cancel
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_async.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppField, AppFieldLabel, AppLoadingShape, AppLoadingState, AppTabItem, AppTabs, AppWidth;
import 'package:flutter_education_app/design/app_buttons.dart';
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/design/app_number_field.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart' show EntityKind;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/core/plural.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../design/app_switch.dart';
import 'admin_common.dart';
import 'admin_filter_models.dart';
import 'admin_filters.dart';
import 'admin_labels.dart';
import 'admin_list.dart';
import 'admin_table_export.dart' show adminSubscriptionsExport;
import 'admin_models.dart';
import 'admin_providers.dart';
import 'sup/sup_kit.dart';
import 'sup/sup_parts_d.dart' show SupConsequence, SupGrid, SupPanel, showSupConfirm;
import 'sup/sup_parts_fin.dart';
import 'sup/sup_parts_i.dart' show SupCountTile;
import 'package:flutter_education_app/core/display/app_fonts.dart';

class AdminSubscriptionsPage extends StatelessWidget {
  const AdminSubscriptionsPage({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => AdminSubscriptionsProvider()..loadAll(),
    child: const _View(),
  );
}

class _View extends StatelessWidget {
  const _View();

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminSubscriptionsProvider>();
    final c = context.colors;

    final header = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, 0),
        // Material (not Container) paints the card colour, so the ListTiles inside can show ink splashes.
        child: Material(
          color: c.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.card),
            side: BorderSide(color: p.required ? c.primary : c.divider, width: p.required ? 1.5 : 1),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Column(children: [
              AppSwitchTile(
                title: 'admin_subscription_required'.tr,
                subtitle: p.required
                    ? 'admin_students_without_an_active'.tr
                    : 'admin_default_the_app_is_free_for_every'.tr,
                value: p.required,
                activeColor: c.primary,
                onChanged: !p.settingsLoaded
                    ? null
                    : (v) async {
                  final ok = await confirm(context,
                      message: v
                          ? 'admin_require_subscriptions_unsubscribed'.tr
                          : 'admin_make_the_app_free_for_everyone'.tr,
                      danger: v);
                  if (ok) await p.setRequired(v);
                },
              ),
              const Divider(),
              for (final plan in p.plans) _PlanRow(plan: plan),
            ]),
          ),
        ),
      ),
      const SizedBox(height: AppSpace.xxs),
      AdminFilterBar(
        host: p,
        hintKey: 'admin_search_subscriptions',
        specs: _subSpecs,
        sort: _subSort,
        quickKeys: const {'status'},
      ),
      FilterChips<String>(
        value: p.statusFilter ?? 'all',
        options: {
          'pending': 'admin_pending_4'.tr,
          'active': 'admin_active'.tr,
          'expired': 'admin_expired'.tr,
          'rejected': 'admin_rejected'.tr,
          'cancelled': 'admin_cancelled_2'.tr,
          'all': 'filter_all'.tr,
        },
        onChanged: (v) => p.setStatusFilter(v == 'all' ? null : v),
      ),
      const SizedBox(height: AppSpace.xs),
    ]);

    return SupPage(
      title: 'subscriptions'.tr,
      kicker: 'a2_methods_kicker'.tr,
      headline: 'a2_subs_head'.tr,
      line: 'a2_subs_line'.tr,
      body: PagedList<AdminSubscriptionsProvider>(
        export: adminSubscriptionsExport,
        header: header,
        countIcon: Icons.card_membership_rounded,
        emptyText: 'admin_no_subscription_requests'.tr,
        itemBuilder: (ctx, row) => _SubTile(SubInfo(row)),
      ),
    );
  }
}

// ── premium filters ─────────────────────────────────────────────────────────

const _subSort = SortSpec({
  'newest': 'admin_sort_newest',
  'oldest': 'admin_sort_oldest',
  'ends_soon': 'admin_sort_ends_soon',
  'amount_desc': 'admin_sort_amount_desc',
  'amount_asc': 'admin_sort_amount_asc',
  'name_asc': 'admin_sort_name_asc',
});

const _subSpecs = <FilterSpec>[
  FilterSpec.choice('status', 'admin_filter_status', {
    'pending': 'admin_pending_4',
    'active': 'admin_active',
    'expired': 'admin_expired',
    'rejected': 'admin_rejected',
    'cancelled': 'admin_cancelled_2',
  }),
  FilterSpec.remoteChoice('plan_code', 'admin_filter_plan', 'plans'),
  FilterSpec.choice('payment_method', 'admin_filter_payment_method', {
    'bank_transfer': 'admin_filter_method_bank_transfer',
    'instapay': 'admin_filter_method_instapay',
    'card': 'admin_filter_method_card',
  }),
  FilterSpec.tri('granted_by_admin', 'admin_filter_granted_by_admin'),
  FilterSpec.tri('has_receipt', 'admin_filter_has_receipt'),
  FilterSpec.choice('expiring_in', 'admin_filter_expiring', {
    '7': 'admin_filter_expiring_7',
    '14': 'admin_filter_expiring_14',
    '30': 'admin_filter_expiring_30',
  }),
  FilterSpec.dateRange('created_from', 'created_to', 'admin_filter_created'),
];

class _PlanRow extends StatelessWidget {
  const _PlanRow({required this.plan});
  final Plan plan;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = context.read<AdminSubscriptionsProvider>();
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(plan.code == 'yearly' ? Icons.calendar_month_rounded : Icons.calendar_today_rounded, color: c.primary),
      title: Text(plan.name, style: TextStyle(fontFamily: AppFonts.family, fontWeight: FontWeight.w700, color: c.textDark)),
      subtitle: Text(
        plan.price <= 0
            ? 'admin_free'.tr
            : '${money(plan.price, plan.currency)} • ${plan.durationDays} ${'admin_days'.tr}',
        style: AppType.meta(context).copyWith(color: c.textMedium),
      ),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        AppSwitch(
          value: plan.isActive,
          activeColor: c.primary,
          onChanged: (v) => p.savePlan(plan.code, {'is_active': v}),
          semanticLabel: plan.name,
        ),
        IconButton(tooltip: t('تعديل', 'Edit'), icon: const Icon(Icons.edit_rounded), onPressed: () => editSubscriptionPlan(context, p, plan)),
      ]),
    );
  }
}

/// The edit drawer of one plan (price, currency, duration), or of a new one ([plan] null, when the server can add one):
/// the requests page and the Payments page's subscriptions tab share it.
Future<void> editSubscriptionPlan(BuildContext context, AdminSubscriptionsProvider p, Plan? plan) =>
    showFinSheet<void>(context, (_) => SubscriptionPlanSheet(provider: p, plan: plan));

class SubscriptionPlanSheet extends StatefulWidget {
  const SubscriptionPlanSheet({super.key, required this.provider, this.plan});

  final AdminSubscriptionsProvider provider;
  final Plan? plan;

  @override
  State<SubscriptionPlanSheet> createState() => _SubscriptionPlanSheetState();
}

class _SubscriptionPlanSheetState extends State<SubscriptionPlanSheet> {
  late final _price = TextEditingController(text: (widget.plan?.price ?? 0) == 0 ? '' : widget.plan!.price.toString());
  late final _days = TextEditingController(text: '${widget.plan?.durationDays ?? 30}');
  final _nameAr = TextEditingController(), _nameEn = TextEditingController();
  late String _currency = widget.plan?.currency ?? widget.provider.plans.firstOrNull?.currency ?? 'EGP';
  bool _busy = false;

  static const _currencies = ['EGP', 'SAR', 'USD'];

  @override
  void dispose() {
    for (final c in [_price, _days, _nameAr, _nameEn]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final pr = _price.text.trim().isEmpty ? 0.0 : double.tryParse(_price.text.trim());
    final d = int.tryParse(_days.text.trim());
    if (pr == null || pr < 0) return toast('admin_invalid_price'.tr, error: true);
    if (d == null || d < 1) return toast('admin_invalid_duration'.tr, error: true);
    if (widget.plan == null && _nameAr.text.trim().length < 2) return toast(t('اكتب اسم الخطة', 'Enter the plan name'), error: true);
    setState(() => _busy = true);
    final body = {'price': pr, 'currency': _currency, 'duration_days': d};
    final plan = widget.plan;
    final ok = plan == null
        ? await widget.provider.addPlan({...body, 'name_ar': _nameAr.text.trim(), 'name_en': _nameEn.text.trim().isEmpty ? _nameAr.text.trim() : _nameEn.text.trim()})
        : await widget.provider.savePlan(plan.code, body);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    return FinSheet(
      title: plan == null ? t('خطة جديدة', 'New plan') : t('تعديل خطة: ${plan.name}', 'Edit plan: ${plan.name}'),
      subtitle: t('ينطبق السعر على الاشتراكات الجديدة', 'The price applies to new subscriptions'),
      actions: [
        AppButton.primary(label: 'save'.tr, icon: Icons.check_rounded, busy: _busy, onPressed: _busy ? null : _save),
        AppButton.secondary(label: 'a2d_cancel'.tr, onPressed: _busy ? null : () => Navigator.of(context).maybePop()),
      ],
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (plan == null) ...[
          FinPair(
            AppField(controller: _nameAr, label: t('الاسم بالعربية', 'Arabic name'), required: true),
            AppField(controller: _nameEn, label: t('الاسم بالإنجليزية', 'English name'), ltr: true),
          ),
          AppSpace.gapMd,
        ],
        FinPair(
          AppNumberField(controller: _price, label: 'a2i_col_price'.tr, min: 0, decimals: 2, helper: 'admin_price_empty_or_0_free'.tr),
          AppNumberField(controller: _days, label: 'admin_duration_days'.tr, min: 0),
        ),
        AppSpace.gapMd,
        AppFieldLabel('currency_label'.tr),
        AppTabs(
          hug: true,
          items: [for (final c in _currencies) AppTabItem(finCurrency(c))],
          index: _currencies.indexOf(_currency).clamp(0, _currencies.length - 1),
          onChanged: (i) => setState(() => _currency = _currencies[i]),
        ),
      ]),
    );
  }
}

class _SubTile extends StatelessWidget {
  const _SubTile(this.s);
  final SubInfo s;

  Color _color(BuildContext context) {
    final c = context.colors;
    switch (s.status) {
      case 'active':
        return c.success;
      case 'pending':
        return c.warning;
      case 'expired':
        return c.textLight;
      default:
        return c.danger;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = context.read<AdminSubscriptionsProvider>();
    final color = _color(context);
    final method = s.grantedByAdmin
        ? 'admin_admin_grant'.tr
        : paymentMethodLabel(s.paymentMethod);

    return RowCard(
      accent: color,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // ── who · how much ──────────────────────────────────────────────
        Row(children: [
          AdminAvatar(name: s.studentName),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              adminEntityCell(context, EntityKind.student, {'id': s.studentId, 'name': s.studentName}),
              Text(s.studentGmail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: TextDirection.ltr,
                  style: AppType.meta(context).copyWith(color: c.textLight)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(money(s.amount, s.currency),
                style: AppType.section(context).copyWith(color: c.textDark)),
            const SizedBox(height: AppSpace.xxs),
            StatusChip(subscriptionStatusLabel(s.status), color),
          ]),
        ]),
        const SizedBox(height: AppSpace.sm),

        // ── plan · method · end date ─────────────────────────────────────
        Wrap(spacing: 6, runSpacing: 6, children: [
          InfoChip(Icons.event_repeat_rounded, planLabel(s.planCode), c.primary),
          InfoChip(
              s.grantedByAdmin ? Icons.card_giftcard_rounded : Icons.payments_rounded,
              method,
              c.textMedium),
          if (s.endsAt != null)
            InfoChip(Icons.schedule_rounded, '${'admin_ends'.tr} ${shortDate(s.endsAt)}', c.textMedium),
        ]),

        // ── transfer details ─────────────────────────────────────────────
        if (s.senderName != null || s.transferReference != null || s.rejectionReason != null) ...[
          const SizedBox(height: AppSpace.sm),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpace.sm),
            decoration: BoxDecoration(
              color: c.inputBg,
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
            child: Column(children: [
              if (s.senderName != null)
                KeyValue('admin_sender'.tr, '${s.senderName} ${s.senderPhone ?? ''}'),
              if (s.transferReference != null)
                KeyValue('admin_reference_2'.tr, s.transferReference!),
              if (s.rejectionReason != null)
                KeyValue('admin_reason'.tr, s.rejectionReason!),
            ]),
          ),
        ],

        // ── receipt ──────────────────────────────────────────────────────
        if (s.proofImageUrl != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.sm),
            child: GestureDetector(
              onTap: () => showDialog(
                context: context,
                builder: (_) => Dialog(
                  child: InteractiveViewer(child: Image.network(s.proofImageUrl!, fit: BoxFit.contain)),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.control),
                child: Image.network(
                  s.proofImageUrl!,
                  height: 120,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    height: 60,
                    color: c.divider,
                    alignment: Alignment.center,
                    child: Text('admin_receipt_failed_to_load'.tr),
                  ),
                ),
              ),
            ),
          ),

        // ── actions ──────────────────────────────────────────────────────
        if (s.status == 'pending') ...[
          const SizedBox(height: AppSpace.sm),
          Row(children: [
            Expanded(
              child: AppButton.danger(
                label: 'request_reject'.tr,
                icon: Icons.close_rounded,
                dangerOutline: true,
                expand: true,
                onPressed: () async {
                  final reason = await askText(context,
                      title: 'rejection_reason_title'.tr, multiline: true);
                  if (reason != null) await p.reject(s.id, reason.isEmpty ? null : reason);
                },
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: AppButton.primary(
                label: 'admin_approve'.tr,
                icon: Icons.check_rounded,
                expand: true,
                onPressed: () async {
                  final ok = await confirm(context, message: 'admin_approve_this_subscription'.tr);
                  if (ok) await p.approve(s.id);
                },
              ),
            ),
          ]),
        ] else if (s.status == 'active')
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppAsyncTap(
              onTap: () async {
                final ok = await confirm(context,
                    message: 'admin_cancel_this_subscription_now'.tr, danger: true);
                if (ok) await p.cancel(s.id);
              },
              builder: (busy, run) => TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: c.danger),
                icon: busy ? const AppBusySpinner(size: 18) : const Icon(Icons.block_rounded, size: 18),
                label: Text('admin_cancel_subscription'.tr),
                onPressed: run,
              ),
            ),
          ),
      ]),
    );
  }
}
/// Asks before the platform-wide subscription switch changes (SupPricing 031), then saves it.
Future<void> confirmSubscriptionRequired(BuildContext context, AdminSubscriptionsProvider p, bool v) async {
  final ok = await showSupConfirm(
    context,
    title: v ? 'a2i_subs_on_title'.tr : 'a2i_subs_off_title'.tr,
    message: v ? t('هذا يغيّر تجربة كل طالب في المنصة.', 'This changes the platform for every student.') : 'admin_make_the_app_free_for_everyone'.tr,
    icon: v ? Icons.lock_outline_rounded : Icons.lock_open_rounded,
    confirmLabel: v ? 'a2i_subs_on_ok'.tr : 'a2i_subs_off_ok'.tr,
    consequences: [
      if (v) ...[
        SupConsequence(
            p.studentsWithout == null
                ? 'a2i_subs_on_warn'.tr
                : t('${appNumber(p.studentsWithout!)} طالب بلا اشتراك لن يصلوا إلى الدورات دون رسوم', '${appNumber(p.studentsWithout!)} students without a subscription lose the free courses'),
            warn: true),
        SupConsequence('a2i_subs_current_kept'.tr),
        SupConsequence(t('يمكنك إعادته اختياريًا بالطريقة نفسها', 'You can make it optional again the same way')),
      ] else ...[
        SupConsequence('a2i_subs_off_ok_line'.tr),
        SupConsequence('a2i_subs_current_kept'.tr),
      ],
    ],
  );
  if (ok) await p.setRequired(v);
}

/// The subscriptions tab of the Payments page (SupPricing 030): the platform-wide switch, the plans as a table with
/// their edit sheet, and beside them the requests waiting with a way to the requests page.
class AdminSubscriptionsSettings extends StatelessWidget {
  const AdminSubscriptionsSettings({super.key, required this.onOpenRequests});

  final VoidCallback onOpenRequests;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminSubscriptionsProvider>();
    final c = context.colors;
    if (!p.settingsLoaded && p.isLoading) return const AppLoadingState(shape: AppLoadingShape.cards, items: 3);
    final plans = p.plans;
    final main = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      SupPanel(title: 'a2i_subs_general'.tr, gap: AppSpace.xxs, children: [
        FinSwitchRow(
          title: 'a2i_subs_required'.tr,
          subtitle: '${'a2i_subs_required_line'.tr} ${p.required ? 'a2i_subs_now_required'.tr : 'a2i_subs_now_optional'.tr}',
          value: p.required,
          last: true,
          onChanged: !p.settingsLoaded ? null : (v) => confirmSubscriptionRequired(context, p, v),
        ),
      ]),
      AppSpace.gapMd,
      SupPanel(
        title: 'a2i_subs_plans'.tr,
        trailing: p.canCreatePlan
            ? AppButton.secondary(label: t('خطة جديدة', 'New plan'), icon: Icons.add_rounded, size: AppButtonSize.sm, onPressed: () => editSubscriptionPlan(context, p, null))
            : null,
        children: [
          if (plans.isEmpty)
            Text('a2i_subs_no_plans'.tr, style: AppType.meta(context))
          else
            FinTable(
              columns: [
                FinCol('a2i_col_plan'.tr, flex: 12, primary: true),
                FinCol('a2i_col_price'.tr, flex: 9),
                FinCol('currency_label'.tr, flex: 8),
                FinCol('a2i_col_duration'.tr, flex: 9),
              ],
              rows: plans.length,
              actionSlots: 3,
              actions: (context, r) => [_PlanActions(plan: plans[r])],
              cell: (context, r, col) {
                final plan = plans[r];
                return switch (col) {
                  0 => Text(plan.name),
                  1 => Text(plan.price <= 0 ? 'admin_free'.tr : finNumber(plan.price)),
                  2 => Text(finCurrency(plan.currency)),
                  _ => Text(countText(plan.durationDays, ar1: 'يوم واحد', ar2: 'يومان', arFew: '{n} أيام', arMany: '{n} يومًا', en1: '1 day', en: '{n} days')),
                };
              },
            ),
          Text('a2i_subs_hide_hint'.tr, style: AppType.meta(context)),
        ],
      ),
    ]);
    final n = p.counts;
    final tiles = <(String, String, Color?)>[
      if (n['active'] != null) (appNumber(n['active']!), t('نشط', 'Active'), null),
      (appNumber(p.pending), t('قيد الانتظار', 'Waiting'), p.pending > 0 ? c.kit.warn.ink : null),
      if (n['expired'] != null) (appNumber(n['expired']!), t('منتهٍ', 'Expired'), null),
      if (n['granted'] != null) (appNumber(n['granted']!), t('منحة من الإدارة', 'Given by admins'), null),
    ];
    final side = SupPanel(
      title: 'a2i_subs_requests'.tr,
      children: [
        for (var i = 0; i < tiles.length; i += 2)
          SupGrid(columns: 2, min: 0, gap: AppSpace.sm, children: [
            for (final (v, label, tone) in tiles.skip(i).take(2)) SupCountTile(value: v, label: label, tone: tone),
          ]),
        AppButton.secondary(label: 'a2i_subs_review'.tr, expand: true, size: AppButtonSize.sm, onPressed: onOpenRequests),
      ],
    );
    return FinSide(main: main, side: side, width: AppWidth.control * .9);
  }
}

class _PlanActions extends StatelessWidget {
  const _PlanActions({required this.plan});
  final Plan plan;

  @override
  Widget build(BuildContext context) {
    final p = context.read<AdminSubscriptionsProvider>();
    return Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.end, children: [
      AppSwitch(
        value: plan.isActive,
        onChanged: (v) => p.savePlan(plan.code, {'is_active': v}),
        semanticLabel: plan.name,
      ),
      FinSquare(icon: Icons.edit_outlined, tooltip: '${t('تعديل', 'Edit')} ${plan.name}', onTap: () => editSubscriptionPlan(context, p, plan)),
    ]);
  }
}
