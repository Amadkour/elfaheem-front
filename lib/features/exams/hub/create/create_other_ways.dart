// The quiet row under step 1 of the new-exam wizard (T02): «ليس اختبارًا جديدًا تمامًا؟» with three ways that are not a
// new exam written from scratch: a ready exam file (quick exam "file"), marks held in Excel (`marks_exam_sheet.dart`)
// and a copy of an earlier exam (the duplicate picker). Plain values in, callbacks out; the wizard owns what they do.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_all.dart' show AllExam, loadAllExams;
import 'package:flutter_education_app/features/exams/exam_all.dart' show NewExamPlace;
import 'package:flutter_education_app/features/exams/exam_all_screen.dart' show staffOrgs;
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
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: c.divider, width: AppBorder.hairline),
      ),
      // the question and its answers on one line where they fit, under it on a phone
      child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, runSpacing: AppSpace.sm, children: [
        Text(xw('xw_p7_not_new'), style: AppType.body(context).copyWith(color: c.textMedium)),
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
    (ctx) => _CopyPicker(load: load ?? () async => (await loadAllExams(orgs: staffOrgs())).exams),
  );
}

class _CopyPicker extends StatefulWidget {
  const _CopyPicker({required this.load});
  final Future<List<AllExam>> Function() load;

  @override
  State<_CopyPicker> createState() => _CopyPickerState();
}

class _CopyPickerState extends State<_CopyPicker> {
  late Future<List<AllExam>> _f = widget.load();
  String _q = '';

  /// Built at once; the rest are found by the search.
  static const int _shown = 30;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return FutureBuilder<List<AllExam>>(
      future: _f,
      builder: (ctx, snap) {
        final Widget body;
        if (snap.connectionState != ConnectionState.done) {
          body = const AppListSkeleton(items: 4);
        } else if (snap.hasError) {
          body = AppErrorState(
              key: const ValueKey('create.copy.error'), message: ApiException.from(snap.error!).message, onRetry: () {
                final again = widget.load();
                setState(() {
                  _f = again; // a block: setState refuses a closure that returns a future
                });
              });
        } else {
          final all = [for (final e in snap.data ?? const <AllExam>[]) if (hubCanDuplicate(e)) e];
          final list = [for (final e in all) if (_q.isEmpty || e.displayTitle.toLowerCase().contains(_q)) e];
          body = all.isEmpty
              ? AppEmpty(icon: Icons.copy_rounded, title: xw('xw_p7_copy_none'))
              : Column(children: [
                  if (all.length > 8) ...[
                    AppSearchField(key: const ValueKey('create.copy.search'), hint: xw('xw_p2_search_hint'), onChanged: (v) => setState(() => _q = v.trim().toLowerCase())),
                    AppSpace.gapXs,
                  ],
                  if (list.isEmpty) AppEmpty(icon: Icons.search_off_rounded, title: xw('xw_p2_none_here')),
                  for (final e in list.take(_shown))
                    ListTile(
                      key: ValueKey('create.copy.${e.id}'),
                      title: Text(e.displayTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.textDark)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.pop(ctx, e),
                    ),
                  if (list.length > _shown) Padding(padding: const EdgeInsets.all(AppSpace.sm), child: Text(xw('xw_p9_copy_more'), style: AppType.meta(context))),
                ]);
        }
        return AppSheetContent(title: xw('xw_p7_copy_title'), icon: Icons.copy_rounded, children: [body]);
      },
    );
  }
}

/// Whose marks are in the Excel file: the course, asked when the way was chosen before any course. Null = not picked.
Future<NewExamPlace?> pickMarksCourse(BuildContext context, List<NewExamPlace> courses, {Map<int, String> orgNames = const {}}) => showAppSheet<NewExamPlace>(
    context,
    (ctx) => AppSheetContent(title: xw('xw_p9_marks_course'), icon: Icons.table_chart_outlined, children: [
          for (final p in courses)
            AppTile(
              key: ValueKey('create.marks.course.${p.courseId}'),
              icon: Icons.menu_book_outlined,
              title: p.name,
              subtitle: p.orgId == null ? null : orgNames[p.orgId],
              onTap: () => Navigator.pop(ctx, p),
            ),
        ]));
