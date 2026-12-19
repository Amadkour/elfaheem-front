// The exam's window, asked the same way everywhere (exams redesign P3): «يُفتح» / «يُغلق» pickers, the sheet of «غيّر
// الموعد», and (publish_sheet.dart) the «في موعد» half of «أرسله للطلاب».
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_authoring_screen.dart' show pickEngineDateTime;
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart' show TeaPick;
import 'package:flutter_education_app/features/exams/workspace/tabs/students/scheduled_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

class WsWindowFields extends StatelessWidget {
  const WsWindowFields({super.key, required this.start, required this.end, required this.onStart, required this.onEnd, this.showStart = true});
  final DateTime? start, end;
  final ValueChanged<DateTime?> onStart, onEnd;

  /// False: it opens at once, only the closing time is asked.
  final bool showStart;

  Future<void> _pick(BuildContext context, DateTime? at, ValueChanged<DateTime?> on) async {
    final v = await pickEngineDateTime(context, at);
    if (v != null) on(v);
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (showStart) ...[
          TeaPick(
            key: const ValueKey('xw.w.start'),
            label: xw('xw_w_start'),
            icon: Icons.event_rounded,
            value: start == null ? null : AppTime.dateTime(start!),
            hint: xw('xw_w_pick'),
            onTap: () => _pick(context, start, onStart)),
          AppSpace.gapSm,
        ],
        TeaPick(
            key: const ValueKey('xw.w.end'),
            label: xw('xw_w_end'),
            icon: Icons.event_busy_rounded,
            value: end == null ? null : AppTime.dateTime(end!),
            hint: xw('xw_w_no_end'),
            onTap: () => _pick(context, end ?? start, onEnd),
            onClear: () => onEnd(null)),
      ]);
}

/// Red text under a form: what is wrong, or what the server refused.
class WsFormError extends StatelessWidget {
  const WsFormError(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Text(text, style: AppType.meta(context).copyWith(color: context.colors.danger)),
      );
}

/// «غيّر الموعد»: pops true once saved. [onSave] answers the refusal's text, or null when it is saved.
class WsWindowSheet extends StatefulWidget {
  const WsWindowSheet({super.key, required this.title, this.start, this.end, this.duration, required this.confirmLabel, required this.onSave, this.now});
  final String title, confirmLabel;
  final DateTime? start, end;
  final int? duration;
  final Future<String?> Function(DateTime? start, DateTime? end) onSave;
  final DateTime? now;

  @override
  State<WsWindowSheet> createState() => _WsWindowSheetState();
}

class _WsWindowSheetState extends State<WsWindowSheet> {
  late DateTime? _start = widget.start, _end = widget.end;
  String? _error;

  Future<void> _save() async {
    final bad = wsMoveProblem(start: _start, end: _end, duration: widget.duration, now: widget.now);
    if (bad != null) return setState(() => _error = bad);
    final err = await widget.onSave(_start, _end);
    if (!mounted) return;
    if (err != null) return setState(() => _error = err);
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => AppSheetContent(
        icon: Icons.event_rounded,
        title: widget.title,
        footer: AppButton.primary(key: const ValueKey('xw.w.save'), label: widget.confirmLabel, expand: true, onPressed: _save),
        children: [
          WsWindowFields(
            start: _start,
            end: _end,
            onStart: (v) => setState(() {
              if (v != null) _end = wsShiftedEnd(start: _start, end: _end, newStart: v);
              _start = v;
              _error = null;
            }),
            onEnd: (v) => setState(() {
              _end = v;
              _error = null;
            }),
          ),
          AppSpace.gapSm,
          Text(xw('xw_w_students_told'), style: AppType.meta(context)),
          if (_error != null) ...[AppSpace.gapXs, WsFormError(_error!, key: const ValueKey('xw.w.error'))],
        ],
      );
}
