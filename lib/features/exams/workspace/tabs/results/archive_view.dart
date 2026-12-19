// «الأرشيف» of the Results tab (exams redesign P6, DESIGN T10) in plain values: every round to tick (its periods under it
// when it has more than one), what ticking several does, each round's ⋯, and the export panel beside them.
// No provider, no call: results_tab.dart reads and acts.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_rounds.dart';
import 'package:flutter_education_app/features/exams/hub/result/exam_result_widgets.dart' show resultPct;
import 'package:flutter_education_app/features/exams/hub/result/result_archive.dart' show RoundAction, repeatedStudentsText, roundActionIcon, roundActionLabel, roundActionsOf;
import 'package:flutter_education_app/features/exams/workspace/sheets/ws_sheet_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/results_data.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

/// The export panel's state and calls.
class ArchiveExport {
  const ArchiveExport({
    this.format = AppExportFormat.xlsx,
    this.columns = const ArchiveColumns(),
    this.hasQuestions = true,
    this.hasInfo = true,
    this.busy = false,
    this.onFormat,
    this.onColumns,
    this.onExport,
    this.onStudio,
  });

  final AppExportFormat format;
  final ArchiveColumns columns;

  /// The switches that mean something for this exam.
  final bool hasQuestions, hasInfo;
  final bool busy;
  final ValueChanged<AppExportFormat>? onFormat;
  final ValueChanged<ArchiveColumns>? onColumns;
  final VoidCallback? onExport, onStudio;
}

class ArchiveView extends StatelessWidget {
  const ArchiveView({
    super.key,
    required this.info,
    required this.selection,
    required this.onSelection,
    this.onAction,
    this.onShow,
    this.busyRound,
    this.keyOn = true,
    this.export = const ArchiveExport(),
  });

  final RoundsInfo info;
  final PeriodSelection selection;
  final ValueChanged<PeriodSelection> onSelection;
  final void Function(ExamRound round, RoundAction action)? onAction;

  /// «اعرض المحدد»: the ticked periods' results as one table.
  final VoidCallback? onShow;
  final int? busyRound;
  final bool keyOn;
  final ArchiveExport export;

  List<ExamPeriod> get _periods => [for (final r in info.rounds) ...r.periods];

  @override
  Widget build(BuildContext context) {
    if (_periods.isEmpty) {
      return AppEmpty(icon: Icons.inventory_2_outlined, title: xw('xw_p6_arc_empty'), message: xw('xw_p6_arc_empty_line'));
    }
    return LayoutBuilder(builder: (context, box) {
      final rounds = _rounds(context), panel = _ExportPanel(export: export, rows: selection.totals(_periods).students);
      if (box.maxWidth < AppWidth.phoneMax * 1.3) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [rounds, AppSpace.gapSm, panel]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(flex: 2, child: rounds),
        AppSpace.gapLg,
        Expanded(child: panel),
      ]);
    });
  }

  Widget _rounds(BuildContext context) {
    final c = context.colors;
    final periods = _periods;
    final all = periods.every((p) => selection.contains(p.id));
    final totals = selection.totals(periods);
    return AppCard(
      key: const ValueKey('xw.arc.rounds'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: Text(xw('xw_p6_arc_pick'), style: AppType.section(context))),
          AppButton.link(
              key: const ValueKey('xw.arc.all'),
              label: xw(all ? 'xw_p6_select_none' : 'xw_p6_select_all'),
              onPressed: () => onSelection(all ? const PeriodSelection() : PeriodSelection({for (final p in periods) p.id}))),
        ]),
        for (final (i, r) in info.rounds.indexed) ...[
          if (i > 0) const Divider(height: AppBorder.hairline),
          _RoundRow(
            round: r,
            selection: selection,
            onSelection: onSelection,
            busy: busyRound == r.no,
            actions: onAction == null ? const [] : roundActionsOf(r, keyOn: keyOn),
            onAction: (a) => onAction!(r, a),
          ),
        ],
        if (totals.count > 0) ...[
          AppSpace.gapSm,
          WsNote(
            key: const ValueKey('xw.arc.note'),
            icon: Icons.layers_outlined,
            tone: c.kit.primaryTone,
            text: [
              totals.count == 1
                  ? xwFill('xw_p6_arc_one', {'n': xwCount(totals.students, 'xw_p6_n_students')})
                  : xwFill('xw_p6_arc_merge', {'p': xwCount(totals.count, 'xw_p6_n_periods'), 'n': xwCount(totals.students, 'xw_p6_n_students')}),
              if (totals.count > 1 && info.repeatCount > 0) '${repeatedStudentsText(info.repeatCount)}.',
            ].join(' '),
          ),
        ],
        if (onShow != null) ...[
          AppSpace.gapSm,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.tonal(
                key: const ValueKey('xw.arc.show'),
                label: xw('xw_p6_arc_show'),
                icon: Icons.table_rows_outlined,
                size: AppButtonSize.sm,
                onPressed: selection.isEmpty ? null : onShow),
          ),
        ],
        AppSpace.gapXs,
        Text(xw('xw_p6_arc_hint'), style: AppType.meta(context)),
      ]),
    );
  }
}

/// «٣ – ٥ نوفمبر · ٤٠ طالبًا · المتوسط ٧٦٪».
String roundLine(ExamRound r) {
  final from = r.periods.isEmpty ? r.openedAt : r.periods.first.from;
  final to = r.periods.isEmpty ? r.closedAt : (r.periods.last.to ?? r.periods.last.from);
  String? span;
  if (from != null) {
    final a = AppTime.date(from, pattern: 'd MMMM');
    final b = to == null ? a : AppTime.date(to, pattern: 'd MMMM');
    span = a == b ? a : '$a – $b';
  }
  final graded = r.periods.fold(0, (a, p) => a + p.graded);
  final avg = graded == 0 ? null : r.periods.fold<double>(0, (a, p) => a + (p.average ?? 0) * p.graded) / graded;
  return [?span, xwCount(r.students, 'xw_p6_n_students'), if (avg != null) xwFill('xw_p6_arc_average', {'pct': resultPct(avg)})].join(' · ');
}

class _RoundRow extends StatelessWidget {
  const _RoundRow({required this.round, required this.selection, required this.onSelection, required this.actions, required this.onAction, this.busy = false});
  final ExamRound round;
  final PeriodSelection selection;
  final ValueChanged<PeriodSelection> onSelection;
  final List<RoundAction> actions;
  final ValueChanged<RoundAction> onAction;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = round;
    final on = r.periods.where((p) => selection.contains(p.id)).length;
    final full = on > 0 && on == r.periods.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Expanded(
          child: _Tick(
            key: ValueKey('xw.arc.round.${r.no}'),
            on: full,
            some: on > 0 && !full,
            title: r.name,
            line: roundLine(r),
            badges: [
              if (r.current) AppStatusBadge(label: xw('xw_p6_arc_current'), tone: AppTone.brand, dense: true),
              AppStatusBadge(
                  label: xw(r.published ? 'xw_p6_arc_published' : 'xw_p6_arc_unpublished'),
                  tone: r.published ? AppTone.success : AppTone.warning,
                  dense: true),
              if (r.keySent) AppStatusBadge(label: xw('xw_p6_arc_key'), icon: Icons.key_rounded, tone: AppTone.info, dense: true),
            ],
            onTap: r.periods.isEmpty ? null : () => onSelection(selection.withRound(r.periods, !full)),
          ),
        ),
        if (busy)
          const SizedBox(width: AppTouch.min, child: Center(child: AppBusySpinner()))
        else if (actions.isNotEmpty)
          PopupMenuButton<RoundAction>(
            key: ValueKey('xw.arc.menu.${r.no}'),
            tooltip: xw('xw_more'),
            position: PopupMenuPosition.under,
            icon: Icon(Icons.more_horiz_rounded, color: c.textDark),
            onSelected: onAction,
            itemBuilder: (_) => [
              for (final a in actions)
                PopupMenuItem(
                  value: a,
                  child: Row(children: [
                    Icon(roundActionIcon(a), size: AppIconSize.md, color: c.textMedium),
                    AppSpace.gapSm,
                    Flexible(child: Text(roundActionLabel(a), style: AppType.row(context))),
                  ]),
                ),
            ],
          ),
      ]),
      if (r.periods.length > 1)
        Padding(
          padding: const EdgeInsetsDirectional.only(start: AppSpace.xl, bottom: AppSpace.xs),
          child: Column(children: [
            for (final p in r.periods)
              _Tick(
                key: ValueKey('xw.arc.period.${p.id}'),
                on: selection.contains(p.id),
                title: periodLabel(p, withStudents: false),
                line: [xwCount(p.students, 'xw_p6_n_students'), if (p.average != null) xwFill('xw_p6_arc_average', {'pct': resultPct(p.average)})].join(' · '),
                small: true,
                onTap: () => onSelection(selection.toggle(p.id)),
              ),
          ]),
        ),
    ]);
  }
}

class _Tick extends StatelessWidget {
  const _Tick({super.key, required this.on, required this.title, required this.line, this.some = false, this.badges = const [], this.small = false, this.onTap});
  final bool on, some, small;
  final String title, line;
  final List<Widget> badges;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      checked: on,
      mixed: some,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.chipAll,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
            child: Row(children: [
              Icon(on ? Icons.check_box_rounded : (some ? Icons.indeterminate_check_box_rounded : Icons.check_box_outline_blank_rounded),
                  size: AppIconSize.lg, color: on || some ? c.primary : c.textMedium),
              AppSpace.gapSm,
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpace.sm,
                  runSpacing: AppSpace.xxs,
                  children: [
                    Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(title, style: small ? AppType.row(context) : AppType.bodyStrong(context)),
                      Text(line, style: AppType.meta(context)),
                    ]),
                    if (badges.isNotEmpty) Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: badges),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _ExportPanel extends StatelessWidget {
  const _ExportPanel({required this.export, required this.rows});
  final ArchiveExport export;
  final int rows;

  @override
  Widget build(BuildContext context) {
    final x = export, cols = export.columns;
    Widget sw(String id, String key, bool v, ArchiveColumns Function(bool) next) => AppSwitchTile(
        key: ValueKey('xw.arc.col.$id'), title: xw(key), value: v, onChanged: x.onColumns == null || x.busy ? null : (on) => x.onColumns!(next(on)));
    return AppCard(
      key: const ValueKey('xw.arc.export'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(rows == 0 ? xw('xw_act_export') : xwCount(rows, 'xw_p6_arc_export_n'), style: AppType.section(context)),
        AppSpace.gapSm,
        Text(xw('xw_p6_arc_format'), style: AppType.label(context)),
        AppSpace.gapXs,
        Row(children: [
          for (final (i, f) in const [
            (AppExportFormat.xlsx, 'Excel', Icons.table_chart_outlined, AppAccent.mint),
            (AppExportFormat.docx, 'Word', Icons.description_outlined, AppAccent.sky),
            (AppExportFormat.pdf, 'PDF', Icons.picture_as_pdf_outlined, AppAccent.pink),
          ].indexed) ...[
            if (i > 0) AppSpace.gapXs,
            Expanded(
                child: _FormatTile(
                    label: f.$2, icon: f.$3, accent: f.$4, selected: x.format == f.$1, onTap: x.onFormat == null ? null : () => x.onFormat!(f.$1))),
          ],
        ]),
        AppSpace.gapMd,
        Text(xw('xw_p6_arc_columns'), style: AppType.label(context)),
        if (x.hasQuestions) sw('questions', 'xw_p6_arc_col_questions', cols.questions, (v) => cols.copyWith(questions: v)),
        if (x.hasInfo) sw('info', 'xw_p6_arc_col_info', cols.info, (v) => cols.copyWith(info: v)),
        sw('mark', 'xw_p6_arc_col_by_mark', cols.byMark, (v) => cols.copyWith(byMark: v)),
        AppSpace.gapSm,
        AppButton.hot(
            key: const ValueKey('xw.arc.go'),
            label: xw('xw_p6_arc_go'),
            icon: Icons.download_rounded,
            busy: x.busy,
            expand: true,
            onPressed: rows == 0 ? null : x.onExport),
        if (x.onStudio != null) ...[
          AppSpace.gapXs,
          AppButton.secondary(
              key: const ValueKey('xw.arc.studio'), label: xw('xw_p6_arc_studio'), expand: true, onPressed: rows == 0 || x.busy ? null : x.onStudio),
        ],
        if (rows == 0) ...[
          AppSpace.gapXs,
          Text(xw('xw_p6_arc_tick_first'), style: AppType.meta(context)),
        ],
      ]),
    );
  }
}

class _FormatTile extends StatelessWidget {
  const _FormatTile({required this.label, required this.icon, required this.accent, required this.selected, this.onTap});
  final String label;
  final IconData icon;
  final AppAccent accent;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = c.kit.accent(accent);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: selected ? c.kit.well : c.cardBg,
        shape: RoundedRectangleBorder(
            borderRadius: AppRadius.controlAll,
            side: BorderSide(color: selected ? c.primary : c.divider, width: selected ? AppBorder.focus : AppBorder.strong)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('xw.arc.format.$label'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.sm),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                padding: const EdgeInsets.all(AppSpace.xs),
                decoration: BoxDecoration(color: tone.tint, borderRadius: AppRadius.chipAll),
                child: Icon(icon, size: AppIconSize.md, color: appInkOn(context, tone.ink, tone.tint)),
              ),
              AppSpace.gapXs,
              Text(label, maxLines: 1, style: AppType.label(context)),
            ]),
          ),
        ),
      ),
    );
  }
}
