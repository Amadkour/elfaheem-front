// lib/features/profile/student_delete_sheet.dart
//
// The student's "Delete my account?" sheet (Stu2Profile sheet=delete): what goes (grades and certificates, the
// plans, the parent's reports) in three coral rows, the 14 days to change one's mind, a way to download a copy of
// one's data first, the word to type, and "Delete my account" beside "Go back". Answers true when the student
// confirmed; the caller then asks for the password (askReauth) as before.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

/// Opens the sheet; true = the student typed the word and pressed "Delete my account".
Future<bool> showStudentDeleteSheet(BuildContext context, {VoidCallback? onExport}) async {
  final ok = await showAppSheet<bool>(
    context,
    (ctx) => StudentDeleteSheet(
      onConfirm: () => Navigator.of(ctx).pop(true),
      onCancel: () => Navigator.of(ctx).pop(false),
      onExport: onExport,
    ),
  );
  return ok == true;
}

/// The sheet's content, plain values (a layout test pumps it).
class StudentDeleteSheet extends StatefulWidget {
  const StudentDeleteSheet({super.key, required this.onConfirm, required this.onCancel, this.onExport});

  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  /// "Download a copy of your data first"; null hides the link.
  final VoidCallback? onExport;

  @override
  State<StudentDeleteSheet> createState() => _StudentDeleteSheetState();
}

class _StudentDeleteSheetState extends State<StudentDeleteSheet> {
  final _word = TextEditingController();

  @override
  void initState() {
    super.initState();
    _word.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _word.dispose();
    super.dispose();
  }

  bool get _typed => _word.text.trim() == 's7f_del_word'.tr;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = c.kit.error;
    Widget loss(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm),
          child: Row(children: [
            Container(
              width: AppTouch.min,
              height: AppTouch.min,
              decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
              child: Icon(icon, size: AppIconSize.md, color: tone.ink),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: Text(text, style: AppType.bodyStrong(context))),
          ]),
        );
    return AppSheetContent(
      title: 's7f_del_title'.tr,
      tone: AppTone.danger,
      children: [
        loss(Icons.delete_outline_rounded, 's7f_del_grades'.tr),
        loss(Icons.close_rounded, 's7f_del_plans'.tr),
        loss(Icons.people_outline_rounded, 's7f_del_parent'.tr),
        const SizedBox(height: AppSpace.xxs),
        Text('s7f_del_undo'.tr, style: AppType.meta(context)),
        if (widget.onExport != null) ...[
          const SizedBox(height: AppSpace.sm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.ghost(label: 's7f_del_export'.tr, onPressed: widget.onExport),
          ),
        ],
        const SizedBox(height: AppSpace.md),
        AppField(controller: _word, label: 's7f_del_type'.tr, hint: 's7f_del_word'.tr),
        const SizedBox(height: AppSpace.md),
        LayoutBuilder(builder: (context, box) {
          final delete = AppButton.danger(
            key: const ValueKey('profile.delete_account.confirm'),
            label: 's7f_del_confirm'.tr,
            expand: true,
            dangerOutline: true,
            onPressed: _typed ? widget.onConfirm : null,
          );
          final back = AppButton.primary(label: 's7f_del_back'.tr, expand: true, onPressed: widget.onCancel);
          // the two side by side; a narrow sheet stacks them, "Go back" first
          if (box.maxWidth < 300) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              back,
              const SizedBox(height: AppSpace.xs),
              delete,
            ]);
          }
          return Row(children: [
            Expanded(child: delete),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: back),
          ]);
        }),
      ],
    );
  }
}

