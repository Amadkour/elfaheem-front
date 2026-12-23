// What a student sees after an Exam Engine attempt: by the exam's results policy (nothing before it allows). Once the
// teacher sends the model answer (D-2782, `key_sent_at`) or the exam shows the key, the answers become the
// «نموذج الإجابة» section ([StuAnswersSection]): every question as the student saw it, read-only, with the key drawn on it.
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
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:provider/provider.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMapList, t;
import 'package:flutter_education_app/features/exams/exam_grading.dart' show ResultAnswer, gradeLogValueText, voidedChipText;
import 'package:flutter_education_app/features/exams/exam_grading_widgets.dart' show ExamVerdict, ExamVerdictMark, ResultAnswerCard, examVerdictOf;
import 'package:flutter_education_app/features/exams/exam_insights.dart';
import 'package:flutter_education_app/features/exams/exam_page_width.dart';
import 'package:flutter_education_app/features/exams/exam_insights_screen.dart' show StudentAppealSheet;
import 'package:flutter_education_app/features/analytics/student/flags/student_flags_screen.dart' show StudentFlagsScreen;
import 'package:flutter_education_app/features/certificates/student/my_certificates_screen.dart' show MyCertificatesScreen;
import 'package:flutter_education_app/features/courses/student/stu_bits.dart' show StuDashLine;
import 'package:flutter_education_app/features/exams/student_v2/stu_exams_logic.dart' show stuWhen;
import 'package:flutter_education_app/features/exams/student_v2/stu_result_parts.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/exams/stu_exam_result_parts.dart';
import 'package:flutter_education_app/features/exams/stu_exam_sit.dart' show examDigits;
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

/// The result page, plain values (exams redesign S03 / S04): one card saying where the result stands, then the answers
/// beside the model answer, the regrade request already made, and one button back. Pieces: student_v2/stu_result_parts.dart.
class ExamResultBody extends StatefulWidget {
  const ExamResultBody({super.key, required this.result, required this.examTitle, this.appeals = const {}, this.onAppeal, this.firstName, this.onDone, this.onEnroll, this.onReview,
      this.onRetry, this.canRetry, this.notes = const [], this.warning, this.imageLoader, this.doneLabel, this.onCertificate});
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

  /// The button back (null: no button); [doneLabel]: its words, default «العودة إلى اختباراتي».
  final VoidCallback? onDone;
  final String? doneLabel;

  /// "My certificate" on the result that earned one (null: the words only).
  final VoidCallback? onCertificate;

  /// "Enroll in the course" on the result of a passed entry exam (null: the card shows no button).
  final VoidCallback? onEnroll;

  /// Within this many percent under the pass mark the result reads "you were close".
  static const double _nearPass = 20;

  @override
  State<ExamResultBody> createState() => _ExamResultBodyState();
}

class _ExamResultBodyState extends State<ExamResultBody> {
  /// The answers shown: null = all (the tabs and the pills of the top card set it).
  ExamVerdict? _only;

  /// The request already made about a question.
  Widget? _appealLine(BuildContext context, int questionId) {
    final c = context.colors;
    final a = widget.appeals[questionId];
    if (a == null) return null;
    final note = a.note == null || a.note!.isEmpty ? '' : ': ${a.note}';
    return Text(t('تظلم ${appealStateText(a.state)}$note', 'Appeal ${appealStateText(a.state)}$note'),
        style: AppType.meta(context).copyWith(color: a.state == 'accepted' ? c.success : c.textMedium), maxLines: 3, overflow: TextOverflow.ellipsis);
  }

  @override
  Widget build(BuildContext context) {
    final w = widget, result = w.result;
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
    // the attempt's number when the server sends it
    final attempt = (result['attempt_no'] as num?)?.toInt(), attempts = (result['max_attempts'] as num?)?.toInt();
    final outOfTries = attempt != null && attempts != null && attempt >= attempts;
    final left = attempt == null || attempts == null || outOfTries || w.canRetry == false ? 0 : attempts - attempt;
    // "close" is said only when it was: far under the pass mark the page encourages instead
    final pass = (result['pass_percent'] as num?)?.toDouble();
    final near = percentage == null || pass == null || pass - percentage <= ExamResultBody._nearPass;
    final sentAt = examParseUtc(result['key_sent_at']), submitted = examParseUtc(result['submitted_at']);
    final withKey = answers.isNotEmpty && (sentAt != null || answers.any((a) => a.hasCorrect));
    final cert = ResultExtras.showCertificate(result);
    final words = stuResultWords(
      visible: visible,
      needsReview: needsReview,
      passed: passed,
      near: near,
      name: w.firstName,
      attemptsLeft: left,
      outOfTries: outOfTries,
      withKey: withKey,
      hasCertificate: cert,
      certificate: cert ? ResultExtras.of(result).certificateTitle : null,
    );
    int count(ExamVerdict v) => answers.where((a) => stuVerdict(a) == v).length;
    final wrong = count(ExamVerdict.wrong);
    final marked = <(int, String)>[
      if (answers.isEmpty)
        for (final (i, q) in questions.indexed)
          if (q['score'] != null && !w.appeals.containsKey(asInt(q['question_id'])))
            (asInt(q['question_id']), xwFill('xw_p8_question_n', {'n': examDigits('${q['position'] ?? i + 1}')})),
    ];
    final latest = w.appeals.isEmpty ? null : (w.appeals.values.toList()..sort((a, b) => b.id.compareTo(a.id))).first;
    final again = w.onRetry;

    final top = StuResultTop(
      title: w.examTitle,
      visible: visible,
      kicker: words.kicker,
      score: visible ? score : null,
      maxScore: visible ? max : '',
      percentage: percentage,
      passed: passed,
      facts: [
        if (!visible && submitted != null)
          xwFill('xw_p8_submitted_at', {'when': stuWhen(submitted, AppTime.now())})
        else
          resultStateText(state, needsReview: needsReview, score: rawScore, platform: platform),
        if (visible && percentage != null) appPercent(percentage, decimals: percentage == percentage.roundToDouble() ? 0 : 1),
        if (visible && pass != null) xwFill('xw_p8_pass_from', {'pct': appPercent(pass)}),
        if (attempt != null && attempts != null) xwFill('xw_p8_attempt_of', {'n': examDigits('$attempt'), 'all': examDigits('$attempts')}),
        if (visible && sentAt != null) xwFill('xw_p8_sent_at', {'when': stuWhen(sentAt, AppTime.now())}),
        ...w.notes,
      ],
      pills: [
        if (visible)
          for (final v in const [ExamVerdict.correct, ExamVerdict.wrong, ExamVerdict.partial, ExamVerdict.pending])
            if (count(v) > 0) (verdict: v, count: count(v)),
      ],
      only: _only,
      onPill: (v) => setState(() => _only = v),
      line: words.line,
      note: visible ? null : xw('xw_p8_received'),
      retry: again == null || passed == true || !visible
          ? null
          : AppButton.hot(key: const ValueKey('exam.result.retry'), label: xw('xw_p8_try_again'), icon: Icons.refresh_rounded, expand: true, onPressed: again),
      actions: [
        if (cert && w.onCertificate != null)
          AppButton.primary(key: const ValueKey('exam.result.certificate'), label: xw('xw_p8_my_certificate'), icon: Icons.workspace_premium_outlined, onPressed: w.onCertificate),
        if (again != null && (passed == true || !visible))
          AppButton.secondary(key: const ValueKey('exam.result.retry'), label: xw('xw_p8_try_again'), icon: Icons.refresh_rounded, onPressed: again),
        if (visible && w.onAppeal != null && marked.isNotEmpty)
          AppButton.ghost(key: const ValueKey('exam.result.appeal'), label: xw('xw_p8_appeal_any'), icon: Icons.balance_rounded, onPressed: () => w.onAppeal!(marked)),
      ],
    );
    final blocks = <Widget>[
      if (w.warning != null) AppBanner(icon: Icons.warning_amber_rounded, color: context.colors.warning, text: w.warning!),
      top,
      if (ResultExtras.showQualified(result)) ResultQualifiedCard(onEnroll: w.onEnroll),
      if (visible && answers.isNotEmpty)
        StuAnswersSection(
          answers: answers,
          withKey: withKey,
          only: _only,
          onOnly: (v) => setState(() => _only = v),
          imageLoader: w.imageLoader,
          appealLine: (a) => _appealLine(context, a.questionId),
          onAppeal: w.onAppeal == null
              ? null
              : (a) => w.onAppeal!([(a.questionId, xwFill('xw_p8_question_n', {'n': examDigits('${a.position}')}))]),
          appealed: w.appeals.keys.toSet(),
        )
      else if (visible && questions.isNotEmpty)
        _PerQuestion(questions: questions, appealLine: (id) => _appealLine(context, id)),
      if (visible && latest != null) ExamAppealCard(appeal: latest),
      if (visible && wrong > 0 && w.onReview != null) ExamBankCard(count: wrong, onOpen: w.onReview),
      if (w.onDone != null)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.primary(
              key: const ValueKey('exam.result.done'),
              label: w.doneLabel ?? xw('xw_p8_back'),
              icon: Icons.menu_book_outlined,
              size: AppButtonSize.lg,
              onPressed: w.onDone),
        ),
    ];
    return AppAreaScope(
      area: AppArea.exam,
      child: ExamPageWidth(
        width: AppWidth.content,
        // each block is its own node: a page with one button was read (and tapped) as one long button
        builder: (side) => ListView(padding: EdgeInsets.fromLTRB(side, AppSpace.md, side, AppSpace.xl), children: [
          for (final (i, b) in blocks.indexed) ...[
            if (i > 0) AppSpace.gapMd,
            Semantics(container: true, explicitChildNodes: true, child: b),
          ],
        ]),
      ),
    );
  }
}

/// The marks question by question, when the exam shows no answers.
class _PerQuestion extends StatelessWidget {
  const _PerQuestion({required this.questions, required this.appealLine});
  final List<Map<String, dynamic>> questions;
  final Widget? Function(int questionId) appealLine;

  @override
  Widget build(BuildContext context) => AppCard(
        title: xw('xw_p8_per_question'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, q) in questions.indexed) ...[
            if (i > 0) const StuDashLine(gap: AppSpace.sm),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ExamVerdictMark(verdict: q['score'] == null ? ExamVerdict.pending : examVerdictOf(score: (q['score'] as num?)?.toDouble(), max: (q['max'] as num?)?.toDouble())),
              AppSpace.gapSm,
              Expanded(
                flex: 3,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.xxs),
                    // D-1131: the question's place on the paper (an older server sends none: the row's order)
                    child: Text(xwFill('xw_p8_question_n', {'n': examDigits('${q['position'] ?? i + 1}')}), style: AppType.bodyStrong(context)),
                  ),
                  ?appealLine(asInt(q['question_id'])),
                ]),
              ),
              AppSpace.gapSm,
              // the mark sits at the row's end, in a smaller share that wraps rather than overflows
              Expanded(
                flex: 2,
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpace.xxs),
                  child: Text(
                      q['score'] == null
                          ? xw('xw_p8_being_marked')
                          : examDigits(q['max'] is num
                              ? xwFill('xw_p8_score_of', {'score': fmtScore(q['score']), 'max': fmtScore(q['max'])})
                              : fmtScore(q['score'])),
                      textAlign: TextAlign.end,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.bodyStrong(context).copyWith(color: q['score'] == null ? context.colors.textMedium : context.colors.textDark)),
                ),
              ),
            ]),
          ],
        ]),
      );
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
  const ExamKeyQuestion({super.key, required this.answer, this.imageLoader, this.footer, this.bare = false});

  /// The question card alone: the answer lines and notes are drawn by the page around it (S03).
  final bool bare;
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
    final details = bare ? const <Widget>[] : <Widget>[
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
        padding: details.isEmpty ? EdgeInsets.zero : const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.sm, AppSpace.sm, 0),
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

class ExamResultScreen extends StatefulWidget {
  const ExamResultScreen({super.key, required this.result, required this.examTitle, this.onRetry});

  /// "Try again" (the list opens this page while another attempt can start); null: not offered here.
  final VoidCallback? onRetry;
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
        appBar: AppHeader(onRefresh: _load, title: t('نتيجة الاختبار', 'Exam result'), actions: const [HelpInfoButton(pageId: 'exam.result')]),
        child: ExamResultBody(result: _result, examTitle: widget.examTitle, appeals: _appeals, onAppeal: _canAppeal ? _appeal : null,
            firstName: _firstName(context), onDone: () => Navigator.maybePop(context),
            imageLoader: _attemptId == 0 ? null : _image,
            onRetry: widget.onRetry == null ? null : () async => widget.onRetry!(),
            onCertificate: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyCertificatesScreen())),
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
