// The student's result page, its pieces (exams redesign S03 / S04), plain values only.
//
//   StuResultTop       where the result stands: the ring with the mark (or the clock), one sentence, right / wrong /
//                      partial, then what there is to do (try again, my certificate, ask to regrade)
//   StuAnswersSection  "Your answers and the model answer": All / Wrong, every question with the two boxes side by side,
//                      why, the teacher's note, the regrade button, and the question as the student saw it
//   StuNote            a calm tinted line with its icon
//
// The page around them is exam_result_screen.dart. Tests: test/ui/stu_result_states_layout_test.dart.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppBurst, BurstMoment;
import 'package:flutter_education_app/design/app_progress.dart' show AppProgressRing;
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/app_tabs.dart';
import 'package:flutter_education_app/features/exams/exam_answer_key.dart' show optionIdsOf;
import 'package:flutter_education_app/features/exams/exam_grading.dart' show ResultAnswer, gradeLogValueText, voidedChipText;
import 'package:flutter_education_app/features/exams/exam_grading_widgets.dart' show ExamVerdict, examVerdictOf;
import 'package:flutter_education_app/features/exams/exam_result_screen.dart' show ExamKeyQuestion, examKeyUnanswered;
import 'package:flutter_education_app/features/exams/exam_taking_screen.dart' show examOptionMark;
import 'package:flutter_education_app/features/exams/stu_exam_sit.dart' show ExamRichText;
import 'package:flutter_education_app/features/exams/workspace/ws_kit.dart' show AnswerPair, AnswerTone;
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

ExamVerdict stuVerdict(ResultAnswer a) => examVerdictOf(score: a.score, max: a.max, voided: a.isVoided);

/// A count under the mark («٣ خاطئة»): a tap shows those questions.
typedef StuResultPill = ({ExamVerdict verdict, int count});

class StuResultTop extends StatefulWidget {
  const StuResultTop({
    super.key,
    required this.title,
    required this.visible,
    this.kicker,
    this.score,
    this.maxScore = '',
    this.percentage,
    this.passed,
    this.facts = const [],
    this.pills = const [],
    this.only,
    this.onPill,
    this.line,
    this.note,
    this.actions = const [],
    this.retry,
  });

  final String title;

  /// False: the result is not out yet (the clock instead of the ring).
  final bool visible;

  /// The outcome as a sentence («مبروك يا مريم، لقد نجحت»).
  final String? kicker;

  /// The mark in the page's digits; null = still being marked.
  final String? score;
  final String maxScore;
  final double? percentage;
  final bool? passed;
  final List<String> facts;
  final List<StuResultPill> pills;

  /// The pill whose questions are shown.
  final ExamVerdict? only;
  final ValueChanged<ExamVerdict?>? onPill;

  /// The one sentence of where it stands, and a calm confirmation under it.
  final String? line;
  final String? note;
  final List<Widget> actions;

  /// «حاول مرة أخرى», alone on its row.
  final Widget? retry;

  /// The ring of the result: between the dashboard's ring and a chart.
  static const double ring = AppDashSize.disc + AppSpace.xxl;

  @override
  State<StuResultTop> createState() => _StuResultTopState();
}

class _StuResultTopState extends State<StuResultTop> {
  final _anchor = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.visible && widget.passed == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) AppBurst.fire(context, BurstMoment.examPassed, anchor: _anchor);
      });
    }
  }

  Widget _mark(BuildContext context) {
    final c = context.colors;
    final w = widget;
    if (!w.visible) {
      final sun = c.kit.accent(AppAccent.sun);
      return Container(
        width: StuResultTop.ring,
        height: StuResultTop.ring,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: sun.tint, shape: BoxShape.circle),
        child: Icon(Icons.schedule_rounded, size: AppIconSize.hero, color: sun.ink),
      );
    }
    final tone = w.passed == true
        ? c.kit.ok
        : w.passed == false
            ? c.kit.live
            : c.kit.primaryTone;
    final pct = w.percentage;
    return SizedBox.square(
      key: _anchor,
      dimension: StuResultTop.ring,
      child: Stack(alignment: Alignment.center, children: [
        AppProgressRing(
          value: ((pct ?? 0) / 100).clamp(0.0, 1.0),
          size: StuResultTop.ring,
          stroke: AppSpace.sm,
          tone: KitTone(tone.color, c.kit.track, tone.ink),
          labelStyle: AppType.section(context),
          showPercent: false,
          semanticLabel: w.score == null ? xw('xw_p8_being_marked') : xwFill('xw_p8_score_of', {'score': w.score!, 'max': w.maxScore}),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpace.ml),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: ExcludeSemantics(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(w.score ?? '—', style: AppType.figureLarge(context).copyWith(color: c.textDark)),
                if (w.maxScore.isNotEmpty) Text(xwFill('xw_p8_of_max', {'max': w.maxScore}), style: AppType.meta(context)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final w = widget;
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      if ((w.kicker ?? '').isNotEmpty)
        Text(w.kicker!, style: AppType.bodyStrong(context).copyWith(color: appInkOn(context, c.kit.warmTone.ink, c.cardBg))),
      Semantics(header: true, child: Text(w.title, style: AppType.headline(context))),
      if (w.facts.isNotEmpty) ...[
        const SizedBox(height: AppSpace.xxs),
        Text(appDigits(w.facts.join(' · ')), style: AppType.meta(context)),
      ],
      if (w.pills.isNotEmpty) ...[
        AppSpace.gapSm,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final p in w.pills)
            _Pill(pill: p, selected: w.only == p.verdict, onTap: w.onPill == null ? null : () => w.onPill!(w.only == p.verdict ? null : p.verdict)),
        ]),
      ],
    ]);
    return AppCard(
      child: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= Breakpoints.mobile;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          if (wide)
            Row(children: [_mark(context), AppSpace.gapLg, Expanded(child: text)])
          else ...[
            Align(alignment: AlignmentDirectional.centerStart, child: _mark(context)),
            AppSpace.gapMd,
            text,
          ],
          if ((w.line ?? '').isNotEmpty) ...[
            AppSpace.gapMd,
            Text(appDigits(w.line!), style: AppType.body(context).copyWith(color: c.textDark)),
          ],
          if ((w.note ?? '').isNotEmpty) ...[
            AppSpace.gapSm,
            StuNote(icon: Icons.check_rounded, text: w.note!),
          ],
          if (w.retry != null) ...[AppSpace.gapMd, w.retry!],
          if (w.actions.isNotEmpty) ...[
            AppSpace.gapMd,
            Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: w.actions),
          ],
        ]);
      }),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.pill, required this.selected, this.onTap});
  final StuResultPill pill;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (tone, key) = switch (pill.verdict) {
      ExamVerdict.correct => (c.kit.ok, 'xw_p8_n_right'),
      ExamVerdict.wrong => (c.kit.live, 'xw_p8_n_wrong'),
      ExamVerdict.partial => (c.kit.warn, 'xw_p8_n_partial'),
      _ => (c.kit.accent(AppAccent.sky), 'xw_p8_n_pending'),
    };
    final ink = appInkOn(context, tone.ink, tone.tint);
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: InkWell(
        key: ValueKey('stu.result.${pill.verdict.name}'),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
          decoration: BoxDecoration(
            color: tone.tint,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: selected ? ink : tone.tint, width: AppBorder.strong),
          ),
          child: Text(xwFill(key, {'n': appDigits('${pill.count}')}),
              style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w700)),
        ),
      ),
    );
  }
}

/// A calm line on the brand's tint.
class StuNote extends StatelessWidget {
  const StuNote({super.key, required this.icon, required this.text, this.lead, this.child});
  final IconData icon;

  /// Before [text], in bold («الشرح:»).
  final String? lead;
  final String text;

  /// Under the text (marks per criterion).
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = c.kit.primaryTone;
    final style = AppType.body(context).copyWith(color: c.textDark);
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.hair),
          child: Icon(icon, size: AppIconSize.sm, color: appInkOn(context, tone.ink, tone.tint)),
        ),
        const SizedBox(width: AppSpace.xs),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            if (lead == null)
              Text(appDigits(text), style: style)
            else
              Text.rich(TextSpan(children: [
                TextSpan(text: '${lead!} ', style: const TextStyle(fontWeight: FontWeight.w700)),
                TextSpan(text: appDigits(text)),
              ]), style: style),
            ?child,
          ]),
        ),
      ]),
    );
  }
}

class StuAnswersSection extends StatelessWidget {
  const StuAnswersSection({
    super.key,
    required this.answers,
    required this.withKey,
    this.only,
    this.onOnly,
    this.imageLoader,
    this.appealLine,
    this.onAppeal,
    this.appealed = const {},
  });

  /// Questions a request was already made about: no second one.
  final Set<int> appealed;

  final List<ResultAnswer> answers;

  /// The model answer was sent (or the exam shows it): the second box.
  final bool withKey;

  /// Null: every question.
  final ExamVerdict? only;
  final ValueChanged<ExamVerdict?>? onOnly;
  final Future<Uint8List> Function(String id)? imageLoader;

  /// The request already made about a question.
  final Widget? Function(ResultAnswer a)? appealLine;

  /// Asks to regrade one question; null = not offered.
  final void Function(ResultAnswer a)? onAppeal;

  @override
  Widget build(BuildContext context) {
    final shown = only == null ? answers : [for (final a in answers) if (stuVerdict(a) == only) a];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpace.sm,
        runSpacing: AppSpace.xs,
        children: [
          Semantics(header: true, child: Text(xw(withKey ? 'xw_p8_answers_key' : 'xw_p8_answers'), style: AppType.section(context))),
          AppTabs(
            key: const ValueKey('stu.result.filter'),
            hug: true,
            items: [AppTabItem(xw('xw_p8_filter_all')), AppTabItem(xw('xw_p8_filter_wrong'))],
            // the right / partial pill of the top card shows its own list: neither tab is the open one then
            index: only == ExamVerdict.wrong ? 1 : 0,
            onChanged: (i) => onOnly?.call(i == 1 ? ExamVerdict.wrong : null),
          ),
        ],
      ),
      AppSpace.gapSm,
      if (shown.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.lg),
          child: Text(xw('xw_p8_none_here'), textAlign: TextAlign.center, style: AppType.body(context).copyWith(color: context.colors.textMedium)),
        ),
      for (final (i, a) in shown.indexed) ...[
        if (i > 0) AppSpace.gapSm,
        StuAnswerCard(
          key: ValueKey('exam.key.q${a.questionId}'),
          answer: a,
          withKey: withKey,
          imageLoader: imageLoader,
          appealLine: appealLine?.call(a),
          onAppeal: onAppeal == null || a.score == null || a.isVoided || appealed.contains(a.questionId) || stuVerdict(a) == ExamVerdict.correct ? null : () => onAppeal!(a),
        ),
      ],
    ]);
  }
}

/// The text of the options [ids] with their letters, in the order this student saw them: "(ج) ٨". Null: not a
/// question of options, or an older server without its body.
String? stuOptionText(ResultAnswer a, Set<String> ids) {
  final options = a.body?['options'];
  if ((a.type != 'mcq_single' && a.type != 'mcq_multi') || options is! List || ids.isEmpty) return null;
  final out = [
    for (final (i, o) in options.indexed)
      if (o is Map && ids.contains('${o['id']}')) '(${examOptionMark(i)}) ${o['text'] ?? ''}'.trim(),
  ];
  return out.isEmpty ? null : out.join('\n');
}

String _clean(String s) => s.trim() == '—' ? '' : s.trim();

class StuAnswerCard extends StatefulWidget {
  const StuAnswerCard({super.key, required this.answer, required this.withKey, this.imageLoader, this.appealLine, this.onAppeal});
  final ResultAnswer answer;
  final bool withKey;
  final Future<Uint8List> Function(String id)? imageLoader;
  final Widget? appealLine;
  final VoidCallback? onAppeal;

  @override
  State<StuAnswerCard> createState() => _StuAnswerCardState();
}

class _StuAnswerCardState extends State<StuAnswerCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final a = widget.answer;
    final v = stuVerdict(a);
    final unanswered = examKeyUnanswered(a);
    final open = a.type == 'short_answer' || a.type == 'essay' || a.type == 'file_upload';
    final mine = unanswered ? '' : stuOptionText(a, optionIdsOf(a.yourAnswer)) ?? _clean(a.yourAnswerText);
    final model = !widget.withKey
        ? null
        : stuOptionText(a, optionIdsOf(a.correctAnswer)) ?? a.modelAnswer ?? (a.hasCorrect ? _clean(a.correctText) : null);
    final tone = a.isVoided || unanswered
        ? AnswerTone.unanswered
        : switch (v) {
            ExamVerdict.correct => AnswerTone.right,
            ExamVerdict.wrong => AnswerTone.wrong,
            ExamVerdict.partial => AnswerTone.partial,
            _ => AnswerTone.pending,
          };
    final markTone = a.score == null || a.isVoided
        ? null
        : switch (v) {
            ExamVerdict.wrong => c.kit.live,
            ExamVerdict.partial => c.kit.warn,
            _ => null,
          };
    final mark = a.score == null
        ? xw('xw_p8_being_marked')
        : appDigits(a.max == null ? gradeLogValueText(a.score) : '${gradeLogValueText(a.score)} / ${gradeLogValueText(a.max)}');
    final number = Container(
      width: AppSpace.xl,
      height: AppSpace.xl,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c.kit.primaryTone.tint, borderRadius: BorderRadius.circular(AppRadius.chip)),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(appDigits('${a.position}'), style: AppType.bodyStrong(context).copyWith(color: appInkOn(context, c.kit.primaryTone.ink, c.kit.primaryTone.tint))),
      ),
    );
    final score = Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
      decoration: BoxDecoration(
        color: c.inputBg,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
      ),
      child: Text(mark,
          semanticsLabel: a.score == null || a.max == null
              ? null
              : appDigits(xwFill('xw_p8_score_of', {'score': gradeLogValueText(a.score), 'max': gradeLogValueText(a.max)})),
          style: AppType.label(context).copyWith(
              fontWeight: FontWeight.w700, color: markTone == null ? c.textDark : appInkOn(context, markTone.ink, c.inputBg))),
    );
    final pair = AnswerPair(
      answer: mine,
      model: model,
      answerOnly: !widget.withKey,
      tone: tone,
      phoneToggle: false,
      toneWord: a.isVoided ? voidedChipText(a.voided!) : null,
      answerTitle: xw('xw_p8_your_answer'),
      modelTitle: xw(open ? 'xw_p8_model_answer' : 'xw_p8_correct_answer'),
      textBuilder: (text, style) => ExamRichText(text, style: style, textAlign: TextAlign.start),
    );
    final ask = widget.onAppeal == null
        ? null
        : AppButton.ghost(
            key: ValueKey('stu.result.appeal.${a.questionId}'),
            label: xw('xw_p8_appeal'),
            icon: Icons.balance_rounded,
            size: AppButtonSize.sm,
            onPressed: widget.onAppeal);
    final saw = a.body == null || a.body!.isEmpty
        ? null
        : AppButton.link(
            key: ValueKey('stu.result.saw.${a.questionId}'),
            label: xw(_open ? 'xw_p8_hide_question' : 'xw_p8_show_question'),
            size: AppButtonSize.sm,
            onPressed: () => setState(() => _open = !_open));
    final rows = <Widget>[
      Row(children: [
        number,
        AppSpace.gapSm,
        Expanded(
          child: ExamRichText(a.prompt.isEmpty ? xwFill('xw_p8_question_n', {'n': appDigits('${a.position}')}) : a.prompt,
              style: AppType.bodyStrong(context), textAlign: TextAlign.start),
        ),
        AppSpace.gapSm,
        // a narrow share at the row's end: "Being marked" wraps rather than overflows
        ConstrainedBox(constraints: const BoxConstraints(maxWidth: AppDashSize.avatar + AppSpace.lg), child: score),
      ]),
      pair,
      if (a.explanation != null) StuNote(icon: Icons.auto_awesome_outlined, lead: xw('xw_p8_explain'), text: a.explanation!),
      if (a.comment != null || a.criteria.any((r) => '${r['criterion'] ?? ''}'.trim().isNotEmpty))
        StuNote(
          icon: Icons.chat_bubble_outline_rounded,
          text: a.comment == null ? xw('xw_p8_criteria') : xwFill('xw_p8_from_teacher', {'text': a.comment!}),
          child: a.criteria.isEmpty ? null : _Criteria(a.criteria),
        ),
      ?widget.appealLine,
      if (saw != null || ask != null)
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpace.sm,
          runSpacing: AppSpace.xxs,
          children: [?saw, ?ask],
        ),
      if (_open) ExamKeyQuestion(answer: a, imageLoader: widget.imageLoader, bare: true),
    ];
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (final (i, w) in rows.indexed) ...[if (i > 0) AppSpace.gapSm, w],
      ]),
    );
  }
}

/// The marks per criterion of an open question.
class _Criteria extends StatelessWidget {
  const _Criteria(this.rows);
  final List<Map<String, dynamic>> rows;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (final r in rows)
        if ('${r['criterion'] ?? ''}'.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xxs),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text('${r['criterion']}', style: AppType.meta(context).copyWith(color: c.textDark))),
              if (r['score'] != null) ...[
                const SizedBox(width: AppSpace.xs),
                Text(
                    appDigits(r['points'] == null
                        ? gradeLogValueText(r['score'])
                        : xwFill('xw_p8_score_of', {'score': gradeLogValueText(r['score']), 'max': gradeLogValueText(r['points'])})),
                    style: AppType.meta(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
              ],
            ]),
          ),
    ]);
  }
}

/// Where a result stands, as words (S04): the kicker over the title and the sentence under it.
({String kicker, String? line}) stuResultWords({
  required bool visible,
  required bool needsReview,
  required bool? passed,
  required bool near,
  required String? name,
  required int attemptsLeft,
  required bool outOfTries,
  required bool withKey,
  String? certificate,
  bool hasCertificate = false,
}) {
  if (!visible) return (kicker: xw('xw_p8_arrived'), line: xw(needsReview ? 'xw_p8_pending_review' : 'xw_p8_pending_publish'));
  final kicker = passed == true
      ? (name == null ? xw('xw_p8_congrats_plain') : xwFill('xw_p8_congrats', {'name': name}))
      : passed == false
          ? xw(near ? 'xw_p8_near' : 'xw_p8_not_yet')
          : xw('xw_p8_your_result');
  if (needsReview) return (kicker: kicker, line: xw('xw_p8_some_pending'));
  if (hasCertificate) {
    return (kicker: kicker, line: certificate == null ? xw('xw_p8_cert_ready') : xwFill('xw_p8_cert_ready_named', {'title': certificate}));
  }
  if (passed == false && outOfTries) return (kicker: kicker, line: xw('xw_p8_no_attempts'));
  if (passed == false && attemptsLeft > 0) {
    return (kicker: kicker, line: xwFill('xw_p8_left_hint', {'left': xwCount(attemptsLeft, 'xw_p8_left_attempts')}));
  }
  return (kicker: kicker, line: withKey ? null : xw('xw_p8_no_key'));
}
