// The quiet row under step 1 of the new-exam wizard (T02): «ليس اختبارًا جديدًا تمامًا؟» with three ways that are not a
// new exam written from scratch: a ready exam file (quick exam "file"), marks held in Excel (`marks_exam_sheet.dart`)
// and a copy of an earlier exam (the duplicate picker). Plain values in, callbacks out; the wizard owns what they do.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_all.dart' show AllExam, loadAllExams;
import 'package:flutter_education_app/features/exams/hub/hub_duplicate.dart' show hubCanDuplicate;
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

class CreateOtherWays extends StatelessWidget {
  const CreateOtherWays({super.key, this.onFile, this.onMarks, this.onCopy, this.fileSelected = false});

  final VoidCallback? onFile;
  final VoidCallback? onMarks;
  final VoidCallback? onCopy;
  final bool fileSelected;

  @override
  Widget build(BuildContext context) {
    if (onFile == null && onMarks == null && onCopy == null) return const SizedBox.shrink();
    final c = context.colors;
    return Container(
      key: const ValueKey('create.other_ways'),
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: c.divider, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(xw('xw_p7_not_new'), style: AppType.body(context).copyWith(color: c.textMedium)),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          if (onFile != null)
            AppChip(key: const ValueKey('create.answer.file'), label: xw('xw_p7_have_file'), icon: Icons.upload_file_rounded, selected: fileSelected, onTap: () async => onFile!()),
          if (onMarks != null)
            AppChip(key: const ValueKey('create.answer.marks'), label: xw('xw_p7_have_excel'), icon: Icons.table_chart_outlined, onTap: () async => onMarks!()),
          if (onCopy != null)
            AppChip(key: const ValueKey('create.answer.copy'), label: xw('xw_p7_copy_old'), icon: Icons.copy_rounded, onTap: () async => onCopy!()),
        ]),
      ]),
    );
  }
}

/// The exams a teacher can copy, to pick one from. Null = nothing picked.
Future<AllExam?> pickExamToCopy(BuildContext context, {Future<List<AllExam>> Function()? load}) {
  return showAppSheet<AllExam>(
    context,
    (ctx) => _CopyPicker(load: load ?? () async => (await loadAllExams(orgs: const {})).exams),
  );
}

class _CopyPicker extends StatefulWidget {
  const _CopyPicker({required this.load});
  final Future<List<AllExam>> Function() load;

  @override
  State<_CopyPicker> createState() => _CopyPickerState();
}

class _CopyPickerState extends State<_CopyPicker> {
  late final Future<List<AllExam>> _f = widget.load();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return FutureBuilder<List<AllExam>>(
      future: _f,
      builder: (ctx, snap) {
        final Widget body;
        if (snap.connectionState != ConnectionState.done) {
          body = const AppListSkeleton(items: 4);
        } else {
          final list = [for (final e in snap.data ?? const <AllExam>[]) if (hubCanDuplicate(e)) e];
          body = list.isEmpty
              ? AppEmpty(icon: Icons.copy_rounded, title: xw('xw_p7_copy_none'))
              : Column(children: [
                  for (final e in list.take(30))
                    ListTile(
                      key: ValueKey('create.copy.${e.id}'),
                      title: Text(e.displayTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.textDark)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.pop(ctx, e),
                    ),
                ]);
        }
        return AppSheetContent(title: xw('xw_p7_copy_title'), icon: Icons.copy_rounded, children: [body]);
      },
    );
  }
}
