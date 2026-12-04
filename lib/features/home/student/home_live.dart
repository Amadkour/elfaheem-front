// lib/features/home/student/home_live.dart — the home's "Live now" banner, wired (student · instructor · org member).
//
//   HomeLiveNow(rooms:, now:)    the live banner over MeHomeService.liveNow (or the given rooms), each Join in the
//                                redesign's words (ادخل الحصة / ادخل الاجتماع, S-A2): one card per room
//                                I'm invited to that is live — Join opens the pre-join page, where the person
//                                presses Join (D-106: never by itself). It appears and leaves on its own: the service
//                                reloads the home on `session_live` / `meeting_live` (no timer, no extra request on
//                                open or pull-to-refresh).
//   joinHomeLiveRoom(context, r) a course session → openCourseLiveRoom · a meeting → openMeetingRoom
//   homeLiveItemsOf(context, …)  MeLiveRoom → HomeLiveItem (plain values; layout / render tests)
//
// Kill switch: a session room hides with `live_sessions` (the course page's live entries hide with it too).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/home/me_home.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_live.dart' show AppLiveBanner;
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/design/home_kit.dart';
import 'package:flutter_education_app/features/calendar/calendar_models.dart' show CalEvent;
import 'package:flutter_education_app/utils/widget/app_network_image.dart';
import 'package:flutter_education_app/features/calendar/calendar_api.dart' show RemoteCalendarApi;
import 'package:flutter_education_app/features/calendar/calendar_meeting.dart' show openMeetingRoom;
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/courses/student/details/course_live_join.dart';
import 'package:flutter_education_app/utils/widget/app_navigator.dart';

/// The feature key that hides a course session's live entries.
const kLiveSessionsFeatureKey = 'live_sessions';

/// Into the room of [r]: its pre-join page (camera / microphone check, then the person presses Join, D-106).
Future<void> joinHomeLiveRoom(BuildContext context, MeLiveRoom r) async {
  if (GuestState.active) return;
  if (r.isMeeting) {
    await openMeetingRoom(
      context,
      api: const RemoteCalendarApi(),
      meeting: {
        'id': r.id,
        'title': r.title,
        'mode': 'online',
        'is_owner': false,
        'owner': {'name': ?r.hostName},
      },
      canRecord: false,
      isHost: false,
    );
    return;
  }
  await openCourseLiveRoom(
    context,
    sessionId: r.id,
    courseId: r.courseId ?? 0,
    sessionName: r.title.isEmpty ? null : r.title,
    hostName: r.hostName,
  );
}

/// A tap on the card itself: the course page (session) · the calendar on that meeting.
void openHomeLiveRoom(BuildContext context, MeLiveRoom r) {
  if (r.isMeeting) {
    Navigator.of(context).pushNamed('/calendar', arguments: {'meeting_id': r.id, 'org_id': ?r.orgId});
  } else if (r.courseId != null) {
    AppNavigator.openCourse(r.courseId!);
  }
}

/// The rooms as banner items (the kill switch applied).
List<HomeLiveItem> homeLiveItemsOf(
  BuildContext context,
  List<MeLiveRoom> rooms, {
  void Function(MeLiveRoom r)? onJoin,
  void Function(MeLiveRoom r)? onOpen,
}) => [
  for (final r in rooms)
    if (r.isMeeting || !AppConfig.disableList.contains(kLiveSessionsFeatureKey))
      HomeLiveItem(
        title: r.title,
        kindLabel: (r.isMeeting ? 'home_live_meeting' : 'sa_live_class').tr, // redesign vocabulary: حصة, never جلسة
        subtitle: r.subtitle,
        hostName: r.hostName,
        hostImageUrl: r.hostImageUrl,
        startedAt: r.startedAt,
        actionLabel: (r.isMeeting ? 'sa_live_join_meeting' : 'sa_live_join_class').tr, // ادخل الاجتماع / ادخل الحصة
        onJoin: () => onJoin == null ? joinHomeLiveRoom(context, r) : onJoin(r),
        onOpen: () => onOpen == null ? openHomeLiveRoom(context, r) : onOpen(r),
      ),
];

/// The banner over [rooms], or — null — over MeHomeService.liveNow (listened: it updates by itself). [orgId] keeps
/// only that organization's meetings and the personal course sessions out (Organization mode).
class HomeLiveNow extends StatelessWidget {
  const HomeLiveNow({super.key, this.rooms, this.now, this.orgId, this.padding = const EdgeInsets.symmetric(horizontal: 20)});
  final List<MeLiveRoom>? rooms;
  final DateTime? now;
  final int? orgId;
  final EdgeInsetsGeometry padding;

  List<MeLiveRoom> _scoped(List<MeLiveRoom> all) => orgId == null ? all : [for (final r in all) if (r.orgId == orgId) r];

  Widget _banner(BuildContext context, List<MeLiveRoom> all) =>
      HomeLiveBanner(items: homeLiveItemsOf(context, _scoped(all)), now: now, padding: padding);

  @override
  Widget build(BuildContext context) {
    if (rooms != null) return _banner(context, rooms!);
    final svc = MeHomeService.instance;
    return ListenableBuilder(listenable: svc, builder: (context, _) => _banner(context, svc.liveNow));
  }
}

/// The host's initial without a title ("أ. ماجد الشهري" → "م", "Dr. Mona" → "M").
String studentHostInitial(String? name) {
  final words = (name ?? '').trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty && !w.endsWith('.')).toList();
  return words.isEmpty ? '' : words.first.characters.first.toUpperCase();
}

/// The student home's live banner (StuHome .sh-live): per room "Live, for 12 minutes" in the tag, the title, "with
/// Mr. Majed Al-Shehri, 50 minutes" (the class's length from today's events), the host's initial, ONE Join. The kill
/// switch and the taps are [homeLiveItemsOf]'s. [now] is the home's clock (UTC).
class StudentLiveNow extends StatelessWidget {
  const StudentLiveNow({super.key, required this.rooms, required this.now, this.today = const []});

  final List<MeLiveRoom> rooms;
  final DateTime now;

  /// Today's events: a running one of the same course gives the class's length.
  final List<CalEvent> today;

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final r in rooms)
        if (r.isMeeting || !AppConfig.disableList.contains(kLiveSessionsFeatureKey)) r,
    ];
    if (shown.isEmpty) return const SizedBox.shrink();
    final sep = AppConfig.lang == 'ar' ? '، ' : ', ';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < shown.length; i++) ...[
        if (i > 0) const SizedBox(height: AppSpace.xs),
        Builder(builder: (context) {
          final r = shown[i];
          final since = r.startedAt == null ? null : now.difference(r.startedAt!).inMinutes.clamp(0, 24 * 60);
          final ev = today
              .where((e) => r.courseId != null && e.courseId == r.courseId && !e.start.isAfter(now) && e.end.isAfter(now))
              .firstOrNull;
          final length = ev?.end.difference(ev.start).inMinutes;
          final host = (r.hostName ?? '').trim();
          final sub = [
            if (host.isNotEmpty) 'home_live_with'.tr.replaceAll('{name}', host),
            if (length != null && length > 0) studentMinutes(length),
          ].join(sep);
          final kind = (r.isMeeting ? 'home_live_meeting' : 'sa_live_class').tr;
          return AppLiveBanner(
            index: i,
            title: r.title.isEmpty ? kind : r.title,
            subtitle: sub.isEmpty ? null : sub,
            tag: since == null ? null : 'sa_live_since'.tr.replaceAll('{t}', studentMinutes(since)),
            host: r.hostImageUrl != null && r.hostImageUrl!.startsWith('http')
                ? AppNetworkImage(url: r.hostImageUrl!, width: AppDashSize.ringSm, height: AppDashSize.ringSm)
                : null,
            hostInitial: studentHostInitial(host.isEmpty ? r.title : host),
            actionLabel: (r.isMeeting ? 'sa_live_join_meeting' : 'sa_live_join_class').tr,
            onAction: () => joinHomeLiveRoom(context, r),
            onTap: () => openHomeLiveRoom(context, r),
          );
        }),
      ],
    ]);
  }
}

/// "12 دقيقة" / "12 min" with Arabic's number forms.
String studentMinutes(int n) =>
    countText(n, ar1: 'دقيقة', ar2: 'دقيقتين', arFew: '{n} دقائق', arMany: '{n} دقيقة', en1: '1 min', en: '{n} min');
