// components/sessions_section.dart
//
// The Classes tab of the teacher's course page: ONE card (CtSessionsCard) with the reorderable rows (or the skeleton /
// the first-class call to action). It is the one part of the page that reacts to nearly everything the mega
// provider does (session CRUD, live flags, material uploads), so it does its own `watch` — the hero, actions and
// side card above it never rebuild with it.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/features/courses/course_space/course_space.dart';
import 'package:flutter_education_app/features/courses/course_space/course_series_block.dart' show CourseSeriesSection;
import 'package:flutter_education_app/features/sessions/material/session_material_widget.dart';
import 'package:flutter_education_app/features/sessions/teacher/sessions_provider.dart';
import 'package:flutter_education_app/features/courses/course_space/course_teacher_sessions.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppButton, AppButtonSize, AppElevation, AppListSkeleton, AppRadius, AppSpace;
import 'package:flutter_education_app/features/sessions/teacher/components/teacher_course_parts.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/design/app_notice.dart' show showAppNotice;
import 'package:flutter_education_app/config/app_config.dart' show AppConfig, Trans;
import 'package:flutter_education_app/features/calendar/calendar_api.dart';
import 'package:flutter_education_app/features/calendar/calendar_meeting.dart'
    show calNextSensibleSlot, showMeetingForm, startQuickMeeting;
import 'package:flutter_education_app/features/payments/points/points_api.dart' show kQuickMeetingFeatureKey;
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart' show TeacherCourse;
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart' show kRecurringFeatureKey;
import 'package:flutter_education_app/features/records/course_merge_api.dart' show courseMergeOn;
import 'package:flutter_education_app/features/records/course_merge_page.dart' show openCourseMerge;
import 'package:flutter_education_app/features/courses/shared_videos/shared_videos_api.dart' show sharedVideosOn;
import 'package:flutter_education_app/features/courses/shared_videos/shared_videos_page.dart' show openSharedVideos;

/// "Merge videos" (kill switch materials.merge): the pick, the Studio, the save; a video saved in the course is a new
/// material, so the classes load again. [sessionId] (a class's ⋮ "Merge this class's videos"): that class's videos
/// are picked already, in order.
Future<void> mergeCourseVideos(BuildContext context, TeacherCourseScreenProvider provider, {int? sessionId}) async {
  if (!await openCourseMerge(context, courseId: provider.course.id, sessionId: sessionId) || !context.mounted) return;
  await provider.refresh();
  for (final s in provider.sessions) {
    if (provider.materialLoaded[s.id] ?? false) provider.fetchMaterials(s); // an open class shows the new video
  }
}

/// The meeting form with [courseId] preset and a weekly repeat on, from the next full hour. True when one was made.
/// [title]: the course's name, the series' first title (D-1661).
Future<bool> openCourseRepeatingMeeting(BuildContext context, int courseId, {String? title}) async {
  final start = calNextSensibleSlot(AppTime.toZone(DateTime.now().toUtc()));
  final r = await showMeetingForm(context, api: const RemoteCalendarApi(), start: start, courseId: courseId, title: title);
  if (r != null) showAppNotice('cal_recur_course_created'.tr);
  return r != null;
}

class TeacherSessionsBody extends StatefulWidget {
  const TeacherSessionsBody({super.key, required this.onAdd});

  final VoidCallback onAdd;

  @override
  State<TeacherSessionsBody> createState() => _TeacherSessionsBodyState();
}

class _TeacherSessionsBodyState extends State<TeacherSessionsBody> {
  /// Bumped after a repeating meeting is made, so the series block reads the course's series again.
  int _seriesReload = 0;

  /// "Meet now" is creating its meeting.
  bool _starting = false;

  Future<void> _merge(TeacherCourseScreenProvider provider) => mergeCourseVideos(context, provider);

  void _shared(TeacherCourseScreenProvider provider) {
    final c = provider.course;
    final ar = AppConfig.lang == 'ar';
    openSharedVideos(context, courseId: c.id, courseName: (ar ? c.titleAr : c.titleEn) ?? c.titleEn ?? c.titleAr ?? '');
  }

  Future<void> _repeat(TeacherCourse course) async {
    final ar = AppConfig.lang == 'ar';
    final name = (ar ? course.titleAr : course.titleEn) ?? course.titleEn ?? course.titleAr;
    if (await openCourseRepeatingMeeting(context, course.id, title: name) && mounted) setState(() => _seriesReload++);
  }

  /// An online meeting with the course's students, now (D-1723): the server invites and tells them, then the
  /// pre-join page opens (the teacher presses Join there, D-106). Recording stays off until the teacher records.
  Future<void> _meetNow(TeacherCourse course) async {
    if (_starting) return;
    setState(() => _starting = true);
    await startQuickMeeting(context, courseId: course.id);
    if (mounted) setState(() => _starting = false);
  }

  @override
  Widget build(BuildContext context) {
    final onAdd = widget.onAdd;
    final provider = context.watch<TeacherCourseScreenProvider>();
    final sessions = provider.sessions;
    final loading = sessions.isEmpty && (provider.isLoading || provider.loadingAllPage);

    final Widget body;
    if (loading) {
      body = const AppListSkeleton(items: 3, padding: EdgeInsets.zero);
    } else if (sessions.isEmpty) {
      body = TeacherSessionsEmpty(key: const ValueKey('teacher_sessions.empty'), onAdd: onAdd);
    } else {
      body = KeyedSubtree(
        key: const ValueKey('teacher_sessions.list'),
        child: Builder(
            builder: (context) {
              final shown = provider.visibleSessions;
              final states = courseTeacherStates([
                for (final s in shown) (live: s.isLiveActive, when: sessionUtc(s.scheduledAt), minutes: s.durationMinutes),
              ]);
              // re-ordering changes the course's real order → only in the "All" view
              final reorder = provider.trackFilter == 'all';
              return ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                itemCount: shown.length,
                onReorderItem: (oldIndex, newIndex) {
                  // onReorderItem already gives the final index; reorderSessions takes the old onReorder one
                  if (reorder) provider.reorderSessions(oldIndex, newIndex > oldIndex ? newIndex + 1 : newIndex);
                },
                // the dragged session floats: paper on the raised shadow (the one thing here that casts one)
                proxyDecorator: (child, _, _) => DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    boxShadow: AppElevation.of(context, 2),
                  ),
                  child: Material(
                    color: context.colors.cardBg,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    child: child,
                  ),
                ),
                itemBuilder: (ctx, i) => KeyedSubtree(
                  key: ValueKey('session_${shown[i].id}'),
                  child: SessionMaterialCard(
                    session: shown[i],
                    sessionNumber: i + 1,
                    course: provider.course,
                    isTeacher: true,
                    state: states[i],
                    liveType: provider.course.type == 'live',
                    dragIndex: reorder ? i : null,
                  ),
                ),
              );
            },
          ),
      );
    }
    final lectures = sessions.where((s) => s.track != 'section').length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(kCourseGutter, AppSpace.xs, kCourseGutter, AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // «فيديوهات مُشاركة» (G4, kill switch materials.shared_videos): the course's share links; no request until opened
          if (sharedVideosOn)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.xs),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: AppButton.secondary(
                  key: const ValueKey('course_sessions.shared_videos'),
                  label: 'sessions.shared_videos'.tr,
                  icon: Icons.link_rounded,
                  size: AppButtonSize.sm,
                  onPressed: () => _shared(provider),
                ),
              ),
            ),
          // ONE card (Tea1Course): the count, the course's online meetings (D-1725, each behind its own kill switch),
          // New class, Lectures / Sections only when the course has sections, then the rows
          CtSessionsCard(
            count: provider.sessionCount,
            onAdd: sessions.isEmpty ? null : onAdd,
            starting: _starting,
            onMeetNow: AppConfig.disableList.contains(kQuickMeetingFeatureKey) ? null : () => _meetNow(provider.course),
            onRepeating: AppConfig.disableList.contains(kRecurringFeatureKey) ? null : () => _repeat(provider.course),
            onMerge: courseMergeOn && sessions.isNotEmpty ? () => _merge(provider) : null,
            filter: provider.hasSections ? provider.trackFilter : null,
            lectures: lectures,
            sections: sessions.length - lectures,
            onFilter: provider.setTrackFilter,
            reorder: sessions.length > 1 && provider.trackFilter == 'all',
            child: body,
          ),
          // the course's meeting series with their coming dates (D-1660): meetings, not lessons, so under the list and
          // shown even while the course has no class yet
          CourseSeriesSection(
            key: const ValueKey('teacher_sessions.series'),
            courseId: provider.course.id,
            reload: _seriesReload,
            padding: const EdgeInsets.only(top: AppSpace.md),
          ),
        ],
      ),
    );
  }
}
