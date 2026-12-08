// lib/features/admin/admin_income_breakdown.dart
//
// "Income breakdown" (the reference's SupHome `sheet=income`): opened from the home's hero button, its Income card
// and the revenue figure.
//   GET /api/v1/admin/overview/income-breakdown
// Money is shown PER CURRENCY (EGP / SAR / USD are never added together): for each currency a hero card with what
// the students paid (after refunds), then the lines that make it up
//   course income (after discounts)  +  platform fee  +  VAT  +  payment fee  =  what the students paid
// with the refunds and the teachers' net; then by plan and by payment method as bars, the top courses and the
// subscriptions. The footer exports the per-currency table (Export Studio) and opens the full ledger.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../config/app_config.dart';
import '../../core/api_client.dart';
import '../../core/app_digits.dart' show appNumber;
import 'admin_common.dart';
import 'admin_finance_page.dart' show AdminFinancePage, financeMethodLabel;
import 'sup/sup_home_body.dart' show supCurrency, supMoney;
import 'sup/sup_parts_d.dart' show SupDashedLine;

Future<void> showIncomeBreakdown(BuildContext context) => showAdminSheet(context, (_) => const _BreakdownSheet());

class _BreakdownSheet extends StatefulWidget {
  const _BreakdownSheet();

  @override
  State<_BreakdownSheet> createState() => _BreakdownSheetState();
}

class _BreakdownSheetState extends State<_BreakdownSheet> {
  Map<String, dynamic>? data;
  String? error;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final r = await ApiClient().get('/api/v1/admin/overview/income-breakdown');
      data = r is Map ? Map<String, dynamic>.from(r) : null;
      if (data == null) error = 'admin_could_not_load_data'.tr;
    } on ApiException catch (e) {
      error = e.message;
    } catch (e) {
      error = appErrorMessage(e);
    }
    if (mounted) setState(() => loading = false);
  }

  static String _planLabel(String plan) => switch (plan) {
        'monthly' => 'plan_monthly'.tr,
        'six_months' => 'plan_six_months'.tr,
        'yearly' => 'plan_yearly'.tr,
        _ => 'admin_inc_before_plans'.tr,
      };

  void _export(List<Map<String, dynamic>> currencies) {
    showAppExportSheet(
      context,
      bilingualExport(() => AppTableExport(
            id: 'admin_income_breakdown',
            title: 'admin_inc_title'.tr,
            columns: [
              AppExportColumn('currency', 'a2h_inc_currency'.tr, locked: true),
              AppExportColumn('count', 'admin_inc_payments'.tr, type: AppColType.integer),
              AppExportColumn('course_income', 'admin_course_income_after_discounts'.tr, type: AppColType.number),
              AppExportColumn('platform_fee', 'admin_inc_platform_fee'.tr, type: AppColType.number),
              AppExportColumn('vat', 'admin_inc_vat'.tr, type: AppColType.number),
              AppExportColumn('gateway_fee', 'admin_inc_gateway_fee'.tr, type: AppColType.number),
              AppExportColumn('other_fees', 'admin_inc_other_fees'.tr, type: AppColType.number, visible: false),
              AppExportColumn('refunded', 'admin_refunded'.tr, type: AppColType.number),
              AppExportColumn('teacher_net', 'admin_inc_teacher_net'.tr, type: AppColType.number),
              AppExportColumn('collected', 'admin_collected_incl_fees'.tr, type: AppColType.number),
            ],
            rows: [
              for (final r in currencies)
                {
                  'currency': asStr(r['currency']),
                  'count': asInt(r['count']),
                  for (final k in ['course_income', 'platform_fee', 'vat', 'gateway_fee', 'other_fees', 'refunded', 'teacher_net', 'collected'])
                    k: asDouble(r[k]),
                },
            ],
          )),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const SizedBox(height: 260, child: AppListSkeleton(items: 3, withAvatar: false));
    }
    if (data == null) {
      return SizedBox(height: 260, child: ErrorRetry(message: error ?? 'admin_could_not_load_data'.tr, onRetry: _load));
    }
    final currencies = asMapList(data!['currencies']);
    final ledger = !AppConfig.disableList.contains('profile.historical_payment');
    return IncomeBreakdownView(
      data: data!,
      onExport: currencies.isEmpty ? null : () => _export(currencies),
      onLedger: ledger
          ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminFinancePage()))
          : null,
    );
  }
}

/// The sheet's content over the breakdown payload (plain values; the review renders and the layout test draw it).
class IncomeBreakdownView extends StatelessWidget {
  const IncomeBreakdownView({super.key, required this.data, this.onExport, this.onLedger});

  final Map<String, dynamic> data;
  final VoidCallback? onExport, onLedger;

  @override
  Widget build(BuildContext context) {
    final currencies = asMapList(data['currencies']);
    final byPlan = asMapList(data['by_plan']);
    final byMethod = asMapList(data['by_method']);
    final top = asMapList(data['top_courses']);
    final subs = asMapList(data['subscriptions']);
    final c = context.colors;
    // one currency: its name is said once, above
    final one = {for (final r in currencies) asStr(r['currency'])}.length < 2;
    String cur(Map<String, dynamic> r) => one ? '' : '، ${supCurrency(asStr(r['currency']))}';
    final sub = AppType.meta(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w600);

    Widget group(String title, List<Widget> rows) => Padding(
          padding: const EdgeInsets.only(top: AppSpace.lg),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: sub),
            AppSpace.gapSm,
            ...rows,
          ]),
        );

    List<Widget> bars(List<Map<String, dynamic>> rows, String Function(Map<String, dynamic>) label) {
      // bars compare amounts of ONE currency: each row against the largest row of its own currency
      final maxBy = <String, double>{};
      for (final r in rows) {
        final cur = asStr(r['currency']);
        maxBy[cur] = asDouble(r['collected']) > (maxBy[cur] ?? 0) ? asDouble(r['collected']) : (maxBy[cur] ?? 0);
      }
      return [
        for (final r in rows)
          _BarRow(
            label: label(r),
            value: supMoney(asDouble(r['collected']), one ? null : asStr(r['currency'])),
            share: (maxBy[asStr(r['currency'])] ?? 0) <= 0 ? 0 : asDouble(r['collected']) / maxBy[asStr(r['currency'])]!,
          ),
      ];
    }

    final footer = <Widget>[
      if (onExport != null) AppButton.primary(label: 'a2h_inc_export'.tr, glyph: 'download', onPressed: onExport),
      if (onLedger != null) AppButton.secondary(label: 'a2h_inc_ledger'.tr, onPressed: onLedger),
    ];

    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetHeader('a2h_inc_title'.tr, subtitle: one && currencies.isNotEmpty ? t('المدفوعات المكتملة فقط، بعملة ${supCurrency(asStr(currencies.first['currency']))}', 'Completed payments only, in ${asStr(currencies.first['currency'])}') : 'a2h_inc_sub'.tr),
      Flexible(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(AppSpace.lg),
          children: [
            if (currencies.isEmpty) EmptyState('admin_inc_empty'.tr),
            for (var i = 0; i < currencies.length; i++) ...[
              if (i > 0) AppSpace.gapXl,
              _CurrencyBlock(row: currencies[i]),
            ],
            if (byPlan.isNotEmpty)
              group(t('حسب الخطة', 'By plan'), bars(byPlan, (r) => '${_BreakdownSheetState._planLabel(asStr(r['plan']))}${cur(r)}')),
            if (byMethod.isNotEmpty)
              group('admin_inc_by_method'.tr, bars(byMethod, (r) => '${financeMethodLabel(asStr(r['method']))}${cur(r)}')),
            if (top.isNotEmpty)
              group('admin_inc_top_courses'.tr, [
                for (final r in top)
                  _Line(label: '${asStr(r['name'])} (${appNumber(asInt(r['count']))})', value: supMoney(asDouble(r['collected']), asStr(r['currency']))),
              ]),
            if (subs.isNotEmpty)
              group('admin_subscription_income'.tr, [
                for (final r in subs)
                  _Line(label: '${_BreakdownSheetState._planLabel(asStr(r['plan']))} (${appNumber(asInt(r['count']))})', value: supMoney(asDouble(r['amount']), asStr(r['currency']))),
              ]),
            AppSpace.gapMd,
            Text('admin_inc_hint'.tr, style: AppType.meta(context).copyWith(color: c.textLight)),
          ],
        ),
      ),
      if (footer.isNotEmpty)
        DecoratedBox(
          decoration: BoxDecoration(border: Border(top: BorderSide(color: c.divider, width: AppBorder.hairline))),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.md),
            child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: footer),
          ),
        ),
    ]);
  }
}

/// One currency: the hero card (what students paid, after refunds) and the lines that make it up.
class _CurrencyBlock extends StatelessWidget {
  const _CurrencyBlock({required this.row});
  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cur = asStr(row['currency']);
    String m(String k) => supMoney(asDouble(row[k]), cur);
    final refunded = asDouble(row['refunded']);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppHeroSurface(
        shapes: false,
        borderRadius: BorderRadius.circular(AppRadius.cardWide),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('admin_collected_incl_fees'.tr, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
            AppSpace.gapXs,
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text.rich(TextSpan(children: [
                TextSpan(text: supMoney(asDouble(row['collected'])), style: AppType.figureLarge(context).copyWith(color: c.onHero)),
                TextSpan(text: ' ${supCurrency(cur)}', style: AppType.bodyStrong(context).copyWith(color: c.onHero)),
              ])),
            ),
            const SizedBox(height: AppSpace.xxs),
            Text('a2h_inc_count'.tr.replaceAll('{n}', money(asInt(row['count']))),
                style: AppType.meta(context).copyWith(color: c.kit.warmOnDark, fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
      AppSpace.gapSm,
      _Line(label: 'admin_inc_payments'.tr, value: money(asInt(row['count']))),
      _Line(label: 'admin_course_income_after_discounts'.tr, value: m('course_income')),
      _Line(label: 'admin_inc_platform_fee'.tr, value: m('platform_fee')),
      _Line(label: 'admin_inc_vat'.tr, value: m('vat')),
      _Line(label: 'admin_inc_gateway_fee'.tr, value: m('gateway_fee')),
      if (asDouble(row['other_fees']) > 0) _Line(label: 'admin_inc_other_fees'.tr, value: m('other_fees')),
      if (refunded > 0) _Line(label: 'admin_refunded'.tr, value: supMoney(-refunded, cur)),
      _Line(label: 'admin_inc_teacher_net'.tr, value: m('teacher_net')),
      _Line(label: 'admin_collected_incl_fees'.tr, value: m('collected'), strong: true, last: true),
    ]);
  }
}

/// A label and its amount over a hairline (the reference's dashed rows).
class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value, this.strong = false, this.last = false});
  final String label, value;
  final bool strong, last;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = (strong ? AppType.bodyStrong(context) : AppType.body(context)).copyWith(color: c.textDark);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm - AppSpace.hair),
        child: Row(children: [
        Expanded(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: style)),
        AppSpace.gapSm,
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppWidth.chip),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerEnd,
            child: Text(value, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
          ),
        ),
      ]),
      ),
      if (!last) const SupDashedLine(),
    ]);
  }
}

/// A plan or a method: its name, a bar against the largest of its currency, the amount.
class _BarRow extends StatelessWidget {
  const _BarRow({required this.label, required this.value, required this.share});
  final String label, value;
  final double share;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final warm = c.kit.warmTone.color;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: Row(children: [
        Expanded(flex: 3, child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark))),
        AppSpace.gapSm,
        Expanded(
          flex: 3,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: SizedBox(
              height: AppSpace.xs,
              child: Stack(fit: StackFit.expand, children: [
                ColoredBox(color: c.kit.accent(AppAccent.sky).tint),
                FractionallySizedBox(
                  widthFactor: share.clamp(0.02, 1.0),
                  alignment: AlignmentDirectional.centerStart,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      gradient: LinearGradient(colors: [warm.withValues(alpha: .7), warm]),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
        AppSpace.gapSm,
        Expanded(
          flex: 2,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerEnd,
            child: Text(value, style: AppType.meta(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
          ),
        ),
      ]),
    );
  }
}
