// lib/features/admin/content/content_import_page.dart — fills a content bank from a file: download the template, upload
// it, read what the server would do (nothing is saved), then add the good rows. The steps and the flow are
// import_steps.dart (shared with the games import). A bad row says its field and why in words.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_error_text.dart' show contentWhyText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/hubs/admin_content.dart';

import '../adm_kit.dart';
import '../sup/sup_kit.dart';
import 'content_parts.dart';
import 'content_words.dart';
import 'import_steps.dart';

class ContentImportPage extends StatefulWidget {
  const ContentImportPage({super.key, required this.bank, this.api, this.lookups});

  final ContentBank bank;
  final AdminContentApi? api;
  final ContentLookups? lookups;

  @override
  State<ContentImportPage> createState() => ContentImportPageState();
}

class ContentImportPageState extends State<ContentImportPage> with BankImportFlow<ContentImportPage, ContentImport> {
  late final AdminContentApi _api = widget.api ?? AdminContentApi();

  @override
  String get templateName => '${contentTable(widget.bank)}-template';
  @override
  Future<Uint8List> fetchTemplate(String format) => _api.template(widget.bank, format: format);
  @override
  Future<ContentImport> sendFile(Uint8List bytes, String name, {required bool dryRun}) =>
      _api.import(widget.bank, fileName: name, bytes: bytes, dryRun: dryRun);
  @override
  String importErrorText(Object e) => contentErrorText(e);

  @override
  ImportOutcome outcomeOf(ContentImport r) => (
        rows: r.rows,
        ok: r.ok,
        created: r.created,
        pending: r.pending,
        errors: [
          for (final e in r.errors)
            (
              row: e.row,
              text: [
                if (e.field.isNotEmpty) contentFieldName(e.field),
                e.why == 'json_only' ? 'cm_json_only'.tr : contentWhyText(e.why),
              ].join(': '),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final b = widget.bank;
    final r = report, d = done;
    const gap = SizedBox(height: AppSpace.md);
    return AdmPage(
      pageKey: const ValueKey(kContentManagerFeature),
      title: 'cm_import'.tr,
      kicker: contentBankName(b),
      headline: 'cm_import_head'.tr.replaceAll('{x}', contentBankName(b)),
      subtitle: 'cm_import_line'.tr,
      helpPageId: 'admin.content_import',
      width: AppWidth.reading,
      refreshable: false,
      ride: true,
      body: ListView(padding: SupPage.bodyPadding(context), children: [
        ImportTemplateStep(
          n: 1,
          format: format,
          busy: downloading,
          note: '${'cm_imp_template_d'.tr} ${'cm_imp_h_${b.name}'.tr}',
          onFormat: (f) => setState(() => format = f),
          onDownload: downloadTemplate,
        ),
        gap,
        ImportFileStep(n: 2, fileName: fileName, busy: checking, onPick: pickFile),
        if (d != null) ...[
          gap,
          ImportDoneCard(outcome: outcomeOf(d), onAgain: importAgain),
        ] else if (r != null) ...[
          gap,
          ImportResultStep(
            n: 3,
            outcome: outcomeOf(r),
            pending: r.pending,
            committing: committing,
            onCommit: commitFile,
            preview: r.preview.isEmpty
                ? null
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('cm_imp_preview'.tr, style: AppType.bodyStrong(context)),
                    for (final x in r.preview) ...[
                      AppSpace.gapXs,
                      ContentRowTile(bank: b, row: x, names: widget.lookups),
                    ],
                  ]),
          ),
        ],
      ]),
    );
  }
}
