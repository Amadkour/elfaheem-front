// The التصحيح tab drawn (exams redesign P5, DESIGN.md T06 / T13, pictures t06_ws_grading_*.png): plain values and
// callbacks, no provider and no call, so the layout harness and the goldens pump them.
//
//   GradingNowCardView   the now card: what the machine graded, what is left, one button
//   GradingKpis          auto-graded · waiting for you · appeals
//   GradingQueueCard     the queue, one row per question (and per question with appeals)
//   GradingAnswerPane    one answer: the student's words next to the model answer, the suggestion, عدّل / اعتمد,
//                        the note, previous / next
//   GradingAppealsPane   the appeals of one question, over `AppealCard`
//   GradingScansCard     a paper exam's scans first: readings, sheets with no owner, photos to retake
//   GradingWaysCard      «طرق أخرى لإدخال الدرجات»
//   GradingPolicyCard    the grading switches, the answer memory, the grade log, the offline sitting
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_bidi.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'package:flutter_education_app/features/exams/exam_autograde_widgets.dart' show AutoAnswerText, AutoGradePanel, Nb2CharsView;
import 'package:flutter_education_app/features/exams/exam_insights.dart' show Appeal;
import 'package:flutter_education_app/features/exams/exam_insights_screen.dart' show AppealCard;
import 'package:flutter_education_app/features/exams/exam_review.dart';
import 'package:flutter_education_app/features/exams/exam_review_screen.dart' show EvidenceText;
import 'package:flutter_education_app/features/exams/paper/review/omr_review.dart' show OmrReviewItem;
import 'package:flutter_education_app/features/exams/paper/review/omr_review_parts.dart' show OmrQueueList;
import 'package:flutter_education_app/features/exams/workspace/tabs/grading/grading_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

/// "4", "4.5", "4.25" in the open language's digits.
String gradePoints(num v) => appNumber(v, decimals: v == v.roundToDouble() ? 0 : ((v * 2) == (v * 2).roundToDouble() ? 1 : 2));

const double _glyph = AppIconSize.lg + AppSpace.sm; // 36

// ─────────────────────────────── the now card ───────────────────────────────

class GradingNowCardView extends StatelessWidget {
  const GradingNowCardView({super.key, required this.now, this.onStep});
  final GradingNow now;
  final ValueChanged<GradingStep>? onStep;

  static IconData icon(GradingStep? s) => switch (s) {
        GradingStep.reviewAnswers => Icons.edit_outlined,
        GradingStep.reviewScans => Icons.fact_check_outlined,
        GradingStep.scanPapers => Icons.photo_camera_outlined,
        GradingStep.appeals => Icons.balance_rounded,
        GradingStep.results => Icons.task_alt_rounded,
        null => Icons.hourglass_empty_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final s = now.step;
    return ExamNowCard(
      title: now.title,
      line: now.line,
      icon: icon(s),
      primaryLabel: s == null ? null : now.label,
      primaryIcon: s == GradingStep.results ? Icons.bar_chart_rounded : icon(s),
      onPrimary: s == null || onStep == null ? null : () => onStep!(s),
    );
  }
}

// ─────────────────────────────── KPIs ───────────────────────────────

class GradingKpis extends StatelessWidget {
  const GradingKpis({super.key, required this.auto, required this.waiting, this.appeals});
  final int auto, waiting;

  /// Null = not readable by this person.
  final int? appeals;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    return ExamKpiRow(items: [
      ExamKpi(xw('xw_p5_kpi_auto'), appNumber(auto), tone: auto > 0 ? kit.ok : null),
      ExamKpi(xw('xw_p5_kpi_waiting'), appNumber(waiting), tone: waiting > 0 ? kit.warmTone : null),
      if (appeals != null) ExamKpi(xw('xw_p5_kpi_appeals'), appNumber(appeals!)),
    ]);
  }
}

// ─────────────────────────────── shared pieces ───────────────────────────────

/// The question's number in a tinted square (a question mark while its number is not known).
class _Number extends StatelessWidget {
  const _Number(this.place);
  final int? place;

  @override
  Widget build(BuildContext context) {
    final tone = context.colors.kit.primaryTone;
    return Container(
      width: _glyph,
      height: _glyph,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.chip)),
      child: Text(place == null ? (AppConfig.lang == 'ar' ? '؟' : '?') : appNumber(place!),
          textScaler: TextScaler.noScaling,
          style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: appInkOn(context, tone.ink, tone.tint))),
    );
  }
}

/// A row of a card: a glyph, a title over a small line, the actions at the end; on a narrow card two actions go under
/// the words so the title keeps its width.
class _Row extends StatelessWidget {
  const _Row({super.key, required this.leading, required this.title, this.line, this.actions = const [], this.last = false, this.selected = false, this.autoDir = false});
  final Widget leading;
  final String title;
  final String? line;
  final List<Widget> actions;
  final bool last, selected, autoDir;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final titleStyle = AppType.row(context).copyWith(fontWeight: FontWeight.w600, color: c.textDark);
    return Semantics(
      selected: selected,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        decoration: last ? null : BoxDecoration(border: Border(bottom: BorderSide(color: c.kit.line, width: AppBorder.hairline))),
        child: LayoutBuilder(builder: (context, box) {
          final under = actions.isNotEmpty && box.maxWidth < (actions.length > 1 ? 520 : 280) * MediaQuery.textScalerOf(context).scale(1);
          final words = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if (autoDir)
              AutoDirText(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: titleStyle)
            else
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: titleStyle),
            if ((line ?? '').isNotEmpty) ...[
              const SizedBox(height: AppSpace.hair),
              Text(line!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
            ],
            if (under) ...[
              const SizedBox(height: AppSpace.xs),
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: actions),
            ],
          ]);
          return Row(children: [
            leading,
            const SizedBox(width: AppSpace.sm),
            Expanded(child: words),
            if (!under)
              for (final a in actions) ...[const SizedBox(width: AppSpace.xs), a],
          ]);
        }),
      ),
    );
  }
}

// ─────────────────────────────── the queue ───────────────────────────────

class GradingQueueCard extends StatefulWidget {
  const GradingQueueCard({
    super.key,
    required this.groups,
    this.appeals = const [],
    required this.threshold,
    this.doubleMarking = false,
    this.showAll = false,
    this.autoGraded = 0,
    this.byTeacher = 0,
    this.pickedQuestion,
    this.pickedAppeals = false,
    this.who,
    this.onReview,
    this.onApprove,
    this.busyQuestion,
    this.onAppeals,
    this.onShowAll,
    this.onAllAppeals,
  });

  final List<AnswerGroup> groups;
  final List<AppealGroup> appeals;
  final double threshold;
  final bool doubleMarking;

  /// The marked answers are listed too.
  final bool showAll;

  /// For the empty state's words: what was settled already.
  final int autoGraded, byTeacher;
  final int? pickedQuestion;
  final bool pickedAppeals;

  /// A student's name for an appeal.
  final String Function(Appeal a)? who;
  final ValueChanged<int>? onReview;
  final ValueChanged<AnswerGroup>? onApprove;

  /// The question whose bulk approval runs.
  final int? busyQuestion;
  final ValueChanged<int>? onAppeals;
  final ValueChanged<bool>? onShowAll;
  final VoidCallback? onAllAppeals;

  @override
  State<GradingQueueCard> createState() => _GradingQueueCardState();
}

class _GradingQueueCardState extends State<GradingQueueCard> {
  static const _first = 6;
  bool _more = false;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final kit = context.colors.kit;
    final groups = _more || w.groups.length <= _first + 1 ? w.groups : w.groups.take(_first).toList();
    final hidden = w.groups.length - groups.length;
    final rows = w.groups.length + w.appeals.length;
    final empty = rows == 0;
    return AppCard(
      key: const ValueKey('xw.grading.queue'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (empty)
          AppEmpty(
            icon: Icons.task_alt_rounded,
            title: xw('xw_p5_empty_auto'),
            message: xw(w.byTeacher > 0
                ? 'xw_p5_empty_done_line'
                : w.autoGraded > 0
                    ? 'xw_p5_empty_auto_line'
                    : 'xw_p5_empty_none_line'),
          )
        else ...[
          Text(xw(w.showAll ? 'xw_p5_queue_title_all' : 'xw_p5_queue_title'), style: AppType.section(context)),
          const SizedBox(height: AppSpace.xxs),
        ],
        for (final (i, g) in groups.indexed)
          _Row(
            key: ValueKey('xw.grading.q.${g.questionId}'),
            leading: _Number(g.place),
            autoDir: true,
            title: g.prompt.isEmpty ? (g.place == null ? xw('xw_p5_question') : xwFill('xw_p5_question_n', {'n': appNumber(g.place!)})) : g.prompt,
            line: answerGroupLine(g, w.threshold, doubleMarking: w.doubleMarking),
            selected: !w.pickedAppeals && w.pickedQuestion == g.questionId,
            last: i == groups.length - 1 && hidden == 0 && w.appeals.isEmpty,
            actions: [
              if (!w.doubleMarking && w.onApprove != null && g.confident(w.threshold).isNotEmpty)
                AppButton.tonal(
                  key: ValueKey('xw.grading.approve.${g.questionId}'),
                  size: AppButtonSize.sm,
                  label: xwFill('xw_p5_approve_sure', {'n': appNumber(g.confident(w.threshold).length)}),
                  busy: w.busyQuestion == g.questionId,
                  onPressed: w.busyQuestion != null ? null : () => w.onApprove!(g),
                ),
              AppButton.secondary(
                key: ValueKey('xw.grading.review.${g.questionId}'),
                size: AppButtonSize.sm,
                label: xw('xw_p5_review'),
                onPressed: w.onReview == null ? null : () => w.onReview!(g.questionId),
              ),
            ],
          ),
        if (hidden > 0)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.link(
                key: const ValueKey('xw.grading.more'), label: xwCount(hidden, 'xw_p5_more_questions'), onPressed: () => setState(() => _more = true)),
          ),
        for (final (i, g) in w.appeals.indexed)
          _Row(
            key: ValueKey('xw.grading.appeals.${g.questionId}'),
            leading: AppIconBox(icon: Icons.balance_rounded, tone: kit.accent(AppAccent.sun), size: _glyph),
            title: appealGroupTitle(g),
            line: appealFrom([for (final a in g.items) w.who?.call(a) ?? a.studentLabel]),
            selected: w.pickedAppeals && w.pickedQuestion == g.questionId,
            last: i == w.appeals.length - 1,
            actions: [
              AppButton.secondary(
                size: AppButtonSize.sm, label: xw('xw_p5_review'), onPressed: w.onAppeals == null ? null : () => w.onAppeals!(g.questionId)),
            ],
          ),
        // the quiet way to what is settled, under the list: the first thing on the card stays what waits
        if ((w.onShowAll != null && (w.byTeacher > 0 || w.showAll)) || w.onAllAppeals != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xxs),
            child: Wrap(spacing: AppSpace.sm, children: [
              if (w.onShowAll != null && (w.byTeacher > 0 || w.showAll))
                AppButton.link(
                    key: const ValueKey('xw.grading.state'),
                    label: xw(w.showAll ? 'xw_p5_show_open' : 'xw_p5_show_all_states'),
                    onPressed: () => w.onShowAll!(!w.showAll)),
              if (w.onAllAppeals != null)
                AppButton.link(key: const ValueKey('xw.grading.appealsLog'), label: xw('xw_p5_all_appeals'), onPressed: w.onAllAppeals),
            ]),
          ),
      ]),
    );
  }
}

// ─────────────────────────────── the answer ───────────────────────────────

class GradingAnswerPane extends StatefulWidget {
  const GradingAnswerPane({
    super.key,
    required this.item,
    required this.name,
    required this.threshold,
    this.place,
    this.index = 1,
    this.count = 1,
    this.info = '',
    this.crop,
    this.busy = false,
    this.onAccept,
    this.onEdit,
    this.onPrevious,
    this.onNext,
    this.onPage,
    this.onPaperReview,
    this.onMemory,
    this.onStudent,
  });

  final ReviewItem item;
  final String name;
  final double threshold;
  final int? place;

  /// «الإجابة ٣ من ٨ في هذا السؤال».
  final int index, count;

  /// The information fields the student filled in, in one line.
  final String info;

  /// The answer cut out of the scanned page.
  final Widget? crop;
  final bool busy;

  /// The note typed under the answer goes with the mark.
  final ValueChanged<String>? onAccept, onEdit;
  final VoidCallback? onPrevious, onNext, onPage, onPaperReview, onMemory, onStudent;

  @override
  State<GradingAnswerPane> createState() => _GradingAnswerPaneState();
}

class _GradingAnswerPaneState extends State<GradingAnswerPane> {
  final _note = TextEditingController();
  bool _how = false;

  @override
  void didUpdateWidget(GradingAnswerPane old) {
    super.didUpdateWidget(old);
    if (old.item.answerId != widget.item.answerId) {
      _note.clear();
      _how = false;
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  AnswerTone _tone(ReviewItem it) {
    if (it.answerText.trim().isEmpty) return AnswerTone.unanswered;
    if (it.isOpen || it.finalScore == null) return AnswerTone.pending;
    if (it.finalScore! >= it.points - 1e-9) return AnswerTone.right;
    return it.finalScore! <= 1e-9 ? AnswerTone.wrong : AnswerTone.partial;
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final it = w.item;
    final c = context.colors;
    final auto = it.auto;
    final points = auto != null && auto.points.isNotEmpty;
    final spans = [for (final cr in it.criteria) if (cr.evidence != null && (cr.fraction ?? 0) >= .3) cr.evidence!];
    final why = [for (final cr in it.criteria) if (cr.justification.trim().isNotEmpty) cr.justification.trim()].firstOrNull;
    final how = auto != null || it.criteria.length > 1;
    final fromPaper = it.fromScan || it.fromPaperReader;
    final tags = [
      if (!it.isOpen || const {'second_pending', 'moderation', 'queued'}.contains(it.reviewState))
        AppStatusBadge(label: reviewStateText(it.reviewState), tone: it.isOpen ? AppTone.warning : AppTone.success, dense: true),
      if (fromPaper) AppStatusBadge(label: xw('xw_p5_scanned'), tone: AppTone.info, dense: true),
      for (final f in it.flags) AppStatusBadge(label: flagText(f), tone: AppTone.danger, dense: true),
    ];
    return AppCard(
      key: ValueKey('xw.grading.answer.${it.answerId}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        LayoutBuilder(builder: (context, box) {
          // a narrow card keeps its width for the name
          final under = box.maxWidth < 280 * MediaQuery.textScalerOf(context).scale(1);
          final sure = GradingConfidence(item: it, threshold: w.threshold);
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _Number(w.place),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(xwFill('xw_p5_answer_of', {'name': w.name}), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w600)),
                Text(xwFill('xw_p5_answer_at', {'i': appNumber(w.index), 'n': appNumber(w.count)}), style: AppType.meta(context).copyWith(color: c.textMedium)),
                if (w.info.isNotEmpty) Text(w.info, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
                if (under) ...[const SizedBox(height: AppSpace.xxs), sure],
              ]),
            ),
            if (!under) ...[const SizedBox(width: AppSpace.xs), sure],
          ]);
        }),
        const SizedBox(height: AppSpace.sm),
        if (it.prompt.trim().isNotEmpty) ...[
          AutoDirText(it.prompt, style: AppType.body(context).copyWith(color: c.textDark)),
          const SizedBox(height: AppSpace.sm),
        ],
        if (tags.isNotEmpty) ...[
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: tags),
          const SizedBox(height: AppSpace.sm),
        ],
        if (w.crop != null) ...[w.crop!, const SizedBox(height: AppSpace.sm)],
        if (it.nb2 != null && it.nb2!.chars.isNotEmpty) ...[Nb2CharsView(reading: it.nb2!), const SizedBox(height: AppSpace.sm)],
        AnswerPair(
          key: ValueKey('xw.grading.pair.${it.answerId}'),
          answer: it.answerText,
          answerBody: it.answerText.trim().isEmpty
              ? null
              : points
                  ? AutoAnswerText(text: it.answerText, auto: auto)
                  : EvidenceText(text: it.answerText, spans: spans),
          model: it.modelAnswer,
          tone: _tone(it),
          quiet: true,
          phoneToggle: false,
        ),
        const SizedBox(height: AppSpace.sm),
        _decision(context, why),
        if (how) ...[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.link(
              key: const ValueKey('xw.grading.how'),
              label: xw('xw_p5_how'),
              trailingIcon: _how ? Icons.expand_less_rounded : Icons.expand_more_rounded,
              onPressed: () => setState(() => _how = !_how),
            ),
          ),
          if (_how)
            Container(
              padding: const EdgeInsets.all(AppSpace.sm),
              decoration: BoxDecoration(color: c.kit.well, borderRadius: BorderRadius.circular(AppRadius.tile)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                if (auto != null) AutoGradePanel(auto: auto),
                if (!points)
                  for (final cr in it.criteria) _Criterion(cr),
              ]),
            ),
        ],
        if (it.isOpen) ...[
          const SizedBox(height: AppSpace.xs),
          Semantics(
            label: xw('xw_p5_comment'),
            child: TextField(
              key: const ValueKey('xw.grading.note'),
              controller: _note,
              minLines: 1,
              maxLines: 4,
              maxLength: 2000,
              buildCounter: (_, {required currentLength, required isFocused, required maxLength}) => null,
              style: AppType.body(context).copyWith(color: c.textDark),
              decoration: InputDecoration(
                hintText: xw('xw_p5_comment'),
                prefixIcon: Icon(Icons.chat_bubble_outline_rounded, size: AppIconSize.md, color: c.textMedium),
              ),
            ),
          ),
        ],
        if (w.onPage != null || w.onPaperReview != null || w.onMemory != null || w.onStudent != null)
          Wrap(spacing: AppSpace.sm, children: [
            if (w.onStudent != null) AppButton.link(label: xw('xw_p5_whole_paper'), onPressed: w.onStudent),
            if (w.onPage != null) AppButton.link(label: xw('xw_p5_page'), onPressed: w.onPage),
            if (w.onPaperReview != null) AppButton.link(key: const ValueKey('xw.grading.onPaper'), label: xw('xw_p5_on_paper'), onPressed: w.onPaperReview),
            if (w.onMemory != null) AppButton.link(label: xw('xw_p5_memory'), onPressed: w.onMemory),
          ]),
        const SizedBox(height: AppSpace.sm),
        _steps(context),
      ]),
    );
  }

  /// «اقتراح المصحّح الذكي: ٤ من ٥ · ذكر القانون …» beside عدّل / اعتمد ٤ (under it on a phone).
  Widget _decision(BuildContext context, String? why) {
    final w = widget;
    final it = w.item;
    final c = context.colors;
    final base = AppType.body(context).copyWith(color: c.textMedium);
    final strong = base.copyWith(color: c.textDark, fontWeight: FontWeight.w600);
    String of(double v) => xwFill('xw_p5_score_of', {'a': gradePoints(v), 'b': gradePoints(it.points)});
    final score = it.isOpen ? it.proposedScore : it.finalScore;
    final words = Text.rich(TextSpan(
      style: base,
      children: score == null
          ? [TextSpan(text: xwFill('xw_p5_out_of', {'b': gradePoints(it.points)}))]
          : [
              TextSpan(text: '${xw(it.isOpen ? 'xw_p5_suggests' : 'xw_p5_final')} '),
              TextSpan(text: of(score), style: strong),
              if (it.isOpen && why != null) TextSpan(text: ' · $why'),
            ],
    ));
    final canAccept = it.isOpen && it.hasProposal;
    Widget edit(bool expand) => canAccept
        ? AppButton.secondary(
            key: const ValueKey('xw.grading.edit'),
            label: xw('xw_p5_edit'),
            icon: Icons.edit_outlined,
            expand: expand,
            onPressed: w.busy || w.onEdit == null ? null : () => w.onEdit!(_note.text))
        : AppButton.primary(
            key: const ValueKey('xw.grading.edit'),
            label: xw(it.isOpen ? 'xw_p5_set_mark' : 'xw_p5_edit'),
            icon: Icons.edit_outlined,
            expand: expand,
            onPressed: w.busy || w.onEdit == null ? null : () => w.onEdit!(_note.text));
    Widget accept(bool expand) => AppButton.primary(
        key: const ValueKey('xw.grading.accept'),
        label: xwFill('xw_p5_approve', {'n': gradePoints(it.proposedScore!)}),
        icon: Icons.check_rounded,
        expand: expand,
        busy: w.busy,
        onPressed: w.busy || w.onAccept == null ? null : () => w.onAccept!(_note.text));
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < kWsPhoneBelow) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          words,
          const SizedBox(height: AppSpace.sm),
          Row(children: [
            Expanded(child: edit(true)),
            if (canAccept) ...[const SizedBox(width: AppSpace.sm), Expanded(child: accept(true))],
          ]),
        ]);
      }
      return Row(children: [
        Expanded(child: words),
        const SizedBox(width: AppSpace.md),
        edit(false),
        if (canAccept) ...[const SizedBox(width: AppSpace.xs), accept(false)],
      ]);
    });
  }

  Widget _steps(BuildContext context) {
    final w = widget;
    final c = context.colors;
    final hint = w.item.isOpen ? xw('xw_p5_auto_next') : '';
    Widget prev(bool expand) => AppButton.secondary(
        key: const ValueKey('xw.grading.prev'), label: xw('xw_p5_prev'), icon: Icons.chevron_left_rounded, size: AppButtonSize.sm, expand: expand, onPressed: w.busy ? null : w.onPrevious);
    Widget next(bool expand) => AppButton.secondary(
        key: const ValueKey('xw.grading.next'), label: xw('xw_p5_next'), trailingIcon: Icons.chevron_right_rounded, size: AppButtonSize.sm, expand: expand, onPressed: w.busy ? null : w.onNext);
    final words = Text(hint, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium));
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < kWsPhoneBelow) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [Expanded(child: prev(true)), const SizedBox(width: AppSpace.sm), Expanded(child: next(true))]),
          if (hint.isNotEmpty) ...[const SizedBox(height: AppSpace.xs), words],
        ]);
      }
      return Row(children: [
        prev(false),
        Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs), child: words)),
        next(false),
      ]);
    });
  }
}

/// «ثقة ٩٢٪», its tone the band's; «بلا اقتراح» without one.
class GradingConfidence extends StatelessWidget {
  const GradingConfidence({super.key, required this.item, required this.threshold});
  final ReviewItem item;
  final double threshold;

  @override
  Widget build(BuildContext context) {
    final v = item.confidence;
    if (v == null) {
      return item.proposedScore != null || !item.isOpen
          ? const SizedBox.shrink()
          : AppStatusBadge(label: xw('xw_p5_no_proposal'), tone: AppTone.neutral, dense: true);
    }
    final band = confidenceBand(v, threshold: threshold, abstain: item.abstain);
    final text = xwFill('xw_p5_confidence', {'n': appNumber((v * 100).round())});
    return AppStatusBadge(
      label: item.abstain ? '$text · ${xw('xw_p5_unsure')}' : text,
      tone: switch (band) { 'high' => AppTone.success, 'medium' => AppTone.warning, _ => AppTone.danger },
      dense: true,
    );
  }
}

class _Criterion extends StatelessWidget {
  const _Criterion(this.cr);
  final ReviewCriterion cr;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final got = cr.score ?? 0;
    final full = got >= cr.points - 1e-9, none = got <= 1e-9;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(full ? Icons.check_circle_rounded : (none ? Icons.cancel_outlined : Icons.adjust_rounded),
            size: AppIconSize.sm, color: full ? c.success : (none ? c.danger : c.warning)),
        const SizedBox(width: AppSpace.xs),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            AutoDirText(cr.criterion, style: AppType.bodyStrong(context)),
            if (cr.justification.isNotEmpty) AutoDirText(cr.justification, style: AppType.meta(context).copyWith(color: c.textMedium)),
          ]),
        ),
        const SizedBox(width: AppSpace.xs),
        Text(xwFill('xw_p5_score_of', {'a': gradePoints(got), 'b': gradePoints(cr.points)}), style: AppType.label(context).copyWith(color: c.textDark)),
      ]),
    );
  }
}

// ─────────────────────────────── appeals ───────────────────────────────

class GradingAppealsPane extends StatelessWidget {
  const GradingAppealsPane({super.key, required this.group, this.who, this.onClaim, this.onDecide, this.onPhoto, this.onStudent});
  final AppealGroup group;
  final String Function(Appeal a)? who;
  final ValueChanged<Appeal>? onClaim, onDecide, onPhoto, onStudent;

  @override
  Widget build(BuildContext context) => Column(
        key: ValueKey('xw.grading.appealsPane.${group.questionId}'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(appealGroupTitle(group), style: AppType.section(context)),
          for (final a in group.items) ...[
            const SizedBox(height: AppSpace.sm),
            AppealCard(
              key: ValueKey('xw.grading.appeal.${a.id}'),
              appeal: a,
              studentName: who?.call(a),
              onPhoto: onPhoto == null ? null : () => onPhoto!(a),
              onClaim: a.state == 'open' && onClaim != null ? () => onClaim!(a) : null,
              onDecide: a.open && onDecide != null ? () => onDecide!(a) : null,
            ),
            if (onStudent != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: AppButton.link(label: xw('xw_p5_whole_paper'), onPressed: () => onStudent!(a)),
              ),
          ],
        ],
      );
}

// ─────────────────────────────── paper scans ───────────────────────────────

class GradingScansCard extends StatelessWidget {
  const GradingScansCard({super.key, required this.scans, this.onReadings, this.onItem, this.onUnmatched, this.onRetakes, this.onScan});
  final ScanQueue scans;
  final VoidCallback? onReadings, onUnmatched, onRetakes, onScan;

  /// One reading of the short list.
  final ValueChanged<OmrReviewItem>? onItem;

  static const _shown = 3;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final s = scans;
    if (!s.any) {
      return AppCard(
        key: const ValueKey('xw.grading.scans'),
        child: AppEmpty(
          icon: Icons.photo_camera_outlined,
          title: xw('xw_p5_scans_none'),
          message: xw('xw_p5_scans_none_line'),
          actionLabel: onScan == null ? null : xw('xw_act_scan'),
          actionIcon: Icons.photo_camera_outlined,
          onAction: onScan,
        ),
      );
    }
    final rows = <({Key key, IconData icon, KitTone tone, String title, String line, String action, VoidCallback? tap})>[
      if (s.readings.isNotEmpty)
        (
          key: const ValueKey('xw.grading.scans.readings'),
          icon: Icons.bubble_chart_outlined,
          tone: kit.warmTone,
          title: xw('xw_p5_scan_readings'),
          line: xwCount(s.readings.length, 'xw_p5_scan_readings_line'),
          action: xw('xw_p5_review'),
          tap: onReadings
        ),
      if (s.unmatched > 0)
        (
          key: const ValueKey('xw.grading.scans.unmatched'),
          icon: Icons.person_search_outlined,
          tone: kit.accent(AppAccent.sky),
          title: xw('xw_p5_scan_unmatched'),
          line: xwCount(s.unmatched, 'xw_p5_scan_unmatched_line'),
          action: xw('xw_p5_choose_student'),
          tap: onUnmatched
        ),
      if (s.retakes > 0)
        (
          key: const ValueKey('xw.grading.scans.retakes'),
          icon: Icons.photo_camera_back_outlined,
          tone: kit.accent(AppAccent.sun),
          title: xw('xw_p5_scan_retakes'),
          line: xwCount(s.retakes, 'xw_p5_scan_retakes_line'),
          action: xw('xw_p5_retake'),
          tap: onRetakes
        ),
    ];
    final first = s.readings.take(_shown).toList();
    return AppCard(
      key: const ValueKey('xw.grading.scans'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(xw(rows.isEmpty ? 'xw_p5_scans_ok_title' : 'xw_p5_scans_title'), style: AppType.section(context)),
        if (s.total > 0) ...[
          const SizedBox(height: AppSpace.xs),
          Text(
            [
              xwFill('xw_p5_scans_read', {'a': appNumber(s.read), 'b': xwCount(s.total, 'xw_p5_n_papers_read')}),
              if (s.reading > 0) xwCount(s.reading, 'xw_p5_scans_reading'),
              if (rows.isEmpty && s.reading == 0) xw('xw_p5_scans_clear'),
            ].join(' · '),
            style: AppType.meta(context).copyWith(color: c.textMedium),
          ),
          const SizedBox(height: AppSpace.xs),
          AppProgressBar(value: s.read.toDouble(), max: s.total.toDouble(), height: AppSpace.xs),
        ],
        const SizedBox(height: AppSpace.xxs),
        for (final (i, r) in rows.indexed)
          _Row(
            key: r.key,
            leading: AppIconBox(icon: r.icon, tone: r.tone, size: _glyph),
            title: r.title,
            line: r.line,
            last: i == rows.length - 1,
            actions: [AppButton.secondary(size: AppButtonSize.sm, label: r.action, onPressed: r.tap)],
          ),
        if (first.isNotEmpty && onItem != null) ...[
          const SizedBox(height: AppSpace.xs),
          Text(xw('xw_p5_first_readings'), style: AppType.label(context).copyWith(color: c.textMedium)),
          const SizedBox(height: AppSpace.xxs),
          OmrQueueList(items: first, currentId: null, onTap: onItem!),
        ],
        if (onScan != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.link(key: const ValueKey('xw.grading.scans.more'), label: xw('xw_p5_scan_more'), onPressed: onScan),
          ),
      ]),
    );
  }
}

// ─────────────────────────────── the side cards ───────────────────────────────

class GradingWaysCard extends StatelessWidget {
  const GradingWaysCard({super.key, required this.ways, required this.onWay, this.card = true});
  final List<GradeWay> ways;
  final ValueChanged<GradeWay> onWay;

  /// False inside a sheet, which has its own title.
  final bool card;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    (IconData, KitTone) look(GradeWay w) => switch (w) {
          GradeWay.camera => (Icons.photo_camera_outlined, kit.primaryTone),
          GradeWay.sheets => (Icons.bubble_chart_outlined, kit.warmTone),
          GradeWay.written => (Icons.edit_note_rounded, kit.accent(AppAccent.sun)),
          GradeWay.excel => (Icons.table_chart_outlined, kit.ok),
          GradeWay.recheck => (Icons.sync_rounded, kit.accent(AppAccent.sky)),
        };
    final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (card) ...[
        Text(xw('xw_p5_ways_title'), style: AppType.section(context)),
        const SizedBox(height: AppSpace.xxs),
      ],
      Text(xw('xw_p5_ways_line'), style: AppType.meta(context).copyWith(color: c.textMedium)),
      const SizedBox(height: AppSpace.xxs),
      for (final (i, w) in ways.indexed)
        InkWell(
          key: ValueKey('xw.grading.way.${w.name}'),
          onTap: () => onWay(w),
          borderRadius: AppRadius.chipAll,
          child: _Row(
            leading: AppIconBox(icon: look(w).$1, tone: look(w).$2, size: _glyph),
            title: gradeWayLabel(w),
            last: i == ways.length - 1,
            actions: [Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textDark)],
          ),
        ),
    ]);
    return card ? AppCard(key: const ValueKey('xw.grading.ways'), child: body) : body;
  }
}

class GradingPolicyCard extends StatelessWidget {
  const GradingPolicyCard({super.key, required this.policy, this.highStakes = false, this.onSwitch, this.onMore, this.onMemory, this.onLog, this.onOffline});

  /// `GET …/grading` → `policy`.
  final Map<String, dynamic> policy;

  /// The server refuses the automatic acceptance on a high-stakes exam.
  final bool highStakes;

  /// (policy key, value); null = read only.
  final void Function(String key, bool value)? onSwitch;
  final VoidCallback? onMore, onMemory, onLog, onOffline;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final on = onSwitch;
    final doubled = policy['double_marking'] == true;
    final links = [
      if (onMore != null) (xw('xw_p5_policy_more'), onMore!, const ValueKey('xw.grading.policy.more')),
      if (onMemory != null) (xw('xw_p5_memory_row'), onMemory!, const ValueKey('xw.grading.policy.memory')),
      if (onLog != null) (xw('xw_p5_log'), onLog!, const ValueKey('xw.grading.policy.log')),
      if (onOffline != null) (xw('xw_p5_offline'), onOffline!, const ValueKey('xw.grading.policy.offline')),
    ];
    Widget line(Widget child, {bool last = false}) => DecoratedBox(
          decoration: last ? const BoxDecoration() : BoxDecoration(border: Border(bottom: BorderSide(color: c.kit.line, width: AppBorder.hairline))),
          child: ConstrainedBox(constraints: const BoxConstraints(minHeight: AppTouch.min), child: child),
        );
    Widget toggle(String key, String label, {String? why}) => line(Row(children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(label, style: AppType.body(context).copyWith(color: c.textDark)),
                if (why != null) Text(why, style: AppType.meta(context).copyWith(color: c.textMedium)),
              ]),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          AppSwitch(
            key: ValueKey('xw.grading.policy.$key'),
            value: why == null && policy[key] == true,
            semanticLabel: label,
            onChanged: on == null || why != null ? null : (v) => on(key, v),
          ),
        ]));
    return AppCard(
      key: const ValueKey('xw.grading.policy'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(xw('xw_p5_policy_title'), style: AppType.section(context)),
        const SizedBox(height: AppSpace.xxs),
        toggle('auto_accept', xw('xw_p5_policy_auto'), why: highStakes ? xw('xw_p5_policy_high') : (doubled ? xw('xw_p5_policy_by_double') : null)),
        toggle('double_marking', xw('xw_p5_policy_double')),
        toggle('show_feedback', xw('xw_p5_policy_feedback')),
        for (final (i, l) in links.indexed)
          line(
            InkWell(
              key: l.$3,
              onTap: l.$2,
              borderRadius: AppRadius.chipAll,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppTouch.min),
                child: Row(children: [
                  Expanded(child: Text(l.$1, style: AppType.body(context).copyWith(color: c.textDark))),
                  const SizedBox(width: AppSpace.sm),
                  Text(xw('xw_p5_open'), style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: appInkOn(context, c.primary, c.cardBg))),
                ]),
              ),
            ),
            last: i == links.length - 1,
          ),
      ]),
    );
  }
}
