// One student of the live board (exams redesign P4): where they are, their alerts, and what the teacher may do. Plain
// values: the sheet pops a [LiveStudentAction] and the tab runs it. Also the «اختر طالبًا» picker of the side card.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_report.dart' show proctorTeacherLockReason;
import 'package:flutter_education_app/features/exams/workspace/proctor/attempt_actions.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_board.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_parts.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_api.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

enum LiveStudentAction { unlock, extra, retry, cancel, paper, proctor, remind, fix }

/// The row's name; anonymous grading hides names (and ids), so a row is then known by its attempt.
String liveName(BoardRow r) => r.name.isNotEmpty
    ? r.name
    : appDigits(xwFill('xw_p4_student_n', {'n': r.studentId > 0 ? '${r.studentId}' : r.key.replaceAll(RegExp('[^0-9]'), '')}));

/// «أجاب ٧ من ٢٠» · «سلّم ١٠:٤٢ ص» · «لم يبدأ بعد».
String liveLine(BoardRow r) {
  if (r.state == BoardState.notStarted) return xw('xw_p4_not_started_yet');
  if (r.handedIn && r.submittedAt != null) return appDigits(xwFill('xw_p4_handed_at', {'time': AppTime.time(r.submittedAt!)}));
  return appDigits(xwFill('xw_p4_answered_of', {'n': '${r.answered}', 'all': '${r.total}'}));
}

String liveStateLabel(BoardState s) => xw(switch (s) {
      BoardState.sitting => 'xw_p4_s_sitting',
      BoardState.paused => 'xw_p4_s_paused',
      BoardState.submitted || BoardState.graded => 'xw_p4_s_done',
      BoardState.locked => 'xw_p4_s_locked',
      BoardState.notStarted => 'xw_p4_s_not_started',
    });

KitTone liveStateTone(BuildContext context, BoardState s) {
  final c = context.colors;
  return switch (s) {
    BoardState.sitting => c.kit.primaryTone,
    BoardState.paused => c.kit.warn,
    BoardState.submitted || BoardState.graded => c.kit.ok,
    BoardState.locked => c.kit.live,
    BoardState.notStarted => KitTone(c.textMedium, c.kit.track, c.textMedium),
  };
}

/// The answered share; red while locked, green once handed in.
class LiveProgress extends StatelessWidget {
  const LiveProgress(this.row, {super.key});
  final BoardRow row;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = switch (row.state) {
      BoardState.locked => c.kit.live.color,
      BoardState.submitted || BoardState.graded => c.kit.ok.color,
      _ => c.primary,
    };
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: LinearProgressIndicator(
            value: row.handedIn ? 1 : row.progress, minHeight: AppSpace.xs, color: color, backgroundColor: c.kit.track),
      ),
    );
  }
}

class LiveStudentSheet extends StatelessWidget {
  const LiveStudentSheet({super.key, required this.row, required this.guard, this.readOnly = false, this.canRemind = false});
  final BoardRow row;

  /// `guards.canUnlockRetry()`: refused while the model answer is out.
  final Guard guard;
  final bool readOnly, canRemind;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = row;
    final open = liveOpenAttempt(r);
    String? at(DateTime? d) => d == null ? null : AppTime.time(d);
    final facts = <(String, String?)>[
      ('xw_p4_d_lock', r.state == BoardState.locked ? proctorTeacherLockReason(r.lockReason) : null),
      ('xw_p4_d_started', at(r.startedAt)),
      ('xw_p4_d_handed', at(r.submittedAt)),
      ('xw_p4_d_ends', open && r.state != BoardState.paused ? at(r.deadlineAt) : null),
      ('xw_p4_d_seen', open ? at(r.lastSeenAt) : null),
      ('xw_p4_d_alerts', r.attemptId == null ? null : xwCount(r.flagsCount, 'xw_p4_n_alerts')),
      ('xw_p4_d_extra', r.extraMinutes > 0 ? xwCount(r.extraMinutes, 'xw_p4_min_chip') : null),
      ('xw_p4_d_attempt', r.attemptNo > 1 ? appDigits('${r.attemptNo}') : null),
      ('xw_p4_d_score', r.score == null ? null : appDigits('${_n(r.score!)} / ${_n(r.maxScore ?? 0)}')),
    ];
    void go(LiveStudentAction a) => Navigator.of(context).pop(a);
    Widget act(LiveStudentAction a, AttemptAction w) => AppButton.secondary(
        key: ValueKey('xw.p4.st.${a.name}'),
        label: attemptActionLabel(w),
        icon: attemptActionIcon(w),
        onPressed: guard.allowed ? () => go(a) : null);
    final Widget? footer = readOnly
        ? null
        : r.state == BoardState.locked
            ? AppButton.primary(
                key: const ValueKey('xw.p4.st.unlock'),
                label: xw('xw_p4_unlock'),
                icon: Icons.lock_open_rounded,
                expand: true,
                onPressed: guard.allowed ? () => go(LiveStudentAction.unlock) : null)
            : r.handedIn && r.attemptId != null
                ? AppButton.primary(
                    key: const ValueKey('xw.p4.st.paper'),
                    label: xw('xw_p4_paper_of'),
                    expand: true,
                    onPressed: () => go(LiveStudentAction.paper))
                : r.state == BoardState.notStarted && canRemind
                    ? AppButton.primary(
                        key: const ValueKey('xw.p4.st.remind'),
                        label: xw('xw_p4_remind'),
                        icon: Icons.notifications_active_outlined,
                        expand: true,
                        onPressed: () => go(LiveStudentAction.remind))
                    : null;
    return AppSheetContent(
      title: liveName(r),
      subtitle: liveStateLabel(r.state),
      icon: Icons.person_outline_rounded,
      footer: footer,
      children: [
        if (r.attemptId != null) ...[
          LiveProgress(r),
          AppSpace.gapXs,
          Text(appDigits(xwFill('xw_p4_answered_of', {'n': '${r.answered}', 'all': '${r.total}'})),
              style: AppType.meta(context).copyWith(color: c.textMedium)),
          AppSpace.gapXs,
          WsRuled(children: [
            for (final (k, v) in facts)
              if (v != null) WsSideRow(label: xw(k), value: v),
          ]),
        ] else
          Text('${xw('xw_p4_not_started_yet')}. ${xw('xw_p4_d_no_start')}',
              style: AppType.body(context).copyWith(color: c.textMedium)),
        if (r.attemptId != null && !readOnly) ...[
          AppSpace.gapMd,
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            if (open) act(LiveStudentAction.extra, AttemptAction.extra),
            act(LiveStudentAction.retry, AttemptAction.retry),
            AppButton.secondary(
                key: const ValueKey('xw.p4.st.proctor'),
                label: xw('xw_p4_proctor_of'),
                icon: Icons.verified_user_outlined,
                onPressed: () => go(LiveStudentAction.proctor)),
            AppButton.danger(
                key: const ValueKey('xw.p4.st.cancel'), label: xw('xw_p4_void'), onPressed: () => go(LiveStudentAction.cancel)),
          ]),
          if (!guard.allowed) ...[AppSpace.gapSm, GuardLine(guard: guard, onFix: () => go(LiveStudentAction.fix))],
        ],
      ],
    );
  }

  static String _n(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);
}

/// Why the actions are dimmed, and the way out as a link.
class GuardLine extends StatelessWidget {
  const GuardLine({super.key, required this.guard, this.onFix});
  final Guard guard;
  final VoidCallback? onFix;

  @override
  Widget build(BuildContext context) => WsNote(
        guard.reason,
        tone: context.colors.kit.warn,
        icon: Icons.info_outline_rounded,
        action: guard.fix == null || onFix == null
            ? null
            : AppButton.secondary(label: wsFixLabel(guard.fix!), size: AppButtonSize.sm, onPressed: onFix),
      );
}

/// «اختر طالبًا»: pops the picked row. Only students who started.
class LivePickSheet extends StatefulWidget {
  const LivePickSheet({super.key, required this.rows});
  final List<BoardRow> rows;

  @override
  State<LivePickSheet> createState() => _LivePickSheetState();
}

class _LivePickSheetState extends State<LivePickSheet> {
  String _q = '';

  /// The most rows drawn at once; typing finds the rest.
  static const _cap = 40;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hits = [for (final r in widget.rows) if (_q.isEmpty || liveName(r).toLowerCase().contains(_q)) r];
    return AppSheetContent(title: xw('xw_p4_pick_title'), subtitle: xw('xw_p4_pick_line'), icon: Icons.group_outlined, children: [
      AppSearchField(hint: xw('xw_p4_search'), onChanged: (v) => setState(() => _q = v.trim().toLowerCase())),
      AppSpace.gapSm,
      if (hits.isEmpty)
        Padding(
          padding: AppSpace.card,
          child: Text(xw('xw_p4_empty_filter'), textAlign: TextAlign.center, style: AppType.body(context).copyWith(color: c.textMedium)),
        ),
      WsRuled(children: [
        for (final r in hits.take(_cap))
          InkWell(
            onTap: () => Navigator.of(context).pop(r),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
              child: Row(children: [
                WsInitial(liveName(r)),
                AppSpace.gapSm,
                Expanded(child: Text(liveName(r), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context))),
                AppSpace.gapXs,
                WsPill(liveStateLabel(r.state), tone: liveStateTone(context, r.state)),
              ]),
            ),
          ),
      ]),
    ]);
  }
}
