// lib/features/live/meeting_links_view.dart — the Links view of «جدولي» (D-2325): the person's meeting links as a
// body with no Scaffold, hero or scroll view of its own, a Column to sit inside the schedule's scroll. The same
// rooms, actions and role bodies as meeting_links_page.dart (D-307), which stays as the fallback while
// `schedule.links_tab` is off:
//   teacher — search, filters and the groups (Live now · Upcoming · Last 7 days) of rows in one card, the picked
//             room's share card beside them from 900 px (under them on a phone);
//   student — one card of link rows, today's free minutes beside it (points on only);
//   others  — the summary, filters and the card grid (1 / 2 / 3 columns).
//
// Data: ONE `GET /api/v1/me/meeting-links`, loaded when the view first builds (never from a home), reloaded on
// [MeetingLinksViewState.reload] (the page's pull-to-refresh) and the live events `meeting_live` / `session_live` /
// `calendar_updated` (no timer). Tests: test/ui/schedule_links_test.dart.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppReveal;
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/app_share_sheet.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/auth/auth_provider.dart' show MyAuthProvider;
import 'package:flutter_education_app/features/calendar/calendar_api.dart' show RemoteCalendarApi;
import 'package:flutter_education_app/features/calendar/calendar_meeting.dart' show openMeetingRoom, startQuickMeeting;
import 'package:flutter_education_app/features/courses/course_profile/course_profile_hub.dart' show CoursePageLoader;
import 'package:flutter_education_app/features/courses/student/details/course_live_join.dart' show openCourseLiveRoom;
import 'package:flutter_education_app/features/courses/student/stu_bits.dart' show StuTwoColumns;
import 'package:flutter_education_app/features/live/meeting_links.dart';
import 'package:flutter_education_app/features/live/meeting_links_parts.dart';
import 'package:flutter_education_app/features/live/teacher_links.dart';
import 'package:flutter_education_app/features/payments/points/live_plan_sheet.dart' show showLivePlanSheet;
import 'package:flutter_education_app/features/payments/points/points_api.dart' show LivePlan, PointsApi, kPointsFeatureKey;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Columns;
import 'package:flutter_education_app/utils/live_events.dart';

class MeetingLinksView extends StatefulWidget {
  const MeetingLinksView({super.key, this.api = const MeetingLinksApi(), this.role, this.plan, this.wide = false});

  final MeetingLinksApi api;

  /// Null = the signed-in person's.
  final String? role;

  /// The student's live plan (today's free minutes); null = the server's. A test gives its own.
  final Future<LivePlan> Function()? plan;

  /// The page is laid out wide (the schedule's own breakpoint); the view still measures its own width.
  final bool wide;

  @override
  State<MeetingLinksView> createState() => MeetingLinksViewState();
}

class MeetingLinksViewState extends State<MeetingLinksView> {
  MeetingLinksData? _data;
  String? _error;
  MeetingLinksFilter _filter = MeetingLinksFilter.all;
  String _query = '';

  /// The room whose link the teacher's share card shows (its key); null = the next one.
  String? _picked;
  StreamSubscription<LiveEvent>? _sub;

  /// A student's free minutes of today (the side card); null = not a student, or points are off.
  LivePlan? _plan;

  @override
  void initState() {
    super.initState();
    unawaited(reload());
    if (_role == 'student' && !AppConfig.disableList.contains(kPointsFeatureKey)) unawaited(_loadPlan());
    _sub = LiveEvents.instance.listen({LiveEvents.meetingLive, LiveEvents.sessionLive, LiveEvents.calendarUpdated}, (_) => reload());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  /// Loads the links again (the schedule's pull-to-refresh reaches it through a GlobalKey).
  Future<void> reload() async {
    try {
      final d = await widget.api.load();
      if (!mounted) return;
      setState(() {
        _data = d;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = appErrorMessage(e));
    }
  }

  Future<void> _loadPlan() async {
    try {
      final p = await (widget.plan ?? const PointsApi().livePlan)();
      if (mounted) setState(() => _plan = p);
    } catch (_) {
      // the card just stays away
    }
  }

  String? get _role => widget.role ?? Provider.of<MyAuthProvider?>(context, listen: false)?.currentUser?.role;
  bool get _meetOn => !AppConfig.disableList.contains('live.quick_meeting');

  // ── actions ────────────────────────────────────────────────────────────────
  Future<void> _copy(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    showAppNotice('sch_link_copied'.tr);
  }

  void _share(MeetingLinkItem i) => shareAppLink(context, i.link,
      title: i.title,
      subtitle: [if (i.startsAt != null) AppTime.dateTime(i.startsAt!), ?i.subtitle].join(' · '),
      hint: t('يفتحه المدعوون وطلاب الدورة بعد تسجيل الدخول. للضيوف بلا حساب استخدم رابط الضيوف.',
          'Invitees and course students open it after signing in. For guests without an account, use the guest link.'));

  void _shareGuest(MeetingLinkItem i) => showAppShareSheet(context,
      url: i.guest!.url,
      title: i.title,
      subtitle: i.startsAt == null ? null : AppTime.dateTime(i.startsAt!),
      kind: t('رابط الضيوف', 'Guest link'),
      icon: Icons.public_rounded,
      hint: i.guest!.hasPin
          ? t('أي شخص لديه الرابط ورمز PIN يمكنه طلب الدخول، دون حساب.', 'Anyone with the link and the PIN can ask to join, no account needed.')
          : t('أي شخص لديه الرابط يمكنه طلب الدخول، دون حساب.', 'Anyone with the link can ask to join, no account needed.'));

  Future<void> _open(MeetingLinkItem i) async {
    if (i.isMeeting) {
      await Navigator.of(context).pushNamed('/calendar', arguments: {'meeting_id': i.refId});
    } else if (i.courseId != null) {
      await Navigator.of(context).push(MaterialPageRoute(
        settings: RouteSettings(name: '/course-detail', arguments: i.courseId),
        builder: (_) => CoursePageLoader(courseId: i.courseId!, tab: 'sessions'),
      ));
    }
    if (mounted) unawaited(reload());
  }

  /// Into the room: a meeting's pre-join page (host or invitee), a live course session's for a student. A session I
  /// host opens in its course (Go live / Rejoin live there), so it has no Join here.
  VoidCallback? _joinOf(MeetingLinkItem i) {
    if (i.isMeeting) {
      return () async {
        await openMeetingRoom(context,
            api: const RemoteCalendarApi(),
            meeting: {
              'id': i.refId,
              'title': i.title,
              'mode': 'online',
              'is_owner': i.isHost,
              'starts_at': i.startsAt?.toIso8601String(),
              'owner': {'name': ?i.subtitle},
            },
            isHost: i.isHost);
        if (mounted) unawaited(reload());
      };
    }
    if (i.isHost || i.status != MeetingLinkStatus.live || i.courseId == null) return null;
    return () => openCourseLiveRoom(context, sessionId: i.refId, courseId: i.courseId!, sessionName: i.title);
  }

  Future<void> _meetNow() async {
    await startQuickMeeting(context);
    if (mounted) unawaited(reload());
  }

  /// What a host hands out: the active guest link wins (no account needed), else the member link.
  String _handOut(MeetingLinkItem i) => i.guest?.active == true ? i.guest!.url : i.link.url(appLinkOrigin());

  // ── states ─────────────────────────────────────────────────────────────────
  Widget _failed() => AppEmpty(
      key: const ValueKey('links.error'),
      icon: Icons.cloud_off_rounded,
      title: _error!,
      actionLabel: t('إعادة المحاولة', 'Retry'),
      onAction: reload);

  /// No rooms yet; "Meet now" under it while quick meetings are on (`links.meet_now`, as on the page).
  Widget _empty() => Column(key: const ValueKey('links.empty'), mainAxisSize: MainAxisSize.min, children: [
        AppEmpty(
          icon: Icons.link_rounded,
          title: t('لا روابط بعد', 'No links yet'),
          message: t('ستظهر هنا حصصك المباشرة واجتماعاتك القادمة، مع روابطها جاهزة للنسخ والمشاركة.',
              'Your live sessions and upcoming meetings show here, with their links ready to copy and share.'),
        ),
        if (_meetOn) ...[
          const SizedBox(height: AppSpace.sm),
          AppButton.primary(
            key: const ValueKey('links.meet_now'),
            label: t('اجتمع الآن', 'Meet now'),
            icon: Icons.video_call_rounded,
            onPressed: _meetNow,
          ),
        ],
      ]);

  Widget _nothingMatches() => AppEmpty(
        icon: Icons.filter_alt_off_rounded,
        title: t('لا شيء يطابق', 'Nothing matches'),
        message: t('جرّب تصفية أخرى أو بحثًا أقصر.', 'Try another filter or a shorter search.'),
        actionLabel: t('عرض الكل', 'Show all'),
        onAction: () => setState(() => _filter = MeetingLinksFilter.all),
      );

  // ── layout ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final role = _role;
    if (role == 'teacher') return _teacher(context, _data);
    if (role == 'student') return _student(context, _data);
    return _others(context, _data);
  }

  Widget _column(List<Widget> children) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);

  /// A teacher (redesign T1, Tea1Home?screen=meetings): the rows in one card, "Share the link" of the picked room
  /// beside them from 900 px, under them on a phone.
  Widget _teacher(BuildContext context, MeetingLinksData? d) {
    if (d == null) {
      return _column([
        AppCard(child: _error == null ? const AppListSkeleton(items: 4, padding: EdgeInsets.zero) : _failed()),
      ]);
    }
    if (d.items.isEmpty) return _column([AppCard(child: _empty())]);
    final now = DateTime.now().toUtc();
    final shown = filterMeetingLinks(d.items, _filter, _query);
    final picked = d.items.where((i) => i.key == _picked).firstOrNull ??
        d.items.where((i) => i.status == MeetingLinkStatus.scheduled && i.guest != null).firstOrNull ??
        d.items.where((i) => i.status != MeetingLinkStatus.ended).firstOrNull;
    List<MeetingLinkItem> of(MeetingLinkStatus s) => [for (final i in shown) if (i.status == s) i];
    final groups = [
      (t('مباشر الآن', 'Live now'), of(MeetingLinkStatus.live)),
      (t('القادمة', 'Upcoming'), of(MeetingLinkStatus.scheduled)),
      (appDigits(t('آخر 7 أيام', 'Last 7 days')), of(MeetingLinkStatus.ended)),
    ];
    final list = AppCard(
      padding: const EdgeInsets.all(AppSpace.md),
      child: LayoutBuilder(
        builder: (context, box) => _column([
          AppSearchField(hint: 't1_hm_links_search'.tr, onChanged: (v) => setState(() => _query = v)),
          const SizedBox(height: AppSpace.sm),
          MeetingLinksFilterBar(value: _filter, onChanged: (f) => setState(() => _filter = f)),
          if (shown.isEmpty) _nothingMatches(),
          for (final (label, items) in groups)
            if (items.isNotEmpty) ...[
              const SizedBox(height: AppSpace.md),
              Semantics(
                header: true,
                child: Text(label, style: AppType.label(context).copyWith(color: context.colors.textMedium, fontWeight: FontWeight.w600)),
              ),
              for (final i in items) ...[
                const SizedBox(height: AppSpace.sm),
                TeacherLinkRow(
                  key: ValueKey('links.card.${i.key}'),
                  item: i,
                  now: now,
                  wide: box.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= Breakpoints.mobile,
                  picked: picked?.key == i.key,
                  onPick: () => setState(() => _picked = i.key),
                  onOpen: () => _open(i),
                  onJoin: _joinOf(i),
                  onCopy: () => _copy(_handOut(i)),
                  onShare: () => i.guest?.active == true ? _shareGuest(i) : _share(i),
                ),
              ],
            ],
        ]),
      ),
    );
    return T2Columns(
      startFlex: 2,
      endFlex: 1,
      start: [list],
      end: [
        if (picked != null)
          TeacherShareCard(
            item: picked,
            url: _handOut(picked),
            now: now,
            onCopy: () => _copy(_handOut(picked)),
            onShare: () => picked.guest?.active == true ? _shareGuest(picked) : _share(picked),
          ),
      ],
    );
  }

  /// A student (redesign Stu2Schedule?screen=links): one card of the rooms, each a row with its link and the round
  /// Copy / Share buttons; today's free minutes beside it while points are on.
  Widget _student(BuildContext context, MeetingLinksData? d) {
    final now = DateTime.now().toUtc();
    final Widget body;
    if (d == null) {
      body = _error == null ? const AppListSkeleton(items: 3, padding: EdgeInsets.zero) : _failed();
    } else if (d.items.isEmpty) {
      body = _empty();
    } else {
      body = _column([
        for (final i in filterMeetingLinks(d.items, MeetingLinksFilter.all, _query)) ...[
          StuLinkRow(
            key: ValueKey('links.card.${i.key}'),
            item: i,
            url: i.link.url(appLinkOrigin()),
            now: now,
            onOpen: () => _open(i),
            onCopy: () => _copy(i.link.url(appLinkOrigin())),
            onShare: () => _share(i),
          ),
          const SizedBox(height: AppSpace.sm),
        ],
      ]);
    }
    return StuTwoColumns(
      main: [
        AppCard(
          title: t('روابطك', 'Your links'),
          action: d == null || d.items.isEmpty
              ? null
              : Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Text(
                      appDigits(countText(d.items.length,
                          ar1: 'رابط واحد', ar2: 'رابطان', arFew: '{n} روابط', arMany: '{n} رابطًا', en1: '1 link', en: '{n} links')),
                      style: AppType.meta(context)),
                ),
          child: body,
        ),
      ],
      side: [
        if (_plan case final p? when p.hasDailyCap && !p.active)
          StuMinutesCard(
            left: p.dailyLeft,
            of: p.dailyFreeMinutes,
            onMore: () async {
              if (await showLivePlanSheet(context) && mounted) unawaited(_loadPlan());
            },
          ),
      ],
    );
  }

  /// Everyone else: the summary, the search, the filters and the card grid by day.
  Widget _others(BuildContext context, MeetingLinksData? d) {
    if (d == null) return _column([_error == null ? const AppListSkeleton(items: 4, padding: EdgeInsets.zero) : _failed()]);
    if (d.items.isEmpty) return _column([const SizedBox(height: AppSpace.xl), _empty()]);
    final shown = filterMeetingLinks(d.items, _filter, _query);
    final now = DateTime.now().toUtc();
    final counts = {for (final f in MeetingLinksFilter.values) f: d.count(f)};
    final groups = <(String, List<MeetingLinkItem>, bool)>[];
    final live = shown.where((i) => i.status == MeetingLinkStatus.live).toList();
    if (live.isNotEmpty) groups.add((t('مباشر الآن', 'Live now'), live, true));
    String? day;
    for (final i in shown.where((i) => i.status == MeetingLinkStatus.scheduled)) {
      final label = i.startsAt == null ? t('بلا موعد', 'No time set') : meetingLinkDayLabel(i.startsAt!, now);
      if (label != day) {
        groups.add((label, [], false));
        day = label;
      }
      groups.last.$2.add(i);
    }
    final past = shown.where((i) => i.status == MeetingLinkStatus.ended).toList();
    if (past.isNotEmpty) groups.add((appDigits(t('آخر 7 أيام', 'Last 7 days')), past, true));

    return LayoutBuilder(builder: (context, box) {
      final cols = box.maxWidth >= 1000 ? 3 : (box.maxWidth >= 680 ? 2 : 1);
      Widget card(MeetingLinkItem i, bool showDay) => MeetingLinkCard(
            key: ValueKey('links.card.${i.key}'),
            item: i,
            now: now,
            showDay: showDay,
            onOpen: () => _open(i),
            onJoin: _joinOf(i),
            onCopy: () => _copy(i.link.url(appLinkOrigin())),
            onShare: () => _share(i),
            onCopyGuest: i.guest == null ? null : () => _copy(i.guest!.url),
            onShareGuest: i.guest == null ? null : () => _shareGuest(i),
          );
      // the view's one entrance: the first cards rise in reading order, once per visit (AppReveal caps at 8)
      var shownAt = 0;
      Widget revealed(Widget w) => AppReveal(index: shownAt++, group: 'links', child: w);
      return _column([
        MeetingLinksSummary(
          live: counts[MeetingLinksFilter.live] ?? 0,
          upcoming: counts[MeetingLinksFilter.upcoming] ?? 0,
          guestLinks: d.items.where((i) => i.guest?.active == true).length,
          onFilter: (f) => setState(() => _filter = f),
        ),
        const SizedBox(height: AppSpace.md),
        AppSearchField(
          hint: t('ابحث بالعنوان أو الدورة أو المضيف', 'Search by title, course or host'),
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: AppSpace.sm),
        MeetingLinksFilterBar(value: _filter, counts: counts, onChanged: (f) => setState(() => _filter = f)),
        const SizedBox(height: AppSpace.md),
        if (shown.isEmpty) _nothingMatches(),
        for (final (g, (label, items, showDay)) in groups.indexed) ...[
          // the editorial rhythm: more room above a day's heading than under it (the first sits close to the filters)
          Padding(
            padding: EdgeInsetsDirectional.only(top: g == 0 ? AppSpace.xs : AppSpace.lg, bottom: AppSpace.sm),
            child: Semantics(header: true, child: Text(label, style: AppType.section(context))),
          ),
          if (cols == 1)
            for (final i in items) ...[revealed(card(i, showDay)), const SizedBox(height: AppSpace.sm)]
          else
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.sm),
              child: Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
                for (final i in items)
                  SizedBox(
                    width: (box.maxWidth - AppSpace.sm * (cols - 1)) / cols,
                    child: revealed(card(i, showDay)),
                  ),
              ]),
            ),
        ],
      ]);
    });
  }
}
