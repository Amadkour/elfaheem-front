// lib/features/admin/admin_analytics_page.dart
//
// Analytics (the reference's SupHome `screen=analytics`, rows 5–8; the admin opens it from the home chart too): how
// the platform grows, where the money comes from and how it is used.
//
// Data: the overview the home already loaded (GET /api/v1/admin/overview: totals and the last 30 days, day by day),
// plus ONE request of the page, the income breakdown (GET /api/v1/admin/overview/income-breakdown: per currency, by
// method, the top courses), and on the Usage tab the recommendation numbers (GET /api/v1/admin/recommendations/stats,
// kill switch `admin.recommendations`, super admin only), loaded when that tab is first opened.
//
//   hero     the kicker, "How the platform grows, and where the income comes from", the period (7 / 14 / 30 days)
//            and "Export the report" (the Export Studio over the period's days), four glass figures with their
//            change against the period before, the tabs on the hero's lower edge.
//   Growth   the funnel from sign-up to subscription (all time) · users by role · new sign-ups per day (sign-ups
//            and enrollments) · the platform now (courses, enrollments, subscribers) · top courses by income.
//   Money    four light figures (average payment, refund rate, paid to teachers, gateway fees) · revenue per day
//            · by payment method · revenue by currency (only with more than one).
//   Usage    live classes and complaints per day · what people use · system health · the recommendation engine
//            with "Adjust the weights" (the weights sheet, row 8).
//
// The visits before sign-up, the users' cities, weekly cohorts, the months, top teachers, peak hours and devices come
// from the overview's optional `analytics` (sup/sup_analytics_extra.dart); without it the closest real numbers stand
// in their place.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits, appPercent;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/plural.dart' show countText, daysText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/courses/roadmap/roadmap_api.dart' show RecStats, RoadmapApi, kRecsAdminKey;

import 'adm_kit.dart';
import 'admin_common.dart' show asDouble, asInt, asMapList, asStr, isSuperNow, t;
import 'admin_home_data.dart';
import 'admin_income_breakdown.dart' show showIncomeBreakdown;
import 'admin_recs_page.dart' show showRecsWeightsSheet;
import 'admin_finance_page.dart' show AdminFinancePage;
import 'sup/sup_analytics_extra.dart';
import 'sup/sup_home_body.dart' show supCurrency, supDelta, supMoney;
import 'sup/sup_kit.dart';
import 'sup/sup_parts_a.dart';

class AdminAnalyticsPage extends StatefulWidget {
  const AdminAnalyticsPage({super.key, required this.data, this.pendingPayouts = 0, this.recsApi = const RoadmapApi()});

  final AdminHomeData data;
  final int pendingPayouts;
  final RoadmapApi recsApi;

  /// The periods the overview's 30 days allow.
  static const windows = [7, 14, 30];

  @override
  State<AdminAnalyticsPage> createState() => _AdminAnalyticsPageState();
}

class _AdminAnalyticsPageState extends State<AdminAnalyticsPage> {
  int _tab = 0;
  int _window = 2;

  /// The income breakdown (null while loading or when it failed: its cards step aside).
  Map<String, dynamic>? _breakdown;
  bool _breakdownDone = false;

  RecStats? _recs;
  bool _recsAsked = false;

  AdminHomeData get d => widget.data;
  SupAnalyticsExtra get _x => SupAnalyticsExtra(d.analytics);

  int get _days => AdminAnalyticsPage.windows[_window];

  bool get _recsAllowed => !AppConfig.disableList.contains(kRecsAdminKey) && isSuperNow(context);

  @override
  void initState() {
    super.initState();
    _loadBreakdown();
  }

  Future<void> _loadBreakdown() async {
    try {
      final r = await ApiClient().get('/api/v1/admin/overview/income-breakdown');
      if (mounted && r is Map) setState(() => _breakdown = Map<String, dynamic>.from(r));
    } catch (_) {
      // the cards built on it step aside; the sheet behind "Income breakdown" shows the error with a retry
    } finally {
      if (mounted) setState(() => _breakdownDone = true);
    }
  }

  Future<void> _loadRecs() async {
    if (_recsAsked || !_recsAllowed) return;
    setState(() => _recsAsked = true);
    try {
      final s = await widget.recsApi.stats(days: 30);
      if (mounted) setState(() => _recs = s);
    } catch (_) {
      // the engine card steps aside
    }
  }

  void _onTab(int i) {
    setState(() => _tab = i);
    if (i == 2) _loadRecs();
  }

  Future<void> _openWeights() async {
    final s = _recs;
    if (s == null) return;
    final w = await showRecsWeightsSheet(context, api: widget.recsApi, stats: s);
    if (w != null && mounted) {
      setState(() => _recs = RecStats(
            days: s.days,
            students: s.students,
            total: s.total,
            byReason: s.byReason,
            weights: w,
            defaults: s.defaults,
            countsAt: s.countsAt,
          ));
    }
  }

  /// The change of [pick] over the period against the same number of days before it (null without both halves).
  String? _delta(num Function(AdminDayPoint p) pick) {
    final all = d.series;
    double? v;
    if (all.length < _days * 2) {
      // a 30-day window has no period before it in the overview: halves of the window
      v = halfDelta([for (final p in d.recent(_days)) pick(p).toDouble()]);
    } else {
      final now = all.sublist(all.length - _days).fold<double>(0, (s, p) => s + pick(p));
      final before = all.sublist(all.length - _days * 2, all.length - _days).fold<double>(0, (s, p) => s + pick(p));
      if (before > 0) v = (now - before) / before * 100;
    }
    return supDelta(v);
  }

  void _export() {
    final rows = d.recent(_days);
    final cur = d.mainCurrency;
    showAppExportSheet(
      context,
      bilingualExport(() => AppTableExport(
            id: 'admin_analytics',
            title: 'a1_analytics_kicker'.tr,
            subtitle: daysText(_days),
            columns: [
              AppExportColumn('date', 'a1_col_day'.tr, type: AppColType.date),
              AppExportColumn('signups', 'admin_home_signups'.tr, type: AppColType.integer, total: AppTotal.sum),
              AppExportColumn('enrollments', 'admin_home_enrollments'.tr, type: AppColType.integer, total: AppTotal.sum),
              AppExportColumn('live', 'admin_home_live_sessions_30d'.tr, type: AppColType.integer, total: AppTotal.sum),
              AppExportColumn('complaints', 'admin_home_complaints_30d'.tr, type: AppColType.integer, total: AppTotal.sum),
              if (cur != null)
                AppExportColumn('revenue', 'admin_home_revenue_30d'.tr, type: AppColType.money, currency: cur, total: AppTotal.sum),
            ],
            rows: [
              for (final p in rows)
                {
                  'date': p.date,
                  'signups': p.signups,
                  'enrollments': p.enrollments,
                  'live': p.liveSessions,
                  'complaints': p.complaints,
                  if (cur != null) 'revenue': p.revenue[cur] ?? 0,
                },
            ],
          )),
    );
  }

  /// The breakdown's row of the main currency.
  Map<String, dynamic>? get _curRow {
    final b = _breakdown;
    if (b == null) return null;
    final rows = asMapList(b['currencies']);
    if (rows.isEmpty) return null;
    final cur = d.mainCurrency;
    return rows.firstWhere((r) => asStr(r['currency']) == cur, orElse: () => rows.first);
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final recent = d.recent(_days);
    int sum(int Function(AdminDayPoint p) f) => recent.fold(0, (s, p) => s + f(p));
    final cur = d.mainCurrency;
    final revenue = cur == null ? 0.0 : recent.fold<double>(0, (s, p) => s + (p.revenue[cur] ?? 0));
    final period = AppTabs(
      hug: true,
      items: [for (final n in AdminAnalyticsPage.windows) AppTabItem(daysText(n))],
      index: _window,
      onChanged: (i) => setState(() => _window = i),
    );
    final export = d.hasSeries ? AppButton.onHero(label: 'a1_export_report'.tr, glyph: 'download', expand: !wide, onPressed: _export) : null;
    return SupPage(
      role: admRole(context),
      title: 'a1_analytics'.tr,
      kicker: 'a1_analytics_kicker'.tr,
      headline: 'a1_analytics_head'.tr,
      line: 'a1_analytics_line'.tr.replaceAll('{n}', daysText(_days)),
      // the reference: the period and the export at the title row's end on a wide screen; on a phone the period
      // fills a row and the export the next one
      actions: wide
          ? [period, ?export]
          : [
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Align(alignment: AlignmentDirectional.centerStart, child: period),
                if (export != null) ...[AppSpace.gapSm, export],
              ]),
            ],
      stats: _x.stats ?? [
        AppHeroStat(value: supMoney(sum((p) => p.signups)), label: 'admin_home_signups'.tr, delta: _delta((p) => p.signups)),
        AppHeroStat(value: supMoney(sum((p) => p.enrollments)), label: 'admin_home_enrollments'.tr, delta: _delta((p) => p.enrollments)),
        AppHeroStat(
            value: supMoney(sum((p) => p.liveSessions)), label: 'a2a_live_classes'.tr, delta: _delta((p) => p.liveSessions)),
        if (cur != null)
          AppHeroStat(value: supMoney(revenue.round(), cur), label: 'a2a_revenue'.tr, delta: _delta((p) => p.revenue[cur] ?? 0)),
      ],
      tabs: [supTab('a1_tab_growth'.tr), supTab('a1_tab_money'.tr), supTab('a1_tab_usage'.tr)],
      tab: _tab,
      onTab: _onTab,
      body: !d.hasSeries
          ? ListView(padding: SupPage.bodyPadding(context), children: [
              AppEmpty(icon: Icons.insights_rounded, title: 'admin_home_no_activity'.tr, message: 'admin_home_no_activity_hint'.tr),
            ])
          : SupTabStack(index: _tab, children: [
              _list(context, _growth(context, recent)),
              _list(context, _money(context, recent)),
              _list(context, _usage(context, recent)),
            ]),
    );
  }

  Widget _list(BuildContext context, List<Widget> children) => ListView(
        padding: SupPage.bodyPadding(context),
        children: [for (var i = 0; i < children.length; i++) ...[if (i > 0) AppSpace.gapMd, children[i]]],
      );

  String _pct(double v) => appPercent(v, decimals: v < 10 && v > 0 ? 1 : 0);

  // ── Growth ────────────────────────────────────────────────────────────────

  List<Widget> _growth(BuildContext context, List<AdminDayPoint> recent) {
    final kit = context.colors.kit;
    final steps = _x.funnel ?? <(String, int)>[
      ('a2a_f_signed_up'.tr, d.students),
      ('a2a_f_active'.tr, d.activeStudents),
      if (d.activeSubscriptions > 0) ('a2a_f_subscribed'.tr, d.activeSubscriptions),
    ];
    final first = steps.first.$2;
    final funnel = SupCardLike(
      title: _x.funnel == null ? 'a2a_funnel'.tr : t('رحلة المستخدم من الزيارة للدفع', 'From a visit to a payment'),
      subtitle: _x.funnel == null ? 'a2a_all_time'.tr : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < steps.length; i++) ...[
          if (i > 0) AppSpace.gapSm,
          SupFunnelRow(
            label: steps[i].$1,
            value: supMoney(steps[i].$2),
            // visits dwarf every later step: their bars go by magnitude, so the steps still compare
            share: first <= 0 ? 0 : _x.funnel == null ? steps[i].$2 / first : math.log(steps[i].$2 + 1) / math.log(first + 1),
            note: i == 0 || steps[i - 1].$2 <= 0
                ? null
                : (i != 1 ? 'a2a_of_prev'.tr : _x.funnel == null ? 'a2a_of_signed_up'.tr : t('{p} من الزوار', '{p} of visitors')).replaceAll('{p}', _pct(steps[i].$2 / steps[i - 1].$2 * 100)),
          ),
        ],
      ]),
    );
    final roles = <(String, int)>[
      ('a2h_role_students'.tr, d.students),
      ('a2h_role_teachers'.tr, d.teachers),
      if (d.admins > 0) ('a2h_role_admins'.tr, d.admins),
    ];
    final maxRole = roles.fold<int>(0, (m, r) => r.$2 > m ? r.$2 : m);
    final byRole = SupCardLike(
      title: 'a2h_users_by_role'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < roles.length; i++) ...[
          if (i > 0) AppSpace.gapMd,
          SupShareRow(label: roles[i].$1, value: supMoney(roles[i].$2), share: maxRole <= 0 ? 0 : roles[i].$2 / maxRole),
        ],
      ]),
    );
    final daily = SupCardLike(
      title: 'a2a_new_per_day'.tr,
      subtitle: daysText(recent.length),
      child: d.hasActivity
          ? AppBarChart(
              title: 'a2a_new_per_day'.tr,
              labels: [for (final p in recent) appDigits(p.dayLabel)],
              series: [
                AppChartSeries('admin_home_signups'.tr, [for (final p in recent) p.signups.toDouble()], color: supSet(context).mark),
                AppChartSeries('admin_home_enrollments'.tr, [for (final p in recent) p.enrollments.toDouble()], color: kit.accent(AppAccent.sky).color),
              ],
            )
          : AppEmpty(icon: Icons.insights_rounded, title: 'admin_home_no_activity'.tr),
    );
    final now = SupCardLike(
      title: 'a2a_platform_now'.tr,
      child: SupFigureGrid(per: 2, min: 0, children: [
        SupLightStat(
            value: supMoney(d.publishedCourses),
            caption: 'a2h_published_courses'.tr,
            note: 'a2a_of_courses'.tr.replaceAll('{n}', supMoney(d.courses))),
        SupLightStat(value: supMoney(d.activeEnrollments), caption: 'a2a_active_enrollments'.tr),
        SupLightStat(value: supMoney(d.activeSubscriptions), caption: 'admin_active_subscribers'.tr),
        SupLightStat(value: supMoney(d.activeStudents), caption: 'a2h_active_students'.tr),
      ]),
    );
    final cities = _x.cities(context), months = _x.newMonthly(context), cohorts = _x.cohorts(context);
    return [
      SupPair(a: funnel, b: cities ?? byRole, flexA: 16, flexB: 10, level: true),
      if (months != null || cohorts != null) SupPair(a: months ?? cohorts!, b: months == null ? null : cohorts),
      SupPair(a: daily, b: now),
      if (cities != null) byRole,
      ?_topCourses(context),
    ];
  }

  Widget? _topCourses(BuildContext context) {
    if (!_breakdownDone) return const AppListSkeleton(items: 3, withAvatar: false);
    final b = _breakdown;
    if (b == null) return null;
    final cur = asStr(_curRow?['currency']);
    final rows = [for (final r in asMapList(b['top_courses'])) if (cur.isEmpty || asStr(r['currency']) == cur) r].take(5).toList();
    if (rows.isEmpty) return null;
    final c = context.colors;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final head = AppType.meta(context).copyWith(fontWeight: FontWeight.w700);
    Widget money(Map<String, dynamic> r) => Text.rich(
          TextSpan(children: [
            TextSpan(
                text: supMoney(asDouble(r['collected']).round()),
                style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
            TextSpan(text: ' ${supCurrency(asStr(r['currency']))}', style: AppType.meta(context)),
          ]),
          maxLines: 1,
        );
    return SupCardLike(
      title: 'a2a_top_courses'.tr,
      trailing: AppButton.ghost(label: 'a1_income_breakdown'.tr, size: AppButtonSize.sm, onPressed: () => showIncomeBreakdown(context)),
      child: wide
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
                child: Row(children: [
                  Expanded(flex: 24, child: Text('a2a_col_course'.tr, style: head)),
                  Expanded(flex: 10, child: Text('admin_inc_payments'.tr, style: head)),
                  Expanded(flex: 14, child: Text('a2a_col_income_all'.tr, style: head)),
                ]),
              ),
              for (final r in rows)
                DecoratedBox(
                  decoration: BoxDecoration(border: Border(top: BorderSide(color: c.divider, width: AppBorder.hairline))),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.sm),
                    child: Row(children: [
                      Expanded(
                          flex: 24,
                          child: Text(asStr(r['name']),
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: c.textDark))),
                      Expanded(flex: 10, child: Text(supMoney(asInt(r['count'])), style: AppType.body(context))),
                      Expanded(flex: 14, child: Align(alignment: AlignmentDirectional.centerStart, child: money(r))),
                    ]),
                  ),
                ),
            ])
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < rows.length; i++)
                DecoratedBox(
                  decoration: BoxDecoration(
                      border: i == 0 ? null : Border(top: BorderSide(color: c.divider, width: AppBorder.hairline))),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(asStr(rows[i]['name']),
                              maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: c.textDark)),
                          Text(
                              countText(asInt(rows[i]['count']),
                                  ar1: 'دفعة واحدة', ar2: 'دفعتان', arFew: '{n} دفعات', arMany: '{n} دفعة', en1: '1 payment', en: '{n} payments'),
                              style: AppType.meta(context)),
                        ]),
                      ),
                      AppSpace.gapSm,
                      money(rows[i]),
                    ]),
                  ),
                ),
            ]),
    );
  }

  // ── Money ─────────────────────────────────────────────────────────────────

  List<Widget> _money(BuildContext context, List<AdminDayPoint> recent) {
    final byCurrency = <String, double>{};
    for (final p in recent) {
      p.revenue.forEach((k, v) => byCurrency[k] = (byCurrency[k] ?? 0) + v);
    }
    final cur = d.mainCurrency;
    final row = _curRow;
    Widget? figures;
    if (row != null) {
      final rc = asStr(row['currency']);
      final collected = asDouble(row['collected']);
      final count = asInt(row['count']);
      final refunded = asDouble(row['refunded']);
      final teachers = asDouble(row['teacher_net']);
      final gateway = asDouble(row['gateway_fee']);
      String share(double v) => collected <= 0 ? '' : 'a2a_of_income'.tr.replaceAll('{p}', _pct(v / collected * 100));
      figures = SupFigureGrid(children: [
        SupLightStat(label: 'a2a_avg_payment'.tr, value: supMoney(count == 0 ? 0 : (collected / count).round(), rc)),
        SupLightStat(
            label: 'a2a_refund_rate'.tr,
            value: _pct(collected + refunded <= 0 ? 0 : refunded / (collected + refunded) * 100),
            note: supMoney(refunded.round(), rc)),
        SupLightStat(label: 'a2a_paid_teachers'.tr, value: supMoney(teachers.round(), rc), note: share(teachers)),
        SupLightStat(label: 'admin_inc_gateway_fee'.tr, value: supMoney(gateway.round(), rc), note: share(gateway)),
      ]);
    } else if (!_breakdownDone) {
      figures = const AppListSkeleton(items: 1, withAvatar: false);
    }
    final chart = SupCardLike(
      title: 'a1_revenue_per_day'.tr,
      subtitle: daysText(recent.length),
      trailing: cur == null ? null : SupCurrencyTag(cur),
      child: cur == null || byCurrency.isEmpty
          ? AppEmpty(icon: Icons.payments_outlined, title: 'admin_home_no_revenue'.tr)
          : AppBarChart(
              title: 'a1_revenue_per_day'.tr,
              labels: [for (final p in recent) appDigits(p.dayLabel)],
              series: [
                AppChartSeries('admin_home_revenue_30d'.tr, [for (final p in recent) p.revenue[cur] ?? 0], color: supSet(context).mark),
              ],
            ),
    );
    Widget? methods;
    if (row != null) {
      final rc = asStr(row['currency']);
      final ms = [for (final m in asMapList(_breakdown!['by_method'])) if (asStr(m['currency']) == rc) m]
        ..sort((a, b) => asDouble(b['collected']).compareTo(asDouble(a['collected'])));
      final total = ms.fold<double>(0, (s, m) => s + asDouble(m['collected']));
      methods = SupCardLike(
        title: 'a2a_by_method'.tr,
        trailing: AppButton.ghost(label: 'a1_income_breakdown'.tr, size: AppButtonSize.sm, onPressed: () => showIncomeBreakdown(context)),
        child: ms.isEmpty
            ? Text('admin_home_no_revenue'.tr, style: AppType.meta(context))
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var i = 0; i < ms.length; i++) ...[
                  if (i > 0) AppSpace.gapMd,
                  SupShareRow(
                    stacked: true,
                    label: _methodLabel(asStr(ms[i]['method'])),
                    value:
                        '${supMoney(asDouble(ms[i]['collected']).round(), rc)} · ${_pct(total <= 0 ? 0 : asDouble(ms[i]['collected']) / total * 100)}',
                    share: total <= 0 ? 0 : asDouble(ms[i]['collected']) / total,
                  ),
                ],
              ]),
      );
    }
    final net = _x.netMonthly(context, cur);
    final teachers = _x.teachers(context, onLedger: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AdminFinancePage())));
    return [
      ?figures,
      if (net != null || teachers != null) SupPair(a: net ?? teachers!, b: net == null ? null : teachers, flexA: 16, flexB: 10),
      SupPair(a: chart, b: methods, flexA: 16, flexB: 10),
      if (byCurrency.length > 1)
        SupCardLike(
          title: 'admin_home_revenue_by_currency'.tr,
          child: AppDonut(
            title: 'admin_home_revenue_by_currency'.tr,
            parts: [for (final e in byCurrency.entries) AppChartPart(e.key, e.value)],
          ),
        ),
    ];
  }

  static String _methodLabel(String m) => switch (m) {
        'instapay' => 'transfer_instapay_title'.tr,
        'bank_transfer' => 'transfer_bank_title'.tr,
        'card' => 'a2a_m_card'.tr,
        'wallet' => 'a2a_m_wallet'.tr,
        'points' => 'a2a_m_points'.tr,
        'manual' => 'a2a_m_manual'.tr,
        'unknown' => 'a2a_m_other'.tr,
        _ => m,
      };

  // ── Usage ─────────────────────────────────────────────────────────────────

  List<Widget> _usage(BuildContext context, List<AdminDayPoint> recent) {
    final c = context.colors;
    final kit = c.kit;
    int sum(int Function(AdminDayPoint p) f) => recent.fold(0, (s, p) => s + f(p));
    final live = sum((p) => p.liveSessions), enr = sum((p) => p.enrollments), sig = sum((p) => p.signups);
    final cmp = sum((p) => p.complaints);
    final uses = <(String, String, int)>[
      ('a2a_live_classes'.tr, countText(live, ar1: 'حصة واحدة', ar2: 'حصتان', arFew: '{n} حصص', arMany: '{n} حصة', en1: '1 class', en: '{n} classes'), live),
      (
        'admin_home_enrollments'.tr,
        countText(enr, ar1: 'التحاق واحد', ar2: 'التحاقان', arFew: '{n} التحاقات', arMany: '{n} التحاق', en1: '1 enrollment', en: '{n} enrollments'),
        enr
      ),
      ('admin_home_signups'.tr, countText(sig, ar1: 'تسجيل واحد', ar2: 'تسجيلان', arFew: '{n} تسجيلات', arMany: '{n} تسجيل', en1: '1 sign-up', en: '{n} sign-ups'), sig),
      ('a2a_complaints'.tr, countText(cmp, ar1: 'شكوى واحدة', ar2: 'شكويان', arFew: '{n} شكاوى', arMany: '{n} شكوى', en1: '1 complaint', en: '{n} complaints'), cmp),
    ];
    final maxUse = uses.fold<int>(0, (m, u) => u.$3 > m ? u.$3 : m);
    final using = SupCardLike(
      title: 'a2a_what_used'.tr,
      subtitle: daysText(recent.length),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < uses.length; i++) ...[
          if (i > 0) AppSpace.gapMd,
          SupShareRow(stacked: true, label: uses[i].$1, value: uses[i].$2, share: maxUse <= 0 ? 0 : uses[i].$3 / maxUse),
        ],
      ]),
    );
    Widget health(IconData icon, KitTone tone, String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
          child: Row(children: [
            SupGlyph(icon, tone),
            AppSpace.gapSm,
            Expanded(
                child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: c.textDark))),
            AppSpace.gapSm,
            Text(value, style: AppType.figure(context).copyWith(color: c.textDark)),
          ]),
        );
    final healthCard = SupCardLike(
      title: 'a2a_system_health'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (d.hasRealtime)
          health(Icons.bolt_rounded, kit.ok, 'admin_home_events_24h'.tr, d.eventsLast24h == null ? '—' : supMoney(d.eventsLast24h!)),
        if (d.hasAlerts)
          health(Icons.warning_amber_rounded, d.jobsFailed24h > 0 ? kit.live : kit.ok, 'admin_home_jobs_failed'.tr, supMoney(d.jobsFailed24h)),
        health(Icons.videocam_rounded, kit.accent(AppAccent.sky), 'admin_home_live_sessions_30d'.tr, supMoney(d.liveSessions30)),
        health(Icons.chat_bubble_outline_rounded, kit.warn, 'admin_home_complaints_30d'.tr, supMoney(d.complaints30)),
      ]),
    );
    final perDay = SupCardLike(
      title: 'a2a_live_per_day'.tr,
      subtitle: daysText(recent.length),
      child: AppBarChart(
        title: 'a2a_live_per_day'.tr,
        labels: [for (final p in recent) appDigits(p.dayLabel)],
        series: [
          AppChartSeries('a2a_live_classes'.tr, [for (final p in recent) p.liveSessions.toDouble()], color: supSet(context).mark),
          AppChartSeries('a2a_complaints'.tr, [for (final p in recent) p.complaints.toDouble()], color: kit.live.color),
        ],
      ),
    );
    final devices = _x.devices(context), used = _x.features(context);
    return [
      ?_x.hours(context),
      if (used != null || devices != null) SupPair(a: used ?? devices!, b: used == null ? null : devices, flexA: 16, flexB: 10),
      perDay,
      SupPair(a: used == null ? using : healthCard, b: used == null ? healthCard : null, flexA: 16, flexB: 10),
      ?_recsCard(context),
    ];
  }

  Widget? _recsCard(BuildContext context) {
    if (!_recsAllowed) return null;
    final s = _recs;
    if (s == null) return _recsAsked ? const AppListSkeleton(items: 1, withAvatar: false) : null;
    final tot = s.total;
    String rate(int n) => _pct(tot.shown == 0 ? 0 : n / tot.shown * 100);
    return SupCardLike(
      title: 'a2a_recs_engine'.tr,
      subtitle: daysText(s.days),
      trailing: AppButton.secondary(label: 'a2a_adjust_weights'.tr, icon: Icons.tune_rounded, onPressed: _openWeights),
      child: SupFigureGrid(children: [
        SupLightStat(value: supMoney(s.students), caption: 'a2a_recs_reached'.tr),
        SupLightStat(value: rate(tot.opened), caption: 'a2a_recs_opened'.tr),
        SupLightStat(value: supMoney(tot.enrolled), caption: 'a2a_recs_enrolled'.tr),
        SupLightStat(value: rate(tot.enrolled), caption: 'a2a_recs_conversion'.tr),
      ]),
    );
  }
}
