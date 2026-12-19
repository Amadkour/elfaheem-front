// The Questions tab's pieces (exams redesign P3, png/t03*). Plain values only: the layout harness pumps them.
//
//   WsAddBar            سؤال جديد · من بنك الأسئلة · اقترح أسئلة بالذكاء الاصطناعي · استيراد
//   WsQuestionCard      number, type, marks, the question, then its choices / the model answer in a petrol outline / the
//                       sun note «لا توجد إجابة نموذجية» with «أضفها» (the card is outlined in the warm colour)
//   WsSendChecklist     the side card «قبل الإرسال»
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show PlacedQuestion, questionTypeLabel;
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart' show teaDigits;
import 'package:flutter_education_app/features/exams/workspace/frame/ws_layout.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/questions/questions_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

class WsAddBar extends StatelessWidget {
  const WsAddBar({super.key, required this.onNew, required this.onBank, this.onGenerate, required this.onImport});
  final VoidCallback onNew, onBank, onImport;

  /// Null: switched off, or the exam has no course to read from.
  final VoidCallback? onGenerate;

  @override
  Widget build(BuildContext context) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        AppButton.tonal(key: const ValueKey('xw.q.new'), label: xw('xw_q_new'), icon: Icons.add_rounded, size: AppButtonSize.sm, onPressed: onNew),
        AppButton.secondary(key: const ValueKey('xw.q.bank'), label: xw('xw_q_bank'), icon: Icons.menu_book_outlined, size: AppButtonSize.sm, onPressed: onBank),
        if (onGenerate != null)
          AppButton.secondary(key: const ValueKey('xw.q.ai'), label: xw('xw_q_ai'), icon: Icons.auto_awesome_outlined, size: AppButtonSize.sm, onPressed: onGenerate),
        AppButton.secondary(key: const ValueKey('xw.q.import'), label: xw('xw_q_import'), icon: Icons.file_upload_outlined, size: AppButtonSize.sm, onPressed: onImport),
      ]);
}

KitTone _typeTone(BuildContext context, String type) {
  final kit = context.colors.kit;
  return switch (type) {
    'essay' || 'file_upload' => kit.warmTone,
    'short_answer' || 'fill_blank' || 'numeric' => kit.accent(AppAccent.sky),
    _ => kit.primaryTone,
  };
}

enum WsQuestionMenu { edit, up, down, remove }

class WsQuestionCard extends StatelessWidget {
  const WsQuestionCard({super.key, required this.number, required this.question, this.onEdit, this.onMenu, this.first = false, this.last = false});
  final int number;
  final PlacedQuestion question;

  /// Opens the question's editor; null = read-only (a sent exam).
  final VoidCallback? onEdit;
  final ValueChanged<WsQuestionMenu>? onMenu;

  /// Nothing above / below it in its section.
  final bool first, last;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = _typeTone(context, question.type);
    final answer = wsModelAnswer(question);
    final warm = c.kit.warmTone;
    final card = Container(
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.cardWide),
        border: Border.all(color: answer.missing ? Color.lerp(warm.tint, warm.color, 0.5)! : c.divider, width: answer.missing ? AppBorder.focus : AppBorder.hairline),
      ),
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Container(
            constraints: const BoxConstraints(minWidth: AppSpace.xl, minHeight: AppSpace.xl),
            alignment: Alignment.center,
            width: AppSpace.xl + AppSpace.xxs,
            decoration: BoxDecoration(color: c.kit.primaryTone.tint, borderRadius: AppRadius.chipAll),
            child: Text(appNumber(number), style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: appInkOn(context, c.kit.primaryTone.ink, c.kit.primaryTone.tint))),
          ),
          AppSpace.gapXs,
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
              decoration: BoxDecoration(color: tone.tint, borderRadius: AppRadius.chipAll),
              child: Text(questionTypeLabel(question.type),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600, color: appInkOn(context, tone.ink, tone.tint))),
              ),
            ),
          ),
          AppSpace.gapXs,
          Text(wsPoints(question.points), style: AppType.meta(context).copyWith(color: c.textMedium)),
          if (onMenu != null) _menu(context),
        ]),
        AppSpace.gapXs,
        Text(teaDigits(question.prompt), style: AppType.bodyStrong(context)),
        AppSpace.gapSm,
        if (answer.choices.isNotEmpty) ...[
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [for (final ch in answer.choices) _Choice(choice: ch)]),
          if (answer.missing) AppSpace.gapSm,
        ] else if (!answer.missing)
          _ModelAnswer(text: answer.text),
        if (answer.missing) WsNote(text: xw('xw_q_no_answer'), action: onEdit == null ? null : xw('xw_q_add_answer'), onAction: onEdit),
      ]),
    );
    if (onEdit == null) return card;
    return Semantics(
      button: true,
      label: xw('xw_q_edit'),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(onTap: onEdit, borderRadius: BorderRadius.circular(AppRadius.cardWide), child: card),
      ),
    );
  }

  Widget _menu(BuildContext context) => PopupMenuButton<WsQuestionMenu>(
        tooltip: xw('xw_more'),
        position: PopupMenuPosition.under,
        icon: Icon(Icons.more_horiz_rounded, color: context.colors.textMedium),
        onSelected: onMenu,
        itemBuilder: (_) => [
          PopupMenuItem(value: WsQuestionMenu.edit, child: Text(xw('xw_q_edit'))),
          if (!first) PopupMenuItem(value: WsQuestionMenu.up, child: Text(xw('xw_q_up'))),
          if (!last) PopupMenuItem(value: WsQuestionMenu.down, child: Text(xw('xw_q_down'))),
          PopupMenuItem(value: WsQuestionMenu.remove, child: Text(xw('xw_q_remove'), style: TextStyle(color: context.colors.danger))),
        ],
      );
}

class _Choice extends StatelessWidget {
  const _Choice({required this.choice});
  final WsChoice choice;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ok = c.kit.ok;
    final ink = choice.right ? appInkOn(context, ok.ink, ok.tint) : c.textMedium;
    return Semantics(
      label: choice.right ? xwFill('xw_q_right_choice', {'text': choice.text}) : choice.text,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
        decoration: BoxDecoration(
          color: choice.right ? ok.tint : c.cardBg,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: choice.right ? ok.tint : c.divider, width: AppBorder.hairline),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (choice.right) ...[Icon(Icons.check_rounded, size: AppIconSize.xs, color: ink), const SizedBox(width: AppSpace.xxs)],
          Flexible(child: Text(teaDigits(choice.text), style: AppType.meta(context).copyWith(color: ink, fontWeight: choice.right ? FontWeight.w600 : null))),
        ]),
      ),
    );
  }
}

class _ModelAnswer extends StatelessWidget {
  const _ModelAnswer({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = appInkOn(context, c.primary, c.cardBg);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm),
      decoration: BoxDecoration(borderRadius: AppRadius.controlAll, border: Border.all(color: c.primary, width: AppBorder.strong)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Icon(Icons.key_rounded, size: AppIconSize.xs, color: ink),
          const SizedBox(width: AppSpace.xxs),
          Expanded(child: Text(xw('xw_q_model_answer'), style: AppType.meta(context).copyWith(color: ink, fontWeight: FontWeight.w600))),
        ]),
        const SizedBox(height: AppSpace.xxs),
        Text(teaDigits(text), maxLines: 6, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.textDark)),
      ]),
    );
  }
}

class WsSendChecklist extends StatelessWidget {
  const WsSendChecklist({super.key, required this.checks, this.onSettings, this.onFullEditor, this.onDesign});
  final List<WsCheck> checks;
  final VoidCallback? onSettings, onFullEditor;

  /// The paper designer (paper exams).
  final VoidCallback? onDesign;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    return WsSideCard(
      title: xw('xw_check_title'),
      rows: [
        for (final k in checks)
          WsFact(
            key: ValueKey('xw.check.${k.kind.name}'),
            label: k.label,
            value: k.value,
            warn: k.state == WsCheckState.warn,
            icon: switch (k.state) {
              WsCheckState.ok => Icons.check_rounded,
              WsCheckState.warn => Icons.warning_amber_rounded,
              WsCheckState.info => k.kind == WsCheckKind.time ? Icons.calendar_today_outlined : (k.kind == WsCheckKind.results ? Icons.visibility_outlined : Icons.groups_2_outlined),
            },
            tone: switch (k.state) { WsCheckState.ok => kit.ok, WsCheckState.warn => kit.accent(AppAccent.sun), WsCheckState.info => null },
          ),
      ],
      footer: Wrap(spacing: AppSpace.md, runSpacing: AppSpace.xxs, children: [
        if (onSettings != null) AppButton.link(key: const ValueKey('xw.check.settings'), label: xw('xw_check_settings'), onPressed: onSettings),
        if (onFullEditor != null) AppButton.link(key: const ValueKey('xw.check.editor'), label: xw('xw_q_full_editor'), onPressed: onFullEditor),
        if (onDesign != null) AppButton.link(key: const ValueKey('xw.check.design'), label: xw('xw_q_design'), onPressed: onDesign),
      ]),
    );
  }
}
