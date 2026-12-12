// lib/features/admin/sup/sup_analytics_extra.dart
//
// The analytics cards that need numbers the overview does not carry today (the reference's SupHome analytics): the
// users' cities, who stays after signing up (weekly cohorts), the months, the top teachers, the peak hours, the
// devices and what people use. They read the overview's OPTIONAL `analytics` object; a card without its list is not
// built, so an older server shows the page's own cards only.
//
//   cities    [{name, count}]                      cohorts   [{from, weeks: [100, 71, …]}] (percent)
//   monthly   [{month: "2026-06", students, parents, net: {EGP: 1200}}]
//   teachers  [{id, name, image, currency, amount}]
//   hours     [24 counts, platform time]           devices   [{platform, count}]
//   features  [{key, count, share}]                funnel    [{key, count}]        stats [{key, value, change}]
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/shell_pins.dart' show shellInkOn;

import '../admin_common.dart' show asDouble, asInt, asMap, asMapList, asStr, asStrOrNull, t;
import 'sup_home_body.dart' show supCurrency, supDelta, supMoney;
import '../adm_kit.dart' show SupCardLike;
import 'sup_parts_a.dart';
import 'sup_parts_d.dart' show SupDashedLine;

/// The corner of a small filled cell or tag.
const double _cell = AppRadius.chip / 2;

class SupAnalyticsExtra {
  const SupAnalyticsExtra(this.json);

  final Map<String, dynamic> json;

  List<Map<String, dynamic>> _list(String k) => asMapList(json[k]);

  static String _month(String m) {
    final d = DateTime.tryParse('$m-01');
    return d == null ? m : AppTime.wall(d, pattern: 'MMMM');
  }

  /// The hero's four figures (null: the page's own).
  List<AppHeroStat>? get stats {
    final rows = _list('stats');
    if (rows.isEmpty) return null;
    return [
      for (final r in rows.take(4))
        AppHeroStat(
          value: asStr(r['key']) == 'retention_4w' ? appPercent(asDouble(r['value']).round()) : supMoney(asDouble(r['value']).round()),
          label: switch (asStr(r['key'])) {
            'active_monthly' => t('مستخدم نشط شهريًا', 'Active users a month'),
            'retention_4w' => t('يكملون بعد ٤ أسابيع', 'Still here after 4 weeks'),
            'live_hours' => t('ساعة بث مباشر', 'Hours of live classes'),
            'first_payments' => t('أول دفعة', 'First payments'),
            final k => k,
          },
          delta: r['change'] == null ? null : supDelta(asDouble(r['change'])),
        ),
    ];
  }

  /// The funnel's steps from the first visit to the first payment (null: the page's own).
  List<(String, int)>? get funnel {
    final rows = _list('funnel');
    if (rows.length < 2) return null;
    return [
      for (final r in rows)
        (
          switch (asStr(r['key'])) {
            'visited' => t('زاروا الموقع', 'Visited the site'),
            'signed_up' => t('سجّلوا حسابًا', 'Signed up'),
            'profile_done' => t('أكملوا ملفهم الدراسي', 'Completed their study profile'),
            'enrolled' => t('التحقوا بدورة', 'Joined a course'),
            'first_paid' => t('دفعوا أول مرة', 'Paid for the first time'),
            final k => k,
          },
          asInt(r['count'])
        ),
    ];
  }

  Widget? cities(BuildContext context) {
    final rows = _list('cities').take(6).toList();
    if (rows.isEmpty) return null;
    final max = rows.fold<int>(0, (m, r) => asInt(r['count']) > m ? asInt(r['count']) : m);
    return SupCardLike(
      title: t('من أين المستخدمون', 'Where the users are'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) AppSpace.gapMd,
          SupShareRow(label: asStr(rows[i]['name']), value: supMoney(asInt(rows[i]['count'])), share: max <= 0 ? 0 : asInt(rows[i]['count']) / max),
        ],
      ]),
    );
  }

  Widget? newMonthly(BuildContext context) {
    final rows = _list('monthly');
    if (rows.length < 2) return null;
    final title = t('المسجلون الجدد شهريًا', 'New sign-ups by month');
    // a count the server leaves out is 1 to 9 people, not 0: no bar (NaN), never a zero
    double count(Object? v) => v == null ? double.nan : asDouble(v);
    return SupCardLike(
      title: title,
      child: AppBarChart(
        title: title,
        labels: [for (final r in rows) _month(asStr(r['month']))],
        series: [
          AppChartSeries(t('طلاب جدد', 'New students'), [for (final r in rows) count(r['students'])], color: supSet(context).mark),
          AppChartSeries(t('أولياء أمور جدد', 'New parents'), [for (final r in rows) count(r['parents'])],
              color: context.colors.kit.accent(AppAccent.sky).color),
        ],
      ),
    );
  }

  /// Each week's sign-ups and how many of them came back, week after week.
  Widget? cohorts(BuildContext context) {
    final rows = _list('cohorts').take(6).toList();
    if (rows.isEmpty) return null;
    final c = context.colors;
    final mark = supSet(context).mark;
    List<Object?> weeks(Map<String, dynamic> r) => r['weeks'] is List ? r['weeks'] as List : const [];
    final n = rows.fold<int>(0, (m, r) => weeks(r).length > m ? weeks(r).length : m);
    final head = AppType.meta(context).copyWith(fontWeight: FontWeight.w600);
    Widget cell(Widget child, {Color? fill}) => Padding(
          padding: const EdgeInsets.all(AppSpace.hair),
          child: Container(
            height: AppSpace.xl,
            alignment: Alignment.center,
            decoration: fill == null ? null : BoxDecoration(color: fill, borderRadius: BorderRadius.circular(_cell)),
            child: FittedBox(fit: BoxFit.scaleDown, child: child),
          ),
        );
    Widget week(double? v) {
      if (v == null) return cell(const SizedBox.shrink(), fill: c.kit.well);
      final fill = Color.alphaBlend(mark.withValues(alpha: (.12 + v / 100 * .85).clamp(0, 1)), c.cardBg);
      return cell(Text(appPercent(v.round()), style: AppType.meta(context).copyWith(color: shellInkOn(fill, light: c.onHero, dark: c.textDark), fontWeight: FontWeight.w700)), fill: fill);
    }

    return SupCardLike(
      title: t('من يكمل بعد التسجيل', 'Who stays after signing up'),
      child: Table(
        columnWidths: const {0: FlexColumnWidth(1.4)},
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          TableRow(children: [
            Text(t('الدفعة', 'Group'), style: head),
            for (var i = 0; i < n; i++) cell(Text(i == 0 ? t('الأسبوع ${appNumber(0)}', 'Week 0') : appNumber(i), style: head)),
          ]),
          for (final r in rows)
            TableRow(children: [
              Text(DateTime.tryParse(asStr(r['from'])) == null ? asStr(r['from']) : AppTime.wall(DateTime.parse(asStr(r['from'])), pattern: 'd MMMM'),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark)),
              for (var i = 0; i < n; i++) week(i < weeks(r).length && weeks(r)[i] != null ? asDouble(weeks(r)[i]) : null),
            ]),
        ],
      ),
    );
  }

  Widget? netMonthly(BuildContext context, String? currency) {
    final rows = _list('monthly');
    if (rows.length < 2 || currency == null || rows.every((r) => asMap(r['net'])[currency] == null)) return null;
    final title = t('صافي دخل المنصة شهريًا', "The platform's net income by month");
    return SupCardLike(
      title: title,
      trailing: SupCurrencyTag(currency),
      child: AppBarChart(
        title: title,
        labels: [for (final r in rows) _month(asStr(r['month']))],
        series: [AppChartSeries(title, [for (final r in rows) asDouble(asMap(r['net'])[currency])], color: supSet(context).mark)],
      ),
    );
  }

  Widget? teachers(BuildContext context, {VoidCallback? onLedger}) {
    final rows = _list('teachers').take(5).toList();
    if (rows.isEmpty) return null;
    final c = context.colors;
    return SupCardLike(
      title: t('أعلى المعلمين دخلًا', 'Top teachers by income'),
      trailing: onLedger == null ? null : AppButton.ghost(label: t('الدفتر', 'Ledger'), size: AppButtonSize.sm, onPressed: onLedger),
      child: Column(children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SupDashedLine(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            child: Row(children: [
              AppAvatar(name: asStr(rows[i]['name']), url: asStrOrNull(rows[i]['image']), size: AppDashSize.ringSm),
              AppSpace.gapSm,
              Expanded(
                child: Text(asStr(rows[i]['name']),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
              ),
              AppSpace.gapSm,
              Text(supMoney(asDouble(rows[i]['amount']).round()), style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
              AppSpace.gapXs,
              SupCurrencyTag(asStr(rows[i]['currency']), dense: true),
            ]),
          ),
        ],
      ]),
    );
  }

  /// The day's 24 hours, darker the busier, and when the rush is.
  Widget? hours(BuildContext context) {
    final raw = json['hours'];
    if (raw is! List || raw.length != 24) return null;
    final v = [for (final x in raw) asDouble(x)];
    final max = v.fold<double>(0, (m, x) => x > m ? x : m);
    if (max <= 0) return null;
    final c = context.colors;
    final mark = supSet(context).mark;
    // the three-hour stretch with the most and the least use
    double three(int h) => v[h] + v[(h + 1) % 24] + v[(h + 2) % 24];
    var busy = 0, calm = 0;
    for (var h = 1; h < 24; h++) {
      if (three(h) > three(busy)) busy = h;
      if (three(h) < three(calm)) calm = h;
    }
    String at(int h) => AppTime.wall(DateTime(2000, 1, 1, h % 24), pattern: 'h a');
    return SupCardLike(
      title: t('أوقات الذروة', 'Peak hours'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ExcludeSemantics(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var h = 0; h < 24; h++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppBorder.hairline),
                  child: Column(children: [
                    Container(
                      height: AppSpace.xl + AppSpace.xs,
                      decoration: BoxDecoration(
                          color: mark.withValues(alpha: .08 + v[h] / max * .9), borderRadius: BorderRadius.circular(_cell)),
                    ),
                    const SizedBox(height: AppSpace.xxs),
                    if (h % 3 == 0) FittedBox(fit: BoxFit.scaleDown, child: Text(appNumber(h), style: AppType.meta(context))),
                  ]),
                ),
              ),
          ]),
        ),
        AppSpace.gapSm,
        Text(
            t('أكثر الأوقات ازدحامًا من ${at(busy)} إلى ${at(busy + 3)}. خطّط للصيانة والنشر من ${at(calm)} إلى ${at(calm + 3)}.',
                'Busiest from ${at(busy)} to ${at(busy + 3)}. Plan maintenance and releases from ${at(calm)} to ${at(calm + 3)}.'),
            style: AppType.label(context).copyWith(color: c.textMedium)),
      ]),
    );
  }

  Widget? devices(BuildContext context) {
    final rows = _list('devices');
    final total = rows.fold<int>(0, (s, r) => s + asInt(r['count']));
    if (total <= 0) return null;
    final c = context.colors;
    final tones = {
      'android': c.kit.ok.color,
      'ios': c.kit.deep,
      'web': supSet(context).mark,
      'desktop': c.kit.accent(AppAccent.sky).color,
    };
    String name(String k) => switch (k) {
          'android' => t('أندرويد', 'Android'),
          'ios' => t('آيفون', 'iPhone'),
          'web' => t('الويب', 'Web'),
          'desktop' => t('ويندوز وماك', 'Windows and Mac'),
          _ => k,
        };
    return SupCardLike(
      title: t('الأجهزة', 'Devices'),
      child: AppDonut(
        title: t('الأجهزة', 'Devices'),
        format: (n) => appPercent((n / total * 100).round()),
        center: Text(countText(rows.length, ar1: 'منصة واحدة', ar2: 'منصتان', arFew: '{n} منصات', arMany: '{n} منصة', en1: '1 platform', en: '{n} platforms'),
            style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
        parts: [for (final r in rows) AppChartPart(name(asStr(r['platform'])), asDouble(r['count']), color: tones[asStr(r['platform'])])],
      ),
    );
  }

  Widget? features(BuildContext context) {
    final rows = _list('features');
    if (rows.isEmpty) return null;
    (String, String) of(String k, int n) => switch (k) {
          'live' => (t('الحصص المباشرة', 'Live classes'), countText(n, ar1: 'ساعة واحدة', ar2: 'ساعتان', arFew: '{n} ساعات', arMany: '{n} ساعة', en1: '1 hour', en: '{n} hours')),
          'exams' => (t('الاختبارات', 'Exams'), countText(n, ar1: 'محاولة واحدة', ar2: 'محاولتان', arFew: '{n} محاولات', arMany: '{n} محاولة', en1: '1 try', en: '{n} tries')),
          'assistant' => (t('المساعد الذكي', 'The assistant'), countText(n, ar1: 'سؤال واحد', ar2: 'سؤالان', arFew: '{n} أسئلة', arMany: '{n} سؤالًا', en1: '1 question', en: '{n} questions')),
          'games' => (t('الألعاب التعليمية', 'Learning games'), countText(n, ar1: 'جولة واحدة', ar2: 'جولتان', arFew: '{n} جولات', arMany: '{n} جولة', en1: '1 round', en: '{n} rounds')),
          'quran' => (t('تحفيظ القرآن', 'Quran'), countText(n, ar1: 'تسميع واحد', ar2: 'تسميعان', arFew: '{n} تسميعات', arMany: '{n} تسميعًا', en1: '1 recitation', en: '{n} recitations')),
          'store' => (t('المتجر الرقمي', 'The store'), countText(n, ar1: 'طلب واحد', ar2: 'طلبان', arFew: '{n} طلبات', arMany: '{n} طلبًا', en1: '1 order', en: '{n} orders')),
          _ => (k, appNumber(n)),
        };
    // the counts are of different things, so the server says each one's share of the most used (else the counts do)
    double share(Map<String, dynamic> r) => asDouble(r['share'] ?? r['count']);
    final max = rows.fold<double>(0, (m, r) => share(r) > m ? share(r) : m);
    return SupCardLike(
      title: t('ماذا يستخدم الناس', 'What people use'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) AppSpace.gapMd,
          SupShareRow(
            stacked: true,
            label: of(asStr(rows[i]['key']), asInt(rows[i]['count'])).$1,
            value: of(asStr(rows[i]['key']), asInt(rows[i]['count'])).$2,
            share: max <= 0 ? 0 : share(rows[i]) / max,
          ),
        ],
      ]),
    );
  }
}

/// The currency of a card or a row on the warm tint.
class SupCurrencyTag extends StatelessWidget {
  const SupCurrencyTag(this.code, {super.key, this.dense = false});

  final String code;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final w = context.colors.kit.warn;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? AppSpace.xs - AppSpace.hair : AppSpace.sm, vertical: dense ? AppSpace.hair : AppSpace.xxs),
      decoration: BoxDecoration(color: w.tint, borderRadius: BorderRadius.circular(dense ? _cell : AppRadius.pill)),
      child: Text(supCurrency(code), style: AppType.meta(context).copyWith(color: w.ink, fontWeight: FontWeight.w700)),
    );
  }
}
