// lib/features/hubs/question_report.dart — "hide this question", the student's side, for every kind of question: a game
// round, a result review, a grammar exercise or test, a Quran test.
//
//   if (canHideQuestions(context)) …the button…
//   final hidden = await showHideQuestion(context, QuestionRef.game(item.id));
//   if (hidden != null) …drop every `hidden.refs` from the round and go on…
//
// The answer is null when nothing was hidden, or when it was and the student took it back. Inside a running game keep
// the clock still while it is open: `session.heldDuring(() => showHideQuestion(context, …))`. The stored offline pools
// are the API's business (question_report_api.dart). It needs the network: a failure stays in the sheet, words kept.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/utils/widget/view_as_state.dart';
import 'package:provider/provider.dart';

import 'question_report_api.dart';

export 'question_report_api.dart' show QuestionHide, QuestionRef;

/// A student's or a teacher's own account (teachers learn too), and the platform has not switched it off.
bool canHideQuestions(BuildContext context) {
  if (questionReportsOff() || ViewAsState.active) return false;
  try {
    final role = context.read<MyAuthProvider>().currentUser?.role;
    return role == 'student' || role == 'teacher';
  } catch (_) {
    return false;
  }
}

/// Opens the sheet on [question]. See the file header for the answer.
Future<QuestionHide?> showHideQuestion(BuildContext context, QuestionRef question, {QuestionReportsApi? api}) async {
  final state = HideQuestionState();
  await showAppSheet<void>(context, (_) => HideQuestionSheet(question: question, api: api, state: state));
  // closed while a call was still running: its answer counts all the same
  await state.running;
  return state.hidden;
}

/// What the sheet did, read after it closed.
class HideQuestionState {
  QuestionHide? hidden;
  Future<void>? running;
}

class HideQuestionSheet extends StatefulWidget {
  const HideQuestionSheet({super.key, required this.question, this.api, this.state});
  final QuestionRef question;
  final QuestionReportsApi? api;
  final HideQuestionState? state;

  @override
  State<HideQuestionSheet> createState() => _HideQuestionSheetState();
}

class _HideQuestionSheetState extends State<HideQuestionSheet> {
  late final QuestionReportsApi _api = widget.api ?? QuestionReportsApi();
  late final HideQuestionState _state = widget.state ?? HideQuestionState();
  final _note = TextEditingController();
  String? _reason;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() call) {
    setState(() {
      _busy = true;
      _error = null;
    });
    return _state.running = () async {
      try {
        await call();
      } catch (e) {
        _error = apiErrorText(ApiException.from(e));
      }
      _state.running = null;
      if (mounted) setState(() => _busy = false);
    }();
  }

  Future<void> _hide() => _run(() async => _state.hidden = await _api.hide(widget.question, reason: _reason!, note: _note.text));

  Future<void> _undo() => _run(() async {
        final r = await _api.undo(widget.question);
        if (r.hidden) {
          showAppNotice('hub_hide_for_all'.tr); // an admin hid it for everyone meanwhile: it stays away
        } else {
          _state.hidden = null;
          if (mounted) Navigator.of(context).pop();
          showAppNotice('hub_hide_undone'.tr);
        }
      });

  @override
  Widget build(BuildContext context) {
    final done = _state.hidden != null;
    final error = _error == null
        ? null
        : Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSpace.sm),
            child: Semantics(
              liveRegion: true,
              child: Text(_error!, style: AppType.body(context).copyWith(color: context.colors.danger)),
            ),
          );
    // a failure sits with the buttons: the body may be scrolled away from it
    Widget foot(Widget buttons) => error == null
        ? buttons
        : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [error, buttons]);
    if (done) {
      return AppSheetContent(
        key: const ValueKey('hide_question_done'),
        title: 'hub_hide_done'.tr,
        icon: Icons.visibility_off_outlined,
        footer: foot(AppButtonRow(
          primary: AppButton.primary(
              key: const ValueKey('hide_question_close'), label: 'hub_hide_go_on'.tr, onPressed: () => Navigator.of(context).pop()),
          secondary: [
            AppButton.secondary(key: const ValueKey('hide_question_undo'), label: 'hub_hide_undo'.tr, busy: _busy, onPressed: _busy ? null : _undo),
          ],
        )),
        children: [Text('hub_hide_done_sub'.tr, style: AppType.body(context))],
      );
    }
    return AppSheetContent(
      title: 'hub_hide_title'.tr,
      subtitle: 'hub_hide_sub'.tr,
      icon: Icons.visibility_off_outlined,
      footer: foot(AppButton.primary(
        key: const ValueKey('hide_question_send'),
        label: 'hub_hide_send'.tr,
        expand: true,
        busy: _busy,
        onPressed: _reason == null || _busy ? null : _hide,
      )),
      children: [
        Text('hub_hide_why'.tr, style: AppType.bodyStrong(context)),
        AppSpace.gapSm,
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
          for (final r in kQuestionReportReasons)
            AppChip(
              key: ValueKey('hide_question_$r'),
              label: 'hub_hide_r_$r'.tr,
              selected: _reason == r,
              onTap: _busy ? null : () => setState(() => _reason = r),
            ),
        ]),
        AppSpace.gapLg,
        AppField(
          controller: _note,
          label: 'hub_hide_note'.tr,
          helper: 'hub_hide_note_help'.tr,
          maxLines: 3,
          maxLength: kQuestionReportNoteMax,
          enabled: !_busy,
        ),
      ],
    );
  }
}
