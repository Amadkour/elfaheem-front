// "Get result" as plain-value widgets (Exam Hub, F5, editorial theme D-610 – D-629): the summary, what is still open,
// where the results have gone, the distribution, the hardest questions, the publish / Data Lab / export cards and the
// students. They read no provider and call no server, so test/org/exam_hub_f5_test.dart pumps them under the layout
// harness.
//
// The page's one memorable element is the summary: a hero block (peach while marking goes on, emerald once every paper is
// graded) whose average rolls in and leans under the pointer; everything around it is paper. The students are the kit's
// AppDataTable (a table on a desktop, a card each on a phone).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_bidi.dart' show AutoDirText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/paper/review/omr_review.dart' show omrLtr, omrNum;
import 'package:flutter_education_app/features/exams/hub/result/exam_result_data.dart';
import 'package:flutter_education_app/features/exams/hub/result/key_fix.dart' show KeyFixCandidate;

String resultPct(double? v) => v == null ? '—' : omrLtr('${v.round()}%');
String resultScore(double? score, double? max) => score == null ? '—' : omrLtr('${omrNum(score)} / ${omrNum(max)}');

/// The distribution chart's height and the outcome ring's size.
const _chartHeight = 170.0;
const _donutSize = 116.0;

/// The headline: the average large in a hero block, then the four numbers that answer "how did they do".
class ResultSummaryHero extends StatelessWidget {
  const ResultSummaryHero({super.key, required this.stats, required this.sourceLabel});
  final ResultStats stats;
  final String sourceLabel;

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final progress = s.partial ? t('المصحّح حتى الآن: ${s.graded} من ${s.students}', 'Graded so far: ${s.graded} of ${s.students}') : t('اكتمل تصحيح ${resultStudentsText(s.graded)}', 'All ${resultStudentsText(s.graded)} graded');
    final cells = <(String, String, IconData)>[
      (t('الطلاب', 'Students'), '${s.students}', Icons.groups_rounded),
      (t('الأعلى', 'Highest'), resultPct(s.highest), Icons.north_rounded),
      (t('الأدنى', 'Lowest'), resultPct(s.lowest), Icons.south_rounded),
      (t('نسبة النجاح', 'Pass rate'), resultPct(s.passRate), Icons.emoji_events_outlined),
    ];
    return AppTilt(
      radius: AppRadius.block,
      maxTilt: 3,
      child: AppBlock(
        key: const ValueKey('result.summary'),
        tone: s.partial ? AppBlockTone.peach : AppBlockTone.emerald,
        hero: true,
        child: Builder(builder: (context) {
          final b = AppBlock.colorsOf(context);
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.assessment_outlined, size: AppIconSize.md, color: b.muted),
              AppSpace.gapXs,
              Flexible(child: Text(sourceLabel, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: b.muted))),
            ]),
            AppSpace.gapSm,
            // the one key figure: the editorial display face, drawn to the xxxl line (64) and rolled in once
            SizedBox(
              height: AppSpace.xxxl,
              child: FittedBox(
                alignment: AlignmentDirectional.centerStart,
                child: AppOdometer(resultPct(s.average), style: AppType.display(context).copyWith(color: b.ink, height: 1)),
              ),
            ),
            Text(t('متوسط الدرجات', 'Average score'), style: AppType.section(context).copyWith(color: b.ink)),
            const SizedBox(height: AppSpace.xxs),
            Text(progress, style: AppType.meta(context).copyWith(color: b.muted)),
            AppSpace.gapLg,
            LayoutBuilder(builder: (context, box) {
              final perRow = box.maxWidth < 420 ? 2 : 4;
              final rule = b.ink.withValues(alpha: .12);
              Widget cell((String, String, IconData) x) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Row(children: [
                        Icon(x.$3, size: AppIconSize.sm, color: b.muted),
                        const SizedBox(width: AppSpace.xxs),
                        Flexible(child: Text(x.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: b.muted))),
                      ]),
                      const SizedBox(height: AppSpace.xxs),
                      Text(x.$2, maxLines: 1, style: AppType.figure(context).copyWith(color: b.ink)),
                    ]),
                  );
              return Column(mainAxisSize: MainAxisSize.min, children: [
                for (var r = 0; r < cells.length; r += perRow) ...[
                  if (r > 0) Divider(height: AppSpace.xs, thickness: AppBorder.hairline, color: rule),
                  IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      for (var i = r; i < r + perRow && i < cells.length; i++) ...[
                        if (i > r) VerticalDivider(width: AppBorder.hairline, thickness: AppBorder.hairline, color: rule),
                        Expanded(child: cell(cells[i])),
                      ],
                    ]),
                  ),
                ],
              ]);
            }),
          ]);
        }),
      ),
    );
  }
}

/// A rail card's mark: the icon's tint carries the colour, never a wash.
class _Mark extends StatelessWidget {
  const _Mark(this.icon, {this.color});
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = appInk(context, color ?? c.primary);
    return Container(
      width: AppIconSize.hero,
      height: AppIconSize.hero,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: ink.withValues(alpha: .10), borderRadius: AppRadius.chipAll),
      child: Icon(icon, size: AppIconSize.md, color: ink),
    );
  }
}

/// What is still open, and the way there. While something is open this is the page's primary action.
class ResultOpenCard extends StatelessWidget {
  const ResultOpenCard({super.key, required this.students, required this.scanItems, this.onScans, this.onAnswers});
  final int students, scanItems;
  final VoidCallback? onScans, onAnswers;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final first = scanItems > 0 ? onScans : onAnswers;
    final second = scanItems > 0 && students > 0 ? onAnswers : null;
    return AppCard(
      key: const ValueKey('result.open'),
      padding: AppSpace.block,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _Mark(Icons.rate_review_rounded, color: c.warning),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('لم يكتمل التصحيح بعد', 'Marking is not finished'), style: AppType.section(context)),
              const SizedBox(height: AppSpace.xxs),
              Text(resultStillOpenText(students, scanItems), style: AppType.body(context).copyWith(height: 1.45)),
            ]),
          ),
        ]),
        AppSpace.gapMd,
        AppButton.primary(key: const ValueKey('result.open.go'), label: t('متابعة التصحيح', 'Continue marking'), icon: Icons.edit_note_rounded, expand: true, onPressed: first),
        if (second != null) ...[
          AppSpace.gapXs,
          AppButton.ghost(key: const ValueKey('result.open.answers'), label: t('الإجابات التي تنتظر التصحيح', 'Answers waiting for marking'), expand: true, onPressed: second),
        ],
      ]),
    );
  }
}

/// Where the results have gone: students, parents, the Data Lab.
class ResultStatusStrip extends StatelessWidget {
  const ResultStatusStrip({super.key, required this.published, required this.parentsTold, this.autoStudents, this.dataLab, this.showParents = true, this.showDataLab = true});
  final DateTime? published;
  final bool parentsTold;

  /// Set when the exam's policy decides for itself (the words for it).
  final String? autoStudents;

  /// The column written, null = nothing yet.
  final String? dataLab;
  final bool showParents, showDataLab;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // a destination that has the results is the success tint with an emerald check; one still waiting is paper
    Widget item(IconData icon, String label, String value, bool on) => Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
          decoration: BoxDecoration(
            color: on ? c.successTint : c.cardBg,
            borderRadius: AppRadius.chipAll,
            border: Border.all(color: on ? c.successTint : c.divider, width: AppBorder.hairline),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(on ? Icons.check_circle_rounded : icon, size: AppIconSize.sm, color: on ? appInk(context, c.success) : c.textMedium),
            AppSpace.gapXs,
            Flexible(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: '$label: ', style: AppType.meta(context)),
                  TextSpan(text: value, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
                ]),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ]),
        );
    final students = autoStudents ?? (published != null ? t('منشورة ${AppTime.dateTime(published!)}', 'Published ${AppTime.dateTime(published!)}') : t('غير منشورة', 'Not published'));
    return Wrap(key: const ValueKey('result.status'), spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
      item(Icons.school_outlined, t('الطلاب', 'Students'), students, published != null),
      if (showParents) item(Icons.family_restroom_rounded, t('أولياء الأمور', 'Parents'), parentsTold ? t('تم الإبلاغ', 'Told') : t('لم يُبلَّغوا', 'Not told'), parentsTold),
      if (showDataLab) item(Icons.table_chart_outlined, 'Data Lab', dataLab ?? t('لم تُكتب بعد', 'Not written yet'), dataLab != null),
    ]);
  }
}

/// The spread of the scores and passed / not passed / being marked.
class ResultDistributionCard extends StatelessWidget {
  const ResultDistributionCard({super.key, required this.stats});
  final ResultStats stats;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = stats;
    final bins = s.bins;
    Widget bars(bool narrow) => AppBarChart(
          height: _chartHeight,
          labels: [for (final b in bins) narrow ? '${b.from}' : omrLtr('${b.from}–${b.to}')],
          series: [AppChartSeries(t('الطلاب', 'Students'), [for (final b in bins) b.count.toDouble()], color: c.primary)],
          integerAxis: true,
        );
    final hasOutcome = s.passed + s.failed > 0;
    final donut = AppDonut(
      size: _donutSize,
      parts: [
        if (hasOutcome) ...[
          AppChartPart(t('ناجح', 'Passed'), s.passed.toDouble(), color: c.success),
          AppChartPart(t('لم ينجح', 'Not passed'), s.failed.toDouble(), color: c.danger),
        ] else
          AppChartPart(t('مصحّح', 'Graded'), s.graded.toDouble(), color: c.success),
        if (s.openStudents > 0) AppChartPart(t('قيد التصحيح', 'Being marked'), s.openStudents.toDouble(), color: c.warning),
      ],
    );
    return AppCard(
      padding: AppSpace.block,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _CardTitle(t('توزيع الدرجات', 'Score distribution'), subtitle: t('عدد الطلاب في كل فئة (نسبة مئوية)', 'Students in each band (percent)')),
        AppSpace.gapMd,
        LayoutBuilder(builder: (context, box) {
          if (box.maxWidth < 560) return Column(children: [bars(true), AppSpace.gapLg, donut]);
          return Row(children: [
            Expanded(flex: 3, child: bars(false)),
            AppSpace.gapLg,
            Expanded(flex: 2, child: donut),
          ]);
        }),
      ]),
    );
  }
}

class ResultHardestCard extends StatelessWidget {
  const ResultHardestCard({super.key, required this.questions, this.onAll});
  final List<HardQuestion> questions;
  final VoidCallback? onAll;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      key: const ValueKey('result.hardest'),
      padding: AppSpace.block,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _CardTitle(t('أصعب الأسئلة', 'Hardest questions'),
            trailing: onAll == null ? null : AppButton.ghost(label: t('كل الأسئلة', 'All questions'), size: AppButtonSize.sm, onPressed: onAll)),
        for (final (i, q) in questions.indexed) ...[
          if (i > 0) Divider(height: AppSpace.lg, thickness: AppBorder.hairline, color: c.divider) else AppSpace.gapSm,
          // the number at the start, the share at the end; both keep their width until the line is too short
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Flexible(child: Text(t('السؤال ${q.n}', 'Question ${q.n}'), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context))),
            AppSpace.gapXs,
            Flexible(
              child: Text(q.isMeanMark ? t('متوسط الدرجة ${q.share.round()}%', 'Mean mark ${q.share.round()}%') : t('${q.share.round()}% أجابوا صحيحًا', '${q.share.round()}% right'),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: appScoreColor(context, q.share))),
            ),
          ]),
          if (q.prompt.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpace.xxs),
            Text(q.prompt.trim(), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(height: 1.4)),
          ],
          AppSpace.gapXs,
          AppProgressBar(value: q.share, color: appScoreColor(context, q.share)),
          if (q.wrong != null) ...[
            const SizedBox(height: AppSpace.xxs),
            Text(t('الخطأ الأكثر: ${q.wrong} (${q.wrongCount})', 'Most chosen wrong: ${q.wrong} (${q.wrongCount})'), style: AppType.meta(context)),
          ],
        ],
      ]),
    );
  }
}

/// A card's own heading: the editorial section role, its one-line explanation, an optional action at the end.
class _CardTitle extends StatelessWidget {
  const _CardTitle(this.title, {this.subtitle, this.trailing});
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title, style: AppType.section(context)),
            if (subtitle != null) ...[
              const SizedBox(height: AppSpace.xxs),
              Text(subtitle!, style: AppType.meta(context)),
            ],
          ]),
        ),
        ?trailing,
      ]);
}

/// A rail card: a mark, a title in the editorial face, what it is for.
class _ActionCard extends StatelessWidget {
  const _ActionCard({super.key, required this.icon, required this.title, required this.children, this.subtitle});
  final IconData icon;
  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: AppSpace.block,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          _Mark(icon),
          AppSpace.gapSm,
          Expanded(child: Text(title, style: AppType.section(context))),
        ]),
        if (subtitle != null) ...[
          AppSpace.gapSm,
          Text(subtitle!, style: AppType.body(context).copyWith(height: 1.45)),
        ],
        AppSpace.gapMd,
        ...children,
      ]),
    );
  }
}

/// Publish to students and parents: two toggles and, before anything happens, what will happen.
class ResultPublishCard extends StatelessWidget {
  const ResultPublishCard({
    super.key,
    required this.board,
    required this.students,
    required this.parents,
    this.onStudents,
    this.onParents,
    this.onPublish,
    this.busy = false,
    this.primary = true,
  });

  final ResultsBoard board;
  final bool students, parents, busy;

  /// The card's button is the page's primary action unless something is still open.
  final bool primary;
  final ValueChanged<bool>? onStudents, onParents;
  final VoidCallback? onPublish;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final b = board;
    final plan = publishPlanOf(b, students: students, parents: parents);
    final toggles = b.publishable && !b.onlyImported;
    final parentsLocked = b.parentsTold || !students;
    return _ActionCard(icon: Icons.campaign_rounded, title: t('النشر للطلاب وأولياء الأمور', 'Publish to students and parents'), children: [
      if (toggles) ...[
        AppSwitchTile(
          key: const ValueKey('result.publish.students'),
          title: t('الطلاب', 'Students'),
          subtitle: t('يرى كل طالب نتيجته فقط', 'Each student sees only their own result'),
          icon: Icons.school_outlined,
          dense: true,
          value: students,
          onChanged: busy ? null : onStudents,
        ),
        if (b.hubServer)
          AppSwitchTile(
            key: const ValueKey('result.publish.parents'),
            title: t('أولياء الأمور', 'Parents'),
            subtitle: b.parentsTold ? t('تم إبلاغهم، ويُبلَّغون بأي نتيجة تظهر لاحقًا', 'Told already, and told again as new results appear') : t('إشعار بأن نتيجة ابنهم ظهرت', 'A notice that their child\'s result is out'),
            icon: Icons.family_restroom_rounded,
            dense: true,
            value: parents || b.parentsTold,
            onChanged: busy || parentsLocked ? null : onParents,
          ),
        AppSpace.gapSm,
      ],
      // what will happen, before it does: the information tint (sky) with the block's ink on it
      Container(
        key: const ValueKey('result.publish.plan'),
        padding: const EdgeInsets.all(AppSpace.sm),
        decoration: BoxDecoration(color: c.blockSky, borderRadius: AppRadius.controlAll),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline_rounded, size: AppIconSize.md, color: c.blockMuted(c.blockSky)),
          AppSpace.gapXs,
          Expanded(child: Text(plan.text, style: AppType.body(context).copyWith(color: c.blockInk, height: 1.5))),
        ]),
      ),
      if (plan.note != null) ...[
        AppSpace.gapXs,
        Text(plan.note!, style: AppType.meta(context).copyWith(height: 1.45)),
      ],
      if (plan.button != null) ...[
        AppSpace.gapMd,
        if (primary)
          AppButton.primary(key: const ValueKey('result.publish'), label: plan.button!, icon: Icons.campaign_rounded, expand: true, busy: busy, onPressed: busy ? null : onPublish)
        else
          AppButton.secondary(key: const ValueKey('result.publish'), label: plan.button!, icon: Icons.campaign_rounded, expand: true, busy: busy, onPressed: busy ? null : onPublish),
      ],
    ]);
  }
}

/// The way into the Data Lab, or the plain reason why there is none.
class ResultDataLabCard extends StatelessWidget {
  const ResultDataLabCard({super.key, required this.access, this.column, this.onOpen, this.open = 0});
  final LabAccess access;
  final String? column;
  final int open;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    if (access == LabAccess.hidden) return const SizedBox.shrink();
    final c = context.colors;
    final ready = access == LabAccess.ready;
    final text = switch (access) {
      LabAccess.noCourse => t('هذا الاختبار غير مرتبط بمقرر، فلا يوجد Data Lab يُكتب فيه. اربطه بمقرر من إعداداته.', 'This exam is not linked to a course, so there is no Data Lab to write to. Link it to a course in its settings.'),
      LabAccess.anonymous => t('هذا الاختبار مصحَّح بلا أسماء، فلا يمكن كتابة نتائجه باسم كل طالب.', 'This exam is marked anonymously, so its results cannot be written by name.'),
      _ when column != null => t('آخر كتابة في عمود «$column». يمكنك الكتابة مرة أخرى بعد أي تعديل.', 'Last written to "$column". You can write again after any change.'),
      _ => t('اختر عمودًا أو أنشئ عمودًا جديدًا، ثم راجع التغييرات قبل تأكيدها.', 'Choose a column or create one, then review the changes before confirming.'),
    };
    return _ActionCard(key: const ValueKey('result.datalab'), icon: Icons.table_chart_outlined, title: t('الكتابة في Data Lab', 'Write to the Data Lab'), subtitle: text, children: [
      if (ready)
        AppButton.secondary(key: const ValueKey('result.datalab.open'), label: t('اختيار العمود', 'Choose the column'), icon: Icons.edit_outlined, expand: true, onPressed: onOpen)
      else
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Icon(access == LabAccess.noCourse ? Icons.link_off_rounded : Icons.visibility_off_outlined, size: AppIconSize.md, color: c.textLight),
        ),
    ]);
  }
}

class ResultExportCard extends StatelessWidget {
  const ResultExportCard({super.key, required this.enabled, required this.onExport, this.onStudio, this.perQuestion = false});
  final bool enabled;

  /// The rows carry a mark per question.
  final bool perQuestion;
  final VoidCallback onExport;

  /// null: `export.studio` is switched off.
  final VoidCallback? onStudio;

  @override
  Widget build(BuildContext context) {
    return _ActionCard(
      key: const ValueKey('result.export'),
      icon: Icons.file_download_outlined,
      title: t('التصدير', 'Export'),
      subtitle: perQuestion ? t('Excel أو Word أو PDF، وفيه عمود لكل سؤال.', 'Excel, Word or PDF, with a column per question.') : t('Excel أو Word أو PDF.', 'Excel, Word or PDF.'),
      children: [
        AppButton.secondary(key: const ValueKey('result.export.file'), label: t('تصدير ملف', 'Export a file'), icon: Icons.file_download_outlined, expand: true, onPressed: enabled ? onExport : null),
        if (onStudio != null) ...[
          AppSpace.gapXs,
          AppButton.ghost(key: const ValueKey('result.export.studio'), label: t('عرض في الاستوديو', 'View in Studio'), icon: Icons.palette_outlined, expand: true, onPressed: enabled ? onStudio : null),
        ],
      ],
    );
  }
}

/// No results yet: what to do next.
class ResultNothingYet extends StatelessWidget {
  const ResultNothingYet({super.key, required this.isPaper, required this.inProgress, this.onCorrect, this.onImport});
  final bool isPaper;
  final int inProgress;
  final VoidCallback? onCorrect, onImport;

  @override
  Widget build(BuildContext context) {
    final message = isPaper
        ? t('امسح أوراق الإجابة أو صوّرها لتظهر النتائج هنا.', 'Scan or photograph the answer sheets and the results appear here.')
        : (inProgress > 0
            ? t('يؤدي ${resultStudentsText(inProgress)} الاختبار الآن، وتظهر النتائج عند التسليم.', '${resultStudentsText(inProgress)} sitting the exam now. Results appear as they submit.')
            : t('تظهر النتائج هنا عندما يسلّم الطلاب.', 'Results appear here as students submit.'));
    return AppCard(
      key: const ValueKey('result.empty'),
      padding: AppSpace.block,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppEmpty(
          icon: isPaper ? Icons.document_scanner_outlined : Icons.hourglass_empty_rounded,
          title: t('لا توجد نتائج بعد', 'No results yet'),
          message: message,
          actionLabel: isPaper && onCorrect != null ? t('بدء التصحيح', 'Start correcting') : null,
          onAction: isPaper ? onCorrect : null,
        ),
        if (onImport != null)
          Center(
            child: AppButton.ghost(key: const ValueKey('result.import'), label: t('لديك الدرجات في Excel؟ استوردها', 'Marks in Excel? Import them'), icon: Icons.upload_file_rounded, onPressed: onImport),
          ),
      ]),
    );
  }
}

enum _Filter { all, passed, failed, open }

/// Every student: the kit's table — a search once the list is long, a filter by outcome, one calm row each (a card each
/// on a phone).
class ResultStudentsCard extends StatefulWidget {
  const ResultStudentsCard({super.key, required this.entries, required this.anonymous, this.onOpen, this.wide = false});
  final List<ResultEntry> entries;
  final bool anonymous, wide;
  final ValueChanged<ResultEntry>? onOpen;

  @override
  State<ResultStudentsCard> createState() => _ResultStudentsCardState();
}

class _ResultStudentsCardState extends State<ResultStudentsCard> {
  static const _page = 30;
  _Filter _filter = _Filter.all;
  String _q = '';
  int _shown = _page;

  bool _match(ResultEntry e) {
    final f = switch (_filter) {
      _Filter.all => true,
      _Filter.passed => e.graded && e.passed == true,
      _Filter.failed => e.graded && e.passed == false,
      _Filter.open => e.open,
    };
    return f && (_q.isEmpty || e.name.toLowerCase().contains(_q.toLowerCase()));
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.entries;
    final rows = all.where(_match).toList();
    int n(_Filter f) => switch (f) {
          _Filter.all => all.length,
          _Filter.passed => all.where((e) => e.graded && e.passed == true).length,
          _Filter.failed => all.where((e) => e.graded && e.passed == false).length,
          _Filter.open => all.where((e) => e.open).length,
        };
    String label(_Filter f) => '${switch (f) {
          _Filter.all => t('الكل', 'All'),
          _Filter.passed => t('ناجح', 'Passed'),
          _Filter.failed => t('لم ينجح', 'Not passed'),
          _Filter.open => t('قيد التصحيح', 'Being marked'),
        }} (${n(f)})';
    final outcomes = [for (final f in _Filter.values) if (f != _Filter.all && n(f) > 0) f];
    final open = widget.onOpen;
    return AppSection(
      key: const ValueKey('result.students'),
      title: widget.anonymous ? t('الأوراق', 'Papers') : t('الطلاب', 'Students'),
      spaceAbove: false,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppDataTable<ResultEntry>(
          shrinkWrap: true,
          rows: rows.take(_shown).toList(),
          rowId: (e) => e.key,
          onRowTap: open == null
              ? null
              : (e) {
                  if (e.attemptId != null) open(e);
                },
          onSearch: all.length > 8 ? (v) => setState(() => _q = v.trim()) : null,
          searchHint: t('ابحث بالاسم', 'Search by name'),
          filters: outcomes.isEmpty
              ? null
              : [
                  AppTableFilter(
                    label: 'status'.tr,
                    options: [for (final f in outcomes) (f.name, label(f))],
                    value: _filter == _Filter.all ? null : _filter.name,
                    onChanged: (v) => setState(() => _filter = v == null ? _Filter.all : _Filter.values.byName(v)),
                  ),
                ],
          empty: Padding(
            padding: const EdgeInsets.all(AppSpace.lg),
            child: Text(t('لا نتائج مطابقة', 'Nothing matches'), textAlign: TextAlign.center, style: AppType.body(context)),
          ),
          mobileCard: (context, e) => _StudentCard(entry: e),
          columns: [
            AppTableColumn<ResultEntry>(
              key: 'name',
              label: widget.anonymous ? 'exam_result_col_paper'.tr : 'exam_result_col_student'.tr,
              primary: true,
              flex: 4,
              cell: (context, e) => Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
                child: Row(children: [
                  AppAvatar(name: e.name, size: AppIconSize.xl),
                  AppSpace.gapSm,
                  Expanded(child: Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w600))),
                ]),
              ),
            ),
            AppTableColumn<ResultEntry>(key: 'status', label: 'status'.tr, flex: 4, cell: (context, e) => _StudentTags(entry: e)),
            AppTableColumn<ResultEntry>(
              key: 'score',
              label: 'exam_result_col_score'.tr,
              flex: 2,
              numeric: true,
              align: AppColAlignment.end,
              cell: (context, e) => Text(resultScore(e.score, e.maxScore), maxLines: 1, style: AppType.meta(context)),
            ),
            AppTableColumn<ResultEntry>(
              key: 'percent',
              label: 'exam_result_col_percent'.tr,
              flex: 2,
              numeric: true,
              align: AppColAlignment.end,
              cell: (context, e) => _Percent(entry: e),
            ),
          ],
        ),
        if (rows.length > _shown) ...[
          AppSpace.gapXs,
          Center(
            child: AppButton.ghost(
                label: t('عرض المزيد (${rows.length - _shown})', 'Show more (${rows.length - _shown})'), icon: Icons.expand_more_rounded, onPressed: () => setState(() => _shown += _page)),
          ),
        ],
      ]),
    );
  }
}

/// A student's standing: the outcome first, then where the mark came from.
class _StudentTags extends StatelessWidget {
  const _StudentTags({required this.entry});
  final ResultEntry entry;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final (text, tone) = e.open
        ? (t('قيد التصحيح', 'Being marked'), AppTone.warning)
        : (e.passed == true ? (t('ناجح', 'Passed'), AppTone.success) : (e.passed == false ? (t('لم ينجح', 'Not passed'), AppTone.danger) : (t('مصحّح', 'Graded'), AppTone.neutral)));
    return Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
      AppStatusBadge(label: text, tone: tone, dot: true, dense: true),
      if (e.imported) AppStatusBadge(label: t('من Excel', 'From Excel'), icon: Icons.upload_file_rounded, dense: true),
      if (e.form.isNotEmpty) AppStatusBadge(label: t('النموذج ${e.form}', 'Form ${e.form}'), dense: true),
    ]);
  }
}

class _Percent extends StatelessWidget {
  const _Percent({required this.entry});
  final ResultEntry entry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = entry.percent;
    return Text(resultPct(p), maxLines: 1, style: AppType.figure(context).copyWith(color: p == null ? c.textLight : appScoreColor(context, p)));
  }
}

/// One student on a phone: the name and standing beside the percent and the score.
class _StudentCard extends StatelessWidget {
  const _StudentCard({required this.entry});
  final ResultEntry entry;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    return Row(children: [
      AppAvatar(name: e.name, size: AppIconSize.xl),
      AppSpace.gapSm,
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: AppSpace.xxs),
          _StudentTags(entry: e),
        ]),
      ),
      AppSpace.gapXs,
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        _Percent(entry: e),
        Text(resultScore(e.score, e.maxScore), maxLines: 1, style: AppType.meta(context)),
      ]),
    ]);
  }
}

// ── Tea2Exams "results" (the redesign): hero figures, the bars, the questions, publish, what is still open, tools ──────

/// The full mark every graded result shares, or null when they differ (the figures then read as percentages).
double? resultCommonMax(ResultStats s) {
  final maxes = {for (final e in s.gradedEntries) ?e.maxScore};
  return maxes.length == 1 && maxes.first > 0 ? maxes.first : null;
}

/// A percentage as a mark out of [max] ("13.8"), or the percentage itself when there is no common full mark.
String resultMarkOf(double? pct, double? max) {
  if (pct == null) return '—';
  // no isolate marks here: the hero rolls its figures digit by digit (AppOdometer)
  if (max == null) return '${pct.round()}%';
  return omrNum((pct * max / 10).round() / 10);
}

/// The hero's four figures: the average out of the full mark, who passed, the highest, the lowest.
List<AppHeroStat> resultHeroStats(ResultStats s) {
  final max = resultCommonMax(s);
  return [
    AppHeroStat(value: resultMarkOf(s.average, max), label: max == null ? t('المتوسط', 'Average') : t('المتوسط من ${omrNum(max)}', 'Average of ${omrNum(max)}')),
    AppHeroStat(value: s.passRate == null ? '—' : '${s.passRate!.round()}%', label: t('نجحوا', 'Passed')),
    AppHeroStat(value: resultMarkOf(s.highest, max), label: t('الأعلى', 'Highest')),
    AppHeroStat(value: resultMarkOf(s.lowest, max), label: t('الأقل', 'Lowest')),
  ];
}

/// The hero's one line: where the marks came from and how many are graded.
String resultHeroLine(ResultsBoard b) {
  final s = b.stats;
  if (s.empty) return b.sourceLabel;
  return t('${b.sourceLabel}، صُحّح ${s.graded} من ${s.students}.', '${b.sourceLabel}, ${s.graded} of ${s.students} graded.');
}

/// A card's head row: the title in the section role and a small figure or link at the end.
class ResultCardHead extends StatelessWidget {
  const ResultCardHead(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context))),
        if (trailing != null) ...[AppSpace.gapXs, trailing!],
      ]);
}

/// Score distribution as the reference draws it: one bar per band with its count on top and the band under it; the
/// bands under the pass mark in the warm tone.
class ResultBandsCard extends StatelessWidget {
  const ResultBandsCard({super.key, required this.stats, this.passing = 50});
  final ResultStats stats;
  final double passing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final bins = stats.bins;
    final top = bins.fold<int>(0, (m, b) => b.count > m ? b.count : m);
    final label = AppType.overline(context).copyWith(color: c.textMedium, letterSpacing: 0);
    Widget bar(({int from, int to, int count}) b) {
      final low = b.to < passing;
      final h = top == 0 || b.count == 0 ? AppSpace.xxs : (_chartHeight * b.count / top).clamp(AppSpace.xxs, _chartHeight).toDouble();
      return Semantics(
        label: '${omrLtr('${b.from}–${b.to}%')}: ${resultStudentsText(b.count)}',
        excludeSemantics: true,
        child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${b.count}', textAlign: TextAlign.center, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpace.xxs),
          AppFill(
            value: h / _chartHeight,
            builder: (_, v) => Container(
              height: (_chartHeight * v).clamp(AppSpace.xxs, _chartHeight).toDouble(),
              decoration: BoxDecoration(
                gradient: low
                    ? c.kit.hotButton
                    : LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [set.b, set.a]),
                borderRadius: BorderRadius.circular(AppRadius.glyph),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          SizedBox(
            height: AppIconSize.md,
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(omrLtr('${b.from}–${b.to}'), maxLines: 1, style: label)),
          ),
        ]),
      );
    }

    return AppCard(
      key: const ValueKey('result.bands'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ResultCardHead(t('توزيع الدرجات', 'Score distribution'), trailing: Text(t('بالنسبة المئوية', 'In percent'), style: AppType.meta(context))),
        AppSpace.gapLg,
        SizedBox(
          height: _chartHeight + AppSpace.xxl + AppSpace.md,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final b in bins)
              Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs), child: bar(b))),
          ]),
        ),
      ]),
    );
  }
}

/// Question statistics: the number, the question, its bar and the share right (the low ones in the warm tone).
class ResultQuestionsCard extends StatelessWidget {
  const ResultQuestionsCard({super.key, required this.questions, this.onAll});
  final List<HardQuestion> questions;
  final VoidCallback? onAll;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      key: const ValueKey('result.hardest'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ResultCardHead(t('إحصاءات الأسئلة', 'Question statistics'),
            trailing: onAll == null ? null : AppButton.ghost(key: const ValueKey('result.questions.all'), label: t('كلها', 'All'), size: AppButtonSize.sm, onPressed: onAll)),
        for (final (i, q) in questions.indexed) ...[
          if (i > 0) Divider(height: AppSpace.lg, thickness: AppBorder.hairline, color: c.kit.line) else AppSpace.gapMd,
          Row(children: [
            SizedBox(
              width: AppTouch.min,
              child: Text(t('س${q.n}', 'Q${q.n}'), maxLines: 1, style: AppType.bodyStrong(context)),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                if (q.prompt.trim().isNotEmpty)
                  AutoDirText(q.prompt.trim(), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textDark)),
                const SizedBox(height: AppSpace.xxs),
                AppProgressBar(value: q.share, color: q.share < 40 ? c.kit.hot : null),
              ]),
            ),
            AppSpace.gapSm,
            Text(resultPct(q.share), style: AppType.bodyStrong(context)),
          ]),
        ],
      ]),
    );
  }
}

/// One row of a rail card: a tinted glyph, the words, and a link (or a chevron when the whole row is the link).
class ResultRailRow extends StatelessWidget {
  const ResultRailRow({super.key, required this.icon, required this.tone, required this.text, this.subtitle, this.link, this.onTap, this.linkKey});
  final IconData icon;
  final KitTone tone;
  final String text;
  final String? subtitle;

  /// The link's words; null draws a chevron and makes the whole row the link.
  final String? link;
  final VoidCallback? onTap;
  final Key? linkKey;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: Row(children: [
        AppIconBox(icon: icon, tone: tone),
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: onTap == null && link == null ? c.textMedium : c.textDark)),
            if (subtitle != null) Text(subtitle!, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
        ),
        if (link != null)
          AppButton.ghost(key: linkKey, label: link!, size: AppButtonSize.sm, onPressed: onTap)
        else if (onTap != null)
          Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textLight),
      ]),
    );
    if (link != null || onTap == null) return row;
    return Semantics(
      button: true,
      child: InkWell(key: linkKey, borderRadius: BorderRadius.circular(AppRadius.tile), onTap: onTap, child: row),
    );
  }
}

/// What is still open: papers not marked, scanned items waiting, keys to check. Nothing open: not drawn.
class ResultStillOpenCard extends StatelessWidget {
  const ResultStillOpenCard({super.key, required this.students, required this.scanItems, this.keyChecks = const [], this.onScans, this.onAnswers, this.onFixKey});
  final int students, scanItems;
  final List<KeyFixCandidate> keyChecks;
  final VoidCallback? onScans, onAnswers;
  final ValueChanged<KeyFixCandidate>? onFixKey;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (students == 0 && scanItems == 0 && keyChecks.isEmpty) return const SizedBox.shrink();
    return AppCard(
      key: const ValueKey('result.open'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ResultCardHead(t('باقي مفتوح', 'Still open')),
        AppSpace.gapXs,
        if (scanItems > 0)
          ResultRailRow(
              icon: Icons.document_scanner_outlined, tone: c.kit.warmTone, text: resultStillOpenText(0, scanItems),
              link: t('صحّح', 'Mark'), onTap: onScans, linkKey: const ValueKey('result.open.go')),
        if (students > 0)
          ResultRailRow(
              icon: Icons.rate_review_outlined, tone: c.kit.warn, text: resultStillOpenText(students, 0),
              link: t('صحّح', 'Mark'), onTap: onAnswers, linkKey: ValueKey(scanItems > 0 ? 'result.open.answers' : 'result.open.go')),
        for (final q in keyChecks.take(3))
          ResultRailRow(
              icon: Icons.key_rounded, tone: c.kit.live, text: t('س${q.n}: ${q.reason}', 'Q${q.n}: ${q.reason}'),
              link: t('صحّح المفتاح', 'Fix the key'), onTap: onFixKey == null ? null : () => onFixKey!(q), linkKey: ValueKey('result.keys.fix.${q.questionId}')),
        if (keyChecks.length > 3)
          Text(t('والمزيد في تحليل الأسئلة.', 'More in the item analysis.'), style: AppType.meta(context)),
      ]),
    );
  }
}

/// Publish the results: the ok-tone card, what will happen, who hears of it, the one button.
class ResultPublishPanel extends StatelessWidget {
  const ResultPublishPanel({
    super.key,
    required this.board,
    required this.students,
    required this.parents,
    this.onStudents,
    this.onParents,
    this.onPublish,
    this.busy = false,
    this.primary = true,
  });

  final ResultsBoard board;
  final bool students, parents, busy, primary;
  final ValueChanged<bool>? onStudents, onParents;
  final VoidCallback? onPublish;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final b = board;
    final plan = publishPlanOf(b, students: students, parents: parents);
    final toggles = b.publishable && !b.onlyImported;
    final parentsLocked = b.parentsTold || !students;
    final ok = c.kit.ok;
    return AppCard(
      key: const ValueKey('result.publish.card'),
      variant: AppCardVariant.tint,
      tone: ok,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(b.published ? t('النتائج منشورة', 'Results published') : t('انشر النتائج', 'Publish the results'), style: AppType.section(context).copyWith(color: ok.ink)),
        const SizedBox(height: AppSpace.xxs),
        Text(
          b.published ? t('منشورة ${AppTime.dateTime(b.publishedAt!)}', 'Published ${AppTime.dateTime(b.publishedAt!)}') : t('يوصل الطلاب درجاتهم وتفاصيل إجاباتهم.', 'Students get their marks and the detail of their answers.'),
          style: AppType.body(context).copyWith(height: 1.5),
        ),
        if (toggles) ...[
          AppSpace.gapXs,
          AppSwitchTile(
            key: const ValueKey('result.publish.students'),
            title: t('الطلاب', 'Students'),
            dense: true,
            value: students,
            onChanged: busy ? null : onStudents,
          ),
          if (b.hubServer)
            AppSwitchTile(
              key: const ValueKey('result.publish.parents'),
              title: t('بلّغ أولياء الأمور', 'Tell the parents'),
              dense: true,
              value: parents || b.parentsTold,
              onChanged: busy || parentsLocked ? null : onParents,
            ),
        ],
        AppSpace.gapXs,
        Text(plan.text, key: const ValueKey('result.publish.plan'), style: AppType.meta(context).copyWith(color: c.textDark, height: 1.5)),
        if (plan.note != null) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(plan.note!, style: AppType.meta(context).copyWith(height: 1.45)),
        ],
        if (plan.button != null) ...[
          AppSpace.gapMd,
          if (primary)
            AppButton.primary(key: const ValueKey('result.publish'), label: plan.button!, icon: Icons.send_rounded, expand: true, busy: busy, onPressed: busy ? null : onPublish)
          else
            AppButton.secondary(key: const ValueKey('result.publish'), label: plan.button!, icon: Icons.send_rounded, expand: true, busy: busy, onPressed: busy ? null : onPublish),
        ],
      ]),
    );
  }
}

/// The tools: the Data Lab column, the Excel import, the attempts, the Studio view. A switched-off one is not drawn.
class ResultToolsCard extends StatelessWidget {
  const ResultToolsCard({super.key, required this.lab, this.column, this.onDataLab, this.onImport, this.onAttempts, this.onStudio, this.enabled = true});
  final LabAccess lab;
  final String? column;
  final bool enabled;
  final VoidCallback? onDataLab, onImport, onAttempts, onStudio;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final labNote = switch (lab) {
      LabAccess.noCourse => t('غير مرتبط بدورة', 'Not linked to a course'),
      LabAccess.anonymous => t('مصحَّح بلا أسماء', 'Marked anonymously'),
      _ when column != null => t('آخر كتابة في «$column»', 'Last written to "$column"'),
      _ => null,
    };
    return AppCard(
      key: const ValueKey('result.tools'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ResultCardHead(t('أدوات', 'Tools')),
        AppSpace.gapXs,
        if (lab != LabAccess.hidden)
          ResultRailRow(
              linkKey: const ValueKey('result.datalab.open'),
              icon: Icons.table_chart_outlined, tone: c.kit.ok, text: t('اكتبها في عمود بمعمل البيانات', 'Write them to a Data Lab column'),
              subtitle: labNote, onTap: lab == LabAccess.ready && enabled ? onDataLab : null),
        if (onImport != null)
          ResultRailRow(linkKey: const ValueKey('result.import.row'), icon: Icons.upload_file_rounded, tone: c.kit.primaryTone, text: t('استيراد درجات من Excel', 'Import totals from Excel'), onTap: onImport),
        if (onAttempts != null)
          ResultRailRow(icon: Icons.assignment_outlined, tone: c.kit.partnerTone, text: t('المحاولات وتعديل الدرجات', 'Attempts and mark changes'), onTap: onAttempts),
        if (onStudio != null)
          ResultRailRow(linkKey: const ValueKey('result.export.studio'), icon: Icons.palette_outlined, tone: c.kit.warmTone, text: t('عرض في الاستوديو', 'View in Studio'), onTap: enabled ? onStudio : null),
      ]),
    );
  }
}
