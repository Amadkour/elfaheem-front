// "My notebooks" (home v2): every notebook the student wrote in, one row per course, newest first. It is opened
// from the notebook button on the student's top bar and loads GET /me/notebook/summary only then, so the home
// itself asks for nothing. A row opens that course's notebook full screen (NotebookFullScreenPage).
//
// The summary carries ids only; the course names come from the home payload already in memory (MeHomeService),
// and a course the home does not list any more reads "Course".
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/home/me_home.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'notebook_api.dart';
import 'notebook_panel.dart' show kNotebookFeatureKey;
import 'notebook_workspace.dart';

/// The kill switch of the top bar's notebook button (the notebook itself is [kNotebookFeatureKey]).
const String kHomeNotebookFeatureKey = 'student_home.notebook';

bool get homeNotebookOn =>
    !AppConfig.disableList.contains(kHomeNotebookFeatureKey) && !AppConfig.disableList.contains(kNotebookFeatureKey);

void openNotebooksPage(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => const NotebooksPage()));

/// A notebook's row, as plain values.
class NotebookRow {
  const NotebookRow({required this.courseId, this.subjectId, required this.title, required this.pages, this.updatedAt});
  final int courseId;
  final int? subjectId;
  final String title;
  final int pages;
  final DateTime? updatedAt;
}

/// The rows of [items]: the ones filed under a course, newest first, named from [names] (course id → name).
List<NotebookRow> notebookRowsOf(List<NoteSummaryItem> items, Map<int, String> names, {required String fallback}) {
  final rows = [
    for (final i in items)
      if (i.courseId != null && i.pages > 0)
        NotebookRow(
          courseId: i.courseId!,
          subjectId: i.subjectId,
          title: (names[i.courseId] ?? '').trim().isNotEmpty ? names[i.courseId]!.trim() : fallback,
          pages: i.pages,
          updatedAt: i.updatedAt,
        ),
  ];
  rows.sort((a, b) => (b.updatedAt ?? DateTime(0)).compareTo(a.updatedAt ?? DateTime(0)));
  return rows;
}

class NotebooksPage extends StatefulWidget {
  const NotebooksPage({super.key, this.api});
  final NotebookApi? api;

  @override
  State<NotebooksPage> createState() => _NotebooksPageState();
}

class _NotebooksPageState extends State<NotebooksPage> {
  late final NotebookApi _api = widget.api ?? NotebookApi();
  List<NotebookRow>? _rows;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final items = await _api.summary();
      final ar = AppConfig.lang == 'ar';
      final names = {
        for (final c in MeHomeService.instance.home?.coursesProgress ?? const <MeCourseProgress>[])
          c.courseId: ar ? c.nameAr : c.nameEn,
      };
      if (mounted) setState(() => _rows = notebookRowsOf(items, names, fallback: 'nbs_course'.tr));
    } catch (e) {
      if (mounted) setState(() => _error = ApiException.from(e).message);
    }
  }

  Future<void> _open(NotebookRow r) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => NotebookFullScreenPage(courseId: r.courseId, subjectId: r.subjectId, subjectTitle: r.title),
    ));
    await NotebookApi.settled();
    if (mounted) _load(); // a page written or removed there changes the counts
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return BasePage(
      key: const ValueKey(kHomeNotebookFeatureKey),
      appBar: ScreenAppBar(title: 'nbs_title'.tr),
      child: _error != null
          ? AppEmpty(icon: Icons.cloud_off_rounded, title: _error!, actionLabel: 'retry'.tr, onAction: _load)
          : rows == null
              ? const AppListSkeleton(items: 4, withAvatar: false)
              : rows.isEmpty
                  ? AppEmpty(icon: Icons.menu_book_rounded, title: 'nbs_empty'.tr, message: 'nbs_empty_hint'.tr)
                  : NotebooksList(rows: rows, onOpen: _open),
    );
  }
}

/// The list, as plain values (what the layout harness tests).
class NotebooksList extends StatelessWidget {
  const NotebooksList({super.key, required this.rows, required this.onOpen});
  final List<NotebookRow> rows;
  final ValueChanged<NotebookRow> onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpace.md),
      itemCount: rows.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
      itemBuilder: (context, i) {
        final r = rows[i];
        final pages = countText(r.pages,
            ar1: 'صفحة واحدة', ar2: 'صفحتان', arFew: '{n} صفحات', arMany: '{n} صفحة', en1: '1 page', en: '{n} pages');
        final sub = [pages, if (r.updatedAt != null) AppTime.date(r.updatedAt!)].join(' · ');
        return AppCard(
          key: ValueKey('notebooks.row.${r.courseId}.${r.subjectId ?? 0}'),
          onTap: () => onOpen(r),
          child: Row(children: [
            const AppIconBox(icon: Icons.menu_book_rounded),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(r.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: c.textDark)),
                const SizedBox(height: AppSpace.hair),
                Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.textMedium)),
              ]),
            ),
            const SizedBox(width: AppSpace.xs),
            Icon(Icons.chevron_right_rounded, color: c.textLight),
          ]),
        );
      },
    );
  }
}
