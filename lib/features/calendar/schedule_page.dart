// lib/features/calendar/schedule_page.dart — THE schedule page (D-085, D-2200: a student gets the list only, no grid): "My schedule" and "My calendar" are
// one page. The student / teacher shell's Schedule tab, the top-bar calendar icon, '/calendar' (deep links,
// notification taps, AppNavigator's `calendar` / `live_lobby`) and the organization / department calendars all open it.
//
//   SchedulePage()                       everything I belong to: org timetables (with one-date changes), exams, course
//                                        live sessions, a personal course's weekly appointments, meetings
//   SchedulePage(orgId: o)               one organization (+ my personal meetings)
//   SchedulePage(deptId: d)              a department's calendar (its meetings; new ones belong to the department)
//   SchedulePage(asTab: true)            inside a role shell (no back arrow; on desktop the shell's top bar has the title)
//
//   Two tabs (D-321), the last one remembered on the device with the grid it was on:
//     Scheduled meetings (phone default): today's hero, Live now · Join on top, then what is coming by day ("Show the
//       next two weeks" reaches further); "Past and ended" flips the list to what has finished (its time passed or
//       the meeting was closed), newest first, fetched only when opened.
//     Calendar (desktop default): Day (week strip + time grid) · Week · Month (desktop: the big grid; phone, its
//       default: a month of dots + that day's list). The phone header's month title opens a mini month, "Today" jumps
//       back, a horizontal swipe moves the range on phones.
//   The desktop sidebar (both tabs): mini month (a day picked from the list opens it on the Calendar tab), up next,
//   invitations, filters. Filters: the four kinds + the organizations, as chips on phones, remembered on the device.
//   "New meeting" / "Meet now" are the primary actions.
//
//   A teacher's own schedule (W32) opens on «جدولي»: the weekly timetable of their packages (timetable/, one GET
//   /me/teacher/timetable, kept while the page lives), then «التقويم», then «القادمة». The timetable is not a CalView
//   and is never remembered; a server without it (404) leaves the other two. No Links tab: the ⋮ menu opens the links
//   page. One refresh: the shell bar's or the pushed page's header, else the hero's own (a phone's tab has no header).
//
//   Data: ONE GET /me/calendar?detail=true per visible range through CalendarStore (cached; the list and the day
//   view fetch whole weeks so switching views reuses it), plus — student / teacher only — the weekly appointments of
//   personal courses (GET /student|teacher/schedules, cached, never failing the page). Live: the store reloads on
//   `calendar_updated` / `meeting_live` / `session_live` / timetable `attention_changed`; the home's live rooms
//   (MeHomeService.liveNow, no extra request) turn rows into "Live now · Join". No polling timer (a one-minute clock
//   only redraws the "now" line).
//
// Pure parts: schedule_logic.dart; presentational parts: schedule_parts.dart, calendar_views.dart.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/home/student/home_live.dart' show studentMinutes;
import 'package:flutter_education_app/features/courses/student/stu_bits.dart' show StuTwoColumns;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/design/master_detail/entity_navigator.dart';
import 'package:flutter_education_app/features/help/help_info_button.dart' show HelpInfoButton;
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/home/me_home.dart';
import 'package:flutter_education_app/core/live/live_events_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppBreathe, AppReveal;
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/org/org_member_changes.dart' show respondToChange, undoChange;
import 'package:flutter_education_app/features/org/org_member_pages.dart' show OrgTimetableScreen;
import 'package:flutter_education_app/features/org/org_my_exams.dart' show openMyExams;
import 'package:flutter_education_app/features/courses/student/list/courses_list_screen.dart' show openExplore;
import 'package:flutter_education_app/features/courses/student/details/course_live_join.dart' show openCourseLiveRoom;
import 'package:flutter_education_app/features/home/student/home_live.dart' show joinHomeLiveRoom;
import 'package:flutter_education_app/features/calendar/student_schedule_parts.dart';
import 'package:flutter_education_app/features/home/teacher/queue_work_items.dart' show openTeacherCourseSessions;
import 'package:flutter_education_app/utils/widget/app_navigator.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_education_app/core/share/external_link.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t, asMap;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/live/meeting_links_page.dart' show MeetingLinksIcon, MeetingLinksPage, kMeetingLinksFeatureKey, kMeetingLinksRoute, openMeetingLinks;
import 'package:flutter_education_app/features/live/meeting_links.dart' show MeetingLinksApi;
import 'package:flutter_education_app/features/live/meeting_links_view.dart';
import 'package:flutter_education_app/features/calendar/schedule_links.dart';
import 'package:flutter_education_app/features/calendar/calendar_api.dart';
import 'package:flutter_education_app/features/calendar/calendar_meeting.dart';
import 'package:flutter_education_app/features/calendar/calendar_models.dart';
import 'package:flutter_education_app/features/calendar/calendar_views.dart';
import 'package:flutter_education_app/features/calendar/schedule_logic.dart';
import 'package:flutter_education_app/features/calendar/schedule_parts.dart';
import 'package:flutter_education_app/features/calendar/teacher_schedule_parts.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/features/calendar/schedule_store.dart';
import 'package:flutter_education_app/features/calendar/recurrence/series_actions.dart';
import 'package:flutter_education_app/features/payments/points/points_api.dart' show LivePlan, kQuickMeetingFeatureKey;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Columns, T2HeroScroll, T2Scope;
import 'package:flutter_education_app/features/profile/teacher/t2b_parts.dart';
import 'package:flutter_education_app/design/app_contrast.dart' show ensureContrast;
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/app_shell_nav.dart' show ShellChrome;
import 'package:flutter_education_app/features/calendar/timetable/teacher_timetable_api.dart';
import 'package:flutter_education_app/features/calendar/timetable/teacher_timetable_view.dart';

/// The width from which the page shows its sidebar (mini month, filters, up next, invitations).
const calWideBreakpoint = 1000.0;

/// The sidebar's width on a wide page.
const calSidebarWidth = 300.0;

class SchedulePage extends StatefulWidget {
  const SchedulePage({
    super.key,
    this.orgId,
    this.deptId,
    this.openMeetingId,
    this.title,
    this.asTab = false,
    this.initialView,
    this.api = const RemoteCalendarApi(),
    this.store,
    this.now,
    this.liveKeys,
    this.weeklyGet,
    this.role,
    this.initialLinks = false,
    this.linksApi,
    this.linksPlan,
    this.timetableApi = const TeacherTimetableApi(),
  });

  final int? orgId, deptId, openMeetingId;
  final String? title;
  final bool asTab;
  final CalView? initialView;
  final CalendarApi api;

  /// Tests / renders: their own cache, a fixed clock (UTC), the live rooms, the weekly appointments' GET, the role.
  final CalendarStore? store;
  final DateTime? now;
  final Set<String>? liveKeys;
  final Future<dynamic> Function(String path)? weeklyGet;
  final String? role;

  /// Opens on the meeting links (D-2325; also a pushed route's `{'tab': 'links'}` or `/meeting-links`). Not a
  /// [CalView]: never saved in [calViewPrefKey].
  final bool initialLinks;

  /// Tests / renders: the Links view's GET and the student's live plan (null: the server's).
  final MeetingLinksApi? linksApi;
  final Future<LivePlan> Function()? linksPlan;

  /// The teacher's weekly timetable (tests give their own).
  final TeacherTimetableApi timetableApi;

  @override
  State<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends State<SchedulePage> with WidgetsBindingObserver {
  CalendarStore get _store => widget.store ?? CalendarStore.instance;

  CalView? _view;

  /// The view the Calendar tab goes back to (null: its default for the width).
  CalView? _gridView;

  /// The list tab is on "Past and ended"; how many days back it has fetched (0 until it is first opened).
  bool _showPast = false;
  int _pastDays = 0;

  /// The first day of the grids; the list always starts today.
  late DateTime _anchor = calDay(_nowWall);

  /// The rolling week's first day (D-101): the focused day is its second column; kept while the focus stays inside.
  late DateTime _weekFrom = calWeekFrom(_anchor);
  late DateTime _pickerMonth = DateTime(_anchor.year, _anchor.month);
  int _agendaDays = calAgendaDays;
  CalFilters _filters = const CalFilters();
  CalChunk? _chunk;
  List<CalWeeklySlot> _weekly = const [];
  bool _loading = false, _pickerOpen = false;
  String? _error;
  int _req = 0, _slide = 0;
  Timer? _clock;

  /// The Links view is open instead of the list / grid (D-2325); its state, for the pull-to-refresh.
  bool _links = false;
  final _linksKey = GlobalKey<MeetingLinksViewState>();
  bool _routeRead = false;

  /// The teacher's timetable tab is open: the first tab on every open, unless the page was opened on a view, a meeting
  /// or the links. Only drawn for a teacher's own schedule.
  late bool _timetable = widget.initialView == null && widget.openMeetingId == null;
  late final _tt = TeacherTimetableController(api: widget.timetableApi, onUnsupported: _noTimetable);

  /// An older server has no timetable: its tab goes and the calendar opens.
  void _noTimetable() {
    if (!mounted) return;
    final open = _timetable;
    setState(() => _timetable = false);
    if (open && _view != null) _openGrid(wide: MediaQuery.sizeOf(context).width >= calWideBreakpoint);
  }

  void _openGrid({required bool wide}) {
    if (_view == CalView.agenda) _go(_gridView ?? (wide ? CalView.week : CalView.month), _anchor);
  }

  bool get _dept => widget.deptId != null;

  /// A student never gets the calendar grid (D-2200): the list only, whatever the stored view or the width.
  bool get _listOnly => _student && !_dept;
  DateTime get _nowUtc => widget.now ?? DateTime.now().toUtc();
  DateTime get _nowWall => AppTime.toZone(_nowUtc);

  String? get _role {
    if (widget.role != null) return widget.role;
    try {
      return context.read<MyAuthProvider>().currentUser?.role;
    } catch (_) {
      return null;
    }
  }

  String get _scope {
    int? uid;
    try {
      uid = context.read<MyAuthProvider>().currentUser?.id;
    } catch (_) {}
    final where = _dept ? 'dept:${widget.deptId}' : (widget.orgId != null ? 'org:${widget.orgId}' : 'me');
    return 'u${uid ?? 0}:$where';
  }

  /// Weekly appointments of personal courses: the student's / teacher's own list, only on the overall calendar.
  String? get _weeklyPath {
    if (_dept || widget.orgId != null) return null;
    return switch (_role) {
      'teacher' => '/api/v1/teacher/schedules',
      'student' => '/api/v1/student/schedules',
      _ => null,
    };
  }

  @override
  void initState() {
    super.initState();
    _links = widget.initialLinks && scheduleLinksOn;
    _view = widget.initialView;
    if (widget.initialView != CalView.agenda) _gridView = widget.initialView;
    WidgetsBinding.instance.addObserver(this);
    _store.bind();
    _store.attach(_refresh);
    _store.changes.addListener(_onStoreChanged);
    if (widget.liveKeys == null) MeHomeService.instance.addListener(_onLiveRooms);
    if (widget.now == null) {
      LiveEventsClient.instance.bind();
      _clock = Timer.periodic(const Duration(minutes: 1), (_) {
        if (mounted) setState(() {});
      });
    }
    _restoreFilters();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (_listOnly) {
        setState(() {
          _view = CalView.agenda;
          _gridView = null;
        });
      } else if (widget.initialView == null) {
        await _restoreView();
      }
      if (!mounted) return;
      _view ??= MediaQuery.sizeOf(context).width >= calWideBreakpoint ? CalView.week : CalView.agenda;
      await _load();
      if (widget.openMeetingId != null && mounted) unawaited(_openMeeting(widget.openMeetingId!));
    });
  }

  /// A pushed schedule asked for its links: `/calendar` with `{'tab': 'links'}`, or the `/meeting-links` route.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_routeRead || widget.asTab) return;
    _routeRead = true;
    final route = ModalRoute.of(context)?.settings;
    final a = route?.arguments;
    if (scheduleLinksOn && ((a is Map && a['tab'] == 'links') || (route?.name ?? '').endsWith(kMeetingLinksRoute))) _links = true;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _store.changes.removeListener(_onStoreChanged);
    _store.detach(_refresh);
    _store.release();
    _tt.dispose();
    if (widget.liveKeys == null) MeHomeService.instance.removeListener(_onLiveRooms);
    if (widget.now == null) LiveEventsClient.instance.release();
    _clock?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted && (_chunk == null || !_store.fresh(_chunk!))) _load();
  }

  void _onStoreChanged() {
    if (!mounted) return;
    _load();
    if (_tt.data != null) _tt.reload();
  }

  void _onLiveRooms() {
    if (mounted) setState(() {});
  }

  Set<String> get _liveKeys {
    if (widget.liveKeys != null) return widget.liveKeys!;
    return {
      for (final r in MeHomeService.instance.liveNow) ...[
        if (r.isMeeting) calLiveKeyMeeting(r.id) else calLiveKeySession(r.id),
        if (!r.isMeeting && r.courseId != null) calLiveKeyCourse(r.courseId!),
      ],
    };
  }

  // ── filters (device) ─────────────────────────────────────────────────────
  Future<void> _restoreFilters() async {
    try {
      final p = await SharedPreferences.getInstance();
      final f = CalFilters.decode(p.getString(calFiltersPrefKey));
      if (mounted && f != _filters) setState(() => _filters = f);
    } catch (_) {/* no storage (tests, private window): everything shows */}
  }

  void _setFilters(CalFilters f) {
    setState(() => _filters = f);
    () async {
      try {
        final p = await SharedPreferences.getInstance();
        await p.setString(calFiltersPrefKey, f.encode());
      } catch (_) {}
    }();
  }

  // ── the tab (device) ─────────────────────────────────────────────────────
  Future<void> _restoreView() async {
    try {
      final p = await SharedPreferences.getInstance();
      final (view, grid) = calViewDecode(p.getString(calViewPrefKey));
      if (mounted && view != null) {
        setState(() {
          _view = view;
          _gridView = grid ?? (view == CalView.agenda ? null : view);
        });
      }
    } catch (_) {/* no storage: the default for the width */}
  }

  void _saveView() {
    final v = _view;
    if (v == null) return;
    () async {
      try {
        final p = await SharedPreferences.getInstance();
        await p.setString(calViewPrefKey, calViewEncode(v, _gridView));
      } catch (_) {}
    }();
  }

  /// The teacher's three tabs.
  void _setTeacherTab(T2bScheduleTab tab, {required bool wide}) {
    if (_timetable != (tab == T2bScheduleTab.timetable)) setState(() => _timetable = tab == T2bScheduleTab.timetable);
    if (tab == T2bScheduleTab.calendar) _setTab(1, wide: wide);
    if (tab == T2bScheduleTab.upcoming) _setTab(0, wide: wide);
  }

  /// Flips between the two tabs; the grid keeps the date and the view it was on.
  void _setTab(int index, {required bool wide}) {
    if (index == 2) {
      setState(() => _links = true);
      return;
    }
    if (_links) setState(() => _links = false);
    if (index == 0 && _view != CalView.agenda) {
      _pickerOpen = false;
      _go(CalView.agenda, _anchor);
    } else if (index == 1) {
      _openGrid(wide: wide);
    }
  }

  /// "Past and ended": fetches the days before today the first time it opens.
  void _togglePast() {
    final open = !_showPast;
    setState(() {
      _showPast = open;
      if (open && _pastDays == 0) _pastDays = calPastStep;
    });
    if (open) _load();
  }

  // ── loading ──────────────────────────────────────────────────────────────
  /// The list starts today (and reaches back once "Past and ended" was opened); the grids follow their date.
  (DateTime, DateTime) get _range {
    final v = _view ?? CalView.week;
    if (v != CalView.agenda) return calFetchRange(v, _anchor, agendaDays: _agendaDays, weekFrom: _weekFrom);
    final today = calDay(_nowWall);
    final (s, e) = calFetchRange(CalView.agenda, today, agendaDays: _agendaDays);
    return (_pastDays == 0 ? s : AppTime.fromZone(DateTime(today.year, today.month, today.day - _pastDays)), e);
  }

  /// The days [v] shows now (the week is the rolling one).
  List<DateTime> _daysOf(CalView v) => calVisibleDays(v, _anchor, weekFrom: _weekFrom);

  Future<void> _load({bool force = false}) async {
    final (s, e) = _range;
    final n = ++_req;
    final scope = _scope;
    final hit = _store.cached(scope, s.toUtc(), e.toUtc());
    final path = _weeklyPath;
    if (path != null) {
      final w = _store.weeklyCached(path);
      if (w != null) _weekly = w;
      unawaited(_store.weekly(path, force: force, get: widget.weeklyGet).then((w) {
        if (mounted && n == _req) setState(() => _weekly = w);
      }));
    }
    if (hit != null) {
      setState(() {
        _chunk = hit;
        _error = null;
      });
      if (!force && _store.fresh(hit)) return;
    }
    setState(() {
      _loading = true;
      if (hit == null) _error = null;
    });
    try {
      final c = await _store.fetch(widget.api, scope: scope, start: s, end: e, orgId: widget.orgId, deptId: widget.deptId);
      if (!mounted || n != _req) return;
      setState(() {
        _chunk = c;
        _loading = false;
        _error = null;
      });
    } catch (err) {
      if (!mounted || n != _req) return;
      setState(() {
        _error = calErrorText(err);
        _loading = false;
      });
    }
  }

  Future<void> _refresh() async {
    final links = _links ? _linksKey.currentState?.reload() : null;
    final timetable = _tt.asked && !_tt.unsupported ? _tt.reload() : null;
    await Future.wait([_load(force: true), ?links, ?timetable]);
  }

  /// A coming online row's copy-link action (D-2325): none for a row with no member link, a cancelled, ended or
  /// in-person one, or while the links are switched off.
  VoidCallback? _copyOf(CalEvent e) =>
      !scheduleLinksOn || e.cancelled || e.declined || e.ended || e.mode == 'offline' || calEventLink(e) == null || calIsOver(e, _nowUtc, liveKeys: _liveKeys)
          ? null
          : () => copyCalEventLink(context, e);

  /// The Links view inside the page.
  Widget _linksView(String? role) =>
      MeetingLinksView(key: _linksKey, api: widget.linksApi ?? const MeetingLinksApi(), role: role, plan: widget.linksPlan);

  /// Shows [anchor] in [v]. [page]: the week's arrows — the columns move by exactly 7 days; [reset]: Today — the
  /// focused day goes back to the second column even when it is already on screen.
  void _go(CalView v, DateTime anchor, {int dir = 0, bool page = false, bool reset = false}) {
    if (_listOnly) v = CalView.agenda;
    final changed = v != _view;
    setState(() {
      if (changed) _agendaDays = calAgendaDays;
      if (v != CalView.agenda) _gridView = v;
      _view = v;
      _anchor = calDay(anchor);
      _weekFrom = page
          ? DateTime(_weekFrom.year, _weekFrom.month, _weekFrom.day + 7 * dir)
          : calWeekFrom(_anchor, current: reset ? null : _weekFrom);
      _pickerMonth = DateTime(_anchor.year, _anchor.month);
      _slide = dir;
    });
    if (changed && !_listOnly) _saveView();
    _load();
  }

  void _shift(int dir) => _go(_view!, calShift(_view!, _anchor, dir), dir: dir, page: _view == CalView.week);

  void _today() => _go(_view ?? CalView.agenda, _nowWall, reset: true);

  /// The page shows today the way it opens (today focused, and in the week as the second column).
  bool get _atToday {
    final today = calDay(_nowWall);
    return _anchor == today && (_view != CalView.week || _weekFrom == calWeekFrom(today));
  }

  // ── data for the views ───────────────────────────────────────────────────
  List<CalEvent> get _all {
    final c = _chunk;
    final events = c?.events ?? const <CalEvent>[];
    if (_weekly.isEmpty || c == null) return events;
    final s = AppTime.toZone(c.start), e = AppTime.toZone(c.end);
    return [...events, ...calWeeklyEvents(_weekly, from: s, to: e, existing: events, toUtc: AppTime.fromZone)]
      ..sort((a, b) => a.start.compareTo(b.start));
  }

  List<CalPause> get _pauses => _chunk?.pauses ?? const [];

  List<Color> _dotsOf(List<CalEvent> shown, DateTime day) {
    final c = context.colors;
    final cats = <CalCat>{for (final e in calEventsOnDay(shown, day)) if (!e.cancelled) calCatOf(e)};
    if (_t2b) {
      final kit = c.kit;
      return [
        for (final k in CalCat.values)
          if (cats.contains(k))
            switch (k) { CalCat.meetings => kit.accent(AppAccent.sky).ink, CalCat.exams => kit.accent(AppAccent.sun).ink, _ => kit.role(AppRoleAccent.teacher).a },
      ];
    }
    return [for (final k in CalCat.values) if (cats.contains(k)) calCatColor(c, k)];
  }

  // ── actions ──────────────────────────────────────────────────────────────
  Future<void> _openMeeting(int id, {CalEvent? event}) async {
    final series = event?.seriesId;
    if (await showMeetingSheet(context,
        student: _student,
        api: widget.api, meetingId: id, seriesId: series, occurrenceDate: series == null ? null : seriesDateOf(event!))) {
      _store.invalidate();
      unawaited(_refresh());
    }
  }

  /// A date of a repeating meeting with no meeting row yet (D-1572).
  Future<void> _openOccurrence(CalEvent e) async {
    if (await showSeriesOccurrenceSheet(context, api: widget.api, event: e)) {
      _store.invalidate();
      unawaited(_refresh());
    }
  }

  bool get _teacher => _role == 'teacher';

  void _openCourse(CalEvent e) {
    if (e.courseId == null) return;
    if (_teacher && (e.source == 'course_session' || e.source == 'course_weekly')) {
      openTeacherCourseSessions(context, e.courseId!);
    } else if (e.source == 'course_session' || e.source == 'course_weekly') {
      unawaited(AppNavigator.openCourse(e.courseId!));
    } else {
      unawaited(Navigator.of(context).pushNamed('/course-profile', arguments: e.courseId));
    }
  }

  Future<void> _tap(CalEvent e) async {
    if (e.meetingId != null) return _openMeeting(e.meetingId!, event: e);
    if (e.recurring) return _openOccurrence(e);
    final now = _nowUtc;
    final keys = _liveKeys;
    await showAppSheet<void>(
      context,
      (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        // the sheet follows my answer at once
        final cur = _all.firstWhere((x) => x.id == e.id, orElse: () => e);
        return CalEventSheet(
          event: cur,
          nowUtc: now,
          live: calIsLive(cur, now, liveKeys: keys),
          joinable: calJoinable(cur, now, liveKeys: keys),
          onJoin: () {
            Navigator.pop(ctx);
            _join(cur);
          },
          onCourseDetails: cur.courseId == null
              ? null
              : () {
                  Navigator.pop(ctx);
                  EntityNavigator.open(context, EntityRef(EntityKind.course, cur.courseId!));
                },
          onOpenCourse: cur.courseId == null
              ? null
              : () {
                  Navigator.pop(ctx);
                  _openCourse(cur);
                },
          onOpenExams: cur.source == 'exam'
              ? () {
                  Navigator.pop(ctx);
                  openMyExams(context, orgId: cur.orgId);
                }
              : null,
          onOpenTimetable: (cur.source == 'timetable' || cur.source == 'extra') && cur.orgId != null
              ? () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => OrgTimetableScreen(orgId: cur.orgId)));
                }
              : null,
          onOpenLink: (cur.change?.onlineUrl ?? '').isEmpty ? null : () => _launch(cur.change!.onlineUrl!),
          onAnswer: (d) async {
            await _answerChange(cur, d);
            setSheet(() {});
          },
          onUndo: cur.change != null && cur.change!.canEdit && cur.orgId != null
              ? () async {
                  Navigator.pop(ctx);
                  if (await undoChange(cur.orgId!, cur.change!.id)) {
                    _store.invalidate();
                    unawaited(_refresh());
                  }
                }
              : null,
        );
      }),
    );
  }

  Future<void> _launch(String url) async {
    await openExternalLink(url, failText: t('تعذر فتح الرابط', 'Could not open the link'));
  }

  Future<void> _join(CalEvent e) async {
    if (e.meetingId == null && e.recurring) return joinSeriesOccurrence(context, widget.api, e);
    if (e.meetingId != null) {
      await openMeetingRoom(
        context,
        api: widget.api,
        meeting: {
          'id': e.meetingId,
          'title': e.title,
          'mode': 'online',
          'is_owner': e.isOwner,
          'starts_at': e.start.toIso8601String(),
        },
        canRecord: e.isOwner,
      );
      return;
    }
    if (e.sessionId != null && e.courseId != null) {
      await openCourseLiveRoom(context, sessionId: e.sessionId!, courseId: e.courseId!, sessionName: e.title);
      return;
    }
    if (e.source == 'course_weekly') {
      final room = MeHomeService.instance.liveNow.where((r) => !r.isMeeting && r.courseId == e.courseId).firstOrNull;
      if (room != null) return joinHomeLiveRoom(context, room);
      return _openCourse(e);
    }
    final url = e.change?.onlineUrl;
    if (url != null && url.isNotEmpty) await _launch(url);
  }

  Future<void> _rsvp(CalEvent e, String status) async {
    final id = e.meetingId;
    if (id == null) return;
    _store.patch((x) => x.id == e.id ? x.copyWith(myStatus: status) : x);
    setState(() => _chunk = _store.cached(_scope, _range.$1.toUtc(), _range.$2.toUtc()) ?? _chunk);
    try {
      await widget.api.respond(id, {'status': status});
      showAppNotice(status == 'accepted' ? t('قبلت الدعوة', 'Invitation accepted') : t('اعتذرت عن الاجتماع', 'You declined'));
    } catch (err) {
      showAppNotice(calErrorText(err), error: true);
    }
    _store.invalidate();
    unawaited(_refresh());
  }

  Future<void> _answerChange(CalEvent e, String decision) async {
    final ch = e.change;
    if (ch == null) return;
    if (!await respondToChange(ch.id, decision)) return;
    _store.patch((x) => x.id == e.id && x.change != null ? x.copyWith(change: x.change!.answered(decision)) : x);
    if (mounted) setState(() => _chunk = _store.cached(_scope, _range.$1.toUtc(), _range.$2.toUtc()) ?? _chunk);
  }

  Future<void> _add([DateTime? wall]) async {
    var start = wall;
    if (start == null) {
      final n = _nowWall;
      // today: the next sensible slot (never midnight, D-1661); another day: its 09:00
      start = _anchor == calDay(n) ? calNextSensibleSlot(n) : DateTime(_anchor.year, _anchor.month, _anchor.day, 9);
    }
    final r = await showMeetingForm(context, api: widget.api, start: start, orgId: widget.orgId, deptId: widget.deptId, student: _student ? true : null);
    if (r != null) {
      showAppNotice(r['visibility'] == 'private' ? t('أُضيف إلى جدولك', 'Added to your schedule') : t('أُرسلت الدعوات', 'Invitations sent'));
      _store.invalidate();
      unawaited(_refresh());
    }
  }

  Future<void> _move(CalEvent e, DateTime wallStart) async {
    final s = AppTime.fromZone(wallStart).toUtc();
    final en = s.add(e.duration);
    if (s == e.start || (e.meetingId == null && !e.recurring)) return;
    final clash = calConflicts(_filters.apply(_all), e, s, en);
    if (clash.isNotEmpty) {
      final ok = await appConfirm(context,
          message: '${t('يتعارض مع', 'This overlaps')}: ${clash.take(3).map((x) => x.title).join((AppConfig.lang == 'ar' ? '، ' : ', '))}'
              '${clash.length > 3 ? ' +${clash.length - 3}' : ''}',
          confirmLabel: t('انقل رغم ذلك', 'Move anyway'));
      if (!ok || !mounted) return;
    }
    if (e.recurring) {
      // a date of a repeating meeting: this one only, or the series' clock from today on (D-1573)
      if (await seriesMove(context, widget.api, seriesId: e.seriesId!, date: seriesDateOf(e), startUtc: s, endUtc: en)) {
        _store.invalidate();
        if (mounted) unawaited(_refresh());
      }
      return;
    }
    _store.patch((x) => x.id == e.id ? x.moved(s, en) : x);
    setState(() => _chunk = _store.cached(_scope, _range.$1.toUtc(), _range.$2.toUtc()) ?? _chunk);
    Future<void> send(bool force) => widget.api.update(e.meetingId!, {
          'starts_at': s.toIso8601String(),
          'ends_at': en.toIso8601String(),
          'force': force,
        });
    try {
      await send(false);
      showAppNotice(t('نُقل الاجتماع وأُبلغ المدعوون', 'Meeting moved — invitees notified'));
    } catch (err) {
      final busy = calBusyOf(err);
      if (busy.isNotEmpty && mounted) {
        final go = await appConfirm(context,
            message: '${t('مشغولون في هذا الوقت', 'Busy at this time')}: ${busy.map((b) => asMap(b['user'])['name']).join((AppConfig.lang == 'ar' ? '، ' : ', '))}',
            confirmLabel: t('انقل رغم ذلك', 'Move anyway'));
        if (go) {
          try {
            await send(true);
          } catch (e2) {
            showAppNotice(calErrorText(e2), error: true);
          }
        }
      } else {
        showAppNotice(calErrorText(err), error: true);
      }
    }
    _store.invalidate();
    if (mounted) unawaited(_refresh());
  }

  Future<void> _export() async {
    final (s, e) = _range;
    final events = calSlice(_filters.apply(_all), s.toUtc(), e.toUtc());
    if (events.where((x) => !x.cancelled).isEmpty) {
      showAppNotice(t('لا مواعيد في هذه الفترة', 'Nothing to export in this range'), error: true);
      return;
    }
    final name = '${t('جدولي', 'My schedule')} ${calTitleFor(_view ?? CalView.week, _anchor, weekFrom: _weekFrom)}';
    try {
      await FileSaver.instance.saveFile(
        name: name.replaceAll(RegExp(r'[\\/:*?"<>|–]'), '_'),
        bytes: Uint8List.fromList(utf8.encode(calIcs(events, name: name))),
        fileExtension: 'ics',
        mimeType: MimeType.text,
      );
      showAppNotice(t('حُفظ ملف التقويم — افتحه في تقويم جهازك', 'Calendar file saved — open it in your device calendar'));
    } catch (_) {
      showAppNotice(t('تعذر إنشاء الملف', 'Could not create the file'), error: true);
    }
  }

  CalTileActions get _actions => CalTileActions(onTap: _tap, onJoin: _join, onRsvp: _rsvp, onAnswerChange: _answerChange, copyLinkOf: _copyOf);

  // ═══════════════════════════════════════════════════════════════════════════
  //  Build
  // ═══════════════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    // a student's schedule is the schedule area (redesign S-C, Stu2Schedule): its accent on the selected states,
    // buttons and empty plates; every other role keeps its own
    final role = widget.role ?? Provider.of<MyAuthProvider?>(context, listen: false)?.currentUser?.role;
    final student = role == 'student';
    _student = student;
    // a teacher's own schedule wears the teacher hero (redesign T2b, Tea2Schedule); org / department calendars keep theirs
    _t2b = role == 'teacher' && !_dept && widget.orgId == null;
    // a student's own schedule wears the student hero (redesign Stu2Schedule); an organization's calendar keeps its own
    _s2 = student && !_dept && widget.orgId == null;
    // a teacher's links are a page of their own (W32), whatever route asked for them
    if (_t2b && _links) return MeetingLinksPage(api: widget.linksApi ?? const MeetingLinksApi(), role: 'teacher');
    final page = _page(context);
    if (_t2b) return T2Scope(child: page);
    return student ? AppAreaScope(area: AppArea.sched, child: page) : page;
  }

  /// The signed-in person is a teacher on their own schedule: the teacher hero carries the title, the week's figures,
  /// New meeting, Meet now, the export and the two tabs (redesign T2b).
  bool _t2b = false;

  /// A student on their own schedule: the student hero carries the date, the live class, the two tabs and "+"
  /// (redesign Stu2Schedule).
  bool _s2 = false;

  /// The page's hero stands above everything (teacher or student) and carries the tabs.
  bool get _ownHero => _s2;

  /// A student's hero: the date, what is on now (with its Join) or how many appointments today, "New meeting" and the
  /// More menu (D-2200).
  Widget _stuHero(BuildContext context, List<CalEvent> all, {bool overlap = false}) {
    final now = _nowUtc, keys = _liveKeys;
    final today = calDay(_nowWall);
    final n = calEventsOnDay(all, today).where((e) => !e.cancelled && !e.declined).length;
    final failed = _chunk == null && _error != null;
    final coming = _stuComing(all);
    final live = _stuLive(context, coming);
    final next = coming.where((e) => e != live).firstOrNull;
    // "Maths: exponential functions" is the class of Maths
    String name(CalEvent e) => e.title.split(RegExp(r'[:،]')).first.trim();
    return StuSchHero(
      overlap: overlap,
      date: AppTime.date(now, pattern: 'EEEE d MMMM'),
      title: failed
          ? 'sc_sch_error_title'.tr
          : live != null
              ? (live.isMeeting ? 'c1_sch_live_meeting' : 'c1_sch_live_class').tr.replaceAll('{name}', name(live))
              : _chunk != null && coming.isEmpty && n == 0
                  ? 'c1_sch_free'.tr
                  : stuSchHeroTitle(n),
      line: failed
          ? 'sc_sch_error_sub'.tr
          : next == null
              ? (_chunk == null ? null : 'c1_sch_free_sub'.tr)
              : (live == null
                      ? 'c1_sch_next'
                      : next.source == 'exam'
                          ? 'sc2_sch_after_exam'
                          : 'sc2_sch_after')
                  .tr
                  .replaceAll('{title}', next.title)
                  .replaceAll('{time}', calDay(AppTime.toZone(next.start)) == today ? AppTime.time(next.start) : AppTime.dateTime(next.start)),
      joinLabel: live == null ? null : (live.isMeeting ? 'p5s_join_meeting' : 'p5s_join_class').tr,
      onJoin: live != null && calJoinable(live, now, liveKeys: keys) ? () => _join(live) : null,
      onNew: () => _add(),
      // the page header carries the reload (and pull to refresh): the hero's menu has none (owner 2026-12-23)
      menu: _MoreMenu(onRefresh: null, onExport: _export, color: context.colors.onHero, round: true),
      tabs: !scheduleLinksOn
          ? null
          : T2bHeroPills(
              index: _links ? 1 : 0,
              onChanged: (i) => setState(() => _links = i == 1),
              items: [
                T2bPill('sch_tab_my_schedule'.tr, icon: Icons.event_note_outlined, key: 'cal.tab.list'),
                T2bPill('sch_tab_my_links'.tr, icon: Icons.link_rounded, key: 'cal.tab.links'),
              ],
            ),
    );
  }

  List<CalEvent> _stuComing(List<CalEvent> all) =>
      [for (final e in calComing(all, _nowUtc, liveKeys: _liveKeys)..sort((a, b) => a.start.compareTo(b.start))) if (!e.cancelled && !e.declined) e];

  CalEvent? _stuLive(BuildContext context, List<CalEvent> coming) =>
      coming.where((e) => stuSchRowOf(context, e, _nowUtc, liveKeys: _liveKeys).state == StuSchState.live).firstOrNull;

  /// The next-up card: the live appointment, else the first one still to come.
  Widget _stuNext(BuildContext context, CalEvent e, StuSchRowValues r, DateTime today) {
    final now = _nowUtc;
    final live = r.state == StuSchState.live;
    final exam = e.source == 'exam';
    final invite = e.isMeeting && e.myStatus == 'pending';
    final join = live || r.joinable;
    final day = calDay(AppTime.toZone(e.start));
    final sep = AppConfig.lang == 'ar' ? '، ' : ', ';
    final when = day == today ? AppTime.time(e.start) : '${stuSchDayHead(day, today).$1}$sep${AppTime.time(e.start)}';
    final StuNextAction kind = join ? StuNextAction.join : (exam || invite) ? StuNextAction.primary : StuNextAction.calm;
    return StuNextCard(
      key: const ValueKey('stu.sch.next'),
      label: (live ? 'p5s_now' : 'p5s_next').tr,
      live: live,
      icon: r.icon,
      tone: KitTone(r.bar, r.tint, r.bar),
      title: e.title,
      line: (e.subtitle ?? '').trim().isEmpty ? null : e.subtitle!.trim(),
      countdown: stuSchCountdown(e, now, live: live),
      when: when,
      actionLabel: (join
              ? (e.isMeeting && !e.isPackageClass ? 'p5s_join_meeting' : 'p5s_join_class')
              : exam
                  ? 'p5s_open_exams'
                  : invite
                      ? 'p5s_open_invite'
                      : 'p5s_details')
          .tr,
      actionIcon: join ? Icons.play_arrow_rounded : null,
      kind: kind,
      onAction: join
          ? () => _join(e)
          : exam
              ? () => openMyExams(context, orgId: e.orgId)
              : () => _tap(e),
      onTap: () => _tap(e),
    );
  }

  /// A student's schedule (D-2200): ONE list in a card over the hero, every day from today with what is left of it.
  /// Today always shows (what ended is greyed); a later empty day is skipped; no calendar grid. The next appointment is
  /// a card on top while nothing is on (what is on is the hero's). A wide page has the invitation and the kinds beside.
  Widget _studentPage(BuildContext context, List<CalEvent> all, {required bool wide}) {
    final now = _nowUtc, keys = _liveKeys;
    final today = calDay(_nowWall);
    final coming = _stuComing(all);
    final live = _stuLive(context, coming);
    final failed = _chunk == null && _error != null;

    final Widget card;
    if (_chunk == null) {
      card = AppCard(
        child: failed
            ? AppErrorState(title: 'c1_sch_offline'.tr, message: 'c1_sch_offline_sub'.tr, onRetry: _refresh)
            : const AppListSkeleton(items: 4, padding: EdgeInsets.zero),
      );
    } else {
      // the kinds switched off on a wide page (its side card is the only place to switch them on again)
      final shown = wide ? [for (final e in all) if (!_filters.hiddenCats.contains(calCatOf(e))) e] : all;
      final rows = <Widget>[];
      for (var i = 0; i < _agendaDays; i++) {
        final d = DateTime(today.year, today.month, today.day + i);
        var evs = [for (final e in calEventsOnDay(shown, d)) if (!e.declined) e]..sort((a, b) => a.start.compareTo(b.start));
        if (i > 0) evs = [for (final e in evs) if (!calIsOver(e, now, liveKeys: keys)) e];
        if (evs.isEmpty && i > 0) continue;
        final (label, date) = stuSchDayHead(d, today);
        final n = evs.where((e) => !e.cancelled).length;
        rows.add(StuDayHead(label: label, date: date, count: n == 0 ? null : stuSchCount(n), today: i == 0));
        if (evs.isEmpty) rows.add(StuFreeDay(text: 'p5s_hero_free'.tr));
        for (final e in evs) {
          final r = stuSchRowOf(context, e, now, liveKeys: keys);
          final join = r.joinable && r.state != StuSchState.live;
          rows.add(StuSchRow(
            time: r.time,
            length: r.length,
            title: e.title,
            kind: r.kind,
            kindTone: r.kindTone,
            bar: r.bar,
            icon: r.icon,
            tint: r.tint,
            line: r.line,
            state: r.state,
            cancelled: e.cancelled,
            action: join ? (e.isMeeting && !e.isPackageClass ? 'p5s_join_meeting' : 'p5s_join_class').tr : null,
            actionIcon: join ? Icons.play_arrow_rounded : null,
            onAction: join ? () => _join(e) : null,
            onTap: () => _tap(e),
            onJoin: r.state == StuSchState.live ? () => _join(e) : null,
            onCopyLink: _copyOf(e),
          ));
        }
      }
      final empty = coming.isEmpty && calEventsOnDay(all, today).where((e) => !e.declined).isEmpty;
      card = AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_error != null) ...[
            AppBanner(
              icon: Icons.cloud_off_rounded,
              text: _error!,
              color: context.colors.danger,
              action: IconButton(tooltip: t('أعد المحاولة', 'Try again'), onPressed: _refresh, icon: const Icon(Icons.refresh_rounded)),
            ),
            const SizedBox(height: AppSpace.sm),
          ],
          if (empty)
            AppEmpty(
              icon: Icons.event_available_outlined,
              title: 'sc_sch_empty_title'.tr,
              message: 'sc_sch_empty_sub'.tr,
              actionLabel: 'sc_sch_browse'.tr,
              onAction: () => openExplore(context),
            )
          else ...[
            if (live == null && coming.isNotEmpty) _stuNext(context, coming.first, stuSchRowOf(context, coming.first, now, liveKeys: keys), today),
            ...rows,
          ],
          const SizedBox(height: AppSpace.xs),
          Wrap(alignment: WrapAlignment.center, spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: [
            if (_agendaDays < 56)
              AppButton.tonal(
                key: const ValueKey('cal.agenda.more'),
                label: 'sc2_more_weeks'.tr,
                icon: Icons.expand_more_rounded,
                size: AppButtonSize.sm,
                expand: false,
                onPressed: () {
                  setState(() => _agendaDays += calAgendaDays);
                  _load();
                },
              ),
            AppButton.tonal(
              key: const ValueKey('cal.past.toggle'),
              label: 'p5s_past'.tr,
              icon: Icons.history_rounded,
              size: AppButtonSize.sm,
              expand: false,
              onPressed: _togglePast,
            ),
          ]),
        ]),
      );
    }

    final invites = [for (final e in coming) if (e.isMeeting && e.myStatus == 'pending') e];
    final first = invites.firstOrNull;
    final sep = AppConfig.lang == 'ar' ? '، ' : ', ';
    final kit = context.colors.kit;
    final side = !wide || _chunk == null
        ? const <Widget>[]
        : [
            if (first != null)
              StuInviteCard(
                count: invites.length,
                title: first.title,
                from: first.subtitle,
                when: [
                  AppTime.date(first.start, pattern: 'EEEE d MMMM'),
                  AppTime.time(first.start),
                  appDigits(studentMinutes(first.end.difference(first.start).inMinutes)),
                ].join(sep),
                onOpen: () => _tap(first),
              ),
            StuKindsCard(kinds: [
              for (final k in CalCat.values)
                (
                  keyName: k.name,
                  label: calCatLabel(k),
                  tone: kit.accent(switch (k) {
                    CalCat.classes => AppAccent.sky,
                    CalCat.exams => AppAccent.sun,
                    CalCat.live => AppAccent.grape,
                    CalCat.meetings => AppAccent.pink,
                  }),
                  icon: calCatIcon(k),
                  on: !_filters.hiddenCats.contains(k),
                  onChanged: (_) => _setFilters(_filters.toggleCat(k)),
                ),
            ]),
          ];
    return AppRefresh(
      onRefresh: _refresh,
      child: ListView(padding: EdgeInsets.only(bottom: AppSpace.xl + MediaQuery.paddingOf(context).bottom), children: [
        AppHeroOverlap(
          hero: _stuHero(context, all, overlap: true),
          body: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
            // «روابطي»: the links view brings its own card and the free-minutes card beside it
            child: AppWidthBox(width: AppWidth.wide, gutters: false, child: _links ? _linksView('student') : StuTwoColumns(main: [card], side: side)),
          ),
        ),
      ]),
    );
  }

  /// The teacher's hero (Tea2Schedule): the week on screen (the list: today and the six days after it).
  Widget _teacherHero(BuildContext context, CalView view, List<CalEvent> all, {required bool wide}) {
    final today = calDay(_nowWall);
    final days = view == CalView.agenda
        ? [for (var i = 0; i < 7; i++) DateTime(today.year, today.month, today.day + i)]
        : _daysOf(CalView.week);
    DateTime noon(DateTime d) => AppTime.fromZone(DateTime(d.year, d.month, d.day, 12));
    final start = AppTime.fromZone(days.first).toUtc();
    final end = AppTime.fromZone(DateTime(days.last.year, days.last.month, days.last.day + 1)).toUtc();
    final week = calSlice(all, start, end).where((e) => !e.cancelled).toList();
    int count(CalCat k) => week.where((e) => calCatOf(e) == k).length;
    final now = _nowUtc, keys = _liveKeys;
    final coming = calComing(all, now, liveKeys: keys)..sort((a, b) => a.start.compareTo(b.start));
    final live = coming.where((e) => calIsLive(e, now, liveKeys: keys)).firstOrNull;
    final next = coming.where((e) => e != live && !e.cancelled && !e.declined).firstOrNull;
    final line = live != null
        ? 't2_sch_line_live'.tr.replaceAll('{title}', live.title)
        : next != null
            ? 't2_sch_line_next'.tr.replaceAll('{title}', next.title).replaceAll('{time}', AppTime.dateTime(next.start))
            : 't2_sch_line_free'.tr;
    final sameMonth = days.first.month == days.last.month;
    return T2bScheduleHero(
      from: AppTime.date(noon(days.first), pattern: sameMonth ? 'd' : 'd MMMM'),
      to: AppTime.date(noon(days.last), pattern: 'd MMMM'),
      kicker: AppTime.date(now, pattern: 'EEEE d MMMM'),
      line: line,
      live: count(CalCat.live),
      meetings: count(CalCat.meetings),
      exams: count(CalCat.exams),
      invites: _chunk?.pending ?? 0,
      tab: _timetable
          ? T2bScheduleTab.timetable
          : view == CalView.agenda
              ? T2bScheduleTab.upcoming
              : T2bScheduleTab.calendar,
      timetable: !_tt.unsupported,
      onTab: (tab) => _setTeacherTab(tab, wide: wide),
      onNew: () => _add(),
      onMeetNow: () async {
        final m = await startQuickMeeting(context, orgId: widget.orgId, api: widget.api);
        if (m != null && mounted) unawaited(_refresh());
      },
      onExport: _export,
      // ONE refresh: the shell's bar or this page's own header has it; only a page with neither keeps it on the hero
      onRefresh: ShellChrome.ownsHeaderOf(context) || _pushed ? null : _refresh,
    );
  }

  /// The signed-in person is a student: the schedule area's hero, words and forward button (redesign S-C).
  bool _student = false;

  /// A student's hero (Stu2Schedule?screen=list): today's date, what is on now or next, and ONE forward button,
  /// "Join the class", while a class is live.
  Widget _studentHero(BuildContext context, List<CalEvent> shown) {
    final now = _nowUtc, keys = _liveKeys;
    final coming = calComing(shown, now, liveKeys: keys)..sort((a, b) => a.start.compareTo(b.start));
    final live = [for (final e in coming) if (calIsLive(e, now, liveKeys: keys)) e];
    final next = [for (final e in coming) if (!live.contains(e) && !e.cancelled && !e.declined) e];
    return ScScheduleHero(
      date: AppTime.date(now, pattern: 'EEEE d MMMM'),
      liveTitle: live.isEmpty ? null : live.first.title,
      nextTitle: next.isEmpty ? null : next.first.title,
      nextAt: next.isEmpty ? null : AppTime.dateTime(next.first.start),
      onJoin: live.isEmpty ? null : () => _join(live.first),
    );
  }

  /// Meetings tab of the teacher: everything, the ones they host, the ones they are invited to.
  int _who = 0;

  /// The week grid shows the whole day instead of the busy hours.
  bool _fullDay = false;

  String _dayLine(DateTime d) =>
      '${_dayTitleOf(d)}${t('، ', ', ')}${AppTime.date(AppTime.fromZone(DateTime(d.year, d.month, d.day, 12)), pattern: _dayIsNear(d) ? 'EEEE d MMMM' : 'd MMMM')}';

  bool _dayIsNear(DateTime d) => const {0, 1}.contains(calDay(d).difference(calDay(_nowWall)).inDays);

  /// Tea2Schedule: one page that scrolls, the hero, then the calendar (or the meetings) and the side cards riding over
  /// it; under each other on a phone.
  Widget _teacherPage(BuildContext context, {required bool wide}) {
    final view = _view ?? (wide ? CalView.week : CalView.agenda);
    final all = _all, shown = _filters.apply(_all);
    final now = _nowUtc, keys = _liveKeys;
    final grid = view != CalView.agenda;
    final invites = [for (final e in all) if (e.isMeeting && e.myStatus == 'pending' && !calIsOver(e, now)) e];
    final ahead = [
      for (final e in calComing(shown, now, liveKeys: keys))
        if (!e.cancelled && !e.declined && !calIsLive(e, now, liveKeys: keys)) e
    ]..sort((a, b) => a.start.compareTo(b.start));
    final Widget main;
    if (_timetable) {
      main = TeacherTimetableView(key: const ValueKey('cal.timetable'), controller: _tt, today: _nowWall.weekday - 1);
    } else if (_chunk == null) {
      main = AppCard(
        child: _error != null
            ? AppErrorState(title: t('تعذر تحميل جدولك', 'Could not load your schedule'), message: _error!, onRetry: _refresh)
            : SizedBox(height: _minBody, child: CalScheduleSkeleton(view: view)),
      );
    } else {
      main = grid ? _teacherGrid(context, view, all, shown, wide: wide) : _teacherMeetings(context, shown, wide: wide);
    }
    final days = _daysOf(view);
    final side = _timetable ? const <Widget>[] : <Widget>[
      if (wide && grid)
        AppCard(
          child: CalMonthPicker(
            month: _pickerMonth,
            selected: _anchor,
            today: calDay(_nowWall),
            rangeStart: view == CalView.week ? days.first : null,
            rangeEnd: view == CalView.week ? days.last : null,
            dotsOf: (d) => _dotsOf(shown, d),
            pausedOf: (d) => _pauses.any((p) => p.covers(d)),
            onPick: (d) => _go(view, d),
            onMonth: (dir) => setState(() => _pickerMonth = DateTime(_pickerMonth.year, _pickerMonth.month + dir)),
          ),
        ),
      if (invites.isNotEmpty) T3Invites(invites: invites, actions: _actions),
      if (grid && ahead.isNotEmpty)
        T3NextCard(
          events: ahead.take(3).toList(),
          dayOf: (e) => _dayTitleOf(calDay(e.wallStart)),
          onTap: _tap,
          onAll: () => _setTeacherTab(T2bScheduleTab.upcoming, wide: wide),
        ),
    ];
    return BasePage(
      appBar: _pushed ? AppHeader(title: _pageTitle, onRefresh: _refresh) : null,
      child: SafeArea(
        bottom: false,
        child: AppRefresh(
          onRefresh: _refresh,
          child: T2HeroScroll(
            hero: _teacherHero(context, view, all, wide: wide),
            width: AppWidth.full,
            children: [
              if (_error != null && _chunk != null && !_timetable)
                AppBanner(
                  icon: Icons.cloud_off_rounded,
                  text: _error!,
                  color: context.colors.danger,
                  action: IconButton(tooltip: t('أعد المحاولة', 'Try again'), onPressed: _refresh, icon: const Icon(Icons.refresh_rounded)),
                ),
              T2Columns(startFlex: 2, endFlex: 1, start: [main], end: side),
            ],
          ),
        ),
      ),
    );
  }

  Widget _teacherGrid(BuildContext context, CalView view, List<CalEvent> all, List<CalEvent> shown, {required bool wide}) {
    final c = context.colors;
    final kit = c.kit;
    final keys = _liveKeys;
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.mobile;
    final day = view == CalView.week && !_daysOf(CalView.week).contains(_anchor) ? _daysOf(CalView.week).first : _anchor;
    final title = Semantics(header: true, child: Text(appDigits(calTitleFor(view, _anchor, weekFrom: _weekFrom)), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)));
    Widget step(String tip, IconData icon, int dir) => IconButton.outlined(
          tooltip: tip,
          onPressed: () => _shift(dir),
          style: IconButton.styleFrom(side: BorderSide(color: kit.line, width: AppBorder.strong)),
          icon: Icon(icon, size: AppIconSize.md, color: c.textMedium),
        );
    final head = Row(children: [
      step(t('السابق', 'Previous'), Icons.chevron_left_rounded, -1),
      step(t('التالي', 'Next'), Icons.chevron_right_rounded, 1),
      const SizedBox(width: AppSpace.xs),
      Expanded(
        child: Row(children: [
          Flexible(child: title),
          const SizedBox(width: AppSpace.sm),
          AppButton.secondary(label: t('اليوم', 'Today'), size: AppButtonSize.sm, onPressed: _atToday ? null : _today),
        ]),
      ),
      if (!phone) SizedBox(width: AppWidth.chip * 1.5, child: _viewTabs(view)),
      // the hero carries the page's one ⋮ on every width (R2 "C")
    ]);
    final events = calEventsOnDay(shown, day)..sort((a, b) => a.start.compareTo(b.start));
    final n = events.where((e) => !e.cancelled).length;
    final dayList = <Widget>[
      Row(children: [
        Expanded(child: Text(_dayLine(day), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700))),
        AppStatusBadge(
          label: n == 0 ? t('يوم فارغ', 'Free day') : appDigits(countText(n, ar1: 'موعد واحد', ar2: 'موعدان', arFew: '{n} مواعيد', arMany: '{n} موعدًا', en1: '1 event', en: '{n} events')),
          tone: n == 0 ? AppTone.neutral : AppTone.brand,
        ),
      ]),
      const SizedBox(height: AppSpace.sm),
      T3DayLessons(inline: true, events: events, nowUtc: _nowUtc, liveKeys: keys, actions: _actions, today: day == calDay(_nowWall)),
    ];
    Widget boxed(Widget w) => Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppRadius.tile)),
          foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(AppRadius.tile), border: Border.all(color: kit.line, width: AppBorder.strong)),
          child: w,
        );
    Widget times(List<DateTime> days) => boxed(CalTimeGrid(
          key: ValueKey('${view.name}-${days.first}'),
          days: days,
          events: shown,
          pauses: _pauses,
          hours: _fullDay ? (0, 24) : calHoursFor(shown, days, _nowWall),
          now: widget.now == null ? null : _nowWall,
          isLive: (e) => calIsLive(e, _nowUtc, liveKeys: keys),
          onTapEvent: _tap,
          onTapSlot: _add,
          onMove: _move,
          onOpenDay: view == CalView.day ? null : (d) => _go(CalView.day, d),
        ));
    final body = switch (view) {
      CalView.month when phone => [
          boxed(Padding(
            padding: const EdgeInsets.all(AppSpace.xs),
            child: CalMonthPicker(
              month: DateTime(_anchor.year, _anchor.month),
              selected: _anchor,
              today: calDay(_nowWall),
              roomy: true,
              showHeader: false,
              dotsOf: (d) => _dotsOf(shown, d),
              pausedOf: (d) => _pauses.any((p) => p.covers(d)),
              onPick: (d) => _go(CalView.month, d),
              onMonth: _shift,
            ),
          )),
          const SizedBox(height: AppSpace.md),
          ...dayList,
        ],
      CalView.month => [
          SizedBox(
            height: MediaQuery.textScalerOf(context).scale(_monthHeight),
            child: boxed(CalMonthGrid(
              month: _anchor,
              days: calVisibleDays(CalView.month, _anchor),
              events: shown,
              pauses: _pauses,
              now: widget.now == null ? null : _nowWall,
              selected: _anchor,
              onTapDay: (d) => _go(CalView.month, d),
              onTapEvent: _tap,
              onMove: _move,
            )),
          ),
          const SizedBox(height: AppSpace.md),
          ...dayList,
        ],
      CalView.week when phone => [
          CalWeekStrip(
            key: const ValueKey('t3.week.strip'),
            days: _daysOf(CalView.week),
            selected: day,
            today: calDay(_nowWall),
            dotsOf: (d) => _dotsOf(shown, d),
            onPick: (d) => _go(CalView.week, d),
          ),
          const SizedBox(height: AppSpace.sm),
          ...dayList,
        ],
      _ => [times(view == CalView.day ? [_anchor] : _daysOf(CalView.week))],
    };
    final hoursShown = view == CalView.day || (view == CalView.week && !phone);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        head,
        if (phone) ...[const SizedBox(height: AppSpace.sm), _viewTabs(view)],
        const SizedBox(height: AppSpace.sm),
        if (_loading)
          LinearProgressIndicator(minHeight: AppSpace.xxs / 2, color: calPickFill(context), backgroundColor: kit.track),
        ...body,
        const SizedBox(height: AppSpace.md),
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          T3KindFilters(
            counts: _countsOf(view, all),
            filters: _filters,
            onCat: (k) => _setFilters(_filters.toggleCat(k)),
            orgs: calOrgsOf(all),
            onOrg: (id) => _setFilters(_filters.toggleOrg(id)),
          ),
          if (hoursShown)
            AppButton.ghost(
              size: AppButtonSize.sm,
              key: const ValueKey('cal.full_day'),
              label: _fullDay ? t('ساعات العمل فقط', 'Busy hours only') : t('اليوم كاملًا', 'The whole day'),
              onPressed: () => setState(() => _fullDay = !_fullDay),
            ),
        ]),
      ]),
    );
  }

  static const double _monthHeight = 640;

  Widget _viewTabs(CalView view) => AppTabs(
        expand: true,
        items: [for (final v in calGridViews) AppTabItem(calViewLabel(v))],
        index: calGridViews.indexOf(view).clamp(0, 2),
        onChanged: (i) => _go(calGridViews[i], _anchor),
      );

  Widget _teacherMeetings(BuildContext context, List<CalEvent> shown, {required bool wide}) {
    final now = _nowUtc, keys = _liveKeys;
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.mobile;
    final coming = calComing(shown, now, liveKeys: keys)..sort((a, b) => a.start.compareTo(b.start));
    final live = [for (final e in coming) if (calIsLive(e, now, liveKeys: keys)) e];
    bool mine(CalEvent e) => !e.isMeeting || e.isOwner;
    final ahead = [for (final e in coming) if (!live.contains(e) && (_who == 0 || mine(e) == (_who == 1))) e];
    final today = calDay(_nowWall), until = DateTime(today.year, today.month, today.day + _agendaDays);
    // R2 "C": each day is its head (with its count) over its rows on one unbroken time rail
    final byDay = <DateTime, List<CalEvent>>{};
    for (final e in ahead) {
      final d = calDay(e.wallStart);
      if (!d.isBefore(until)) break;
      (byDay[d] ??= []).add(e);
    }
    final rows = <Widget>[
      for (final MapEntry(key: d, value: evs) in byDay.entries)
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          T3DayHead(label: _dayLine(d), count: evs.where((e) => !e.cancelled).length, today: d == today),
          const SizedBox(height: AppSpace.xs),
          for (final e in evs)
            T3RailRow(
              key: ValueKey('t3.row.${e.id}'),
              event: e,
              joinable: calJoinable(e, now, liveKeys: keys),
              onTap: () => _tap(e),
              onJoin: () => _join(e),
              onCopyLink: _copyOf(e),
            ),
        ]),
    ];
    Widget column(List<Widget> w) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, x) in w.indexed) ...[if (i > 0) const SizedBox(height: AppSpace.sm), x],
        ]);
    final tabs = AppTabs(
      expand: true,
      items: [AppTabItem(t('الكل', 'All')), AppTabItem(t('أستضيفها', 'I host')), AppTabItem(t('مدعوّ إليها', 'Invited'))],
      index: _who,
      onChanged: (i) => setState(() => _who = i),
    );
    final past = [
      for (final d in calPast(shown, nowUtc: now, nowWall: _nowWall, liveKeys: keys)) ...d.events,
    ];
    return column([
      for (final e in live) T3LiveBand(event: e, nowUtc: now, onTap: () => _tap(e), onJoin: () => _join(e), onCopyLink: _copyOf(e)),
      AppCard(
        title: 't5_sch_upcoming'.tr,
        action: phone ? null : SizedBox(width: AppWidth.chip * 2, child: tabs),
        child: column([
          if (phone) tabs,
          if (rows.isEmpty && _filters.any)
            _NothingAhead(filtered: true, onClear: () => _setFilters(const CalFilters()))
          else if (rows.isEmpty)
            AppEmpty(
              key: const ValueKey('cal.coming.empty'),
              icon: Icons.event_available_outlined,
              title: 'r2_sch_empty_title'.tr,
              message: 'r2_sch_empty_sub'.tr,
              actionLabel: 'r2_sch_schedule'.tr,
              onAction: () => _add(),
            )
          else
            ...rows,
          if (_agendaDays < 56)
            Center(
              child: AppButton.secondary(
                key: const ValueKey('cal.agenda.more'),
                label: t('عرض أسبوعين آخرين', 'Show the next two weeks'),
                size: AppButtonSize.sm,
                onPressed: () {
                  setState(() => _agendaDays += calAgendaDays);
                  _load();
                },
              ),
            ),
        ]),
      ),
      AppCard(
        title: t('السابقة والمنتهية', 'Past and ended'),
        action: _showPast
            ? Text(appDigits(t('آخر $_pastDays يومًا', 'Last $_pastDays days')), style: AppType.meta(context))
            : AppButton.ghost(
              size: AppButtonSize.sm, key: const ValueKey('cal.past.toggle'), label: t('اعرضها', 'Show'), onPressed: _togglePast),
        child: !_showPast
            ? Text(t('ما انتهى في آخر أسبوعين، مع تسجيلاته.', 'What ended in the last two weeks, with its recordings.'), style: AppType.meta(context))
            : column([
                if (past.isEmpty && _loading)
                  const CalScheduleSkeleton(view: CalView.agenda, bare: true)
                else if (past.isEmpty)
                  Text(t('لا شيء في هذه الفترة.', 'Nothing in this period.'), style: AppType.meta(context)),
                for (final e in past) ...[T3DayLine(label: _dayLine(calDay(e.wallStart))), T3ListRow(event: e, onTap: () => _tap(e))],
                if (_pastDays < calPastMax)
                  Center(
                    child: AppButton.secondary(
                      key: const ValueKey('cal.past.more'),
                      label: t('عرض أسبوعين سابقين', 'Show two earlier weeks'),
                      size: AppButtonSize.sm,
                      onPressed: () {
                        setState(() => _pastDays += calPastStep);
                        _load();
                      },
                    ),
                  ),
              ]),
      ),
    ]);
  }

  Widget _page(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= calWideBreakpoint;
      if (_t2b) return _teacherPage(context, wide: wide);
      final view = _listOnly ? CalView.agenda : (_view ?? (wide ? CalView.week : CalView.agenda));
      final all = _all;
      // a student's past list ignores the device filters
      final shown = _s2 ? all : _filters.apply(all);
      if (_s2 && (!_showPast || _links)) {
        return BasePage(
          appBar: !widget.asTab && Navigator.of(context).canPop() ? AppHeader(title: _pageTitle) : null,
          child: SafeArea(bottom: false, child: _studentPage(context, all, wide: wide)),
        );
      }
      final main = _main(context, view, all, shown, wide: wide, width: box.maxWidth);
      if (_ownHero) {
        // the hero scrolls away above the page; the sidebar stands on the end side (Tea2Schedule / Stu2Schedule web)
        final body = !wide
            ? main
            : Align(alignment: Alignment.topCenter, child: ConstrainedBox(constraints: BoxConstraints(maxWidth: AppWidth.reading.max), child: main));
        return BasePage(
          child: SafeArea(
            bottom: false,
            child: NestedScrollView(
              headerSliverBuilder: (context, _) => [
                SliverToBoxAdapter(child: _stuHero(context, all)),
              ],
              body: body,
            ),
          ),
        );
      }
      if (!wide || _links) {
        return BasePage(
          floatingActionButton: _dept || _links ? null : _fab(context),
          child: SafeArea(
            bottom: false,
            child: NotificationListener<ScrollNotification>(onNotification: _onScroll, child: main),
          ),
        );
      }
      return BasePage(
        child: SafeArea(
          bottom: false,
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(width: 300, child: _sidebar(context, view, all, shown)),
            VerticalDivider(width: 1, color: context.colors.divider),
            Expanded(child: main),
          ]),
        ),
      );
    });
  }

  /// Opened over another page: it wears its own header.
  bool get _pushed => !widget.asTab && Navigator.of(context).canPop();

  String get _pageTitle =>
      widget.title ?? (_dept ? t('تقويم الإدارة', 'Department calendar') : t('جدولي', 'My schedule'));

  /// The phone's ONE floating button (H10): a round "+" for a new meeting; "Meet now" is the header's video icon.
  /// Every list and time grid ends with [_fabRoomOf] of free space, so at the end it never sits on a row; while the
  /// person scrolls down through rows it slides away ([_onScroll]) and comes back on a scroll up or at the end.
  Widget? _fab(BuildContext context) {
    final c = context.colors;
    final hidden = _fabHidden;
    final dur = MediaQuery.of(context).disableAnimations ? Duration.zero : const Duration(milliseconds: 200);
    return AnimatedSlide(
      offset: hidden ? const Offset(0, 1.6) : Offset.zero,
      duration: dur,
      curve: Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: hidden ? 0 : 1,
        duration: dur,
        child: IgnorePointer(
          ignoring: hidden,
          child: ExcludeFocus(
            excluding: hidden,
            child: FloatingActionButton(
              key: const ValueKey('cal.new_meeting'),
              heroTag: 'cal_add',
              tooltip: t('اجتماع جديد', 'New meeting'),
              onPressed: () => _add(),
              backgroundColor: c.primaryFill,
              foregroundColor: c.onHero,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.block - AppSpace.xxs)),
              child: const Icon(Icons.add_rounded, size: AppIconSize.lg + 4),
            ),
          ),
        ),
      ),
    );
  }

  /// The floating button is out of the way (the person is scrolling down through rows).
  bool _fabHidden = false;

  /// A user's scroll down a list / grid tucks the floating button away; a scroll up, or reaching the end (where
  /// [_fabRoomOf] keeps the last row clear of it), brings it back. Horizontal scrolls (filter chips) are ignored.
  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical || _dept) return false;
    var hide = _fabHidden;
    if (n is UserScrollNotification) {
      if (n.direction == ScrollDirection.reverse && n.metrics.extentAfter > 0) hide = true;
      if (n.direction == ScrollDirection.forward) hide = false;
    } else if (n is ScrollEndNotification && n.metrics.extentAfter <= 0) {
      hide = false;
    }
    if (hide != _fabHidden) setState(() => _fabHidden = hide);
    return false;
  }

  /// Free space under a phone list / grid for the floating button: its 56 + the 16 margin + 24 air, plus the
  /// bottom safe area the button sits above.
  static const double _fabRoom = 96;
  double _fabRoomOf(BuildContext context) => _fabRoom + MediaQuery.paddingOf(context).bottom;

  // ── desktop sidebar ──────────────────────────────────────────────────────
  Widget _sidebar(BuildContext context, CalView view, List<CalEvent> all, List<CalEvent> shown) {
    final c = context.colors;
    final now = _nowUtc;
    final keys = _liveKeys;
    final next = shown.where((e) => !e.cancelled && !e.declined && !calIsOver(e, now, liveKeys: keys)).toList()..sort((a, b) => a.start.compareTo(b.start));
    final invites = [for (final e in all) if (e.isMeeting && e.myStatus == 'pending' && !calIsOver(e, now)) e];
    final days = _daysOf(view);
    final list = view == CalView.agenda;
    return ColoredBox(
      color: c.cardBg,
      // a short column, built whole (a lazy list would leave the filters unbuilt below the fold)
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.lg - 6, AppSpace.md, AppSpace.lg),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (!widget.asTab) ...[
            Row(children: [
              if (Navigator.of(context).canPop()) ...[
                const AppBackButton(),
                const SizedBox(width: AppSpace.xxs),
              ],
              Expanded(child: Semantics(header: true, child: Text(_pageTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.pageTitle(context)))),
              const HelpInfoButton(pageId: 'calendar'),
            ]),
            const SizedBox(height: AppSpace.xxs / 2),
          ],
          // a teacher's hero carries the date, New meeting and Meet now (T2b)
          ...[
            Padding(
              padding: const EdgeInsetsDirectional.only(start: AppSpace.xxs / 2, bottom: AppSpace.md),
              child: Text(AppTime.date(now, pattern: 'EEEE d MMMM'), style: AppType.meta(context)),
            ),
            AppButton.primary(
              key: const ValueKey('cal.new_meeting'),
              label: t('اجتماع جديد', 'New meeting'),
              icon: Icons.add_rounded,
              expand: true,
              onPressed: () => _add(),
            ),
          ],
          if (!_dept) ...[
            const SizedBox(height: AppSpace.xs),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: QuickMeetingButton(orgId: widget.orgId, api: widget.api, onDone: _refresh),
            ),
          ],
          const SizedBox(height: AppSpace.lg - 6),
          if (!_listOnly) ...[
            CalMonthPicker(
              month: _pickerMonth,
              selected: list ? calDay(_nowWall) : _anchor,
              today: calDay(_nowWall),
              rangeStart: view == CalView.week ? days.first : null,
              rangeEnd: view == CalView.week ? days.last : null,
              dotsOf: (d) => _dotsOf(shown, d),
              pausedOf: (d) => _pauses.any((p) => p.covers(d)),
              onPick: (d) => _go(list || view == CalView.month ? CalView.day : view, d),
              onMonth: (dir) => setState(() => _pickerMonth = DateTime(_pickerMonth.year, _pickerMonth.month + dir)),
            ),
            const SizedBox(height: AppSpace.lg - 6),
          ],
          if (next.isNotEmpty) ...[
            CalUpNextCard(event: next.first, nowUtc: now, live: calIsLive(next.first, now, liveKeys: keys), onTap: () => _tap(next.first)),
            const SizedBox(height: AppSpace.md - 2),
          ],
          if (invites.isNotEmpty) ...[
            CalInvitesCard(invites: invites, actions: _actions),
            const SizedBox(height: AppSpace.md - 2),
          ],
          if (!_dept)
            CalFilterPanel(
              counts: _countsOf(view, all),
              filters: _filters,
              onCat: (k) => _setFilters(_filters.toggleCat(k)),
              orgs: calOrgsOf(all),
              onOrg: (id) => _setFilters(_filters.toggleOrg(id)),
            ),
        ]),
      ),
    );
  }

  /// The filters' counts: what the list shows on the Scheduled meetings tab, the visible range on the Calendar tab.
  Map<CalCat, int> _countsOf(CalView view, List<CalEvent> all) {
    if (view != CalView.agenda) return calCountsByCat(calSlice(all, _range.$1.toUtc(), _range.$2.toUtc()));
    final now = _nowUtc, keys = _liveKeys;
    return calCountsByCat(all.where((e) => calIsOver(e, now, liveKeys: keys) == _showPast));
  }

  Widget _tabs(BuildContext context, CalView view, {required bool wide, bool expand = false}) => CalPageTabs(
        index: _links ? 2 : (view == CalView.agenda ? 0 : 1),
        links: scheduleLinksOn,
        invites: _chunk?.pending ?? 0,
        expand: expand,
        onChanged: (i) => _setTab(i, wide: wide),
      );

  // ── header (phone / tablet) ──────────────────────────────────────────────
  Widget _header(BuildContext context, CalView view) {
    final c = context.colors;
    final canPop = !widget.asTab && Navigator.of(context).canPop();
    final monthTitle = calTitleFor(view == CalView.day || view == CalView.week ? CalView.month : view, _anchor, weekFrom: _weekFrom);
    final grid = view != CalView.agenda;
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(canPop ? AppSpace.xxs : AppSpace.md + AppSpace.xxs / 2, AppSpace.xs, AppSpace.xs, AppSpace.xxs),
      child: Row(children: [
        if (canPop) const AppBackButton(),
        Expanded(
          // the list's hero carries the date; on the grid the month is the title, and opens the mini month
          child: !grid && _ownHero
              ? const SizedBox.shrink()
              : !grid
              ? Semantics(header: true, child: Text(_pageTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.pageTitle(context)))
              : Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Semantics(
                    button: true,
                    label: t('اختر يوماً', 'Pick a day'),
                    child: InkWell(
                      key: const ValueKey('cal.month_toggle'),
                      borderRadius: BorderRadius.circular(AppRadius.chip),
                      onTap: () => setState(() {
                        _pickerOpen = !_pickerOpen;
                        _pickerMonth = DateTime(_anchor.year, _anchor.month);
                      }),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Flexible(
                            child: Text(monthTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.pageTitle(context)),
                          ),
                          AnimatedRotation(
                            turns: _pickerOpen ? 0.5 : 0,
                            duration: AppMotion.of(context).base,
                            child: Icon(Icons.expand_more_rounded, size: AppIconSize.lg - 2, color: appInk(context, c.primary)),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
        ),
        if (!_dept) QuickMeetingButton(icon: true, orgId: widget.orgId, api: widget.api, onDone: _refresh),
        const HelpInfoButton(pageId: 'calendar'),
        if (grid) _TodayButton(onTap: _today, isToday: _atToday),
        _MoreMenu(onRefresh: _refresh, onExport: _export),
      ]),
    );
  }

  Widget _toolbar(BuildContext context, CalView view, {required bool wide}) {
    final c = context.colors;
    final title = calTitleFor(view, _anchor, weekFrom: _weekFrom);
    final canPop = !widget.asTab && Navigator.of(context).canPop();
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.sm, AppSpace.sm),
      decoration: BoxDecoration(color: c.cardBg, border: Border(bottom: BorderSide(color: c.divider))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          if (canPop && !wide) ...[
            const AppBackButton(),
            const SizedBox(width: AppSpace.xxs),
          ],
          // the track hugs its two tabs instead of stretching across the toolbar
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: _ownHero || _listOnly
                  ? const SizedBox.shrink()
                  : ConstrainedBox(constraints: const BoxConstraints(maxWidth: AppWidth.strip), child: _tabs(context, view, wide: wide, expand: true)),
            ),
          ),
          if (_loading && _chunk != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm - 2),
              child: SizedBox(width: AppSpace.xxxl - 4, child: LinearProgressIndicator(minHeight: AppSpace.xxs - 1, borderRadius: BorderRadius.circular(AppRadius.pill), color: c.primary, backgroundColor: c.inputBg)),
            ),
          if (!scheduleLinksOn) const MeetingLinksIcon(),
          // a student's hero already carries the More menu
          if (!_s2) _MoreMenu(onRefresh: _refresh, onExport: _export),
        ]),
        if (view != CalView.agenda) ...[
          const SizedBox(height: AppSpace.sm),
          Row(children: [
            _TodayButton(onTap: _today, isToday: _atToday, outlined: true),
            const SizedBox(width: AppSpace.xs - 2),
            IconButton(tooltip: t('السابق', 'Previous'), onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left_rounded)),
            IconButton(tooltip: t('التالي', 'Next'), onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right_rounded)),
            const SizedBox(width: AppSpace.xs - 2),
            Expanded(
              child: Semantics(header: true, child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.pageTitle(context))),
            ),
            CalViewSwitch(view: view, views: calGridViews, onView: (v) => _go(v, _anchor)),
          ]),
        ],
      ]),
    );
  }

  // ── main column ──────────────────────────────────────────────────────────
  Widget _main(BuildContext context, CalView view, List<CalEvent> all, List<CalEvent> shown, {required bool wide, required double width}) {
    final c = context.colors;
    // the Links tab wears the list's chrome (the title, the tabs), then the links view
    if (_links) view = CalView.agenda;
    final tablet = !wide && width >= 700;
    final pending = _chunk?.pending ?? 0;
    final firstPending = all.where((e) => e.isMeeting && e.myStatus == 'pending' && !calIsOver(e, _nowUtc)).firstOrNull;
    final grid = view != CalView.agenda;
    final children = <Widget>[
      if (_student && !_s2 && view == CalView.agenda) _studentHero(context, shown),
      // a student's own list: the hero carries the tabs, "+" and the More menu (Stu2Schedule)
      if (_s2 && !grid)
        const SizedBox.shrink()
      else if (wide || tablet) _toolbar(context, view, wide: wide)
      else ...[
        _header(context, view),
        if (!_ownHero && !_listOnly)
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.xs),
            child: _tabs(context, view, wide: false, expand: true),
          ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !_pickerOpen || !grid
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.xxs, AppSpace.sm, AppSpace.xs),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(AppSpace.xs - 2, AppSpace.xxs, AppSpace.xs - 2, AppSpace.xs),
                    decoration: BoxDecoration(color: c.cardBg, borderRadius: AppRadius.cardAll, border: Border.all(color: c.divider, width: AppBorder.hairline)),
                    child: CalMonthPicker(
                      month: _pickerMonth,
                      selected: _anchor,
                      today: calDay(_nowWall),
                      dotsOf: (d) => _dotsOf(shown, d),
                      pausedOf: (d) => _pauses.any((p) => p.covers(d)),
                      onPick: (d) {
                        _pickerOpen = false;
                        _go(view, d);
                      },
                      onMonth: (dir) => setState(() => _pickerMonth = DateTime(_pickerMonth.year, _pickerMonth.month + dir)),
                    ),
                  ),
                ),
        ),
        if (grid)
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.xxs),
            child: CalViewSwitch(view: view, views: calGridViews, onView: (v) => _go(v, _anchor), expand: true),
          ),
      ],
      // on the list the chips ride with the rows ([_agenda]), so the first event stays high on a phone
      if (!wide && !_dept && grid && (!_s2 || _filters.any))
        Padding(
          padding: EdgeInsets.only(top: tablet ? AppSpace.xs : AppSpace.xxs / 2, bottom: AppSpace.xxs),
          child: CalFilterChips(
            counts: _countsOf(view, all),
            filters: _filters,
            onCat: (k) => _setFilters(_filters.toggleCat(k)),
            orgs: calOrgsOf(all),
            onOrg: (id) => _setFilters(_filters.toggleOrg(id)),
          ),
        ),
      if (!wide && _loading && _chunk != null)
        LinearProgressIndicator(minHeight: AppSpace.xxs / 2, color: c.primary, backgroundColor: c.background)
      else if (!wide)
        const SizedBox(height: AppSpace.xxs / 2),
      if (_error != null && _chunk != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs - 2, AppSpace.md, AppSpace.xs - 2),
          child: AppBanner(
            icon: Icons.cloud_off_rounded,
            text: _error!,
            color: c.danger,
            action: IconButton(tooltip: t('أعد المحاولة', 'Try again'), onPressed: _refresh, icon: const Icon(Icons.refresh_rounded)),
          ),
        ),
      if (pending > 0 && !wide && firstPending != null && view != CalView.agenda)
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs - 2, AppSpace.md, AppSpace.xs - 2),
          child: AppBanner(
            icon: Icons.mark_email_unread_rounded,
            color: c.primary,
            text: t('عندك $pending ${pending == 1 ? 'دعوة' : 'دعوات'} بانتظار ردك', 'You have $pending invitation${pending == 1 ? '' : 's'} awaiting your answer'),
            action: IconButton(tooltip: t('عرض', 'Open'), onPressed: () => _openMeeting(firstPending.meetingId!), icon: const Icon(Icons.open_in_new_rounded)),
          ),
        ),
      Expanded(
        child: !_links
            ? _content(context, view, all, shown, wide: wide)
            : AppRefresh(
                onRefresh: _refresh,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xl + MediaQuery.paddingOf(context).bottom),
                  children: [AppWidthBox(width: AppWidth.wide, gutters: false, child: _linksView(widget.role))],
                ),
              ),
      ),
    ];
    final column = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
    if (!_ownHero) return column;
    // under a hero the page's body can be short at first (a small phone, large text): it keeps room for its grid and
    // scrolls instead of overflowing
    return LayoutBuilder(
      builder: (context, box) => box.maxHeight >= _minBody
          ? column
          : SingleChildScrollView(child: SizedBox(height: _minBody, child: column)),
    );
  }

  /// The least height the page's body lays out in under a hero.
  static const double _minBody = 560;

  Widget _content(BuildContext context, CalView view, List<CalEvent> all, List<CalEvent> shown, {required bool wide}) {
    if (_chunk == null) {
      if (_error != null) {
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpace.lg),
            child: _student
                ? AppErrorState(title: 'sc_sch_error_title'.tr, message: 'sc_sch_error_sub'.tr, onRetry: _refresh)
                : AppEmpty(
                    icon: Icons.cloud_off_rounded,
                    title: t('تعذر تحميل جدولك', 'Could not load your schedule'),
                    message: _error,
                    actionLabel: t('أعد المحاولة', 'Try again'),
                    onAction: _refresh,
                  ),
          ),
        );
      }
      return CalScheduleSkeleton(view: view);
    }
    final child = switch (view) {
      CalView.agenda => _agenda(context, all, shown, wide: wide),
      CalView.day => _day(context, shown, wide: wide),
      CalView.week => _week(context, shown, wide: wide),
      CalView.month => _month(context, shown, wide: wide),
    };
    final keyed = KeyedSubtree(key: ValueKey(view == CalView.agenda ? 'list|$_showPast' : '${view.name}|$_anchor'), child: child);
    final animated = AnimatedSwitcher(
      duration: AppMotion.of(context).base,
      switchInCurve: AppMotion.curve,
      switchOutCurve: AppMotion.curve,
      transitionBuilder: (w, anim) {
        final dx = _slide == 0 ? 0.0 : 0.06 * _slide * (Directionality.of(context) == TextDirection.rtl ? -1 : 1);
        return FadeTransition(
          opacity: anim,
          child: SlideTransition(position: Tween(begin: Offset(dx, _slide == 0 ? 0.015 : 0), end: Offset.zero).animate(anim), child: w),
        );
      },
      layoutBuilder: (cur, prev) => Stack(alignment: Alignment.topCenter, children: [...prev, ?cur]),
      child: keyed,
    );
    if (wide || view == CalView.agenda) return animated;
    // phones: a horizontal swipe moves the range (the grids scroll vertically, the swipe stays free)
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() < 300) return;
        final forward = rtl ? v > 0 : v < 0;
        _shift(forward ? 1 : -1);
      },
      child: animated,
    );
  }

  /// The Scheduled meetings tab: what is coming, or (the toggle) what has finished.
  Widget _agenda(BuildContext context, List<CalEvent> all, List<CalEvent> shown, {required bool wide}) {
    final now = _nowUtc, wall = _nowWall, keys = _liveKeys;
    final today = calDay(wall);
    final showOrg = calOrgsOf(shown).where((o) => o.id != 0).length > 1;
    final coming = calComing(shown, now, liveKeys: keys)..sort((a, b) => a.start.compareTo(b.start));
    final live = [for (final e in coming) if (calIsLive(e, now, liveKeys: keys)) e];
    final ahead = [for (final e in coming) if (!live.contains(e)) e];
    final past = calPast(shown, nowUtc: now, nowWall: wall, liveKeys: keys);
    final chips = wide || _dept || _s2
        ? null
        : CalBleed(
            gutter: AppSpace.md,
            child: CalFilterChips(
              counts: _countsOf(CalView.agenda, all),
              filters: _filters,
              onCat: (k) => _setFilters(_filters.toggleCat(k)),
              orgs: calOrgsOf(all),
              onOrg: (id) => _setFilters(_filters.toggleOrg(id)),
            ),
          );
    Widget more(String key, IconData icon, String label, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(top: AppSpace.xxs),
          child: Center(
            child: TextButton.icon(key: ValueKey(key), onPressed: onTap, icon: Icon(icon), label: Text(label)),
          ),
        );

    final Widget list;
    if (_showPast) {
      list = CalAgendaList(
        days: past,
        nowUtc: now,
        liveKeys: keys,
        actions: _actions,
        showOrg: showOrg,
        history: true,
        padding: EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, wide ? AppSpace.xl : _fabRoomOf(context)),
        header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ?chips,
          CalListBar(
            title: t('السابقة والمنتهية', 'Past and ended'),
            actionKey: 'cal.past.toggle',
            actionIcon: Icons.upcoming_rounded,
            actionLabel: t('القادمة', 'Coming up'),
            onAction: _togglePast,
          ),
        ]),
        emptyRange: _loading ? const CalScheduleSkeleton(view: CalView.agenda, bare: true) : _NothingAhead(past: true, filtered: !_s2 && _filters.any, onClear: () => _setFilters(const CalFilters())),
        footer: _pastDays < calPastMax
            ? more('cal.past.more', Icons.history_rounded, t('عرض أسبوعين سابقين', 'Show two earlier weeks'), () {
                setState(() => _pastDays += calPastStep);
                _load();
              })
            : null,
      );
    } else {
      final nothing = coming.isEmpty;
      final todayLeft = coming.where((e) => calDay(e.wallStart) == today && !e.cancelled).length;
      final todayAll = calEventsOnDay(shown, today).where((e) => !e.cancelled).length;
      final inWeek = wall.add(const Duration(days: 7));
      final next = ahead.where((e) => !e.cancelled && !e.declined).firstOrNull;
      list = CalAgendaList(
        days: nothing ? const [] : calAgenda(ahead, from: today, days: _agendaDays, nowWall: wall, pauses: _pauses),
        nowUtc: now,
        liveKeys: keys,
        actions: _actions,
        showOrg: showOrg,
        todayDone: todayLeft == 0 && todayAll > 0,
        padding: EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, wide ? AppSpace.xl : _fabRoomOf(context)),
        header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // a teacher's hero carries today (T2b)
          ...[
          AppReveal(index: 0, group: 'cal.agenda', rise: 8, child: CalTodayHero(
            nowUtc: now,
            left: todayLeft,
            week: ahead.where((e) => !e.cancelled && e.wallStart.isBefore(inWeek)).length + live.length,
            invites: _chunk?.pending ?? 0,
            next: next,
            nextJoinable: next != null && calJoinable(next, now, liveKeys: keys),
            onTapNext: next == null ? null : () => _tap(next),
            onJoinNext: next == null ? null : () => _join(next),
          )),
          const SizedBox(height: AppSpace.md),
          ],
          ?chips,
          CalListBar(
            title: t('القادمة', 'Coming up'),
            actionKey: 'cal.past.toggle',
            actionIcon: Icons.history_rounded,
            actionLabel: t('السابقة والمنتهية', 'Past and ended'),
            onAction: _togglePast,
          ),
          for (final e in live) ...[
            CalLiveNowCard(event: e, nowUtc: now, onTap: () => _tap(e), onJoin: () => _join(e)),
            const SizedBox(height: AppSpace.sm),
          ],
        ]),
        emptyRange: live.isNotEmpty
            ? null
            : _student && !_filters.any
                ? AppEmpty(
                    icon: Icons.event_available_outlined,
                    title: 'sc_sch_empty_title'.tr,
                    message: 'sc_sch_empty_sub'.tr,
                    actionLabel: 'sc_sch_browse'.tr,
                    onAction: () => openExplore(context),
                  )
                : _NothingAhead(filtered: _filters.any, onClear: () => _setFilters(const CalFilters()), onNew: _dept ? null : () => _add()),
        footer: _agendaDays < 56
            ? more('cal.agenda.more', Icons.expand_more_rounded, t('عرض أسبوعين آخرين', 'Show the next two weeks'), () {
                setState(() => _agendaDays += calAgendaDays);
                _load();
              })
            : null,
      );
    }
    final body = AppRefresh(onRefresh: _refresh, child: list);
    if (!wide) return body;
    return Align(alignment: Alignment.topCenter, child: ConstrainedBox(constraints: BoxConstraints(maxWidth: AppWidth.reading.max), child: body));
  }

  Widget _day(BuildContext context, List<CalEvent> shown, {required bool wide}) {
    final keys = _liveKeys;
    final grid = CalTimeGrid(
      key: ValueKey('day-$_anchor'),
      solid: _s2,
      days: [_anchor],
      events: shown,
      pauses: _pauses,
      showHeader: wide,
      bottomPadding: wide || _dept ? 0 : _fabRoomOf(context),
      now: widget.now == null ? null : _nowWall,
      isLive: (e) => calIsLive(e, _nowUtc, liveKeys: keys),
      onTapEvent: _tap,
      onTapSlot: _add,
      onMove: _move,
    );
    if (wide) return grid;
    final week = _daysOf(CalView.week);
    return Column(children: [
      CalWeekStrip(
        days: week,
        selected: _anchor,
        today: calDay(_nowWall),
        dotsOf: (d) => _dotsOf(shown, d),
        onPick: (d) => _go(CalView.day, d, dir: d.isAfter(_anchor) ? 1 : -1),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.md + AppSpace.xxs / 2, AppSpace.xxs / 2, AppSpace.md + AppSpace.xxs / 2, AppSpace.xs - 2),
        child: Row(children: [
          Expanded(
            child: Text(
              '${_dayTitleOf(_anchor)} · ${AppTime.date(AppTime.fromZone(DateTime(_anchor.year, _anchor.month, _anchor.day, 12)), pattern: 'd MMMM')}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.section(context),
            ),
          ),
          Text(
            () {
              final n = calEventsOnDay(shown, _anchor).where((e) => !e.cancelled).length;
              return n == 0 ? t('يوم فارغ', 'Free day') : t('$n ${n == 1 ? 'موعد' : 'مواعيد'}', '$n ${n == 1 ? 'event' : 'events'}');
            }(),
            style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600, color: context.colors.textLight),
          ),
        ]),
      ),
      Expanded(child: grid),
    ]);
  }

  String _dayTitleOf(DateTime d) {
    final diff = calDay(d).difference(calDay(_nowWall)).inDays;
    if (diff == 0) return t('اليوم', 'Today');
    if (diff == 1) return t('غداً', 'Tomorrow');
    return AppTime.date(AppTime.fromZone(DateTime(d.year, d.month, d.day, 12)), pattern: 'EEEE');
  }

  Widget _week(BuildContext context, List<CalEvent> shown, {required bool wide}) {
    final keys = _liveKeys;
    final days = _daysOf(CalView.week);
    return CalTimeGrid(
      key: ValueKey('week-${days.first}'),
      solid: _s2,
      days: days,
      events: shown,
      pauses: _pauses,
      bottomPadding: wide || _dept ? 0 : _fabRoomOf(context),
      now: widget.now == null ? null : _nowWall,
      isLive: (e) => calIsLive(e, _nowUtc, liveKeys: keys),
      onTapEvent: _tap,
      onTapSlot: _add,
      onMove: _move,
      onOpenDay: (d) => _go(CalView.day, d),
    );
  }

  Widget _month(BuildContext context, List<CalEvent> shown, {required bool wide}) {
    if (wide) {
      return CalMonthGrid(
        month: _anchor,
        days: calVisibleDays(CalView.month, _anchor),
        events: shown,
        pauses: _pauses,
        now: widget.now == null ? null : _nowWall,
        onTapDay: (d) => _go(CalView.day, d),
        onTapEvent: _tap,
        onMove: _move,
      );
    }
    // phone: the month as dots on top, the picked day's list below (Apple Calendar)
    final sel = _anchor;
    final day = calAgenda(shown, from: sel, days: 1, nowWall: _nowWall, pauses: _pauses).firstOrNull ??
        CalAgendaDay(day: sel, events: const [], today: sel == calDay(_nowWall));
    return AppRefresh(
      onRefresh: _refresh,
      child: ListView(
        padding: EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.xxs, AppSpace.sm, _fabRoomOf(context)),
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(AppSpace.xxs, AppSpace.xs, AppSpace.xxs, AppSpace.xs),
            decoration: BoxDecoration(color: context.colors.cardBg, borderRadius: AppRadius.cardAll, border: Border.all(color: context.colors.divider, width: AppBorder.hairline)),
            child: CalMonthPicker(
              month: DateTime(sel.year, sel.month),
              selected: sel,
              today: calDay(_nowWall),
              roomy: true,
              showHeader: false,
              dotsOf: (d) => _dotsOf(shown, d),
              pausedOf: (d) => _pauses.any((p) => p.covers(d)),
              onPick: (d) {
                if (d.month != sel.month) {
                  _go(CalView.month, d, dir: d.isAfter(sel) ? 1 : -1);
                } else {
                  setState(() => _anchor = d);
                }
              },
              onMonth: (dir) => _shift(dir),
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
            child: CalAgendaDayCard(
              day: CalAgendaDay(day: day.day, events: day.events, today: day.today, nowAt: day.nowAt, pauses: [for (final p in _pauses) if (p.covers(sel)) p]),
              nowUtc: _nowUtc,
              liveKeys: _liveKeys,
              actions: _actions,
              showOrg: calOrgsOf(shown).where((o) => o.id != 0).length > 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _TodayButton extends StatelessWidget {
  const _TodayButton({required this.onTap, required this.isToday, this.outlined = false});
  final VoidCallback onTap;
  final bool isToday, outlined;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
      child: InkWell(
        key: const ValueKey('cal.today'),
        borderRadius: AppRadius.controlAll,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.xs, minWidth: AppTouch.min),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md - 2, vertical: AppSpace.xs),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: outlined || isToday ? c.cardBg : calTint(c, c.primary, 0.10),
            borderRadius: AppRadius.controlAll,
            border: Border.all(color: outlined ? Color.lerp(c.divider, c.textDark, 0.2)! : (isToday ? c.divider : c.primary.withValues(alpha: 0.3)), width: AppBorder.hairline),
          ),
          // already on today: the button goes quiet (it would change nothing)
          child: Text(t('اليوم', 'Today'), style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: isToday ? c.textMedium : (outlined ? c.textDark : appInk(context, c.primary)))),
        ),
      ),
    );
  }
}

class _MoreMenu extends StatelessWidget {
  const _MoreMenu({required this.onRefresh, required this.onExport, this.color, this.links = true, this.teacher = false, this.round = false});

  /// Drawn as a card-coloured circle beside the hero's "New meeting" pill (the pair reads as one set).
  final bool round;

  /// Null: the entry is left out.
  final VoidCallback? onRefresh, onExport;

  /// The icon's colour (on a hero: the on-hero ink); default the medium text.
  final Color? color;

  /// Lists "Meeting links" while the schedule has no Links tab of its own; [teacher]: always (a teacher's has none).
  final bool links, teacher;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final menu = PopupMenuButton<String>(
      key: const ValueKey('cal.more'),
      tooltip: t('المزيد', 'More'),
      icon: Icon(Icons.more_horiz_rounded, color: round ? appInk(context, c.primary) : (color ?? c.textMedium)),
      shape: RoundedRectangleBorder(borderRadius: AppRadius.cardAll),
      onSelected: (v) {
        if (v == 'refresh') onRefresh?.call();
        if (v == 'ics') onExport?.call();
        if (v == 'links') openMeetingLinks(context);
      },
      itemBuilder: (_) => [
        if (links && !AppConfig.disableList.contains(kMeetingLinksFeatureKey) && (teacher || !scheduleLinksOn))
          PopupMenuItem(
            key: const ValueKey('cal.more.links'),
            value: 'links',
            child: Row(children: [
              const Icon(Icons.link_rounded, size: 20),
              const SizedBox(width: 10),
              Flexible(child: Text(t('روابط الاجتماعات', 'Meeting links'))),
            ]),
          ),
        if (onRefresh != null && !teacher)
          PopupMenuItem(
          key: const ValueKey('cal.more.refresh'),
          value: 'refresh',
          child: Row(children: [const Icon(Icons.refresh_rounded, size: 20), const SizedBox(width: 10), Text(t('تحديث', 'Refresh'))]),
        ),
        if (onExport != null)
          PopupMenuItem(
          key: const ValueKey('cal.more.ics'),
          value: 'ics',
          child: Row(children: [
            const Icon(Icons.ios_share_rounded, size: 20),
            const SizedBox(width: 10),
            Flexible(child: Text(t('تصدير إلى التقويم (.ics)', 'Export to calendar (.ics)'))),
          ]),
        ),
      ],
    );
    // the reload is a visible button of its own, in the brand orange (D-2862); the menu keeps the rest
    if (onRefresh == null && round) {
      return Padding(
        padding: const EdgeInsetsDirectional.only(start: AppSpace.xs),
        child: Material(
          color: c.cardBg,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: SizedBox.square(dimension: AppTouch.min - AppSpace.xs, child: Center(child: menu)),
        ),
      );
    }
    if (onRefresh == null) return menu;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      AppRefreshAction(key: const ValueKey('cal.refresh'), onRefresh: () async => onRefresh!(), color: color == null ? null : (teacher ? ensureContrast(c.accent2, [set.heroA, set.heroMid, set.heroEnd], min: 4) : refreshInk(context, onHero: true))),
      menu,
    ]);
  }
}

class _NothingAhead extends StatelessWidget {
  const _NothingAhead({required this.filtered, required this.onClear, this.past = false, this.onNew});
  final bool filtered, past;
  final VoidCallback onClear;
  final VoidCallback? onNew;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xl),
      child: Column(children: [
        Container(
          width: AppSpace.xxxl + AppSpace.lg,
          height: AppSpace.xxxl + AppSpace.lg,
          decoration: BoxDecoration(shape: BoxShape.circle, color: c.blockSky),
          child: Icon(past ? Icons.history_rounded : Icons.event_available_rounded, size: AppIconSize.hero, color: c.blockAccentInk(c.accent3, c.blockSky)),
        ),
        const SizedBox(height: AppSpace.md),
        Text(past ? t('لا شيء هنا بعد', 'Nothing here yet') : t('لا شيء قادم', 'Nothing coming up'), textAlign: TextAlign.center, style: AppType.section(context)),
        const SizedBox(height: AppSpace.xxs),
        Text(
          filtered
              ? t('بعض الأنواع مخفية بالمرشّحات', 'Some kinds are hidden by the filters')
              : past
                  ? t('ستجد هنا مواعيدك المنتهية والاجتماعات المغلقة', 'What has finished and meetings that were closed show up here')
                  : t('ستظهر هنا محاضراتك وامتحاناتك واجتماعاتك', 'Your classes, exams and meetings show up here'),
          textAlign: TextAlign.center,
          style: AppType.body(context),
        ),
        if (filtered) ...[
          const SizedBox(height: AppSpace.xs),
          TextButton(onPressed: onClear, child: Text(t('إظهار الكل', 'Show everything'))),
        ] else if (onNew != null) ...[
          const SizedBox(height: AppSpace.md),
          AppButton.primary(label: t('اجتماع جديد', 'New meeting'), icon: Icons.add_rounded, onPressed: onNew),
        ],
      ]),
    );
  }
}

/// A student's schedule hero (plain values): the date as the kicker, the live class (with "Join the class", the
/// page's ONE forward button) or the next thing, or a calm "nothing coming".
class ScScheduleHero extends StatelessWidget {
  const ScScheduleHero({super.key, required this.date, this.liveTitle, this.nextTitle, this.nextAt, this.onJoin});
  final String date;
  final String? liveTitle, nextTitle, nextAt;
  final VoidCallback? onJoin;

  @override
  Widget build(BuildContext context) {
    final word = 'sc_sch_on_now'.tr;
    final title = liveTitle != null
        ? '$liveTitle $word'
        : nextTitle != null
            ? 'sc_sch_next'.tr.replaceAll('{title}', nextTitle!)
            : 'sc_sch_nothing'.tr;
    return AppHero(
      overlap: false,
      kicker: date,
      title: title,
      squiggle: liveTitle != null ? word : null,
      subtitle: liveTitle == null ? nextAt : null,
      actions: [
        if (liveTitle != null && onJoin != null)
          AppBreathe(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: AppButton.hot(label: 'sc_sch_join'.tr, icon: Icons.play_arrow_rounded, onPressed: onJoin),
          ),
      ],
    );
  }
}

/// A teacher's schedule hero (Tea2Schedule, R2 "C", plain values): a slim title band and ONE toolbar.
///
///   wide   My schedule / the week · the week's counts as quiet glass chips at the end / what is on now
///          ───────────────────────────────────────────────────────
///          [ My timetable | Calendar | Coming up ]          [ + New meeting ▾ ] [ ⋮ ]
///   phone  the title (⋮ at its end) → the chips (one scrolling row) → [ + New meeting ▾ ] → the tabs
///
/// The split primary's main part schedules a meeting; ▾ (inside the button) lists "Schedule a meeting" and "Start a
/// meeting now". ⋮ holds "Meeting links" (a page of its own) and the .ics export. [onRefresh] is given only where no
/// header above has the refresh. A zero count draws no chip.
enum T2bScheduleTab { timetable, calendar, upcoming }

class T2bScheduleHero extends StatelessWidget {
  const T2bScheduleHero({
    super.key,
    required this.from,
    required this.to,
    required this.live,
    required this.meetings,
    required this.exams,
    required this.invites,
    required this.tab,
    required this.onTab,
    this.timetable = true,
    this.kicker,
    this.line,
    this.onNew,
    this.onMeetNow,
    this.onExport,
    this.onRefresh,
  });

  /// The first and last day of the week shown ("22", "28 November").
  final String from, to;
  final int live, meetings, exams, invites;

  final T2bScheduleTab tab;
  final ValueChanged<T2bScheduleTab> onTab;

  /// The timetable has a tab (not on a server without one).
  final bool timetable;

  /// [kicker] is no longer drawn (the week line carries the dates); kept for callers.
  final String? kicker, line;
  final VoidCallback? onNew, onMeetNow, onExport, onRefresh;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final chips = <Widget>[
      if (live > 0)
        _HeroCountChip(
          dot: true,
          label: appDigits(countText(live,
              ar1: 'حصة مباشرة واحدة', ar2: 'حصتان مباشرتان', arFew: '{n} حصص مباشرة', arMany: '{n} حصة مباشرة', en1: '1 live class', en: '{n} live classes')),
        ),
      if (meetings > 0)
        _HeroCountChip(
          label: appDigits(countText(meetings, ar1: 'اجتماع واحد', ar2: 'اجتماعان', arFew: '{n} اجتماعات', arMany: '{n} اجتماعًا', en1: '1 meeting', en: '{n} meetings')),
        ),
      if (exams > 0)
        _HeroCountChip(
          label: appDigits(countText(exams, ar1: 'اختبار واحد', ar2: 'اختباران', arFew: '{n} اختبارات', arMany: '{n} اختبارًا', en1: '1 exam', en: '{n} exams')),
        ),
      if (invites > 0)
        _HeroCountChip(
          label: appDigits(countText(invites,
              ar1: 'دعوة واحدة تنتظر ردّك',
              ar2: 'دعوتان تنتظران ردّك',
              arFew: '{n} دعوات تنتظر ردّك',
              arMany: '{n} دعوة تنتظر ردّك',
              en1: '1 invitation waiting',
              en: '{n} invitations waiting')),
        ),
    ];
    // «جدولي» · «التقويم» · «القادمة» (W32)
    final order = [if (timetable) T2bScheduleTab.timetable, T2bScheduleTab.calendar, T2bScheduleTab.upcoming];
    final tabs = T2bHeroPills(
      index: math.max(0, order.indexOf(tab)),
      onChanged: (i) => onTab(order[i]),
      items: [
        if (timetable) T2bPill('ttb_tab'.tr, icon: Icons.calendar_view_week_rounded, key: 'cal.tab.timetable'),
        T2bPill('t2_sch_tab_cal'.tr, icon: Icons.calendar_month_outlined, key: 'cal.tab.calendar'),
        T2bPill('sch_tab_upcoming'.tr, icon: Icons.groups_outlined, count: invites, key: 'cal.tab.list'),
      ],
    );
    final meetNow = onMeetNow != null && !AppConfig.disableList.contains(kQuickMeetingFeatureKey);
    final split = onNew == null
        ? null
        : AppSplitButton(
            mainKey: const ValueKey('cal.new_meeting'),
            menuKey: const ValueKey('cal.new_meeting.more'),
            label: 't2_sch_new_meeting'.tr,
            icon: Icons.add_rounded,
            menuTooltip: 'r2_sch_new_options'.tr,
            onPressed: onNew!,
            items: [
              AppSplitItem(itemKey: const ValueKey('cal.new_meeting.schedule'), icon: Icons.event_rounded, label: 'r2_sch_schedule'.tr, onTap: onNew!),
              if (meetNow)
                AppSplitItem(itemKey: const ValueKey('cal.meet_now'), icon: Icons.sensors_rounded, label: 'r2_sch_meet_now'.tr, onTap: onMeetNow!),
            ],
          );
    final more = onExport == null && onRefresh == null
        ? null
        : _MoreMenu(onRefresh: onRefresh, onExport: onExport, color: c.onHero, teacher: true);
    final week = 'r2_sch_week'.tr.replaceAll('{from}', from).replaceAll('{to}', to);

    if (wide) {
      return AppHero(
        wipe: false,
        title: 'r2_sch_title'.tr,
        subtitle: week,
        trailing: chips.isEmpty
            ? null
            : Align(
                alignment: AlignmentDirectional.topEnd,
                child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, alignment: WrapAlignment.end, children: chips),
              ),
        bottom: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          if ((line ?? '').isNotEmpty) ...[
            Text(line!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.onHeroMuted)),
            const SizedBox(height: AppSpace.md),
          ],
          Container(height: AppBorder.hairline, color: c.heroGlassBorder),
          const SizedBox(height: AppSpace.md),
          Row(children: [
            Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: tabs)),
            if (split != null) ...[const SizedBox(width: AppSpace.md), split],
            if (more != null) ...[const SizedBox(width: AppSpace.xxs), more],
          ]),
        ]),
      );
    }
    return AppHero(
      wipe: false,
      title: 'r2_sch_title'.tr,
      subtitle: week,
      headAction: more,
      bottom: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (chips.isNotEmpty) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(children: [
              for (var i = 0; i < chips.length; i++) ...[if (i > 0) const SizedBox(width: AppSpace.xs), chips[i]],
            ]),
          ),
          const SizedBox(height: AppSpace.md),
        ],
        if (split != null) ...[
          Align(alignment: AlignmentDirectional.centerStart, child: split),
          const SizedBox(height: AppSpace.md),
        ],
        tabs,
      ]),
    );
  }
}

/// One quiet glass chip of the hero's counts ("3 live classes"); [dot] marks the live one.
class _HeroCountChip extends StatelessWidget {
  const _HeroCountChip({required this.label, this.dot = false});

  final String label;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
      decoration: BoxDecoration(
        color: c.heroGlass,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (dot) ...[
          Container(width: AppSpace.xs, height: AppSpace.xs, decoration: BoxDecoration(color: c.liveBase, shape: BoxShape.circle)),
          const SizedBox(width: AppSpace.xs - AppSpace.hair),
        ],
        Text(label, maxLines: 1, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}
