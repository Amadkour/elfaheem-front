// «أرسله للطلاب» (exams redesign P3, DESIGN §T03): the draft's one sheet. الآن / في موعد (the wizard's
// `StartWhenPicker`), the time each student gets, then the exam's times are saved (only when they moved) and it is
// published. A paper exam goes through the same sheet as «جهّزه للطباعة» and then opens the print flow.
//
//   wsPublishBody(…)      pure: the live-settings PUT before the publish; empty = the times are already right
//   wsPublishProblems(…)  pure: what stops the publish (the server's own checks, `publishBlockers`)
//   runWsPublish(…)       the two calls; null = sent, else the refusal in words. It keeps the draft in step with the
//                         server (times and version), so a second try sends what is true now
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_authoring.dart';
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show EngineResult;
import 'package:flutter_education_app/features/exams/exam_live_settings.dart' show ExamLiveSettingsApi, LiveSettings, liveSettingsError;
import 'package:flutter_education_app/features/exams/hub/create/exam_audience_step.dart' show StartWhenPicker;
import 'package:flutter_education_app/features/exams/hub/tea_sections.dart' show TeaStepper;
import 'package:flutter_education_app/features/exams/workspace/frame/window_sheet.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/ws_layout.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/questions/questions_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/scheduled_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';

/// What the teacher chose: [scheduled] false = it opens the moment it is sent.
class WsPublishPlan {
  const WsPublishPlan({this.scheduled = false, this.start, this.end, this.duration});

  /// From the draft: a start still ahead proposes «في موعد»; a window that has passed is forgotten.
  factory WsPublishPlan.from(ExamDraft d, {DateTime? now}) {
    final at = now ?? DateTime.now().toUtc();
    final start = d.startsAt != null && d.startsAt!.isAfter(at) ? d.startsAt : null;
    final end = d.endsAt != null && d.endsAt!.isAfter(at) ? d.endsAt : null;
    return WsPublishPlan(scheduled: start != null, start: start, end: end, duration: d.durationMinutes);
  }

  final bool scheduled;
  final DateTime? start, end;

  /// Minutes per student; null = until the exam closes.
  final int? duration;

  DateTime? get opensAt => scheduled ? start : null;

  WsPublishPlan copyWith({bool? scheduled, DateTime? Function()? start, DateTime? Function()? end, int? Function()? duration}) => WsPublishPlan(
        scheduled: scheduled ?? this.scheduled,
        start: start == null ? this.start : start(),
        end: end == null ? this.end : end(),
        duration: duration == null ? this.duration : duration(),
      );
}

Map<String, dynamic> wsPublishBody(ExamDraft d, WsPublishPlan p) {
  final out = wsMoveBody(version: d.version, start: d.startsAt, end: d.endsAt, newStart: p.opensAt, newEnd: p.end);
  if (d.durationMinutes != p.duration) out['duration_minutes'] = p.duration;
  return out.isEmpty ? out : {...out, 'expected_version': d.version};
}

/// Empty = it can be sent.
List<String> wsPublishProblems(ExamView v, WsPublishPlan p, {DateTime? now}) {
  final at = now ?? DateTime.now().toUtc();
  return [
    for (final b in publishBlockers(v)) if (b.code != 'duration_required') b.text,
    if (p.scheduled && p.start == null)
      xw('xw_p_pick_start')
    else if (p.scheduled && !p.start!.isAfter(at))
      xw('xw_p_start_past')
    else
      ?wsMoveProblem(start: p.opensAt, end: p.end, duration: p.duration, now: at),
  ];
}

Future<String?> runWsPublish(ExamDraft d, WsPublishPlan p, {ExamAuthoringApi? api, ExamLiveSettingsApi? settings}) async {
  final authoring = api ?? ExamAuthoringApi();
  final body = wsPublishBody(d, p);
  if (body.isNotEmpty) {
    final EngineResult r = await (settings ?? ExamLiveSettingsApi()).save(d.id!, body);
    if (!r.ok) {
      await _reread(d, authoring);
      return liveSettingsError(r);
    }
    final s = LiveSettings.fromJson(r.map);
    d
      ..version = s.version
      ..startsAt = s.startsAt
      ..endsAt = s.endsAt
      ..durationMinutes = s.durationMinutes;
  }
  final r = await authoring.lifecycle(d.id!, ExamAction.publish);
  if (r.ok) return null;
  await _reread(d, authoring);
  // the answer was lost, not the publish
  return d.status == 'published' ? null : authoringError(r);
}

/// After a refusal or a lost answer: what the server holds now. Unreadable = the draft stays as it was.
Future<void> _reread(ExamDraft d, ExamAuthoringApi api) async {
  final r = await api.exam(d.id!);
  if (!r.ok) return;
  final e = ExamDraft.fromJson(r.map);
  d
    ..version = e.version
    ..status = e.status
    ..startsAt = e.startsAt
    ..endsAt = e.endsAt
    ..durationMinutes = e.durationMinutes;
}

/// True once the exam is sent.
Future<bool> openWsPublish(BuildContext context, ExamWsContext ws) async {
  final view = wsExamView(ws.facts.exam.raw);
  if (view == null) return false;
  final sent = await showAppSheet<bool>(
      context, (_) => WsPublishSheet(view: view, paper: ws.paperMode, students: ws.board?.rows.length, now: ws.now, onSend: (p) => runWsPublish(view.exam, p)));
  // a refused publish may have saved the times: read the exam again either way
  await ws.refresh();
  if (sent != true) return false;
  showAppNotice(xw(ws.paperMode ? 'xw_p_ready_print' : 'xw_p_sent'));
  return true;
}

class WsPublishSheet extends StatefulWidget {
  const WsPublishSheet({super.key, required this.view, this.paper = false, this.students, required this.onSend, this.now});
  final ExamView view;
  final bool paper;
  final int? students;
  final Future<String?> Function(WsPublishPlan plan) onSend;
  final DateTime? now;

  @override
  State<WsPublishSheet> createState() => _WsPublishSheetState();
}

class _WsPublishSheetState extends State<WsPublishSheet> {
  static const _step = 5;
  late WsPublishPlan _plan = WsPublishPlan.from(widget.view.exam, now: widget.now);
  String? _error;

  void _set(WsPublishPlan p) => setState(() {
        _plan = p;
        _error = null;
      });

  Future<void> _send() async {
    final bad = wsPublishProblems(widget.view, _plan, now: widget.now);
    if (bad.isNotEmpty) return setState(() => _error = bad.join('\n'));
    final err = await widget.onSend(_plan);
    if (!mounted) return;
    if (err != null) return setState(() => _error = err);
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.view;
    final missing = wsMissingAnswers(v);
    final n = widget.students ?? 0;
    final dur = _plan.duration;
    return AppSheetContent(
      icon: Icons.send_rounded,
      title: xw(widget.paper ? 'xw_act_prepare_print' : 'xw_act_publish'),
      subtitle: [wsQuestionsLine(v), if (n > 0) xwCount(n, 'xw_n_students')].join(' · '),
      footer: AppButton.hot(
        key: const ValueKey('xw.p.send'),
        label: xw(widget.paper
            ? 'xw_act_prepare_print'
            : _plan.scheduled
                ? 'xw_p_schedule'
                : 'xw_p_send_now'),
        icon: widget.paper ? Icons.print_outlined : Icons.send_rounded,
        expand: true,
        onPressed: _send,
      ),
      children: [
        StartWhenPicker(scheduled: _plan.scheduled, onChanged: (v) => _set(_plan.copyWith(scheduled: v))),
        AppSpace.gapMd,
        WsWindowFields(
          showStart: _plan.scheduled,
          start: _plan.start,
          end: _plan.end,
          onStart: (s) => _set(_plan.copyWith(start: () => s, end: s == null ? null : () => wsShiftedEnd(start: _plan.start, end: _plan.end, newStart: s))),
          onEnd: (e) => _set(_plan.copyWith(end: () => e)),
        ),
        AppSpace.gapMd,
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: [
          Text(xw('xw_s_duration'), style: AppType.row(context)),
          TeaStepper(
            valueKey: const ValueKey('xw.p.duration'),
            value: dur == null ? xw('xw_p_no_duration') : xwCount(dur, 'xw_n_minutes_plain'),
            width: AppTouch.min * 2,
            label: xw('xw_s_duration'),
            less: xw('xw_less'),
            more: xw('xw_more_time'),
            onMinus: dur == null ? null : () => _set(_plan.copyWith(duration: () => dur <= _step ? null : dur - _step)),
            onPlus: () => _set(_plan.copyWith(duration: () => (dur ?? 0) + _step)),
          ),
        ]),
        if (missing > 0) ...[AppSpace.gapMd, WsNote(text: xwCount(missing, 'xw_p_missing'))],
        if (_error != null) ...[AppSpace.gapSm, WsFormError(_error!, key: const ValueKey('xw.p.error'))],
      ],
    );
  }
}
