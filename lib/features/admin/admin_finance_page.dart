// lib/features/admin/admin_finance_page.dart  (NEW FILE)
//
// Admin / super-admin "Payments hub":
//   • overview cards (revenue · awaiting review · payout requests · paid out · refunded)
//   • Pending  — manual transfers waiting for review: receipt image, sender details,
//                swipe (or buttons) to approve / reject
//   • History  — every payment, with the receipt image when the student uploaded one
//   • Payouts  — a link to the payouts page (in the ⋮ menu; the tab shows only when a link opens it)
//   • professional filters on History: status, type, receipt, method, date range,
//     amount range, sort, search (+ removable "active filter" chips and the filtered total)
//
// Opens in the admin "More" tab → Finance group.   Server: routers/admin_finance.py
// Texts use the t(ar, en) helper of the other admin pages, so no new translation keys are needed.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber, appPercent;
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_bidi.dart' show ltrIsolate, phoneText;
import 'package:flutter_education_app/design/app_icons.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/utils/widget/paged_progress.dart';
// ⚠ adjust this path to wherever swipe_request_card.dart lives in your project (the file the
// transfer / device-request screens already import).
import 'package:flutter_education_app/utils/widget/swipe_request_card.dart';
import 'package:provider/provider.dart';

import 'admin_common.dart' hide StatusChip;
import 'sup/sup_kit.dart';
import 'sup/sup_parts_e.dart' show SupNote;
import 'sup/sup_parts_fin.dart';
import 'sup/sup_parts_g.dart' show AdmFiltersChip;
import 'sup/sup_parts_k.dart' show showSupReason, showSupReceipt;
import 'admin_premium_widgets.dart' show AdminPalette;
import 'admin_finance_provider.dart';
import 'admin_fees_page.dart';
import 'admin_money_p8.dart';
import 'admin_payouts_page.dart';
import 'admin_table_export.dart' show adminPaymentsExport, exportFetched;

// ─────────────────────────────────────────────────────────────────────────────
// Entry
// ─────────────────────────────────────────────────────────────────────────────

class AdminFinancePage extends StatelessWidget {
  const AdminFinancePage({super.key, this.initialTab = 0});

  /// 0 pending · 1 history · 2 payouts
  final int initialTab;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => AdminFinanceProvider()..init(initialTab),
    child: const _View(),
  );
}

class _View extends StatelessWidget {
  const _View();

  /// Payment history → Excel / Word / PDF with every row matching the search and filters (50 per request).
  Future<void> _export(BuildContext context, AdminFinanceProvider p) {
    final f = p.filters(1);
    return exportFetched(
      context,
      fetch: (job) => p.fetchEvery(
        1,
        cancelled: () => job.cancelled,
        onProgress: (n, total) => job.step('${t('جلب الصفوف', 'Fetching rows')} $n / $total', total == 0 ? null : n / total),
      ),
      build: adminPaymentsExport,
      filters: {
        if (f.search.isNotEmpty) t('بحث', 'Search'): f.search,
        if (f.statuses.isNotEmpty) t('الحالة', 'Status'): f.statuses.map(_statusLabel).join(', '),
        if (f.methods.isNotEmpty) t('الطريقة', 'Method'): f.methods.map(financeMethodLabel).join(', '),
        if (f.kind != 'all') t('النوع', 'Type'): f.kind,
        if (f.range != null) t('الفترة', 'Period'): '${shortDate(f.range!.start.toIso8601String())} – ${shortDate(f.range!.end.toIso8601String())}',
      },
    );
  }

  /// The first currency's figure, "+N" when the period holds more than one currency.
  static String _figure(dynamic agg) {
    final lines = _moneyLines(agg);
    return lines.length > 1 ? '${lines.first} ${ltrIsolate('+${appNumber(lines.length - 1)}')}' : lines.first;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminFinanceProvider>();
    final pay = asMap(p.summary['payments']);
    final out = asMap(p.summary['payouts']);
    final waiting = p.pendingBadge;
    int? badge(int n) => n > 0 ? n : null;
    void history(String status) {
      p.historyFilters
        ..reset()
        ..statuses = {status};
      p.setTab(1);
      p.load(1);
    }

    return SupPage(
      helpPageId: 'admin.payments',
      title: 'a2_pay_title'.tr,
      kicker: 'a2_pay_title'.tr,
      headline: waiting > 0
          ? countText(waiting,
              ar1: 'تحويل واحد ينتظر مراجعتك',
              ar2: 'تحويلان ينتظران مراجعتك',
              arFew: '{n} تحويلات تنتظر مراجعتك',
              arMany: '{n} تحويلًا ينتظر مراجعتك',
              en1: 'One transfer is waiting for your review',
              en: '{n} transfers are waiting for your review')
          : 'a2_pay_head_none'.tr,
      line: 'a2_pay_line'.tr,
      onRefresh: () async {
        p.loadSummary();
        p.load(p.tab, silent: p.list(p.tab).loaded);
      },
      actions: [
        AppTabs(
          hug: true,
          index: switch (p.summaryDays) { 7 => 0, 30 => 1, _ => 2 },
          onChanged: (i) => p.setSummaryDays(const [7, 30, 0][i]),
          items: [AppTabItem(t('${appNumber(7)} أيام', '7 days')), AppTabItem(t('${appNumber(30)} يومًا', '30 days')), AppTabItem(t('الكل', 'All'))],
        ),
        SupHeroButton(
          label: 'a2_export'.tr,
          icon: Icons.download_rounded,
          onTap: () => _export(context, p),
        ),
        SupMoreButton(items: [
          if (p.tab == 0)
            finItem(p.searchPending ? Icons.search_off_rounded : Icons.search_rounded,
                p.searchPending ? t('إخفاء البحث والترتيب', 'Hide search and sort') : t('البحث والترتيب', 'Search and sort'), p.togglePendingSearch),
          finItem(Icons.account_balance_wallet_rounded, t('طلبات سحب المعلمين', 'Teacher payouts'), () => openPayouts(context, p)),
          // the fee policy (Round C: it lives on the Fees page, Policy tab)
          finItem(Icons.percent_rounded, t('الرسوم وسياسة الرسوم', 'Fees & fee policy'),
              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminFeesPage(initialTab: 1)))),
          finItem(Icons.sync_alt_rounded, t('معالجة استرداد معلّق', 'Resolve a pending refund'), () => showRefundResolveSheet(context)),
        ]),
      ],
      stats: [
        AppHeroStat(value: _figure(pay['completed']), label: 'a2_revenue'.tr, onTap: () => history('completed')),
        // instalments are an optional figure (an older server sends none): the payout requests keep the place
        if (pay['instalments'] is Map)
          AppHeroStat(value: _figure(pay['instalments']), label: t('التقسيط', 'Instalments'))
        else
          AppHeroStat(value: _figure(out['pending']), label: 'a2_payout_requests'.tr, onTap: () => openPayouts(context, p)),
        AppHeroStat(value: appNumber(waiting), label: 'a2_awaiting_review'.tr, delta: _oldest(p), onTap: () => p.setTab(0)),
        AppHeroStat(value: _figure(pay['refunded']), label: 'a2_refunded'.tr, delta: _refundShare(pay), onTap: () => history('refunded')),
      ],
      tabs: [
        supTab(t('بانتظار المراجعة', 'Pending'), count: badge(waiting)),
        supTab(t('السجل', 'History')),
        if (p.tab == 2) supTab(t('السحوبات', 'Payouts'), count: badge(_countOf(out['pending']))),
      ],
      tab: p.tab,
      onTab: p.setTab,
      body: SupTabStack(
        index: p.tab,
        children: [const _PendingTab(), const _HistoryTab(), if (p.tab == 2) const _PayoutsLink()],
      ),
    );
  }

  /// "the oldest from 2 days ago", from the queue's first row (it is sorted oldest first).
  static String? _oldest(AdminFinanceProvider p) {
    if (p.pendingFilters.sort != 'oldest' || p.pending.items.isEmpty) return null;
    final d = finTime(asStrOrNull(p.pending.items.first['created_at']));
    if (d == null) return null;
    final days = AppTime.now().difference(d).inDays;
    if (days < 1) return null;
    return countText(days, ar1: 'أقدمها من يوم', ar2: 'أقدمها من يومين', arFew: 'أقدمها من {n} أيام', arMany: 'أقدمها من {n} يومًا', en1: 'the oldest is a day old', en: 'the oldest is {n} days old');
  }

  /// What was refunded as a share of the income, for a single-currency period.
  static String? _refundShare(Map<String, dynamic> pay) {
    final income = asMap(asMap(pay['completed'])['by_currency']), back = asMap(asMap(pay['refunded'])['by_currency']);
    if (income.length != 1 || back.length != 1 || income.keys.first != back.keys.first) return null;
    final a = asDouble(income.values.first), b = asDouble(back.values.first);
    if (a <= 0 || b <= 0) return null;
    return '${appPercent(b / a * 100, decimals: 1)} ${t('من الدخل', 'of the income')}';
  }
}

/// Payouts are handled on their own page; the figures are read again on the way back.
Future<void> openPayouts(BuildContext context, AdminFinanceProvider p) async {
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminPayoutsPage()));
  p.loadSummary();
}

// ─────────────────────────────────────────────────────────────────────────────
// Labels / colours
// ─────────────────────────────────────────────────────────────────────────────

// Status colours from the live theme (AdminPalette follows the super admin's palette).
Color get _amber => AdminPalette.orange.last;
Color get _green => AdminPalette.green.last;
Color get _red => AdminPalette.rose.last;
Color get _blue => AdminPalette.indigo.last;
Color get _violet => AdminPalette.violet.last;
Color get _grey => AdminPalette.slate.last;

Color _statusColor(String s) => switch (s) {
  'pending' => _amber,
  'completed' || 'paid' => _green,
  'failed' || 'rejected' => _red,
  'approved' => _blue,
  'refunded' => _violet,
  _ => _grey,
};

String _statusLabel(String s) => switch (s) {
  'pending' => t('قيد الانتظار', 'Pending'),
  'completed' => t('مكتمل', 'Completed'),
  'failed' => t('فشل', 'Failed'),
  'refunded' => t('مُسترد', 'Refunded'),
  'approved' => t('تمت الموافقة', 'Approved'),
  'paid' => t('تم الدفع', 'Paid'),
  'rejected' => t('مرفوض', 'Rejected'),
  'cancelled' => t('ملغي', 'Cancelled'),
  _ => s,
};

/// A payment method as the reader says it.
String financeMethodLabel(String? m) => switch (m) {
  'card' => t('بطاقة', 'Card'),
  'bank_transfer' => t('تحويل بنكي', 'Bank transfer'),
  'instapay' => t('إنستاباي', 'InstaPay'),
  'mada' => t('مدى', 'mada'),
  'visa' => 'Visa',
  'mastercard' => 'Mastercard',
  'apple_pay' => 'Apple Pay',
  'creditcard' => t('بطاقة ائتمان', 'Credit card'),
  'bank_account' => t('حساب بنكي', 'Bank account'),
  'moyasar' => t('ميسر (تلقائي)', 'Moyasar (auto)'),
  'paymob' => t('باي موب (تلقائي)', 'Paymob (auto)'),
  null || '' => t('غير محدد', 'Unknown'),
  _ => m,
};

IconData _methodIcon(String? m) => switch (m) {
  'bank_transfer' || 'bank_account' => Icons.account_balance_rounded,
  'instapay' => Icons.bolt_rounded,
  'apple_pay' => Icons.apple_rounded,
  'moyasar' || 'paymob' => Icons.sync_alt_rounded,
  _ => Icons.credit_card_rounded,
};

String _planLabel(String? p) => switch (p) {
  'monthly' => t('شهري', 'Monthly'),
  'six_months' => t('${appNumber(6)} شهور', '6 months'),
  'yearly' => t('سنوي', 'Yearly'),
  _ => p ?? '',
};

String _sortLabel(String s) => switch (s) {
  'oldest' => t('الأقدم أولاً', 'Oldest first'),
  'amount_desc' => t('الأعلى مبلغاً', 'Highest amount'),
  'amount_asc' => t('الأقل مبلغاً', 'Lowest amount'),
  _ => t('الأحدث أولاً', 'Newest first'),
};

String _cur(dynamic c) {
  final s = asStr(c);
  return s == '—' ? '' : s;
}

List<String> _moneyLines(dynamic agg) {
  final by = asMap(asMap(agg)['by_currency']);
  if (by.isEmpty) return ['0'];
  return [
    for (final e in by.entries) finMoney(asDouble(e.value), _cur(e.key)),
  ];
}

int _countOf(dynamic agg) => asInt(asMap(agg)['count']);

void _copy(String text) {
  Clipboard.setData(ClipboardData(text: text));
  toast(t('تم النسخ', 'Copied'));
}

// ─────────────────────────────────────────────────────────────────────────────
// One tab: search · filters · list
// ─────────────────────────────────────────────────────────────────────────────

AppTone _statusTone(String s) => switch (s) {
  'pending' => AppTone.warning,
  'completed' || 'paid' => AppTone.success,
  'failed' || 'rejected' => AppTone.danger,
  'approved' => AppTone.info,
  'refunded' => AppTone.brand,
  _ => AppTone.neutral,
};

/// The sort menu of a list (an icon square).
class _SortMenu extends StatelessWidget {
  const _SortMenu({required this.tab});

  final int tab;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminFinanceProvider>();
    final c = context.colors;
    return PopupMenuButton<String>(
      tooltip: t('ترتيب', 'Sort'),
      padding: EdgeInsets.zero,
      onSelected: (v) => p.setSort(tab, v),
      itemBuilder: (_) => [
        for (final s in const ['newest', 'oldest', 'amount_desc', 'amount_asc'])
          PopupMenuItem(
            value: s,
            child: Row(children: [
              Icon(p.filters(tab).sort == s ? Icons.check_rounded : null, size: AppIconSize.md, color: c.primary),
              AppSpace.gapXs,
              Text(_sortLabel(s), style: AppType.row(context)),
            ]),
          ),
      ],
      child: SizedBox(
        width: AppDashSize.glyph,
        height: AppTouch.min,
        child: Center(child: FinSquare.face(context, Icons.sort_rounded)),
      ),
    );
  }
}

/// The History tab (SupFinance `tab=log`): one card with the search, the filters chip and the active filters as dark
/// chips, then the payments table with a refund button per row and what the shown rows add up to.
class _HistoryTab extends StatefulWidget {
  const _HistoryTab();

  @override
  State<_HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<_HistoryTab> {
  /// The payments picked for an export; null = not picking.
  Set<int>? _picked;

  /// The active filters, each with what removes it.
  List<(String, VoidCallback)> _active(AdminFinanceProvider p) {
    final f = p.historyFilters;
    void drop(VoidCallback change) {
      change();
      p.load(1);
    }

    final now = AppTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final r = f.range;
    final days = r == null ? 0 : r.end.difference(r.start).inDays + 1;
    return [
      for (final s in f.statuses) (_statusLabel(s), () => drop(() => f.statuses.remove(s))),
      for (final m in f.methods) (financeMethodLabel(m), () => drop(() => f.methods.remove(m))),
      if (f.kind != 'all') (f.kind == 'online' ? t('أونلاين', 'Online') : t('تحويل', 'Transfer'), () => drop(() => f.kind = 'all')),
      if (f.hasAttachment != null)
        (f.hasAttachment! ? t('بمرفق', 'With receipt') : t('بدون مرفق', 'No receipt'), () => drop(() => f.hasAttachment = null)),
      if (r != null)
        (
          r.end.difference(today).inDays.abs() <= 1 && const [7, 30, 90].contains(days)
              ? t('آخر ${appNumber(days)} يومًا', 'Last $days days')
              : '${finDay(r.start.toIso8601String())} – ${finDay(r.end.toIso8601String())}',
          () => drop(() => f.range = null)
        ),
      if (f.minAmount != null || f.maxAmount != null)
        (
          '${finNumber(f.minAmount ?? 0)} – ${f.maxAmount != null ? finNumber(f.maxAmount!) : '∞'}',
          () => drop(() {
                f.minAmount = null;
                f.maxAmount = null;
              })
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminFinanceProvider>();
    final l = p.history;
    final f = p.historyFilters;
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.mobile;
    final items = l.items;
    final picked = _picked;

    final search = AppSearchField(
      hint: t('ابحث بالطالب أو الدورة أو المرجع أو الرقم', 'Search student, course, reference or #'),
      onChanged: (v) => p.setSearch(1, v),
    );
    final chips = [
      AdmFiltersChip(
        label: t('تصفية', 'Filters'),
        count: f.activeCount,
        onTap: () => showFinSheet<void>(context, (ctx) => _FilterSheet(provider: p, tab: 1)),
      ),
      for (final (label, remove) in _active(p)) AppChoiceChip(label: '$label ×', selected: true, onTap: remove),
    ];

    Widget body;
    if (l.loading && items.isEmpty) {
      body = const AppListSkeleton(items: 4, padding: EdgeInsets.zero);
    } else if (l.error != null && items.isEmpty) {
      body = AppErrorState(message: l.error, onRetry: () => p.load(1));
    } else if (items.isEmpty) {
      body = AppEmpty(
        icon: Icons.search_off_rounded,
        title: t('لا توجد نتائج مطابقة', 'Nothing matches these filters'),
        actionLabel: f.activeCount > 0 || f.search.isNotEmpty ? t('امسح التصفية', 'Clear filters') : null,
        onAction: () => p.resetFilters(1),
      );
    } else {
      body = FinTable(
        columns: [
          FinCol(t('رقم العملية', 'Payment'), flex: 13, primary: true),
          FinCol(t('الدافع', 'Payer'), flex: 18),
          FinCol(t('الدورة', 'Course'), flex: 20),
          FinCol(t('المبلغ', 'Amount'), flex: 16),
          FinCol(t('الطريقة', 'Method'), flex: 14),
          FinCol(t('الحالة', 'Status'), flex: 13),
        ],
        rows: items.length,
        selected: (r) => picked?.contains(asInt(items[r]['id'])) ?? false,
        onTap: (r) {
          final id = asInt(items[r]['id']);
          if (picked == null) {
            _showDetails(context, p, items[r]);
          } else {
            setState(() => picked.contains(id) ? picked.remove(id) : picked.add(id));
          }
        },
        actions: (context, r) {
          final item = items[r];
          final refunds = paymentRefundFigures(item);
          final can = asStr(item['status']) == 'completed' && asInt(item['id']) > 0 && (item['refundable_amount'] == null || (refunds.refundable ?? 0) > 0.0001);
          return [
            FinSquare(icon: DirIcons.undo, tooltip: t('استرداد', 'Refund'), onTap: can ? () => _refund(context, p, item) : null),
          ];
        },
        cell: (context, r, c) {
          final item = items[r];
          final id = asInt(item['id']);
          return switch (c) {
            0 => Row(mainAxisSize: MainAxisSize.min, children: [
                if (picked != null) ...[
                  Icon(picked.contains(id) ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, size: AppIconSize.md, color: context.colors.primary),
                  AppSpace.gapXs,
                ],
                Flexible(child: Text(ltrIsolate('#$id'), maxLines: 1, overflow: TextOverflow.ellipsis)),
              ]),
            1 => Text(asStr(asMap(item['student'])['name'], '—')),
            2 => Text(AppLangPick.name(asMap(item['course']))),
            3 => FinAmount(asDouble(item['amount']), _cur(item['currency'])),
            4 => Text(financeMethodLabel(asStrOrNull(item['method']))),
            _ => AppStatusBadge(
                label: _statusLabel(asStr(item['status'])),
                tone: asStr(item['status']) == 'refunded' ? AppTone.neutral : _statusTone(asStr(item['status'])),
                dense: true),
          };
        },
      );
    }

    // what the shown rows add up to, per currency
    final sums = <String, double>{};
    for (final i in items) {
      sums.update(_cur(i['currency']), (v) => v + asDouble(i['amount']), ifAbsent: () => asDouble(i['amount']));
    }
    final shown = sums.entries.map((e) => finMoney(e.value, e.key)).join(' + ');
    final of = t('${appNumber(items.length)} من ${appNumber(l.total)}', '${items.length} of ${appNumber(l.total)}');
    final all = l.totals.entries.map((e) => finMoney(e.value, e.key)).join(' + ');

    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.axis == Axis.vertical && n.metrics.pixels >= n.metrics.maxScrollExtent - 300 && n.metrics.pixels > 0 && l.moreError == null) p.loadMore(1);
        return false;
      },
      child: AppRefresh(
        onRefresh: () => p.load(1),
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: SupPage.bodyPadding(context), children: [
          AppCard(
            padding: EdgeInsets.all(phone ? AppSpace.sm + AppSpace.hair : AppSpace.lg - AppSpace.xxs),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (phone) ...[
                search,
                AppSpace.gapXs,
                Wrap(spacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [...chips, const _SortMenu(tab: 1)]),
              ] else
                Row(children: [
                  Expanded(child: search),
                  AppSpace.gapSm,
                  Flexible(child: Wrap(spacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: chips)),
                  const _SortMenu(tab: 1),
                ]),
              AppSpace.gapSm,
              body,
              if (items.isNotEmpty) ...[
                AppSpace.gapSm,
                Wrap(
                  spacing: AppSpace.sm,
                  runSpacing: AppSpace.xxs,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${t('مجموع المعروض', 'Shown')}: $shown${t('، ', ', ')}$of${all.isNotEmpty && l.total > items.length ? '${t('، الإجمالي', ', total')} $all' : ''}',
                      style: AppType.meta(context),
                    ),
                    if (picked == null)
                      AppButton.ghost(label: t('تحديد للتصدير', 'Pick for export'), size: AppButtonSize.sm, onPressed: () => setState(() => _picked = {}))
                    else
                      Wrap(spacing: AppSpace.xs, children: [
                        AppButton.secondary(
                          label: '${'md_p8_export_selected'.tr} ${picked.isEmpty ? '' : appNumber(picked.length)}'.trim(),
                          icon: Icons.file_download_outlined,
                          size: AppButtonSize.sm,
                          onPressed: picked.isEmpty
                              ? null
                              : () => showAppExportSheet(
                                  context, adminPaymentsExport([for (final i in items) if (picked.contains(asInt(i['id']))) i])),
                        ),
                        AppButton.ghost(label: 'cancel'.tr, size: AppButtonSize.sm, onPressed: () => setState(() => _picked = null)),
                      ]),
                  ],
                ),
                if (l.moreError != null)
                  AppErrorState(compact: true, message: l.moreError, onRetry: () => p.loadMore(1))
                else if (l.loadingMore)
                  const Center(child: Padding(padding: EdgeInsets.all(AppSpace.sm), child: AppBusySpinner()))
                else if (l.hasMore)
                  Center(child: AppButton.ghost(label: t('عرض المزيد', 'Show more'), size: AppButtonSize.sm, onPressed: () => p.loadMore(1))),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

/// The refund sheet of one payment; the figures and the list are read again after a change.
Future<void> _refund(BuildContext context, AdminFinanceProvider fin, Map<String, dynamic> item) async {
  final r = paymentRefundFigures(item);
  final changed = await showRefundSheet(
    context,
    paymentId: asInt(item['id']),
    amount: item['amount'] == null ? null : asDouble(item['amount']),
    refunded: r.refunded,
    refundable: r.refundable,
    currency: _cur(item['currency']),
    payer: asStrOrNull(asMap(item['student'])['name']),
    method: financeMethodLabel(asStrOrNull(item['method'])),
  );
  if (changed) {
    fin.loadSummary();
    fin.load(fin.tab, silent: true);
  }
}

/// One payment in full (the receipt, fees, refund, copyable details) in a sheet.
void _showDetails(BuildContext context, AdminFinanceProvider p, Map<String, dynamic> item) {
  showAppSheet<void>(
    context,
    (ctx) => AppSheetContent(
      title: '${t('عملية دفع', 'Payment')} #${item['id']}',
      children: [ChangeNotifierProvider.value(value: p, child: _PaymentCard(item: item, open: true))],
    ),
  );
}

/// The Pending tab: manual transfers waiting for review, swipe (or buttons) to approve / reject.
class _PendingTab extends StatelessWidget {
  const _PendingTab();

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminFinanceProvider>();
    final l = p.pending;
    final width = MediaQuery.sizeOf(context).width;
    final per = width >= Breakpoints.desktop ? 3 : (width >= Breakpoints.mobile ? 2 : 1);
    final searching = p.pendingFilters.search.isNotEmpty;

    final rows = <Widget>[
      if (p.searchPending)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.md),
          child: AppCard(
            padding: const EdgeInsets.all(AppSpace.sm),
            child: Row(children: [
              Expanded(
                child: AppSearchField(
                  hint: t('ابحث بالطالب أو الدورة أو المرجع أو الرقم', 'Search student, course, reference or #'),
                  onChanged: (v) => p.setSearch(0, v),
                ),
              ),
              AppSpace.gapXs,
              const _SortMenu(tab: 0),
            ]),
          ),
        ),
    ];
    if (l.loading && l.items.isEmpty) {
      rows.add(const AppListSkeleton(items: 3, padding: EdgeInsets.zero));
    } else if (l.error != null && l.items.isEmpty) {
      rows.add(AppErrorState(message: l.error, onRetry: () => p.load(0)));
    } else if (l.items.isEmpty) {
      rows.add(AppCard(
        child: AppEmpty(
          icon: searching ? Icons.search_off_rounded : Icons.task_alt_rounded,
          title: searching ? t('لا توجد نتائج مطابقة', 'Nothing matches these filters') : t('لا توجد تحويلات بانتظار المراجعة', 'No transfers waiting for review'),
        ),
      ));
    } else {
      // the reference's grid of transfer cards: [per] to a row, top aligned
      for (var i = 0; i < l.items.length; i += per) {
        rows.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var j = i; j < i + per; j++) ...[
            if (j > i) AppSpace.gapMd,
            Expanded(child: j < l.items.length ? _pendingItem(l.items[j]) : const SizedBox.shrink()),
          ],
        ]));
      }
      if (l.moreError != null) {
        rows.add(AppErrorState(compact: true, message: l.moreError, onRetry: () => p.loadMore(0)));
      } else if (l.loadingMore || l.hasMore) {
        rows.add(PagedListFooter(loadingMore: l.loadingMore, hasMore: l.items.length < l.total));
      }
      final rtl = Directionality.of(context) == TextDirection.rtl;
      rows.add(SupNote(
        tone: AppTone.info,
        // approve = drag from the start edge towards the end edge (physically left in RTL)
        text: rtl ? 'على الجوال يمكنك سحب البطاقة يسارًا للاعتماد ويمينًا للرفض.' : 'On a phone, swipe a card right to approve it and left to reject it.',
      ));
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.axis == Axis.vertical && n.metrics.pixels > 0 && n.metrics.pixels >= n.metrics.maxScrollExtent - 300 && l.moreError == null) p.loadMore(0);
        return false;
      },
      child: AppRefresh(
        onRefresh: () => p.load(0),
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: SupPage.bodyPadding(context), children: rows),
      ),
    );
  }
}

/// One card of the Pending tab: a transfer waiting for review swipes (or uses its buttons); anything else is a plain card.
Widget _pendingItem(Map<String, dynamic> item) {
  if (item['pending_review'] == true) return _SwipePending(item: item);
  return Padding(padding: const EdgeInsets.only(bottom: AppSpace.md), child: _PaymentCard(item: item));
}

/// The Payouts tab: payouts are handled on the Payouts page, so this is a link, not a second copy of it.
/// The pending count comes from the summary the screen already loads (no extra request).
class _PayoutsLink extends StatelessWidget {
  const _PayoutsLink();

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdminFinanceProvider>();
    final pending = _countOf(asMap(p.summary['payouts'])['pending']);
    return ListView(
      padding: SupPage.bodyPadding(context),
      children: [
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('طلبات السحب', 'Teacher payouts'), style: AppType.section(context)),
            AppSpace.gapXs,
            Text(t('طلبات سحب المعلمين تُدار من صفحة السحوبات.', 'Teacher payouts are handled on the Payouts page.'),
                style: AppType.body(context)),
            if (pending > 0) ...[
              AppSpace.gapXs,
              AppStatusBadge(
                label: countText(pending,
                    ar1: 'طلب واحد بانتظار المراجعة',
                    ar2: 'طلبان بانتظار المراجعة',
                    arFew: '{n} طلبات بانتظار المراجعة',
                    arMany: '{n} طلبًا بانتظار المراجعة',
                    en1: '1 request waiting',
                    en: '{n} requests waiting'),
                tone: AppTone.warning,
                dense: true,
              ),
            ],
            AppSpace.gapSm,
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.secondary(
                label: t('فتح صفحة السحوبات', 'Open the Payouts page'),
                icon: Icons.account_balance_wallet_rounded,
                onPressed: () => openPayouts(context, p),
              ),
            ),
          ]),
        ),
      ],
    );
  }
}

// ── The filter bottom sheet (works on a draft; Apply commits it) ─────────────

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.provider, required this.tab});

  final AdminFinanceProvider provider;
  final int tab;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late final FinanceFilters _d = widget.provider.filters(widget.tab).copy();
  late final _min = TextEditingController(text: _d.minAmount == null ? '' : money(_d.minAmount!));
  late final _max = TextEditingController(text: _d.maxAmount == null ? '' : money(_d.maxAmount!));

  bool get _payouts => widget.tab == 2;

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _quick(int days) {
    final now = AppTime.now();
    final today = DateTime(now.year, now.month, now.day);
    setState(() => _d.range = DateTimeRange(
      start: today.subtract(Duration(days: days == 0 ? 0 : days - 1)),
      end: today,
    ));
  }

  Future<void> _custom() async {
    final now = AppTime.now();
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 1),
      initialDateRange: _d.range,
    );
    if (r != null) setState(() => _d.range = r);
  }

  void _toggle(Set<String> set, String v) =>
      setState(() => set.contains(v) ? set.remove(v) : set.add(v));

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = widget.provider;
    final statuses = _payouts
        ? const ['pending', 'approved', 'paid', 'rejected']
        : const ['pending', 'completed', 'failed', 'refunded'];
    final methods = _payouts ? p.payoutMethods : p.methods;
    final now = AppTime.now();
    final today = DateTime(now.year, now.month, now.day);

    bool isQuick(int days) =>
        _d.range != null &&
            _d.range!.end == today &&
            _d.range!.start == today.subtract(Duration(days: days == 0 ? 0 : days - 1));

    Widget label(String s) => Padding(
      padding: const EdgeInsets.only(top: AppSpace.md, bottom: AppSpace.xs),
      child: Text(s,
          style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
    );

    Widget chip(String text, bool selected, VoidCallback onTap, {Color? color}) => FilterChip(
      label: Text(text,
          style: AppType.meta(context).copyWith(color: selected ? c.onHero : c.textDark)),
      selected: selected,
      showCheckmark: false,
      selectedColor: color ?? c.primary,
      onSelected: (_) => onTap(),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(tone: AppTone.neutral, icon: Icons.tune_rounded, t('تصفية', 'Filters')),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                label(t('الحالة', 'Status')),
                Wrap(spacing: 8, runSpacing: 6, children: [
                  for (final s in statuses)
                    chip(_statusLabel(s), _d.statuses.contains(s), () => _toggle(_d.statuses, s),
                        color: _statusColor(s)),
                ]),
                if (!_payouts) ...[
                  label(t('النوع', 'Type')),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    chip(t('الكل', 'All'), _d.kind == 'all', () => setState(() => _d.kind = 'all')),
                    chip(t('أونلاين', 'Online'), _d.kind == 'online',
                            () => setState(() => _d.kind = 'online')),
                    chip(t('تحويل (بنكي / إنستاباي)', 'Transfer (bank / InstaPay)'),
                        _d.kind == 'transfer', () => setState(() => _d.kind = 'transfer')),
                  ]),
                  label(t('المرفقات (صورة الإيصال)', 'Attachment (receipt image)')),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    chip(t('الكل', 'Any'), _d.hasAttachment == null,
                            () => setState(() => _d.hasAttachment = null)),
                    chip(t('بمرفق', 'With receipt'), _d.hasAttachment == true,
                            () => setState(() => _d.hasAttachment = true)),
                    chip(t('بدون مرفق', 'Without'), _d.hasAttachment == false,
                            () => setState(() => _d.hasAttachment = false)),
                  ]),
                ] else ...[
                  label(t('إيصال التحويل', 'Transfer receipt')),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    chip(t('الكل', 'Any'), _d.hasReceipt == null,
                            () => setState(() => _d.hasReceipt = null)),
                    chip(t('بإيصال', 'With receipt'), _d.hasReceipt == true,
                            () => setState(() => _d.hasReceipt = true)),
                    chip(t('بدون إيصال', 'Without'), _d.hasReceipt == false,
                            () => setState(() => _d.hasReceipt = false)),
                  ]),
                ],
                if (methods.isNotEmpty) ...[
                  label(t('طريقة الدفع', 'Method')),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    for (final m in methods)
                      chip(financeMethodLabel(m), _d.methods.contains(m), () => _toggle(_d.methods, m)),
                  ]),
                ],
                label(t('الفترة', 'Date range')),
                Wrap(spacing: 8, runSpacing: 6, children: [
                  chip(t('اليوم', 'Today'), isQuick(0), () => _quick(0)),
                  chip(t('7 أيام', '7 days'), isQuick(7), () => _quick(7)),
                  chip(t('30 يومًا', '30 days'), isQuick(30), () => _quick(30)),
                  chip(t('90 يومًا', '90 days'), isQuick(90), () => _quick(90)),
                  ActionChip(
                    avatar: const Icon(Icons.date_range_rounded, size: 16),
                    label: Text(
                      _d.range == null || [0, 7, 30, 90].any(isQuick)
                          ? t('مخصص…', 'Custom…')
                          : '${shortDate(_d.range!.start.toIso8601String())} – ${shortDate(_d.range!.end.toIso8601String())}',
                      style: AppType.meta(context),
                    ),
                    onPressed: _custom,
                  ),
                  if (_d.range != null)
                    ActionChip(
                      label: Text(t('إزالة', 'Remove'),
                          style: AppType.meta(context).copyWith(color: c.danger)),
                      onPressed: () => setState(() => _d.range = null),
                    ),
                ]),
                label(t('المبلغ', 'Amount')),
                Row(
                  children: [
                    Expanded(
                      child: Field(
                        controller: _min,
                        label: t('من', 'Min'),
                        keyboard: const TextInputType.numberWithOptions(decimal: true),
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: Field(
                        controller: _max,
                        label: t('إلى', 'Max'),
                        keyboard: const TextInputType.numberWithOptions(decimal: true),
                      ),
                    ),
                  ],
                ),
                label(t('الترتيب', 'Sort by')),
                Wrap(spacing: 8, runSpacing: 6, children: [
                  for (final s in const ['newest', 'oldest', 'amount_desc', 'amount_asc'])
                    chip(_sortLabel(s), _d.sort == s, () => setState(() => _d.sort = s)),
                ]),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.xxs, AppSpace.lg, AppSpace.md),
          child: Row(
            children: [
              Expanded(
                child: AppButton.secondary(
                  label: t('إعادة ضبط', 'Reset'),
                  expand: true,
                  onPressed: () => setState(() {
                    _d.reset();
                    _min.clear();
                    _max.clear();
                  }),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                flex: 2,
                child: AppButton.primary(
                  label: t('تطبيق', 'Apply'),
                  expand: true,
                  onPressed: () {
                    final lo = parseAmountLoose(_min.text);
                    final hi = parseAmountLoose(_max.text);
                    if (lo != null && hi != null && lo > hi) {
                      toast(t('الحد الأدنى أكبر من الأقصى', 'Min is greater than max'), error: true);
                      return;
                    }
                    _d.minAmount = lo;
                    _d.maxAmount = hi;
                    p.applyFilters(widget.tab, _d);
                    Navigator.pop(context);
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Pending: swipe to approve / reject
// ─────────────────────────────────────────────────────────────────────────────

/// The server's reason for a failed approve / reject; the generic line only when there is none.
String _failText(String? reason) =>
    reason != null && reason.trim().isNotEmpty ? reason : t('تعذّر تنفيذ العملية', 'Action failed');

class _SwipePending extends StatelessWidget {
  const _SwipePending({required this.item});

  final Map<String, dynamic> item;

  Future<bool> _approve(BuildContext context) async {
    final p = context.read<AdminFinanceProvider>();
    final sure = await confirm(
      context,
      message: t('الموافقة على هذا التحويل وتفعيل اشتراك الطالب؟',
          'Approve this transfer and activate the student\'s enrollment?'),
      confirmLabel: t('موافقة', 'Approve'),
    );
    if (!sure) return false;
    final ok = await p.approve(asInt(item['id']));
    // on a failure the SERVER's reason (already approved, student gone, …), never a bare "Action failed"
    showAppNotice(
      ok ? t('تمت الموافقة وتفعيل الاشتراك', 'Approved — enrollment activated') : _failText(p.lastError),
      error: !ok,
    );
    return ok;
  }

  Future<bool> _reject(BuildContext context) async {
    final p = context.read<AdminFinanceProvider>();
    // SupFinance reject (reference row 018): the question names the student, the ready reasons as chips
    final name = asStr(asMap(item['student'])['name']);
    final reason = await showSupReason(
      context,
      title: name.isEmpty ? 'a2k_pay_reject_q0'.tr : 'a2k_pay_reject_q'.tr.replaceAll('{name}', name),
      line: 'a2k_pay_reject_line'.tr,
      confirmLabel: 'a2k_pay_reject_ok'.tr,
      reasons: [
        t('الإيصال غير واضح', 'The receipt is not clear'),
        t('المبلغ غير مطابق', 'The amount does not match'),
        t('لم يصلنا التحويل', 'We did not receive the transfer'),
      ],
    );
    if (reason == null || reason.isEmpty) return false;
    final ok = await p.reject(asInt(item['id']), reason);
    showAppNotice(ok ? t('تم رفض الطلب', 'Request rejected') : _failText(p.lastError), error: !ok);
    return ok;
  }

  @override
  Widget build(BuildContext context) {
    return SwipeRequestCard(
      itemId: 'transfer-${item['id']}',
      approveLabel: t('موافقة', 'Approve'),
      rejectLabel: t('رفض', 'Reject'),
      onApprove: () => _approve(context),
      onReject: () => _reject(context),
      onRemoved: () => context.read<AdminFinanceProvider>().removePending(asInt(item['id'])),
      builder: (_, ctl) => _PaymentCard(item: item, ctl: ctl),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Person avatar (photo → initial)
// ─────────────────────────────────────────────────────────────────────────────

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, this.url});

  final String name;
  final String? url;

  @override
  Widget build(BuildContext context) {
    final fallback = RequestAvatar(name: name);
    if (url == null || url!.isEmpty) return fallback;
    return ClipOval(
      child: SizedBox(
        width: 46,
        height: 46,
        child: Image.network(url!, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Payment card (pending + history)
// ─────────────────────────────────────────────────────────────────────────────

class _PaymentCard extends StatefulWidget {
  const _PaymentCard({required this.item, this.ctl, this.open = false});

  /// The full record starts open (the details sheet).
  final bool open;

  final Map<String, dynamic> item;

  /// Present only in the Pending tab (swipe card) → shows the approve / reject buttons.
  final SwipeCardController? ctl;

  @override
  State<_PaymentCard> createState() => _PaymentCardState();
}

class _PaymentCardState extends State<_PaymentCard> {
  late bool _open = widget.open;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = widget.item;
    final student = asMap(p['student']);
    final course = asMap(p['course']);
    final teacher = asMap(course['teacher']);
    final proof = p['proof'] == null ? null : asMap(p['proof']);
    final status = asStr(p['status']);
    final color = _statusColor(status);
    final currency = _cur(p['currency']);
    final courseName = AppLangPick.name(course);
    final fees = p['fees'] is Map ? asMap(p['fees']) : null;
    final refunds = paymentRefundFigures(p);
    // an older server sends no refundable_amount: then the button stays as before (any completed payment)
    final canRefund = p['refundable_amount'] == null || (refunds.refundable ?? 0) > 0.0001;
    final details = _details(context, p, student, teacher, currency, fees);
    if (widget.ctl != null) {
      return _transfer(context, p, student, courseName, proof, currency, fees);
    }

    return RequestCardShell(
      accent: color,
      busy: widget.ctl?.busy ?? false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── who · how much ──────────────────────────────────────────────
          Row(
            children: [
              _Avatar(name: asStr(student['name']), url: asStrOrNull(student['image_url'])),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(asStr(student['name'], '—'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.bodyStrong(context)),
                    const SizedBox(height: 2),
                    Text(courseName,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: c.caption),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    finMoney(asDouble(p['amount']), currency),
                    style: AppType.figure(context).copyWith(color: c.textDark),
                  ),
                  const SizedBox(height: AppSpace.xxs),
                  AppStatusBadge(label: _statusLabel(status), tone: _statusTone(status), dense: true),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),

          // ── method · type · plan · date ──────────────────────────────────
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _miniChip(_methodIcon(asStrOrNull(p['method'])), financeMethodLabel(asStrOrNull(p['method'])), AppTone.brand),
              _miniChip(
                p['kind'] == 'transfer' ? Icons.swap_horiz_rounded : Icons.language_rounded,
                p['kind'] == 'transfer' ? t('تحويل', 'Transfer') : t('أونلاين', 'Online'),
                AppTone.neutral,
              ),
              if (asStr(p['plan']).isNotEmpty)
                _miniChip(Icons.event_repeat_rounded, _planLabel(asStrOrNull(p['plan'])), AppTone.info),
              _miniChip(Icons.schedule_rounded, finAgo(asStrOrNull(p['created_at'])), AppTone.neutral),
              if (refunds.refunded > 0.0001)
                _miniChip(DirIcons.undo, '${t('مسترد', 'Refunded')}: ${finMoney(refunds.refunded, currency)}', AppTone.warning),
              if (refunds.refunded > 0.0001 && refunds.refundable != null && refunds.refundable! > 0.0001)
                _miniChip(Icons.account_balance_wallet_outlined,
                    '${t('قابل للاسترداد', 'Refundable')}: ${finMoney(refunds.refundable!, currency)}', AppTone.neutral),
            ],
          ),

          // ── the receipt the student uploaded ─────────────────────────────
          if (proof != null) ...[
            const SizedBox(height: AppSpace.sm),
            _ProofBlock(proof: proof, title: '${t('إيصال', 'Receipt')} #${p['id']}'),
          ],

          // ── approve / reject buttons (pending tab) ────────────────────────
          if (widget.ctl != null) ...[
            const SizedBox(height: AppSpace.sm),
            Row(
              children: [
                Expanded(
                  child: AppButton.danger(
                    label: t('رفض', 'Reject'),
                    icon: Icons.close_rounded,
                    dangerOutline: true,
                    expand: true,
                    onPressed: widget.ctl!.busy ? null : widget.ctl!.reject,
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: AppButton.primary(
                    label: t('موافقة', 'Approve'),
                    icon: Icons.check_rounded,
                    expand: true,
                    onPressed: widget.ctl!.busy ? null : widget.ctl!.approve,
                  ),
                ),
              ],
            ),
          ],

          // ── refund (Phase 8): full or partial; manual / force are offered to the super admin only ──
          if (widget.ctl == null && status == 'completed' && canRefund && asInt(p['id']) > 0) ...[
            const SizedBox(height: AppSpace.sm),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.secondary(
                label: t('استرداد', 'Refund'),
                icon: DirIcons.undo,
                onPressed: () => _refund(context, context.read<AdminFinanceProvider>(), p),
              ),
            ),
          ],

          ...details,
        ],
      ),
    );
  }

  /// "Show details" and the full record under it (every field the server sends).
  List<Widget> _details(BuildContext context, Map<String, dynamic> p, Map<String, dynamic> student,
      Map<String, dynamic> teacher, String currency, Map<String, dynamic>? fees) {
    final c = context.colors;
    return [
          // ── details toggle ────────────────────────────────────────────────
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.only(top: AppSpace.sm),
              child: Row(
                children: [
                  Flexible(child: Text(_open ? t('إخفاء التفاصيل', 'Hide details') : t('عرض التفاصيل', 'Show details'),
                      style: AppType.meta(context).copyWith(color: c.primary, fontWeight: FontWeight.w600))),
                  Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                      size: 18, color: c.primary),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 200),
            crossFadeState: _open ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            firstChild: const SizedBox(width: double.infinity),
            secondChild: Padding(
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Kv(t('رقم العملية', 'Payment #'), '${p['id']}'),
                  _Kv(t('البريد', 'E-mail'), asStr(student['gmail']), copy: true),
                  _Kv(t('الهاتف', 'Phone'), asStr(student['phone']), copy: true, phone: true),
                  if (teacher.isNotEmpty) _Kv(t('المعلم', 'Teacher'), asStr(teacher['name'])),
                  _Kv(t('مرجع المعاملة', 'Transaction'), asStr(p['transaction_id']), copy: true),
                  _Kv(t('مزود الدفع', 'Provider'), asStr(p['provider'])),
                  if (p['price_paid'] != null)
                    _Kv(t('سعر الدورة', 'Course price'), finMoney(asDouble(p['price_paid']), currency)),
                  if (fees != null)
                    for (final e in fees.entries)
                      if (e.value is num && e.key != 'total')
                        _Kv(e.key.replaceAll('_', ' '), finMoney(asDouble(e.value), currency)),
                  _Kv(t('تاريخ الدفع', 'Paid at'), shortDateTime(asStrOrNull(p['paid_at']))),
                  if (asStrOrNull(p['refunded_at']) != null)
                    _Kv(t('تاريخ الاسترداد', 'Refunded at'), shortDateTime(asStrOrNull(p['refunded_at']))),
                  if (asStr(p['rejection_reason']).isNotEmpty)
                    _Kv(t('سبب الرفض', 'Rejection reason'), asStr(p['rejection_reason']), danger: true),
                ],
              ),
            ),
          ),
    ];
  }

  /// A transfer waiting for review (the reference's card): who and which course with the time (a tap opens the full
  /// record), the receipt with the amount, amount / plan / sender / reference, then "approve and activate" and "reject".
  Widget _transfer(BuildContext context, Map<String, dynamic> p, Map<String, dynamic> student, String courseName,
      Map<String, dynamic>? proof, String currency, Map<String, dynamic>? fees) {
    final c = context.colors;
    final ctl = widget.ctl!;
    final value = asDouble(p['amount']);
    final amount = finMoney(value, currency);
    final url = asStr(proof?['image_url']);
    final sender = [asStr(proof?['sender_name']), if (asStr(proof?['sender_phone']).isNotEmpty) ltrIsolate(asStr(proof?['sender_phone']))]
        .where((e) => e.isNotEmpty)
        .join(t('، ', ', '));
    final reference = asStr(proof?['transfer_reference']).isNotEmpty ? asStr(proof?['transfer_reference']) : asStr(p['transaction_id']);
    // what the platform and the gateway add on top of the course price
    final fee = fees == null ? 0.0 : asDouble(fees['platform_fee']) + asDouble(fees['vat_on_platform']) + asDouble(fees['gateway_fee']);
    final plan = _planLabel(asStrOrNull(p['plan']));
    final method = financeMethodLabel(asStrOrNull(p['method']));
    final paper = '${t('إيصال', 'Receipt:')} $method';
    Widget kv(String label, Widget value) => Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs + AppSpace.hair),
          child: Row(children: [
            SizedBox(width: AppSpace.xxxl, child: Text(label, style: AppType.meta(context))),
            AppSpace.gapXs,
            Expanded(child: Align(alignment: AlignmentDirectional.centerEnd, child: value)),
          ]),
        );
    Text strong(String v, {FontWeight weight = FontWeight.w600}) => Text(v.isEmpty ? '—' : v,
        maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: weight));

    return AppCard(
      margin: const EdgeInsets.only(bottom: AppSpace.md),
      padding: const EdgeInsets.all(AppSpace.md),
      child: AnimatedOpacity(
        duration: AppMotion.of(context).base,
        opacity: ctl.busy ? .65 : 1,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          // ── who · course · when ──────────────────────────────────────────
          InkWell(
            borderRadius: AppRadius.controlAll,
            onTap: () => _showDetails(context, context.read<AdminFinanceProvider>(), p),
            child: Row(children: [
              Expanded(child: FinPerson(name: asStr(student['name'], '—'), line: courseName, url: asStrOrNull(student['image_url']))),
              AppSpace.gapXs,
              AppStatusBadge(label: finAgo(asStrOrNull(p['created_at'])), dense: true),
            ]),
          ),
          AppSpace.gapSm,
          FinReceipt(
            title: paper,
            amount: amount,
            picture: url.isEmpty
                ? null
                : Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => Icon(Icons.broken_image_rounded, color: c.textLight)),
            onZoom: () => _showImage(context, url, [asStr(student['name']), if (reference.isNotEmpty) reference].join(t('، ', ', ')), head: paper, amount: finMoney(value, currency, true)),
          ),
          // ── amount · plan · sender · reference ───────────────────────────
          kv(t('المبلغ', 'Amount'), FinAmount(value, currency)),
          if (plan.isNotEmpty) kv(t('الخطة', 'Plan'), strong(fee > 0 ? '$plan${t('، منها رسوم', ', fees included')} ${finMoney(fee, currency)}' : plan)),
          kv(t('المُرسِل', 'Sender'), strong(sender)),
          kv(t('المرجع', 'Reference'), strong(reference, weight: FontWeight.w800)),
          AppSpace.gapMd,
          // ── approve and activate · reject ────────────────────────────────
          LayoutBuilder(builder: (context, box) {
            final tight = box.maxWidth < AppWidth.chip * 1.4;
            final approve = AppButton.primary(
              label: t('اعتمد وفعّل', 'Approve and activate'),
              icon: Icons.check_rounded,
              size: AppButtonSize.sm,
              expand: true,
              onPressed: ctl.busy ? null : ctl.approve,
            );
            final reject = AppButton.danger(
              label: t('رفض', 'Reject'),
              dangerOutline: true,
              size: AppButtonSize.sm,
              expand: tight,
              onPressed: ctl.busy ? null : ctl.reject,
            );
            // a very narrow card (a small phone with large text) stacks the two
            if (tight) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [approve, AppSpace.gapXs, reject]);
            return Row(children: [Expanded(child: approve), AppSpace.gapSm, reject]);
          }),
        ]),
      ),
    );
  }
}

/// Course name in the app language (falls back to the other one).
class AppLangPick {
  static String name(Map<String, dynamic> course) {
    final ar = asStr(course['name_ar']);
    final en = asStr(course['name_en']);
    final first = t(ar, en);
    return first.isNotEmpty ? first : (ar.isNotEmpty ? ar : (en.isNotEmpty ? en : '—'));
  }
}

// ── The receipt image + sender details ───────────────────────────────────────

class _ProofBlock extends StatelessWidget {
  const _ProofBlock({required this.proof, required this.title});

  final Map<String, dynamic> proof;
  final String title;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final url = asStr(proof['image_url']);
    final status = asStr(proof['status']);
    final reviewer = asMap(proof['reviewed_by']);

    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: c.inputBg,
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // thumbnail → full screen, pinch to zoom
          GestureDetector(
            onTap: url.isEmpty ? null : () => _showImage(context, url, title),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.control),
              child: SizedBox(
                width: 86,
                height: 86,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (url.isNotEmpty)
                      Image.network(
                        url,
                        fit: BoxFit.cover,
                        loadingBuilder: (_, child, prog) => prog == null
                            ? child
                            : const Center(child: SizedBox(
                            width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
                        errorBuilder: (_, _, _) => Container(
                          color: c.divider,
                          child: Icon(Icons.broken_image_rounded, color: c.textLight),
                        ),
                      )
                    else
                      Container(color: c.divider, child: Icon(Icons.image_not_supported_rounded, color: c.textLight)),
                    PositionedDirectional(
                      bottom: 4,
                      end: 4,
                      child: Container(
                        padding: const EdgeInsets.all(AppSpace.xxs),
                        decoration: BoxDecoration(
                          color: c.heroShade.withValues(alpha: 0.54),
                          borderRadius: BorderRadius.circular(AppRadius.chip),
                        ),
                        child: Icon(Icons.zoom_in_rounded, size: 14, color: c.onHero),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Kv(t('المُرسِل', 'Sender'), asStr(proof['sender_name']), compact: true),
                _Kv(t('هاتف المُرسِل', 'Sender phone'), asStr(proof['sender_phone']), copy: true, phone: true, compact: true),
                _Kv(t('مرجع التحويل', 'Reference'), asStr(proof['transfer_reference']), copy: true, compact: true),
                const SizedBox(height: AppSpace.xxs),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    AppStatusBadge(label: _statusLabel(status), tone: _statusTone(status == 'approved' ? 'completed' : status), dense: true),
                    if (reviewer.isNotEmpty && asStr(reviewer['name']).isNotEmpty)
                      Text(
                        '${t('بواسطة', 'by')} ${reviewer['name']} · ${shortDateTime(asStrOrNull(proof['reviewed_at']))}',
                        style: AppType.meta(context),
                      ),
                  ],
                ),
                if (asStr(proof['rejection_reason']).isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.xxs),
                    child: Text(asStr(proof['rejection_reason']),
                        style: AppType.meta(context).copyWith(color: _red)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Small shared pieces
// ─────────────────────────────────────────────────────────────────────────────

/// A small icon + label pill (method, plan, date …): the kit's status badge.
Widget _miniChip(IconData icon, String label, AppTone tone) =>
    AppStatusBadge(label: label, tone: tone, icon: icon, dense: true);

/// "label  value" row; tap copies the value when [copy]. Hidden when the value is empty.
class _Kv extends StatelessWidget {
  const _Kv(this.label, this.value, {this.copy = false, this.danger = false, this.compact = false, this.phone = false});

  final String label;
  final String value;
  final bool copy;
  final bool danger;
  final bool compact;

  /// Drawn with [phoneText]; the copy keeps the raw number.
  final bool phone;

  @override
  Widget build(BuildContext context) {
    if (value.trim().isEmpty || value == '—') return const SizedBox.shrink();
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 2 : 3),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: copy ? () => _copy(value) : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: compact ? 92 : 110,
              child: Text(label,
                  style: AppType.overline(context).copyWith(color: c.textLight)),
            ),
            Expanded(
              child: Text(
                phone ? phoneText(value) : value,
                style: AppType.meta(context).copyWith(color: danger ? _red : c.textDark, fontWeight: FontWeight.w600),
              ),
            ),
            if (copy) Icon(Icons.copy_rounded, size: 13, color: c.textLight),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Full-screen image viewer (pinch to zoom)
// ─────────────────────────────────────────────────────────────────────────────

/// The receipt sheet (SupFinance receipt, reference row 019): zoom in place, Open in browser, Rotate, Copy link.
void _showImage(BuildContext context, String url, String title, {String? head, String? amount}) {
  showSupReceipt(context, url: url, subtitle: title, head: head, amount: amount);
}
