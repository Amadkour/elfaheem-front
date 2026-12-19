// The control bar's flows for EVERYONE in a running exam (exams redesign P4, T05 / T05b): pause, resume, add time, end.
// The frame sends its `ExamWsContext.openSheet` here for the sheets P4 owns:
//
//   openLiveSheet(context, ws, WsSheet.pause)   pause · resume · end · extend · proctorReport; false for any other sheet
//
// The calls and their notices are exam_run_control.dart's (`runExamStop`, `runExamResume`); adding time is the live
// settings' `extra_minutes` (`PUT …/live-settings`), which moves every student's clock and the closing time together.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_live_settings.dart';
import 'package:flutter_education_app/features/exams/exam_rounds.dart' show ExamRoundsApi;
import 'package:flutter_education_app/features/exams/exam_run_control.dart';
import 'package:flutter_education_app/features/exams/workspace/proctor/attempt_actions.dart';
import 'package:flutter_education_app/features/exams/workspace/proctor/ws_proctor_page.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';

/// Opens one of P4's sheets; returns false when [sheet] is not one of them (the frame then tries the next package).
Future<bool> openLiveSheet(BuildContext context, ExamWsContext ws, WsSheet sheet,
    {ExamRoundsApi? rounds, ExamLiveSettingsApi? settings}) async {
  final info = ExamRunInfo.fromAllExam(ws.facts.exam);
  bool refused(Guard g) {
    if (g.allowed) return false;
    showAppNotice(g.reason, error: true);
    return true;
  }

  switch (sheet) {
    case WsSheet.pause:
      if (refused(ws.guards.canPause())) return true;
      await runExamStop(context, info,
          api: rounds,
          onChanged: ws.refresh,
          ask: (c) => showAppSheet<ExamStopChoice>(
              c, (_) => LivePauseSheet(title: info.title, canExtend: info.endsAt != null && info.endsAt!.isAfter(AppTime.now()))));
      return true;
    case WsSheet.end:
      if (refused(ws.guards.canEnd())) return true;
      await runExamStop(context, info,
          api: rounds,
          onChanged: ws.refresh,
          ask: (c) async => ws.paperMode
              ? (await appConfirm(c, message: xw('xw_fix_end_paper_ask'), confirmLabel: xw('xw_p4_end'), danger: true) ? const ExamStopChoice() : null)
              : await showAppSheet<ExamStopChoice>(c, (_) => LiveEndSheet(title: info.title, sitting: info.paused ? info.waiting : info.sitting)));
      return true;
    case WsSheet.resume:
      if (refused(ws.guards.canResume())) return true;
      if (!await appConfirm(context, message: xw('xw_p4_resume_ask'), confirmLabel: xw('xw_p4_resume')) || !context.mounted) return true;
      await runExamResume(context, info, api: rounds, onChanged: ws.refresh);
      return true;
    case WsSheet.extend:
      if (refused(ws.guards.canExtend())) return true;
      final api = settings ?? ExamLiveSettingsApi();
      final added = await showAppSheet<int>(context, (_) => LiveExtendSheet(title: info.title, onSubmit: (m) => extendExam(api, ws.examId, m)));
      if (added != null) {
        showAppNotice(xwCount(added, 'xw_p4_extended'));
        await ws.refresh();
      }
      return true;
    case WsSheet.proctorReport:
      await openWsProctorReport(context, examId: ws.examId, ws: ws);
      await ws.refresh();
      return true;
    default:
      return false;
  }
}

/// Reads the settings' version and adds [minutes] for everyone; the error to show, null when it worked.
Future<String?> extendExam(ExamLiveSettingsApi api, int examId, int minutes) async {
  final r = await api.load(examId);
  if (!r.ok) return wsErrorText(r);
  final s = LiveSettings.fromJson(r.map);
  final body = liveSettingsBody(s, LiveSettingsDraft.from(s)..extraMinutes = minutes);
  if (body.isEmpty) return xw('xw_p4_extend_refused');
  final saved = await api.save(examId, body);
  return saved.ok ? null : wsErrorText(saved);
}

class LivePauseSheet extends StatefulWidget {
  const LivePauseSheet({super.key, this.title = '', this.canExtend = true});
  final String title;

  /// The exam has an end ahead: the closing time can move with the pause.
  final bool canExtend;

  @override
  State<LivePauseSheet> createState() => _LivePauseSheetState();
}

class _LivePauseSheetState extends State<LivePauseSheet> {
  final _note = TextEditingController();
  bool _move = true;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppSheetContent(
        title: xw('xw_p4_pause'),
        subtitle: widget.title.isEmpty ? null : widget.title,
        icon: Icons.pause_rounded,
        footer: AppButton.primary(
          key: const ValueKey('xw.p4.pause.ok'),
          label: xw('xw_p4_pause'),
          icon: Icons.pause_rounded,
          expand: true,
          onPressed: () => Navigator.of(context).pop(ExamStopChoice.pause(note: _note.text.trim(), extendEnd: widget.canExtend && _move)),
        ),
        children: [
          Text(xw('xw_p4_pause_line'), style: AppType.body(context).copyWith(color: context.colors.textMedium)),
          AppSpace.gapMd,
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final s in [xw('xw_p4_pause_fault'), xw('xw_p4_pause_break')])
              AppChip(label: s, selected: _note.text.trim() == s, onTap: () => setState(() => _note.text = s)),
          ]),
          AppSpace.gapSm,
          AppField(controller: _note, label: xw('xw_p4_pause_note'), maxLength: kPauseNoteMax, onChanged: (_) => setState(() {})),
          if (widget.canExtend)
            AppSwitchTile(title: xw('xw_p4_pause_move_end'), value: _move, onChanged: (v) => setState(() => _move = v)),
        ],
      );
}

class LiveEndSheet extends StatefulWidget {
  const LiveEndSheet({super.key, this.title = '', this.sitting});
  final String title;

  /// Students answering (or frozen) now; 0 hides the question, null = unknown (it is asked).
  final int? sitting;

  @override
  State<LiveEndSheet> createState() => _LiveEndSheetState();
}

class _LiveEndSheetState extends State<LiveEndSheet> {
  bool _submit = false;

  @override
  Widget build(BuildContext context) {
    final n = widget.sitting;
    final ask = n == null || n > 0;
    return AppSheetContent(
      title: xw('xw_p4_end'),
      subtitle: widget.title.isEmpty ? null : widget.title,
      icon: Icons.stop_rounded,
      tone: AppTone.danger,
      footer: AppButton.dangerFilled(
        key: const ValueKey('xw.p4.end.ok'),
        label: xw('xw_p4_end'),
        expand: true,
        onPressed: () => Navigator.of(context).pop(ExamStopChoice(submitOpen: ask && _submit)),
      ),
      children: [
        Text(xw('xw_p4_end_line'), style: AppType.body(context).copyWith(color: context.colors.textMedium)),
        if (ask) ...[
          AppSpace.gapMd,
          if (n != null) ...[Text(xwCount(n, 'xw_p4_end_sitting'), style: AppType.bodyStrong(context)), AppSpace.gapXs],
          ExamRadioLine(selected: !_submit, title: xw('xw_p4_end_finish'), onTap: () => setState(() => _submit = false)),
          ExamRadioLine(
              key: const ValueKey('xw.p4.end.submit'),
              selected: _submit,
              title: xw('xw_p4_end_submit'),
              onTap: () => setState(() => _submit = true)),
        ],
      ],
    );
  }
}

/// Pops the minutes added.
class LiveExtendSheet extends StatefulWidget {
  const LiveExtendSheet({super.key, this.title = '', required this.onSubmit});
  final String title;

  /// Adds the minutes; the error to show, null when it worked.
  final Future<String?> Function(int minutes) onSubmit;

  @override
  State<LiveExtendSheet> createState() => _LiveExtendSheetState();
}

class _LiveExtendSheetState extends State<LiveExtendSheet> {
  int _minutes = kExtraMinuteChoices[1];
  String? _error;

  Future<void> _send() async {
    setState(() => _error = null);
    final e = await widget.onSubmit(_minutes);
    if (!mounted) return;
    if (e == null) {
      Navigator.of(context).pop(_minutes);
    } else {
      setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) => AppSheetContent(
        title: xw('xw_p4_extend_all'),
        subtitle: widget.title.isEmpty ? null : widget.title,
        icon: Icons.more_time_rounded,
        footer: AppButton.primary(
          key: const ValueKey('xw.p4.extend.ok'),
          label: xwCount(_minutes, 'xw_p4_add_n'),
          expand: true,
          onPressed: _minutes >= 1 && _minutes <= kExtraMinutesMax ? _send : null,
        ),
        children: [
          Text(xw('xw_p4_extend_line'), style: AppType.body(context).copyWith(color: context.colors.textMedium)),
          AppSpace.gapMd,
          WsMinutes(value: _minutes, onChanged: (m) => setState(() => _minutes = m)),
          if (_error != null) ...[AppSpace.gapSm, WsSheetError(_error!)],
        ],
      );
}
