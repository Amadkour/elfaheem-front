// lib/features/courses/projects/grading/prj_grades_export.dart — «تصدير» of the grading queue through the Export
// Studio (showAppExportSheet inside bilingualExport, docs/guides/export-studio.md): one row a student — team,
// state, submission, when, how late. The grades themselves reach the gradebook through the grades union once
// published (D-2770); this file is the grader's working list.
//
//   await showPrjGradesExport(context, api, courseId: cid, projectId: pid, title: project.title, first: queue, state: filter)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

import '../prj_api.dart';
import '../prj_models.dart';
import '../prj_texts.dart';
import 'prj_team_review.dart' show prjGradingTeamName;

/// The export of [items] (built in the current language; wrap it in [bilingualExport]).
AppTableExport prjGradesExport(List<PrjQueueItem> items, {String? title}) {
  final rows = <Map<String, dynamic>>[
    for (final it in items)
      for (final m in it.team.members.isEmpty ? const [PrjMember(id: 0, name: '—')] : it.team.members)
        {
          'team': it.team.solo ? '—' : prjGradingTeamName(it.team),
          'student': m.name,
          'state': it.state.wire,
          'submission': it.latest?.number,
          'submitted_at': it.latest?.submittedAt,
          'late_days': it.latest?.lateDays ?? 0,
        },
  ];
  final name = title?.trim() ?? '';
  return AppTableExport(
    id: 'course.project.grading',
    title: name.isEmpty ? t('تصحيح المشروع', 'Project grading') : t('تصحيح «$name»', 'Grading “$name”'),
    columns: [
      AppExportColumn('student', t('الطالب', 'Student'), locked: true, total: AppTotal.count),
      AppExportColumn('team', t('الفريق', 'Team')),
      AppExportColumn('state', t('الحالة', 'State'), type: AppColType.status, statusLabels: {
        for (final s in PrjGradeState.values) s.wire: prjGradeStateLabel(s),
      }, statusTones: const {
        'awaiting': AppStatusTone.info,
        'returned': AppStatusTone.warn,
        'graded': AppStatusTone.neutral,
        'published': AppStatusTone.good,
        'not_submitted': AppStatusTone.bad,
      }),
      AppExportColumn('submission', t('رقم التسليم', 'Submission'), type: AppColType.integer),
      AppExportColumn('submitted_at', t('وقت التسليم', 'Submitted at'), type: AppColType.dateTime),
      AppExportColumn('late_days', t('أيام التأخير', 'Days late'), type: AppColType.integer),
    ],
    rows: rows,
  );
}

/// Reads every page of the queue ([state] = the page's filter; [first] = its first page when the page has it, 50 a
/// page), then opens the Export Studio.
Future<void> showPrjGradesExport(
  BuildContext context,
  PrjApi api, {
  required int courseId,
  required int projectId,
  PrjQueue? first,
  PrjGradeState? state,
  String? title,
}) async {
  final items = <PrjQueueItem>[];
  String? cursor;
  try {
    final head = first ?? await api.grading(courseId, projectId, state: state);
    items.addAll(head.items);
    cursor = head.nextCursor;
    while (cursor != null) {
      final page = await api.grading(courseId, projectId, state: state, cursor: cursor);
      items.addAll(page.items);
      cursor = page.nextCursor;
    }
  } on ApiException catch (e) {
    showAppNotice(prjErrorMessage(e), error: true);
    return;
  }
  if (!context.mounted) return;
  await showAppExportSheet(context, bilingualExport(() => prjGradesExport(items, title: title)));
}
