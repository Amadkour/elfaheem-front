// The الطلاب tab while an exam runs (T05), while it is paused (T05b), and after it (who sat) — exams redesign P4.
// [LiveStudentsTab] is the tab body (mounted for every stage but draft / scheduled / paper); [LiveStudentsView] is
// the same from plain values. The board is `LiveBoard`, shared with the control bar.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_api.dart';
import 'package:flutter_education_app/features/exams/workspace/proctor/attempt_actions.dart';
import 'package:flutter_education_app/features/exams/workspace/proctor/ws_proctor_page.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_bar.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_board.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_parts.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_student_sheet.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/scheduled_parts.dart' show WsSatEarlier;
import 'package:flutter_education_app/features/exams/workspace/tabs/students/scheduled_tab.dart' show wsCanRemind, wsRemindError;
import 'package:flutter_education_app/features/exams/workspace/ws_api.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';

class LiveStudentsTab extends WsTabBody {
  const LiveStudentsTab({this.api, this.proctor});
  final ExamWsApi? api;
  final ProctorApi? proctor;

  @override
  WsTab get tab => WsTab.students;

  /// Draft and scheduled have P3's body; a paper exam has P7's, registered before this one.
  @override
  bool handles(ExamWsContext ws) => ws.stage != ExamStage.draft && ws.stage != ExamStage.scheduled;

  @override
  int? badge(ExamWsContext ws) => ws.board?.rows.length;

  @override
  Widget? nowCard(BuildContext context, ExamWsContext ws) =>
      examStageRunning(ws.stage) ? LiveControlBar(key: ValueKey((ws.examId, ws.round)), ws: ws, api: api) : null;

  @override
  Widget build(BuildContext context, ExamWsContext ws) =>
      _LiveStudents(key: ValueKey((ws.examId, ws.round, examStageRunning(ws.stage))), ws: ws, api: api, proctor: proctor);
}

class _LiveStudents extends StatefulWidget {
  const _LiveStudents({super.key, required this.ws, this.api, this.proctor});
  final ExamWsContext ws;
  final ExamWsApi? api;
  final ProctorApi? proctor;

  @override
  State<_LiveStudents> createState() => _LiveStudentsState();
}

class _LiveStudentsState extends State<_LiveStudents> {
  late final LiveBoard _board;
  LiveFilter _filter = LiveFilter.all;

  ExamWsContext get ws => widget.ws;

  @override
  void initState() {
    super.initState();
    _board = LiveBoard.hold(ws.examId, round: ws.round, live: examStageRunning(ws.stage), api: widget.api);
  }

  @override
  void dispose() {
    _board.release();
    super.dispose();
  }

  Future<void> _changed() async {
    await _board.reload();
    await ws.refresh();
  }

  Future<void> _act(BoardRow r, AttemptAction a) async {
    if (await runAttemptAction(context, a, attemptId: r.attemptId!, name: liveName(r), api: widget.proctor) && mounted) await _changed();
  }

  Future<void> _remind(BoardRow r) async {
    final out = await (widget.api ?? ExamWsApi()).remind(ws.examId, RemindWho.notStarted, studentIds: [r.studentId]);
    if (!out.ok) {
      showAppNotice(out.status == 429 ? xw('xw_p4_remind_wait') : wsRemindError(out), error: true);
      return;
    }
    showAppNotice(xw(RemindOutcome.fromJson(out.map).sent > 0 ? 'xw_p4_reminded' : 'xw_p4_remind_none'));
  }

  /// «ذكّرهم»: everyone who has not started.
  Future<void> _remindAll() async {
    final out = await (widget.api ?? ExamWsApi()).remind(ws.examId, RemindWho.notStarted);
    if (!out.ok) {
      showAppNotice(out.status == 429 ? xw('xw_p4_remind_wait') : wsRemindError(out), error: true);
      return;
    }
    final sent = RemindOutcome.fromJson(out.map).sent;
    showAppNotice(sent == 0 ? xw('xw_s_remind_none') : xwCount(sent, 'xw_s_reminded'));
  }

  Future<void> _open(BoardRow r) async {
    final a = await showAppSheet<LiveStudentAction>(
        context,
        (_) => LiveStudentSheet(
              row: r,
              guard: ws.guards.canUnlockRetry(),
              readOnly: !ws.facts.exam.canManage,
              canRemind: wsCanRemind(ws) && !(_board.board?.anonymous ?? false) && r.studentId > 0,
            ));
    if (a == null || !mounted) return;
    switch (a) {
      case LiveStudentAction.unlock:
        await _act(r, AttemptAction.unlock);
      case LiveStudentAction.extra:
        await _act(r, AttemptAction.extra);
      case LiveStudentAction.retry:
        await _act(r, AttemptAction.retry);
      case LiveStudentAction.cancel:
        await _act(r, AttemptAction.cancel);
      case LiveStudentAction.paper:
        ws.openStudent(r.attemptId!);
      case LiveStudentAction.proctor:
        await showProctorAttempt(context, attemptId: r.attemptId!, name: liveName(r), guard: ws.guards.canUnlockRetry(), api: widget.proctor);
        if (mounted) await _board.reload();
      case LiveStudentAction.remind:
        await _remind(r);
      case LiveStudentAction.fix:
        await ws.openSheet(WsSheet.withdrawKey);
    }
  }

  Future<void> _pick() async {
    final rows = [for (final r in _board.board!.ordered) if (r.attemptId != null) r];
    final r = await showAppSheet<BoardRow>(context, (_) => LivePickSheet(rows: rows));
    if (r != null && mounted) await _open(r);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _board,
        builder: (context, _) {
          final b = _board.board;
          if (b == null) {
            final e = _board.error;
            if (e == null) return const AppListSkeleton(items: 5, padding: EdgeInsets.zero);
            return AppErrorState(message: e.unavailable ? xw('xw_p4_unavailable') : wsErrorText(e), onRetry: _board.reload);
          }
          final manage = ws.facts.exam.canManage;
          return LiveStudentsView(
            board: b,
            stage: ws.stage,
            endsAt: ws.facts.exam.endsAt,
            filter: _filter,
            onFilter: (f) => setState(() => _filter = f),
            guard: ws.guards.canUnlockRetry(),
            onRow: _open,
            onUnlock: manage ? (r) => _act(r, AttemptAction.unlock) : null,
            onReport: manage ? () => ws.openSheet(WsSheet.proctorReport) : null,
            onPick: manage ? _pick : null,
            onRemind: manage && ws.stage == ExamStage.live && wsCanRemind(ws) ? _remindAll : null,
            onGrade: ws.openTab == null ? null : () => ws.openTab!(WsTab.grading),
            onSettings: manage ? () => ws.openSheet(WsSheet.settings) : null,
            onWithdraw: manage ? () => ws.openSheet(WsSheet.withdrawKey) : null,
          );
        },
      );
}

class LiveStudentsView extends StatelessWidget {
  const LiveStudentsView({
    super.key,
    required this.board,
    required this.stage,
    this.endsAt,
    this.filter = LiveFilter.all,
    required this.onFilter,
    this.guard = const Guard.ok(),
    required this.onRow,
    this.onUnlock,
    this.onReport,
    this.onPick,
    this.onRemind,
    this.onGrade,
    this.onSettings,
    this.onWithdraw,
  });

  final ExamBoard board;
  final ExamStage stage;
  final DateTime? endsAt;
  final LiveFilter filter;
  final ValueChanged<LiveFilter> onFilter;

  /// May a student be let back in (the model answer is not out)?
  final Guard guard;
  final ValueChanged<BoardRow> onRow;

  /// Null = a read-only viewer (a linked course's teacher).
  final Future<void> Function(BoardRow r)? onUnlock;
  final VoidCallback? onReport, onPick, onRemind, onGrade, onSettings, onWithdraw;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = board.counts;
    final running = examStageRunning(stage);
    // a filter whose chip went away (the last locked student is back in) falls back to everyone
    final shown = filter == LiveFilter.locked && n.locked == 0 ? LiveFilter.all : filter;
    final chips = [
      (LiveFilter.all, '${xw('xw_p4_all')} ${appDigits('${n.all}')}'),
      if (n.locked > 0) (LiveFilter.locked, '${xw('xw_p4_n_locked')} ${appDigits('${n.locked}')}'),
      (LiveFilter.sitting, xw('xw_p4_f_sitting')),
      (LiveFilter.done, xw('xw_p4_n_done')),
      (LiveFilter.notStarted, xw('xw_p4_n_not_started')),
    ];
    final list = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (n.locked > 0) ...[
        WsNote(
          xw(liveLockedByLeaving(board.rows) ? 'xw_p4_locked_leave' : 'xw_p4_locked_other'),
          strong: xwCount(n.locked, 'xw_p4_locked_note'),
          tone: c.kit.warn,
          icon: Icons.lock_outline_rounded,
          action: onReport == null
              ? null
              : AppButton.secondary(
                  key: const ValueKey('xw.p4.review'), label: xw('xw_p4_review_open'), size: AppButtonSize.sm, onPressed: onReport),
        ),
        AppSpace.gapMd,
        if (!guard.allowed && onUnlock != null) ...[GuardLine(guard: guard, onFix: onWithdraw), AppSpace.gapMd],
      ],
      AppTabs(
        hug: true,
        items: [for (final x in chips) AppTabItem(x.$2)],
        index: chips.indexWhere((x) => x.$1 == shown),
        onChanged: (i) => onFilter(chips[i].$1),
      ),
      if (board.satEarlier > 0) ...[AppSpace.gapXs, WsSatEarlier(board.satEarlier)],
      AppSpace.gapMd,
      AppCard(
        child: n.all == 0
            ? AppEmpty(
                icon: Icons.group_outlined,
                title: xw('xw_p4_empty'),
                message: xw('xw_p4_empty_line'),
                actionLabel: onSettings == null ? null : xw('xw_settings'),
                onAction: onSettings,
              )
            : _Rows(
                key: ValueKey(shown),
                hint: xw(running ? 'xw_p4_list_hint' : 'xw_p4_list_hint_after'),
                rows: liveRows(board, shown),
                guard: guard,
                onRow: onRow,
                onUnlock: onUnlock,
              ),
      ),
    ]);
    final side = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppCard(
        title: xw(running ? 'xw_p4_side' : 'xw_p4_side_after'),
        child: WsRuled(children: [
          if (endsAt != null)
            WsSideRow(
                icon: Icons.schedule_rounded, label: xw(running ? 'xw_p4_closes' : 'xw_p4_closed'), value: _when(endsAt!, board.serverTime)),
          if (onRemind != null && n.notStarted > 0)
            WsSideRow(
                key: const ValueKey('xw.p4.remind_all'),
                icon: Icons.notifications_none_rounded,
                label: xwCount(n.notStarted, 'xw_p4_side_absent'),
                value: xw('xw_s_remind'),
                onTap: onRemind),
          if (onPick != null && n.notStarted < n.all)
            WsSideRow(icon: Icons.group_outlined, label: xw('xw_p4_side_one'), value: xw('xw_p4_side_pick'), onTap: onPick),
          if (onReport != null)
            WsSideRow(
                icon: Icons.verified_user_outlined, label: xw('xw_p4_report'), value: xwCount(n.flagged, 'xw_p4_n_alerts'), onTap: onReport),
          if (onGrade != null && n.handedIn > 0)
            WsSideRow(icon: Icons.edit_outlined, label: xw('xw_p4_side_grade'), value: xw('xw_p4_side_start'), onTap: onGrade),
          if (onSettings != null)
            WsSideRow(icon: Icons.link_rounded, label: xw('xw_p4_side_code'), value: xw('xw_p4_side_change'), onTap: onSettings),
        ]),
      ),
      if (stage == ExamStage.paused) ...[
        AppSpace.gapMd,
        WsNote(xw('xw_p4_note_paused'), tone: c.kit.warn, icon: Icons.pause_rounded),
      ] else if (running) ...[
        AppSpace.gapMd,
        WsNote(xw('xw_p4_note_pause'), tone: c.kit.primaryTone, icon: Icons.info_outline_rounded),
      ],
    ]);
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < kWsTwoColumns) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [list, AppSpace.gapMd, side]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: list),
        AppSpace.gapLg,
        SizedBox(width: kWsSideWidth, child: side),
      ]);
    });
  }

  /// The hour alone when it is today for the server, the date with it otherwise.
  static String _when(DateTime at, DateTime? now) {
    final n = now ?? AppTime.now();
    return AppTime.date(at) == AppTime.date(n) ? AppTime.time(at) : AppTime.dateTime(at);
  }
}

class _Rows extends StatefulWidget {
  const _Rows({super.key, required this.hint, required this.rows, required this.guard, required this.onRow, this.onUnlock});
  final String hint;
  final List<BoardRow> rows;
  final Guard guard;
  final ValueChanged<BoardRow> onRow;
  final Future<void> Function(BoardRow r)? onUnlock;

  @override
  State<_Rows> createState() => _RowsState();
}

class _RowsState extends State<_Rows> {
  static const _page = 60;
  int _shown = _page;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LayoutBuilder(builder: (context, box) {
      final phone = box.maxWidth < kWsPhoneBelow;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(widget.hint, style: AppType.meta(context).copyWith(color: c.textMedium)),
        AppSpace.gapXs,
        if (widget.rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xl),
            child: Text(xw('xw_p4_empty_filter'), textAlign: TextAlign.center, style: AppType.body(context).copyWith(color: c.textMedium)),
          ),
        WsRuled(children: [
          for (final r in widget.rows.take(_shown))
            _Row(
              key: ValueKey('xw.p4.row.${r.key}'),
              row: r,
              phone: phone,
              onTap: () => widget.onRow(r),
              onUnlock: widget.onUnlock == null || r.attemptId == null ? null : () => widget.onUnlock!(r),
              guard: widget.guard,
            ),
        ]),
        if (widget.rows.length > _shown)
          Center(child: AppButton.link(label: xw('xw_p4_more'), onPressed: () => setState(() => _shown += _page))),
      ]);
    });
  }
}

class _Row extends StatelessWidget {
  const _Row({super.key, required this.row, required this.phone, required this.onTap, this.onUnlock, required this.guard});
  final BoardRow row;
  final bool phone;
  final VoidCallback onTap;
  final Future<void> Function()? onUnlock;
  final Guard guard;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = row;
    final name = liveName(r);
    final locked = r.state == BoardState.locked;
    final flagged = r.flagsCount > 0 && !locked;
    final unlock = locked && onUnlock != null;
    // one thing at the end on a phone: the button, else the state (alerts stand in for «يؤدّي» on both)
    final showState = !(phone && unlock) && !(flagged && !r.handedIn);
    final trailing = [
      if (showState)
        WsPill(liveStateLabel(r.state), tone: liveStateTone(context, r.state), icon: locked ? Icons.lock_outline_rounded : null),
      if (flagged && !(phone && r.handedIn))
        WsPill(xwCount(r.flagsCount, 'xw_p4_n_alerts'), tone: c.kit.warmTone, icon: Icons.warning_amber_rounded),
      if (unlock)
        AppButton.tonal(
            key: ValueKey('xw.p4.unlock.${r.key}'),
            label: xw('xw_p4_unlock'),
            icon: Icons.lock_open_rounded,
            size: AppButtonSize.sm,
            tooltip: guard.allowed ? null : guard.reason,
            onPressed: guard.allowed ? onUnlock : null),
    ];
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context))),
        if (r.guest) ...[AppSpace.gapXs, Text(xw('xw_p4_guest'), style: AppType.meta(context).copyWith(color: c.textMedium))],
      ]),
      const SizedBox(height: AppSpace.xxs),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
        SizedBox(width: phone ? AppSpace.xxl : AppWidth.chip - AppSpace.xl, child: LiveProgress(r)),
        Text(liveLine(r), style: AppType.meta(context).copyWith(color: c.textMedium)),
      ]),
    ]);
    // large text on a narrow phone: the pill or button drops under the name instead of squeezing it
    final stack = phone && MediaQuery.textScalerOf(context).scale(1) >= 1.2;
    final ends = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: trailing);
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.chipAll,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        child: Row(children: [
          WsInitial(name),
          AppSpace.gapSm,
          Expanded(
            child: stack
                ? Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [text, AppSpace.gapXs, ends])
                : text,
          ),
          if (!stack) ...[AppSpace.gapXs, ends],
        ]),
      ),
    );
  }
}
