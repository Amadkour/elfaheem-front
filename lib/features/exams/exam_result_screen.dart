// What a student sees after an Exam Engine attempt: by the exam's results policy (nothing before it allows). Once the
// teacher sends the model answer (D-2782, `key_sent_at`) or the exam shows the key, the answers become the
// «نموذج الإجابة» section ([ExamKeySection]): every question as the student saw it, read-only, with the key drawn on it.
import 'dart:async' show StreamSubscription;
import 'dart:typed_data';

import 'package:flutter_education_app/features/help/help_info_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/exams/exam_answer_key.dart' show QuestionReveal, optionIdsOf;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show ExamEngineApi, attemptMarked;
import 'package:flutter_education_app/features/exams/exam_media.dart' show QuestionMediaApi;
import 'package:flutter_education_app/features/exams/exam_taking.dart' show PaperQuestion, PaperSection, examParseUtc;
import 'package:flutter_education_app/features/exams/exam_taking_screen.dart' show ExamQuestionCard;
import 'package:flutter_education_app/features/exams/hub/tea_sections.dart' show TeaBadge;
import 'package:flutter_education_app/utils/live_events.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppBurst, AppFill, AppOdometer, AppReveal, AppSlap, AppTilt, BurstMoment;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:provider/provider.dart';
import 'package:flutter_education_app/core/display/app_fonts.dart' show AppFonts;
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMapList, t;
import 'package:flutter_education_app/features/exams/exam_grading.dart' show ResultAnswer, gradeLogValueText, voidedChipText;
import 'package:flutter_education_app/features/exams/exam_grading_widgets.dart' show ExamVerdict, ExamVerdictMark, ResultAnswerCard, examVerdictOf;
import 'package:flutter_education_app/features/exams/exam_insights.dart';
import 'package:flutter_education_app/features/exams/exam_page_width.dart';
import 'package:flutter_education_app/features/exams/exam_insights_screen.dart' show StudentAppealSheet;
import 'package:flutter_education_app/features/analytics/student/flags/student_flags_screen.dart' show StudentFlagsScreen;
import 'package:flutter_education_app/features/courses/student/stu_bits.dart';
import 'package:flutter_education_app/features/exams/stu_exam_result_parts.dart';
import 'package:flutter_education_app/features/exams/stu_exam_sit.dart' show examDigits;
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/features/courses/entry_exam/entry_exam.dart';
import 'package:flutter_education_app/features/courses/entry_exam/entry_exam_card.dart';
import 'package:flutter_education_app/utils/widget/app_navigator.dart' show AppNavigator;

/// The attempt's state in the result header: graded once marked (a paper exam's attempt is "submitted" by the scan; an
/// all-objective attempt is marked on submit and keeps `submitted` with its [score], D-2820), else submitted —
/// automatically when the time ran out.
String resultStateText(String state, {bool needsReview = false, num? score, String? platform}) => switch (state) {
      'graded' => t('تم التصحيح', 'Graded'),
      _ when needsReview => t('تم التسليم · ينتظر التصحيح', 'Submitted · waiting for marking'),
      _ when attemptMarked(state, score, platform: platform) => t('تم التصحيح', 'Graded'),
      'auto_submitted' => t('سُلّمت تلقائياً عند انتهاء الوقت', 'Submitted automatically when time ran out'),
      _ => t('تم التسليم', 'Submitted'),
    };

/// From this percentage up a passed result is a top mark: the score block turns gold (system.md §2: gold only for
/// achievements and top marks).
const double examTopMarkPercent = 90;

/// Plain-values body for the harness (redesign S-C, Stu2Exams?screen=result): the outcome in the hero ("Well done,
/// Faisal, you passed" with the squiggle, "Almost", "With the teacher"), the score card riding on it (the ring draws
/// in, M2, the "Passed" stamp slaps on, M4, and a pass fires the bounded burst, M11), then "Your answers" with one
/// filter row (all · right · wrong · partial) and the regrade request on each marked answer.
class ExamResultBody extends StatelessWidget {
  const ExamResultBody({super.key, required this.result, required this.examTitle, this.appeals = const {}, this.onAppeal, this.firstName, this.onDone, this.onEnroll, this.onReview,
      this.onRetry, this.canRetry, this.notes = const [], this.warning, this.imageLoader});
  final Map<String, dynamic> result;

  /// A question image of this attempt by its media id (the «نموذج الإجابة» section); null = drawn without images.
  final Future<Uint8List> Function(String id)? imageLoader;

  /// "Try again" (null: no button here, the next attempt starts from the list).
  final Future<void> Function()? onRetry;

  /// False: no further attempt although some are left (the deadline has passed); null: judged by the attempts.
  final bool? canRetry;

  /// More short facts on the score card ("12 of 15 answered", "Your best mark").
  final List<String> notes;

  /// Something went wrong on the way in (shown above the score card).
  final String? warning;
  final String examTitle;

  /// question id → the latest appeal on it (Phase 8)
  final Map<int, Appeal> appeals;

  /// null = appeals not offered (not allowed, not loaded, or the window closed). The marked questions it may be about,
  /// as (id, "Question 3").
  final void Function(List<(int, String)> questions)? onAppeal;

  /// Opens the review page (the questions got wrong).
  final VoidCallback? onReview;

  /// The student's first name for the hero ("Well done, Faisal").
  final String? firstName;

  /// "Back to the course" (null: no button).
  final VoidCallback? onDone;

  /// "Enroll in the course" on the result of a passed entry exam (null: the card shows no button).
  final VoidCallback? onEnroll;

  @override
  Widget build(BuildContext context) {
    final visible = result['visible'] == true;
    final state = '${result['state'] ?? ''}';
    final needsReview = result['needs_review'] == true;
    final percentage = (result['percentage'] as num?)?.toDouble();
    final passed = result['passed'] is bool ? result['passed'] as bool : null;
    final questions = asMapList(result['questions']);
    final answers = [for (final a in asMapList(result['answers'])) ResultAnswer.fromJson(a)];
    final score = result['score'] == null ? null : examDigits(fmtScore(result['score']));
    final rawScore = result['score'] is num ? result['score'] as num : null, platform = result['platform']?.toString();
    final max = examDigits(fmtScore(result['max_score'] ?? ''));
    final name = firstName == null ? '' : t(' يا $firstName', ', $firstName');
    final word = t('مبروك', 'Well done');
    // the attempt's number when the server sends it
    final attempt = (result['attempt_no'] as num?)?.toInt(), attempts = (result['max_attempts'] as num?)?.toInt();
    final tries = attempt == null || attempts == null ? null : t('المحاولة $attempt من $attempts', 'attempt $attempt of $attempts');
    final outOfTries = attempt != null && attempts != null && attempt >= attempts;
    final noMore = outOfTries || canRetry == false;
    final left = attempt == null || attempts == null || noMore ? 0 : attempts - attempt;
    // "almost" is said only when it was: far under the pass mark the page encourages instead
    final pass = (result['pass_percent'] as num?)?.toDouble();
    final near = percentage == null || pass == null || pass - percentage <= _nearPass;
    final leftText = left <= 0
        ? ''
        : t('، و', ', ') +
            countText(left,
                ar1: 'بقيت لك محاولة واحدة', ar2: 'بقيت لك محاولتان', arFew: 'بقيت لك {n} محاولات', arMany: 'بقيت لك {n} محاولة', en1: '1 attempt left', en: '{n} attempts left');
    final (title, sub) = !visible
        ? (t('وصلت إجاباتك إلى المعلم', 'Your answers reached the teacher'), t('سنُعلمك فور صدور النتيجة', "We'll tell you as soon as the result is out"))
        : passed == true
            ? (t('$word$name، نجحت', '$word$name, you passed'), score == null ? resultStateText(state, needsReview: needsReview, score: rawScore, platform: platform) : [t('$score من $max', '$score of $max'), ?tries].join(t('، ', ', ')))
            : passed == false
                ? (outOfTries ? t('انتهت محاولاتك في هذا الاختبار', 'You used all your attempts') : (near ? t('اقتربت$name$leftText', 'Almost there$name$leftText') : t('لا بأس$name$leftText', 'Not yet$name$leftText')),
                    score == null ? resultStateText(state, needsReview: needsReview, score: rawScore, platform: platform) : [t('$score من $max', '$score of $max'), ?tries].join(t('، ', ', ')))
                : (resultStateText(state, needsReview: needsReview, score: rawScore, platform: platform), score == null ? null : t('$score من $max', '$score of $max'));
    final hero = AppHero(
      kicker: examTitle,
      kickerPill: true,
      title: appDigits(title),
      squiggle: visible && passed == true ? word : null,
      subtitle: sub == null ? null : appDigits(sub),
    );
    final cards = <Widget>[
      if (warning != null) AppBanner(icon: Icons.warning_amber_rounded, color: context.colors.warning, text: warning!),
      if (!visible)
        _PendingBlock(examTitle: examTitle, stateText: resultStateText(state, needsReview: needsReview, score: rawScore, platform: platform), needsReview: needsReview, onDone: onDone)
      else
        ExamScoreCard(
          percentage: percentage,
          score: score,
          maxScore: max,
          passed: passed,
          needsReview: needsReview,
          stateText: resultStateText(state, needsReview: needsReview, score: rawScore, platform: platform),
          memoryKey: 'exam.result.${result['attempt_id'] ?? examTitle}',
          onDone: onDone,
          onReview: answers.any((a) => examVerdictOf(score: a.score, max: a.max, voided: a.isVoided) == ExamVerdict.wrong) ? onReview : null,
          headline: needsReview ? null : _headline(passed, percentage, noMore),
          passPercent: pass,
          onRetry: onRetry,
          notes: notes,
        ),
      if (visible && answers.isNotEmpty && (result['key_sent_at'] != null || answers.any((a) => a.hasCorrect)))
        ExamKeySection(
            answers: answers,
            sentAt: examParseUtc(result['key_sent_at']),
            score: score,
            maxScore: max,
            imageLoader: imageLoader,
            appealLine: (a) => a.score == null || a.isVoided ? null : _appealLine(context, a.questionId))
      else if (visible && answers.isNotEmpty)
        _AnswersCard(answers: answers, appealLine: (a) => a.score == null || a.isVoided ? null : _appealLine(context, a.questionId))
      else if (visible && questions.isNotEmpty)
        AppCard(
          title: t('حسب السؤال', 'Per question'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, q) in questions.indexed) ...[
              if (i > 0) const StuDashLine(gap: AppSpace.sm),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ExamVerdictMark(verdict: q['score'] == null ? ExamVerdict.pending : examVerdictOf(score: (q['score'] as num?)?.toDouble(), max: (q['max'] as num?)?.toDouble())),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  flex: 3,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpace.xxs),
                      // D-1131: the question's place on the paper (an older server sends none: the row's order)
                      child: Text(appDigits(t('السؤال ${q['position'] ?? i + 1}', 'Question ${q['position'] ?? i + 1}')), style: AppType.bodyStrong(context)),
                    ),
                    ?_appealLine(context, asInt(q['question_id'])),
                  ]),
                ),
                const SizedBox(width: AppSpace.sm),
                // the mark sits at the row's end, in a smaller share that wraps rather than overflows
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.only(top: AppSpace.xxs),
                    child: Text(
                        q['score'] == null
                            ? t('قيد المراجعة', 'Under review')
                            : appDigits(q['max'] is num ? t('${fmtScore(q['score'])} من ${fmtScore(q['max'])}', '${fmtScore(q['score'])} of ${fmtScore(q['max'])}') : fmtScore(q['score'])),
                        textAlign: TextAlign.end,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.label(context).copyWith(
                            color: q['score'] == null ? context.colors.textMedium : context.colors.textDark,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()])),
                  ),
                ),
              ]),
            ],
          ]),
        ),
    ];
    final marked = <(int, String)>[
      if (answers.isNotEmpty)
        for (final a in answers)
          if (a.score != null && !a.isVoided && !appeals.containsKey(a.questionId)) (a.questionId, t('السؤال ${a.position}', 'Question ${a.position}')),
      if (answers.isEmpty)
        for (final (i, q) in questions.indexed)
          if (q['score'] != null && !appeals.containsKey(asInt(q['question_id'])))
            (asInt(q['question_id']), t('السؤال ${q['position'] ?? i + 1}', 'Question ${q['position'] ?? i + 1}')),
    ];
    final latest = appeals.isEmpty ? null : (appeals.values.toList()..sort((a, b) => b.id.compareTo(a.id))).first;
    final ask = onAppeal == null || marked.isEmpty ? null : () => onAppeal!(marked);
    final wrong = answers.where((a) => examVerdictOf(score: a.score, max: a.max, voided: a.isVoided) == ExamVerdict.wrong).length;
    final side2 = <Widget>[
      if (ResultExtras.showQualified(result)) ResultQualifiedCard(onEnroll: onEnroll),
      if (ResultExtras.showCertificate(result)) ResultCertificateCard(certificateTitle: ResultExtras.of(result).certificateTitle),
      if (visible && (latest != null || ask != null)) ExamAppealCard(appeal: latest, onAsk: ask),
      if (visible && wrong > 0 && onReview != null) ExamBankCard(count: wrong, onOpen: onReview),
    ];
    return AppAreaScope(
      area: AppArea.exam,
      child: ExamPageWidth(
        width: side2.isEmpty ? AppWidth.reading : AppWidth.wide,
        builder: (side) => ListView(padding: const EdgeInsets.only(bottom: AppSpace.xl), children: [
          AppHeroOverlap(
            hero: hero,
            // its own nodes: a page with one button was read (and tapped) as one long button
            body: Semantics(container: true, explicitChildNodes: true, child: Padding(
              padding: EdgeInsets.symmetric(horizontal: side),
              child: StuTwoColumns(main: cards, side: side2),
            )),
          ),
        ]),
      ),
    );
  }

  /// Within this many percent under the pass mark the result reads "almost there".
  static const double _nearPass = 20;

  /// One calm line over the marks: what to do next, never a verdict on the student.
  static String _headline(bool? passed, double? pct, bool outOfTries) => passed == false
      ? (outOfTries
          ? t('راجع إجاباتك أو تحدث مع معلمك', 'Go through your answers or talk to your teacher')
          : t('راجع الدرس ثم جرّب مرة أخرى', 'Go through the lesson, then try again'))
      : (pct ?? 0) >= examTopMarkPercent
          ? t('أداء ممتاز، واصل هكذا', 'Excellent work, keep it up')
          : t('أداء جيد، واصل هكذا', 'Good work, keep going');
}

/// The result before it is published: why and when it will appear, calm (a result is never an error).
class _PendingBlock extends StatelessWidget {
  const _PendingBlock({required this.examTitle, required this.stateText, required this.needsReview, this.onDone});
  final String examTitle;
  final String stateText;
  final bool needsReview;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final k = context.colors.kit;
    final sun = k.accent(AppAccent.sun);
    final set = AppAreaScope.of(context);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
        // the empty ring with the clock: the mark is with the teacher (Stu2Exams state=pending)
        SizedBox.square(
          dimension: ExamScoreCard.ring,
          child: Stack(alignment: Alignment.center, children: [
            AppProgressRing(value: 0, size: ExamScoreCard.ring, stroke: AppSpace.sm, tone: set.tone, showPercent: false,
                semanticLabel: t('عند المعلم', 'With the teacher')),
            Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: sun.tint, borderRadius: BorderRadius.circular(AppRadius.nav)),
                child: Icon(Icons.schedule_rounded, size: AppIconSize.lg, color: sun.ink),
              ),
              AppSpace.gapXs,
              Text(t('عند المعلم', 'With the teacher'), style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ]),
        ),
        AppSpace.gapMd,
        Text(stateText, textAlign: TextAlign.center, style: AppType.section(context)),
        AppSpace.gapSm,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, alignment: WrapAlignment.center, children: [
          AppStatusBadge(
              label: needsReview
                  ? t('سؤال مكتوب بانتظار التصحيح', 'A written question is waiting')
                  : t('تظهر النتيجة عندما ينشرها المعلم', 'The result shows once the teacher publishes it'),
              tone: needsReview ? AppTone.warning : AppTone.neutral),
        ]),
        if (onDone != null) ...[
          AppSpace.gapMd,
          AppButton.primary(label: t('العودة إلى الدورة', 'Back to the course'), icon: Icons.menu_book_rounded, onPressed: onDone),
        ],
      ]),
    );
  }
}

/// The score card: the ring with the percentage and "your mark" inside, the outcome stamp on its edge, the marks and
/// the next step. A pass fires the burst once.
class ExamScoreCard extends StatefulWidget {
  const ExamScoreCard({super.key, required this.percentage, required this.score, required this.maxScore, required this.passed,
      this.needsReview = false, this.stateText, this.memoryKey, this.onDone, this.onReview, this.headline, this.passPercent, this.onRetry, this.notes = const []});

  /// "Try again": the forward button when the exam was not passed, a quiet one beside "Continue" when it was.
  final Future<void> Function()? onRetry;

  /// More short facts beside the marks.
  final List<String> notes;

  /// What passes this exam ("Pass from 60 %"); null: not told.
  final double? passPercent;
  final double? percentage;
  final String? score;
  final String maxScore;
  final bool? passed;
  final bool needsReview;
  final String? stateText;

  /// "Go through your mistakes".
  final VoidCallback? onReview;
  final String? headline;
  final String? memoryKey;
  final VoidCallback? onDone;

  /// The ring of the result: the area's large ring.
  static const double ring = 136;

  @override
  State<ExamScoreCard> createState() => _ExamScoreCardState();
}

class _ExamScoreCardState extends State<ExamScoreCard> {
  final _anchor = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.passed == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) AppBurst.fire(context, BurstMoment.examPassed, anchor: _anchor);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.colors.kit;
    final pct = widget.percentage;
    final passed = widget.passed;
    final tone = passed == true ? k.ok : (passed == false ? k.warmTone : AppAreaScope.of(context).tone);
    final figure = pct == null ? '—' : appPercent(pct, decimals: pct == pct.roundToDouble() ? 0 : 1);
    final big = AppType.figureLarge(context).copyWith(fontSize: 34, height: 1.15, fontWeight: FontWeight.w700);
    final stamp = passed == null || passed == false
        ? null
        : AppSlap(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
              decoration: BoxDecoration(
                color: context.colors.cardBg,
                borderRadius: BorderRadius.circular(AppRadius.glyph),
                border: Border.all(color: tone.color, width: 3),
                boxShadow: [BoxShadow(color: tone.ink.withValues(alpha: .25), blurRadius: 14, offset: const Offset(0, 6))],
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.check_rounded, size: AppIconSize.sm, color: tone.ink),
                const SizedBox(width: AppSpace.xxs),
                Text(t('ناجح', 'Passed'), style: AppType.bodyStrong(context).copyWith(color: tone.ink, height: 1.4, fontWeight: FontWeight.w700)),
              ]),
            ),
          );
    final ring = SizedBox(
          width: ExamScoreCard.ring + AppSpace.xxl,
          height: ExamScoreCard.ring + AppSpace.xs,
          child: Stack(alignment: Alignment.bottomCenter, clipBehavior: Clip.none, children: [
            AppProgressRing(
              key: _anchor,
              value: ((pct ?? 0) / 100).clamp(0.0, 1.0),
              size: ExamScoreCard.ring,
              stroke: AppSpace.sm,
              tone: tone,
              showPercent: false,
              // the ring wears the tone itself (the figure inside is drawn on its own, in ink)
              labelStyle: big,
              semanticLabel: figure,
            ),
            SizedBox(
              width: ExamScoreCard.ring - AppSpace.xl,
              height: ExamScoreCard.ring,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: pct == null
                      ? Text(figure, style: big)
                      // the sign follows the digits in the page's own direction
                      : Row(mainAxisSize: MainAxisSize.min, children: [
                          Directionality(
                              textDirection: TextDirection.ltr,
                              child: AppOdometer(figure.substring(0, figure.length - 1), memoryKey: widget.memoryKey, style: big)),
                          Text(figure.substring(figure.length - 1), style: big),
                        ]),
                ),
                Text(t('درجتك', 'Your mark'), style: AppType.meta(context).copyWith(fontWeight: FontWeight.w700)),
              ]),
            ),
            if (stamp != null) PositionedDirectional(top: 0, end: 0, child: stamp),
          ]),
        );
    Widget chips(WrapAlignment al) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, alignment: al, children: [
          AppStatusBadge(
              label: appDigits(widget.score == null ? t('الدرجة تنتظر المراجعة', 'The score awaits review') : t('${widget.score} من ${widget.maxScore}', '${widget.score} of ${widget.maxScore}')),
              tone: passed == true ? AppTone.success : AppTone.neutral),
          // the attempt's state ("Graded", "Submitted automatically …"): the hero carries it only when there is no
          // pass mark, so the card names it when the hero speaks of the outcome
          if (widget.passPercent != null)
            AppStatusBadge(label: t('النجاح من ${appPercent(widget.passPercent!)}', 'Pass from ${appPercent(widget.passPercent!)}'), tone: AppTone.neutral),
          if (widget.stateText != null && passed != null) AppStatusBadge(label: widget.stateText!, tone: AppTone.neutral),
          for (final n in widget.notes) AppStatusBadge(label: appDigits(n)),
          if (widget.needsReview) AppStatusBadge(label: t('بعض الإجابات لدى المعلم', 'Some answers are with the teacher'), tone: AppTone.warning),
        ]);
    final button = widget.onDone == null
        ? null
        : (
          passed == true
              ? AppButton.hot(label: t('أكمل الدورة', 'Continue the course'), icon: Icons.play_arrow_rounded, onPressed: widget.onDone)
              : widget.onRetry != null
                  ? AppButton.secondary(label: t('العودة إلى الدورة', 'Back to the course'), onPressed: widget.onDone)
                  : AppButton.primary(label: t('العودة إلى الدورة', 'Back to the course'), onPressed: widget.onDone));
    final again = widget.onRetry == null
        ? null
        : passed == true
            ? AppButton.secondary(key: const ValueKey('exam.result.retry'), label: t('حاول مرة أخرى', 'Try again'), icon: Icons.replay_rounded, onPressed: widget.onRetry)
            : AppButton.hot(key: const ValueKey('exam.result.retry'), label: t('حاول مرة أخرى', 'Try again'), icon: Icons.replay_rounded, onPressed: widget.onRetry);
    // the forward one first
    final buttons = passed == true ? [?button, ?again] : [?again, ?button];
    final review = widget.onReview == null
        ? null
        : StuLink(t('راجع أخطاءك', 'Go through your mistakes'), ink: context.colors.textDark, onTap: widget.onReview);
    Widget head(TextAlign al) =>
        Text(widget.headline ?? '', textAlign: al, style: AppType.section(context).copyWith(fontWeight: FontWeight.w700));
    // Stu2Exams: on a wide card the ring stands at the start and the chips and the next step beside it
    return AppCard(
      child: LayoutBuilder(builder: (context, box) {
        if (box.maxWidth >= 520) {
          return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            ring,
            const SizedBox(width: AppSpace.lg),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                if (widget.headline != null) ...[head(TextAlign.start), AppSpace.gapSm],
                chips(WrapAlignment.start),
                if (buttons.isNotEmpty || review != null) ...[
                  AppSpace.gapMd,
                  Wrap(spacing: AppSpace.md, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [...buttons, ?review]),
                ],
              ]),
            ),
          ]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
          ring,
          AppSpace.gapMd,
          if (widget.headline != null) ...[head(TextAlign.center), AppSpace.gapSm],
          chips(WrapAlignment.center),
          for (final (i, b) in buttons.indexed) ...[i == 0 ? AppSpace.gapMd : AppSpace.gapSm, SizedBox(width: double.infinity, child: b)],
          if (review != null) ...[AppSpace.gapSm, review],
        ]);
      }),
    );
  }
}


/// "Your answers": one filter row, then every answer with its regrade line.
class _AnswersCard extends StatefulWidget {
  const _AnswersCard({required this.answers, required this.appealLine});
  final List<ResultAnswer> answers;
  final Widget? Function(ResultAnswer a) appealLine;

  @override
  State<_AnswersCard> createState() => _AnswersCardState();
}

class _AnswersCardState extends State<_AnswersCard> {
  ExamVerdict? _only;

  ExamVerdict _verdict(ResultAnswer a) => examVerdictOf(score: a.score, max: a.max, voided: a.isVoided);

  @override
  Widget build(BuildContext context) {
    final right = widget.answers.where((a) => _verdict(a) == ExamVerdict.correct).length;
    final shown = _only == null ? widget.answers : widget.answers.where((a) => _verdict(a) == _only).toList();
    final filters = <(ExamVerdict?, String)>[
      (null, t('الكل', 'All')),
      (ExamVerdict.correct, t('الصحيحة', 'Right')),
      (ExamVerdict.wrong, t('الخاطئة', 'Wrong')),
      if (widget.answers.any((a) => _verdict(a) == ExamVerdict.partial)) (ExamVerdict.partial, t('جزئي', 'Partial')),
    ];
    return AppCard(
      title: t('إجاباتك', 'Your answers'),
      action: Text(appDigits(t('$right صحيحة من ${widget.answers.length}', '$right right of ${widget.answers.length}')), style: AppType.meta(context)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final (v, label) in filters) AppChip(label: label, selected: _only == v, onTap: () => setState(() => _only = v)),
        ]),
        AppSpace.gapSm,
        for (final (i, a) in shown.indexed) ...[
          if (i > 0) const StuDashLine(),
          AppReveal(index: i, group: 'exam.result', child: ResultAnswerCard(answer: a, footer: widget.appealLine(a))),
        ],
      ]),
    );
  }
}

/// «نموذج الإجابة» (D-2789): what the teacher sent back. A head card (the score, «صحيحة ٨ · خاطئة ٢ · جزئية ١»,
/// «أرسله معلمك في …», the verdict filter), then every question as THIS student saw it (their own option order), read-only,
/// with the key drawn on it: the right choices ticked, a wrong pick crossed, the correct answer / model answer and
/// rubric under it, then «إجابتك», «ملاحظة المعلم», «الشرح» and the regrade line. Plain values (the harness pumps it);
/// an answer without its question body (an older engine) falls back to [ResultAnswerCard].
class ExamKeySection extends StatefulWidget {
  const ExamKeySection({super.key, required this.answers, this.sentAt, this.score, this.maxScore, this.imageLoader, this.appealLine});
  final List<ResultAnswer> answers;

  /// When the teacher sent it (null: the exam's own "answers + key" view).
  final DateTime? sentAt;

  /// The attempt's mark ("8" of "10"), already in the page's digits; null = still being marked.
  final String? score;
  final String? maxScore;
  final Future<Uint8List> Function(String id)? imageLoader;
  final Widget? Function(ResultAnswer a)? appealLine;

  @override
  State<ExamKeySection> createState() => _ExamKeySectionState();
}

class _ExamKeySectionState extends State<ExamKeySection> {
  ExamVerdict? _only;

  @override
  Widget build(BuildContext context) {
    final all = widget.answers;
    int count(ExamVerdict v) => all.where((a) => _verdict(a) == v).length;
    final right = count(ExamVerdict.correct), wrong = count(ExamVerdict.wrong), partial = count(ExamVerdict.partial);
    final shown = _only == null ? all : all.where((a) => _verdict(a) == _only).toList();
    final filters = <(ExamVerdict?, String)>[
      (null, t('الكل', 'All')),
      (ExamVerdict.correct, t('الصحيحة', 'Right')),
      (ExamVerdict.wrong, t('الخاطئة', 'Wrong')),
      if (partial > 0) (ExamVerdict.partial, t('جزئية', 'Partial')),
    ];
    final head = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const AppIconBox(icon: Icons.fact_check_outlined),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('نموذج الإجابة', 'Model answer'), style: AppType.section(context)),
              if (widget.score != null && widget.maxScore != null)
                Text(appDigits(t('درجتك ${widget.score} من ${widget.maxScore}', 'Your mark: ${widget.score} of ${widget.maxScore}')),
                    style: AppType.bodyStrong(context)),
            ]),
          ),
        ]),
        AppSpace.gapSm,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppStatusBadge(label: appDigits(t('صحيحة $right', 'Right $right')), tone: AppTone.success, icon: Icons.check_rounded),
          AppStatusBadge(label: appDigits(t('خاطئة $wrong', 'Wrong $wrong')), tone: AppTone.danger, icon: Icons.close_rounded),
          if (partial > 0) AppStatusBadge(label: appDigits(t('جزئية $partial', 'Partial $partial')), tone: AppTone.warning, icon: Icons.contrast_rounded),
        ]),
        if (widget.sentAt != null) ...[
          AppSpace.gapXs,
          Text(appDigits(t('أرسله معلمك في ${AppTime.dateTime(widget.sentAt!)}', 'Sent by your teacher on ${AppTime.dateTime(widget.sentAt!)}')),
              style: AppType.meta(context)),
        ],
        AppSpace.gapSm,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final (v, label) in filters) AppChip(label: label, selected: _only == v, onTap: () => setState(() => _only = v)),
        ]),
      ]),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      head,
      if (shown.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.lg),
          child: Text(t('ما فيه أسئلة هنا', 'No questions here'), textAlign: TextAlign.center, style: AppType.meta(context)),
        ),
      for (final a in shown)
        Padding(
          key: ValueKey('exam.key.q${a.questionId}'),
          padding: const EdgeInsets.only(top: AppSpace.md),
          child: ExamKeyQuestion(answer: a, imageLoader: widget.imageLoader, footer: widget.appealLine?.call(a)),
        ),
    ]);
  }
}

/// Option types: the key is drawn on the choices themselves, so no "correct answer" text is repeated under them.
bool _optionType(String type) => type == 'mcq_single' || type == 'mcq_multi';

bool _openType(String type) => type == 'short_answer' || type == 'essay' || type == 'file_upload';

/// The section a returned question is drawn in (no title row: the result has its own).
final _keySection = PaperSection(sectionId: 0, title: '', mode: 'online', navigation: 'free', questions: const []);

/// The reveal of one returned answer: ticks / crosses on the choices, and for every other type the correct answer in
/// words (`correct_display`, else the public key as text); an open question shows its model answer instead.
QuestionReveal examKeyReveal(ResultAnswer a) {
  final v = _verdict(a);
  final option = _optionType(a.type);
  final open = _openType(a.type);
  String? display;
  if (!option && !(open && (a.modelAnswer ?? '').isNotEmpty) && a.hasCorrect) {
    final s = a.correctText.trim();
    display = s.isEmpty || s == '—' ? null : s;
  }
  return QuestionReveal(
    correctIds: option ? optionIdsOf(a.correctAnswer) : const {},
    studentPickIds: option ? optionIdsOf(a.yourAnswer) : const {},
    modelText: a.modelAnswer,
    rubric: a.rubric,
    display: display,
    verdict: switch (v) {
      ExamVerdict.correct => 'correct',
      ExamVerdict.wrong => 'wrong',
      ExamVerdict.partial => 'partial',
      ExamVerdict.pending => 'pending',
      ExamVerdict.cancelled => null,
    },
  );
}

ExamVerdict _verdict(ResultAnswer a) => examVerdictOf(score: a.score, max: a.max, voided: a.isVoided);

/// Nothing was answered: no value, or one that reads as empty.
bool examKeyUnanswered(ResultAnswer a) {
  final y = a.yourAnswer;
  if (y == null) return true;
  if (a.yourAnswerDisplay != null) return false;
  return a.yourAnswerText.trim() == '—' || a.yourAnswerText.trim().isEmpty;
}

/// «درجتك ٢ من ٣» / «قيد التصحيح» / «من ٣».
String examKeyMarkText(ResultAnswer a) {
  if (a.score == null) {
    return a.max == null ? t('قيد التصحيح', 'Being marked') : appDigits(t('قيد التصحيح · من ${gradeLogValueText(a.max)}', 'Being marked · of ${gradeLogValueText(a.max)}'));
  }
  return appDigits(a.max == null
      ? t('درجتك ${gradeLogValueText(a.score)}', 'Your mark ${gradeLogValueText(a.score)}')
      : t('درجتك ${gradeLogValueText(a.score)} من ${gradeLogValueText(a.max)}', 'Your mark ${gradeLogValueText(a.score)} of ${gradeLogValueText(a.max)}'));
}

/// One returned question: the sitting's card read-only with the key on it, then the answer lines and notes.
class ExamKeyQuestion extends StatelessWidget {
  const ExamKeyQuestion({super.key, required this.answer, this.imageLoader, this.footer});
  final ResultAnswer answer;
  final Future<Uint8List> Function(String id)? imageLoader;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final a = answer;
    final body = a.body;
    if (body == null || body.isEmpty) {
      return AppCard(child: ResultAnswerCard(answer: a, footer: footer));
    }
    final c = context.colors;
    final k = c.kit;
    final wrong = _verdict(a) == ExamVerdict.wrong;
    final unanswered = examKeyUnanswered(a);
    final q = PaperQuestion(
        questionId: a.questionId,
        type: a.type,
        points: a.max ?? 0,
        body: {...body, if ((body['prompt'] ?? '').toString().isEmpty && a.prompt.isNotEmpty) 'prompt': a.prompt},
        answer: a.yourAnswer is Map ? Map<String, dynamic>.from(a.yourAnswer as Map) : null,
        sectionIndex: 0,
        index: a.position > 0 ? a.position - 1 : 0);
    final details = <Widget>[
      if (a.isVoided)
        Align(alignment: AlignmentDirectional.centerStart, child: TeaBadge(voidedChipText(a.voided!), color: c.warning, icon: Icons.block_rounded)),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        unanswered
            ? _KeyPill(label: t('إجابتك', 'Your answer'), value: t('ما جاوبت', 'Not answered'), tone: k.accent(AppAccent.sun))
            : _KeyPill(label: t('إجابتك', 'Your answer'), value: a.yourAnswerText, tone: wrong ? k.live : null),
        if (_optionType(a.type) && a.hasCorrect) _KeyPill(label: t('الإجابة الصحيحة', 'Correct answer'), value: a.correctText, tone: k.ok),
      ]),
      if (a.comment != null || a.criteria.isNotEmpty) _KeyNote(comment: a.comment, criteria: a.criteria),
      if (a.explanation != null)
        _KeyText(icon: Icons.menu_book_outlined, label: t('الشرح', 'Explanation'), text: a.explanation!),
      ?footer,
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ExamQuestionCard(
        question: q,
        section: _keySection,
        enabled: false,
        onAnswer: (_) {},
        number: a.position > 0 ? a.position : null,
        reveal: examKeyReveal(a),
        pointsBadge: examKeyMarkText(a),
        imageLoader: imageLoader,
        embedded: true,
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.sm, AppSpace.sm, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, w) in details.indexed) ...[if (i > 0) AppSpace.gapXs, w],
        ]),
      ),
    ]);
  }
}

/// «إجابتك: …» as a pill: calm grey, the live tint when wrong, the ok tint for the right one, sun when unanswered.
class _KeyPill extends StatelessWidget {
  const _KeyPill({required this.label, required this.value, this.tone});
  final String label;
  final String value;
  final KitTone? tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
      decoration: BoxDecoration(color: tone?.tint ?? c.inputBg, borderRadius: AppRadius.controlAll),
      child: Text(appDigits('$label: $value'), maxLines: 6, overflow: TextOverflow.ellipsis,
          style: AppType.label(context).copyWith(color: tone?.ink ?? c.textMedium, fontWeight: FontWeight.w700)),
    );
  }
}

/// A labelled block of text under a returned question («الشرح»).
class _KeyText extends StatelessWidget {
  const _KeyText({required this.icon, required this.label, required this.text});
  final IconData icon;
  final String label;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: AppIconSize.sm, color: c.textMedium),
      const SizedBox(width: AppSpace.xs),
      Expanded(
        child: Text(appDigits('$label: $text'),
            style: AppType.label(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w400, height: 1.7)),
      ),
    ]);
  }
}

/// «ملاحظة المعلم»: the teacher's comment and the marks per criterion.
class _KeyNote extends StatelessWidget {
  const _KeyNote({this.comment, this.criteria = const []});
  final String? comment;
  final List<Map<String, dynamic>> criteria;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sun = c.kit.accent(AppAccent.sun);
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(color: sun.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.chat_bubble_outline_rounded, size: AppIconSize.sm, color: sun.ink),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text(t('ملاحظة المعلم', "Teacher's note"), style: AppType.label(context).copyWith(color: sun.ink, fontWeight: FontWeight.w700))),
        ]),
        if (comment != null) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(comment!, style: AppType.body(context).copyWith(color: c.textDark)),
        ],
        for (final r in criteria)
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
                          : t('${gradeLogValueText(r['score'])} من ${gradeLogValueText(r['points'])}', '${gradeLogValueText(r['score'])} of ${gradeLogValueText(r['points'])}')),
                      style: AppType.meta(context).copyWith(fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()])),
                ],
              ]),
            ),
      ]),
    );
  }
}

/// THE moment of the result page: the score as a large rolling figure on a block whose tone is the outcome — gold for
/// a top mark, emerald for a pass, peach otherwise (never danger: a result is not an error) — with the outcome also in
/// words and a glyph. It leans a little under the pointer.
class ExamScoreBlock extends StatelessWidget {
  const ExamScoreBlock({super.key, required this.examTitle, required this.stateText, required this.percentage, required this.score,
      required this.maxScore, required this.passed, this.needsReview = false, this.memoryKey});
  final String examTitle;
  final String stateText;
  final double? percentage;

  /// null = the score awaits review
  final String? score;
  final String maxScore;
  final bool? passed;
  final bool needsReview;
  final String? memoryKey;

  /// The score is the page's one big figure: the display role drawn this much larger.
  static const double figureScale = 1.75;

  @override
  Widget build(BuildContext context) {
    final pct = percentage;
    final top = passed == true && pct != null && pct >= examTopMarkPercent;
    final tone = top ? AppBlockTone.gold : (passed == true ? AppBlockTone.emerald : AppBlockTone.peach);
    final b = AppBlockColors.of(context, tone);
    final figure = pct == null ? '—' : '${pct.toStringAsFixed(pct == pct.roundToDouble() ? 0 : 1)}%';
    final display = AppType.display(context);
    final figureStyle = display.copyWith(
        fontSize: (display.fontSize ?? AppSpace.xl) * figureScale,
        color: b.ink, height: 1, fontFeatures: const [FontFeature.tabularFigures(), FontFeature.liningFigures()]);
    final outcome = passed == null
        ? null
        : AppStatusBadge(
            label: passed == true ? t('ناجح', 'Passed') : t('لم يجتز', 'Not passed'),
            tone: top ? AppTone.gold : (passed == true ? AppTone.success : AppTone.warning),
            icon: top ? Icons.workspace_premium_rounded : (passed == true ? Icons.check_circle_rounded : Icons.info_outline_rounded),
          );
    return AppTilt.subtle(
      radius: AppRadius.block,
      child: AppBlock(
        tone: tone,
        hero: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(examTitle, maxLines: 3, overflow: TextOverflow.ellipsis,
              style: AppType.section(context).copyWith(color: b.ink, fontFamilyFallback: AppFonts.fallback)),
          const SizedBox(height: AppSpace.xxs),
          Text(stateText, style: AppType.meta(context).copyWith(color: b.muted)),
          const SizedBox(height: AppSpace.lg),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: AppSpace.md,
            runSpacing: AppSpace.sm,
            children: [
              Directionality(
                textDirection: TextDirection.ltr,
                // the figure never clips: on a narrow phone with large text it scales down to the block
                child: FittedBox(fit: BoxFit.scaleDown, child: pct == null ? Text(figure, style: figureStyle) : AppOdometer(figure, memoryKey: memoryKey, style: figureStyle)),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xxs),
                child: Text(
                    score == null ? t('الدرجة تنتظر المراجعة', 'The score awaits review') : t('$score من $maxScore', '$score of $maxScore'),
                    style: AppType.bodyStrong(context).copyWith(color: b.ink)),
              ),
            ],
          ),
          if (pct != null) ...[
            const SizedBox(height: AppSpace.md),
            ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: SizedBox(
                  height: AppSpace.xs,
                  child: Stack(children: [
                    Positioned.fill(child: ColoredBox(color: b.ink.withValues(alpha: .1))),
                    AppFill(
                      value: (pct / 100).clamp(0.0, 1.0),
                      builder: (_, v) => FractionallySizedBox(alignment: AlignmentDirectional.centerStart, widthFactor: v, heightFactor: 1, child: ColoredBox(color: b.ink)),
                    ),
                  ]),
                ),
              ),
            ),
          ],
          if (outcome != null || needsReview) ...[
            const SizedBox(height: AppSpace.md),
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
              ?outcome,
              if (needsReview)
                Text(t('بعض الإجابات ما زالت قيد المراجعة', 'Some answers are still under review'), style: AppType.meta(context).copyWith(color: b.muted)),
            ]),
          ],
        ]),
      ),
    );
  }
}

extension on ExamResultBody {
  /// The request already made about a question (a new one starts from the side card).
  Widget? _appealLine(BuildContext context, int questionId) {
    final c = context.colors;
    final a = appeals[questionId];
    if (a != null) {
      return Text(a.note == null || a.note!.isEmpty ? t('تظلم: ${appealStateText(a.state)}', 'Appeal: ${appealStateText(a.state)}')
              : t('تظلم ${appealStateText(a.state)}: ${a.note}', 'Appeal ${appealStateText(a.state)}: ${a.note}'),
          style: AppType.meta(context).copyWith(color: a.state == 'accepted' ? c.success : c.textMedium), maxLines: 3, overflow: TextOverflow.ellipsis);
    }
    return null;
  }
}

class ExamResultScreen extends StatefulWidget {
  const ExamResultScreen({super.key, required this.result, required this.examTitle});
  final Map<String, dynamic> result;
  final String examTitle;

  @override
  State<ExamResultScreen> createState() => _ExamResultScreenState();
}

/// An `exam_notice` that changes what this result shows (the model answer sent, results published) for [attemptId]
/// or, when the notice names no attempt, its [examId]. The fields come flat or under `data`.
bool examResultNoticeConcerns(Map<String, dynamic> data, {required int attemptId, int? examId}) {
  final inner = data['data'] is Map ? Map<String, dynamic>.from(data['data'] as Map) : const <String, dynamic>{};
  Object? pick(String k) => data[k] ?? inner[k];
  final kind = '${pick('kind') ?? ''}';
  if (kind != 'answer_key_sent' && kind != 'results_published') return false;
  final aid = int.tryParse('${pick('attempt_id') ?? ''}');
  if (aid != null) return aid == attemptId;
  final eid = int.tryParse('${pick('exam_id') ?? ''}');
  return eid != null && examId != null && eid == examId;
}

class _ExamResultScreenState extends State<ExamResultScreen> {
  final _api = ExamInsightsApi();
  Map<int, Appeal> _appeals = const {};
  bool _canAppeal = false;
  late Map<String, dynamic> _result = widget.result;
  StreamSubscription<LiveEvent>? _sub;

  int get _attemptId => asInt(_result['attempt_id']);

  @override
  void initState() {
    super.initState();
    _load();
    // D-2785: the teacher sends the model answer while this page is open → the result is read again (one GET)
    if (_attemptId != 0) {
      _sub = LiveEvents.instance.listen({LiveEvents.examNotice}, (e) {
        final examId = _result['exam_id'] == null ? null : asInt(_result['exam_id']);
        if (examResultNoticeConcerns(e.data, attemptId: _attemptId, examId: examId)) _reload();
      });
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _reload() async {
    final r = await ExamEngineApi().result(_attemptId);
    if (!mounted || !r.ok) return;
    setState(() => _result = {..._result, ...r.map});
    _load();
  }

  Future<Uint8List> _image(String id) => QuestionMediaApi().attemptBytes(_attemptId, id);

  Future<void> _load() async {
    if (_result['visible'] != true || _attemptId == 0) return;
    final r = await _api.myAppeals(_attemptId);
    if (!mounted || !r.ok) return;
    final list = asMapList(r.map['items']).map(Appeal.fromJson).toList();
    final since = DateTime.tryParse('${r.map['results_visible_since'] ?? ''}');
    final days = asInt(r.map['days']);
    setState(() {
      _appeals = {for (final a in list) if (a.state != 'withdrawn') a.questionId: a};
      _canAppeal = r.map['enabled'] == true && since != null && DateTime.now().toUtc().isBefore(since.add(Duration(days: days)));
    });
  }

  Future<void> _appeal(List<(int, String)> questions) async {
    final sent = await showAppSheet<bool>(context, (_) => StudentAppealSheet(
          questions: questions,
          onSubmit: (questionId, reason, photo) async {
            final r = await _api.appeal(_attemptId, questionId, reason);
            if (!r.ok) return appealCodeText(r.code, r.message);
            if (photo != null) {
              // the appeal is sent by now: a photo that did not go up is said, never sent twice
              final p = await _api.appealPhoto(asInt(r.map['id']), photo.$1, photo.$2);
              if (!p.ok) showAppNotice(t('أُرسل طلبك من غير الصورة: ', 'Sent without the photo: ') + appealCodeText(p.code, p.message), error: true);
            }
            return null;
          },
        ));
    if (sent == true) _load();
  }

  String? _firstName(BuildContext context) {
    final name = Provider.of<MyAuthProvider?>(context, listen: false)?.currentUser?.name.trim() ?? '';
    return name.isEmpty ? null : name.split(RegExp(r'\s+')).first;
  }

  @override
  Widget build(BuildContext context) => BasePage(
        key: const ValueKey('exam.result'),
        appBar: AppHeader(title: t('نتيجة الاختبار', 'Exam result'), actions: const [HelpInfoButton(pageId: 'exam.result')]),
        child: ExamResultBody(result: _result, examTitle: widget.examTitle, appeals: _appeals, onAppeal: _canAppeal ? _appeal : null,
            firstName: _firstName(context), onDone: () => Navigator.maybePop(context),
            imageLoader: _attemptId == 0 ? null : _image,
            onEnroll: ResultExtras.of(_result).courseId == null ? null : () => AppNavigator.openCourse(ResultExtras.of(_result).courseId!),
            onReview: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StudentFlagsScreen(initialTab: 1)))),
      );
}

/// A mark without a trailing ".0" (2.0 → "2", 2.5 → "2.5").
String fmtScore(Object? v) {
  final n = v is num ? v : num.tryParse('$v');
  if (n == null) return '$v';
  return n == n.roundToDouble() ? '${n.toInt()}' : n.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
}
