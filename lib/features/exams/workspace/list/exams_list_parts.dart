// T01, the teacher's exams list: the pure rows and the plain-value view (exams redesign P2).
//
//   buildExamsListRows(data, now:)   one `ExamsListRow` per exam: stage (ws_state), meta, one fact, progress, the
//                                    next step's word and the tab it opens (examFirstTab)
//   examsListChipOf(stage)           which filter chip an exam sits under (all excludes the archive)
//   examsListAttention(rows)         at most 3 «يحتاجك الآن» cards: live first, then grading, then unpublished results
//   ExamsListView(...)               hero + cards + chips + search + course dropdown + the list (a table on a wide
//                                    page, stacked rows on a phone) + the phone's «اختبار جديد» button and the
//                                    spacer under the last row. Plain values: the layout harness pumps it.
//
// Tests: test/ui/exam_ws_list_layout_test.dart, test/org/exam_ws_list_test.dart.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_all.dart';
import 'package:flutter_education_app/features/exams/hub/hub_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

/// The filter chips, in order.
enum ExamsListChip { all, draft, scheduled, live, grading, finished }

String examsListChipLabel(ExamsListChip c) => xw(switch (c) {
      ExamsListChip.all => 'xw_p2_chip_all',
      ExamsListChip.draft => 'xw_p2_chip_draft',
      ExamsListChip.scheduled => 'xw_p2_chip_scheduled',
      ExamsListChip.live => 'xw_p2_chip_live',
      ExamsListChip.grading => 'xw_p2_chip_grading',
      ExamsListChip.finished => 'xw_p2_chip_finished',
    });

/// The chip [s] belongs to (the «الكل» chip holds everything but the archive, so it is not returned here).
ExamsListChip examsListChipOf(ExamStage s) => switch (s) {
      ExamStage.draft => ExamsListChip.draft,
      ExamStage.scheduled => ExamsListChip.scheduled,
      ExamStage.live || ExamStage.paused || ExamStage.printing || ExamStage.sat => ExamsListChip.live,
      ExamStage.grading || ExamStage.results => ExamsListChip.grading,
      ExamStage.finished => ExamsListChip.finished,
    };

IconData examsListStageIcon(ExamStage s) => switch (s) {
      ExamStage.draft => Icons.description_outlined,
      ExamStage.scheduled => Icons.calendar_month_outlined,
      ExamStage.live || ExamStage.paused => Icons.schedule_rounded,
      ExamStage.printing || ExamStage.sat => Icons.print_outlined,
      ExamStage.grading => Icons.edit_outlined,
      ExamStage.results => Icons.send_rounded,
      ExamStage.finished => Icons.archive_outlined,
    };

/// One line of the list.
class ExamsListRow {
  const ExamsListRow({
    required this.exam,
    required this.stage,
    required this.title,
    required this.meta,
    required this.pillLabel,
    required this.fact,
    required this.actionLabel,
    required this.tab,
    required this.course,
    this.progress,
  });

  final AllExam exam;
  final ExamStage stage;
  final String title, meta, pillLabel, fact, actionLabel;
  final WsTab tab;

  /// The home course's id (the course dropdown), null = none.
  final int? course;

  /// 0..1 where the exam has a count to fill (submitted / expected, graded / expected); null = no bar.
  final double? progress;

  int get id => exam.id;
  bool get archived => exam.status == 'archived';
  ExamsListChip get chip => examsListChipOf(stage);
}

String _actionWord(ExamWsFacts f, ExamStage s, DateTime? now) {
  switch (s) {
    case ExamStage.live:
    case ExamStage.paused:
    case ExamStage.printing:
    case ExamStage.sat:
    case ExamStage.finished:
      return xw('xw_p2_act_live');
    case ExamStage.scheduled:
      return xw('xw_p2_act_preview');
    case ExamStage.draft:
      return xw('xw_p2_act_continue');
    case ExamStage.grading:
      return xw('xw_p2_act_grade');
    case ExamStage.results:
      return f.resultsVisible ? xw('xw_p2_act_live') : xw('xw_p2_act_publish_results');
  }
}

String _pill(AllExam e, ExamStage s, DateTime? now) {
  if (s == ExamStage.live && e.endsAt != null) {
    final left = e.endsAt!.difference(now ?? DateTime.now().toUtc()).inMinutes;
    if (left > 0) return xwFill('xw_p2_live_left', {'n': appNumber(left)});
  }
  return examStageLabel(s);
}

/// The list rows (every exam, archive included; the filter decides what is shown).
List<ExamsListRow> buildExamsListRows(AllExamsData d, {DateTime? now}) {
  final out = <ExamsListRow>[];
  for (final e in d.exams) {
    final f = ExamWsFacts(e);
    final s = examStageOf(f, now: now);
    final g = e.grading;
    double? progress;
    if (g?.expected != null && g!.expected! > 0) {
      final done = s == ExamStage.live || s == ExamStage.paused ? g.submitted : (s == ExamStage.grading ? (g.graded ?? 0) : null);
      if (done != null) progress = (done / g.expected!).clamp(0.0, 1.0);
    }
    final course = d.courseName(e) ?? d.orgName(e);
    final q = e.questionCount > 0 ? xwCount(e.questionCount, 'xw_p2_questions_of') : null;
    out.add(ExamsListRow(
      exam: e,
      stage: s,
      title: e.displayTitle,
      meta: [if (course != null && course.isNotEmpty) course, hubTypeLabel(e.type), ?q].join(' · '),
      pillLabel: _pill(e, s, now),
      fact: hubStatusText(e, now: now),
      actionLabel: _actionWord(f, s, now),
      tab: examFirstTab(s),
      course: e.courseId,
      progress: progress,
    ));
  }
  // newest first, as the hub did
  out.sort((a, b) {
    final wa = a.exam.when, wb = b.exam.when;
    if (wa != null && wb != null && wa != wb) return wb.compareTo(wa);
    return b.id.compareTo(a.id);
  });
  return out;
}

/// What the person narrowed the list to.
List<ExamsListRow> filterExamsListRows(List<ExamsListRow> rows, {ExamsListChip chip = ExamsListChip.all, int? course, bool noCourse = false, String query = ''}) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  return [
    for (final r in rows)
      if (chip == ExamsListChip.all ? !r.archived : (chip == ExamsListChip.finished ? (r.chip == chip || r.archived) : r.chip == chip && !r.archived))
        if (noCourse ? r.course == null : (course == null || r.exam.inCourse(course)))
          if (words.every('${r.title} ${r.meta}'.toLowerCase().contains)) r,
  ];
}

/// How many rows each chip holds (course and query applied).
Map<ExamsListChip, int> examsListCounts(List<ExamsListRow> rows, {int? course, bool noCourse = false, String query = ''}) => {
      for (final c in ExamsListChip.values) c: filterExamsListRows(rows, chip: c, course: course, noCourse: noCourse, query: query).length,
    };

/// «يحتاجك الآن»: live exams first (students are sitting), then answers waiting, then results not published; at
/// most 3. [total] (the title's number) counts every one that qualifies.
({List<ExamsListRow> cards, int total}) examsListAttention(List<ExamsListRow> rows) {
  int rank(ExamsListRow r) {
    if (r.archived) return 9;
    return switch (r.stage) {
      ExamStage.live || ExamStage.paused => 0,
      ExamStage.grading => 1,
      ExamStage.results => ExamWsFacts(r.exam).resultsVisible ? 9 : 2,
      _ => 9,
    };
  }

  final hits = [for (final r in rows) if (rank(r) < 9) r]..sort((a, b) => rank(a).compareTo(rank(b)));
  return (cards: hits.take(3).toList(), total: hits.length);
}

String examsListHeadline(int n) => xwCount(n, 'xw_p2_headline');

// ─────────────────────────────── the view ───────────────────────────────

/// A list of exams as the teacher's tab draws it. [rows] are already filtered.
class ExamsListView extends StatelessWidget {
  const ExamsListView({
    super.key,
    required this.rows,
    required this.attention,
    required this.attentionTotal,
    required this.counts,
    required this.chip,
    required this.onChip,
    required this.courses,
    required this.course,
    required this.onCourse,
    required this.searchController,
    required this.onQuery,
    required this.onOpen,
    required this.onNew,
    this.onGradePapers,
    this.onClassic,
    this.onBank,
    this.loading = false,
    this.error,
    this.onRetry,
    this.empty = false,
  });

  final List<ExamsListRow> rows, attention;
  final int attentionTotal;
  final Map<ExamsListChip, int> counts;
  final ExamsListChip chip;
  final ValueChanged<ExamsListChip> onChip;

  /// (id, name) of the courses that have exams; the dropdown also offers «كل الدورات».
  final List<(int, String)> courses;

  /// null = all · [kExamsNoCourse] = the exams without one.
  final int? course;
  final ValueChanged<int?> onCourse;
  final TextEditingController searchController;
  final ValueChanged<String> onQuery;
  final void Function(ExamsListRow row) onOpen;
  final VoidCallback onNew;
  final VoidCallback? onGradePapers;

  /// The picked course's older exams and live quiz; null = no course picked.
  final VoidCallback? onClassic;

  /// The picked course's question bank.
  final VoidCallback? onBank;
  final bool loading, empty;
  final String? error;
  final VoidCallback? onRetry;

  static const kExamsNoCourse = -1;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= AppWidth.reading.max;
    return Stack(children: [
      CustomScrollView(slivers: [
        SliverToBoxAdapter(child: _Head(wide: wide, n: attentionTotal, onNew: onNew, onGrade: onGradePapers, hasData: !loading && error == null)),
        if (loading)
          const SliverToBoxAdapter(child: AppListSkeleton(items: 6))
        else if (error != null)
          SliverToBoxAdapter(child: AppErrorState(title: xw('xw_p2_error'), message: error, onRetry: onRetry))
        else if (empty)
          SliverToBoxAdapter(
              child: AppEmpty(icon: Icons.fact_check_outlined, title: xw('xw_p2_empty_title'), message: xw('xw_p2_empty_body'), actionLabel: xw('xw_p2_new'), onAction: onNew, hot: true))
        else ...[
          if (attention.isNotEmpty) SliverToBoxAdapter(child: _Attention(cards: attention, wide: wide, onOpen: onOpen)),
          SliverToBoxAdapter(child: _Filters(wide: wide, state: this)),
          if (rows.isEmpty)
            SliverToBoxAdapter(child: AppEmpty(icon: Icons.search_off_rounded, title: xw('xw_p2_none_here'), message: xw('xw_p2_none_here_body')))
          else
            _ListCard(rows: rows, wide: wide, onOpen: onOpen),
        ],
        if (onClassic != null && !loading)
          SliverToBoxAdapter(
              child: Padding(
            padding: const EdgeInsets.only(top: AppSpace.sm),
            child: Wrap(alignment: WrapAlignment.center, spacing: AppSpace.md, children: [
              if (onBank != null) AppButton.link(key: const ValueKey('exams.list.bank'), label: xw('xw_p9_bank'), icon: Icons.quiz_outlined, onPressed: onBank),
              AppButton.link(key: const ValueKey('exams.list.classic'), label: xw('xw_p9_classic'), icon: Icons.history_rounded, onPressed: onClassic),
            ]),
          )),
        // the phone's button floats above the bar: the list ends with its height so it never covers the last row
        SliverToBoxAdapter(child: SizedBox(height: wide ? AppSpace.xl : AppSpace.xxl + AppSpace.xl)),
      ]),
      if (!wide && !empty && error == null && !loading)
        PositionedDirectional(
          end: AppSpace.md,
          bottom: AppSpace.md,
          child: AppButton.hot(key: const ValueKey('exams.list.new'), label: xw('xw_p2_new'), icon: Icons.add_rounded, onPressed: onNew),
        ),
    ]);
  }
}

class _Head extends StatelessWidget {
  const _Head({required this.wide, required this.n, required this.onNew, required this.onGrade, required this.hasData});
  final bool wide, hasData;
  final int n;
  final VoidCallback onNew;
  final VoidCallback? onGrade;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final title = hasData ? examsListHeadline(n) : xw('xw_p2_kicker');
    final gutter = EdgeInsets.fromLTRB(AppSpace.gutter(MediaQuery.sizeOf(context).width), wide ? AppSpace.lg : AppSpace.xs, AppSpace.gutter(MediaQuery.sizeOf(context).width), AppSpace.md);
    if (!wide) {
      return Padding(padding: gutter, child: Text(title, style: AppType.body(context).copyWith(color: c.textMedium), maxLines: 2, overflow: TextOverflow.ellipsis));
    }
    return Padding(
      padding: gutter,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(xw('xw_p2_kicker'), style: AppType.kicker(context)),
            const SizedBox(height: AppSpace.xxs),
            Text(title, style: AppType.display(context), maxLines: 2, overflow: TextOverflow.ellipsis),
          ]),
        ),
        const SizedBox(width: AppSpace.md),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          if (onGrade != null) AppButton(key: const ValueKey('exams.list.grade'), label: xw('xw_p2_grade_papers'), icon: Icons.photo_camera_outlined, variant: AppButtonVariant.secondary, onPressed: onGrade),
          AppButton.hot(key: const ValueKey('exams.list.new'), label: xw('xw_p2_new'), icon: Icons.add_rounded, onPressed: onNew),
        ]),
      ]),
    );
  }
}

class _GlyphTile extends StatelessWidget {
  const _GlyphTile(this.stage);
  final ExamStage stage;

  @override
  Widget build(BuildContext context) {
    final tone = examStageTone(context, stage);
    return Container(
      width: AppTouch.min,
      height: AppTouch.min,
      decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.nav)),
      child: Icon(examsListStageIcon(stage), color: tone.ink, size: AppIconSize.md),
    );
  }
}

class _Attention extends StatelessWidget {
  const _Attention({required this.cards, required this.wide, required this.onOpen});
  final List<ExamsListRow> cards;
  final bool wide;
  final void Function(ExamsListRow) onOpen;

  @override
  Widget build(BuildContext context) {
    final g = AppSpace.gutter(MediaQuery.sizeOf(context).width);
    Widget card(ExamsListRow r) => AppCard(
          key: ValueKey('exams.list.attention.${r.id}'),
          onTap: () => onOpen(r),
          padding: const EdgeInsets.all(AppSpace.sm),
          child: Row(children: [
            _GlyphTile(r.stage),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                if (wide) Padding(padding: const EdgeInsets.only(bottom: AppSpace.xxs), child: Align(alignment: AlignmentDirectional.centerStart, child: ExamStatePill(stage: r.stage, label: r.pillLabel))),
                Text(r.title, style: AppType.bodyStrong(context), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(r.fact, style: AppType.meta(context).copyWith(color: context.colors.textMedium), maxLines: 2, overflow: TextOverflow.ellipsis),
              ]),
            ),
            const SizedBox(width: AppSpace.xs),
            AppButton(label: r.actionLabel, size: AppButtonSize.sm, variant: AppButtonVariant.tonal, onPressed: () => onOpen(r)),
          ]),
        );
    return Padding(
      padding: EdgeInsets.fromLTRB(g, 0, g, AppSpace.md),
      child: wide
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: AppSpace.md),
                Expanded(child: card(cards[i])),
              ],
            ])
          : Column(children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(height: AppSpace.xs),
                card(cards[i]),
              ],
            ]),
    );
  }
}

class _Filters extends StatelessWidget {
  const _Filters({required this.wide, required this.state});
  final bool wide;
  final ExamsListView state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    final g = AppSpace.gutter(MediaQuery.sizeOf(context).width);
    final tabs = AppTabs(
      items: [
        for (final c in ExamsListChip.values) AppTabItem(examsListChipLabel(c), count: c == ExamsListChip.all ? s.counts[c] : null),
      ],
      index: ExamsListChip.values.indexOf(s.chip),
      onChanged: (i) => s.onChip(ExamsListChip.values[i]),
    );
    final dropdown = AppDropdown<int?>(
      key: const ValueKey('exams.list.course'),
      value: s.course,
      hint: Text(xw('xw_p2_all_courses')),
      decoration: InputDecoration(hintText: xw('xw_p2_all_courses')),
      items: [
        DropdownMenuItem<int?>(value: null, child: Text(xw('xw_p2_all_courses'), overflow: TextOverflow.ellipsis)),
        for (final (id, name) in s.courses) DropdownMenuItem<int?>(value: id, child: Text(name, overflow: TextOverflow.ellipsis)),
        DropdownMenuItem<int?>(value: ExamsListView.kExamsNoCourse, child: Text(xw('xw_p2_no_course'))),
      ],
      onChanged: s.onCourse,
    );
    final search = AppSearchField(key: const ValueKey('exams.list.search'), hint: xw('xw_p2_search_hint'), controller: s.searchController, onChanged: s.onQuery);
    return Padding(
      padding: EdgeInsets.fromLTRB(g, 0, g, AppSpace.md),
      child: wide
          ? Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Expanded(flex: 3, child: Row(children: [
                Expanded(child: search),
                const SizedBox(width: AppSpace.xs),
                SizedBox(width: AppWidth.chip + AppSpace.xl, child: dropdown),
              ])),
              const SizedBox(width: AppSpace.md),
              Flexible(flex: 4, child: tabs),
            ])
          : Column(children: [
              tabs,
              const SizedBox(height: AppSpace.sm),
              search,
              const SizedBox(height: AppSpace.xs),
              LayoutBuilder(builder: (context, box) {
                final grade = s.onGradePapers == null
                    ? null
                    : AppButton(key: const ValueKey('exams.list.grade'), label: xw('xw_p2_grade_papers'), icon: Icons.photo_camera_outlined, variant: AppButtonVariant.secondary, onPressed: s.onGradePapers);
                // a very narrow phone puts the button under the course filter instead of squeezing both
                if (grade == null || box.maxWidth < AppWidth.control) {
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    dropdown,
                    if (grade != null) ...[AppSpace.gapXs, Align(alignment: AlignmentDirectional.centerStart, child: grade)],
                  ]);
                }
                return Row(children: [Expanded(child: dropdown), AppSpace.gapXs, grade]);
              }),
            ]),
    );
  }
}

/// The list's card as slivers: only the rows on screen are built (an organization can have hundreds).
class _ListCard extends StatelessWidget {
  const _ListCard({required this.rows, required this.wide, required this.onOpen});
  final List<ExamsListRow> rows;
  final bool wide;
  final void Function(ExamsListRow) onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final line = Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.kit.line);
    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: AppSpace.gutter(MediaQuery.sizeOf(context).width)),
      sliver: DecoratedSliver(
        decoration: BoxDecoration(color: c.cardBg, boxShadow: AppShadow.card(context), borderRadius: BorderRadius.circular(AppRadius.cardFor(MediaQuery.sizeOf(context).width))),
        sliver: SliverMainAxisGroup(slivers: [
          if (wide) const SliverToBoxAdapter(child: _Columns()),
          SliverList.separated(
            itemCount: rows.length,
            separatorBuilder: (_, _) => line,
            itemBuilder: (_, i) => Material(
              type: MaterialType.transparency,
              child: wide ? _WideRow(row: rows[i], onOpen: onOpen) : _PhoneRow(row: rows[i], onOpen: onOpen),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Columns extends StatelessWidget {
  const _Columns();

  @override
  Widget build(BuildContext context) {
    final s = AppType.meta(context).copyWith(color: context.colors.textMedium);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
      child: Row(children: [
        const SizedBox(width: AppTouch.min + AppSpace.sm),
        Expanded(flex: 5, child: Text(xw('xw_p2_col_exam'), style: s)),
        Expanded(flex: 2, child: Text(xw('xw_p2_col_status'), style: s)),
        Expanded(flex: 3, child: Text(xw('xw_p2_col_progress'), style: s)),
        const SizedBox(width: AppWidth.chip - AppSpace.xl),
      ]),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar(this.value, this.stage);
  final double value;
  final ExamStage stage;

  @override
  Widget build(BuildContext context) {
    final tone = examStageTone(context, stage);
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: SizedBox(
        height: AppSpace.xs,
        child: Stack(children: [
          Positioned.fill(child: ColoredBox(color: context.colors.kit.track)),
          Positioned.fill(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(widthFactor: value <= 0 ? 0.001 : value, heightFactor: 1, child: ColoredBox(color: tone.color)),
            ),
          ),
        ]),
      ),
    );
  }
}

class _WideRow extends StatelessWidget {
  const _WideRow({required this.row, required this.onOpen});
  final ExamsListRow row;
  final void Function(ExamsListRow) onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      key: ValueKey('exams.list.row.${row.id}'),
      onTap: () => onOpen(row),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
        child: Row(children: [
          _GlyphTile(row.stage),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            flex: 5,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(row.title, style: AppType.bodyStrong(context), maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(row.meta, style: AppType.meta(context).copyWith(color: c.textMedium), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
          Expanded(flex: 2, child: Align(alignment: AlignmentDirectional.centerStart, child: ExamStatePill(stage: row.stage, label: row.pillLabel))),
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: AppSpace.md),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (row.progress != null) ...[_Bar(row.progress!, row.stage), const SizedBox(height: AppSpace.xxs)],
                Text(row.fact, style: AppType.meta(context).copyWith(color: c.textMedium), maxLines: 2, overflow: TextOverflow.ellipsis),
              ]),
            ),
          ),
          SizedBox(
            width: AppWidth.chip - AppSpace.xl,
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: AppButton(label: row.actionLabel, size: AppButtonSize.sm, variant: AppButtonVariant.secondary, onPressed: () => onOpen(row)),
            ),
          ),
        ]),
      ),
    );
  }
}

class _PhoneRow extends StatelessWidget {
  const _PhoneRow({required this.row, required this.onOpen});
  final ExamsListRow row;
  final void Function(ExamsListRow) onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      key: ValueKey('exams.list.row.${row.id}'),
      onTap: () => onOpen(row),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _GlyphTile(row.stage),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(row.title, style: AppType.bodyStrong(context), maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: AppSpace.hair),
              Text(row.meta, style: AppType.meta(context).copyWith(color: c.textMedium), maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: AppSpace.xs),
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                ExamStatePill(stage: row.stage, label: row.pillLabel),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: AppWidth.control),
                  child: Text(row.fact, style: AppType.meta(context).copyWith(color: c.textMedium), maxLines: 2, overflow: TextOverflow.ellipsis),
                ),
              ]),
              if (row.progress != null) ...[const SizedBox(height: AppSpace.xs), _Bar(row.progress!, row.stage)],
            ]),
          ),
        ]),
      ),
    );
  }
}
