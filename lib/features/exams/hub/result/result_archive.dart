// The results archive «الأرشيف» (D-2807 – D-2809, EXAMROUNDS_PLAN.md §4 – §5) as plain-value widgets: the earlier rounds
// «الدفعات السابقة» as sections, their periods «الفترات» (every group that started within 24 hours) as cards to tick, a chart
// that compares the periods, and the bottom bar «عرض المحدد» · «تصدير المحدد». Ticking two or more periods merges them: it is
// a selection, never a write. Each round's ⋯ publishes its results or sends its model answer on its own.
//
// They read no provider and call no server (the Get Result screen does), so test/ui/exam_result_archive_layout_test.dart
// pumps them under the layout harness.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/exam_rounds.dart';
import 'package:flutter_education_app/features/exams/hub/result/exam_result_data.dart' show resultPeriodsText;
import 'package:flutter_education_app/features/exams/hub/result/exam_result_widgets.dart' show ResultCardHead, resultPct;
import '../tea_sections.dart' show TeaBanner;

/// What a round's ⋯ offers.
enum RoundAction { publish, unpublish, sendKey, withdrawKey, rename }

/// The ⋯ items of [r], in order: publish or unpublish, send or withdraw the model answer, rename.
List<RoundAction> roundActionsOf(ExamRound r, {bool keyOn = true}) => [
      r.published ? RoundAction.unpublish : RoundAction.publish,
      if (keyOn) r.keySent ? RoundAction.withdrawKey : RoundAction.sendKey,
      RoundAction.rename,
    ];

String roundActionLabel(RoundAction a) => switch (a) {
      RoundAction.publish => t('نشر نتائج هذه الدفعة', 'Publish this round\'s results'),
      RoundAction.unpublish => t('ألغِ نشر نتائج هذي الدفعة', 'Unpublish this round\'s results'),
      RoundAction.sendKey => t('أرسل نموذج الإجابة لهذي الدفعة', 'Send the model answer to this round'),
      RoundAction.withdrawKey => t('سحب نموذج الإجابة من هذه الدفعة', 'Withdraw the model answer from this round'),
      RoundAction.rename => t('إعادة التسمية', 'Rename'),
    };

IconData roundActionIcon(RoundAction a) => switch (a) {
      RoundAction.publish => Icons.campaign_rounded,
      RoundAction.unpublish => Icons.visibility_off_outlined,
      RoundAction.sendKey => Icons.key_rounded,
      RoundAction.withdrawKey => Icons.key_off_rounded,
      RoundAction.rename => Icons.edit_outlined,
    };

/// «ظهر ٣ طلاب في أكثر من فترة».
String repeatedStudentsText(int n) => countText(n,
    ar1: 'ظهر طالب واحد في أكثر من فترة',
    ar2: 'ظهر طالبان في أكثر من فترة',
    arFew: 'ظهر {n} طلاب في أكثر من فترة',
    arMany: 'ظهر {n} طالبًا في أكثر من فترة',
    en1: '1 student appears in more than one period',
    en: '{n} students appear in more than one period');

/// The archive in plain values: one call (`GET …/rounds`) fills it.
class ResultArchiveView extends StatelessWidget {
  const ResultArchiveView({
    super.key,
    required this.info,
    required this.selection,
    required this.onToggle,
    this.onToggleRound,
    this.onShow,
    this.onExport,
    this.onRoundAction,
    this.keyOn = true,
    this.busyRound,
  });

  final RoundsInfo info;
  final PeriodSelection selection;
  final ValueChanged<String> onToggle;
  final void Function(ExamRound round, bool on)? onToggleRound;

  /// «عرض المحدد» / «تصدير المحدد»: null while nothing is ticked.
  final VoidCallback? onShow, onExport;
  final void Function(ExamRound round, RoundAction action)? onRoundAction;

  /// The model-answer kill switch is on (its ⋯ items are drawn).
  final bool keyOn;

  /// The round whose ⋯ call is running.
  final int? busyRound;

  @override
  Widget build(BuildContext context) {
    final rounds = info.archived;
    final periods = [for (final r in rounds.reversed) ...r.periods];
    final gap = AppSpace.gapMd;
    if (rounds.isEmpty || periods.isEmpty) {
      return AppEmpty(
        key: const ValueKey('result.archive.empty'),
        icon: Icons.inventory_2_outlined,
        title: t('للحين ما فيه شي في الأرشيف', 'Nothing in the archive yet'),
        message: t('نتائج كل دفعة تنتقل هنا أول ما تبدأ دفعة جديدة.', 'Every round\'s results move here when a new round starts.'),
      );
    }
    final totals = selection.totals(periods);
    return Column(key: const ValueKey('result.archive'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(t('كل مجموعة بدأت الاختبار خلال ٢٤ ساعة تنحسب فترة وحدة. اختر فترة أو أكثر تعرضها مع بعض أو تصدّرها.',
              'Every group that started within 24 hours is one period. Pick one or more to view or export them together.'),
          style: AppType.meta(context)),
      if (info.repeatCount > 0) ...[
        AppSpace.gapSm,
        TeaBanner(key: const ValueKey('result.archive.repeats'), icon: Icons.content_copy_rounded, color: context.colors.warning, text: repeatedStudentsText(info.repeatCount)),
      ],
      if (periods.where((p) => p.average != null).length >= 2) ...[
        gap,
        PeriodCompareCard(periods: periods),
      ],
      for (final r in rounds) ...[
        gap,
        ArchiveRoundSection(
          round: r,
          selection: selection,
          onToggle: onToggle,
          onToggleRound: onToggleRound == null ? null : (on) => onToggleRound!(r, on),
          actions: onRoundAction == null ? const [] : roundActionsOf(r, keyOn: keyOn),
          onAction: onRoundAction == null ? null : (a) => onRoundAction!(r, a),
          busy: busyRound == r.no,
        ),
      ],
      gap,
      ArchiveSelectionBar(totals: totals, onShow: onShow, onExport: onExport),
    ]);
  }
}

/// One earlier round: its name and status, the ⋯, and its periods to tick.
class ArchiveRoundSection extends StatelessWidget {
  const ArchiveRoundSection({
    super.key,
    required this.round,
    required this.selection,
    required this.onToggle,
    this.onToggleRound,
    this.actions = const [],
    this.onAction,
    this.busy = false,
  });

  final ExamRound round;
  final PeriodSelection selection;
  final ValueChanged<String> onToggle;
  final ValueChanged<bool>? onToggleRound;
  final List<RoundAction> actions;
  final ValueChanged<RoundAction>? onAction;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = round;
    final all = r.periods.isNotEmpty && r.periods.every((p) => selection.contains(p.id));
    return AppCard(
      key: ValueKey('result.archive.round.${r.no}'),
      padding: AppSpace.block,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: ResultCardHead(r.name)),
          if (busy)
            const Padding(padding: EdgeInsets.all(AppSpace.xs), child: AppBusySpinner())
          else if (actions.isNotEmpty && onAction != null)
            PopupMenuButton<RoundAction>(
              key: ValueKey('result.archive.menu.${r.no}'),
              tooltip: t('إجراءات الدفعة', 'Round actions'),
              icon: Icon(Icons.more_horiz_rounded, color: c.textMedium),
              onSelected: onAction,
              itemBuilder: (_) => [
                for (final a in actions)
                  PopupMenuItem<RoundAction>(
                    value: a,
                    child: Row(children: [
                      Icon(roundActionIcon(a), size: AppIconSize.sm, color: c.textMedium),
                      AppSpace.gapSm,
                      Flexible(child: Text(roundActionLabel(a))),
                    ]),
                  ),
              ],
            ),
        ]),
        const SizedBox(height: AppSpace.xxs),
        Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
          AppStatusBadge(label: periodStudentsText(r.students), icon: Icons.groups_rounded, dense: true),
          AppStatusBadge(label: resultPeriodsText(r.periods.length), icon: Icons.event_note_rounded, dense: true),
          AppStatusBadge(
              key: ValueKey('result.archive.published.${r.no}'),
              label: r.published ? t('النتائج منشورة', 'Results published') : t('النتائج مو منشورة', 'Results not published'),
              tone: r.published ? AppTone.success : AppTone.neutral,
              dot: true,
              dense: true),
          if (r.keySent)
            AppStatusBadge(
                label: r.keyAll ? t('انرسل النموذج للكل', 'Model answer sent to all') : t('أُرسل النموذج إلى ${appNumber(r.keyCount)}', 'Model answer sent to ${r.keyCount}'),
                icon: Icons.key_rounded,
                tone: AppTone.success,
                dense: true),
        ]),
        if (r.periods.length > 1 && onToggleRound != null) ...[
          AppSpace.gapXs,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.link(
                key: ValueKey('result.archive.all.${r.no}'),
                label: all ? t('إلغاء تحديد فترات الدفعة', 'Untick this round\'s periods') : t('تحديد كل فترات الدفعة', 'Tick all of this round\'s periods'),
                onPressed: () => onToggleRound!(!all)),
          ),
        ],
        AppSpace.gapSm,
        for (final p in r.periods) ...[
          PeriodCard(period: p, selected: selection.contains(p.id), onTap: () => onToggle(p.id)),
          if (p != r.periods.last) AppSpace.gapXs,
        ],
      ]),
    );
  }
}

/// One period to tick: when, how many, how they did.
class PeriodCard extends StatelessWidget {
  const PeriodCard({super.key, required this.period, required this.selected, required this.onTap});
  final ExamPeriod period;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = period;
    final ink = AppAreaScope.of(context).ink;
    final label = periodLabel(p, withStudents: false);
    return Semantics(
      checked: selected,
      button: true,
      label: label,
      excludeSemantics: false,
      child: Material(
        color: selected ? ink.withValues(alpha: .08) : c.cardBg,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.chipAll, side: BorderSide(color: selected ? ink : c.divider, width: selected ? AppBorder.strong : AppBorder.hairline)),
        child: InkWell(
          key: ValueKey('result.archive.period.${p.id}'),
          borderRadius: AppRadius.chipAll,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
              child: Row(children: [
                Icon(selected ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, color: selected ? appInk(context, ink) : c.textMedium, size: AppIconSize.md),
                AppSpace.gapSm,
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w600)),
                    const SizedBox(height: AppSpace.xxs),
                    Text(
                        [
                          periodStudentsText(p.students),
                          if (p.graded < p.submitted) t('صُحّح ${appNumber(p.graded)} من ${appNumber(p.submitted)}', '${p.graded} of ${p.submitted} graded'),
                          if (p.passRate != null) t('نجح ${resultPct(p.passRate)}', 'Passed ${resultPct(p.passRate)}'),
                        ].join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.meta(context)),
                  ]),
                ),
                AppSpace.gapXs,
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(resultPct(p.average), maxLines: 1, style: AppType.figure(context).copyWith(color: p.average == null ? c.textLight : appScoreColor(context, p.average!))),
                  Text(t('المتوسط', 'Average'), maxLines: 1, style: AppType.meta(context)),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The periods side by side: the average and the pass rate of each (the innovation of D-2809).
class PeriodCompareCard extends StatelessWidget {
  const PeriodCompareCard({super.key, required this.periods});
  final List<ExamPeriod> periods;

  @override
  Widget build(BuildContext context) {
    final shown = periods.length > 12 ? periods.sublist(periods.length - 12) : periods;
    String short(ExamPeriod p) {
      final d = p.from == null ? '' : AppTime.date(p.from!, pattern: 'd MMM');
      return p.roundNo > 0 ? '${appDigits('${p.roundNo}')}·$d' : d;
    }

    return AppCard(
      key: const ValueKey('result.archive.compare'),
      padding: AppSpace.block,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ResultCardHead(t('مقارنة الفترات', 'Periods compared')),
        const SizedBox(height: AppSpace.xxs),
        Text(t('رقم الدفعة ثم تاريخ الفترة', 'Round number, then the period\'s date'), style: AppType.meta(context)),
        AppSpace.gapSm,
        AppBarChart(
          title: t('متوسط كل فترة ونسبة النجاح فيها', 'Each period\'s average and pass rate'),
          labels: [for (final p in shown) short(p)],
          series: [
            AppChartSeries(t('المتوسط', 'Average'), [for (final p in shown) p.average ?? double.nan]),
            AppChartSeries(t('نسبة النجاح', 'Pass rate'), [for (final p in shown) p.passRate ?? double.nan]),
          ],
          format: (v) => appPercent(v.round()),
        ),
      ]),
    );
  }
}

/// The bottom bar: what is ticked, «عرض المحدد» (the primary) and «تصدير المحدد».
class ArchiveSelectionBar extends StatelessWidget {
  const ArchiveSelectionBar({super.key, required this.totals, this.onShow, this.onExport});
  final PeriodTotals totals;
  final VoidCallback? onShow, onExport;

  @override
  Widget build(BuildContext context) {
    final none = totals.count == 0;
    final line = none
        ? t('للحين ما حددت فترة', 'No period ticked yet')
        : '${resultPeriodsText(totals.count)} · ${periodStudentsText(totals.students)}${totals.count > 1 ? t(' · دمج', ' · merged') : ''}';
    return AppCard(
      key: const ValueKey('result.archive.bar'),
      padding: AppSpace.block,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(line, key: const ValueKey('result.archive.selected'), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
        AppSpace.gapSm,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppButton.primary(key: const ValueKey('result.archive.show'), label: t('عرض المحدد', 'View selected'), icon: Icons.visibility_outlined, onPressed: none ? null : onShow),
          AppButton.secondary(key: const ValueKey('result.archive.export'), label: t('تصدير المحدد', 'Export selected'), icon: Icons.file_download_outlined, onPressed: none ? null : onExport),
        ]),
      ]),
    );
  }
}

/// Above a board opened from the archive: what it holds, the way back, and — when a student sat in more than one of the
/// periods — the warning and the line rule «آخر محاولة · أعلى درجة · كل المحاولات».
class ArchiveBoardHead extends StatelessWidget {
  const ArchiveBoardHead({super.key, required this.line, required this.repeated, required this.pick, required this.onPick, required this.onBack, this.questionsNote = false});

  /// «فترتان · ٤٠ طالبًا · الدفعة ١، الدفعة ٢».
  final String line;
  final int repeated;
  final ResultPick pick;
  final ValueChanged<ResultPick> onPick;
  final VoidCallback onBack;

  /// More than one round is selected: the question analysis is per round.
  final bool questionsNote;

  @override
  Widget build(BuildContext context) {
    return Column(key: const ValueKey('result.archive.head'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context))),
        AppSpace.gapXs,
        AppButton.ghost(key: const ValueKey('result.archive.back'), label: t('الأرشيف', 'Archive'), icon: Icons.arrow_back_rounded, size: AppButtonSize.sm, onPressed: onBack),
      ]),
      Text(t('للعرض والتصدير وData Lab بس: النشر ونموذج الإجابة لكل دفعة من قائمة الأرشيف.', 'For viewing, export and the Data Lab only: publish and the model answer are per round, in the archive list.'),
          style: AppType.meta(context)),
      if (questionsNote)
        Text(t('تحليل الأسئلة متاح لكل دفعة لحالها.', 'Question analysis is available for one round at a time.'), key: const ValueKey('result.archive.questionsNote'), style: AppType.meta(context)),
      if (repeated > 0) ...[
        AppSpace.gapSm,
        TeaBanner(key: const ValueKey('result.archive.repeated'), icon: Icons.content_copy_rounded, color: context.colors.warning, text: repeatedStudentsText(repeated)),
        AppSpace.gapXs,
        Text(t('سطر الطالب الذي ظهر في أكثر من فترة:', 'The line of a student in more than one period:'), style: AppType.meta(context)),
        const SizedBox(height: AppSpace.xxs),
        Wrap(key: const ValueKey('result.archive.pick'), spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
          for (final p in ResultPick.values)
            AppChip(
              key: ValueKey('result.pick.${p.name}'),
              label: switch (p) {
                ResultPick.last => t('آخر محاولة', 'Last attempt'),
                ResultPick.best => t('أعلى درجة', 'Best mark'),
                ResultPick.all => t('كل المحاولات', 'Every attempt'),
              },
              selected: pick == p,
              onTap: () => onPick(p),
            ),
        ]),
      ],
    ]);
  }
}

/// «إعادة التسمية»: the round's new name (≤ 80 characters); null = cancelled, '' = back to the automatic name.
Future<String?> showRenameRoundSheet(BuildContext context, ExamRound round) =>
    showAppSheet<String>(context, (_) => RenameRoundSheet(round: round));

class RenameRoundSheet extends StatefulWidget {
  const RenameRoundSheet({super.key, required this.round});
  final ExamRound round;

  @override
  State<RenameRoundSheet> createState() => _RenameRoundSheetState();
}

class _RenameRoundSheetState extends State<RenameRoundSheet> {
  late final _name = TextEditingController(text: widget.round.label);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final v = _name.text.trim();
    Navigator.of(context).pop(v.length > 80 ? v.substring(0, 80) : v);
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetContent(icon: Icons.edit_outlined, title: t('اسم الدفعة', 'Round name'), children: [
      AppField(
        key: const ValueKey('result.archive.renameField'),
        controller: _name,
        label: t('الاسم', 'Name'),
        hint: roundName(widget.round.no),
        maxLength: 80,
      ),
      AppSpace.gapXs,
      Text(t('اتركه فارغًا ليعود إلى «${roundName(widget.round.no)}».', 'Leave it empty to go back to "${roundName(widget.round.no)}".'), style: AppType.meta(context)),
      AppSpace.gapMd,
      AppPrimaryButton(key: const ValueKey('result.archive.renameSave'), label: t('حفظ', 'Save'), icon: Icons.check_rounded, onPressed: _save),
    ]);
  }
}
