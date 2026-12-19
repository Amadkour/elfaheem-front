// «إعادة فتح الاختبار» (exams redesign P6, DESIGN T11): `GET …/reopen-preview` fills it, `POST …/reopen` answers it.
//
//   ReopenPanel        plain values: the same round (refused with its reason and «اسحب النموذج أولًا» while the model
//                      answer is out) or a new round (name, who sat it before, the closing time, shuffle, and what
//                      happens to whoever has not finished). Pops a [ReopenOutcome]
//   openExamReopen(…)  the flow: the preview, the panel, the withdraw link (then the preview again), the notice with
//                      «تراجع» while nobody has started the new round. A paper exam, or an engine without rounds, keeps
//                      today's plain reopen (exam_run_control.dart)
// Tests: test/org/exam_ws_reopen_test.dart, test/ui/exam_ws_reopen_layout_test.dart.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_answer_key.dart' show ExamAnswerKeyApi, KeyReleaseState;
import 'package:flutter_education_app/features/exams/exam_answer_key_send_sheet.dart' show runKeyWithdraw;
import 'package:flutter_education_app/features/exams/exam_authoring_screen.dart' show pickEngineDateTime;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart';
import 'package:flutter_education_app/features/exams/exam_rounds.dart';
import 'package:flutter_education_app/features/exams/exam_run_control.dart' show ExamRunInfo, ReopenOutcome, examRunErrorText, examRunStale, runExamOpen;
import 'package:flutter_education_app/features/exams/workspace/sheets/ws_sheet_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

enum ReopenMode { same, newRound }

class ReopenPanel extends StatefulWidget {
  const ReopenPanel({
    super.key,
    required this.preview,
    required this.sameGuard,
    required this.newGuard,
    required this.onSubmit,
    this.onWithdraw,
    this.pickEnd,
    this.now,
  });

  final ReopenPreview preview;

  /// `ExamWsGuards.canReopenContinue` / `canReopenNewRound` of this preview.
  final Guard sameGuard, newGuard;
  final Future<EngineResult> Function(ReopenChoice choice) onSubmit;

  /// «اسحب النموذج أولًا»; null hides the link.
  final VoidCallback? onWithdraw;

  /// The closing time's picker (tests: a fake).
  final Future<DateTime?> Function(BuildContext context, DateTime? current)? pickEnd;
  final DateTime? now;

  @override
  State<ReopenPanel> createState() => _ReopenPanelState();
}

class _ReopenPanelState extends State<ReopenPanel> {
  ReopenPreview get p => widget.preview;

  /// The server's suggestion is picked when it is allowed, else whichever is.
  late ReopenMode? _mode = widget.newGuard.allowed && (p.suggest == 'new_round' || !widget.sameGuard.allowed)
      ? ReopenMode.newRound
      : (widget.sameGuard.allowed ? ReopenMode.same : null);
  final _label = TextEditingController();
  late bool _shuffle = p.leakRisk;
  bool _retake = false, _submitUnfinished = false, _busy = false;

  /// Needed when the window is over: a week from now on the hour, so one tap opens it; the row changes it.
  late DateTime? _end = p.needsEnd ? _inAWeek(widget.now ?? DateTime.now().toUtc()) : null;
  static DateTime _inAWeek(DateTime now) => DateTime.utc(now.year, now.month, now.day + 7, now.hour + 1);
  String? _error;

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  bool get _endOk => _end == null ? !p.needsEnd : _end!.isAfter(widget.now ?? DateTime.now().toUtc());
  bool get _ready => !_busy && _mode != null && _endOk;

  ReopenChoice get _choice => _mode == ReopenMode.newRound
      ? ReopenChoice.newRound(
          label: _label.text, retake: _retake, submitUnfinished: p.unfinished > 0 && _submitUnfinished, endsAt: _end, shuffle: _shuffle)
      : ReopenChoice.continued(endsAt: _end);

  Future<void> _submit() async {
    final choice = _choice;
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await widget.onSubmit(choice);
    if (!mounted) return;
    if (r.ok || examRunStale(r)) {
      Navigator.of(context).pop(ReopenOutcome(choice, r));
      return;
    }
    setState(() {
      _busy = false;
      _error = Guard.fromCode(r.code)?.reason ?? examRunErrorText(r);
    });
  }

  Future<void> _pickEnd() async {
    final v = await (widget.pickEnd ?? pickEngineDateTime)(context, _end);
    if (v != null && mounted) setState(() => _end = v);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final same = widget.sameGuard;
    final newRound = _mode == ReopenMode.newRound;
    final students = xwCount(p.students, 'xw_p6_n_students');
    final keyOut = same.code == 'key_released';
    return AppSheetContent(
      icon: Icons.replay_rounded,
      title: xw('xw_p6_reopen_title'),
      subtitle: xwFill('xw_p6_reopen_sub', {'round': roundName(p.currentRound, p.roundLabel), 'n': students}),
      footer: WsSheetButtons(
        primary: (expand) => AppButton.hot(
            key: const ValueKey('xw.reopen.submit'),
            label: xw(newRound ? 'xw_p6_reopen_go_new' : 'xw_p6_reopen_go_same'),
            icon: Icons.replay_rounded,
            busy: _busy,
            expand: expand,
            onPressed: _ready ? _submit : null),
        secondary: (expand) => AppButton.secondary(
            key: const ValueKey('xw.reopen.cancel'),
            label: xw('xw_p6_cancel'),
            expand: expand,
            onPressed: _busy ? null : () => Navigator.of(context).pop()),
      ),
      children: [
        Text(xw('xw_p6_reopen_how'), style: AppType.bodyStrong(context)),
        AppSpace.gapXs,
        WsRadioCard(
          key: const ValueKey('xw.reopen.same'),
          title: xw('xw_p6_reopen_same'),
          line: same.allowed ? xw('xw_p6_reopen_same_line') : (keyOut ? xwFill('xw_p6_reopen_same_key', {'n': students}) : same.reason),
          badge: same.allowed && p.suggest == 'continue' ? xw('xw_p6_suggested') : null,
          enabled: same.allowed,
          selected: _mode == ReopenMode.same,
          onTap: () => setState(() => _mode = ReopenMode.same),
          link: keyOut && widget.onWithdraw != null ? wsFixLabel(WsFix.withdrawKey) : null,
          onLink: _busy ? null : widget.onWithdraw,
        ),
        AppSpace.gapXs,
        WsRadioCard(
          key: const ValueKey('xw.reopen.new'),
          title: xw('xw_p6_reopen_new'),
          line: widget.newGuard.allowed ? xw('xw_p6_reopen_new_line') : widget.newGuard.reason,
          badge: widget.newGuard.allowed && p.suggest == 'new_round' ? xw('xw_p6_suggested') : null,
          enabled: widget.newGuard.allowed,
          selected: newRound,
          onTap: () => setState(() => _mode = ReopenMode.newRound),
        ),
        if (newRound) ...[AppSpace.gapSm, _newRound(context)] else if (p.needsEnd && _mode != null) ...[AppSpace.gapSm, _endRow(context)],
        if (_end != null && !_endOk) ...[
          AppSpace.gapXs,
          Text(roundCodeText('bad_ends_at')!, style: AppType.meta(context).copyWith(color: c.kit.error.ink)),
        ],
        if (_error != null) ...[
          AppSpace.gapSm,
          WsNote(key: const ValueKey('xw.reopen.error'), icon: Icons.error_outline_rounded, text: _error!, tone: c.kit.error),
        ],
      ],
    );
  }

  Widget _endRow(BuildContext context) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: AppButton.secondary(
          key: const ValueKey('xw.reopen.end'),
          label: _end != null
              ? xwFill('xw_p6_reopen_closes', {'when': '${AppTime.date(_end!, pattern: 'EEEE d MMMM')} ${AppTime.time(_end!)}'})
              : xw(p.needsEnd ? 'xw_p6_reopen_pick_end' : 'xw_p6_reopen_end_optional'),
          icon: Icons.schedule_rounded,
          size: AppButtonSize.sm,
          onPressed: _busy ? null : _pickEnd,
        ),
      );

  Widget _newRound(BuildContext context) {
    final c = context.colors;
    return AppCard(
      variant: AppCardVariant.flat,
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppField(
            key: const ValueKey('xw.reopen.label'),
            controller: _label,
            label: xw('xw_p6_reopen_name'),
            hint: roundName(p.currentRound + 1),
            enabled: !_busy),
        AppSpace.gapMd,
        Text(xw('xw_p6_reopen_before'), style: AppType.bodyStrong(context)),
        AppSpace.gapXs,
        WsRadioCard(
          key: const ValueKey('xw.reopen.retake.no'),
          title: xw('xw_p6_reopen_before_no'),
          line: xw('xw_p6_reopen_before_no_line'),
          selected: !_retake,
          onTap: () => setState(() => _retake = false),
        ),
        AppSpace.gapXs,
        WsRadioCard(
          key: const ValueKey('xw.reopen.retake.yes'),
          title: xw('xw_p6_reopen_before_yes'),
          line: xw('xw_p6_reopen_before_yes_line'),
          selected: _retake,
          onTap: () => setState(() => _retake = true),
        ),
        if (p.unfinished > 0) ...[
          AppSpace.gapMd,
          Text(xwCount(p.unfinished, 'xw_p6_reopen_unfinished'), style: AppType.bodyStrong(context)),
          AppSpace.gapXs,
          WsRadioCard(
              key: const ValueKey('xw.reopen.unfinished.keep'),
              title: xw('xw_p6_reopen_unfinished_keep'),
              selected: !_submitUnfinished,
              onTap: () => setState(() => _submitUnfinished = false)),
          AppSpace.gapXs,
          WsRadioCard(
              key: const ValueKey('xw.reopen.unfinished.submit'),
              title: xw('xw_p6_reopen_unfinished_submit'),
              selected: _submitUnfinished,
              onTap: () => setState(() => _submitUnfinished = true)),
        ],
        AppSpace.gapMd,
        _endRow(context),
        AppSwitchTile(
            key: const ValueKey('xw.reopen.shuffle'),
            title: xw('xw_p6_reopen_shuffle'),
            subtitle: p.keyReleased ? xw('xw_p6_reopen_shuffle_why') : null,
            value: _shuffle,
            onChanged: _busy ? null : (v) => setState(() => _shuffle = v)),
        if (p.unpublishedGraded > 0 && !p.published) ...[
          AppSpace.gapXs,
          WsNote(icon: Icons.info_outline_rounded, text: xw('xw_p6_reopen_unpublished'), tone: c.kit.primaryTone),
        ],
      ]),
    );
  }
}

/// T11 end to end; true when the exam changed. [onChanged] runs again after «تراجع».
Future<bool> openExamReopen(
  BuildContext context, {
  required ExamWsFacts facts,
  required Future<void> Function() onChanged,
  ExamRoundsApi? api,
  ExamAnswerKeyApi? keys,
  Future<DateTime?> Function(BuildContext context, DateTime? current)? pickEnd,
  DateTime? now,
}) async {
  final rounds = api ?? ExamRoundsApi();
  Future<bool> plain() => runExamOpen(context, ExamRunInfo.fromAllExam(facts.exam), api: rounds, onChanged: onChanged, pickEnd: pickEnd);
  if (facts.paper) return plain();
  final r = await rounds.reopenPreview(facts.id);
  if (!context.mounted) return false;
  if (!r.ok) {
    if (r.unavailable) return plain();
    showAppNotice(examRunErrorText(r), error: true);
    return false;
  }
  final preview = ReopenPreview.fromJson(r.map);
  final guards = ExamWsGuards(facts, now: now);
  var withdraw = false;
  final done = await showWsSheet<ReopenOutcome>(
      context,
      (sheet) => ReopenPanel(
            preview: preview,
            sameGuard: guards.canReopenContinue(preview),
            newGuard: guards.canReopenNewRound(preview),
            onSubmit: (c) => rounds.reopen(facts.id, c),
            pickEnd: pickEnd,
            now: now,
            onWithdraw: () {
              withdraw = true;
              Navigator.of(sheet).pop();
            },
          ));
  if (!context.mounted) return false;
  if (withdraw) {
    if (!await runKeyWithdraw(context, examId: facts.id, api: keys ?? ExamAnswerKeyApi(), all: true)) return false;
    await onChanged();
    if (!context.mounted) return true;
    // the key is in again: the same question, now with both answers open
    await openExamReopen(context,
        facts: ExamWsFacts(facts.exam, key: const KeyReleaseState()), onChanged: onChanged, api: rounds, keys: keys, pickEnd: pickEnd, now: now);
    return true;
  }
  if (done == null) return false;
  await onChanged();
  final res = done.result;
  if (!res.ok) {
    showAppNotice(examRunErrorText(res), error: true);
    return true;
  }
  final out = ReopenResult.fromJson(res.map);
  if (out.newRound) {
    showAppNotice(xwFill('xw_p6_reopen_done_new', {'round': roundName(out.round, done.choice.label)}),
        actionLabel: xw('xw_p6_undo'), onAction: () => undoExamRound(rounds, facts.id, onChanged));
  } else {
    showAppNotice(xw('xw_p6_reopen_done_same'));
  }
  return true;
}

/// «تراجع»: only while the new round has no attempt (else the server's reason).
Future<void> undoExamRound(ExamRoundsApi api, int examId, Future<void> Function() onChanged) async {
  final r = await api.undoRound(examId);
  showAppNotice(r.ok ? xw('xw_p6_undone') : examRunErrorText(r), error: !r.ok);
  if (r.ok) await onChanged();
}
