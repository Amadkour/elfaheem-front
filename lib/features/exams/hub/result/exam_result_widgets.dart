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
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_bidi.dart' show AutoDirText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/profile/student_open.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/exam_info_fields.dart' show InfoColumn, infoSummary;
import 'package:flutter_education_app/features/exams/paper/review/omr_review.dart' show omrLtr, omrNum;
import 'package:flutter_education_app/features/exams/exam_rounds.dart' show ExamPeriod, periodLabel;
import 'package:flutter_education_app/features/exams/hub/result/exam_result_data.dart';
import 'package:flutter_education_app/features/exams/hub/result/key_fix.dart' show KeyFixCandidate;
import '../tea_sections.dart';

String resultPct(double? v) => v == null ? '—' : omrLtr(appPercent(v.round()));
String resultScore(double? score, double? max) => score == null ? '—' : omrLtr(appDigits('${omrNum(score)} / ${omrNum(max)}'));

/// The distribution chart's height and the outcome ring's size.
const _chartHeight = 114.0;

/// From this mark on the eight bands are whole marks.
const _wholeBands = 20.0;
const _donutSize = 116.0;

/// A rail card's mark: the icon's tint carries the colour, never a wash.
class _Mark extends StatelessWidget {
  const _Mark(this.icon, {this.color});
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ink = appInk(context, color ?? AppAreaScope.of(context).ink);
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
                  TextSpan(text: teaDigits('$label: '), style: AppType.meta(context)),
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
          series: [AppChartSeries(t('الطلاب', 'Students'), [for (final b in bins) b.count.toDouble()], color: AppAreaScope.of(context).ink)],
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
            trailing: onAll == null ? null : TeaLink(key: const ValueKey('result.questions.all'), t('كلها', 'All'), onTap: onAll)),
        for (final (i, q) in questions.indexed) ...[
          if (i > 0) Divider(height: AppSpace.lg, thickness: AppBorder.hairline, color: c.divider) else AppSpace.gapSm,
          // the number at the start, the share at the end; both keep their width until the line is too short
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Flexible(child: Text(teaDigits(t('السؤال ${q.n}', 'Question ${q.n}')), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context))),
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
            Text(teaDigits(t('الخطأ الأكثر: ${q.wrong} (${q.wrongCount})', 'Most chosen wrong: ${q.wrong} (${q.wrongCount})')), style: AppType.meta(context)),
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
            child: AppButton.ghost(key: const ValueKey('result.import'), label: t('عندك الدرجات في Excel؟ استوردها', 'Marks in Excel? Import them'), icon: Icons.upload_file_rounded, onPressed: onImport),
          ),
      ]),
    );
  }
}

enum _Filter { all, passed, failed, open }

/// Every student: the kit's table — a search once the list is long, a filter by outcome, one calm row each (a card each
/// on a phone).
class ResultStudentsCard extends StatefulWidget {
  const ResultStudentsCard({super.key, required this.entries, required this.anonymous, this.onOpen, this.wide = false, this.infoColumns = const []});
  final List<ResultEntry> entries;

  /// The information fields' columns (back D-2730), after the name.
  final List<InfoColumn> infoColumns;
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
    final q = _q.toLowerCase();
    return f && (q.isEmpty || e.name.toLowerCase().contains(q) || e.info.values.any((v) => v.toLowerCase().contains(q)));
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
            child: Text(t('ما لقينا شي مطابق', 'Nothing matches'), textAlign: TextAlign.center, style: AppType.body(context)),
          ),
          mobileCard: (context, e) => _StudentCard(entry: e, info: infoSummary(widget.infoColumns, e.info)),
          columns: [
            AppTableColumn<ResultEntry>(
              key: 'name',
              label: widget.anonymous ? 'exam_result_col_paper'.tr : 'exam_result_col_student'.tr,
              primary: true,
              flex: 4,
              cell: (context, e) => Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
                child: Row(children: [
                  StudentTap(id: widget.anonymous ? null : e.studentId, name: e.name, child: AppAvatar(name: e.name, size: AppIconSize.xl)),
                  AppSpace.gapSm,
                  Expanded(
                    child: StudentTap(
                      id: widget.anonymous ? null : e.studentId,
                      name: e.name,
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
            for (final c in widget.infoColumns)
              AppTableColumn<ResultEntry>(
                key: 'info.${c.key}',
                label: c.label,
                flex: 3,
                cell: (context, e) => Text(e.info[c.key] ?? '—', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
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
      if (e.keySent) AppStatusBadge(key: const ValueKey('result.tag.keySent'), label: t('أُرسل النموذج', 'Model answer sent'), icon: Icons.key_rounded, tone: AppTone.success, dense: true),
      if (!e.keySent && e.keyWaiting) AppStatusBadge(key: const ValueKey('result.tag.keyWaiting'), label: t('ينتظر التصحيح', 'Waiting for marking'), icon: Icons.hourglass_empty_rounded, tone: AppTone.warning, dense: true),
      if (e.repeated) AppStatusBadge(key: const ValueKey('result.tag.repeated'), label: resultInPeriodsText(e.periodCount), icon: Icons.content_copy_rounded, tone: AppTone.info, dense: true),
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
  const _StudentCard({required this.entry, this.info = ''});
  final ResultEntry entry;
  final String info;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    return Row(children: [
      StudentTap(id: e.studentId, name: e.name, child: AppAvatar(name: e.name, size: AppIconSize.xl)),
      AppSpace.gapSm,
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w600)),
          if (info.isNotEmpty) Text(info, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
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
  if (max == null) return appPercent(pct.round());
  return appNumber((pct * max / 10).round() / 10, decimals: 1);
}

/// The hero's four figures: the average out of the full mark, who passed, the highest, the lowest.
List<TeaStat> resultHeroStats(ResultStats s) {
  final max = resultCommonMax(s);
  return [
    (value: resultMarkOf(s.average, max), label: max == null ? t('المتوسط', 'Average') : t('المتوسط من ${appDigits(omrNum(max))}', 'Average of ${omrNum(max)}')),
    (value: s.passRate == null ? '—' : appPercent(s.passRate!.round()), label: t('نجحوا', 'Passed')),
    (value: resultMarkOf(s.highest, max), label: t('الأعلى', 'Highest')),
    (value: resultMarkOf(s.lowest, max), label: t('الأقل', 'Lowest')),
  ];
}

/// The hero's one line: where the marks came from and how many are graded.
String resultHeroLine(ResultsBoard b) {
  final s = b.stats;
  if (s.empty) return b.sourceLabel;
  return t('${b.sourceLabel}، صُحّح ${appNumber(s.graded)} من ${appNumber(s.students)}.', '${b.sourceLabel}, ${s.graded} of ${s.students} graded.');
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
    final common = resultCommonMax(stats);
    // a short paper (out of 5 or 10) has no eight whole bands: percent there
    final max = common != null && common >= _wholeBands ? common : null;
    final bins = stats.bandsOf(max);
    final top = bins.fold<int>(0, (m, b) => b.count > m ? b.count : m);
    final label = AppType.overline(context).copyWith(color: c.textMedium, letterSpacing: 0, fontWeight: FontWeight.w400);
    Widget bar(({String label, double upTo, int count}) b) {
      final low = b.upTo <= passing;
      // the design's scale: every paper counts, the first one the most
      final h = top == 0 || b.count == 0 ? AppSpace.xxs : (_chartHeight * (.28 + .72 * (b.count / top))).clamp(AppSpace.xxs, _chartHeight).toDouble();
      return Semantics(
        label: '${omrLtr(appDigits(b.label))}: ${resultStudentsText(b.count)}',
        excludeSemantics: true,
        child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(appNumber(b.count), textAlign: TextAlign.center, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpace.xxs),
          AppFill(
            value: h / _chartHeight,
            builder: (_, v) => Container(
              height: (_chartHeight * v).clamp(AppSpace.xxs, _chartHeight).toDouble(),
              decoration: BoxDecoration(
                gradient: low
                    ? c.kit.hotButton
                    : LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [set.b, set.a]),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.chip), bottom: Radius.circular(AppSpace.hair)),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          SizedBox(
            height: AppIconSize.md,
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(omrLtr(appDigits(b.label)), maxLines: 1, style: label)),
          ),
        ]),
      );
    }

    return AppCard(
      key: const ValueKey('result.bands'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ResultCardHead(t('توزيع الدرجات', 'Score distribution'), trailing: Text(max == null ? t('بالنسبة المئوية', 'In percent') : t('من ${appDigits(omrNum(max))}', 'Out of ${omrNum(max)}'), style: AppType.meta(context))),
        AppSpace.gapLg,
        SizedBox(
          height: _chartHeight + AppSpace.xxl + AppSpace.md,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final b in bins)
              Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.hair + AppBorder.hairline), child: bar(b))),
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
            trailing: onAll == null ? null : TeaLink(key: const ValueKey('result.questions.all'), t('كلها', 'All'), onTap: onAll)),
        for (final (i, q) in questions.indexed) ...[
          if (i > 0) const TeaDash(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            child: Row(children: [
              SizedBox(
                width: _numberWidth,
                child: Text(teaDigits(t('س${appNumber(q.n)}', 'Q${q.n}')), maxLines: 1, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                  if (q.prompt.trim().isNotEmpty)
                    AutoDirText(q.prompt.trim(), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textDark)),
                  const SizedBox(height: AppSpace.xxs),
                  _QuestionBar(share: q.share),
                ]),
              ),
              SizedBox(
                width: _numberWidth,
                child: Text(resultPct(q.share), textAlign: TextAlign.end, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
        ],
      ]),
    );
  }

  static const double _numberWidth = 64;
}

/// A question's share right: the area's gradient, the hot one for a question most of the class missed.
class _QuestionBar extends StatelessWidget {
  const _QuestionBar({required this.share});
  final double share;

  static const double _low = 40;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: ColoredBox(
        color: c.kit.primaryTone.tint,
        child: SizedBox(
          height: AppSpace.xs,
          child: AppFill(
            value: (share / 100).clamp(0, 1).toDouble(),
            builder: (_, v) => FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: v,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  gradient: share < _low
                      ? c.kit.hotButton
                      : LinearGradient(begin: AlignmentDirectional.centerStart, end: AlignmentDirectional.centerEnd, colors: [set.b, set.a]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One row of a rail card: a tinted glyph, the words, and a link (or a chevron when the whole row is the link).
class ResultRailRow extends StatelessWidget {
  const ResultRailRow({super.key, required this.icon, required this.tone, required this.text, this.subtitle, this.link, this.onTap, this.linkKey, this.last = false});
  final IconData icon;
  final KitTone tone;
  final String text;
  final String? subtitle;

  /// The link's words; null draws a chevron and makes the whole row the link.
  final String? link;
  final VoidCallback? onTap;
  final Key? linkKey;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return TeaRow(
      key: linkKey,
      icon: icon,
      tone: tone,
      title: text,
      subtitle: subtitle,
      last: last,
      onTap: onTap,
      trailing: link != null
          ? Text(link!, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700))
          : onTap == null
              ? null
              : Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textLight),
    );
  }
}

/// The rows of a rail card, the last without its rule.
List<Widget> _rows(List<ResultRailRow> rows) => [
      for (final (i, r) in rows.indexed)
        ResultRailRow(icon: r.icon, tone: r.tone, text: r.text, subtitle: r.subtitle, link: r.link, onTap: r.onTap, linkKey: r.linkKey, last: i == rows.length - 1),
    ];

/// What is still open: papers not marked, scanned items waiting, keys to check. Nothing open: not drawn.
class ResultStillOpenCard extends StatelessWidget {
  const ResultStillOpenCard({super.key, required this.students, required this.scanItems, this.appeals = 0, this.keyChecks = const [], this.onScans, this.onAnswers, this.onAppeals, this.onFixKey});
  final int students, scanItems, appeals;
  final List<KeyFixCandidate> keyChecks;
  final VoidCallback? onScans, onAnswers, onAppeals;
  final ValueChanged<KeyFixCandidate>? onFixKey;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (students == 0 && scanItems == 0 && appeals == 0 && keyChecks.isEmpty) return const SizedBox.shrink();
    return AppCard(
      key: const ValueKey('result.open'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ResultCardHead(t('بقي مفتوحًا', 'Still open')),
        AppSpace.gapXs,
        ..._rows([
          if (scanItems > 0)
            ResultRailRow(
                icon: Icons.document_scanner_outlined, tone: c.kit.accent(AppAccent.sun), text: resultStillOpenText(0, scanItems),
                link: t('صحّح', 'Mark'), onTap: onScans, linkKey: const ValueKey('result.open.go')),
          if (students > 0)
            ResultRailRow(
                icon: Icons.rate_review_outlined, tone: c.kit.accent(AppAccent.sun), text: resultStillOpenText(students, 0),
                link: t('صحّح', 'Mark'), onTap: onAnswers, linkKey: ValueKey(scanItems > 0 ? 'result.open.answers' : 'result.open.go')),
          if (appeals > 0)
            ResultRailRow(
                icon: Icons.outlined_flag_rounded, tone: c.kit.warmTone,
                text: countText(appeals, ar1: 'اعتراض واحد', ar2: 'اعتراضان', arFew: '{n} اعتراضات', arMany: '{n} اعتراضًا', en1: '1 appeal', en: '{n} appeals'),
                link: t('راجع', 'Review'), onTap: onAppeals, linkKey: const ValueKey('result.open.appeals')),
          for (final q in keyChecks.take(3))
            ResultRailRow(
                icon: Icons.key_rounded, tone: c.kit.error, text: teaDigits(t('س${appNumber(q.n)}: ${appDigits(q.reason)}', 'Q${q.n}: ${q.reason}')),
                link: t('صحّح المفتاح', 'Fix the key'), onTap: onFixKey == null ? null : () => onFixKey!(q), linkKey: ValueKey('result.keys.fix.${q.questionId}')),
        ]),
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
    this.onParents,
    this.onPublish,
    this.busy = false,
  });

  final ResultsBoard board;
  final bool students, parents, busy;
  final ValueChanged<bool>? onParents;
  final VoidCallback? onPublish;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final b = board;
    final plan = publishPlanOf(b, students: students, parents: parents);
    final toggles = b.publishable && !b.onlyImported;
    final parentsLocked = b.parentsTold || !students;
    final ink = c.onHero;
    final soft = AppType.label(context).copyWith(color: c.onHeroMuted, fontWeight: FontWeight.w400, height: 1.6);
    final seen = b.visibleOnPublish;
    final label = plan.button == null || b.published || seen <= 0
        ? plan.button
        : countText(seen, ar1: 'انشر لطالب واحد', ar2: 'انشر لطالبين', arFew: 'انشر لـ{n} طلاب', arMany: 'انشر لـ{n} طالبًا', en1: 'Publish to 1 student', en: 'Publish to {n} students');
    Widget toggle(Key key, String title, bool value, ValueChanged<bool>? on) => Padding(
          padding: const EdgeInsets.only(top: AppSpace.sm),
          child: Row(children: [
            Expanded(child: Text(title, style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w600))),
            AppSwitch(
                key: key, value: value, semanticLabel: title, activeColor: Color.lerp(c.kit.ok.ink, c.kit.ok.color, .2), inactiveColor: ink.withValues(alpha: .3), onChanged: on),
          ]),
        );
    return TeaGreenCard(key: const ValueKey('result.publish.card'), children: [
      Text(b.published ? t('النتائج منشورة', 'Results published') : t('انشر النتائج', 'Publish the results'), style: AppType.section(context).copyWith(color: ink)),
      AppSpace.gapXs,
      Text(
          b.published
              ? t('منشورة ${AppTime.dateTime(b.publishedAt!)}', 'Published ${AppTime.dateTime(b.publishedAt!)}')
              : t('تصل الطلاب درجاتهم وتفاصيل إجاباتهم.', 'Students get their marks and the detail of their answers.'),
          style: soft),
      if (toggles && b.hubServer)
        toggle(const ValueKey('result.publish.parents'), t('أبلِغ أولياء الأمور', 'Tell the parents'), parents || b.parentsTold, busy || parentsLocked ? null : onParents),
      // what is not the plain case is said: some are held back, nothing to publish, imported totals
      if (plan.button == null || b.heldOnPublish > 0) ...[
        AppSpace.gapXs,
        Text(appDigits(plan.text), key: const ValueKey('result.publish.plan'), style: soft),
      ],
      if (plan.note != null) ...[const SizedBox(height: AppSpace.xxs), Text(plan.note!, style: soft)],
      if (label != null) ...[
        AppSpace.gapSm,
        TeaLight(key: const ValueKey('result.publish'), label: label, icon: Icons.send_rounded, busy: busy, onTap: busy ? null : onPublish),
      ],
    ]);
  }
}

/// The tools: the Data Lab column, the Excel import, the attempts, the Studio view. A switched-off one is not drawn.
class ResultToolsCard extends StatelessWidget {
  const ResultToolsCard({super.key, required this.lab, this.column, this.onDataLab, this.onImport, this.onAttempts, this.onStudio, this.onUnpublish, this.enabled = true});
  final LabAccess lab;
  final String? column;
  final bool enabled;
  
  /// Students stop seeing the results; null while they are not published.
  final VoidCallback? onDataLab, onImport, onAttempts, onStudio, onUnpublish;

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
        ..._rows([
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
          if (onUnpublish != null)
            ResultRailRow(linkKey: const ValueKey('result.unpublish'), icon: Icons.visibility_off_outlined, tone: c.kit.error, text: t('إلغاء النشر', 'Unpublish'), onTap: onUnpublish),
        ]),
      ]),
    );
  }
}

// ── rounds «الدفعات» (D-2809) ─────────────────────────────────────────────────────────────────────────────────────────

/// «الدفعة ٣ · بدأت الأحد ١٤ ديسمبر · ٢٨ طالبًا».
String resultRoundLine({required String name, DateTime? openedAt, required int students}) {
  final parts = <String>[
    name,
    if (openedAt != null) t('بدأت ${AppTime.date(openedAt, pattern: 'EEEE d MMMM')}', 'started ${AppTime.date(openedAt, pattern: 'EEEE d MMMM')}'),
    resultStudentsText(students),
  ];
  return parts.join(' · ');
}

/// Under the page's header when the exam has more than one round: «الدفعة الحالية | الأرشيف (٢)», the current round's
/// line, and its period chips (a filter only) when it spans more than one period. An exam with one round never draws it.
class ResultRoundBar extends StatelessWidget {
  const ResultRoundBar({
    super.key,
    required this.archive,
    required this.archiveCount,
    required this.onArchive,
    this.line = '',
    this.periods = const [],
    this.period,
    this.onPeriod,
  });

  /// The archive is open (false = the current round).
  final bool archive;

  /// Earlier rounds (`current_round − 1`).
  final int archiveCount;
  final ValueChanged<bool> onArchive;

  /// The current round in one line ([resultRoundLine]).
  final String line;

  /// The current round's periods; chips only when there are two or more.
  final List<ExamPeriod> periods;
  final String? period;
  final ValueChanged<String?>? onPeriod;

  @override
  Widget build(BuildContext context) {
    return Column(key: const ValueKey('result.roundBar'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppTabs(
        key: const ValueKey('result.roundTabs'),
        expand: true,
        items: [
          AppTabItem(t('الدفعة الحالية', 'Current round'), icon: Icons.groups_rounded),
          AppTabItem(t('الأرشيف', 'Archive'), icon: Icons.inventory_2_outlined, count: archiveCount),
        ],
        index: archive ? 1 : 0,
        onChanged: (i) => onArchive(i == 1),
      ),
      if (!archive && line.isNotEmpty) ...[
        AppSpace.gapXs,
        Text(line, key: const ValueKey('result.roundLine'), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
      ],
      if (!archive && periods.length > 1 && onPeriod != null) ...[
        AppSpace.gapXs,
        Wrap(key: const ValueKey('result.periodChips'), spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
          AppChip(label: t('كل الفترات', 'All periods'), selected: period == null, onTap: () => onPeriod!(null)),
          for (final p in periods)
            AppChip(key: ValueKey('result.period.${p.id}'), label: periodLabel(p, withStudents: false), count: p.students, selected: period == p.id, onTap: () => onPeriod!(p.id)),
        ]),
      ],
    ]);
  }
}
