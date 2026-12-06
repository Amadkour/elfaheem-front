// The student's assistant, drawn the way the design draws it (Stu1Comm assistant, `.c1-*`): the question as a dark
// bubble, the answer on a white card beside the assistant's face with its step chips on top, `[n]` markers as small
// violet chips inside the text, the sources and page buttons below, then "Helpful?" with two square thumbs; and the
// question box as one violet-edged pill with the chats button inside its start and the send disc inside its end.
// Presentational: plain values and callbacks, run under the layout harness (rag_chat_screen.dart owns the calls).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/rag/chat/bot_face.dart';
import 'package:flutter_education_app/features/rag/chat/rag_answer_extras.dart';
import 'package:flutter_education_app/features/rag/chat/rag_chat_parts.dart';
import 'package:flutter_education_app/features/rag/chat/rag_payload.dart';
import 'package:flutter_education_app/core/api_error_text.dart' show featureDisabledText;
import 'package:flutter_education_app/features/rag/chat/rag_action_open.dart';
import 'package:flutter_education_app/features/rag/rag_chat.dart';
import 'package:flutter_education_app/features/rag/rag_chat_screen.dart' show RagStalledNote;

/// The student's question: a dark bubble at the end (the design's `.c1-u`), at most 78 % of the width.
class RagStudentQuestion extends StatelessWidget {
  const RagStudentQuestion({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LayoutBuilder(builder: (context, box) {
      final max = box.maxWidth.isFinite ? box.maxWidth * .78 : double.infinity;
      return Align(
        alignment: AlignmentDirectional.centerEnd,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: max),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: c.kit.ink,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(AppRadius.card),
                topRight: Radius.circular(AppRadius.card),
                bottomLeft: Radius.circular(AppRadius.card),
                bottomRight: Radius.circular(AppSpace.xxs + AppSpace.hair),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
              child: Text(text, style: AppType.body(context).copyWith(color: c.onHero, height: 1.7)),
            ),
          ),
        ),
      );
    });
  }
}

/// One step chip over an answer: [ok] done (mint, a tick), [run] now (violet, a live dot), else plain.
class RagTrailChip extends StatelessWidget {
  const RagTrailChip({super.key, required this.label, this.ok = false, this.run = false});

  final String label;
  final bool ok, run;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final tone = ok ? kit.accent(AppAccent.mint) : (run ? kit.accent(AppAccent.grape) : null);
    final bg = tone?.tint ?? kit.well;
    final ink = tone?.ink ?? c.textMedium;
    return Container(
      constraints: const BoxConstraints(minHeight: AppSpace.lg + AppSpace.hair),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm - AppSpace.hair, vertical: AppSpace.xxs / 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (ok) ...[
          Icon(Icons.check_rounded, size: AppIconSize.xs, color: ink),
          const SizedBox(width: AppSpace.xxs + 1),
        ],
        if (run) ...[
          SizedBox.square(
            dimension: AppSpace.sm,
            child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: tone!.color)),
          ),
          const SizedBox(width: AppSpace.xxs + 1),
        ],
        Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: ink, fontWeight: FontWeight.w700))),
      ]),
    );
  }
}

/// What the assistant did, as chips: from the tool it called, the sources it searched and, while it works, its stage.
List<Widget> ragTrailChips(RagAnswer a) {
  final out = <Widget>[];
  final tool = a.tool;
  if (tool != null && !tool.refused) {
    final text = switch (ragToolKind(tool.name)) {
      RagToolKind.schedule => t('اطّلعتُ على جدولك', 'Checked your schedule'),
      RagToolKind.courses => t('اطّلعتُ على دوراتك', 'Checked your courses'),
      RagToolKind.progress => t('اطّلعتُ على تقدّمك', 'Checked your progress'),
      RagToolKind.subscriptions => t('اطّلعتُ على اشتراكاتك', 'Checked your subscriptions'),
      RagToolKind.other => t('اطّلعتُ على بياناتك', 'Checked your data'),
    };
    out.add(RagTrailChip(label: text, ok: true));
  }
  final searched = a.citations.isNotEmpty || (!a.done && ragStages.indexOf(a.stage ?? '') > 1);
  if (searched) out.add(RagTrailChip(label: t('بحثتُ في المصادر', 'Searched the sources'), ok: true));
  if (!a.done) {
    final label = switch (a.stage) {
      'plan' => t('أفهم سؤالك', 'Understanding your question'),
      'retrieve' => t('أبحث في المصادر', 'Searching the sources'),
      'verify' => t('أراجع الإجابة', 'Checking the answer'),
      _ => t('أكتب الإجابة', 'Writing the answer'),
    };
    out.add(RagTrailChip(label: label, run: true));
  }
  return out;
}

/// The answer's text: paragraphs, numbered and bullet lines, **bold** terms and `[n]` as violet chips; with [caret] a
/// steady violet bar at the end (the answer is still being written).
class RagStudentBody extends StatelessWidget {
  const RagStudentBody({super.key, required this.text, this.caret = false});

  final String text;
  final bool caret;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final grape = c.kit.accent(AppAccent.grape);
    final base = AppType.body(context).copyWith(color: c.textDark, height: 1.9);
    final blocks = answerBlocks(text);
    if (blocks.isEmpty) return Text(text, style: base);
    InlineSpan caretSpan() => WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: AppSpace.xxs),
            child: SizedBox(width: AppSpace.xs, height: AppSpace.md + AppSpace.hair, child: DecoratedBox(decoration: BoxDecoration(color: grape.color, borderRadius: BorderRadius.circular(AppSpace.hair)))),
          ),
        );
    TextSpan spans(List<AnswerRun> runs, {bool last = false}) => TextSpan(children: [
          for (final r in runs)
            if (r.cite != null)
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: AppSpace.xxs / 2),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs - AppSpace.hair, vertical: AppSpace.hair),
                  decoration: BoxDecoration(color: grape.tint, borderRadius: BorderRadius.circular(AppSpace.xs - AppSpace.hair)),
                  child: Text(appDigits('${r.cite}'), style: AppType.meta(context).copyWith(color: grape.ink, fontWeight: FontWeight.w700, height: 1.2)),
                ),
              )
            else
              TextSpan(text: appDigits(r.text), style: r.bold ? const TextStyle(fontWeight: FontWeight.w700) : null),
          if (last && caret) caretSpan(),
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (var i = 0; i < blocks.length; i++)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : AppSpace.xs + AppSpace.hair),
          child: blocks[i].kind == AnswerBlockKind.paragraph
              ? Text.rich(spans(blocks[i].runs, last: i == blocks.length - 1), style: base)
              : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: AppSpace.xs),
                    child: Text(blocks[i].kind == AnswerBlockKind.bullet ? '•' : '${appDigits('${blocks[i].number}')}.', style: base),
                  ),
                  Expanded(child: Text.rich(spans(blocks[i].runs, last: i == blocks.length - 1), style: base)),
                ]),
        ),
    ]);
  }
}

/// A source: its number as a violet chip and its label, on a pale well with a 1.5 px edge (the design's `.c1-src`).
class RagStudentSource extends StatelessWidget {
  const RagStudentSource({super.key, required this.citation, required this.onTap});

  final RagCitation citation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final grape = c.kit.accent(AppAccent.grape);
    return Semantics(
      button: true,
      label: '${t('المصدر ${citation.n}', 'Source ${citation.n}')}: ${citation.label}',
      excludeSemantics: true,
      child: Material(
        color: c.kit.well,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.chip + AppSpace.hair), side: BorderSide(color: c.kit.line, width: AppBorder.strong)),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.chip + AppSpace.hair),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.xs),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm - AppSpace.hair, vertical: AppSpace.xs),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs - AppSpace.hair, vertical: AppSpace.hair),
                  decoration: BoxDecoration(color: grape.tint, borderRadius: BorderRadius.circular(AppSpace.xs - AppSpace.hair)),
                  child: citation.isQa
                      ? Icon(Icons.question_answer_outlined, size: AppIconSize.xs, color: grape.ink)
                      : Text(appDigits('${citation.n}'), style: AppType.meta(context).copyWith(color: grape.ink, fontWeight: FontWeight.w700, height: 1.2)),
                ),
                const SizedBox(width: AppSpace.xs),
                Flexible(child: Text(citation.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A 34 px square button with a 1.5 px edge (the vote buttons, the design's `.c1-vote button`).
class RagVoteButton extends StatelessWidget {
  const RagVoteButton({super.key, required this.icon, required this.tooltip, required this.onTap, this.on = false});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final grape = c.kit.accent(AppAccent.grape);
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        excludeSemantics: true,
        child: SizedBox.square(
          dimension: AppSpace.xl + AppSpace.xs - AppSpace.hair * 2,
          child: Center(
            child: Material(
              color: on ? grape.tint : c.cardBg,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.chip), side: BorderSide(color: on ? grape.color : c.kit.line, width: AppBorder.strong)),
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(AppRadius.chip),
                child: SizedBox.square(dimension: AppSpace.xl + AppSpace.hair, child: Icon(icon, size: AppIconSize.sm, color: on ? grape.ink : c.textMedium)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A question and its answer in the design's look: the dark question bubble, then the assistant's face beside the
/// answer card (step chips, text, sources, page buttons, follow-ups, "Helpful?").
class RagStudentAnswer extends StatelessWidget {
  const RagStudentAnswer({
    super.key,
    required this.answer,
    this.onRate,
    this.onFollowUp,
    this.onNavigate,
    this.onCitationOpen,
    this.onDeepLink,
    this.onSupport,
    this.onAction,
    this.stalled = false,
    this.onRetry,
  });

  final RagAnswer answer;
  final void Function(bool helpful)? onRate;
  final ValueChanged<String>? onFollowUp;
  final VoidCallback? onNavigate;
  final ValueChanged<RagCitation>? onCitationOpen;
  final ValueChanged<RagCitation>? onDeepLink;
  final VoidCallback? onSupport;
  final ValueChanged<RagAction>? onAction;
  final bool stalled;
  final VoidCallback? onRetry;

  static const double face = 38;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        RagStudentQuestion(text: answer.question),
        const SizedBox(height: AppSpace.md),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const BotFace(size: face, glow: false),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: c.cardBg,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(AppSpace.xxs + AppSpace.hair),
                  topRight: Radius.circular(AppRadius.card),
                  bottomLeft: Radius.circular(AppRadius.card),
                  bottomRight: Radius.circular(AppRadius.card),
                ),
                boxShadow: AppShadow.card(context),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md + AppSpace.hair, vertical: AppSpace.md),
                child: RagAnswerArrival(done: answer.done, child: _content(context)),
              ),
            ),
          ),
        ]),
      ]),
    );
  }

  Widget _content(BuildContext context) {
    final c = context.colors;
    final gap = const SizedBox(height: AppSpace.sm + AppSpace.hair);
    if (!answer.done && stalled) return RagStalledNote(onRetry: onRetry);
    final trail = ragTrailChips(answer);
    Widget chips() => Wrap(spacing: AppSpace.xs - AppSpace.hair, runSpacing: AppSpace.xs - AppSpace.hair, children: trail);
    if (!answer.done) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        chips(),
        if (answer.provisional) ...[gap, RagStudentBody(text: answer.partial!.trim(), caret: true)],
      ]);
    }
    if (answer.state == 'failed') {
      if (answer.error == 'feature_disabled') {
        return AppBanner(icon: Icons.power_settings_new_rounded, color: c.warning, text: featureDisabledText(answer.app ? 'rag.app_assistant' : 'rag.assistant'));
      }
      return AppBanner(icon: Icons.error_outline_rounded, color: c.danger, text: t('تعذرت الإجابة — أعد السؤال', 'Could not answer — ask again'));
    }
    final nothing = answer.found == false && !answer.smallTalk;
    final actions = ragVisibleActions(answer.actions);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (trail.isNotEmpty && !answer.smallTalk) ...[chips(), gap],
      if (nothing)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(top: AppSpace.xxs / 2, end: AppSpace.xs),
            child: Icon(Icons.search_off_rounded, size: AppIconSize.md, color: appInk(context, c.warning)),
          ),
          Expanded(child: RagStudentBody(text: answer.answer)),
        ])
      else
        RagStudentBody(text: answer.answer),
      if (answer.mode == RagMode.retrieval && answer.chunks.isNotEmpty) ...[gap, RagChunkList(chunks: answer.chunks)],
      if (answer.mode == RagMode.tool && answer.tool != null && !answer.tool!.refused) ...[gap, RagToolCards(tool: answer.tool!)],
      if (answer.citations.isNotEmpty) ...[
        gap,
        RagStudentSources(citations: answer.citations, onNavigate: onNavigate, onOpen: onCitationOpen, onDeepLink: onDeepLink),
      ],
      if (actions.isNotEmpty) ...[
        gap,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final (i, a) in actions.indexed)
            i == 0
                ? RagGrapeButton(
                    key: ValueKey('rag_action_${a.pageId}'),
                    label: a.label(),
                    compact: true,
                    onTap: () => onAction != null ? onAction!(a) : openRagAction(a, beforeOpen: onNavigate),
                  )
                : AppButton.secondary(
                    key: ValueKey('rag_action_${a.pageId}'),
                    label: a.label(),
                    size: AppButtonSize.sm,
                    onPressed: () => onAction != null ? onAction!(a) : openRagAction(a, beforeOpen: onNavigate),
                  ),
        ]),
      ],
      if (onSupport != null) ...[
        const SizedBox(height: AppSpace.xs),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.secondary(label: t('تواصل مع الدعم', 'Contact support'), icon: Icons.support_agent_rounded, size: AppButtonSize.sm, onPressed: onSupport),
        ),
      ],
      if (answer.followUps.isNotEmpty && onFollowUp != null) ...[
        const SizedBox(height: AppSpace.xs),
        RagPromptList(prompts: answer.followUps, onPick: onFollowUp!, card: false),
      ],
      const SizedBox(height: AppSpace.xxs),
      _Vote(answer: answer, onRate: onRate),
    ]);
  }
}

/// The sources as pale chips (no title row); a tap opens the quote under them.
class RagStudentSources extends StatefulWidget {
  const RagStudentSources({super.key, required this.citations, this.onNavigate, this.onOpen, this.onDeepLink});

  final List<RagCitation> citations;
  final VoidCallback? onNavigate;
  final ValueChanged<RagCitation>? onOpen;
  final ValueChanged<RagCitation>? onDeepLink;

  @override
  State<RagStudentSources> createState() => _RagStudentSourcesState();
}

class _RagStudentSourcesState extends State<RagStudentSources> {
  int? _open;

  @override
  Widget build(BuildContext context) {
    final list = widget.citations;
    final open = _open != null && _open! < list.length ? list[_open!] : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (var i = 0; i < list.length; i++)
          RagStudentSource(
            key: ValueKey('rag.source.$i'),
            citation: list[i],
            onTap: () {
              final opening = _open != i;
              setState(() => _open = opening ? i : null);
              if (opening) widget.onOpen?.call(list[i]);
            },
          ),
      ]),
      if (open != null)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: RagQuotePanel(
            key: ValueKey('rag.quote.$_open'),
            citation: open,
            onFollow: () {
              widget.onDeepLink?.call(open);
              widget.onNavigate?.call();
            },
          ),
        ),
    ]);
  }
}

/// "Helpful?" with the two thumbs, and Copy at the far end.
class _Vote extends StatelessWidget {
  const _Vote({required this.answer, this.onRate});

  final RagAnswer answer;
  final void Function(bool helpful)? onRate;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: AppSpace.xxs, children: [
      if (onRate != null) ...[
        Text(t('هل أفادتك؟', 'Helpful?'), style: AppType.meta(context).copyWith(color: c.textMedium)),
        RagVoteButton(icon: answer.helpful == true ? Icons.thumb_up_alt_rounded : Icons.thumb_up_alt_outlined, tooltip: t('مفيدة', 'Helpful'), on: answer.helpful == true, onTap: () => onRate!(true)),
        RagVoteButton(icon: answer.helpful == false ? Icons.thumb_down_alt_rounded : Icons.thumb_down_alt_outlined, tooltip: t('غير مفيدة', 'Not helpful'), on: answer.helpful == false, onTap: () => onRate!(false)),
      ],
      RagVoteButton(
        icon: Icons.copy_rounded,
        tooltip: t('نسخ', 'Copy'),
        onTap: () {
          Clipboard.setData(ClipboardData(text: answerRuns(answer.answer).where((r) => r.cite == null).map((r) => r.text).join()));
          appToast(t('تم النسخ', 'Copied'));
        },
      ),
    ]);
  }
}

/// The question box: one white pill with a violet edge and a soft violet shadow, the chats button (a violet-tint
/// disc) inside its start, the field, and the send disc (violet gradient) inside its end; the caution line under it.
class RagStudentComposer extends StatelessWidget {
  const RagStudentComposer({super.key, required this.controller, required this.onSend, this.onChats, this.sending = false, this.side = AppSpace.md});

  final TextEditingController controller;
  final VoidCallback onSend;
  final VoidCallback? onChats;
  final bool sending;
  final double side;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final grape = c.kit.accent(AppAccent.grape);
    final hint = t('اسأل عن دوراتك أو أي درس…', 'Ask about your courses or any lesson…');
    final edge = Color.lerp(grape.tint, grape.color, .3)!;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(side, AppSpace.sm, side, AppSpace.sm),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: c.cardBg,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: edge, width: AppBorder.strong),
              boxShadow: [BoxShadow(color: grape.color.withValues(alpha: .25), blurRadius: AppSpace.lg, offset: const Offset(0, AppSpace.xs), spreadRadius: -AppSpace.xs)],
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.xs),
              child: EnterSubmits(
                onSubmit: onSend,
                child: Row(children: [
                  if (onChats != null) ...[
                    Tooltip(
                      message: t('محادثاتك', 'Your chats'),
                      child: Material(
                        color: grape.tint,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: onChats,
                          child: SizedBox.square(dimension: AppTouch.min, child: Icon(Icons.history_rounded, size: AppIconSize.md, color: grape.ink)),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpace.xs),
                  ],
                  Expanded(
                    child: Semantics(
                      container: true,
                      label: hint,
                      child: TextField(
                        controller: controller,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        style: AppType.body(context),
                        decoration: InputDecoration(
                          hintText: hint,
                          hintStyle: AppType.body(context).copyWith(color: c.textLight),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.sm),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.xs),
                  Semantics(
                    button: true,
                    label: t('إرسال', 'Send'),
                    excludeSemantics: true,
                    child: Material(
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      color: Colors.transparent,
                      child: Ink(
                        width: AppTouch.min,
                        height: AppTouch.min,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [grape.color, Color.lerp(grape.color, c.onHero, .25)!]),
                          boxShadow: [BoxShadow(color: grape.color.withValues(alpha: .5), blurRadius: AppSpace.md, offset: const Offset(0, AppSpace.xs), spreadRadius: -AppSpace.xs)],
                        ),
                        child: InkWell(
                          onTap: sending ? null : onSend,
                          child: Center(
                            child: sending
                                ? SizedBox.square(dimension: AppIconSize.md, child: CircularProgressIndicator(strokeWidth: AppBorder.focus, color: c.onHero))
                                : Icon(Icons.send_outlined, size: AppIconSize.md, color: c.onHero),
                          ),
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.xs - AppSpace.hair),
          Text(t('قد يخطئ المساعد، فتحقّق من المعلومات المهمة.', 'The assistant can make mistakes; check important information.'),
              textAlign: TextAlign.center, style: AppType.meta(context).copyWith(color: c.textLight)),
        ]),
      ),
    );
  }
}

/// The violet gradient pill of the student's assistant (the design's `.c1-aibtn`): "New chat" in the chats sheet.
class RagGrapeButton extends StatelessWidget {
  const RagGrapeButton({super.key, required this.label, required this.onTap, this.icon, this.compact = false});

  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  /// A 40 px pill (an answer's page button) instead of the 48 px one.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final grape = c.kit.accent(AppAccent.grape);
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: ShapeDecoration(
            shape: const StadiumBorder(),
            gradient: LinearGradient(begin: AlignmentDirectional.centerStart, end: AlignmentDirectional.centerEnd, colors: [grape.color, Color.lerp(grape.color, c.onHero, .25)!]),
            shadows: [BoxShadow(color: grape.color.withValues(alpha: .4), blurRadius: AppSpace.lg, offset: const Offset(0, AppSpace.sm), spreadRadius: -AppSpace.sm)],
          ),
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: compact ? AppSpace.xl + AppSpace.xs : AppTouch.min),
              child: Center(
                widthFactor: compact ? 1 : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (icon != null) ...[Icon(icon, size: AppIconSize.sm, color: c.onHero), const SizedBox(width: AppSpace.xs)],
                    Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.onHero))),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
