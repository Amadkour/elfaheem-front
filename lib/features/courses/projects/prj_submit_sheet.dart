// lib/features/courses/projects/prj_submit_sheet.dart — «سلّم المشروع» / «أعِد التسليم»: what is about to be frozen
// (files, team, the submission number, a lateness warning) and an optional note. [PrjSubmitSheet] is the plain-values
// body (the layout test pumps it); [showPrjSubmitSheet] opens it as the app's sheet. The server's refusal
// (`deadline_passed`, `team_too_small`, …) is shown inside the sheet in its own sentence, the sheet stays open.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'prj_models.dart';
import 'prj_texts.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// The sentence of [e] for a project call (ours, else the server's message).
String prjFailText(Object e) => e is ApiException ? prjErrorMessage(e) : ApiException.from(e).message;

/// Opens the sheet; resolves true after a successful submit. [submit] does the call (and may throw `ApiException`).
Future<bool?> showPrjSubmitSheet(BuildContext context, {required PrjMeUnlocked me, required Future<void> Function(String? note) submit}) =>
    showAppSheet<bool>(context, (_) => PrjSubmitSheet(me: me, submit: submit));

class PrjSubmitSheet extends StatefulWidget {
  const PrjSubmitSheet({super.key, required this.me, required this.submit, this.now});

  final PrjMeUnlocked me;
  final Future<void> Function(String? note) submit;
  final DateTime? now;

  @override
  State<PrjSubmitSheet> createState() => _PrjSubmitSheetState();
}

class _PrjSubmitSheetState extends State<PrjSubmitSheet> {
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final n = _note.text.trim();
      await widget.submit(n.isEmpty ? null : n);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = prjFailText(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.me;
    final p = me.project;
    final next = (me.latest?.number ?? 0) + 1;
    final again = next > 1;
    final due = me.dueEffective;
    final late = due != null && due.isBefore(widget.now ?? DateTime.now().toUtc());
    final blockedBy = me.canSubmit ? null : prjSubmitBlockText(me.submitBlock);
    String lateText() => switch (p.latePolicy) {
          PrjLatePolicy.penalty => _t('فات الموعد: يُقبل تسليمك مع خصم ${prjNum(p.latePenaltyPct ?? 0)}٪ لكل يوم تأخير', 'Past the deadline: your submission is accepted with ${prjNum(p.latePenaltyPct ?? 0)}% off for every late day'),
          _ => _t('فات الموعد: سيُعلَّم تسليمك متأخرًا', 'Past the deadline: your submission will be marked late'),
        };
    final team = me.team;
    return AppSheetContent(
      title: again ? _t('أعِد التسليم', 'Submit again') : _t('سلّم المشروع', 'Submit the project'),
      icon: Icons.upload_file_rounded,
      subtitle: appDigits(_t('التسليم رقم $next', 'Submission no. $next')),
      footer: AppButton.primary(
        label: again ? _t('أعِد التسليم', 'Submit again') : _t('سلّم المشروع', 'Submit the project'),
        icon: Icons.send_rounded,
        busy: _busy,
        expand: true,
        onPressed: (_busy || blockedBy != null) ? null : _go,
      ),
      children: [
        Text(
            _t('سنحفظ نسخة ثابتة من ملفات ${team == null || team.solo ? 'عملك' : 'فريقك'} الآن، ويصحّح المعلم هذه النسخة. يمكنك إعادة التسليم قبل الموعد، والأحدث هو المعتمد.',
                'We freeze a copy of ${team == null || team.solo ? 'your' : 'your team\'s'} files now and the teacher grades that copy. You can submit again before the deadline; the latest counts.'),
            style: AppType.body(context)),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppStatusBadge(label: appDigits(_t('${me.files.length} ملف', '${me.files.length} files')), icon: Icons.insert_drive_file_outlined),
          if (team != null && !team.solo)
            AppStatusBadge(label: appDigits(_t('${team.members.length} أعضاء', '${team.members.length} members')), icon: Icons.groups_rounded, tone: AppTone.brand),
        ]),
        if (late) ...[const SizedBox(height: AppSpace.sm), AppBanner(icon: Icons.schedule_rounded, text: lateText())],
        if (blockedBy != null) ...[const SizedBox(height: AppSpace.sm), AppBanner(icon: Icons.info_outline_rounded, text: blockedBy)],
        const SizedBox(height: AppSpace.md),
        AppField(controller: _note, label: _t('ملاحظة للمعلم (اختياري)', 'Note for the teacher (optional)'), maxLines: 3, maxLength: 500, enabled: !_busy),
        if (_error != null) ...[const SizedBox(height: AppSpace.xs), AppBanner(icon: Icons.error_outline_rounded, text: _error!, color: context.colors.danger)],
      ],
    );
  }
}
