// lib/features/games/admin/v4/import_wizard.dart — Games v4 T66: the question import wizard (CONTRACT §10).
// Four plain steps on one page: 1 pick the subject, 2 download the template (CSV / XLSX / JSON, one type or all),
// 3 upload the filled file (the server checks it without saving: a dry run), 4 read the row errors and add the good
// rows. Rows of a subject that requires review land as "pending review", the others as drafts.
// The steps and the flow are admin/content/import_steps.dart (shared with the content manager's banks).
// `ImportWizardBody` is the plain-values body (the layout test); `GamesImportPage` wires it to the server.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/admin/admin_page.dart';
import 'package:flutter_education_app/features/admin/content/import_steps.dart';
import 'package:flutter_education_app/features/games/admin/v4/items_api.dart' show itemFieldName, itemWhyText;
import 'package:flutter_education_app/features/games/admin/v4/items_review_api.dart';

class GamesImportPage extends StatefulWidget {
  const GamesImportPage({super.key, this.api});
  final ItemsReviewApi? api;

  @override
  State<GamesImportPage> createState() => _GamesImportPageState();
}

class _GamesImportPageState extends State<GamesImportPage> with BankImportFlow<GamesImportPage, ImportReport> {
  late final ItemsReviewApi _api = widget.api ?? ItemsReviewApi();
  List<GameSubjectRow>? _subjects;
  String? _loadError;
  int? _subjectId;
  String? _type; // null = every type

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final s = await _api.subjects();
      if (mounted) setState(() => _subjects = s);
    } catch (e) {
      if (mounted) setState(() => _loadError = reviewErrorText(e));
    }
  }

  @override
  bool get readyToCheck => _subjectId != null;
  @override
  String get templateName => 'questions-${_type ?? 'all'}-template';
  @override
  Future<Uint8List> fetchTemplate(String format) => _api.template(type: _type, format: format);
  @override
  Future<ImportReport> sendFile(Uint8List bytes, String name, {required bool dryRun}) => _api.import(_subjectId!, bytes, name, dryRun: dryRun);
  @override
  String importErrorText(Object e) => reviewErrorText(e);
  @override
  ImportOutcome outcomeOf(ImportReport r) => _outcome(r);

  @override
  Widget build(BuildContext context) {
    return AdminPage(
      helpPageId: 'admin.games.import',
      width: AppWidth.reading,
      title: t('استيراد أسئلة', 'Import questions'),
      subtitle: t('أضف عشرات الأسئلة دفعة واحدة من ملف.', 'Add many questions at once from a file.'),
      icon: Icons.upload_file_rounded,
      onRefresh: _load,
      body: ListView(
        padding: AdminPage.bodyPadding(context),
        children: [
          ImportWizardBody(
            subjects: _subjects,
            loadError: _loadError,
            subjectId: _subjectId,
            type: _type,
            format: format,
            downloading: downloading,
            fileName: fileName,
            checking: checking,
            committing: committing,
            report: report,
            done: done,
            onSubject: (v) => setState(() {
              _subjectId = v;
              report = null;
              done = null;
              if (hasFile) checkFile();
            }),
            onType: (v) => setState(() => _type = v),
            onFormat: (v) => setState(() => format = v),
            onDownload: downloadTemplate,
            onPick: pickFile,
            onCommit: commitFile,
            onAgain: importAgain,
            onRetry: _load,
          ),
        ],
      ),
    );
  }
}

ImportOutcome _outcome(ImportReport r) => (
      rows: r.rows,
      ok: r.ok,
      created: r.created,
      pending: r.pending,
      errors: [for (final e in r.errors) (row: e.row, text: e.field.isEmpty ? itemWhyText(e.why) : '${itemFieldName(e.field)}: ${itemWhyText(e.why)}')],
    );

/// The wizard over plain values. [subjects] null = loading.
class ImportWizardBody extends StatelessWidget {
  const ImportWizardBody({
    super.key,
    required this.subjects,
    required this.subjectId,
    required this.type,
    required this.format,
    required this.onSubject,
    required this.onType,
    required this.onFormat,
    required this.onDownload,
    required this.onPick,
    required this.onCommit,
    required this.onAgain,
    this.onRetry,
    this.loadError,
    this.downloading = false,
    this.fileName,
    this.checking = false,
    this.committing = false,
    this.report,
    this.done,
  });

  final List<GameSubjectRow>? subjects;
  final String? loadError;
  final int? subjectId;
  final String? type;
  final String format;
  final bool downloading;
  final String? fileName;
  final bool checking;
  final bool committing;
  final ImportReport? report;
  final ImportReport? done;
  final ValueChanged<int?> onSubject;
  final ValueChanged<String?> onType;
  final ValueChanged<String> onFormat;
  final VoidCallback onDownload;
  final VoidCallback onPick;
  final VoidCallback onCommit;
  final VoidCallback onAgain;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final subs = subjects;
    if (loadError != null && subs == null) {
      return AppEmpty(icon: Icons.cloud_off_rounded, title: loadError!, actionLabel: t('إعادة المحاولة', 'Try again'), onAction: onRetry);
    }
    if (subs == null) return const AppListSkeleton();
    GameSubjectRow? subject;
    for (final s in subs) {
      if (s.id == subjectId) subject = s;
    }
    final gap = const SizedBox(height: AppSpace.md);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ImportStepCard(
        n: 1,
        title: t('اختر المادة', 'Pick the subject'),
        child: AppPicker<int>(
          label: t('المادة', 'Subject'),
          value: subjectId,
          options: {for (final s in subs) s.id: gameSubjectName(s)},
          onChanged: onSubject,
          hint: t('اختر المادة', 'Choose a subject'),
        ),
        note: subject == null
            ? null
            : subject.requiresReview
                ? t('أسئلة هذه المادة تُحفظ «بانتظار المراجعة» حتى يعتمدها مراجع.',
                    'Questions of this subject are saved as "waiting for review" until a reviewer approves them.')
                : t('أسئلة هذه المادة تُحفظ كمسودات.', 'Questions of this subject are saved as drafts.'),
      ),
      gap,
      ImportTemplateStep(
        n: 2,
        format: format,
        onFormat: onFormat,
        onDownload: onDownload,
        busy: downloading,
        above: AppPicker<String>(
          label: t('نوع السؤال', 'Question type'),
          value: type ?? '',
          options: {'': t('كل الأنواع', 'All types'), for (final k in kGameItemTypes) k: gameItemTypeName(k)},
          onChanged: (v) => onType(v == null || v.isEmpty ? null : v),
        ),
      ),
      gap,
      ImportFileStep(
        n: 3,
        fileName: fileName,
        busy: checking,
        onPick: subjectId == null ? null : onPick,
        note: subjectId == null ? t('اختر المادة أولًا.', 'Pick the subject first.') : null,
      ),
      if (report != null) ...[
        gap,
        done != null
            ? ImportDoneCard(outcome: _outcome(done!), onAgain: onAgain)
            : ImportResultStep(
                n: 4,
                outcome: _outcome(report!),
                committing: committing,
                onCommit: onCommit,
                pending: subject?.requiresReview ?? false ? (report!.pending > 0 ? report!.pending : report!.ok) : 0,
              ),
      ],
    ]);
  }
}
