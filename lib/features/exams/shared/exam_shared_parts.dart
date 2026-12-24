// One exam shared by several courses (SHARED_EXAM_PLAN §4): the chip, the sheet it opens, the picker of the
// courses and the results filter. Plain values only: no provider, no request (the screens that use them own those).
import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart';

/// «اختبار مشترك»: a dense brand badge; tapping it ([onTap]) opens the course list.
class SharedExamChip extends StatelessWidget {
  const SharedExamChip({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final label = t('اختبار مشترك', 'Shared exam');
    final badge = AppStatusBadge(label: label, tone: AppTone.brand, icon: Icons.hub_outlined, dense: true);
    if (onTap == null) return badge;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: InkWell(borderRadius: BorderRadius.circular(AppRadius.chip), onTap: onTap, child: badge),
      ),
    );
  }
}

/// The body of the chip's drawer: the course titles, the home course first; a student sees only their own and
/// «ودورات أخرى» when the exam is on more ([total] larger than [courses]).
class SharedCoursesSheet extends StatelessWidget {
  const SharedCoursesSheet({super.key, required this.courses, this.total});

  final List<SharedCourse> courses;
  final int? total;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hidden = (total ?? courses.length) - courses.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final course in courses)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
            child: Row(children: [
              Icon(course.home ? Icons.home_work_outlined : Icons.menu_book_outlined, size: AppIconSize.sm, color: c.primary),
              const SizedBox(width: AppSpace.xs),
              Expanded(child: Text(course.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.body(context))),
              if (course.home) ...[
                const SizedBox(width: AppSpace.xs),
                Flexible(child: AppStatusBadge(label: t('الدورة الأساسية', 'Home course'), tone: AppTone.brand, dense: true)),
              ],
            ]),
          ),
        if (hidden > 0)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs),
            child: Text(t('ودورات أخرى ($hidden)', 'and $hidden other courses'), style: AppType.meta(context)),
          ),
      ],
    );
  }
}

/// Opens [SharedCoursesSheet] in the end-edge drawer.
Future<void> showSharedCoursesSheet(BuildContext context, SharedInfo info) => showAppDrawer<void>(
  context,
  title: sharedSheetTitle(info.total),
  icon: Icons.hub_outlined,
  builder: (_) => SharedCoursesSheet(courses: info.ordered, total: info.total),
);

/// The wizard step and the hub drawer: a checkbox list of the candidate courses. The home course is first, ticked and
/// locked; a search narrows the list; the line under it counts the ticked ones. A column (the caller scrolls it).
class SharedCoursesPicker extends StatefulWidget {
  const SharedCoursesPicker({
    super.key,
    required this.courses,
    required this.homeId,
    required this.selected,
    required this.onChanged,
    this.max = kExamSharedMaxCourses,
    this.lockHome = true,
  });

  final List<SharedCourse> courses;
  final int homeId;

  /// The wizard keeps the course it was opened on ticked; an existing exam's drawer does not (no course is special,
  /// any one may be taken off while one stays, owner 2026-12-23).
  final bool lockHome;

  /// The ticked ids (the home course counts as ticked either way).
  final Set<int> selected;
  final ValueChanged<Set<int>> onChanged;
  final int max;

  @override
  State<SharedCoursesPicker> createState() => _SharedCoursesPickerState();
}

class _SharedCoursesPickerState extends State<SharedCoursesPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final w = widget;
    final all = [
      ...w.courses.where((x) => x.id == w.homeId),
      ...w.courses.where((x) => x.id != w.homeId),
    ];
    final q = _q.trim().toLowerCase();
    final shown = q.isEmpty ? all : all.where((x) => (w.lockHome && x.id == w.homeId) || x.title.toLowerCase().contains(q)).toList();
    final ticked = w.lockHome ? {...w.selected, w.homeId} : {...w.selected};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSearchField(hint: t('دوّر في الدورات', 'Search courses'), dense: true, onChanged: (v) => setState(() => _q = v)),
        const SizedBox(height: AppSpace.xs),
        for (final course in shown)
          _PickRow(
            course: course,
            home: w.lockHome && course.id == w.homeId,
            checked: ticked.contains(course.id),
            onTap: () => w.onChanged(toggleSharedCourse(ticked, w.homeId, course.id, max: w.max, lockHome: w.lockHome).ids),
          ),
        const SizedBox(height: AppSpace.xs),
        Text(
          countText(ticked.length, ar1: 'دورة واحدة محددة', ar2: 'دورتان محددتان', arFew: '{n} دورات محددة', arMany: '{n} دورة محددة', en1: '1 course selected', en: '{n} courses selected'),
          style: AppType.meta(context).copyWith(color: c.primary),
        ),
      ],
    );
  }
}

class _PickRow extends StatelessWidget {
  const _PickRow({required this.course, required this.home, required this.checked, required this.onTap});

  final SharedCourse course;
  final bool home, checked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: checked,
      enabled: !home,
      label: course.title,
      excludeSemantics: true,
      child: InkWell(
        onTap: home ? null : onTap,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Row(children: [
            Checkbox(value: checked, onChanged: home ? null : (_) => onTap()),
            Expanded(child: Text(course.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.body(context))),
            if (home) ...[
              const SizedBox(width: AppSpace.xs),
              Flexible(child: AppStatusBadge(label: t('الدورة الأساسية', 'Home course'), tone: AppTone.brand, dense: true)),
            ],
          ]),
        ),
      ),
    );
  }
}

/// «كل الدورات» + one chip per linked course, scrolling sideways; [selectedId] null = all. Draw it only for a shared exam.
class ResultCourseFilter extends StatelessWidget {
  const ResultCourseFilter({super.key, required this.courses, required this.selectedId, required this.onSelect});

  final List<SharedCourse> courses;
  final int? selectedId;
  final ValueChanged<int?> onSelect;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        AppChip(label: t('كل الدورات', 'All courses'), selected: selectedId == null, onTap: () async => onSelect(null)),
        for (final course in courses) ...[
          const SizedBox(width: AppSpace.xs),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 240),
            child: AppChip(label: course.title, selected: selectedId == course.id, onTap: () async => onSelect(course.id)),
          ),
        ],
      ]),
    );
  }
}
