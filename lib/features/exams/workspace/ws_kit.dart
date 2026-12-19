// The exam workspace's kit (exams redesign P0, DESIGN.md §2 / §6, pictures in D:/platform/EXAMS_REDESIGN/png/).
// Plain-value widgets only: no provider, no call, so every package and the layout harness can pump them.
//
//   examStageTone(context, stage)   THE colour map (pill, glyph, stepper): draft grey · scheduled sky · live red · paused sun ·
//                                   grading sun · results mint · finished petrol tint · paper orange
//   ExamStatePill(stage:)           the dot + word pill
//   ExamStepper(steps:)             the five fixed steps over the roadmap's node model (`AppRoadmapNode` +
//                                   `appRoadmapNodeLabel` for screen readers); a compact rail on every width:
//                                   petrol ✓ done, orange current, paper numbers ahead, the fact in the small line
//   ExamNowCard(variant:, title:, line:, primaryLabel:, onPrimary:, primaryGuard:, secondary…, extra:, child:)
//                                   the one sentence + one orange button; variants tint (orange wash) · petrol ·
//                                   live (the deep control bar; [child] = clock, counts, controls)
//   ExamWsHeader(title:, stage:, chips:, stateButton:, onSettings:, menu:, onBack:)
//                                   title, pill, course chips, [state button] [الإعدادات] [⋯ 5 items]; on a phone the
//                                   app-bar row back · title · [export / print icon] · gear · ⋯ (the other state
//                                   buttons move into ⋯)
//   ExamKpiRow(items:)              3-up even on a phone (4 → 2 × 2 on a phone)
//   AnswerPair(answer:, model:, tone:)   the student's answer next to the model answer (right / wrong / partial /
//                                   unanswered tones, the key in a petrol outline); a phone stacks them under the
//                                   toggle إجابته / النموذج / معًا
//
// Tests: test/ui/exam_ws_kit_layout_test.dart (320 × 640 and 1400 × 900, ar / en, text × 1.3).
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

/// Below this width the kit lays out for a phone.
const double kWsPhoneBelow = 600;

// ─────────────────────────────── colours ───────────────────────────────

/// The one colour map of the stages (DESIGN §6).
KitTone examStageTone(BuildContext context, ExamStage s) {
  final c = context.colors;
  final kit = c.kit;
  return switch (s) {
    ExamStage.draft => KitTone(c.textMedium, kit.track, c.textMedium),
    ExamStage.scheduled => kit.accent(AppAccent.sky),
    ExamStage.live => kit.live,
    ExamStage.paused || ExamStage.grading => kit.accent(AppAccent.sun),
    ExamStage.results => kit.ok,
    ExamStage.finished => kit.primaryTone,
    ExamStage.printing || ExamStage.sat => kit.warmTone,
  };
}

/// The icon of an action (buttons, ⋯ items).
IconData wsActionIcon(WsAction a) => switch (a) {
      WsAction.addQuestions => Icons.add_rounded,
      WsAction.publish => Icons.send_rounded,
      WsAction.preparePrint || WsAction.print || WsAction.printPaper => Icons.print_outlined,
      WsAction.preview => Icons.visibility_outlined,
      WsAction.copyLink => Icons.link_rounded,
      WsAction.scanPapers => Icons.photo_camera_outlined,
      WsAction.reviewAnswers => Icons.rate_review_outlined,
      WsAction.resume => Icons.play_arrow_rounded,
      WsAction.publishResults => Icons.campaign_outlined,
      WsAction.sendKey => Icons.key_rounded,
      WsAction.reopen => Icons.replay_rounded,
      WsAction.export => Icons.download_rounded,
      WsAction.duplicate => Icons.content_copy_rounded,
      WsAction.end => Icons.stop_circle_outlined,
      WsAction.archive => Icons.archive_outlined,
      WsAction.delete => Icons.delete_outline_rounded,
    };

// ─────────────────────────────── the pill ───────────────────────────────

class ExamStatePill extends StatelessWidget {
  const ExamStatePill({super.key, required this.stage, this.label});
  final ExamStage stage;

  /// Overrides the stage's word (e.g. «جارٍ الآن»).
  final String? label;

  @override
  Widget build(BuildContext context) {
    final tone = examStageTone(context, stage);
    final text = label ?? examStageLabel(stage);
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
        decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (stage == ExamStage.paused)
            Icon(Icons.pause_rounded, size: AppIconSize.sm, color: appInkOn(context, tone.ink, tone.tint))
          else
            Container(width: AppSpace.xs, height: AppSpace.xs, decoration: BoxDecoration(color: tone.color, shape: BoxShape.circle)),
          const SizedBox(width: AppSpace.xxs + AppSpace.hair),
          Flexible(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600, color: appInkOn(context, tone.ink, tone.tint))),
          ),
        ]),
      ),
    );
  }
}

// ─────────────────────────────── the stepper ───────────────────────────────

AppRoadmapState _roadmapState(WsStepState s) => switch (s) {
      WsStepState.done => AppRoadmapState.done,
      WsStepState.current => AppRoadmapState.current,
      WsStepState.todo => AppRoadmapState.todo,
    };

/// The five-step lifecycle under the title. [onTap] opens what a step stands for (optional).
class ExamStepper extends StatelessWidget {
  const ExamStepper({super.key, required this.steps, this.onTap});
  final List<WsStep> steps;
  final ValueChanged<int>? onTap;

  static const double _dot = AppIconSize.lg + AppSpace.xxs; // 28

  @override
  Widget build(BuildContext context) {
    if (steps.isEmpty) return const SizedBox.shrink();
    final nodes = [for (final s in steps) AppRoadmapNode(title: s.label, state: _roadmapState(s.state), caption: s.line)];
    final done = steps.where((s) => s.state == WsStepState.done).length;
    // a phone's fifth of the width breaks a date over three lines: there the card below says it (and a screen reader)
    final lines = MediaQuery.sizeOf(context).width >= kWsPhoneBelow;
    return Semantics(
      container: true,
      label: xwFill('xw_stepper_label', {'done': '$done', 'all': '${steps.length}'}),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < steps.length; i++)
          Expanded(
            child: Semantics(
              label: appRoadmapNodeLabel(nodes[i], i, steps.length, next: steps[i].state == WsStepState.current),
              button: onTap != null,
              excludeSemantics: true,
              child: InkWell(
                onTap: onTap == null ? null : () => onTap!(i),
                borderRadius: AppRadius.chipAll,
                child: _StepCell(
                  step: steps[i],
                  number: i + 1,
                  showLine: lines,
                  lineIn: i == 0 ? null : steps[i - 1].state == WsStepState.done,
                  lineOut: i == steps.length - 1 ? null : steps[i].state == WsStepState.done,
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

class _StepCell extends StatelessWidget {
  const _StepCell({required this.step, required this.number, required this.showLine, this.lineIn, this.lineOut});
  final WsStep step;
  final int number;
  final bool showLine;

  /// The half-lines either side of the dot: walked (petrol) / ahead (hairline); null = none (the ends).
  final bool? lineIn, lineOut;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final Color fill, border;
    Widget mark;
    switch (step.state) {
      case WsStepState.done:
        fill = c.primary;
        border = c.primary;
        mark = Icon(Icons.check_rounded, size: AppIconSize.sm, color: appInkOnFill(context, c.primary));
      case WsStepState.current:
        // the bright end of the orange button, with a wash of it around
        fill = kit.hotB;
        border = kit.hotB;
        mark = Text(appNumber(number), style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600, color: kit.hotFg));
      case WsStepState.todo:
        fill = c.cardBg;
        border = c.divider;
        mark = Text(appNumber(number), style: AppType.meta(context).copyWith(color: c.textMedium));
    }
    Widget line(bool? walked) => Expanded(
          child: walked == null
              ? const SizedBox.shrink()
              : Container(height: AppBorder.focus, color: walked ? c.primary : c.divider),
        );
    final current = step.state == WsStepState.current;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          height: ExamStepper._dot,
          child: Row(children: [
            line(lineIn),
            Container(
              width: ExamStepper._dot,
              height: ExamStepper._dot,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: fill, shape: BoxShape.circle, border: Border.all(color: border, width: AppBorder.strong), boxShadow: step.state == WsStepState.current ? [BoxShadow(color: kit.warmTone.tint, spreadRadius: AppSpace.xxs)] : null),
              child: mark,
            ),
            line(lineOut),
          ]),
        ),
        const SizedBox(height: AppSpace.xxs),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.hair),
          child: Text(step.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.meta(context).copyWith(
                fontWeight: step.state == WsStepState.todo ? FontWeight.w400 : FontWeight.w600,
                color: current ? appInkOn(context, kit.hot, c.background) : (step.state == WsStepState.todo ? c.textLight : c.textDark),
              )),
        ),
        if (showLine && (step.line ?? '').isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.hair),
            child: Text(step.line!,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppType.meta(context).copyWith(color: c.textMedium)),
          ),
      ]),
    );
  }
}

// ─────────────────────────────── the now card ───────────────────────────────

/// tint: the orange wash (draft, grading, results) · petrol: the brand fill (scheduled, paper) · live: the deep
/// control bar of a running exam.
enum ExamNowVariant { tint, petrol, live }

class ExamNowCard extends StatelessWidget {
  const ExamNowCard({
    super.key,
    this.variant = ExamNowVariant.tint,
    required this.title,
    this.line,
    this.icon,
    this.primaryLabel,
    this.primaryIcon,
    this.onPrimary,
    this.primaryGuard,
    this.secondaryLabel,
    this.secondaryIcon,
    this.onSecondary,
    this.secondaryGuard,
    this.extra,
    this.child,
    this.lead,
    this.busy = false,
  });

  final ExamNowVariant variant;

  /// The one sentence of where the exam stands.
  final String title;
  final String? line;
  final IconData? icon;

  final String? primaryLabel;
  final IconData? primaryIcon;
  final VoidCallback? onPrimary;

  /// A refused primary is drawn disabled with the guard's reason under the buttons.
  final Guard? primaryGuard;

  final String? secondaryLabel;
  final IconData? secondaryIcon;
  final VoidCallback? onSecondary;
  final Guard? secondaryGuard;

  /// Under the sentence (e.g. the «أبلِغ أولياء الأمور» switch, a countdown).
  final Widget? extra;

  /// The live bar's body (clock, counts, controls); drawn under the sentence.
  final Widget? child;

  /// Beside the sentence (the countdown); on a phone above it, centred. Takes the [icon]'s place.
  final Widget? lead;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final onFill = variant != ExamNowVariant.tint;
    final bg = switch (variant) {
      ExamNowVariant.tint => kit.warmTone.tint,
      ExamNowVariant.petrol => c.primary,
      ExamNowVariant.live => kit.ink,
    };
    final ink = onFill ? c.onHero : c.textDark;
    final muted = onFill ? c.onHeroMuted : c.textMedium;
    final pOk = primaryGuard?.allowed ?? true;
    final sOk = secondaryGuard?.allowed ?? true;
    final reasons = [
      if (primaryLabel != null && !pOk) primaryGuard!.reason,
      if (secondaryLabel != null && !sOk) secondaryGuard!.reason,
    ].where((r) => r.isNotEmpty).toList();

    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.cardWide)),
      child: LayoutBuilder(builder: (context, box) {
        final phone = box.maxWidth < kWsPhoneBelow;
        Widget? primary = primaryLabel == null
            ? null
            : AppButton.hot(
                key: const ValueKey('xw.now.primary'),
                label: primaryLabel!,
                icon: primaryIcon,
                busy: busy,
                expand: phone,
                onPressed: pOk ? onPrimary : null,
              );
        Widget? secondary = secondaryLabel == null
            ? null
            : onFill
                ? AppButton.onHero(
                    key: const ValueKey('xw.now.secondary'),
                    label: secondaryLabel!,
                    icon: secondaryIcon,
                    expand: phone,
                    onPressed: sOk ? onSecondary : null)
                : AppButton.tonal(
                    key: const ValueKey('xw.now.secondary'),
                    label: secondaryLabel!,
                    icon: secondaryIcon,
                    expand: phone,
                    onPressed: sOk ? onSecondary : null);
        final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(title, style: AppType.section(context).copyWith(color: ink)),
          if ((line ?? '').isNotEmpty) ...[
            const SizedBox(height: AppSpace.xxs),
            Text(line!, style: AppType.body(context).copyWith(color: muted)),
          ],
          if (extra != null) ...[const SizedBox(height: AppSpace.xs), extra!],
        ]);
        final head = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (lead != null && !phone) ...[lead!, const SizedBox(width: AppSpace.lg)]
          else if (icon != null) ...[
            Container(
              width: AppTouch.min,
              height: AppTouch.min,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: onFill ? c.heroGlass : c.cardBg, borderRadius: AppRadius.controlAll),
              child: Icon(icon, size: AppIconSize.md, color: onFill ? c.onHero : c.primary),
            ),
            const SizedBox(width: AppSpace.sm),
          ],
          Expanded(child: text),
        ]);
        final buttons = [?primary, ?secondary];
        final why = reasons.isEmpty
            ? null
            : Text(reasons.join(' · '), style: AppType.meta(context).copyWith(color: muted));
        if (phone) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            if (lead != null) ...[Center(child: lead!), const SizedBox(height: AppSpace.sm)],
            head,
            if (child != null) ...[const SizedBox(height: AppSpace.sm), child!],
            for (final b in buttons) ...[const SizedBox(height: AppSpace.sm), b],
            if (why != null) ...[const SizedBox(height: AppSpace.xs), why],
          ]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Expanded(child: head),
            if (buttons.isNotEmpty) ...[
              const SizedBox(width: AppSpace.md),
              // not a Flexible: beside an Expanded it keeps half the row and the button floats in the middle
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth / 2),
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: AppSpace.xs,
                  runSpacing: AppSpace.xs,
                  children: [?secondary, ?primary],
                ),
              ),
            ],
          ]),
          if (child != null) ...[const SizedBox(height: AppSpace.sm), child!],
          if (why != null) ...[const SizedBox(height: AppSpace.xs), Align(alignment: AlignmentDirectional.centerEnd, child: why)],
        ]);
      }),
    );
  }
}

// ─────────────────────────────── the header ───────────────────────────────

/// A chip under the title (course, how it is sat, duration, proctoring).
class ExamWsChip {
  const ExamWsChip(this.icon, this.label);
  final IconData icon;
  final String label;
}

/// One ⋯ item: enabled, or disabled with its reason. Refused only because the exam is still open, it stays tappable:
/// the tap offers to end the exam (`runWsAction`).
class ExamWsMenuItem {
  const ExamWsMenuItem(this.action, {this.guard});
  final WsAction action;
  final Guard? guard;
  bool get allowed => guard?.allowed ?? true;
  bool get enabled => allowed || endsFirst;
  bool get endsFirst => !allowed && guard!.fix == WsFix.endExam;
}

class ExamWsHeader extends StatelessWidget {
  const ExamWsHeader({
    super.key,
    required this.title,
    required this.stage,
    this.chips = const [],
    this.stateButton,
    this.onState,
    this.onSettings,
    this.menu = const [],
    this.onMenu,
    this.onBack,
  });

  final String title;
  final ExamStage stage;
  final List<ExamWsChip> chips;

  /// `examStateButton(stage)`; null = none.
  final WsAction? stateButton;
  final VoidCallback? onState;
  final VoidCallback? onSettings;

  /// `examMenu(facts)` with their guards.
  final List<ExamWsMenuItem> menu;
  final ValueChanged<WsAction>? onMenu;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LayoutBuilder(builder: (context, box) {
      final phone = box.maxWidth < kWsPhoneBelow;
      final iconState = stateButton != null && examStateButtonIsIcon(stateButton);
      final items = [
        // on a phone a state button that is not an icon moves into ⋯
        if (phone && stateButton != null && !iconState && !menu.any((m) => m.action == stateButton)) ExamWsMenuItem(stateButton!),
        ...menu,
      ];
      final more = _MoreMenu(items: items, onSelected: onMenu);
      // T03 – T07: the page's name on a wide page; the app bar's line on a phone
      final titleText = Text(title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: (phone ? AppType.pageTitle(context) : AppType.display(context)).copyWith(color: c.textDark));
      final chipWrap = chips.isEmpty
          ? null
          : Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [for (final ch in chips) _Chip(chip: ch)]);
      if (phone) {
        return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            if (onBack != null) AppBackButton(onPressed: onBack),
            const SizedBox(width: AppSpace.xxs),
            Expanded(child: titleText),
            if (iconState)
              AppIconButton(icon: wsActionIcon(stateButton!), tooltip: wsActionLabel(stateButton!), onPressed: onState),
            if (onSettings != null) AppIconButton(icon: Icons.settings_outlined, tooltip: xw('xw_settings'), onPressed: onSettings),
            if (items.isNotEmpty) more,
          ]),
          const SizedBox(height: AppSpace.xs),
          ExamStatePill(stage: stage),
          if (chipWrap != null) ...[const SizedBox(height: AppSpace.xs), chipWrap],
        ]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (onBack != null) ...[AppBackButton(onPressed: onBack), const SizedBox(width: AppSpace.xs)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
              titleText,
              ExamStatePill(stage: stage),
            ]),
            if (chipWrap != null) ...[const SizedBox(height: AppSpace.sm), chipWrap],
          ]),
        ),
        const SizedBox(width: AppSpace.md),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (stateButton != null)
            AppButton.secondary(label: wsActionLabel(stateButton!), icon: wsActionIcon(stateButton!), onPressed: onState),
          if (onSettings != null) AppButton.secondary(label: xw('xw_settings'), icon: Icons.settings_outlined, onPressed: onSettings),
          if (items.isNotEmpty) more,
        ]),
      ]);
    });
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.chip});
  final ExamWsChip chip;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: c.divider, width: AppBorder.hairline),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(chip.icon, size: AppIconSize.sm, color: c.textMedium),
        const SizedBox(width: AppSpace.xxs),
        Flexible(
          child: Text(chip.label,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
        ),
      ]),
    );
  }
}

class _MoreMenu extends StatelessWidget {
  const _MoreMenu({required this.items, this.onSelected});
  final List<ExamWsMenuItem> items;
  final ValueChanged<WsAction>? onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PopupMenuButton<WsAction>(
      key: const ValueKey('xw.header.more'),
      tooltip: xw('xw_more'),
      position: PopupMenuPosition.under,
      padding: EdgeInsets.zero,
      // the same round plate as the buttons beside it (AppIconButton)
      icon: Container(
        width: AppDashSize.glyph,
        height: AppDashSize.glyph,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: c.cardBg, shape: BoxShape.circle, border: Border.all(color: c.kit.line, width: AppBorder.strong)),
        child: Icon(Icons.more_horiz_rounded, size: AppIconSize.md, color: c.textMedium),
      ),
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final m in items)
          PopupMenuItem<WsAction>(
            value: m.action,
            enabled: m.enabled,
            child: Row(children: [
              Icon(wsActionIcon(m.action),
                  size: AppIconSize.md, color: m.action == WsAction.delete ? c.danger : (m.enabled ? c.textMedium : c.textLight)),
              const SizedBox(width: AppSpace.sm),
              Flexible(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(wsActionLabel(m.action),
                      style: AppType.row(context).copyWith(color: m.action == WsAction.delete ? c.danger : null)),
                  if (!m.allowed && m.guard!.reason.isNotEmpty)
                    Text(m.endsFirst ? wsFixLabel(WsFix.endExam) : m.guard!.reason, style: AppType.meta(context).copyWith(color: c.textMedium)),
                ]),
              ),
            ]),
          ),
      ],
    );
  }
}

// ─────────────────────────────── KPIs ───────────────────────────────

class ExamKpi {
  const ExamKpi(this.label, this.value, {this.hint, this.tone});
  final String label;

  /// Already formatted (`appNumber`, a percentage, «١٤٫٢»).
  final String value;

  /// A small line under the label («من ٢٠»).
  final String? hint;

  /// The figure's ink (T06: green for what is done, orange for what waits); null = the text ink.
  final KitTone? tone;
}

/// Equal tiles in one row, even on a phone (DESIGN §T06 / F-18); four on a phone go 2 × 2.
class ExamKpiRow extends StatelessWidget {
  const ExamKpiRow({super.key, required this.items});
  final List<ExamKpi> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, box) {
      final phone = box.maxWidth < kWsPhoneBelow;
      final gap = phone ? AppSpace.xs : AppSpace.sm;
      final perRow = phone && items.length == 4 ? 2 : items.length;
      final rows = <List<ExamKpi>>[];
      for (var i = 0; i < items.length; i += perRow) {
        rows.add(items.sublist(i, (i + perRow).clamp(0, items.length)));
      }
      return Column(mainAxisSize: MainAxisSize.min, children: [
        for (var r = 0; r < rows.length; r++) ...[
          if (r > 0) SizedBox(height: gap),
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < rows[r].length; i++) ...[
                if (i > 0) SizedBox(width: gap),
                Expanded(child: _KpiTile(kpi: rows[r][i], phone: phone)),
              ],
            ]),
          ),
        ],
      ]);
    });
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({required this.kpi, required this.phone});
  final ExamKpi kpi;
  final bool phone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: '${kpi.label}: ${kpi.value}${kpi.hint == null ? '' : ' ${kpi.hint}'}',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.all(phone ? AppSpace.sm : AppSpace.md),
        decoration: BoxDecoration(
          color: c.cardBg,
          borderRadius: BorderRadius.circular(AppRadius.tile),
          border: Border.all(color: c.divider, width: AppBorder.hairline),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(kpi.value,
                maxLines: 1, style: (phone ? AppType.figure(context) : AppType.figureLarge(context)).copyWith(color: kpi.tone == null ? c.textDark : appInkOn(context, kpi.tone!.ink, c.cardBg))),
          ),
          const SizedBox(height: AppSpace.xxs),
          Text(kpi.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
          if ((kpi.hint ?? '').isNotEmpty)
            Text(kpi.hint!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textLight)),
        ]),
      ),
    );
  }
}

// ─────────────────────────────── the answer pair ───────────────────────────────

/// How the student's answer was marked.
enum AnswerTone { right, wrong, partial, unanswered, pending }

/// What a phone shows: إجابته / النموذج / معًا.
enum AnswerPairView { answer, model, both }

/// The student's answer next to the model answer (T08, T06's answer pane, S03).
class AnswerPair extends StatefulWidget {
  const AnswerPair({
    super.key,
    required this.answer,
    this.model,
    this.tone = AnswerTone.pending,
    this.answerTitle,
    this.modelTitle,
    this.toneWord,
    this.initialView = AnswerPairView.both,
    this.phoneToggle = true,
    this.answerOnly = false,
    this.textBuilder,
    this.view,
    this.answerBody,
    this.quiet = false,
  });

  /// No model box at all (S03 before the teacher sends the model answer).
  final bool answerOnly;

  /// Draws a box's text (the student's page writes powers as powers); null = plain text.
  final Widget Function(String text, TextStyle style)? textBuilder;

  /// A pending answer in a plain well, with no colour, icon or word: the grading pane already says what it waits for.
  final bool quiet;

  /// Drawn instead of the answer's plain text (T06: the grader's evidence highlighted in the student's words).
  final Widget? answerBody;

  /// The student's answer as text (choice answers with their option letter, «(ج) ٨»); '' = unanswered.
  final String answer;

  /// The model answer; null = none (the box says so).
  final String? model;
  final AnswerTone tone;

  /// Default «إجابة الطالب» / «الإجابة النموذجية» (S03 passes «إجابتك» / «الإجابة الصحيحة»).
  final String? answerTitle, modelTitle;

  /// After the title («جزئية»); null = the tone's own word for partial / unanswered only.
  final String? toneWord;
  final AnswerPairView initialView;

  /// On a phone, the three-way toggle above the boxes.
  final bool phoneToggle;

  /// On a phone, what the page's own toggle shows (T08 has one for the whole paper); null = this pair's.
  final AnswerPairView? view;

  @override
  State<AnswerPair> createState() => _AnswerPairState();
}

class _AnswerPairState extends State<AnswerPair> {
  late AnswerPairView _view = widget.initialView;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final phone = box.maxWidth < kWsPhoneBelow;
      final answer = _Box.answer(widget);
      if (widget.answerOnly) return answer;
      final model = _Box.model(widget);
      if (!phone) {
        return IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: answer),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: model),
          ]),
        );
      }
      final view = widget.view ?? (widget.phoneToggle ? _view : AnswerPairView.both);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (widget.phoneToggle && widget.view == null) ...[
          AppTabs(
            expand: true,
            items: [AppTabItem(xw('xw_pair_answer')), AppTabItem(xw('xw_pair_model')), AppTabItem(xw('xw_pair_both'))],
            index: AnswerPairView.values.indexOf(_view),
            onChanged: (i) => setState(() => _view = AnswerPairView.values[i]),
          ),
          const SizedBox(height: AppSpace.xs),
        ],
        if (view != AnswerPairView.model) answer,
        if (view == AnswerPairView.both) const SizedBox(height: AppSpace.xs),
        if (view != AnswerPairView.answer) model,
      ]);
    });
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.isModel, required this.w});
  factory _Box.answer(AnswerPair w) => _Box(isModel: false, w: w);
  factory _Box.model(AnswerPair w) => _Box(isModel: true, w: w);

  final bool isModel;
  final AnswerPair w;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final KitTone tone = isModel
        ? kit.primaryTone
        : switch (w.tone) {
            AnswerTone.right => kit.ok,
            AnswerTone.wrong => kit.live,
            AnswerTone.partial => kit.warn,
            AnswerTone.unanswered => KitTone(c.textMedium, kit.track, c.textMedium),
            AnswerTone.pending => w.quiet ? KitTone(c.textMedium, kit.well, c.textMedium) : kit.accent(AppAccent.sky),
          };
    final bg = isModel ? c.cardBg : tone.tint;
    final plain = !isModel && w.quiet && w.tone == AnswerTone.pending;
    final icon = isModel
        ? Icons.key_rounded
        : switch (w.tone) {
            AnswerTone.right => Icons.check_rounded,
            AnswerTone.wrong => Icons.close_rounded,
            AnswerTone.partial => Icons.warning_amber_rounded,
            AnswerTone.unanswered => Icons.remove_rounded,
            AnswerTone.pending => Icons.hourglass_empty_rounded,
          };
    final word = isModel || plain
        ? null
        : w.toneWord ??
            switch (w.tone) {
              AnswerTone.partial => xw('xw_pair_partial'),
              AnswerTone.unanswered => xw('xw_pair_unanswered'),
              AnswerTone.pending => xw('xw_pair_pending'),
              _ => null,
            };
    final title = isModel ? (w.modelTitle ?? xw('xw_pair_model_title')) : (w.answerTitle ?? xw('xw_pair_answer_title'));
    final body = isModel ? (w.model ?? '') : w.answer;
    final empty = body.trim().isEmpty;
    final titleInk = appInkOn(context, tone.ink, bg);
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: isModel ? Border.all(color: c.primary, width: AppBorder.strong) : null,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          if (!plain) ...[Icon(icon, size: AppIconSize.sm, color: titleInk), const SizedBox(width: AppSpace.xxs)],
          Flexible(
            child: Text(word == null ? title : '$title · $word',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600, color: titleInk)),
          ),
        ]),
        const SizedBox(height: AppSpace.xxs),
        if (!isModel && !empty && w.answerBody != null)
          w.answerBody!
        else if (!empty && w.textBuilder != null)
          w.textBuilder!(body, AppType.body(context).copyWith(color: c.textDark))
        else
          Text(empty ? xw(isModel ? 'xw_pair_no_model' : 'xw_pair_no_answer') : body,
              style: AppType.body(context).copyWith(color: empty ? c.textMedium : c.textDark)),
      ]),
    );
  }
}
