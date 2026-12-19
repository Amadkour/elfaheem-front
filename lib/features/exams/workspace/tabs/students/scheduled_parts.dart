// The scheduled exam's Students view, drawn (exams redesign P3, png/t04*). Plain values only.
//
//   WsScheduledNow     the petrol now card: the countdown, «يفتح الخميس ٩:٠٠ ص», how many checked their device
//   WsReadiness        the three counts and the list of who still has to check, with «ذكّرهم»
//   WsExamCard         «بطاقة الاختبار»: the facts, «غيّر الموعد» and «افتحه الآن»
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart' show teaDigits;
import 'package:flutter_education_app/features/exams/workspace/frame/ws_layout.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/questions/questions_logic.dart' show wsResultsWhen;
import 'package:flutter_education_app/features/exams/workspace/tabs/students/scheduled_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_api.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

/// «الخميس ٢٤ ديسمبر، ٩:٠٠ ص».
String wsLongWhen(DateTime utc) => teaDigits('${AppTime.date(utc, pattern: 'EEEE d MMMM')}${xw('xw_comma')}${AppTime.time(utc)}');

/// «الخميس ٩:٠٠ ص», for a near day; the date too from a week away.
String wsDayWhen(DateTime utc, {DateTime? now}) {
  final near = utc.difference(now ?? DateTime.now().toUtc()).inDays < 7;
  return teaDigits('${AppTime.date(utc, pattern: near ? 'EEEE' : 'd MMM')} ${AppTime.time(utc)}');
}

class WsScheduledNow extends StatelessWidget {
  const WsScheduledNow({super.key, required this.facts, this.board, this.onPreview, this.now});
  final ExamWsFacts facts;
  final ExamBoard? board;
  final VoidCallback? onPreview;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final start = facts.exam.startsAt;
    final left = start == null ? null : wsCountdown(start, now: now);
    final b = board;
    final ready = b == null || !b.deviceCheckRequired || b.rows.isEmpty
        ? null
        : xwFill('xw_s_ready_of', {'ready': appNumber(b.counts.ready), 'all': xwCount(b.counts.all, 'xw_n_students')});
    return ExamNowCard(
      variant: ExamNowVariant.petrol,
      lead: left == null ? null : _Countdown(left: left),
      title: start == null ? examStageLabel(ExamStage.scheduled) : xwFill('xw_now_scheduled', {'when': wsLongWhen(start)}),
      line: ready ?? xw('xw_s_in_their_list'),
      primaryLabel: xw('xw_s_try'),
      primaryIcon: Icons.visibility_outlined,
      onPrimary: onPreview,
    );
  }
}

class _Countdown extends StatelessWidget {
  const _Countdown({required this.left});
  final ({String main, String rest}) left;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MergeSemantics(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(teaDigits(left.main), textAlign: TextAlign.center, style: AppType.headline(context).copyWith(color: c.onHero)),
        if (left.rest.isNotEmpty) Text(teaDigits(left.rest), textAlign: TextAlign.center, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
      ]),
    );
  }
}

/// «أدّى ٣ طلاب الاختبار في دفعة سابقة»: who is in no count of this round.
class WsSatEarlier extends StatelessWidget {
  const WsSatEarlier(this.n, {super.key});
  final int n;

  @override
  Widget build(BuildContext context) => Text(xwCount(n, 'xw_fix_sat_earlier'), style: AppType.meta(context));
}

class WsReadiness extends StatefulWidget {
  const WsReadiness({super.key, required this.board, this.onRemind});
  final ExamBoard board;

  /// Sends the reminder to who still has to check (an exam without a check: to everyone who has not started).
  final Future<void> Function()? onRemind;

  @override
  State<WsReadiness> createState() => _WsReadinessState();
}

class _WsReadinessState extends State<WsReadiness> {
  static const _few = 5;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    final b = widget.board;
    final n = b.counts;
    final checks = b.deviceCheckRequired;
    final rows = checks ? wsWaiting(b) : b.ordered;
    final shown = _all ? rows : rows.take(_few).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (checks) ...[
        ExamKpiRow(items: [
          ExamKpi(xw('xw_s_invited_n'), appNumber(n.all)),
          ExamKpi(xw('xw_s_ready_n'), appNumber(n.ready), tone: kit.ok),
          ExamKpi(xw('xw_s_waiting_n'), appNumber(n.notReady + n.notChecked), tone: kit.accent(AppAccent.sun)),
        ]),
        AppSpace.gapMd,
      ],
      if (b.satEarlier > 0) ...[WsSatEarlier(b.satEarlier), AppSpace.gapSm],
      AppCard(
        child: rows.isEmpty
            ? AppEmpty(
                icon: n.all == 0 ? Icons.groups_2_outlined : Icons.task_alt_rounded,
                title: xw(n.all == 0 ? 'xw_s_nobody_title' : 'xw_s_all_ready_title'),
                message: xw(n.all == 0 ? 'xw_s_nobody_line' : 'xw_s_all_ready_line'))
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  Expanded(child: Text(checks ? xw('xw_s_waiting_title') : xwCount(n.all, 'xw_n_students'), style: AppType.bodyStrong(context))),
                  if (widget.onRemind != null) ...[
                    AppSpace.gapXs,
                    AppButton.tonal(
                        key: const ValueKey('xw.s.remind'), label: xw('xw_s_remind'), icon: Icons.notifications_none_rounded, size: AppButtonSize.sm, onPressed: widget.onRemind),
                  ],
                ]),
                if (!checks)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.xxs),
                    child: Text(xw('xw_s_no_check'), style: AppType.meta(context)),
                  ),
                AppSpace.gapXs,
                for (final (i, r) in shown.indexed) ...[if (i > 0) const WsHairline(), _Person(key: ValueKey('xw.s.row.${r.key}'), row: r, check: checks)],
                if (rows.length > _few) ...[
                  AppSpace.gapXs,
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppButton.link(
                        key: const ValueKey('xw.s.all'),
                        label: _all ? xw('xw_s_show_less') : xwFill('xw_s_show_all', {'n': appNumber(rows.length)}),
                        onPressed: () => setState(() => _all = !_all)),
                  ),
                ],
              ]),
      ),
    ]);
  }
}

class _Person extends StatelessWidget {
  const _Person({super.key, required this.row, required this.check});
  final BoardRow row;
  final bool check;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    // anonymous grading hides the names
    final name = row.name.isEmpty ? xw('xw_s_unnamed') : row.name;
    final tones = [kit.warmTone, kit.primaryTone, kit.ok, kit.accent(AppAccent.sky)];
    final tone = tones[row.no % tones.length];
    final pill = check ? wsReadyPill(row) : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      child: Row(children: [
        CircleAvatar(
          radius: AppSpace.ml,
          backgroundColor: tone.tint,
          child: Text(name.characters.first, style: AppType.label(context).copyWith(color: appInkOn(context, tone.ink, tone.tint), fontWeight: FontWeight.w600)),
        ),
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
            Text(wsSourceLabel(row), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
        ),
        if (pill != null) ...[
          AppSpace.gapXs,
          ConstrainedBox(constraints: const BoxConstraints(maxWidth: AppWidth.chip), child: AppStatusBadge(label: pill, tone: row.ready == false ? AppTone.warning : AppTone.neutral)),
        ],
      ]),
    );
  }
}

class WsExamCard extends StatelessWidget {
  const WsExamCard({super.key, required this.facts, required this.editStart, this.onMove, this.onOpenNow, this.now});
  final ExamWsFacts facts;

  /// `guards.canEditStart()`: refused → both buttons are disabled with the reason.
  final Guard editStart;
  final VoidCallback? onMove, onOpenNow;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final e = facts.exam;
    final max = e.raw['max_attempts'];
    final attempts = max is num ? max.toInt() : 1;
    final none = xw('xw_s_none');
    return WsSideCard(
      title: xw('xw_s_card_title'),
      rows: [
        WsFact(label: xw('xw_s_opens'), value: e.startsAt == null ? none : wsDayWhen(e.startsAt!, now: now)),
        WsFact(label: xw('xw_s_closes'), value: e.endsAt == null ? none : wsDayWhen(e.endsAt!, now: now)),
        WsFact(label: xw('xw_s_duration'), value: e.durationMinutes == null ? xw('xw_s_until_close') : xwCount(e.durationMinutes!, 'xw_n_minutes_plain')),
        WsFact(label: xw('xw_s_attempts'), value: attempts == 0 ? xw('xw_s_unlimited') : xwCount(attempts, 'xw_n_attempts')),
        // the code itself is never sent back by the server: only whether there is one
        WsFact(label: xw('xw_s_code'), value: xw(e.raw['has_passcode'] == true ? 'xw_s_code_on' : 'xw_s_code_off')),
        WsFact(label: xw('xw_check_results'), value: wsResultsWhen('${e.raw['results_policy'] ?? ''}')),
      ],
      footer: e.canManage
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                AppButton.secondary(key: const ValueKey('xw.s.move'), label: xw('xw_s_move'), size: AppButtonSize.sm, onPressed: editStart.allowed ? onMove : null),
                AppButton.secondary(key: const ValueKey('xw.s.open_now'), label: xw('xw_s_open_now'), size: AppButtonSize.sm, onPressed: editStart.allowed ? onOpenNow : null),
              ]),
              if (!editStart.allowed) ...[AppSpace.gapXs, Text(editStart.reason, style: AppType.meta(context))],
            ])
          : null,
    );
  }
}
