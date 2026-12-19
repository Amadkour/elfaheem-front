// What a teacher may do to ONE student's attempt (exams redesign P4): let them back in, extra time, another attempt,
// cancel the attempt. The live board's student sheet and the proctor report share this file.
//
//   await runAttemptAction(context, AttemptAction.unlock, attemptId: 12, name: 'سارة')   → true when the server did it
//
// Each asks for a reason (the server refuses an empty one: 422 `reason_required`) with ready-made ones to tap, sends from
// inside the sheet and shows a refusal there (Guard.fromCode first, then the engine's words).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show authoringError;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show EngineResult;
import 'package:flutter_education_app/features/exams/exam_live_settings.dart' show liveSettingsCodeText;
import 'package:flutter_education_app/features/exams/proctor/proctor_api.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

enum AttemptAction { unlock, extra, retry, cancel }

String attemptActionLabel(AttemptAction a) => xw(switch (a) {
      AttemptAction.unlock => 'xw_p4_unlock',
      AttemptAction.extra => 'xw_p4_extra',
      AttemptAction.retry => 'xw_p4_retry',
      AttemptAction.cancel => 'xw_p4_void',
    });

IconData attemptActionIcon(AttemptAction a) => switch (a) {
      AttemptAction.unlock => Icons.lock_open_rounded,
      AttemptAction.extra => Icons.more_time_rounded,
      AttemptAction.retry => Icons.replay_rounded,
      AttemptAction.cancel => Icons.block_rounded,
    };

/// A refusal in words.
String wsErrorText(EngineResult r) => Guard.fromCode(r.code)?.reason ?? liveSettingsCodeText(r.code) ?? authoringError(r);

const kExtraMinuteChoices = [5, 10, 15, 30];

/// The server takes 1 to 600 minutes.
const kExtraMinutesMax = 600;

Future<bool> runAttemptAction(BuildContext context, AttemptAction a, {required int attemptId, required String name, ProctorApi? api}) async {
  final calls = api ?? ProctorApi();
  final done = await showAppSheet<bool>(
      context,
      (_) => AttemptActionSheet(
            action: a,
            name: name,
            onSubmit: (reason, minutes) async {
              final r = await switch (a) {
                AttemptAction.unlock => calls.unlock(attemptId, reason: reason),
                AttemptAction.extra => calls.extraTime(attemptId, minutes: minutes, reason: reason),
                AttemptAction.retry => calls.grantRetry(attemptId, reason: reason),
                AttemptAction.cancel => calls.voidAttempt(attemptId, reason: reason),
              };
              return r.ok ? null : wsErrorText(r);
            },
          ));
  if (done != true) return false;
  showAppNotice(xw(switch (a) {
    AttemptAction.unlock => 'xw_p4_done_unlock',
    AttemptAction.extra => 'xw_p4_done_extra',
    AttemptAction.retry => 'xw_p4_done_retry',
    AttemptAction.cancel => 'xw_p4_done_void',
  }));
  return true;
}

/// The question, from plain values: [onSubmit] returns the error to show, null when it worked (the sheet pops true).
class AttemptActionSheet extends StatefulWidget {
  const AttemptActionSheet({super.key, required this.action, required this.name, required this.onSubmit});
  final AttemptAction action;
  final String name;
  final Future<String?> Function(String reason, int minutes) onSubmit;

  @override
  State<AttemptActionSheet> createState() => _AttemptActionSheetState();
}

class _AttemptActionSheetState extends State<AttemptActionSheet> {
  final _reason = TextEditingController();
  int _minutes = kExtraMinuteChoices[1];
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _error = null);
    final e = await widget.onSubmit(_reason.text.trim(), _minutes);
    if (!mounted) return;
    if (e == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final a = widget.action;
    final extra = a == AttemptAction.extra;
    final danger = a == AttemptAction.cancel;
    final ready = [
      if (danger) ...['xw_p4_r_cheat', 'xw_p4_r_test'] else ...[
        'xw_p4_r_net',
        'xw_p4_r_device',
        if (a == AttemptAction.unlock) 'xw_p4_r_mistake' else 'xw_p4_r_need',
      ],
    ].map(xw).toList();
    final ok = _reason.text.trim().isNotEmpty && (!extra || (_minutes >= 1 && _minutes <= kExtraMinutesMax));
    final label = extra ? xwCount(_minutes, 'xw_p4_add_n') : attemptActionLabel(a);
    return AppSheetContent(
      title: attemptActionLabel(a),
      subtitle: widget.name,
      icon: attemptActionIcon(a),
      tone: danger ? AppTone.danger : AppTone.brand,
      footer: danger
          ? AppButton.dangerFilled(key: const ValueKey('xw.p4.act.ok'), label: label, expand: true, onPressed: ok ? _send : null)
          : AppButton.primary(key: const ValueKey('xw.p4.act.ok'), label: label, expand: true, onPressed: ok ? _send : null),
      children: [
        Text(
            xw(switch (a) {
              AttemptAction.unlock => 'xw_p4_unlock_line',
              AttemptAction.extra => 'xw_p4_extra_line',
              AttemptAction.retry => 'xw_p4_retry_line',
              AttemptAction.cancel => 'xw_p4_void_line',
            }),
            style: AppType.body(context).copyWith(color: c.textMedium)),
        AppSpace.gapMd,
        if (extra) ...[WsMinutes(value: _minutes, onChanged: (m) => setState(() => _minutes = m)), AppSpace.gapMd],
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final r in ready) AppChip(label: r, selected: _reason.text.trim() == r, onTap: () => setState(() => _reason.text = r)),
        ]),
        AppSpace.gapSm,
        AppField(
          key: const ValueKey('xw.p4.act.reason'),
          controller: _reason,
          label: xw('xw_p4_reason'),
          helper: xw('xw_p4_reason_hint'),
          required: true,
          onChanged: (_) => setState(() {}),
        ),
        if (_error != null) ...[AppSpace.gapSm, WsSheetError(_error!)],
      ],
    );
  }
}

/// 5 · 10 · 15 · 30, or any number.
class WsMinutes extends StatefulWidget {
  const WsMinutes({super.key, required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;

  @override
  State<WsMinutes> createState() => _WsMinutesState();
}

class _WsMinutesState extends State<WsMinutes> {
  late final _c = TextEditingController(text: '${widget.value}');

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final m in kExtraMinuteChoices)
            AppChip(
              label: xwCount(m, 'xw_p4_min_chip'),
              selected: widget.value == m,
              onTap: () {
                _c.text = '$m';
                widget.onChanged(m);
              },
            ),
        ]),
        AppSpace.gapSm,
        AppNumberField(
          controller: _c,
          label: xw('xw_p4_minutes'),
          min: 1,
          max: kExtraMinutesMax,
          step: 5,
          onChanged: (v) => widget.onChanged(v?.round() ?? 0),
        ),
      ]);
}

/// A refusal said on the sheet that caused it.
class WsSheetError extends StatelessWidget {
  const WsSheetError(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final tone = context.colors.kit.live;
    final ink = appInkOn(context, tone.ink, tone.tint);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpace.sm),
        decoration: BoxDecoration(color: tone.tint, borderRadius: AppRadius.controlAll),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.error_outline_rounded, size: AppIconSize.md, color: ink),
          AppSpace.gapXs,
          Expanded(child: Text(text, style: AppType.body(context).copyWith(color: ink))),
        ]),
      ),
    );
  }
}
