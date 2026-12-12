// lib/features/parent/parent_reports_page.dart
// Daily / weekly / monthly reports, redrawn for the redesign (Pa2Reports `screen=reports|child|how`, phase 4).
//   ParentReportsPage          -> the "Reports" tab: one summary card per child (the score ring, the tier, one sentence,
//                                 attendance / exams / homework with the change, two findings, Full report); the top
//                                 bar's switcher narrows it to one child
//   ParentChildReportScreen    -> one child: the hero carries the score ring, the tier, the sentence, "How is the score
//                                 made?" (a sheet: the four parts, their weights and values) and what changed; then the
//                                 findings, the teachers' marks, the figures, the trend, attendance, homework, habits,
//                                 courses and the detail lists
// The server returns the three periods of every child in ONE call (period=all), so switching between Daily / Weekly /
// Monthly is instant. Day / week boundaries are computed by the server.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'pa_child_tabs.dart' show paShortTime;
import 'pa_kit.dart';
import 'pa_report_body.dart';
import 'parent_link_providers.dart';
import 'parent_overview.dart';
import 'parent_widgets.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/kit_line_icons.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show ErrorRetry;
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppOdometer;
import '../../design/app_async.dart';

const _periods = ['daily', 'weekly', 'monthly'];

DateTime _step(DateTime d, String period, int dir) {
  switch (period) {
    case 'weekly':
      return d.add(Duration(days: 7 * dir));
    case 'monthly':
      return DateTime(d.year, d.month + dir, d.day > 28 ? 28 : d.day);
    default:
      return d.add(Duration(days: dir));
  }
}

num _n(Map m, String k) => (m[k] as num?) ?? 0;

// ═════════════════════════════════════════════════════════════════════════════
class ParentReportsPage extends StatelessWidget {
  const ParentReportsPage({super.key});

  @override
  Widget build(BuildContext context) => const _ReportsBody(studentId: null, studentName: '');
}

class ParentChildReportScreen extends StatelessWidget {
  const ParentChildReportScreen({super.key, required this.studentId, required this.studentName});

  final int studentId;
  final String studentName;

  @override
  Widget build(BuildContext context) => paRole(BasePage(
        appBar: ScreenAppBar(title: 'pa_report_of'.tr.replaceAll('{name}', studentName.split(' ').first), actions: paBarTools(context)),
        child: Column(children: [
          PaSwitcherBand(
            showAll: false,
            selectedId: studentId,
            onSelect: (id) {
              if (id == null || id == studentId) return;
              final kid = PaKids.maybeOf(context, listen: false)?.kids.where((k) => k.id == id).firstOrNull;
              final next = paCarry(context, ParentChildReportScreen(studentId: id, studentName: kid?.name ?? ''));
              Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => next));
            },
          ),
          Expanded(child: _ReportsBody(studentId: studentId, studentName: studentName)),
        ]),
      ));
}

class _ReportsBody extends StatefulWidget {
  const _ReportsBody({required this.studentId, required this.studentName});

  final int? studentId;
  final String studentName;

  @override
  State<_ReportsBody> createState() => _ReportsBodyState();
}

class _ReportsBodyState extends State<_ReportsBody> {
  late final ParentReportsProvider _p = ParentReportsProvider();
  String _period = 'weekly';

  @override
  void initState() {
    super.initState();
    widget.studentId == null ? _p.load() : _p.loadOne(widget.studentId!, widget.studentName);
  }

  @override
  void dispose() {
    _p.dispose();
    super.dispose();
  }

  /// Daily / weekly / monthly and the date, on the hero.
  ///
  /// The date reads as the period the server counted ("22 - 28 November 2026"), not the day it was asked with.
  String _range(ParentReportsProvider p) {
    for (final ch in p.children) {
      final r = ch[_period];
      if (r is! Map) continue;
      final a = DateTime.tryParse('${r['start'] ?? ''}'), b = DateTime.tryParse('${r['end'] ?? ''}');
      if (a == null || b == null) break;
      DateTime noon(DateTime d) => DateTime.utc(d.year, d.month, d.day, 12);
      if (_period == 'monthly') return AppTime.date(noon(a), pattern: 'MMMM yyyy');
      if (_period == 'daily' || a == b) return AppTime.date(noon(a), pattern: 'd MMMM yyyy');
      final head = AppTime.date(noon(a), pattern: a.month == b.month ? 'd' : 'd MMMM');
      return '$head – ${AppTime.date(noon(b), pattern: 'd MMMM yyyy')}';
    }
    return AppTime.date(DateTime.utc(p.refDate.year, p.refDate.month, p.refDate.day, 12), pattern: 'd MMMM yyyy');
  }

  static const double _tabsWidth = 298, _navWidth = 290;

  Widget _controls(BuildContext context, ParentReportsProvider p) {
    final c = context.colors;
    final next = _step(p.refDate, _period, 1);
    final tabs = AppTabs(
        expand: true,
        items: [for (final x in _periods) AppTabItem('pl_period_$x'.tr)],
        index: _periods.indexOf(_period),
        onChanged: (i) => setState(() => _period = _periods[i]),
      );
    final nav = Container(
        decoration: BoxDecoration(
          color: c.heroGlass,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
        ),
        child: Row(children: [
          AppIconButton(
            icon: Icons.chevron_left_rounded,
            onHero: true,
            tooltip: MaterialLocalizations.of(context).previousPageTooltip,
            onPressed: () => p.setDate(_step(p.refDate, _period, -1)),
          ),
          Expanded(
            child: Semantics(
              button: true,
              label: 'pa_pick_date'.tr,
              child: AppAsyncTap(onTap: () async {
                  final d = await showDatePicker(context: context, initialDate: p.refDate, firstDate: DateTime(2020), lastDate: DateTime.now());
                  if (d != null) p.setDate(d);
                }, builder: (busy, run) => InkWell(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                onTap: run,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: AppTouch.min),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    KitLineIcon('schedule', size: AppIconSize.sm, color: c.onHero),
                    const SizedBox(width: AppSpace.xs),
                    Flexible(
                      child: Text(_range(p), maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: AppType.row(context).copyWith(color: c.onHero, fontWeight: FontWeight.w600)),
                    ),
                  ]),
                ),
              )),
            ),
          ),
          AppIconButton(
            icon: Icons.chevron_right_rounded,
            onHero: true,
            tooltip: MaterialLocalizations.of(context).nextPageTooltip,
            onPressed: next.isAfter(DateTime.now()) ? null : () => p.setDate(next),
          ),
        ]),
      );
    final tz = Text(paFmt('pa_tz_note', {'tz': AppTime.zoneInfo(AppTime.zoneId).label}), style: AppType.meta(context).copyWith(color: c.onHeroMuted));
    // Pa2Reports: the period, the date and the time-zone note in one row on a wide screen, stacked on a phone
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= Breakpoints.mobile * 1.2) {
        return Row(children: [
          SizedBox(width: _tabsWidth, child: tabs),
          const SizedBox(width: AppSpace.sm),
          SizedBox(width: _navWidth, child: nav),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: tz),
        ]);
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        tabs,
        const SizedBox(height: AppSpace.xs),
        nav,
        const SizedBox(height: AppSpace.xs),
        tz,
      ]);
    });
  }

  /// Course id → teacher, from the dashboard's overview (empty when the page was opened on its own).
  Map<int, String> _teachers(BuildContext context) {
    try {
      for (final ch in context.watch<ParentOverviewProvider>().data?.children ?? const <ParentChildOverview>[]) {
        if (ch.id == widget.studentId) return {for (final t in ch.pulse?.teachers ?? const []) t.courseId: t.name};
      }
    } on ProviderNotFoundException {
      // opened on its own
    }
    return const {};
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
        value: _p,
        child: Consumer<ParentReportsProvider>(builder: (context, p, _) {
          final kids = PaKids.maybeOf(context);
          final rows = [
            for (final ch in p.children)
              if (ch[_period] is Map && (widget.studentId != null || kids?.selected == null || (ch['student'] as Map?)?['id'] == kids?.selected)) ch,
          ];
          Widget state() => !p.loaded && p.isLoading
              ? const AppListSkeleton(items: 3, padding: EdgeInsets.zero)
              : !p.loaded && p.hasError
                  ? ErrorRetry(message: p.errorMessage ?? '', onRetry: p.reload)
                  : AppEmpty(icon: Icons.family_restroom_rounded, title: 'pl_no_children'.tr);

          // one child: the hero is that child's score
          if (widget.studentId != null) {
            final ch = rows.isEmpty ? null : rows.first;
            final report = ch == null ? null : Map<String, dynamic>.from(ch[_period] as Map);
            final hero = report == null
                ? PaHero(title: widget.studentName, bottom: _controls(context, p))
                : _ChildHero(
                    childId: widget.studentId!,
                    name: '${(ch!['student'] as Map)['name']}',
                    report: report,
                    controls: _controls(context, p),
                  );
            return PaHeroPage(
              onRefresh: p.reload,
              hero: hero,
              body: report == null
                  ? state()
                  : PaReportBody(
                      childId: widget.studentId,
                      teachers: _teachers(context),
                      name: '${(ch!['student'] as Map)['name']}',
                      report: report,
                      period: _period,
                      profile: p.profiles[widget.studentId],
                    ),
            );
          }

          final hero = PaHero(
            kicker: 'pa_reports_kicker'.tr,
            title: 'pa_reports_title_$_period'.tr,
            subtitle: 'pa_reports_sub'.tr,
            bottom: _controls(context, p),
          );
          return PaHeroPage(
            onRefresh: p.reload,
            hero: hero,
            body: rows.isEmpty
                ? state()
                : PaStack(children: [
                    for (final ch in rows)
                      _ChildSummaryCard(
                        childId: ((ch['student'] as Map?)?['id'] as num?)?.toInt(),
                        name: '${(ch['student'] as Map)['name']}',
                        grade: '${(ch['student'] as Map)['grade_name'] ?? kids?.kids.where((k) => k.id == (ch['student'] as Map)['id']).firstOrNull?.grade ?? ''}',
                        report: Map<String, dynamic>.from(ch[_period] as Map),
                      ),
                  ]),
          );
        }),
      );
}

// ═════════════════════════════════════════════════════════════════════════════
//  The child's hero: the score ring, the tier, the sentence, how it is made, what changed
// ═════════════════════════════════════════════════════════════════════════════
class _ChildHero extends StatelessWidget {
  const _ChildHero({required this.childId, required this.name, required this.report, required this.controls});

  final int childId;
  final String name;
  final Map<String, dynamic> report;
  final Widget controls;

  static const double _ringWide = 132, _ringPhone = 104, _changesWidth = 200;

  static String _minutes(int n) => n >= 60
      ? paShortTime(n)
      : countText(n, ar1: 'دقيقة واحدة', ar2: 'دقيقتين', arFew: '{n} دقائق', arMany: '{n} دقيقة', en1: '1 minute', en: '{n} minutes');

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final score = report['score'] as Map;
    final tier = '${score['tier']}';
    final s = report['summary'] as Map, prev = report['previous_summary'] as Map;
    final hw = report['homework'] as Map;
    final wide = paWide(context);
    final changes = <(bool, String)>[
      if (prev.containsKey('score') && (_n(prev, 'score') != _n(score, 'value')))
        (
          _n(score, 'value') >= _n(prev, 'score'),
          (_n(score, 'value') >= _n(prev, 'score') ? paT('ارتفع التقييم ', 'Score up ') : paT('انخفض التقييم ', 'Score down ')) +
              countText((_n(score, 'value') - _n(prev, 'score')).abs().round(), ar1: 'نقطة واحدة', ar2: 'نقطتين', arFew: '{n} نقاط', arMany: '{n} نقطة', en1: '1 point', en: '{n} points'),
        ),
      if (_n(prev, 'study_minutes') > 0 && _n(s, 'study_minutes') != _n(prev, 'study_minutes'))
        (_n(s, 'study_minutes') > _n(prev, 'study_minutes'),
            paFmt(_n(s, 'study_minutes') > _n(prev, 'study_minutes') ? 'pa_study_up' : 'pa_study_down',
                {'n': _minutes((_n(s, 'study_minutes') - _n(prev, 'study_minutes')).abs().round())})),
      if (_n(hw, 'missing') > 0) (false, PaReportFigures(report).homeworkNote),
    ];
    final ring = PaScoreRing(value: _n(score, 'value'), size: wide ? _ringWide : _ringPhone);
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        PaKidAvatar(id: childId, name: name, size: AppSpace.xl - AppBorder.focus),
        const SizedBox(width: AppSpace.xs),
        Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700))),
      ]),
      const SizedBox(height: AppSpace.xs),
      Semantics(header: true, child: Text('pl_tier_$tier'.tr, style: AppType.headline(context).copyWith(color: c.onHero))),
      const SizedBox(height: AppSpace.xxs),
      Text('pl_tier_desc_$tier'.tr, style: AppType.body(context).copyWith(color: c.onHeroMuted)),
      const SizedBox(height: AppSpace.sm),
      PaGlassButton(
        key: const ValueKey('pa.report.how'),
        label: 'pa_score_how'.tr,
        icon: Icons.help_outline_rounded,
        onPressed: () => showParentScoreSheet(context, score),
      ),
    ]);
    final pills = [
      for (final ch in changes)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs - AppBorder.hairline),
          decoration: BoxDecoration(color: c.heroGlass, borderRadius: BorderRadius.circular(AppRadius.control)),
          child: Row(children: [
            Icon(ch.$1 ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, color: ch.$1 ? c.kit.ok.color : c.kit.live.color, size: AppIconSize.sm),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(ch.$2, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700))),
          ]),
        ),
    ];
    // D-1900: the field with the carved S bottom, like AppHero
    return AppCarvedHead(
      wide: wide,
      child: AppHeroSurface(
        shapes: false,
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(wide ? AppSpace.lg : AppSpace.md, wide ? AppSpace.lg : AppSpace.md, wide ? AppSpace.lg : AppSpace.md,
              AppHeroMetrics.padBottom(AppHeroOverlap.defaultOverlap(context)) + AppCarvedHead.roomOf(context, wide: wide)),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: AppWidth.content.max),
              // Pa2Reports: the ring at the start, the words, what changed at the end (under them on a phone)
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  ring,
                  SizedBox(width: wide ? AppSpace.md : AppSpace.sm),
                  Expanded(child: text),
                  if (wide && pills.isNotEmpty) ...[
                    const SizedBox(width: AppSpace.md),
                    SizedBox(width: _changesWidth, child: PaStack(gap: AppSpace.xs, children: pills)),
                  ],
                ]),
                if (!wide && pills.isNotEmpty) ...[const SizedBox(height: AppSpace.md), PaStack(gap: AppSpace.xs, children: pills)],
                const SizedBox(height: AppSpace.md),
                controls,
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The score as a white ring on the hero: the figure and "of 100" in its middle.
class PaScoreRing extends StatelessWidget {
  const PaScoreRing({super.key, required this.value, required this.size});

  final num value;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: paFmt('pa_score_of', {'n': appDigits('${value.round()}')}),
      child: ExcludeSemantics(
        child: SizedBox.square(
          dimension: size,
          child: Stack(alignment: Alignment.center, children: [
            SizedBox.square(
              dimension: size,
              child: CircularProgressIndicator(
                value: (value / 100).clamp(0, 1).toDouble(),
                strokeWidth: size * .085,
                strokeAlign: BorderSide.strokeAlignInside,
                color: c.onHero,
                backgroundColor: c.heroGlass,
                strokeCap: StrokeCap.butt,
              ),
            ),
            Column(mainAxisSize: MainAxisSize.min, children: [
              FittedBox(
                child: AppOdometer(
                  appDigits('${value.round()}'),
                  style: AppType.figureLarge(context).copyWith(color: c.onHero, fontSize: size * .3, height: 1),
                ),
              ),
              Text('pa_of_100'.tr, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// "How is the score made?" (Pa2Reports `screen=how`): the four parts, their weights and this period's values.
Future<void> showParentScoreSheet(BuildContext context, Map score) =>
    showAppSheet<void>(context, (_) => PaScoreSheet(score: score));

/// The sheet's content (a widget of its own so the review renders can draw it).
class PaScoreSheet extends StatelessWidget {
  const PaScoreSheet({super.key, required this.score});
  final Map score;

  @override
  Widget build(BuildContext ctx) {
    final comps = plList(score['components']);
    final kit = ctx.colors.kit;
    final tones = {
      'attendance': (Icons.schedule_rounded, kit.primaryTone),
      'consistency': (Icons.check_rounded, kit.ok),
      'performance': (Icons.star_outline_rounded, kit.warn),
      'homework': (Icons.description_outlined, kit.hotTone),
    };
    return paRole(AppSheetContent(
      title: 'pa_score_how'.tr,
      icon: Icons.help_outline_rounded,
      children: [
        Text('pa_score_explain'.tr, style: AppType.body(ctx)),
        const SizedBox(height: AppSpace.md),
        for (final k in comps) ...[
          AppCard(
            variant: AppCardVariant.flat,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                AppIconBox(icon: (tones['${k['key']}'] ?? (Icons.analytics_rounded, kit.primaryTone)).$1, tone: (tones['${k['key']}'] ?? (Icons.analytics_rounded, kit.primaryTone)).$2),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('pl_comp_${k['key']}'.tr, style: AppType.tileTitle(ctx)),
                    Text('pl_comp_desc_${k['key']}'.tr, style: AppType.meta(ctx)),
                  ]),
                ),
                const SizedBox(width: AppSpace.xs),
                AppStatusBadge(label: paFmt('pa_weight', {'n': appDigits('${k['weight']}%')})),
              ]),
              const SizedBox(height: AppSpace.sm),
              Row(children: [
                Expanded(
                  child: AppProgressBar(
                    value: ((k['value'] as num?) ?? 0).toDouble(),
                    color: (tones['${k['key']}'] ?? (Icons.analytics_rounded, kit.primaryTone)).$2.color,
                  ),
                ),
                const SizedBox(width: AppSpace.xs),
                Text(appDigits('${((k['value'] as num?) ?? 0).round()}%'), style: AppType.label(ctx).copyWith(fontWeight: FontWeight.w700)),
              ]),
            ]),
          ),
          const SizedBox(height: AppSpace.sm),
        ],
        PaNote(
          icon: Icons.shield_outlined,
          text: '${'pl_score_note'.tr} ${paFmt('pa_tz_note', {'tz': AppTime.zoneInfo(AppTime.zoneId).label})}${paT('.', '.')}',
        ),
        const SizedBox(height: AppSpace.sm),
        // the server's bands (parent_report_service.py)
        PaGrid(columns: MediaQuery.textScalerOf(ctx).scale(1) > 1.2 ? 1 : 2, gap: AppSpace.xs, children: [
          for (final b in [
            ('excellent', paT('80 فأكثر', '80 and up'), kit.ok.color),
            ('good', paT('60 إلى 79', '60 to 79'), kit.primaryTone.color),
            ('fair', paT('40 إلى 59', '40 to 59'), kit.warn.color),
            ('attention', paT('أقل من 40', 'Under 40'), kit.live.color),
            ('inactive', paT('لا بيانات', 'No data'), kit.fieldEdge),
          ])
            Row(children: [
              SizedBox.square(dimension: AppSpace.xs, child: DecoratedBox(decoration: BoxDecoration(color: b.$3, shape: BoxShape.circle))),
              const SizedBox(width: AppSpace.xs),
              Flexible(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: 'pl_tier_${b.$1}'.tr, style: TextStyle(color: ctx.colors.textDark, fontWeight: FontWeight.w700)),
                    TextSpan(text: '  ${appDigits(b.$2)}'),
                  ]),
                  style: AppType.meta(ctx),
                ),
              ),
            ]),
        ]),
        const SizedBox(height: AppSpace.md),
        AppButton.primary(label: 'pa_got_it'.tr, expand: true, onPressed: () => Navigator.of(ctx).pop()),
      ],
    ));
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  One child's summary on the Reports tab
// ═════════════════════════════════════════════════════════════════════════════
class _ChildSummaryCard extends StatelessWidget {
  const _ChildSummaryCard({required this.childId, required this.name, required this.grade, required this.report});

  final int? childId;
  final String name, grade;
  final Map<String, dynamic> report;

  static const double _ringWide = 92, _ringPhone = 72;

  @override
  Widget build(BuildContext context) {
    final score = report['score'] as Map;
    final tier = '${score['tier']}';
    final insights = plList(report['insights']).take(2).toList();
    final tierTone = switch (tier) { 'excellent' => AppTone.success, 'good' => AppTone.info, 'fair' => AppTone.warning, _ => AppTone.danger };
    final kit = context.colors.kit;
    final id = childId;
    final kid = id == null ? kit.primaryTone : paKidTone(context, id);
    final f = PaReportFigures(report);
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.mobile;
    final chips = [for (final i in insights) _InsightChip(level: '${i['level']}', icon: plInsightIcon(i), text: plInsightText(i))];
    final full = AppButton.primary(
      key: ValueKey('pa.report.full.$id'),
      label: 'pa_full_report'.tr,
      trailingIcon: Icons.chevron_right_rounded,
      size: AppButtonSize.sm,
      expand: phone,
      onPressed: id == null ? null : () => paPush<void>(context, ParentChildReportScreen(studentId: id, studentName: name)),
    );
    final pad = phone ? AppSpace.card : AppSpace.cardWide;
    final ring = phone ? _ringPhone : _ringWide;
    final body = Padding(
      padding: pad,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          AppProgressRing(
            value: _n(score, 'value') / 100,
            size: ring,
            stroke: AppSpace.xs,
            tone: kid,
            label: appDigits('${_n(score, 'value').round()}'),
            labelStyle: (phone ? AppType.pageTitle(context) : AppType.headline(context)).copyWith(fontWeight: FontWeight.w800),
            semanticLabel: paFmt('pa_score_of', {'n': appDigits('${_n(score, 'value').round()}')}),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(name, style: AppType.section(context)),
                AppStatusBadge(label: 'pl_tier_$tier'.tr, tone: tierTone),
              ]),
              if (grade.isNotEmpty) Text(grade, style: AppType.meta(context)),
              const SizedBox(height: AppSpace.xxs),
              Text('pl_tier_desc_$tier'.tr, style: AppType.body(context)),
            ]),
          ),
        ]),
        const SizedBox(height: AppSpace.md),
        PaGrid(columns: phone && MediaQuery.textScalerOf(context).scale(1) > 1.2 ? 1 : 3, gap: AppSpace.xs, children: [
          PaFigure(label: 'pa_attendance'.tr, value: f.attendance, note: f.attendanceDelta == null ? f.attendanceNote : null, delta: f.attendanceDelta),
          PaFigure(label: 'pa_exams'.tr, value: f.exams, note: f.examsDelta == null ? f.examsNote : null, delta: f.examsDelta),
          PaFigure(label: 'pa_homework'.tr, value: f.homework, note: f.homeworkDelta == null ? f.homeworkNote : null, delta: f.homeworkDelta),
        ]),
        const SizedBox(height: AppSpace.md),
        // Pa2Reports `.rp-foot`: the findings as small chips, the full report at the end
        LayoutBuilder(builder: (context, box) {
          final row = box.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= Breakpoints.mobile;
          final wrap = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: chips);
          if (row) {
            return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: wrap)),
              const SizedBox(width: AppSpace.sm),
              full,
            ]);
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (chips.isNotEmpty) ...[wrap, const SizedBox(height: AppSpace.sm)],
            full,
          ]);
        }),
      ]),
    );
    // Pa2 `.rp-card`: the child's colour as an edge on the start side, fading into the card
    return AppCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.cardFor(MediaQuery.sizeOf(context).width)),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.centerStart,
              end: AlignmentDirectional.centerEnd,
              colors: [Color.alphaBlend(kid.color.withValues(alpha: .12), context.colors.cardBg), context.colors.cardBg],
              stops: const [0, .4],
            ),
          ),
          child: Stack(children: [
            body,
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              child: Container(width: AppBorder.focus * 2, color: kid.color),
            ),
          ]),
        ),
      ),
    );
  }
}

/// A report finding as a small chip (Pa2Reports `.rp-chip`): the level's icon and the sentence on its tint.
class _InsightChip extends StatelessWidget {
  const _InsightChip({required this.level, required this.icon, required this.text});
  final String level, text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    final tone = switch (level) { 'good' => kit.ok, 'warn' || 'bad' => kit.warn, _ => kit.primaryTone };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
      decoration: BoxDecoration(
        color: tone.tint,
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: AppIconSize.sm, color: tone.ink),
        const SizedBox(width: AppSpace.xxs),
        Flexible(child: Text(text, style: AppType.meta(context).copyWith(color: tone.ink, fontWeight: FontWeight.w600))),
      ]),
    );
  }
}

