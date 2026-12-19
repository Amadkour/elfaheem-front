// The Students tab of a draft and a scheduled exam (exams redesign P3, T04). The roster comes from the frame's board
// (`ws.board`); «ذكّرهم» → `POST …/remind`, «غيّر الموعد» / «افتحه الآن» → `PUT …/live-settings`.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show EngineResult;
import 'package:flutter_education_app/features/exams/exam_live_settings.dart' show ExamLiveSettingsApi, liveSettingsError;
import 'package:flutter_education_app/features/exams/exam_taking.dart' show examCodeText;
import 'package:flutter_education_app/features/exams/workspace/frame/window_sheet.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/ws_layout.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/scheduled_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/scheduled_parts.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_api.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';

class WsScheduledTab extends WsTabBody {
  const WsScheduledTab({this.api, this.settingsApi});

  /// Tests.
  final ExamWsApi? api;
  final ExamLiveSettingsApi? settingsApi;

  @override
  WsTab get tab => WsTab.students;

  @override
  bool handles(ExamWsContext ws) => ws.stage == ExamStage.scheduled || ws.stage == ExamStage.draft;

  @override
  int? badge(ExamWsContext ws) {
    final n = ws.board?.rows.length ?? ws.facts.exam.grading?.expected ?? 0;
    return ws.stage == ExamStage.draft || n == 0 ? null : n;
  }

  /// The petrol countdown card; a draft keeps the frame's own.
  @override
  Widget? nowCard(BuildContext context, ExamWsContext ws) => ws.stage == ExamStage.scheduled
      ? WsScheduledNow(facts: ws.facts, board: ws.board, now: ws.now, onPreview: () => ws.openSheet(WsSheet.preview))
      : null;

  @override
  Widget build(BuildContext context, ExamWsContext ws) {
    final b = ws.board;
    if (ws.stage == ExamStage.draft) {
      final n = b?.rows.length ?? 0;
      return AppEmpty(
          icon: Icons.groups_2_outlined,
          title: n == 0 ? xw('xw_s_draft_title') : xwCount(n, 'xw_s_draft_n'),
          message: xw('xw_hint_students_after_send'),
          actionLabel: xw('xw_s_draft_audience'),
          onAction: () => ws.openSheet(WsSheet.settings));
    }
    return WsTwoPane(
      main: b != null
          ? WsReadiness(board: b, onRemind: ws.facts.exam.canManage && wsCanRemind(ws) && b.rows.isNotEmpty ? () => _remind(ws, b) : null)
          : ws.boardError != null
              ? AppErrorState(message: ws.boardError, onRetry: ws.refresh)
              : const AppListSkeleton(items: 4),
      side: WsExamCard(
        facts: ws.facts,
        now: ws.now,
        editStart: ws.guards.canEditStart(),
        onMove: () => _move(context, ws),
        onOpenNow: () => _openNow(context, ws),
      ),
    );
  }

  Future<void> _remind(ExamWsContext ws, ExamBoard b) async {
    final r = await (api ?? ExamWsApi()).remind(ws.examId, b.deviceCheckRequired ? RemindWho.notReady : RemindWho.notStarted);
    if (!r.ok) {
      showAppNotice(r.status == 429 ? xw('xw_s_remind_wait') : wsRemindError(r), error: true);
      return;
    }
    final out = RemindOutcome.fromJson(r.map);
    showAppNotice(out.sent == 0 ? xw('xw_s_remind_none') : xwCount(out.sent, 'xw_s_reminded'));
  }

  int _version(ExamWsContext ws) => asInt(ws.facts.exam.raw['version']);

  Future<void> _move(BuildContext context, ExamWsContext ws) async {
    final e = ws.facts.exam;
    final saved = await showAppSheet<bool>(
        context,
        (_) => WsWindowSheet(
              title: xw('xw_s_move'),
              start: e.startsAt,
              end: e.endsAt,
              duration: e.durationMinutes,
              confirmLabel: xw('xw_w_save'),
              onSave: (start, end) async {
                final body = wsMoveBody(version: _version(ws), start: e.startsAt, end: e.endsAt, newStart: start, newEnd: end);
                if (body.isEmpty) return null;
                final r = await (settingsApi ?? ExamLiveSettingsApi()).save(ws.examId, body);
                return r.ok ? null : liveSettingsError(r);
              },
            ));
    if (saved != true) return;
    showAppNotice(xw('xw_w_saved'));
    await ws.refresh();
  }

  Future<void> _openNow(BuildContext context, ExamWsContext ws) async {
    final n = ws.board?.rows.length;
    final ok = await appConfirm(context,
        message: n == null || n == 0 ? xw('xw_s_open_now_ask') : xwFill('xw_s_open_now_ask_n', {'n': xwCount(n, 'xw_n_students')}), confirmLabel: xw('xw_s_open_now'));
    if (!ok) return;
    final r = await (settingsApi ?? ExamLiveSettingsApi()).save(ws.examId, wsOpenNowBody(version: _version(ws), now: ws.now));
    if (r.ok) {
      showAppNotice(xw('xw_s_opened'));
    } else {
      showAppNotice(Guard.fromCode(r.code)?.reason ?? liveSettingsError(r), error: true);
    }
    await ws.refresh();
  }
}

/// The server takes a reminder at all: not for a paper exam (`paper_exam`), not while paused (`exam_paused`).
bool wsCanRemind(ExamWsContext ws) =>
    !ws.facts.paper && !ws.facts.paused && (ws.stage == ExamStage.scheduled || ws.stage == ExamStage.live);

/// A refused reminder in words. A paper or paused exam is said for the teacher here: the same codes of a refused start
/// speak to the student (`examCodeText`).
String wsRemindError(EngineResult r) {
  final c = r.code ?? '';
  return switch (c) {
    'exam_not_open' => xw('xw_s_remind_closed'),
    'paper_exam' => xw('xw_fix_remind_paper'),
    'exam_paused' => xw('xw_fix_remind_paused'),
    _ when examCodeText(c) != c => examCodeText(c),
    _ => r.message.isNotEmpty ? r.message : xw('xw_s_remind_failed'),
  };
}
