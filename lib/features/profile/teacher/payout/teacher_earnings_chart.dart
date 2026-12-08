// lib/features/profile/teacher/payout/teacher_earnings_chart.dart — "Your net earnings" (Tea2Money.dc.html?screen=earn).
//
// The card under the balance: a 6 months / year switch in its head, one rounded bar per month with its compact value
// above it and the month under it, then a dashed rule and the current month split by course (name, a track with the
// share, the amount). The months come from the teacher's earning rows (GET /api/v1/teacher/earnings), grouped here
// by the viewer's month (AppTime); refunded rows do not count.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asDouble, asInt, asStr, money, trp;

/// One month of net earnings and its split by course (`course id or 0` → (name, amount)).
class EarningsMonth {
  EarningsMonth(this.month);

  /// The first day of the month (wall time).
  final DateTime month;
  double total = 0;
  final Map<int, (String, double)> byCourse = {};
}

/// The last [count] months up to [now]'s month, oldest first, from the earning rows.
List<EarningsMonth> earningsByMonth(List<Map<String, dynamic>> rows, {required int count, required DateTime now}) {
  final months = [for (var i = count - 1; i >= 0; i--) EarningsMonth(DateTime(now.year, now.month - i))];
  for (final r in rows) {
    if (asStr(r['status']) == 'refunded') continue;
    final raw = asStr(r['earned_at']);
    final at = DateTime.tryParse(raw.isEmpty || raw.endsWith('Z') || raw.contains('+') ? raw : '${raw}Z');
    if (at == null) continue;
    final wall = AppTime.toZone(at.toUtc());
    final i = months.indexWhere((m) => m.month.year == wall.year && m.month.month == wall.month);
    if (i < 0) continue;
    final net = asDouble(r['net_amount']);
    final m = months[i]..total += net;
    final id = asInt(r['course_id']);
    final name = id == 0 ? '' : asStr(r['course_name']);
    final prev = m.byCourse[id];
    m.byCourse[id] = (prev == null || prev.$1.isEmpty ? name : prev.$1, (prev?.$2 ?? 0) + net);
  }
  return months;
}

/// The month's name in the app language ("نوفمبر", "November").
String earningsMonthName(DateTime month) => AppTime.wall(month, pattern: 'MMMM');

/// The compact figure above a bar: "7.6 ألف" in Arabic, "7.6K" in English.
String earningsCompact(double v) {
  if (AppConfig.lang != 'ar' || v.abs() < 1000) return appCompactNumber(v);
  String k(double x) => appNumber(x, decimals: x.abs() >= 10 || (x * 10).round() % 10 == 0 ? 0 : 1);
  return v.abs() >= 1e6 ? '${k(v / 1e6)} مليون' : '${k(v / 1000)} ألف';
}

class TeacherEarningsCard extends StatefulWidget {
  const TeacherEarningsCard({super.key, required this.rows, this.now});

  final List<Map<String, dynamic>> rows;

  /// For tests; default the clock.
  final DateTime? now;

  @override
  State<TeacherEarningsCard> createState() => _TeacherEarningsCardState();
}

class _TeacherEarningsCardState extends State<TeacherEarningsCard> {
  int _range = 0; // 0: six months · 1: a year

  @override
  Widget build(BuildContext context) {
    final now = widget.now ?? AppTime.toZone(DateTime.now().toUtc());
    final months = earningsByMonth(widget.rows, count: _range == 0 ? 6 : 12, now: now);
    final latest = months.lastWhere((m) => m.total > 0, orElse: () => months.last);
    final empty = months.every((m) => m.total <= 0);
    return AppCard(
      key: const ValueKey('teacher_payouts.earnings'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // the title and the period switch on one line while they fit (the switch at the end), stacked on a narrow phone
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpace.sm,
          runSpacing: AppSpace.xs,
          children: [
            Semantics(header: true, child: Text('t2_earn_title'.tr, style: AppType.section(context))),
            AppTabs(
              hug: true,
              items: [AppTabItem('t2_earn_6m'.tr), AppTabItem('t2_earn_year'.tr)],
              index: _range,
              onChanged: (v) => setState(() => _range = v),
            ),
          ],
        ),
        if (empty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
            child: Text('t2_earn_empty'.tr, style: AppType.body(context)),
          )
        else ...[
          const SizedBox(height: AppSpace.md),
          _Bars(months: months),
          const SizedBox(height: AppSpace.md),
          const _DashRule(),
          const SizedBox(height: AppSpace.md),
          Text(
            trp('t2_earn_by_course', {'month': earningsMonthName(latest.month)}),
            style: AppType.tileTitle(context),
          ),
          const SizedBox(height: AppSpace.sm),
          _CourseSplit(month: latest),
        ],
      ]),
    );
  }
}

/// One bar per month, the value over it and the month under it.
class _Bars extends StatelessWidget {
  const _Bars({required this.months});

  final List<EarningsMonth> months;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final top = months.fold<double>(0, (a, m) => m.total > a ? m.total : a);
    const full = AppSpace.xxxl * 2;
    final dense = months.length > 6;
    final label = AppType.overline(context).copyWith(color: c.textDark);
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (var i = 0; i < months.length; i++) ...[
        if (i > 0) SizedBox(width: dense ? AppSpace.xxs : AppSpace.sm),
        Expanded(
          child: Semantics(
            label: '${earningsMonthName(months[i].month)}: ${money(months[i].total)}',
            excludeSemantics: true,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (months[i].total > 0)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(earningsCompact(months[i].total), maxLines: 1, style: label),
                ),
              const SizedBox(height: AppSpace.xs),
              Container(
                constraints: const BoxConstraints(maxWidth: AppSpace.xl + AppSpace.xs),
                height: top <= 0 ? AppSpace.xxs : (months[i].total / top * full).clamp(AppSpace.xxs, full),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(dense ? AppRadius.chip : AppRadius.glyph),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: months[i].total > 0 ? [Color.lerp(set.a, c.cardBg, .15)!, set.a] : [c.kit.track, c.kit.track],
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.xs),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(earningsMonthName(months[i].month), maxLines: 1, style: AppType.meta(context)),
              ),
            ]),
          ),
        ),
      ],
    ]);
  }
}

/// The month split by course: the name, a track with its share, the amount.
class _CourseSplit extends StatelessWidget {
  const _CourseSplit({required this.month});

  final EarningsMonth month;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final parts = month.byCourse.entries.toList()..sort((a, b) => b.value.$2.compareTo(a.value.$2));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final e in parts)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
          child: Row(children: [
            Expanded(
              flex: 4,
              child: Text(
                e.key == 0 ? 't2_earn_other'.tr : (e.value.$1.isEmpty ? '#${e.key}' : e.value.$1),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.body(context).copyWith(color: c.textDark),
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              flex: 3,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: Stack(children: [
                  Container(height: AppSpace.xs, color: c.kit.track),
                  FractionallySizedBox(
                    alignment: AlignmentDirectional.centerEnd,
                    widthFactor: month.total <= 0 ? 0 : (e.value.$2 / month.total).clamp(0.04, 1.0),
                    child: Container(
                      height: AppSpace.xs,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        gradient: LinearGradient(colors: [set.a, Color.lerp(set.a, c.cardBg, .25)!]),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              flex: 2,
              child: Text(
                appDigits(money(e.value.$2)),
                maxLines: 1,
                textAlign: TextAlign.end,
                overflow: TextOverflow.ellipsis,
                style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700),
              ),
            ),
          ]),
        ),
    ]);
  }
}

/// The dashed hairline between the bars and the split.
class _DashRule extends StatelessWidget {
  const _DashRule();

  @override
  Widget build(BuildContext context) => SizedBox(
        height: AppBorder.hairline,
        width: double.infinity,
        child: CustomPaint(painter: _DashPainter(context.colors.kit.line)),
      );
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = AppBorder.hairline;
    for (var x = 0.0; x < size.width; x += AppSpace.xs) {
      canvas.drawLine(Offset(x, 0), Offset((x + AppSpace.xxs).clamp(0, size.width), 0), p);
    }
  }

  @override
  bool shouldRepaint(_DashPainter o) => o.color != color;
}
