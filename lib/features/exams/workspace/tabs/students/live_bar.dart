// The live control bar (exams redesign P4, T05 / T05b): the closing clock, who is where, and pause / add time / end.
// The frame puts [LiveControlBar] in the now card's place while `examStageRunning(stage)`; a tap goes to
// `ws.openSheet(WsSheet.pause | resume | extend | end)`, which `openLiveSheet` answers. [LiveControlBarView] is the same
// from plain values (the layout harness pumps it).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_run_control.dart' show pausedSinceText;
import 'package:flutter_education_app/features/exams/exam_taking.dart' show clockText;
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_board.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_parts.dart' show kWsTwoColumns;
import 'package:flutter_education_app/features/exams/workspace/ws_api.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';

class LiveControlBar extends StatefulWidget {
  const LiveControlBar({super.key, required this.ws, this.api});
  final ExamWsContext ws;
  final ExamWsApi? api;

  @override
  State<LiveControlBar> createState() => _LiveControlBarState();
}

class _LiveControlBarState extends State<LiveControlBar> {
  late final LiveBoard _board;

  @override
  void initState() {
    super.initState();
    _board = LiveBoard.hold(widget.ws.examId, round: widget.ws.round, api: widget.api);
  }

  @override
  void dispose() {
    _board.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ws = widget.ws;
    return ListenableBuilder(
      listenable: _board,
      builder: (context, _) => LiveControlBarView(
        counts: _board.board?.counts,
        endsAt: ws.facts.exam.endsAt,
        paused: ws.facts.paused,
        pausedAt: ws.facts.exam.paused?.at,
        now: () => ws.now ?? _board.serverNow,
        canPause: ws.guards.canPause(),
        canExtend: ws.guards.canExtend(),
        canEnd: ws.guards.canEnd(),
        readOnly: !ws.facts.exam.canManage,
        onPause: () => ws.openSheet(WsSheet.pause),
        onResume: () => ws.openSheet(WsSheet.resume),
        onExtend: () => ws.openSheet(WsSheet.extend),
        onEnd: () => ws.openSheet(WsSheet.end),
        onTimeUp: ws.refresh,
      ),
    );
  }
}

class LiveControlBarView extends StatelessWidget {
  const LiveControlBarView({
    super.key,
    this.counts,
    this.endsAt,
    this.paused = false,
    this.pausedAt,
    required this.now,
    this.canPause = const Guard.ok(),
    this.canExtend = const Guard.ok(),
    this.canEnd = const Guard.ok(),
    this.readOnly = false,
    this.onPause,
    this.onResume,
    this.onExtend,
    this.onEnd,
    this.onTimeUp,
  });

  /// Null while the board loads.
  final BoardCounts? counts;
  final DateTime? endsAt, pausedAt;
  final bool paused, readOnly;

  /// The server's clock.
  final DateTime Function() now;
  final Guard canPause, canExtend, canEnd;
  final Future<void> Function()? onPause, onResume, onExtend, onEnd;
  final VoidCallback? onTimeUp;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bg = c.primary;
    final warm = appInkOn(context, c.kit.hot, bg);
    final clock = LiveClock(endsAt: endsAt, paused: paused, pausedAt: pausedAt, now: now, warm: warm, onTimeUp: onTimeUp);
    final n = counts;
    final items = [
      (n == null ? null : n.sitting + n.paused, 'xw_p4_n_sitting', false),
      (n?.handedIn, 'xw_p4_n_done', false),
      (n?.notStarted, 'xw_p4_n_not_started', false),
      if ((n?.locked ?? 0) > 0) (n!.locked, 'xw_p4_n_locked', true),
    ];
    Widget count((int?, String, bool) i) => MergeSemantics(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(i.$1 == null ? '–' : appDigits('${i.$1}'), style: AppType.figure(context).copyWith(color: i.$3 ? warm : c.onHero)),
            Text(xw(i.$2), style: AppType.meta(context).copyWith(color: i.$3 ? warm : c.onHeroMuted)),
          ]),
        );

    List<Widget> buttons({required bool phone}) => [
          if (paused)
            AppButton.hot(
                key: const ValueKey('xw.p4.resume'),
                label: xw('xw_p4_resume'),
                icon: Icons.play_arrow_rounded,
                expand: phone,
                onPressed: onResume)
          else
            AppButton.onHero(
                key: const ValueKey('xw.p4.pause'),
                label: xw('xw_p4_pause'),
                icon: Icons.pause_rounded,
                expand: phone,
                tooltip: canPause.allowed ? null : canPause.reason,
                onPressed: canPause.allowed ? onPause : null),
          AppButton.onHero(
              key: const ValueKey('xw.p4.extend'),
              label: xw('xw_p4_extend'),
              icon: Icons.schedule_rounded,
              expand: phone,
              tooltip: canExtend.allowed ? null : canExtend.reason,
              onPressed: canExtend.allowed ? onExtend : null),
          AppButton.danger(
              key: const ValueKey('xw.p4.end'),
              label: xw('xw_p4_end'),
              icon: Icons.stop_rounded,
              expand: phone,
              tooltip: canEnd.allowed ? null : canEnd.reason,
              onPressed: canEnd.allowed ? onEnd : null),
        ];

    return Container(
      padding: const EdgeInsets.all(AppSpace.lg),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.cardWide)),
      child: LayoutBuilder(builder: (context, box) {
        final large = MediaQuery.textScalerOf(context).scale(1) >= 1.2;
        if (box.maxWidth >= kWsTwoColumns && !large) {
          return Row(children: [
            clock,
            const SizedBox(width: AppSpace.xxl),
            Expanded(child: Wrap(spacing: AppSpace.lg, runSpacing: AppSpace.sm, children: [for (final i in items) count(i)])),
            if (!readOnly) ...[
              AppSpace.gapMd,
              for (final (i, b) in buttons(phone: false).indexed) ...[if (i > 0) AppSpace.gapSm, b],
            ],
          ]);
        }
        final phone = box.maxWidth < kWsPhoneBelow;
        final b = buttons(phone: true);
        // the two quiet controls share a line when their words fit, the end takes its own
        final pair = box.maxWidth >= AppWidth.chip * 2 - AppSpace.xl && !large;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          clock,
          AppSpace.gapMd,
          Wrap(
            alignment: phone ? WrapAlignment.spaceBetween : WrapAlignment.start,
            spacing: phone ? AppSpace.sm : AppSpace.lg,
            runSpacing: AppSpace.sm,
            children: [for (final i in items) count(i)],
          ),
          if (!readOnly) ...[
            AppSpace.gapMd,
            if (phone && pair) ...[
              Row(children: [Expanded(flex: paused ? 6 : 1, child: b[0]), AppSpace.gapSm, Expanded(flex: paused ? 5 : 1, child: b[1])]),
              AppSpace.gapSm,
              b[2],
            ] else if (phone)
              for (final (i, w) in b.indexed) ...[if (i > 0) AppSpace.gapSm, w]
            else
              Row(children: [
                for (final (i, w) in b.indexed) ...[if (i > 0) AppSpace.gapSm, Expanded(child: w)],
              ]),
          ],
        ]);
      }),
    );
  }
}

/// The big clock: counts down to [endsAt] on the server's time, stands still while [paused]. It ticks only on screen.
class LiveClock extends StatefulWidget {
  const LiveClock({super.key, this.endsAt, this.paused = false, this.pausedAt, required this.now, required this.warm, this.onTimeUp});
  final DateTime? endsAt, pausedAt;
  final bool paused;
  final DateTime Function() now;
  final Color warm;

  /// Once, when the time runs out in front of the teacher.
  final VoidCallback? onTimeUp;

  @override
  State<LiveClock> createState() => _LiveClockState();
}

class _LiveClockState extends State<LiveClock> {
  Timer? _tick;
  bool _told = false;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(LiveClock old) {
    super.didUpdateWidget(old);
    if (old.endsAt != widget.endsAt) _told = false;
    if (old.endsAt != widget.endsAt || old.paused != widget.paused) _sync();
  }

  /// A display tick, not a poll: every second while it runs; a paused clock only moves its «منذ ٣ دقائق».
  void _sync() {
    _tick?.cancel();
    _tick = widget.paused || (widget.endsAt != null && !_told)
        ? Timer.periodic(widget.paused ? const Duration(seconds: 30) : const Duration(seconds: 1), (_) => _onTick())
        : null;
  }

  void _onTick() {
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    setState(() {});
    if (!widget.paused && !_told && _left <= 0) {
      _told = true;
      _sync();
      widget.onTimeUp?.call();
    }
  }

  int get _left => widget.endsAt!.difference(widget.paused ? (widget.pausedAt ?? widget.now()) : widget.now()).inSeconds;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final String top, big;
    if (widget.endsAt == null) {
      big = xw('xw_p4_open');
    } else {
      final left = _left;
      big = left <= 0
          ? xw('xw_p4_time_up')
          : left >= Duration.secondsPerDay
              ? xwCount(left ~/ Duration.secondsPerDay, 'xw_n_days')
              : appDigits(clockText(left));
    }
    if (widget.paused) {
      final since = pausedSinceText(widget.pausedAt, now: widget.now());
      top = since.isEmpty ? xw('xw_p4_paused') : xwFill('xw_p4_paused_since', {'since': appDigits(since)});
    } else {
      top = xw(widget.endsAt == null ? 'xw_p4_no_end' : 'xw_p4_closes_in');
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(top, style: AppType.meta(context).copyWith(color: widget.paused ? widget.warm : c.onHeroMuted)),
      Text(big,
          style: AppType.display(context)
              .copyWith(color: c.onHero, fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()])),
      if (widget.paused) Text(xw('xw_p4_clocks_stand'), style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
    ]);
  }
}
