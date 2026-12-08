// The questions step's list when the questions come from several sources (D-717), drawn: the "add more" bar (generate,
// Google Forms, an Excel file; writing one is the type row under the list), the strip above each written question
// (where it came from, move up / down), the card of a question held on the server (an import), and the separate
// choice of a ready exam paper, which cannot be mixed with questions in the app. Plain values only: the layout harness
// pumps each one (test/org/question_sources_test.dart); the calls live in the wizard.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/exam_quick.dart' show quickTypeLabel;
import 'package:flutter_education_app/features/exams/hub/create/exam_create_logic.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_create_parts.dart' show CreateQuestionWay, QuestionWayCards;
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart';

/// The generation that is running for this course (Tea2Exams q, `.ex-job`): what is written, how far it is, on the
/// brand's dark field. A tap opens the generator on it, to follow it or to take the questions.
class CreateGenJobBar extends StatelessWidget {
  const CreateGenJobBar({super.key, required this.ready, required this.total, required this.percent, this.source = '', this.running = true, this.onTap});
  final int ready, total, percent;

  /// The document the questions come from ('' = not known).
  final String source;
  final bool running;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = questionsCountText(total > 0 ? total : ready);
    final title = !running
        ? t('$n جاهزة لإضافتها', '$n ready to add')
        : source.isEmpty
            ? t('نكتب الآن $n', 'Writing $n')
            : t('نكتب الآن $n من «$source»', 'Writing $n from "$source"');
    final radius = BorderRadius.circular(AppRadius.nav);
    return Semantics(
      button: onTap != null,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(gradient: c.heroGradient, borderRadius: radius),
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm + AppSpace.hair, vertical: AppSpace.sm),
              child: Row(children: [
                Container(
                  width: AppTouch.min,
                  height: AppTouch.min,
                  decoration: BoxDecoration(color: c.heroGlass, borderRadius: AppRadius.controlAll),
                  child: Icon(Icons.auto_awesome_outlined, size: AppIconSize.md, color: c.onHero),
                ),
                AppSpace.gapSm,
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                    Row(children: [
                      Expanded(child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700))),
                      AppSpace.gapXs,
                      Text(total > 0 ? t('${appNumber(ready)} من ${appNumber(total)}', '${appNumber(ready)} of ${appNumber(total)}') : appPercent(percent),
                          style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
                    ]),
                    const SizedBox(height: AppSpace.xs - AppSpace.hair),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: LinearProgressIndicator(value: percent / 100, minHeight: AppSpace.xs, color: c.onHero, backgroundColor: c.heroGlass),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The sources above the list: every one appends to the end of the one list.
class CreateSourceBar extends StatelessWidget {
  const CreateSourceBar({super.key, this.onWrite, this.onGenerate, this.onForms, this.onExcel, this.bubble = false});

  /// Null = not offered here (no course, or its switch is off).
  final VoidCallback? onWrite, onGenerate, onForms, onExcel;
  final bool bubble;

  @override
  Widget build(BuildContext context) {
    if (onWrite == null && onGenerate == null && onForms == null && onExcel == null) return const SizedBox.shrink();
    return QuestionWayCards(
      keyOf: (w) => 'create.source.${w == CreateQuestionWay.automatic ? 'generate' : w.name}',
      bubble: bubble,
      onManual: onWrite,
      onGenerate: onGenerate,
      onForms: onForms,
      onExcel: onExcel,
    );
  }
}

/// "Questions (12)" and what they add up to.
class QuestionListHead extends StatelessWidget {
  const QuestionListHead({super.key, required this.count, required this.total});
  final int count;
  final String total;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: Semantics(
              header: true,
              child: Text(t('الأسئلة (${appNumber(count)})', 'Questions (${appNumber(count)})'), style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700))),
        ),
        Text(t('المجموع ${appDigits(total)}', 'Total ${appDigits(total)}'), style: AppType.meta(context)),
      ]);
}

/// The tone of a question type's tag.
KitTone questionTypeTone(BuildContext context, String type) {
  final kit = context.colors.kit;
  return switch (type) {
    'true_false' => kit.primaryTone,
    'essay' || 'short_answer' => kit.warmTone,
    'fill_blank' || 'matching' => kit.accent(AppAccent.sun),
    _ => AppAreaScope.of(context).tone,
  };
}

/// One question of the list, closed: its number, its text, its type, its marks and where it came from; edit, and a menu
/// that moves and removes it.
class QuestionRowCard extends StatelessWidget {
  const QuestionRowCard({
    super.key,
    required this.number,
    required this.prompt,
    required this.type,
    required this.origin,
    this.marks,
    this.onEdit,
    this.onUp,
    this.onDown,
    this.onRemove,
    this.editKey,
  });
  final int number;
  final String prompt, type;
  final String? marks;
  final QuestionOrigin origin;
  final VoidCallback? onEdit, onUp, onDown, onRemove;
  final Key? editKey;

  static const double _number = 30;

  /// The two round buttons stand close, each in a narrow slot.
  static const double _slot = TeaRound.disc + AppSpace.xs;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final moves = [
      if (onUp != null) (onUp!, Icons.arrow_upward_rounded, t('تحريك لأعلى', 'Move up')),
      if (onDown != null) (onDown!, Icons.arrow_downward_rounded, t('تحريك لأسفل', 'Move down')),
      if (onRemove != null) (onRemove!, Icons.delete_outline_rounded, t('حذف من الاختبار', 'Remove from the exam')),
    ];
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.md, AppSpace.sm, AppSpace.xs, AppSpace.sm),
      decoration: BoxDecoration(color: c.cardBg, borderRadius: BorderRadius.circular(AppRadius.tile), border: Border.all(color: c.kit.line, width: AppBorder.strong)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: _number,
          height: _number,
          alignment: Alignment.center,
          margin: const EdgeInsets.only(top: AppSpace.xxs),
          decoration: BoxDecoration(color: set.tint, borderRadius: BorderRadius.circular(AppRadius.chip)),
          child: Text(appNumber(number), style: AppType.meta(context).copyWith(color: set.ink, fontWeight: FontWeight.w700, height: 1.2)),
        ),
        AppSpace.gapSm,
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpace.xxs),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(prompt.trim().isEmpty ? t('سؤال بلا نص', 'A question with no text') : prompt.trim(),
                  maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: AppSpace.xxs),
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                TeaTag(quickTypeLabel(type), tone: questionTypeTone(context, type)),
                if (marks != null) TeaTag(appDigits(marks!)),
                Text(questionOriginLabel(origin), style: AppType.meta(context)),
              ]),
            ]),
          ),
        ),
        if (onEdit != null) SizedBox(width: _slot, child: TeaRound(key: editKey, icon: Icons.edit_outlined, tooltip: t('تعديل', 'Edit'), onTap: onEdit)),
        if (moves.isNotEmpty)
          SizedBox(
            width: _slot,
            child: PopupMenuButton<int>(
              tooltip: t('تحريك أو حذف', 'Move or remove'),
              padding: EdgeInsets.zero,
              icon: TeaRound.face(context, Icons.drag_indicator_rounded),
              onSelected: (i) => moves[i].$1(),
              itemBuilder: (_) => [
                for (var i = 0; i < moves.length; i++)
                  PopupMenuItem<int>(
                      value: i,
                      child: Row(children: [Icon(moves[i].$2, size: AppIconSize.sm, color: c.textMedium), AppSpace.gapSm, Flexible(child: Text(moves[i].$3, style: AppType.row(context)))])),
              ],
            ),
          ),
      ]),
    );
  }
}

/// Above the list when the questions come from more than one source: how many from each.
class QuestionSourcesSummary extends StatelessWidget {
  const QuestionSourcesSummary({super.key, required this.counts});
  final Map<QuestionOrigin, int> counts;

  @override
  Widget build(BuildContext context) {
    final used = [for (final o in QuestionOrigin.values) if ((counts[o] ?? 0) > 0) o];
    if (used.length < 2) return const SizedBox.shrink();
    return Wrap(key: const ValueKey('create.sources.summary'), spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
      Text(t('مصادر الأسئلة:', 'Sources:'), style: AppType.meta(context)),
      for (final o in used) AppBadgePill('${questionOriginLabel(o)} · ${counts[o]}', color: context.colors.textMedium),
    ]);
  }
}

/// A small tag naming where a question came from.
class QuestionOriginTag extends StatelessWidget {
  const QuestionOriginTag({super.key, required this.origin});
  final QuestionOrigin origin;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = switch (origin) {
      QuestionOrigin.manual => c.textMedium,
      QuestionOrigin.generated => c.primary,
      QuestionOrigin.forms || QuestionOrigin.excel => c.success,
      QuestionOrigin.editor => c.textMedium,
    };
    return AppBadgePill(questionOriginLabel(origin), color: tone);
  }
}

/// Move up / move down, the same pair on every row. Null = at that end.
class _MoveButtons extends StatelessWidget {
  const _MoveButtons({required this.onUp, required this.onDown});
  final VoidCallback? onUp, onDown;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        AppIconButton(icon: Icons.arrow_upward_rounded, tooltip: t('تحريك لأعلى', 'Move up'), onPressed: onUp),
        AppIconButton(icon: Icons.arrow_downward_rounded, tooltip: t('تحريك لأسفل', 'Move down'), onPressed: onDown),
      ]);
}

/// Above a written question: where it came from, and moving it in the list.
class CreateEntryStrip extends StatelessWidget {
  const CreateEntryStrip({super.key, required this.origin, required this.onUp, required this.onDown, this.onDone});
  final QuestionOrigin origin;
  final VoidCallback? onUp, onDown;

  /// Closes the editor to its row.
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: QuestionOriginTag(origin: origin))),
        if (onDone != null) AppButton.ghost(label: t('تم', 'Done'), size: AppButtonSize.sm, icon: Icons.check_rounded, onPressed: onDone),
        _MoveButtons(onUp: onUp, onDown: onDown),
      ]);
}

/// A question held on the server (an import): its number, type, source, text and marks; moved and removed here, edited
/// in the full editor.
class HeldQuestionCard extends StatelessWidget {
  const HeldQuestionCard({super.key, required this.number, required this.question, required this.onRemove, this.onUp, this.onDown, this.onEdit, this.marks});
  final int number;
  final HeldQuestion question;
  final VoidCallback? onUp, onDown, onRemove, onEdit;

  /// "2 marks", said by the caller (plural rules live with the wizard's texts).
  final String? marks;

  @override
  Widget build(BuildContext context) => QuestionRowCard(
        number: number,
        prompt: question.prompt,
        type: question.type,
        origin: question.origin,
        marks: marks,
        onUp: onUp,
        onDown: onDown,
        onRemove: onRemove,
        onEdit: onEdit,
        editKey: ValueKey('create.held.${question.placementId}.edit'),
      );
}

/// The ready exam paper: a choice of its own, since the file prints as it is and cannot sit beside questions in the app.
/// [usingFile] = chosen now (then the way back is offered).
class CreatePaperFileChoice extends StatelessWidget {
  const CreatePaperFileChoice({super.key, required this.usingFile, required this.onTap, this.questionsKept = 0});
  final bool usingFile;
  final VoidCallback? onTap;

  /// Questions written here, kept for the way back.
  final int questionsKept;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (usingFile) {
      // the way back sits under the banner: its own action slot is too narrow for the label on a phone
      return Column(key: const ValueKey('create.paper_file.on'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppBanner(
        icon: Icons.description_outlined,
        text: questionsKept > 0
            ? t('الامتحان ملف جاهز يُطبع كما هو، فلا تُضاف إليه أسئلة. أسئلتك المكتوبة محفوظة إن رجعت إليها.',
                'The exam is a ready file printed as it is, so no questions are added to it. Your written questions are kept if you go back.')
            : t('الامتحان ملف جاهز يُطبع كما هو، فلا تُضاف إليه أسئلة من التطبيق.', 'The exam is a ready file printed as it is, so questions in the app are not added to it.'),
        ),
        if (onTap != null)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton.ghost(key: const ValueKey('create.paper_file.back'), size: AppButtonSize.sm, icon: Icons.quiz_outlined, label: t('ارجع إلى أسئلة التطبيق', 'Back to questions in the app'), onPressed: onTap),
          ),
      ]);
    }
    return Material(
      key: const ValueKey('create.paper_file'),
      color: c.cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card), side: BorderSide(color: c.divider)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.primary),
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Row(children: [
              Icon(Icons.upload_file_rounded, color: onTap == null ? c.textLight : c.textMedium),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t('أو استخدم ملف امتحان جاهزًا بدلًا من ذلك', 'Or use a ready exam paper instead'), style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
                  const SizedBox(height: AppSpace.xxs),
                  Text(t('PDF أو Word أو صورة تُطبع كما هي. لا تُجمع مع أسئلة التطبيق', 'A PDF, Word file or photo printed as it is. It is not combined with questions in the app'),
                      style: AppType.meta(context)),
                ]),
              ),
              const SizedBox(width: AppSpace.xs),
              Icon(Icons.chevron_right_rounded, color: c.textLight),
            ]),
          ),
        ),
      ),
    );
  }
}
