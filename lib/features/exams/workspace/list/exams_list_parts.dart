// T01, the teacher's exams list: the pure rows and the plain-value view (exams redesign P2).
//
//   buildExamsListRows(data, now:)   one `ExamsListRow` per exam: stage (ws_state), meta, one fact, progress, the
//                                    next step's word and the tab it opens (examFirstTab)
//   examsListChipOf(stage)           which filter chip an exam sits under (all excludes the archive)
//   examsListAttention(rows)         at most 3 «يحتاجك الآن» cards: one of each kind first (live, grading, unpublished
//                                    results), so three running exams never hide the one waiting to be graded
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
      ExamStage.live => Icons.schedule_rounded,
      ExamStage.paused => Icons.pause_rounded,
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
    // minutes near the end, hours for a long window, days for one that stays open
    if (left >= 48 * 60) return xwCount(left ~/ (24 * 60), 'xw_p2_live_left_days');
    if (left > 90) return xwCount((left / 60).round(), 'xw_p2_live_left_hours');
    if (left > 0) return xwFill('xw_p2_live_left', {'n': appNumber(left)});
  }
  return examStageLabel(s);
}

/// The one fact of the progress column: the counts when the server sends them, otherwise the hub's sentence. The pill
/// beside it already says the stage, so it is not repeated.
String _fact(AllExam e, ExamStage s, DateTime? now) {
  final g = e.grading;
  final all = g?.expected ?? 0;
  if ((s == ExamStage.live || s == ExamStage.paused) && all > 0) return xwFill('xw_p2_fact_submitted', {'n': appNumber(g!.submitted), 'all': appNumber(all)});
  if (s == ExamStage.grading && all > 0 && g!.graded != null && g.graded! < all) {
    return xwFill('xw_p2_fact_graded', {'n': appNumber(g.graded!), 'all': appNumber(all), 'left': appNumber(all - g.graded!)});
  }
  if (s == ExamStage.scheduled && e.startsAt != null) return xwFill('xw_p2_fact_opens', {'when': hubShortWhen(e.startsAt!, now: now)});
  return hubStatusText(e, now: now);
}

/// Who waits for the teacher comes first: sitting now, to grade, to publish, then what is coming, then what is over.
int _urgency(ExamsListRow r) {
  if (r.archived) return 9;
  return switch (r.stage) {
    ExamStage.live || ExamStage.paused => 0,
    ExamStage.grading => 1,
    ExamStage.results => ExamWsFacts(r.exam).resultsVisible ? 6 : 2,
    ExamStage.scheduled => 3,
    ExamStage.printing || ExamStage.sat => 4,
    ExamStage.draft => 5,
    ExamStage.finished => 6,
  };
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
      fact: _fact(e, s, now),
      actionLabel: _actionWord(f, s, now),
      tab: examFirstTab(s),
      course: e.courseId,
      progress: progress,
    ));
  }
  // what waits for the teacher first, then newest first
  final rank = {for (final r in out) r.id: _urgency(r)};
  out.sort((a, b) {
    if (rank[a.id] != rank[b.id]) return rank[a.id]!.compareTo(rank[b.id]!);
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

/// «يحتاجك الآن»: one live exam (students are sitting), one with answers waiting, one with results not published,
/// then more of the same in that order; at most 3. [total] (the title's number) counts every one that qualifies.
({List<ExamsListRow> cards, int total}) examsListAttention(List<ExamsListRow> rows) {
  final kinds = [for (var k = 0; k < 3; k++) [for (final r in rows) if (_urgency(r) == k) r]];
  final cards = [for (final k in kinds) ...k.take(1)];
  for (final k in kinds) {
    cards.addAll(k.skip(1).take(3 - cards.length));
  }
  cards.sort((a, b) => _urgency(a).compareTo(_urgency(b)));
  return (cards: cards, total: kinds.fold(0, (n, k) => n + k.length));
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
        SliverToBoxAdapter(child: _Head(wide: wide, n: attentionTotal, onNew: onNew, onGrade: onGradePapers, hasData: !loading && error == null, search: empty ? null : this)),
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
        SliverToBoxAdapter(child: SizedBox(height: wide ? AppSpace.xl : AppSpace.xxl + AppSpace.xl + MediaQuery.paddingOf(context).bottom)),
      ]),
      if (!wide && !empty && error == null && !loading)
        PositionedDirectional(
          end: AppSpace.md,
          // the shell's floating bar lies over the page: its room is the bottom padding
          bottom: AppSpace.md + MediaQuery.paddingOf(context).bottom,
          child: AppButton.hot(key: const ValueKey('exams.list.new'), label: xw('xw_p2_new'), icon: Icons.add_rounded, onPressed: onNew),
        ),
    ]);
  }
}

class _Head extends StatelessWidget {
  const _Head({required this.wide, required this.n, required this.onNew, required this.onGrade, required this.hasData, this.search});
  final bool wide, hasData;
  final int n;
  final VoidCallback onNew;
  final VoidCallback? onGrade;

  /// The phone's search button reads and writes the view's query; null = nothing to search.
  final ExamsListView? search;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final title = hasData ? examsListHeadline(n) : xw('xw_p2_kicker');
    final gutter = EdgeInsets.fromLTRB(AppSpace.gutter(MediaQuery.sizeOf(context).width), wide ? AppSpace.lg : AppSpace.xs, AppSpace.gutter(MediaQuery.sizeOf(context).width), AppSpace.md);
    if (!wide) {
      final line = Text(title, style: AppType.body(context).copyWith(color: c.textMedium), maxLines: 2, overflow: TextOverflow.ellipsis);
      return Padding(padding: gutter, child: search == null || !hasData ? line : _PhoneSearch(line: line, state: search!));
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

/// T01 on a phone: the headline with a search button; the field opens under it and stays while it holds words.
class _PhoneSearch extends StatefulWidget {
  const _PhoneSearch({required this.line, required this.state});
  final Widget line;
  final ExamsListView state;

  @override
  State<_PhoneSearch> createState() => _PhoneSearchState();
}

class _PhoneSearchState extends State<_PhoneSearch> {
  late bool _open = widget.state.searchController.text.isNotEmpty;

  void _toggle() {
    setState(() => _open = !_open);
    if (_open) return;
    widget.state.searchController.clear();
    widget.state.onQuery('');
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Row(children: [
          Expanded(child: widget.line),
          AppIconButton(key: const ValueKey('exams.list.search.toggle'), icon: _open ? Icons.close_rounded : Icons.search_rounded, tooltip: xw('xw_p2_search'), onPressed: _toggle),
        ]),
        if (_open) ...[
          const SizedBox(height: AppSpace.xs),
          AppSearchField(key: const ValueKey('exams.list.search'), hint: xw('xw_p2_search_hint'), controller: widget.state.searchController, onChanged: widget.state.onQuery),
        ],
      ]);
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
                Text(r.fact, style: AppType.meta(context).copyWith(color: context.colors.textMedium), maxLines: wide ? 1 : 2, overflow: TextOverflow.ellipsis),
              ]),
            ),
            const SizedBox(width: AppSpace.xs),
            // «انشر», the table's column says it in full
            AppButton(label: r.stage == ExamStage.results ? xw('xw_p2_act_publish') : r.actionLabel, size: AppButtonSize.sm, variant: AppButtonVariant.tonal, onPressed: () => onOpen(r)),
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
              Expanded(flex: 4, child: Align(alignment: AlignmentDirectional.centerStart, child: tabs)),
              const SizedBox(width: AppSpace.md),
              Expanded(flex: 3, child: Row(children: [
                Expanded(child: search),
                const SizedBox(width: AppSpace.xs),
                SizedBox(width: AppWidth.chip + AppSpace.xl, child: dropdown),
              ])),
            ])
          : Column(children: [
              tabs,
              const SizedBox(height: AppSpace.sm),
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
