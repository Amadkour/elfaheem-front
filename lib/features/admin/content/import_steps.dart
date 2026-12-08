// lib/features/admin/content/import_steps.dart — the parts every "import from a file" page shares: the games questions
// (games/admin/v4/import_wizard.dart) and the content manager's banks (content_import_page.dart).
//
//   BankImportFlow     the State mixin: save the template, pick a file, the trial run (nothing is saved), the real one
//                      after a confirmation
//   ImportStepCard     a numbered step
//   ImportTemplateStep / ImportFileStep / ImportResultStep / ImportDoneCard   the steps over plain values
//   ImportOutcome      what a run answered, the trial and the real one alike; its rows are already in words
library;

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../admin_money_p8.dart' show p8SaveBytes;

const List<String> kImportFormats = ['xlsx', 'csv', 'json'];
const _mimes = {'csv': 'text/csv', 'json': 'application/json', 'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'};

/// [errors]: the sheet row and its problem in words.
typedef ImportOutcome = ({int rows, int ok, int created, int pending, List<({int row, String text})> errors});

/// [R] is the server's own answer.
mixin BankImportFlow<W extends StatefulWidget, R> on State<W> {
  String format = kImportFormats.first;
  bool downloading = false, checking = false, committing = false;
  String? fileName;
  Uint8List? _bytes;
  bool get hasFile => _bytes != null;

  /// The trial run, then the real one.
  R? report, done;

  /// What the page brings.
  bool get readyToCheck => true;
  String get templateName;
  Future<Uint8List> fetchTemplate(String format);
  Future<R> sendFile(Uint8List bytes, String name, {required bool dryRun});
  String importErrorText(Object e);
  ImportOutcome outcomeOf(R r);
  void onImported() {}

  Future<void> downloadTemplate() async {
    setState(() => downloading = true);
    try {
      final f = format;
      await p8SaveBytes(await fetchTemplate(f), '$templateName.$f', mime: _mimes[f]!);
      showAppNotice('cm_imp_template_saved'.tr);
    } catch (e) {
      showAppNotice(importErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => downloading = false);
    }
  }

  Future<void> pickFile() async {
    try {
      final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: kImportFormats);
      if (f == null) return;
      await takeFile(f.name, await f.readAsBytes());
    } catch (_) {
      showAppNotice('cm_imp_pick_failed'.tr, error: true);
    }
  }

  /// The chosen file: checked at once, nothing is saved.
  Future<void> takeFile(String name, Uint8List bytes) async {
    if (!mounted) return;
    setState(() {
      fileName = name;
      _bytes = bytes;
      report = null;
      done = null;
    });
    await checkFile();
  }

  Future<void> checkFile() async {
    final b = _bytes;
    if (!readyToCheck || b == null) return;
    setState(() => checking = true);
    try {
      final r = await sendFile(b, fileName ?? 'import.csv', dryRun: true);
      if (mounted) setState(() => report = r);
    } catch (e) {
      showAppNotice(importErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => checking = false);
    }
  }

  Future<void> commitFile() async {
    final r = report, b = _bytes;
    if (r == null || b == null) return;
    final o = outcomeOf(r);
    if (o.ok == 0) return;
    final ok = await appConfirm(
      context,
      message: (o.errors.isEmpty ? 'cm_imp_confirm' : 'cm_imp_confirm_skip')
          .tr
          .replaceAll('{n}', appNumber(o.ok))
          .replaceAll('{bad}', appNumber(o.rows - o.ok)),
      confirmLabel: 'cm_add'.tr,
    );
    if (!ok || !mounted) return;
    setState(() => committing = true);
    try {
      final d = await sendFile(b, fileName ?? 'import.csv', dryRun: false);
      if (!mounted) return;
      setState(() => done = d);
      onImported();
    } catch (e) {
      showAppNotice(importErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => committing = false);
    }
  }

  void importAgain() => setState(() {
        fileName = null;
        _bytes = null;
        report = null;
        done = null;
      });
}

class ImportStepCard extends StatelessWidget {
  const ImportStepCard({super.key, required this.n, required this.title, required this.child, this.note});

  final int n;
  final String title;
  final String? note;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: AppTouch.min - AppSpace.sm,
            height: AppTouch.min - AppSpace.sm,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.primaryTint, shape: BoxShape.circle),
            child: Text(appNumber(n), style: AppType.bodyStrong(context).copyWith(color: c.primary)),
          ),
          AppSpace.gapSm,
          Expanded(child: Text(title, style: AppType.section(context))),
        ]),
        if (note != null) ...[
          AppSpace.gapXs,
          Text(note!, style: AppType.meta(context)),
        ],
        AppSpace.gapSm,
        child,
      ]),
    );
  }
}

class ImportTemplateStep extends StatelessWidget {
  const ImportTemplateStep({
    super.key,
    required this.n,
    required this.format,
    required this.onFormat,
    required this.onDownload,
    this.busy = false,
    this.note,
    this.above,
  });

  final int n;
  final String format;
  final ValueChanged<String> onFormat;
  final VoidCallback onDownload;
  final bool busy;
  final String? note;

  /// A choice the template needs first.
  final Widget? above;

  @override
  Widget build(BuildContext context) => ImportStepCard(
        n: n,
        title: 'cm_imp_template'.tr,
        note: note ?? 'cm_imp_template_d'.tr,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (above != null) ...[above!, AppSpace.gapSm],
          AppTabs(
            items: [for (final f in kImportFormats) AppTabItem(f == 'xlsx' ? 'Excel' : f.toUpperCase())],
            index: kImportFormats.indexOf(format),
            onChanged: (i) => onFormat(kImportFormats[i]),
            expand: true,
          ),
          AppSpace.gapSm,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.tonal(label: 'cm_imp_download'.tr, icon: Icons.download_rounded, busy: busy, onPressed: busy ? null : onDownload),
          ),
        ]),
      );
}

class ImportFileStep extends StatelessWidget {
  const ImportFileStep({super.key, required this.n, required this.onPick, this.fileName, this.busy = false, this.note});

  final int n;

  /// Null: a step before this one is missing ([note] says which).
  final VoidCallback? onPick;
  final String? fileName, note;
  final bool busy;

  @override
  Widget build(BuildContext context) => ImportStepCard(
        n: n,
        title: 'cm_imp_upload'.tr,
        note: note ?? appDigits('cm_imp_upload_d'.tr),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AppButton.secondary(
            key: const ValueKey('import.pick'),
            label: (fileName == null ? 'cm_imp_choose' : 'cm_imp_change').tr,
            icon: Icons.attach_file_rounded,
            busy: busy,
            onPressed: busy ? null : onPick,
          ),
          if (fileName != null) ...[
            AppSpace.gapXs,
            Text(fileName!, style: AppType.meta(context), maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ]),
      );
}

/// The trial run: how many rows are good, each bad row with its reason, and the button that really adds them.
class ImportResultStep extends StatelessWidget {
  const ImportResultStep({super.key, required this.n, required this.outcome, required this.onCommit, this.committing = false, this.pending = 0, this.preview});

  final int n;
  final ImportOutcome outcome;
  final VoidCallback onCommit;
  final bool committing;

  /// How many of the good rows will wait for a review.
  final int pending;

  /// The first good rows as they will be stored.
  final Widget? preview;

  /// How many bad rows show before "and N more".
  static const int maxErrorRows = 50;

  @override
  Widget build(BuildContext context) {
    final o = outcome;
    final shown = o.errors.take(maxErrorRows).toList();
    final danger = appToneColor(context, AppTone.danger);
    String n_(String key, int v) => key.tr.replaceAll('{n}', appNumber(v));
    return ImportStepCard(
      n: n,
      title: 'cm_imp_check'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppStatusBadge(label: n_('cm_imp_rows', o.rows)),
          AppStatusBadge(label: n_('cm_imp_ok', o.ok), tone: AppTone.success, icon: Icons.check_rounded),
          if (o.errors.isNotEmpty) AppStatusBadge(label: n_('cm_imp_bad', o.rows > o.ok ? o.rows - o.ok : o.errors.length), tone: AppTone.danger),
        ]),
        if (o.ok > 0 && pending > 0) ...[
          AppSpace.gapXs,
          Text(n_('cm_imp_pending', pending), style: AppType.body(context)),
        ],
        if (o.errors.isNotEmpty) ...[
          AppSpace.gapSm,
          Text('cm_imp_errors'.tr, style: AppType.bodyStrong(context)),
          for (final e in shown)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(n_('cm_imp_row', e.row), style: AppType.row(context).copyWith(color: danger), softWrap: false),
                AppSpace.gapSm,
                Expanded(child: Text(e.text, style: AppType.body(context))),
              ]),
            ),
          if (o.errors.length > shown.length) Text(n_('cm_imp_more', o.errors.length - shown.length), style: AppType.meta(context)),
          AppSpace.gapXs,
          Text('cm_imp_fix'.tr, style: AppType.meta(context)),
        ],
        if (preview != null) ...[AppSpace.gapSm, preview!],
        AppSpace.gapMd,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.primary(
            key: const ValueKey('import.commit'),
            label: n_('cm_imp_commit', o.ok),
            icon: Icons.playlist_add_check_rounded,
            busy: committing,
            onPressed: o.ok == 0 || committing ? null : onCommit,
          ),
        ),
      ]),
    );
  }
}

class ImportDoneCard extends StatelessWidget {
  const ImportDoneCard({super.key, required this.outcome, required this.onAgain});

  final ImportOutcome outcome;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) => AppCard(
        highlight: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.check_circle_rounded, color: appToneColor(context, AppTone.success)),
            AppSpace.gapXs,
            Expanded(child: Text('cm_imp_done'.tr.replaceAll('{n}', appNumber(outcome.created)), style: AppType.section(context))),
          ]),
          if (outcome.pending > 0) ...[
            AppSpace.gapXs,
            Text('cm_imp_done_pending'.tr.replaceAll('{n}', appNumber(outcome.pending)), style: AppType.body(context)),
          ],
          AppSpace.gapMd,
          AppButton.tonal(label: 'cm_imp_again'.tr, onPressed: onAgain),
        ]),
      );
}
