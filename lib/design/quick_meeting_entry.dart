// lib/design/quick_meeting_entry.dart
//
// QuickMeetingIcon — "Meet now" in a home header (HomeHeader.actions), next to the calendar and the bell. For
// every role but a teacher in Individual mode one tap opens an online, private meeting starting now and its
// pre-join page (startQuickMeeting in lib/features/calendar/calendar_meeting.dart, live-rooms-spec §7). In
// Organization mode the meeting belongs to the open organization. Hidden by the kill switch `live.quick_meeting`
// and for guests.
//
// A teacher in Individual mode (with `teacher.quick_live` on) gets the single live entry (R2 A2): the icon opens a
// two-entry menu, "a live class in a course" (the Go live sheet) and "a meeting outside the courses" (the quick
// meeting). While a room of mine is open the icon carries a live dot and a tap expands the room.
// [openMeetChoice] is the same choice as a sheet, for the avatar menu (no anchor there).
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../config/theme/theme_config_provider.dart';
import '../core/app_mode.dart';
import '../features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/calendar/calendar_meeting.dart' show startQuickMeeting;
import '../features/auth/auth_provider.dart';
import '../features/courses/course_scope.dart' show CourseScope;
import '../features/home/teacher/go_live.dart' show kQuickLiveFeatureKey, GoLiveSlot, GoLiveLaunch;
import '../features/home/teacher/go_live_sheet.dart' show goLiveCourseOf, goLiveSlotOf, launchGoLive, openGoLive;
import '../features/home/teacher/teacher_home_provider.dart';
import '../features/live/live_room_host.dart';
import '../utils/widget/parent_component.dart';
import 'app_kit.dart';
import 'chrome_button.dart';

/// True for a teacher in Individual mode with Go live switched on: the meet icon is a menu then.
bool _teacherChoice(BuildContext context) {
  if (AppModeController.instance.isOrg || AppConfig.disableList.contains(kQuickLiveFeatureKey)) return false;
  try {
    return Provider.of<MyAuthProvider>(context, listen: false).currentUser?.role == 'teacher';
  } catch (_) {
    return false;
  }
}

Future<void> _quickMeeting(BuildContext context) {
  final mode = AppModeController.instance;
  return startQuickMeeting(context, orgId: mode.isOrg ? mode.currentOrgId : null);
}

/// "A live class in a course": waits for the home data, then opens the Go live sheet (a live slot of mine goes
/// straight back into its room).
Future<void> _liveInCourse(BuildContext context) async {
  final auth = context.read<MyAuthProvider>();
  final home = context.read<TeacherHomeProvider>();
  await home.ensureLoaded(auth.currentUser?.id);
  if (!context.mounted) return;
  final m = AppModeController.instance;
  final scope = CourseScope.forMode(isOrg: m.isOrg, orgId: m.currentOrgId);
  final courses = home.homeCourses.where((c) => scope.matches(c.org)).toList();
  final live = home.schedule.where((s) => s.isLive && s.sessionId != null).firstOrNull;
  if (live != null) {
    final slot = goLiveSlotOf(live);
    await launchGoLive(context, GoLiveLaunch(sessionId: live.sessionId!, courseId: live.courseId, title: live.courseName, startsAt: slot.startsAt, endsAt: slot.endsAt));
  } else {
    await openGoLive(
      context,
      courses: [for (final x in courses) goLiveCourseOf(x)],
      slots: <GoLiveSlot>[for (final s in home.schedule) goLiveSlotOf(s)],
    );
  }
  home.refreshSilently();
}

/// The two choices as a sheet (the avatar menu's "meet" entry). Anything but a teacher in Individual mode starts
/// the quick meeting at once.
Future<void> openMeetChoice(BuildContext context) async {
  if (!_teacherChoice(context)) return _quickMeeting(context);
  if (LiveRoomHost.isOpen) {
    LiveRoomHost.expand();
    return;
  }
  final pick = await showAppSheet<int>(
    context,
    (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
      _ChoiceRow(Icons.cast_for_education_rounded, _liveTitle, _liveHint, () => Navigator.of(ctx).pop(0)),
      _ChoiceRow(Icons.video_call_rounded, _meetTitle, _meetHint, () => Navigator.of(ctx).pop(1)),
    ]),
  );
  if (!context.mounted || pick == null) return;
  await (pick == 0 ? _liveInCourse(context) : _quickMeeting(context));
}

String get _liveTitle => t('حصة مباشرة في دورة', 'A live class in a course');
String get _liveHint => t('يُدعى طلاب الدورة', 'The course students are invited');
String get _meetTitle => t('اجتماع خارج الدورات', 'A meeting outside the courses');
String get _meetHint => t('رابط تشاركه مع من تشاء', 'A link you share with anyone');

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow(this.icon, this.title, this.hint, this.onTap);
  final IconData icon;
  final String title;
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.primary),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.sm),
          child: Row(children: [
            Icon(icon, color: c.primary),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                Text(hint, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.textMedium)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class QuickMeetingIcon extends StatefulWidget {
  const QuickMeetingIcon({super.key});

  @override
  State<QuickMeetingIcon> createState() => _QuickMeetingIconState();
}

class _QuickMeetingIconState extends State<QuickMeetingIcon> {
  bool _busy = false;

  Future<void> _run(Future<void> Function(BuildContext) go) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await go(context);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final choice = _teacherChoice(context);
    final label = choice ? t('بث مباشر أو اجتماع', 'Go live or meet') : t('اجتماع مباشر الآن', 'Meet now');
    final Widget button;
    if (!choice) {
      button = ChromeIconButton(icon: Icons.video_call_rounded, label: label, onTap: () => _run(_quickMeeting), busy: _busy);
    } else {
      button = ListenableBuilder(
        listenable: LiveRoomHost.listenable,
        builder: (context, _) => MenuAnchor(
          alignmentOffset: const Offset(0, AppSpace.xxs),
          menuChildren: [
            _item(Icons.cast_for_education_rounded, _liveTitle, _liveHint, () => _run(_liveInCourse)),
            _item(Icons.video_call_rounded, _meetTitle, _meetHint, () => _run(_quickMeeting)),
          ],
          builder: (context, controller, _) => Stack(clipBehavior: Clip.none, children: [
            ChromeIconButton(
              icon: Icons.video_call_rounded,
              label: label,
              busy: _busy,
              onTap: () {
                if (LiveRoomHost.isOpen) return LiveRoomHost.expand();
                controller.isOpen ? controller.close() : controller.open();
              },
            ),
            if (LiveRoomHost.isOpen)
              PositionedDirectional(
                top: AppSpace.xs,
                end: AppSpace.xs,
                child: IgnorePointer(
                  child: DecoratedBox(
                    key: const ValueKey('meet_live_dot'),
                    decoration: BoxDecoration(color: context.colors.live, shape: BoxShape.circle),
                    child: const SizedBox.square(dimension: AppSpace.sm),
                  ),
                ),
              ),
          ]),
        ),
      );
    }
    return ParentComponent(featureKey: 'live.quick_meeting', child: button);
  }

  Widget _item(IconData icon, String title, String hint, VoidCallback onTap) {
    final c = context.colors;
    return MenuItemButton(
      style: MenuItemButton.styleFrom(minimumSize: const Size(AppTouch.primary * 4, AppTouch.primary)),
      leadingIcon: Icon(icon, color: c.primary),
      onPressed: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        Text(hint, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.textMedium)),
      ]),
    );
  }
}
