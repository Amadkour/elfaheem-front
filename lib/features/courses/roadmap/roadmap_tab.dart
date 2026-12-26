// lib/features/courses/roadmap/roadmap_tab.dart
//
// The course page's "Path" tab (D-120) for the student's course details and the teacher's studio — personal
// accounts on personal courses only (the caller decides whether the tab exists, the server answers 403 otherwise):
//
//   student   the path (what they took before · You are here · the next courses in order with their
//             prerequisites) · "Enroll in the whole path" · the teacher's own picks, as a list of their own
//   teacher   the path edited in place (roadmap_editor.dart); without the right to edit, or on a shared link, "Edit path" · the same path with drafts marked · an empty state that invites
//             them to add the next courses
//
// Loaded when the tab is first built (GET /api/v1/roadmap/courses/{id}); [RoadmapTabContent] draws plain values.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_share_sheet.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/auth/auth_provider.dart' show MyAuthProvider;
import 'package:flutter_education_app/features/home/student/models.dart' show CourseSummary;
import 'package:flutter_education_app/features/courses/course_price_tag.dart' show coursePriceLabel;
import 'package:flutter_education_app/features/courses/course_space/course_space.dart';
import 'package:flutter_education_app/features/courses/roadmap/roadmap_api.dart';
import 'package:flutter_education_app/features/courses/roadmap/roadmap_editor.dart';
import 'package:flutter_education_app/features/courses/roadmap/roadmap_path.dart';

/// The signed-in account may have a roadmap (not an organization account; the server checks again).
bool roadmapAllowedHere(BuildContext context) {
  String? role;
  try {
    role = Provider.of<MyAuthProvider>(context, listen: false).currentUser?.role;
  } catch (_) {}
  return !roadmapOrgAccount(role);
}

/// The tab, or null when the path is switched off.
CourseSpaceTab? courseRoadmapTab({
  required int courseId,
  required bool staff,
  required ValueChanged<RmCourse> onOpenCourse,
  VoidCallback? onEnrollAll,
  List<CourseSummary> teacherPicks = const [],
  ValueChanged<CourseSummary>? onOpenPick,
  RoadmapLesson? nextLesson,
}) {
  if (roadmapOff(kRoadmapPathKey)) return null;
  return CourseSpaceTab(
    id: kRoadmapTab,
    label: t('المسار', 'Path'),
    icon: Icons.route_rounded,
    builder: (_) => CourseRoadmapBody(
      courseId: courseId,
      staff: staff,
      onOpenCourse: onOpenCourse,
      onEnrollAll: onEnrollAll,
      teacherPicks: teacherPicks,
      onOpenPick: onOpenPick,
      nextLesson: nextLesson,
    ),
  );
}

class CourseRoadmapBody extends StatefulWidget {
  const CourseRoadmapBody({
    super.key,
    required this.courseId,
    required this.staff,
    required this.onOpenCourse,
    this.onEnrollAll,
    this.teacherPicks = const [],
    this.onOpenPick,
    this.nextLesson,
    this.api = const RoadmapApi(),
  });

  /// The course's next lesson (the page already loaded its sessions), drawn under "You are here".
  final RoadmapLesson? nextLesson;

  final int courseId;
  final bool staff;
  final ValueChanged<RmCourse> onOpenCourse;
  final VoidCallback? onEnrollAll;
  final List<CourseSummary> teacherPicks;
  final ValueChanged<CourseSummary>? onOpenPick;
  final RoadmapApi api;

  @override
  State<CourseRoadmapBody> createState() => _CourseRoadmapBodyState();
}

class _CourseRoadmapBodyState extends State<CourseRoadmapBody> {
  Roadmap? _r;
  String? _error;
  bool _hidden = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final r = await widget.api.roadmap(widget.courseId);
      if (mounted) setState(() => _r = r);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _hidden = roadmapHiddenError(e);
        _error = _hidden ? null : t('تعذّر تحميل المسار', 'Could not load the path');
      });
    }
  }

  void _share() => shareAppLink(context, AppLink.roadmap(widget.courseId), title: _r?.course.name ?? '', subtitle: t('مسار تعلّم', 'Learning path'));

  Future<void> _edit() async {
    final r = _r;
    if (r == null) return;
    final saved = await showRoadmapEditor(context, courseId: widget.courseId, roadmap: r, api: widget.api);
    if (saved != null && mounted) setState(() => _r = saved);
  }

  @override
  Widget build(BuildContext context) {
    final Widget child;
    final r = _r;
    if (_hidden) {
      child = AppEmpty(
        icon: Icons.route_rounded,
        title: t('المسار للحسابات الشخصية', 'Paths are for personal accounts'),
        message: t('لا يظهر المسار في حسابات المؤسسات ولا في مقرراتها.', 'Organization accounts and courses have no path.'),
      );
    } else if (r != null && widget.staff && r.canEdit) {
      // the teacher's own page edits the path in place (Tea1Class ?screen=path)
      child = RoadmapEditorSheet(
        inline: true,
        courseId: widget.courseId,
        roadmap: r,
        api: widget.api,
        onShare: roadmapOff(kShareLinksKey) ? null : _share,
        onSaved: (saved) => setState(() => _r = saved),
      );
    } else if (r != null) {
      child = RoadmapTabContent(
        roadmap: r,
        // the owner opening the public page (a share link) still gets the owner's path: their words, drafts, Edit
        staff: widget.staff || r.canEdit,
        onEdit: r.canEdit ? _edit : null,
        onShare: _share,
        onOpenCourse: widget.onOpenCourse,
        onEnrollAll: widget.onEnrollAll,
        teacherPicks: widget.teacherPicks,
        onOpenPick: widget.onOpenPick,
        nextLesson: widget.nextLesson,
      );
    } else if (_error != null) {
      child = AppEmpty(icon: Icons.cloud_off_rounded, title: _error!, actionLabel: t('إعادة المحاولة', 'Retry'), onAction: _load);
    } else {
      child = const SizedBox(height: 320, child: AppListSkeleton(items: 4));
    }
    return Padding(padding: const EdgeInsets.fromLTRB(kCourseGutter, AppSpace.md, kCourseGutter, AppSpace.md), child: child);
  }
}

/// The tab's content from plain values.
class RoadmapTabContent extends StatelessWidget {
  const RoadmapTabContent({
    super.key,
    required this.roadmap,
    required this.staff,
    required this.onOpenCourse,
    this.onEdit,
    this.onShare,
    this.onEnrollAll,
    this.teacherPicks = const [],
    this.onOpenPick,
    this.nextLesson,
  });

  final RoadmapLesson? nextLesson;
  final Roadmap roadmap;
  final bool staff;
  final VoidCallback? onEdit;

  /// Share the path's link (D-307, `/s/roadmap/<courseId>`); null hides the button.
  final VoidCallback? onShare;
  final ValueChanged<RmCourse> onOpenCourse;
  final VoidCallback? onEnrollAll;
  final List<CourseSummary> teacherPicks;
  final ValueChanged<CourseSummary>? onOpenPick;

  @override
  Widget build(BuildContext context) {
    final r = roadmap;
    final empty = r.next.isEmpty;
    final picks = staff || roadmapOff(kRoadmapTeacherPicksKey)
        ? const <CourseSummary>[]
        : [for (final p in teacherPicks) if (!r.next.any((n) => n.id == p.id) && !r.previous.any((n) => n.id == p.id)) p];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  staff ? t('مسار هذه الدورة', 'This course’s path') : t('رحلتك في هذا المسار', 'Your way through this path'),
                  style: AppType.section(context),
                ),
              ),
            ),
            if (onShare != null && !roadmapOff(kShareLinksKey))
              AppIconButton(
                key: const ValueKey('roadmap.share'),
                tooltip: t('مشاركة المسار', 'Share the path'),
                onPressed: onShare,
                icon: Icons.ios_share_rounded,
              ),
            if (onEdit != null) ...[
              const SizedBox(width: AppSpace.xxs),
              Flexible(
                child: AppButton.secondary(
                  label: t('تعديل المسار', 'Edit path'),
                  icon: Icons.edit_rounded,
                  size: AppButtonSize.sm,
                  onPressed: onEdit,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpace.xxs),
        Text(
          staff
              ? t('ما يدرسه الطالب بعد هذه الدورة، بالترتيب.', 'What a student takes after this course, in order.')
              : t('ما درسته قبله، وأين أنت، وما يأتي بعده.', 'What you took before, where you are, and what comes next.'),
          style: AppType.body(context),
        ),
        const SizedBox(height: AppSpace.lg),
        RoadmapPathView(stops: roadmapStops(r), staff: staff, onTap: onOpenCourse, lesson: staff ? null : nextLesson),
        if (empty) ...[
          const SizedBox(height: AppSpace.sm),
          if (staff)
            AppBanner(
              icon: Icons.add_road_rounded,
              text: t('أضف الدورات التي تأتي بعد هذه الدورة ليرى طلابك طريقهم.', 'Add the courses that come after this one so your students see their way.'),
              action: onEdit == null ? null : TextButton(onPressed: onEdit, child: Text(t('إضافة', 'Add'))),
            )
          else
            Text(t('لم يحدد المدرّس الخطوة التالية بعد.', 'The instructor has not set the next step yet.'),
                textAlign: TextAlign.center, style: AppType.body(context)),
        ],
        if (staff && onEdit != null && !empty && (r.course.level == null || r.course.tags.isEmpty)) ...[
          const SizedBox(height: AppSpace.sm),
          AppBanner(
            icon: Icons.sell_outlined,
            text: t('أضف مستوى الدورة وكلماتها المفتاحية ليُقترح على الطلاب المناسبين.', 'Add the course’s level and topic words so it is suggested to the right students.'),
            action: TextButton(onPressed: onEdit, child: Text(t('إضافة', 'Add'))),
          ),
        ],
        if (!staff && onEnrollAll != null && r.hasNotTaken && !roadmapOff(kRoadmapEnrollKey)) ...[
          const SizedBox(height: AppSpace.lg),
          AppButton.primary(
            label: t('اشترك في المسار كاملاً', 'Enroll in the whole path'),
            icon: Icons.route_rounded,
            expand: true,
            onPressed: onEnrollAll!,
          ),
        ],
        if (picks.isNotEmpty) ...[
          // S3: ONE suggested course, set apart by a wider gap and a dashed rail
          const SizedBox(height: AppSpace.xxl),
          Semantics(
            header: true,
            child: Text('sr_road_suggested'.tr, style: AppType.section(context)),
          ),
          const SizedBox(height: AppSpace.sm),
          _DashedRail(child: _PickRow(course: picks.first, onTap: onOpenPick == null ? null : () => onOpenPick!(picks.first))),
        ],
      ],
    );
  }
}

/// A dashed rail beside [child]: the road to a course that is only a suggestion.
class _DashedRail extends StatelessWidget {
  const _DashedRail({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      ExcludeSemantics(
        child: SizedBox(
          width: AppSpace.sm,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < 4; i++) ...[
              Container(width: AppBorder.focus, height: AppSpace.xs, color: c.divider),
              const SizedBox(height: AppSpace.xxs),
            ],
          ]),
        ),
      ),
      const SizedBox(width: AppSpace.xs),
      Expanded(child: child),
    ]);
  }
}

class _PickRow extends StatelessWidget {
  const _PickRow({required this.course, this.onTap});

  final CourseSummary course;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ParentComponent(
      featureKey: 'roadmap.course_card',
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.xs),
        child: Material(
          color: c.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.card),
            side: BorderSide(color: c.divider, width: AppBorder.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.primary),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm - 2),
                child: Row(
                  children: [
                    Icon(Icons.auto_awesome_rounded, size: AppIconSize.md, color: appInk(context, c.primary)),
                    const SizedBox(width: AppSpace.sm - 2),
                    Expanded(
                      child: Text(course.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
                    ),
                    const SizedBox(width: AppSpace.xs),
                    Text(
                      course.sellsByPackage
                          ? packageCoursePriceLabel(course.currency, course.finalPrice, bookingClosed: course.bookingClosed)
                          : coursePriceLabel(course.currency, course.finalPrice),
                      style: AppType.meta(context).copyWith(fontWeight: FontWeight.w500),
                    ),
                    Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textLight),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
