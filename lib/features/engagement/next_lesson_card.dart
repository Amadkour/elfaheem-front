// lib/features/engagement/next_lesson_card.dart — "Ready for the next lesson?" under a game's result (V5 E4a).
//
//   GameNextLessonCard     loads the student's most recent course bookmark (GET /me/course-bookmarks?limit=1, kept
//                          for the app's run and asked again after each play) and draws [NextLessonCardView]; nothing
//                          while loading, without a bookmark or next step, for a guest, or with `course.book` off.
//   NextLessonCardView     plain values: the lesson, its course and one button.
//   openNextLesson         the course page on its lessons, the way a shared lesson link opens it.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_profile_hub.dart' show CoursePageLoader;
import 'package:flutter_education_app/features/courses/course_space/course_bookmark_api.dart' show courseBookOff;
import 'package:flutter_education_app/features/guest/guest_state.dart';

import 'engagement_api.dart';

/// Opens [courseId]'s page on its lessons (the route a shared lesson link takes, share_link_page.dart).
Future<void> openNextLesson(BuildContext context, int courseId) => Navigator.of(context).push(MaterialPageRoute<void>(
      settings: RouteSettings(name: '/course-detail', arguments: courseId),
      builder: (_) => CoursePageLoader(courseId: courseId, tab: 'sessions'),
    ));

class GameNextLessonCard extends StatefulWidget {
  const GameNextLessonCard({super.key, this.onOpen});

  /// Replaces [openNextLesson] (tests).
  final void Function(BuildContext context, int courseId)? onOpen;

  @override
  State<GameNextLessonCard> createState() => _GameNextLessonCardState();
}

class _GameNextLessonCardState extends State<GameNextLessonCard> {
  CourseShelfItem? _item;

  @override
  void initState() {
    super.initState();
    if (GuestState.active || courseBookOff()) return;
    final store = CourseBookmarksStore.instance;
    _item = store.cached(1)?.firstOrNull;
    // the card shows after a play: the bookmark may have moved since it was cached
    store.load(limit: 1, force: true).then((items) {
      if (mounted) setState(() => _item = items.firstOrNull);
    });
  }

  @override
  Widget build(BuildContext context) {
    final it = _item;
    final next = it?.mark.next;
    if (it == null || next == null || next.title.trim().isEmpty || courseBookOff()) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.md),
      child: NextLessonCardView(
        lesson: next.title,
        course: it.title,
        percent: it.percent,
        onOpen: () => (widget.onOpen ?? openNextLesson)(context, it.courseId),
      ),
    );
  }
}

class NextLessonCardView extends StatelessWidget {
  const NextLessonCardView({super.key, required this.lesson, required this.course, this.percent, this.onOpen});

  final String lesson, course;

  /// The course's progress (0-100); null hides it.
  final int? percent;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final line = [
      if (course.trim().isNotEmpty) course.trim(),
      if (percent != null) 'v5_engage_next_done'.tr.replaceAll('{p}', '$percent'),
    ].join(' · ');
    return AppCard(
      key: const ValueKey('v5.engage.next_lesson'),
      child: Row(children: [
        Container(
          width: AppTouch.min,
          height: AppTouch.min,
          decoration: BoxDecoration(color: c.primary.withValues(alpha: 0.12), borderRadius: AppRadius.cardAll),
          child: Icon(Icons.menu_book_rounded, color: c.primary, size: AppIconSize.lg),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('v5_engage_next_title'.tr.replaceAll('{title}', lesson.trim()),
                maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
            if (line.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xxs),
              Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ],
            const SizedBox(height: AppSpace.xs),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.primary(
                key: const ValueKey('v5.engage.next_lesson.open'),
                label: 'v5_engage_next_open'.tr,
                icon: Icons.play_arrow_rounded,
                onPressed: onOpen,
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}
