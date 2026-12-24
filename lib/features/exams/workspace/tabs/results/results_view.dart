// The Results tab (exams redesign P6, DESIGN T07) in plain values: the figures, the students' table (a tap opens that
// student's paper next to the model answer), the distribution, the hardest questions and the tools. No provider, no
// call: results_tab.dart reads and acts. Laid out by test/ui/exam_ws_results_layout_test.dart.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/profile/student_open.dart';
import 'package:flutter_education_app/features/exams/exam_rounds.dart' show periodLabel;
import 'package:flutter_education_app/features/exams/hub/result/exam_result_data.dart';
import 'package:flutter_education_app/features/exams/hub/result/exam_result_widgets.dart' show resultCommonMax, resultMarkOf;
import 'package:flutter_education_app/features/exams/hub/result/key_fix.dart' show KeyFixCandidate;
import 'package:flutter_education_app/features/exams/workspace/tabs/results/results_data.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/student_paper_data.dart' show paperNum;
import 'package:flutter_education_app/features/exams/workspace/ws_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

/// Who the table shows.
enum ResultFilter { all, passed, failed, open }

/// One line of the tools card: what it is, and the words of its action.
class ResultTool {
  const ResultTool({required this.id, required this.icon, required this.label, required this.action, required this.onTap, this.accent = AppAccent.sky, this.danger = false});
  final String id, label, action;
  final IconData icon;

  /// null: shown, not tappable.
  final VoidCallback? onTap;
  final AppAccent accent;
  final bool danger;
}

/// From this width the side column (distribution, questions, tools) sits beside the table.
const _twoColumns = 860.0;

/// The rows before «عرض الكل».
const kResultRowsFirst = 8;

class ResultsView extends StatefulWidget {
  const ResultsView({
    super.key,
    required this.board,
    this.absent,
    this.tools = const [],
    this.moreTools = const [],
    this.query = '',
    this.period,
    this.onPeriod,
    this.onOpen,
    this.onFixKey,
    this.onQuestions,
  });

  final ResultsBoard board;

  /// Who never started (null: not known yet).
  final List<String>? absent;
  final List<ResultTool> tools, moreTools;

  /// The toolbar's search text.
  final String query;

  /// The current round's period chip (only when it has more than one).
  final String? period;
  final ValueChanged<String?>? onPeriod;

  /// A row's tap, with the table's order as it is drawn (T08's previous / next).
  final void Function(ResultEntry entry, List<ResultEntry> order)? onOpen;
  final ValueChanged<KeyFixCandidate>? onFixKey;

  /// «التفاصيل» of a hard question.
  final VoidCallback? onQuestions;

  @override
  State<ResultsView> createState() => _ResultsViewState();
}

class _ResultsViewState extends State<ResultsView> {
  ResultFilter _filter = ResultFilter.all;
  String? _sort;
  bool _asc = true, _all = false, _more = false;

  List<ResultEntry> get _rows {
    final q = widget.query.trim().toLowerCase();
    final rows = [
      for (final e in widget.board.stats.entries)
        if ((q.isEmpty || e.name.toLowerCase().contains(q) || e.info.values.any((v) => v.toLowerCase().contains(q))) &&
            switch (_filter) {
              ResultFilter.all => true,
              ResultFilter.passed => e.graded && e.passed == true,
              ResultFilter.failed => e.graded && e.passed == false,
              ResultFilter.open => !e.graded,
            })
          e,
    ];
    int by(ResultEntry a, ResultEntry b) => switch (_sort) {
          'mark' => (a.percent ?? -1).compareTo(b.percent ?? -1),
          'state' => (a.graded ? (a.passed == true ? 0 : 1) : 2).compareTo(b.graded ? (b.passed == true ? 0 : 1) : 2),
          'key' => (a.keySent ? 1 : 0).compareTo(b.keySent ? 1 : 0),
          _ => a.name.compareTo(b.name),
        };
    if (_sort != null) rows.sort((a, b) => _asc ? by(a, b) : by(b, a));
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.board;
    return LayoutBuilder(builder: (context, box) {
      final phone = box.maxWidth < kWsPhoneBelow;
      final gap = SizedBox(height: phone ? AppSpace.sm : AppSpace.md);
      final side = <Widget>[
        if (b.stats.graded > 0) ResultBandsChart(bands: resultBands(b.stats, passing: b.passingPercent)),
        if (b.hardest.isNotEmpty || b.keyChecks.isNotEmpty)
          HardQuestionsCard(hardest: b.hardest, keyChecks: b.keyChecks, onFixKey: widget.onFixKey, onDetails: widget.onQuestions),
        if (widget.tools.isNotEmpty) _tools(context),
      ];
      Widget stack(List<Widget> l) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            for (final (i, w) in l.indexed) ...[if (i > 0) gap, w],
          ]);
      final students = _students(context, phone);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (b.periods.length > 1 && widget.onPeriod != null) ...[_periods(context), gap],
        if (b.stats.graded > 0) ...[ResultKpis(board: b), gap],
        if (box.maxWidth < _twoColumns)
          stack([students, ...side])
        else
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 5, child: students),
            AppSpace.gapLg,
            Expanded(flex: 2, child: stack(side)),
          ]),
      ]);
    });
  }

  Widget _periods(BuildContext context) => Wrap(key: const ValueKey('xw.res.periods'), spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        AppChip(label: xw('xw_p6_all_periods'), selected: widget.period == null, onTap: () => widget.onPeriod!(null)),
        for (final p in widget.board.periods)
          AppChip(label: periodLabel(p), selected: widget.period == p.id, onTap: () => widget.onPeriod!(p.id)),
      ]);

  // ── the students ──

  Widget _students(BuildContext context, bool phone) {
    final rows = _rows;
    final shown = _all || widget.query.isNotEmpty ? rows : rows.take(kResultRowsFirst).toList();
    final open = widget.onOpen;
    void tap(ResultEntry e) {
      if (e.attemptId != null && open != null) open(e, rows);
    }

    final none = AppEmpty(icon: Icons.search_off_rounded, title: xw('xw_p6_no_match'));
    final absent = widget.absent ?? const <String>[];
    final counts = [
      if (rows.length > shown.length) xwCount(rows.length, 'xw_p6_show_all'),
      if (absent.isNotEmpty) xwFill('xw_p6_absent_n', {'n': appNumber(absent.length)}),
    ];
    final more = counts.isEmpty || _all
        ? null
        : Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.link(key: const ValueKey('xw.res.showAll'), label: counts.join(' · '), onPressed: () => setState(() => _all = true)),
          );
    final Widget list;
    if (phone) {
      list = AppCard(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          if (shown.isEmpty) none,
          for (final (i, e) in shown.indexed) ...[
            if (i > 0) const Divider(height: AppBorder.hairline),
            _PhoneRow(entry: e, onTap: e.attemptId == null || open == null ? null : () => tap(e)),
          ],
          ?more,
        ]),
      );
    } else {
      list = AppDataTable<ResultEntry>(
        key: const ValueKey('xw.res.table'),
        shrinkWrap: true,
        rows: shown,
        rowId: (e) => e.key,
        sortKey: _sort,
        sortAscending: _asc,
        onSort: (k, asc) => setState(() {
          _sort = k;
          _asc = asc;
        }),
        onRowTap: open == null ? null : tap,
        empty: none,
        columns: [
          AppTableColumn(key: 'name', label: xw('xw_p6_col_student'), primary: true, sortable: true, flex: 5, cell: (c, e) => _Who(entry: e)),
          AppTableColumn(key: 'mark', label: xw('xw_p6_col_mark'), sortable: true, flex: 3, cell: (c, e) => ResultMark(entry: e, withPercent: true)),
          AppTableColumn(key: 'state', label: xw('xw_p6_col_state'), sortable: true, flex: 2, cell: (c, e) => ResultPill(entry: e)),
          AppTableColumn(
              key: 'key',
              label: xw('xw_p6_col_key'),
              sortable: true,
              flex: 2,
              hideBelow: kWsPhoneBelow,
              cell: (c, e) => Text(resultKeyText(e),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.meta(context).copyWith(color: e.keySent ? context.colors.kit.ok.ink : null))),
          AppTableColumn(
              key: 'go',
              label: '',
              width: AppSpace.xxl,
              cell: (c, e) => e.attemptId == null
                  ? const SizedBox.shrink()
                  : Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: context.colors.textMedium, semanticLabel: xw('xw_p6_open_paper'))),
        ],
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Expanded(child: Text(xw('xw_p6_tap_student'), style: AppType.meta(context))),
        _filterMenu(context),
      ]),
      AppSpace.gapXs,
      list,
      if (!phone && more != null) ...[AppSpace.gapXs, more],
      if (_all && absent.isNotEmpty) ...[
        AppSpace.gapSm,
        AppCard(
          key: const ValueKey('xw.res.absent'),
          variant: AppCardVariant.flat,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(xwFill('xw_p6_absent_n', {'n': appNumber(absent.length)}), style: AppType.bodyStrong(context)),
            AppSpace.gapXs,
            Text(absent.join(xw('xw_p6_list_sep')), style: AppType.meta(context)),
          ]),
        ),
      ],
    ]);
  }

  Widget _filterMenu(BuildContext context) {
    final c = context.colors;
    final s = widget.board.stats;
    final labels = {
      ResultFilter.all: (xw('xw_p6_filter_all'), s.students),
      ResultFilter.passed: (xw('xw_p6_passed'), s.passed),
      ResultFilter.failed: (xw('xw_p6_failed'), s.failed),
      ResultFilter.open: (xw('xw_p6_waiting'), s.students - s.graded),
    };
    return PopupMenuButton<ResultFilter>(
      key: const ValueKey('xw.res.filter'),
      tooltip: xw('xw_p6_filter'),
      position: PopupMenuPosition.under,
      initialValue: _filter,
      onSelected: (f) => setState(() => _filter = f),
      itemBuilder: (_) => [
        for (final e in labels.entries)
          if (e.key == ResultFilter.all || e.value.$2 > 0)
            PopupMenuItem(value: e.key, child: Text('${e.value.$1} · ${appNumber(e.value.$2)}', style: AppType.row(context))),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.filter_list_rounded, size: AppIconSize.md, color: _filter == ResultFilter.all ? c.textMedium : c.primary),
          const SizedBox(width: AppSpace.xxs),
          Text(labels[_filter]!.$1, style: AppType.label(context).copyWith(color: _filter == ResultFilter.all ? c.textMedium : c.primary)),
        ]),
      ),
    );
  }

  // ── the tools ──

  Widget _tools(BuildContext context) {
    final shown = [...widget.tools, if (_more) ...widget.moreTools];
    return AppCard(
      key: const ValueKey('xw.res.tools'),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (final (i, x) in shown.indexed) ...[if (i > 0) const Divider(height: AppBorder.hairline), ResultToolRow(tool: x)],
        if (widget.moreTools.isNotEmpty && !_more)
          AppButton.link(key: const ValueKey('xw.res.moreTools'), label: xw('xw_more'), onPressed: () => setState(() => _more = true)),
      ]),
    );
  }
}

/// The four figures: in marks when every paper has the same full mark, else in percent.
class ResultKpis extends StatelessWidget {
  const ResultKpis({super.key, required this.board});
  final ResultsBoard board;

  @override
  Widget build(BuildContext context) {
    final s = board.stats;
    final max = resultCommonMax(s);
    return ExamKpiRow(items: [
      ExamKpi(max == null ? xw('xw_p6_average') : xwFill('xw_p6_average_of', {'max': paperNum(max)}), resultMarkOf(s.average, max)),
      ExamKpi(xw('xw_p6_kpi_passed'), s.passRate == null ? '—' : appPercent(s.passRate!.round()), tone: (s.passRate ?? 0) >= 50 ? context.colors.kit.ok : null),
      ExamKpi(xw('xw_p6_kpi_high'), resultMarkOf(s.highest, max)),
      ExamKpi(xw('xw_p6_kpi_low'), resultMarkOf(s.lowest, max)),
    ]);
  }
}

String resultKeyText(ResultEntry e) =>
    xw(e.imported ? 'xw_p6_imported' : (e.keySent ? 'xw_p6_key_sent' : (e.keyWaiting ? 'xw_p6_key_waiting' : 'xw_p6_key_not_sent')));

/// «١٧ / ٢٠ · ٨٥٪»: the mark out of the full mark, then the percentage ([withPercent]; the table's own column asks for it).
class ResultMark extends StatelessWidget {
  const ResultMark({super.key, required this.entry, this.withPercent = false});
  final ResultEntry entry;
  final bool withPercent;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    if (!e.graded) return Text('—', style: AppType.meta(context));
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: e.score == null ? appPercent(e.percent!.round()) : paperNum(e.score), style: AppType.bodyStrong(context)),
        if (e.score != null && e.maxScore != null) TextSpan(text: ' / ${paperNum(e.maxScore)}', style: AppType.meta(context)),
        if (withPercent && e.score != null && e.percent != null) TextSpan(text: '  ·  ${appPercent(e.percent!.round())}', style: AppType.meta(context)),
      ]),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textDirection: TextDirection.ltr,
    );
  }
}

/// «ناجح» · «لم ينجح» · «بانتظار التصحيح».
class ResultPill extends StatelessWidget {
  const ResultPill({super.key, required this.entry});
  final ResultEntry entry;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final (String key, AppTone tone) = switch (e) {
      _ when !e.graded => ('xw_p6_waiting', AppTone.warning),
      _ when e.passed == null => ('xw_p6_graded', AppTone.info),
      _ when e.passed! => ('xw_p6_pass', AppTone.success),
      _ => ('xw_p6_fail', AppTone.danger),
    };
    return AppStatusBadge(label: xw(key), tone: tone, dense: true);
  }
}

class _Who extends StatelessWidget {
  const _Who({required this.entry});
  final ResultEntry entry;

  @override
  Widget build(BuildContext context) {
    final under = [for (final v in entry.info.values) if (v.trim().isNotEmpty) v.trim(), if (entry.repeated) xw('xw_p6_repeated')].join(' · ');
    return Row(children: [
      StudentTap(id: entry.studentId, name: entry.name, child: AppAvatar(name: entry.name, size: AppSpace.xl + AppSpace.xxs)),
      AppSpace.gapSm,
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(entry.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w600)),
          if (under.isNotEmpty) Text(under, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        ]),
      ),
    ]);
  }
}

class _PhoneRow extends StatelessWidget {
  static const _oneLine = 300.0;
  const _PhoneRow({required this.entry, this.onTap});
  final ResultEntry entry;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: onTap != null,
        hint: onTap == null ? null : xw('xw_p6_open_paper'),
        child: InkWell(
          key: ValueKey('xw.res.row.${entry.key}'),
          onTap: onTap,
          borderRadius: AppRadius.chipAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min + AppSpace.sm),
            child: LayoutBuilder(builder: (context, box) {
              // a small phone or large text: the mark and the pill go under the name, so it keeps its room
              final tight = box.maxWidth < MediaQuery.textScalerOf(context).scale(_oneLine);
              final facts = [ResultMark(entry: entry), AppSpace.gapXs, if (tight) Flexible(child: ResultPill(entry: entry)) else ResultPill(entry: entry)];
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
                child: Row(children: [
                  Expanded(
                    child: !tight
                        ? _Who(entry: entry)
                        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                            _Who(entry: entry),
                            const SizedBox(height: AppSpace.xxs),
                            Row(children: facts),
                          ]),
                  ),
                  AppSpace.gapXs,
                  if (!tight) ...facts,
                  if (onTap != null) Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: context.colors.textMedium),
                ]),
              );
            }),
          ),
        ),
      );
}

/// «توزيع الدرجات»: five bars from the lowest band to the highest.
class ResultBandsChart extends StatelessWidget {
  const ResultBandsChart({super.key, required this.bands});
  final List<ResultBand> bands;

  static const double _height = AppSpace.xxl * 2;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = bands.fold(0, (a, b) => b.count > a ? b.count : a);
    // the failing bands in the fail tint, then petrol growing to full, and the top band in the warm colour
    Color fill(int i) => bands[i].failing
        ? c.kit.error.tint
        : (i == bands.length - 1 ? c.kit.warm : c.primary.withValues(alpha: i == bands.length - 2 ? 1 : (i == bands.length - 3 ? .7 : .2)));
    return AppCard(
      key: const ValueKey('xw.res.bands'),
      title: xw('xw_p6_bands'),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final (i, b) in bands.indexed) ...[
          if (i > 0) AppSpace.gapXs,
          Expanded(
            child: Semantics(
              label: '${appDigits(b.label)}: ${xwCount(b.count, 'xw_p6_n_students')}',
              excludeSemantics: true,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(b.count == 0 ? '' : appNumber(b.count), style: AppType.meta(context)),
                const SizedBox(height: AppSpace.hair),
                Container(
                  height: top == 0 ? AppSpace.hair : (_height * b.count / top).clamp(AppSpace.xxs, _height),
                  decoration: BoxDecoration(
                      color: fill(i), borderRadius: const BorderRadius.vertical(top: Radius.circular(AppSpace.xs))),
                ),
                const SizedBox(height: AppSpace.xxs),
                FittedBox(fit: BoxFit.scaleDown, child: Text(appDigits(b.label), textDirection: TextDirection.ltr, maxLines: 1, style: AppType.meta(context))),
              ]),
            ),
          ),
        ],
      ]),
    );
  }
}

/// «أصعب الأسئلة»: the share who got each right; «راجِع المفتاح» where the analysis suspects the key.
class HardQuestionsCard extends StatelessWidget {
  const HardQuestionsCard({super.key, required this.hardest, this.keyChecks = const [], this.onFixKey, this.onDetails});
  final List<HardQuestion> hardest;
  final List<KeyFixCandidate> keyChecks;
  final ValueChanged<KeyFixCandidate>? onFixKey;
  final VoidCallback? onDetails;

  @override
  Widget build(BuildContext context) {
    final fix = {for (final k in keyChecks) k.n: k};
    final listed = {for (final h in hardest) h.n};
    final rows = <Widget>[
      for (final h in hardest)
        _row(context, h.n, xwFill(h.isMeanMark ? 'xw_p6_hard_mean' : 'xw_p6_hard_right', {'pct': appPercent(h.share.round())}), h.prompt, fix[h.n]),
      for (final k in keyChecks)
        if (!listed.contains(k.n)) _row(context, k.n, xw('xw_p6_key_suspect'), k.prompt, k),
    ];
    return AppCard(
      key: const ValueKey('xw.res.hardest'),
      title: xw('xw_p6_hardest'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (final (i, r) in rows.indexed) ...[if (i > 0) const Divider(height: AppSpace.sm), r],
      ]),
    );
  }

  Widget _row(BuildContext context, int n, String line, String prompt, KeyFixCandidate? k) => LayoutBuilder(builder: (context, box) {
        // a small phone or large text: the link goes under the words
        final tight = box.maxWidth < MediaQuery.textScalerOf(context).scale(_oneLine);
        final link = k != null && onFixKey != null
            ? AppButton.link(key: ValueKey('xw.res.fixKey.$n'), label: xw('xw_p6_fix_key'), onPressed: () => onFixKey!(k))
            : onDetails != null
                ? AppButton.link(key: ValueKey('xw.res.question.$n'), label: xw('xw_p6_details'), onPressed: onDetails)
                : null;
        return Row(children: [
          WsNumberBadge(n),
          AppSpace.gapXs,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(line, style: AppType.row(context)),
              if (prompt.trim().isNotEmpty) Text(prompt, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              if (tight) ?link,
            ]),
          ),
          if (!tight) ?link,
        ]);
      });

  static const _oneLine = 280.0;
}

/// A question's number on its tinted square.
class WsNumberBadge extends StatelessWidget {
  const WsNumberBadge(this.n, {super.key});
  final int n;

  @override
  Widget build(BuildContext context) {
    final t = context.colors.kit.primaryTone;
    return Container(
      constraints: const BoxConstraints(minWidth: AppSpace.xl, minHeight: AppSpace.xl),
      padding: const EdgeInsets.all(AppSpace.xxs),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: t.tint, borderRadius: AppRadius.chipAll),
      child: Text(appNumber(n), maxLines: 1, style: AppType.label(context).copyWith(color: appInkOn(context, t.ink, t.tint))),
    );
  }
}

class ResultToolRow extends StatelessWidget {
  const ResultToolRow({super.key, required this.tool});
  final ResultTool tool;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final x = tool;
    final tone = c.kit.accent(x.accent);
    return Semantics(
      button: x.onTap != null,
      child: InkWell(
        key: ValueKey('xw.res.tool.${x.id}'),
        onTap: x.onTap,
        borderRadius: AppRadius.chipAll,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min + AppSpace.xs),
          child: Row(children: [
            Container(
              width: AppSpace.xl,
              height: AppSpace.xl,
              decoration: BoxDecoration(color: tone.tint, borderRadius: AppRadius.chipAll),
              child: Icon(x.icon, size: AppIconSize.sm, color: appInkOn(context, tone.ink, tone.tint)),
            ),
            AppSpace.gapSm,
            Expanded(child: Text(x.label, style: AppType.body(context).copyWith(color: c.textMedium))),
            AppSpace.gapXs,
            Flexible(
              child: Text(x.action,
                  textAlign: TextAlign.end,
                  style: AppType.label(context).copyWith(color: x.onTap == null ? c.textMedium : (x.danger ? c.kit.error.ink : c.kit.primaryTone.ink))),
            ),
          ]),
        ),
      ),
    );
  }
}
