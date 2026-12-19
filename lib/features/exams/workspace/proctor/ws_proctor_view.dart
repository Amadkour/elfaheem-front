// The proctor report's body from plain values (exams redesign P4, T12): the head, three figures, the groups
// (decide → alerts → all) with their cards, and «عن هذا التقرير». The page (ws_proctor_page.dart) loads and acts.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_rounds.dart' show roundName;
import 'package:flutter_education_app/features/exams/proctor/proctor_report.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_report_parts.dart' show proctorStudentName;
import 'package:flutter_education_app/features/exams/proctor/proctor_settings.dart';
import 'package:flutter_education_app/features/exams/workspace/proctor/attempt_actions.dart';
import 'package:flutter_education_app/features/exams/workspace/proctor/ws_proctor_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_parts.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_student_sheet.dart' show GuardLine;
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

class WsProctorView extends StatelessWidget {
  const WsProctorView({
    super.key,
    required this.examTitle,
    this.stage,
    this.options,
    this.phoneAllowed = false,
    required this.items,
    this.error,
    this.names = const {},
    this.reports = const {},
    this.needReport,
    required this.group,
    required this.onGroup,
    this.rounds = const [1],
    this.currentRound = 1,
    this.round,
    this.onRound,
    this.guard = const Guard.ok(),
    this.readOnly = false,
    required this.onAction,
    required this.onOpen,
    this.onRetryLoad,
    this.onBack,
    this.onExport,
    this.onSettings,
    this.onWithdraw,
  });

  final String examTitle;
  final ExamStage? stage;

  /// The exam's proctoring settings; null while the exam is read.
  final ProctorOptions? options;
  final bool phoneAllowed;

  /// The attempts of the chosen round, riskiest first; null while loading.
  final List<ProctorAttemptItem>? items;
  final String? error;
  final Map<int, String> names;

  /// The timelines read so far, by attempt; [needReport] asks for one as its card is drawn.
  final Map<int, ProctorReport> reports;
  final ValueChanged<ProctorAttemptItem>? needReport;
  final ProctorGroup group;
  final ValueChanged<ProctorGroup> onGroup;
  final List<int> rounds;
  final int currentRound;

  /// Null = the current round, 0 = all of them.
  final int? round;
  final ValueChanged<int?>? onRound;
  final Guard guard;
  final bool readOnly;
  final Future<void> Function(ProctorAttemptItem i, AttemptAction a) onAction;
  final ValueChanged<ProctorAttemptItem> onOpen;
  final VoidCallback? onRetryLoad, onBack, onExport, onSettings, onWithdraw;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= kWsTwoColumns;
        final phone = box.maxWidth < kWsPhoneBelow;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          _head(context, phone),
          AppSpace.gapMd,
          if (items == null)
            error != null ? AppErrorState(message: error, onRetry: onRetryLoad) : const AppListSkeleton(items: 4, padding: EdgeInsets.zero)
          else ...[
            _figures(context),
            AppSpace.gapMd,
            if (wide)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: _list(context)),
                AppSpace.gapLg,
                SizedBox(width: kWsSideWidth, child: _about(context)),
              ])
            else ...[_list(context), AppSpace.gapMd, _about(context)],
          ],
        ]);
      });

  Widget _head(BuildContext context, bool phone) {
    final c = context.colors;
    final title = Text(xw('xw_p4_report'), style: (phone ? AppType.pageTitle(context) : AppType.display(context)).copyWith(color: c.textDark));
    final tags = [
      if (stage != null) ExamStatePill(stage: stage!),
      if (options != null)
        WsPill(proctorLevelLabel(options!.preset),
            tone: KitTone(c.textMedium, c.cardBg, c.textMedium), icon: Icons.verified_user_outlined, outlined: true),
    ];
    final rule = Text(xw('xw_p4_rep_line'), style: AppType.body(context).copyWith(color: c.textMedium));
    if (phone) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          if (onBack != null) ...[AppBackButton(onPressed: onBack), AppSpace.gapXs],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              title,
              if (examTitle.isNotEmpty)
                Text(examTitle,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
            ]),
          ),
          if (onExport != null) AppIconButton(icon: Icons.download_rounded, tooltip: xw('xw_act_export'), onPressed: onExport),
        ]),
        AppSpace.gapSm,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: tags),
        AppSpace.gapXs,
        rule,
      ]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (onBack != null) ...[AppBackButton(onPressed: onBack), AppSpace.gapXs],
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text([xw('xw_p4_exams'), if (examTitle.isNotEmpty) examTitle].join(' / '),
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
          AppSpace.gapXs,
          Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [title, ...tags]),
          AppSpace.gapXs,
          rule,
        ]),
      ),
      if (onExport != null) ...[
        AppSpace.gapMd,
        AppButton.secondary(label: xw('xw_act_export'), icon: Icons.download_rounded, onPressed: onExport),
      ],
    ]);
  }

  Widget _figures(BuildContext context) {
    final kit = context.colors.kit;
    final locked = proctorGroup(items!, ProctorGroup.decide).length, alerts = proctorGroup(items!, ProctorGroup.alerts).length;
    final cancelled = items!.where(proctorCancelled).length;
    return ExamKpiRow(items: [
      ExamKpi(xw('xw_p4_rep_locked'), appDigits('$locked'), tone: locked > 0 ? kit.live : null),
      ExamKpi(xw('xw_p4_rep_alerts'), appDigits('$alerts'), tone: alerts > 0 ? kit.warmTone : null),
      ExamKpi(xw('xw_p4_rep_clean'), appDigits('${items!.where(proctorClean).length}'), tone: kit.ok),
      if (cancelled > 0) ExamKpi(xw('xw_p4_s_void'), appDigits('$cancelled')),
    ]);
  }

  Widget _list(BuildContext context) {
    final shown = proctorGroup(items!, group);
    String label(ProctorGroup g) =>
        '${xw(switch (g) {
          ProctorGroup.decide => 'xw_p4_rep_t_decide',
          ProctorGroup.alerts => 'xw_p4_rep_t_alerts',
          ProctorGroup.all => 'xw_p4_all',
        })} ${appDigits('${proctorGroup(items!, g).length}')}';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppTabs(
        items: [for (final g in ProctorGroup.values) AppTabItem(label(g))],
        index: group.index,
        onChanged: (i) => onGroup(ProctorGroup.values[i]),
      ),
      AppSpace.gapMd,
      if (!guard.allowed && !readOnly) ...[GuardLine(guard: guard, onFix: onWithdraw), AppSpace.gapMd],
      if (shown.isEmpty)
        AppCard(
          child: AppEmpty(
            icon: Icons.verified_user_outlined,
            title: xw(switch (group) {
              ProctorGroup.decide => 'xw_p4_rep_empty_decide',
              ProctorGroup.alerts => 'xw_p4_rep_empty_alerts',
              ProctorGroup.all => 'xw_p4_rep_empty_all',
            }),
            message: group == ProctorGroup.decide ? xw('xw_p4_rep_empty_decide_line') : null,
          ),
        )
      else
        _Cards(
          key: ValueKey((group, round)),
          items: shown,
          builder: (i) {
            // only the groups that wait for the teacher read their timelines; «الكل» shows the counts
            if (group != ProctorGroup.all) needReport?.call(i);
            return _AttemptCard(
              key: ValueKey('xw.p4.rep.${i.attemptId}'),
              item: i,
              name: proctorStudentName(names, i.studentId),
              report: reports[i.attemptId],
              showRound: round == 0,
              guard: guard,
              actions: !readOnly && group != ProctorGroup.all,
              onAction: (a) => onAction(i, a),
              onOpen: () => onOpen(i),
            );
          },
        ),
    ]);
  }

  Widget _about(BuildContext context) {
    final c = context.colors;
    final o = options;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppCard(
        title: xw('xw_p4_rep_about'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          WsRuled(children: [
            if (o != null) WsSideRow(label: xw('xw_p4_rep_watch'), value: proctorWatched(o)),
            if (o != null) WsSideRow(label: xw('xw_p4_rep_phone'), value: xw(phoneAllowed ? 'xw_p4_rep_phone_on' : 'xw_p4_rep_phone_off')),
            WsSideRow(
              label: xw('xw_p4_rep_round'),
              value: xw('xw_p4_rep_round_now'),
              trailing: rounds.length < 2 || onRound == null
                  ? null
                  : AppDropdown<int>(
                      key: const ValueKey('xw.p4.rep.round'),
                      value: round ?? currentRound,
                      items: [
                        for (final r in rounds.reversed)
                          DropdownMenuItem(value: r, child: Text(r == currentRound ? xw('xw_p4_rep_round_now') : roundName(r))),
                        DropdownMenuItem(value: 0, child: Text(xw('xw_p4_rep_round_all'))),
                      ],
                      onChanged: (v) => onRound!(v == currentRound ? null : v),
                    ),
            ),
          ]),
          Text(xw('xw_p4_rep_privacy'), style: AppType.meta(context).copyWith(color: c.textMedium)),
          if (onSettings != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.link(label: xw('xw_p4_rep_rules'), onPressed: onSettings),
            ),
        ]),
      ),
      if (guard.allowed) ...[
        AppSpace.gapMd,
        WsNote(xw('xw_p4_note_key'), tone: c.kit.warn, icon: Icons.warning_amber_rounded),
      ],
    ]);
  }
}

/// The cards, a page at a time.
class _Cards extends StatefulWidget {
  const _Cards({super.key, required this.items, required this.builder});
  final List<ProctorAttemptItem> items;
  final Widget Function(ProctorAttemptItem i) builder;

  @override
  State<_Cards> createState() => _CardsState();
}

class _CardsState extends State<_Cards> {
  static const _page = 20;
  int _shown = _page;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (final (n, i) in widget.items.take(_shown).indexed) ...[if (n > 0) AppSpace.gapMd, widget.builder(i)],
        if (widget.items.length > _shown)
          Center(child: AppButton.link(label: xw('xw_p4_more'), onPressed: () => setState(() => _shown += _page))),
      ]);
}

class _AttemptCard extends StatelessWidget {
  const _AttemptCard({
    super.key,
    required this.item,
    required this.name,
    this.report,
    this.showRound = false,
    required this.guard,
    required this.actions,
    required this.onAction,
    required this.onOpen,
  });

  final ProctorAttemptItem item;
  final String name;
  final ProctorReport? report;
  final bool showRound, actions;
  final Guard guard;
  final Future<void> Function(AttemptAction a) onAction;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final i = item;
    final decide = proctorNeedsDecision(i);
    final alerts = proctorHasAlerts(i);
    final at = decide ? i.lockedAt : i.startedAt;
    final line = [
      if (at != null) xwFill(decide ? 'xw_p4_rep_locked_at' : 'xw_p4_rep_started_at', {'time': AppTime.time(at)}),
      if (decide) ?proctorTeacherLockReason(i.lockReason),
      if (showRound) roundName(i.roundNo),
      if (i.companion?.used ?? false) proctorCompanionBadgeText(i.companion!),
    ].join(' · ');
    final (moments, more) = report == null ? (const <ProctorMoment>[], 0) : proctorMoments(report!);
    final chips = [
      if (report == null)
        for (final e in i.counts.entries)
          if (e.value > 0) _Moment(ProctorMoment(appDigits('${proctorEventLabel(e.key)} ×${e.value}')), icon: proctorKindIcon(e.key)),
      if (more > 0) _Moment(ProctorMoment(xwCount(more, 'xw_p4_rep_more_events')), icon: Icons.more_horiz_rounded, onTap: onOpen),
      for (final m in moments) _Moment(m, icon: Icons.schedule_rounded),
      if (i.photos > 0) _Moment(ProctorMoment(appDigits(proctorPhotosText(i.photos))), icon: Icons.photo_camera_outlined, onTap: onOpen),
    ];
    Widget quiet(AttemptAction a) => AppButton.secondary(
        label: attemptActionLabel(a), icon: attemptActionIcon(a), size: AppButtonSize.sm, onPressed: guard.allowed ? () => onAction(a) : null);
    return AppCard(
      onTap: onOpen,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          WsInitial(name),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
              if (line.isNotEmpty) Text(appDigits(line), style: AppType.meta(context).copyWith(color: c.textMedium)),
            ]),
          ),
          AppSpace.gapXs,
          WsPill(
            decide
                ? xw('xw_p4_s_locked')
                : alerts
                    ? xwCount(i.eventCount, 'xw_p4_n_alerts')
                    : proctorStateText(i.state),
            tone: decide
                ? c.kit.live
                : alerts
                    ? c.kit.warmTone
                    : KitTone(c.textMedium, c.kit.track, c.textMedium),
            icon: decide ? Icons.lock_outline_rounded : null,
          ),
        ]),
        if (chips.isNotEmpty) ...[AppSpace.gapSm, Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: chips)],
        if (actions) ...[
          AppSpace.gapSm,
          LayoutBuilder(builder: (context, box) {
            final main = [
              if (decide)
                AppButton.primary(
                    key: ValueKey('xw.p4.rep.unlock.${i.attemptId}'),
                    label: xw('xw_p4_unlock'),
                    icon: Icons.lock_open_rounded,
                    size: AppButtonSize.sm,
                    onPressed: guard.allowed ? () => onAction(AttemptAction.unlock) : null)
              else
                AppButton.secondary(label: xw('xw_p4_details'), icon: Icons.manage_search_rounded, size: AppButtonSize.sm, onPressed: onOpen),
              if (proctorOpenAttempt(i)) quiet(AttemptAction.extra),
              quiet(AttemptAction.retry),
            ];
            final cancel = AppButton.danger(label: xw('xw_p4_void'), size: AppButtonSize.sm, onPressed: () => onAction(AttemptAction.cancel));
            if (box.maxWidth < kWsPhoneBelow) return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [...main, cancel]);
            return Row(children: [Expanded(child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: main)), AppSpace.gapXs, cancel]);
          }),
        ],
      ]),
    );
  }
}

/// One moment of the timeline in an outlined chip.
class _Moment extends StatelessWidget {
  const _Moment(this.m, {required this.icon, this.onTap});
  final ProctorMoment m;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = KitTone(c.textMedium, c.cardBg, m.hot ? c.kit.live.ink : c.textMedium);
    final chip = WsPill(m.text, tone: tone, icon: icon, outlined: true);
    return onTap == null ? chip : InkWell(onTap: onTap, borderRadius: BorderRadius.circular(AppRadius.pill), child: chip);
  }
}
