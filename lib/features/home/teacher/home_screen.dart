// lib/features/home/teacher/home_screen.dart — the INSTRUCTOR home (Track B.5).
//
//   teacher home v2 (the student home's reading order): the hero holds the greeting with Go live, the figures and
//   two glass count chips (round 2, D-2320, teacher_home_peek.dart) — "Needs your attention" and "Today's schedule",
//   each opening its side panel (a bottom sheet on phones): the to-do list (else the pending counts, else all caught
//   up) and today's sessions (the running one first with Enter room). Kill switch `teacher_home.hero_chips`: off →
//   round 1's two glass panels on the hero ("Your tasks" · "Today"). The body: live now · the first steps (a first visit) ·
//   "My library", the bookcase of my courses and books (/me/home `shelf`, teacher_home_shelf.dart; the course tiles
//   when it is absent / off) beside money · inbox · profile review · ads · organizations. The notes below are the
//   older layout's, kept for the parts that did not move.
//
//   header      TeacherHomeHero: the forest greeting card (D-631) — time chip · the avatar ring (the day's sessions
//               done) · "Good morning, name" · the day line · Go live as its ONE call to action · ContextSwitcher;
//               on desktop it sits beside the Today card at one height (the premium dashboard layout)
//   Personal:   live now   the meetings I'm invited to that are live (HomeLiveNow, one-tap Join) — only while they
//                          run; the page's one strong accent
//               shortcuts  phone only: courses · schedule · analysis · earnings (AppShortcutGrid, 2 × 2)
//               needs you  ONE slim row of pills (HomeStatStrip), the counts above zero only: attendance not taken ·
//                          grading · material missing · enrollment requests · payout pending — every count drawn
//                          ONCE on the page; hidden while nothing waits (the greeting's line says "all caught up")
//               today      today's sessions as a ribbon that draws in once (the page's one memorable element),
//                          then one line per session (live first, lightly tinted, "Ends in …" and its "Enter room"
//                          button — long-press: the guest link; no separate "Live now" card), 3 + "Show all" → the
//                          course; a free day folds by itself ("No sessions today · Next: … · Sun 1")
//               courses    the courses with most students as course tiles (a sideways row on phones, three in a
//                          section card on desktop)
//               figures    students · rating · earnings this month · today's sessions as four stat cards (→ analytics)
//               inbox      the inbox preview from /me/home (older server: the self-fetching card); in the side
//                          column on a wide window, with the published ring and the enrollments line
//               ads · organizations
//   Every section folds from its title (HomeSection, remembered per user on the device). "Coming up" left the
//   home (the timetable tab has the week; the folded line of a free day names the next session).
//   Organization: OrgMemberHome of the selected organization.
//
// Data: TeacherHomeProvider — GET /api/v1/teacher/dashboard (stats, courses, schedule, pending) and GET /me/home
// (earnings, inbox preview, unread; hidden on an older server), awaited together → ONE skeleton, then the body;
// a failure shows AppErrorState (retried by itself when the connection comes back), pull-to-refresh via AppRefresh.
// The screen is kept alive: it loads once per signed-in user (ensureLoaded), never again after a /login as the
// same account. TeacherHomeBody takes plain values (test/ui/teacher_home_layout_test.dart).
import 'dart:math' as math;

import 'package:flutter_education_app/core/routing/deferred_screens.dart';
import 'package:flutter_education_app/core/personal_access.dart' show PersonalAccess, enablePersonalFix, enablePersonalLabel;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/home/teacher/add_class_materials_page.dart' show openAddClassMaterials;
import 'package:flutter_education_app/core/app_identity.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/core/home/me_home.dart' show MeHomeService, MeLiveRoom, MeOnboardingItem;
import 'package:flutter_education_app/core/offline/app_connectivity.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/context_switcher.dart';
import 'package:flutter_education_app/design/home_kit.dart';
import 'package:flutter_education_app/design/sync_status_chip.dart' show SyncStatusChip;
import 'package:flutter_education_app/core/offline/sync/sync_status.dart' show SyncStatus;
import 'package:flutter_education_app/design/home_a2.dart';
import 'package:flutter_education_app/features/ads/ads_pages.dart';
import 'package:flutter_education_app/features/org/home_org_mix.dart';
import 'package:flutter_education_app/features/org/org_home_tab.dart' show homeTabs;
// (OrgMemberHome is built through deferredOrgMemberHome)
import 'package:flutter_education_app/features/org/org_member_today.dart' show orgTodayEpoch;
import 'package:flutter_education_app/features/courses/course_list_card.dart';
import 'package:flutter_education_app/features/courses/teacher/courses_screen.dart' show teacherPlanPrice;
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrencyX;
import 'package:flutter_education_app/utils/widget/app_network_image.dart';
import 'package:flutter_education_app/features/courses/course_scope.dart' show CourseScope;
import 'package:flutter_education_app/features/help/help_info_button.dart';
import 'package:flutter_education_app/features/messaging/inbox/inbox_page.dart' show kInboxFeatureKey;
import 'package:flutter_education_app/features/messaging/inbox/unified_inbox.dart'
    show InboxEntry, InboxEntryCard, InboxItem, InboxScreen, inboxEntryCounts, inboxEntryShown;
import 'package:flutter_education_app/features/home/teacher/dashboard/Teacher_dashboard_provider.dart';
import 'package:flutter_education_app/features/home/student/home_live.dart' show joinHomeLiveRoom;
import 'package:flutter_education_app/features/home/teacher/t1_home_parts.dart';
import 'package:flutter_education_app/features/home/teacher/t1_home_cards.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits, appNumber;
import 'package:flutter_education_app/features/teachers/teacher_onboarding.dart' show TeacherHubPage;
import 'package:flutter_education_app/features/payments/enrollment_request/teacher_transfers_screen.dart' show TeacherTransfersScreen;
import 'package:flutter_education_app/features/live/meeting_links_page.dart' show openMeetingLinks, kMeetingLinksFeatureKey;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Columns, T2Scope;
import 'package:flutter_education_app/design/chrome_button.dart' show ChromeBar;
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/home/student/home_screen.dart' show orgModeDaySummary;
import 'package:flutter_education_app/features/home/teacher/go_live.dart' show kQuickLiveFeatureKey;
import 'package:flutter_education_app/features/home/teacher/go_live_sheet.dart' show GoLiveEntry;
import 'package:flutter_education_app/features/home/teacher/queue_work_items.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_home_extra.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_home_shelf.dart';
import 'package:flutter_education_app/features/home/student/home_hero_panels.dart' show StudentHeroPanels;
import 'package:flutter_education_app/features/home/teacher/teacher_home_peek.dart';
import 'package:flutter_education_app/features/store/manage/store_manage_api.dart' show kStoreManageFeatureKey;
import 'package:flutter_education_app/features/store/manage/store_manage_pages.dart' show StoreManagePage;
import 'package:flutter_education_app/features/store/store_item_page.dart' show StoreItemPage;
import 'package:flutter_education_app/features/home/home_application_card.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_home_provider.dart';
import 'package:flutter_education_app/features/profile/teacher/payout/teacher_payouts_screen.dart';
import 'package:flutter_education_app/features/home/teacher/todo/teacher_todo_api.dart' show sendTodoChoice;
import 'package:flutter_education_app/features/home/teacher/todo/teacher_todo_models.dart';
import 'package:flutter_education_app/features/home/teacher/todo/teacher_todo_widgets.dart' show TeacherTodoCard;
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/messaging/notification/notifications_provider.dart';
import 'package:flutter_education_app/features/courses/teacher/component/teacher_stats.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart';
import 'package:flutter_education_app/features/sessions/teacher/sessions_provider.dart';
import 'package:flutter_education_app/design/quick_meeting_entry.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_fin.dart' show finMoney;

// The older rating row still reaches the instructor profile through this file.
export 'package:flutter_education_app/features/home/teacher/legacy_stats_row.dart' show StatsRow;

class TeacherHomeScreen extends StatefulWidget {
  const TeacherHomeScreen({super.key});

  @override
  State<TeacherHomeScreen> createState() => _TeacherHomeScreenState();
}

/// UTC instant of a weekly session on its scheduled date ("HH:MM" is UTC on the server).
DateTime teacherSessionUtc(ScheduleSession s, String hhmm) {
  final p = hhmm.split(':');
  final d = s.scheduledDate;
  return DateTime.utc(d.year, d.month, d.day, int.tryParse(p[0]) ?? 0, p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0);
}

int _wallMin(DateTime utc) {
  final w = AppTime.toZone(utc);
  return w.hour * 60 + w.minute;
}

class _TeacherHomeScreenState extends State<TeacherHomeScreen> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    AppConnectivity.instance.online.addListener(_onConnectivity);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<TeacherHomeProvider>().ensureLoaded(context.read<MyAuthProvider>().currentUser?.id);
    });
  }

  @override
  void dispose() {
    AppConnectivity.instance.online.removeListener(_onConnectivity);
    super.dispose();
  }

  /// The connection came back (AppConnectivity only says "online" after the server answered): retry a failed load.
  void _onConnectivity() {
    if (!mounted || !AppConnectivity.instance.isOnline) return;
    final p = context.read<TeacherHomeProvider>();
    if (p.hasError && !p.loaded) p.init();
  }

  /// Opens the dashboard tab [i] in its full order (1 courses · 2 timetable · 3 analytics). The shell drops the tabs
  /// the super admin switched off (`teacher_tab_<label>`), which shifts the later indices: count only the tabs on.
  void _tab(int i) {
    if (!teacherTabOn(i)) return;
    final shown = [for (var k = 0; k < i; k++) if (teacherTabOn(k)) k].length;
    context.read<TeacherDashboardProvider>().onChangeTab(shown);
  }

  void _openCourse(TeacherCourse course) => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChangeNotifierProvider(
            create: (_) => TeacherCourseScreenProvider(initialCourse: course),
            child: deferredTeacherSessionsScreen(),
          ),
        ),
      );

  /// The home's courses on the mode's side (D-100): the personal account never lists an organization's course, and
  /// Organization mode ("Go live") only that organization's.
  List<TeacherCourse> _sideCourses(TeacherHomeProvider p) {
    final m = AppModeController.instance;
    final scope = CourseScope.forMode(isOrg: m.isOrg, orgId: m.currentOrgId);
    return p.homeCourses.where((c) => scope.matches(c.org)).toList();
  }

  void _openCourseId(int id) {
    final c = context.read<TeacherHomeProvider>().homeCourses.where((x) => x.id == id).firstOrNull;
    c == null ? _tab(1) : _openCourse(c);
  }

  void _newCourse() {
    void open() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => deferredCourseForm()));
    // a personal course needs the personal account (UX v3 phase 3): one tap turns it on, then the form opens
    if (!PersonalAccess.enabled) {
      showAppNotice(t('فعّل حسابك الشخصي لتدرّس دورات خارج مؤسستك', 'Turn on your personal account to teach courses outside your institution'),
          actionLabel: enablePersonalLabel(), onAction: () => enablePersonalFix(onRetry: () => mounted ? open() : null));
      return;
    }
    open();
  }

  void _openEarnings() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TeacherPayoutsScreen()));

  // ── the automatic to-do list (D-303): the card's items closed here leave at once, the reload confirms
  final Set<String> _todoGone = {};

  Future<void> _openTodo(TodoItem x) async {
    final opened = await deferredOpenTodoAction(context, x);
    if (!mounted) return;
    if (!opened) {
      await _openTodoList();
      return;
    }
    context.read<TeacherHomeProvider>().refreshSilently();
  }

  Future<void> _openTodoList() async {
    await Navigator.of(context).push(MaterialPageRoute(settings: const RouteSettings(name: '/teacher-todo'), builder: (_) => deferredTeacherTodoPage()));
    if (!mounted) return;
    setState(_todoGone.clear);
    context.read<TeacherHomeProvider>().refreshSilently();
  }

  Future<void> _todoMenu(TodoItem x, TodoMenu m) async {
    setState(() => _todoGone.add(x.key));
    final provider = context.read<TeacherHomeProvider>();
    void reload() {
      if (!mounted) return;
      setState(() => _todoGone.remove(x.key));
      provider.refreshSilently();
    }

    final ok = await sendTodoChoice(x, m, onUndone: reload);
    if (!mounted) return;
    if (!ok) {
      setState(() => _todoGone.remove(x.key));
      return;
    }
    await provider.refreshSilently();
    if (mounted) setState(() => _todoGone.remove(x.key));
  }

  TodoList? _todo(TeacherHomeProvider p) {
    final t = p.extra?.todo;
    return t == null || _todoGone.isEmpty ? t : t.without(_todoGone);
  }

  Future<void> _openInbox() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const InboxScreen()));
    if (mounted) context.read<TeacherHomeProvider>().refreshSilently();
  }

  Future<void> _refresh() async {
    AppModeController.instance.refresh(); // beside the dashboard (it was asked only after it answered)
    await context.read<TeacherHomeProvider>().init();
    orgTodayEpoch.value++; // the organization's today agenda (Organization mode)
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<TeacherHomeProvider>();
    final user = context.watch<MyAuthProvider>().currentUser;
    final unread = provider.extra?.notificationsUnread ?? context.watch<NotificationsProvider>().unreadCount;
    final loading = provider.isLoading && !provider.loaded;
    final error = provider.hasError && !provider.loaded ? (provider.errorMessage ?? 'generic_error'.tr) : null;
    final staleError = provider.hasError && provider.loaded ? (provider.errorMessage ?? 'generic_error'.tr) : null;
    final quickLive = !AppConfig.disableList.contains(kQuickLiveFeatureKey); // D-091
    final isOrg = AppModeController.instance.isOrg;

    // T1 (Tea1Home): the hero's head — the headline and the line follow the day (a room running · a calm day · a first
    // visit), the red call to action is Go live
    final line = isOrg
        ? null
        : teacherHeroLine(
            name: user?.name ?? 'sir'.tr,
            schedule: provider.schedule,
            courses: _sideCourses(provider),
            pending: provider.pending,
            liveMeetings: provider.liveNow.length,
            payoutWaiting: (provider.extra?.pendingPayout ?? 0) > 0,
            todoCount: _todo(provider)?.totalCount,
            todoHigh: _todo(provider)?.highCount ?? 0,
            inboxWaiting: (provider.extra?.inboxPreview ?? const []).any((x) => '${x['segment'] ?? 'todo'}' == 'todo'),
            loaded: provider.loaded,
            orgTodo: _orgTodo(),
          );
    final greeting = ParentComponent(
          featureKey: 'teacher_home_topbar',
          child: HomeEntrance(
            index: 0,
            child: TeacherGreeting(
              name: user?.name ?? 'sir'.tr,
              title: line?.title,
              // the day in one line, from exactly what the page below draws (M6): in Organization mode that
              // organization's today, strip and "What needs you" rows; else my sessions and pills
              subtitle: !provider.loaded
                  ? null
                  : isOrg
                      ? orgModeDaySummary(MeHomeService.instance.home, AppModeController.instance, MeHomeService.instance.liveNow.length)
                      : line?.subtitle,
              actions: [
                // "Meet now" moved into the Go live sheet; the icon comes back when Go live is switched off
                if (!quickLive) const QuickMeetingIcon(),
                // every session / meeting link to copy or share (D-307): an icon on phones, a labelled button on wide
              ],
              secondary: AppConfig.disableList.contains(kMeetingLinksFeatureKey)
                  ? null
                  : T1GlassButton(icon: Icons.videocam_outlined, label: t('روابط الاجتماعات', 'Meeting links'), onTap: () => openMeetingLinks(context)),
              // the top bar carries these on desktop / tablet: drawn here on phones only (M7); while the inbox entry
              // is on the page it carries the count (to-dos + unread), so the bell stays plain
              // (v7 shell) one set for every teacher phone header: meet, calendar, messages, the bell, the avatar menu
              // (help, refresh, the switcher inside it); the inbox entry on the page carries the to-dos, so the bell
              // counts the unread only while it is there
              shellActions: [
                ShellPhoneTools(
                  helpPageId: 'home.teacher',
                  onRefresh: provider.refreshSilently,
                  unread: provider.extra != null && !isOrg && !AppConfig.disableList.contains(kInboxFeatureKey) ? 0 : unread,
                ),
              ],
              switcher: const ContextSwitcher(),
              switcherOnPhone: isOrg, // Individual mode: under the hero's chips (TeacherHomeBody.switcher)
              // Go live is the hero's one call to action (the live red; "Back to the live" while a room of mine runs)
              goLive: quickLive
                  ? GoLiveEntry(
                      block: true,
                      courses: _sideCourses(provider),
                      schedule: provider.schedule,
                      loading: loading,
                      onDone: provider.refreshSilently,
                      onNewCourse: PersonalAccess.enabled ? _newCourse : null,
                    )
                  : null,
            ),
          ),
        );

    // a desktop window: one wide calm card over the page's pattern (the wide role, D-360), the dashboard inside it
    return T2Scope(
      child: BasePage(
      key: const ValueKey('teacher_home'),
      useWebCard: false,
      width: AppWidth.full,
      enableFooterWidget: false,
      child: SafeArea(top: false,
        child: AppRefresh(
          onRefresh: _refresh,
          child: ListenableBuilder(
            listenable: Listenable.merge([homeTabs, AppModeController.instance]),
            builder: (context, _) => CustomScrollView(
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              slivers: [
                if (AppModeController.instance.isOrg)
                  SliverToBoxAdapter(
                    child: T1HomeHero(
                      head: greeting,
                      // the organization's side of my to-do list (the /me/home block follows the mode's scope), then
                      // the organization's own home
                      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        if ((_todo(provider)?.items ?? const []).isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpace.lg),
                            child: TeacherTodoSection(
                              list: _todo(provider)!,
                              onOpenItem: _openTodo,
                              onMenu: _todoMenu,
                              onSeeAll: _openTodoList,
                            ),
                          ),
                        deferredOrgMemberHome(showPickerInHero: false),
                      ]),
                    ),
                  )
                else
                  SliverToBoxAdapter(
                    child: TeacherHomeBody(
                        loading: loading,
                        error: error,
                        staleError: staleError,
                        onRetry: provider.init,
                        stats: provider.stats,
                        schedule: provider.schedule,
                        pending: provider.pending,
                        courses: _sideCourses(provider),
                        extra: provider.extra,
                        todo: _todo(provider),
                        onOpenTodo: _openTodo,
                        onTodoMenu: _todoMenu,
                        onSeeAllTodo: _openTodoList,
                        liveNow: provider.liveNow,
                        onTab: _tab,
                        onOpenCourse: _openCourse,
                        onOpenCourseId: _openCourseId,
                        onNewCourse: _newCourse,
                        onOpenEarnings: _openEarnings,
                        onOpenInbox: _openInbox,
                        onOpenTransfers: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TeacherTransfersScreen())),
                        onOpenMeetings: AppConfig.disableList.contains(kMeetingLinksFeatureKey) ? null : () => openMeetingLinks(context),
                        onSetupProfile: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TeacherHubPage())),
                        onOpenApplication: (x) => openHomeApplication(context, x, onClosed: provider.init),
                        greeting: greeting,
                        switcher: const ContextSwitcher(),
                        onOpenBook: (id) => Navigator.of(context).push(MaterialPageRoute<void>(
                            settings: RouteSettings(name: '/store/$id'), builder: (_) => StoreItemPage(itemId: id))),
                        onOpenStore: AppConfig.disableList.contains(kStoreManageFeatureKey)
                            ? null
                            : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StoreManagePage())),
                      ),
                  ),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// What waits in the organization shown in Organization mode (its to-dos + approvals, the counts its "What needs
/// you" section draws), 0 in Individual mode.
int _orgTodo() {
  final m = AppModeController.instance;
  final e = m.isOrg ? m.current : null;
  return e == null ? 0 : AppModeController.pendingOf(e);
}

/// The greeting's one line: today's sessions, what is live (or the next start), the counts that wait — the same
/// counts the page's pills show ([orgTodo]: the open organization's on an older server without /me/home, M6), never
/// "nothing waiting" next to them. [inboxWaiting]: the inbox preview lists a to-do (it has no pill of its own).
String teacherDaySummary(List<ScheduleSession> schedule, Map<String, int> pending, int liveMeetings,
    {bool payoutWaiting = false, int orgTodo = 0, bool inboxWaiting = false, int? todoCount}) {
  final today = [...schedule.where((s) => s.isToday)]..sort((a, b) => a.startMin.compareTo(b.startMin));
  final live = schedule.where((s) => s.isOngoing || s.isLive).length + liveMeetings;
  final now = DateTime.now().toUtc();
  final next = today.where((s) => teacherSessionUtc(s, s.startTime).isAfter(now)).firstOrNull;
  int p(String k) => pending[k] ?? 0;
  return homeDaySummary(
    sessions: today.length,
    live: live,
    // D-1100: the queue card's own count when the automatic to-do list is on (every count once, the same number)
    todo: todoCount ?? p('attendance_missing') + p('grading') + p('materials_missing') + p('enrollment_requests') + orgTodo,
    othersWaiting: payoutWaiting || inboxWaiting,
    nextAt: next == null ? null : AppTime.time(teacherSessionUtc(next, next.startTime)),
  );
}

/// The home kit's side inset (its sections, strips and cards sit 20 px in from the page's edges).
const double _kInset = AppSpace.md + AppSpace.xxs;

/// Today's sessions in the order of the day, plus one still running from another day (carried over midnight).
List<ScheduleSession> teacherTodaySessions(List<ScheduleSession> schedule) =>
    [...schedule.where((s) => s.isToday || s.isOngoing || s.isLive)]..sort((a, b) => a.startMin.compareTo(b.startMin));

/// Today's sessions as the hero's day ribbon draws them (wall-clock minutes in the effective timezone).
List<HomeAgendaItem> teacherDayRibbonItems(List<ScheduleSession> schedule) => [
      for (final s in teacherTodaySessions(schedule))
        HomeAgendaItem(
          start: '',
          end: '',
          title: s.courseName,
          startMin: _wallMin(teacherSessionUtc(s, s.startTime)),
          endMin: _wallMin(teacherSessionUtc(s, s.endTime)),
          live: s.isOngoing || s.isLive,
        ),
    ];

/// How much of today's teaching is behind me (0..1): today's sessions that already ended over all of them; null on a
/// free day. The hero's avatar ring draws it.
double? teacherDayProgress(List<ScheduleSession> schedule, {DateTime? now}) {
  final today = teacherTodaySessions(schedule);
  if (today.isEmpty) return null;
  final t = (now ?? DateTime.now()).toUtc();
  final done = today.where((s) => !(s.isOngoing || s.isLive) && !teacherSessionUtc(s, s.endTime).isAfter(t)).length;
  return done / today.length;
}

/// The instructor's hero (D-631): the forest greeting card — the time chip, the avatar in a ring that fills as the
/// day's sessions end ([ring], [teacherDayProgress]), "Good morning, Ahmed" in the display face, the day line, Go live
/// as the ONE call to action and the context switcher under it; the buttons sit at its top end as glass. [centered]:
/// the desktop card beside "Today". Plain values: the screen hands in the live widgets, the renders and the layout
/// harness draw it as it is.
class TeacherHomeHero extends StatelessWidget {
  const TeacherHomeHero({
    super.key,
    required this.name,
    this.subtitle,
    this.leading,
    this.actions = const [],
    this.shellActions = const [],
    this.switcher,
    this.goLive,
    this.ring,
    this.centered = false,
    this.padding = const EdgeInsets.fromLTRB(_kInset, AppSpace.sm, _kInset, AppSpace.xs),
    this.helpPageId = 'home.teacher',
  });

  final String name;
  final String? subtitle;
  final Widget? leading;
  final List<Widget> actions, shellActions;

  /// The context switcher (under the call to action) and the Go live pill (the call to action).
  final Widget? switcher, goLive;

  /// The day's progress, 0..1 (null = a closed quiet ring).
  final double? ring;
  final bool centered;
  final EdgeInsetsGeometry padding;
  final String? helpPageId;

  @override
  Widget build(BuildContext context) {
    // the shell's top bar carries the calendar / chat / bell and help on desktop and tablet: drawn here on phones
    final buttons = [
      ?leading,
      ...actions,
      if (!HomeHeader.shellTopBar(context)) ...[...shellActions, if (helpPageId != null) HelpInfoButton(pageId: helpPageId!)],
    ];
    final initial = name.trim().isEmpty ? '' : name.withoutTitle.characters.first.toUpperCase();
    return Padding(
      padding: padding,
      child: ValueListenableBuilder<int>(
        valueListenable: AppTime.version, // the time chip and the greeting follow the effective timezone
        builder: (context, _, _) => AppGreetingHero(
          greeting: HomeHeader.greetingLine(name),
          summary: subtitle,
          initials: initial,
          ring: ring,
          centered: centered,
          actions: buttons,
          cta: goLive,
          footer: switcher,
        ),
      ),
    );
  }
}

/// The instructor's hero head (redesign T1, Tea1Home): on phones the icon row (calendar, chat, bell, help, the
/// account and the meeting links), the headline, the day in one line, then Go live as the red call to action. It
/// draws on the hero band ([T1HomeHero]) in the on-hero colours. [title] replaces "Good morning, Ahmed" (a room
/// running, a calm day, a first visit). Plain values: the layout harness draws it.
class TeacherGreeting extends StatelessWidget {
  const TeacherGreeting({
    super.key,
    required this.name,
    this.title,
    this.subtitle,
    this.leading,
    this.actions = const [],
    this.shellActions = const [],
    this.switcher,
    this.switcherOnPhone = true,
    this.secondary,
    this.goLive,
    this.helpPageId = 'home.teacher',
  });

  final String name;
  final String? title;
  final String? subtitle;

  /// The account chip: no longer drawn (the "Me" tab and the shell's top bar carry the account).
  final Widget? leading;
  final List<Widget> actions, shellActions;
  final Widget? switcher, goLive;

  /// Phones: the switcher in the top row (Organization mode); false = the page draws it under the hero's chips.
  final bool switcherOnPhone;

  /// Wide: the glass button beside Go live (the meeting links).
  final Widget? secondary;
  final String? helpPageId;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final phone = !HomeHeader.shellTopBar(context);
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    return ListenableBuilder(
      // the greeting follows the effective timezone; the offline chip (D-1351, QA_PHASE7 W-7) joins the row only
      // while it has something to say: a hidden one would leave a gap
      listenable: Listenable.merge([AppTime.version, SyncStatus.instance]),
      builder: (context, _) {
        final sync = !SyncStatus.instance.value.quiet ? const SyncStatusChip() : null;
        final head = title ?? HomeHeader.greetingLine(name);
        final headline = Semantics(
          header: true,
          child: Text(head, maxLines: 3, overflow: TextOverflow.ellipsis, style: (wide ? AppType.display(context) : AppType.headline(context)).copyWith(color: c.onHero)),
        );
        final line = subtitle == null || subtitle!.isEmpty
            ? null
            : Text(subtitle!, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.onHeroMuted));
        if (!phone) {
          // Tea1Home web (`.k-row` align flex-end, gap 18): the greeting line, the headline and the day on the start
          // side; ONE button group at the end, level with the day line: [the workspace pill] · the meeting links (glass)
          // · Go live (the live gradient). The workspace pill joins the group the way the student greeting carries it.
          final cta = Wrap(
            spacing: AppSpace.xs + AppSpace.xxs / 2,
            runSpacing: AppSpace.xs,
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ?sync,
              ?switcher,
              ...actions,
              ?secondary,
              if (goLive != null) IntrinsicWidth(child: goLive!),
            ],
          );
          return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                if (title != null) ...[
                  Text(HomeHeader.greetingLine(name), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.kicker(context).copyWith(color: c.kit.warmOnDark)),
                  const SizedBox(height: AppSpace.xs),
                ],
                headline,
                if (line != null) ...[const SizedBox(height: AppSpace.sm), line],
              ]),
            ),
            const SizedBox(width: AppSpace.md + AppSpace.xxs / 2),
            Flexible(child: cta),
          ]);
        }
        // Tea1Home phone: the app mark and the page's name, the round buttons at the end; the headline, the day, Go live
        // the switcher (an organization's name can be long) shares what the tools leave with the page's name
        final phoneSwitcher = switcherOnPhone ? switcher : null;
        final buttons = [
          ?sync,
          // the shell's phone tools carry Meet now and help (in the avatar menu)
          ...shellActions,
        ];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          ChromeBar(
            child: Row(children: [
              ExcludeSemantics(
                child: SizedBox.square(
                  dimension: AppDashSize.ringSm - AppSpace.xs,
                  child: Image.asset(
                    'assets/images/logo_mark_on_dark.png',
                    fit: BoxFit.contain,
                    errorBuilder: (context, _, _) => Icon(Icons.school_rounded, color: c.onHero, size: AppIconSize.lg),
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.xs),
              // the page's name shrinks a little rather than lose letters beside the five tools
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text('home'.tr, maxLines: 1, style: AppType.pageTitle(context).copyWith(color: c.onHero)),
                ),
              ),
              const SizedBox(width: AppSpace.xs),
              if (phoneSwitcher != null) Flexible(child: phoneSwitcher),
              // the shell's phone tools keep their own width; the title gives way
              Row(mainAxisSize: MainAxisSize.min, children: buttons),
            ]),
          ),
          const SizedBox(height: AppSpace.lg),
          headline,
          if (line != null) ...[const SizedBox(height: AppSpace.sm), line],
          if (goLive != null) ...[const SizedBox(height: AppSpace.lg), goLive!],
        ]);
      },
    );
  }
}

/// The hero's headline and line by the day's state (Tea1Home: a room running · a calm day · a first visit; else the
/// greeting and the day summary as before). [live] / [first] / [calm] say which one drew it.
class TeacherHeroLine {
  const TeacherHeroLine({required this.title, this.subtitle, this.live = false, this.first = false, this.calm = false});
  final String title;
  final String? subtitle;
  final bool live, first, calm;
}

TeacherHeroLine teacherHeroLine({
  required String name,
  required List<ScheduleSession> schedule,
  required List<TeacherCourse> courses,
  required Map<String, int> pending,
  int liveMeetings = 0,
  bool payoutWaiting = false,
  int? todoCount,
  int todoHigh = 0,
  bool inboxWaiting = false,
  bool loaded = true,
  int orgTodo = 0,
}) {
  // Tea1Home: the line names the to-dos ("4 tasks wait for you, 2 of them urgent.") when the list is on
  final tasks = (todoCount ?? 0) > 0 ? teacherTasksLine(todoCount!, todoHigh) : null;
  final summary = loaded
      ? tasks ?? teacherDaySummary(schedule, pending, liveMeetings, payoutWaiting: payoutWaiting, orgTodo: orgTodo, todoCount: todoCount, inboxWaiting: inboxWaiting)
      : null;
  if (!loaded) return TeacherHeroLine(title: HomeHeader.greetingLine(name));
  final today = teacherTodaySessions(schedule);
  final running = today.where((s) => s.isOngoing || s.isLive).firstOrNull;
  if (running != null) {
    final after = today.where((s) => s != running && !(s.isOngoing || s.isLive) && s.startMin >= running.startMin).length;
    final title = after > 0
        ? countText(after,
                ar1: 'حصة {c} جارية الآن، ولديك حصة بعدها',
                ar2: 'حصة {c} جارية الآن، ولديك حصتان بعدها',
                arFew: 'حصة {c} جارية الآن، ولديك {n} حصص بعدها',
                arMany: 'حصة {c} جارية الآن، ولديك {n} حصة بعدها',
                en1: '{c} is live now, and you have one session after it',
                en: '{c} is live now, and you have {n} sessions after it')
            .replaceAll('{n}', appNumber(after))
        : 't1_hm_h_live_last'.tr;
    return TeacherHeroLine(title: title.replaceAll('{c}', running.courseName), subtitle: summary, live: true);
  }
  if (courses.isEmpty) return TeacherHeroLine(title: _firstHeadline(), subtitle: 't1_hm_h_first_sub'.tr, first: true);
  final waiting = todoCount ?? pending.values.fold<int>(0, (a, b) => a + b);
  if (today.isEmpty && liveMeetings == 0 && waiting == 0 && !inboxWaiting) {
    final coming = [...schedule.where((s) => !s.isToday)]..sort((a, b) => teacherSessionUtc(a, a.startTime).compareTo(teacherSessionUtc(b, b.startTime)));
    final at = coming.isEmpty ? null : teacherSessionUtc(coming.first, coming.first.startTime);
    return TeacherHeroLine(
      title: 't1_hm_h_calm'.tr,
      subtitle: at == null ? 't1_hm_h_calm_sub_none'.tr : 't1_hm_h_calm_sub'.tr.replaceAll('{when}', '${AppTime.date(at, pattern: 'EEEE')} ${AppTime.time(at)}'),
      calm: true,
    );
  }
  return TeacherHeroLine(title: HomeHeader.greetingLine(name), subtitle: summary);
}

/// "4 tasks wait for you, 2 of them urgent." (Tea1Home's hero line).
String teacherTasksLine(int total, int high) {
  final n = countText(total,
          ar1: 'مهمة واحدة تنتظرك', ar2: 'مهمتان تنتظرانك', arFew: '{n} مهام تنتظرك', arMany: '{n} مهمة تنتظرك', en1: 'One task waits for you', en: '{n} tasks wait for you')
      .replaceAll('{n}', appDigits('$total'));
  if (high <= 0 || total <= 1) return '$n.';
  return '$n${'t1_hm_of_them_urgent'.tr.replaceAll('{n}', appDigits('$high'))}.';
}

/// The Personal side of the instructor home (no providers inside → layout-tested on its own).
///
///   phone      the hero · live now · four shortcuts (2 × 2) · your to-do · needs you · today (the day ribbon over
///              the agenda) · my courses as a sideways row of course tiles · the inbox · the four figures
///   desktop    the hero (centred) beside "Today" at one height · live now · the four figures · your to-do / needs
///              you / my courses beside the inbox and the published ring (+ the enrollments line when the server
///              sends a series)
class TeacherHomeBody extends StatelessWidget {
  const TeacherHomeBody({
    super.key,
    required this.loading,
    required this.stats,
    required this.schedule,
    required this.pending,
    required this.courses,
    required this.onTab,
    required this.onOpenCourse,
    required this.onOpenCourseId,
    required this.onNewCourse,
    this.extra,
    this.error,
    this.staleError,
    this.onRetry,
    this.onOpenEarnings,
    this.onOpenInbox,
    this.onOpenTransfers,
    this.onOpenMeetings,
    this.onSetupProfile,
    this.onOpenApplication,
    this.showFeeds = true,
    this.liveNow = const [],
    this.now,
    this.onEnterRoom,
    this.todo,
    this.onOpenTodo,
    this.onTodoMenu,
    this.onSeeAllTodo,
    this.greeting,
    this.switcher,
    this.onOpenBook,
    this.onOpenStore,
  });

  /// A book on the bookcase (its store page) and the head's "My store items"; null = no link (the bookcase's books
  /// then open the store items).
  final ValueChanged<int>? onOpenBook;
  final VoidCallback? onOpenStore;

  /// The context switcher: under the hero's chips on a phone (the wide greeting carries it beside Go live).
  final Widget? switcher;

  /// The automatic to-do list (D-303, the /me/home `todo` block, [extra]'s unless given); null on an older server
  /// or switched off → the "Needs you" pills carry every count as before.
  final TodoList? todo;
  final void Function(TodoItem)? onOpenTodo;
  final void Function(TodoItem, TodoMenu)? onTodoMenu;
  final VoidCallback? onSeeAllTodo;

  /// Meetings I'm invited to that are live right now (the "Live now" banner).
  final List<MeLiveRoom> liveNow;

  /// A fixed clock for the banner's "live for" and the agenda's "ends in" (tests / renders); null = the device clock.
  final DateTime? now;

  /// First load in flight (nothing to show yet) → one skeleton for the whole body.
  final bool loading;

  /// The first load failed → AppErrorState instead of zeros.
  final String? error;

  /// A refresh failed while data is on screen → a banner over the data.
  final String? staleError;
  final VoidCallback? onRetry;

  final TeacherStats stats;
  final List<ScheduleSession> schedule;
  final Map<String, int> pending;
  final List<TeacherCourse> courses;

  /// The teacher block of GET /me/home; null on an older server → earnings / payout / inbox preview stay hidden.
  final TeacherHomeExtra? extra;

  final ValueChanged<int> onTab; // 1 courses · 2 timetable · 3 analytics
  final ValueChanged<TeacherCourse> onOpenCourse;
  final ValueChanged<int> onOpenCourseId;
  final VoidCallback onNewCourse;
  final VoidCallback? onOpenEarnings;
  final VoidCallback? onOpenInbox;

  /// The hero's quick-access chips: the bank-transfer requests and the meeting links (null = no chip).
  final VoidCallback? onOpenTransfers, onOpenMeetings;

  /// First step of a new teacher ("Complete your teacher profile"); null = a plain line.
  final VoidCallback? onSetupProfile;

  /// A case of "Your application" (from [extra]'s `onboarding`) → its applicant page (D-1210).
  final ValueChanged<MeOnboardingItem>? onOpenApplication;

  /// Ads / organizations / the self-fetching inbox entry (network widgets) — off in layout tests.
  final bool showFeeds;

  /// "Enter room" on the session that runs now; null = the pre-join page (openTeacherPreJoin).
  final ValueChanged<ScheduleSession>? onEnterRoom;

  /// The greeting row (HomeGreetingRow: the greeting, the day line, the switcher and Go live); null = none (tests).
  final Widget? greeting;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) => _build(context, homeIsWide(box.maxWidth)));

  Widget _build(BuildContext context, bool wide) {
    final c = context.colors;
    if (loading || error != null) {
      return T1HomeHero(
        head: greeting ?? const SizedBox.shrink(),
        body: loading
            ? const AppListSkeleton(items: 5, withAvatar: false, padding: EdgeInsets.zero)
            : Padding(padding: const EdgeInsets.symmetric(vertical: AppSpace.lg), child: AppErrorState(message: error, onRetry: onRetry)),
      );
    }

    // today's sessions, plus one still running from another day (carried over midnight) — it keeps its line
    final today = teacherTodaySessions(schedule);
    // the next session after today: named by the folded line of a free day
    final coming = [...schedule.where((s) => !s.isToday && !s.isOngoing && !s.isLive)]
      ..sort((a, b) => teacherSessionUtc(a, a.startTime).compareTo(teacherSessionUtc(b, b.startTime)));
    void enterRoom(ScheduleSession s) => onEnterRoom == null ? openTeacherPreJoin(context, s) : onEnterRoom!(s);
    final nextLine = coming.isEmpty
        ? null
        : 'home_next_on'.tr
            .replaceAll('{t}', coming.first.courseName)
            .replaceAll('{d}', AppTime.date(teacherSessionUtc(coming.first, coming.first.startTime), pattern: 'EEE d'));
    final freeDay = ['t1_hm_no_classes_today'.tr, ?nextLine].join(' · ');
    // the automatic to-do list carries attendance · grading · material · requests with their evidence (D-303): those
    // pills leave "Needs you" while it is on, so every count is drawn once
    final todoList = todo ?? extra?.todo;
    int p(String k) => todoList != null ? 0 : pending[k] ?? 0;
    final payout = extra?.pendingPayout;
    final hasPayout = payout != null && payout > 0;
    final needs = p('attendance_missing') + p('grading') + p('materials_missing') + p('enrollment_requests') + (hasPayout ? 1 : 0);
    final inboxCounts = inboxEntryCounts(
      [for (final raw in extra?.inboxPreview ?? const <Map<String, dynamic>>[]) InboxItem(raw)],
      counts: extra?.inboxCounts ?? const {},
      now: now,
    );
    // ── v7 (Tea1Home): the hero (head · four figures · quick chips) · live now · [the tasks card · my courses · the
    //    ads | today's classes · the inbox · money]. Every count is drawn once: the tasks card carries the to-do
    //    counts, the hero the figures, Today the day.
    final s = stats;
    final published = courses.where((x) => x.isPublished).length;
    final earnings = extra?.earningsMonth;
    // a figure whose tab is switched off stays a plain figure (no tap into a tab the shell dropped)
    final toAnalysis = teacherTabOn(3) ? () => onTab(3) : null;
    final toSchedule = teacherTabOn(2) ? () => onTab(2) : null;
    final week = teacherWeekSessions(schedule, now: now);
    final firstTime = courses.isEmpty;
    final currency = courses.isEmpty ? null : (AppConfig.lang == 'ar' ? courses.first.currency.symbol : courses.first.currency.code);
    final List<Widget> figures;
    if (wide) {
      // Tea1Home `.th-stat` ×4: students over the last days' bars · the rating "of n ratings" over five stars · the
      // month's earnings with the trend against last month · the coming classes over the week strip. A new teacher
      // reads a quiet hint where the picture would be.
      final series = extra?.enrollmentSeries ?? const <double>[];
      final ratings = courses.fold<int>(0, (a, x) => a + (x.rateSummary?.total ?? 0));
      final lastMonth = extra?.earningsLastMonth;
      final trend = earnings != null && lastMonth != null && lastMonth > 0 ? (earnings - lastMonth) / lastMonth * 100 : null;
      final weekNow = teacherWeekStrip(schedule, now: now);
      figures = [
        T1FigureCard(
          icon: Icons.people_outline_rounded,
          label: 'home_students'.tr,
          value: firstTime && s.totalStudents == 0 ? '•' : teacherFigure(s.totalStudents),
          footer: firstTime
              ? T1Trend(text: 't1_hm_students_hint'.tr)
              : series.isEmpty
                  ? null
                  : T1MiniBars(values: series.length > 14 ? series.sublist(series.length - 14) : series, label: 'home_students'.tr),
          onTap: toAnalysis,
        ),
        T1FigureCard(
          icon: Icons.star_outline_rounded,
          label: 'home_rating'.tr,
          value: s.overallRating > 0 ? appNumber(s.overallRating, decimals: 1) : '–',
          unit: s.overallRating > 0 && ratings > 0 ? 't1_hm_of_ratings'.tr.replaceAll('{n}', appNumber(ratings)) : null,
          footer: s.overallRating > 0 ? T1Stars(rating: s.overallRating) : (firstTime ? T1Trend(text: 't1_hm_rating_hint'.tr) : null),
          onTap: toAnalysis,
        ),
        T1FigureCard(
          icon: Icons.account_balance_wallet_outlined,
          label: earnings != null || firstTime ? 't1_hm_earnings_month'.tr : 'home_t_published'.tr,
          value: earnings != null ? teacherFigure(earnings) : (firstTime ? '•' : appDigits('$published')),
          unit: earnings != null ? currency : null,
          footer: trend != null
              ? T1Trend(pct: trend, text: 't1_hm_vs_last_month'.tr)
              : (firstTime ? T1Trend(text: 't1_hm_earnings_hint'.tr) : null),
          onTap: toAnalysis,
        ),
        T1FigureCard(
          icon: Icons.calendar_today_outlined,
          label: 't1_hm_upcoming'.tr,
          value: firstTime ? '•' : appDigits('$week'),
          footer: T1WeekBars(counts: firstTime ? List.filled(7, 0) : weekNow.counts, letters: weekNow.letters, today: firstTime ? -1 : weekNow.today),
          onTap: toSchedule,
        ),
      ];
    } else {
      figures = [
        T1Figure(value: firstTime && s.totalStudents == 0 ? '•' : teacherFigure(s.totalStudents), label: 'home_students'.tr, onTap: toAnalysis),
        T1Figure(value: s.overallRating > 0 ? appNumber(s.overallRating, decimals: 1) : '–', label: 'home_rating'.tr, onTap: toAnalysis),
        T1Figure(
          value: earnings != null ? teacherFigure(earnings) : (firstTime ? '•' : appDigits('$published')),
          label: earnings != null ? 't1_hm_earnings_month'.tr : 'home_t_published'.tr,
          onTap: toAnalysis,
        ),
        T1Figure(value: firstTime ? '•' : appDigits('$week'), label: 't1_hm_upcoming'.tr, onTap: toSchedule),
      ];
    }

    // ── the hero's two glass panels (teacher home v2, like the student's): "Needs you" = the to-do list's top three,
    //    else the pending counts, else "all caught up" with the next session; "Today" = today's sessions, the
    //    running one with "Enter the room" (long-press: the guest link). Every count is drawn here once (the payout
    //    is the money card's).
    final hasTodo = todoList != null && todoList.items.isNotEmpty;
    final needsNoPayout = needs - (hasPayout ? 1 : 0);
    final needRows = [
      TeacherNeed(icon: Icons.how_to_reg_outlined, label: 'home_t_attendance'.tr, count: p('attendance_missing'), onTap: () => onTab(1)),
      TeacherNeed(icon: Icons.grading_rounded, label: 'home_t_grading'.tr, count: p('grading'), onTap: () => onTab(1)),
      TeacherNeed(icon: Icons.upload_file_outlined, label: 'home_t_material'.tr, count: p('materials_missing'), onTap: () => openAddClassMaterials(context, courses: courses)),
      TeacherNeed(icon: Icons.person_add_alt_outlined, label: 'home_t_requests'.tr, count: p('enrollment_requests'), onTap: () => onTab(1)),
    ];
    final needsSeeAll = hasTodo ? onSeeAllTodo : (needsNoPayout > 0 ? () => onTab(1) : null);
    final caughtUpLine = nextLine == null ? null : 't1_hm_calm_done_sub'.tr.replaceAll('{next}', nextLine);
    final needsPanel = TeacherNeedsPanel(
      todo: hasTodo ? todoList : null,
      needs: needRows,
      onOpenTodo: onOpenTodo,
      onSeeAll: needsSeeAll,
      caughtUpLine: caughtUpLine,
    );
    final todayPanel = ParentComponent(
      key: const ValueKey('teacher_home_schedule'),
      child: TeacherTodayPanel(
        slots: [
          for (final x in today)
            TeacherTodaySlot(
              time: AppTime.clockOf(teacherSessionUtc(x, x.startTime)),
              title: x.courseName,
              sub: x.isOngoing || x.isLive
                  ? 't1_hm_live_short'.tr
                  : [AppTime.time(teacherSessionUtc(x, x.endTime)), if (x.maxStudents != null) teacherStudentsText(x.maxStudents!)].join(' · '),
              live: x.isOngoing || x.isLive,
              onTap: () => onOpenCourseId(x.courseId),
              onEnter: x.isOngoing || x.isLive ? () => enterRoom(x) : null,
              onGuestLink: x.isOngoing || x.isLive ? () => openTeacherGuestLink(context, x) : null,
            ),
        ],
        freeLine: freeDay,
        onSchedule: toSchedule,
      ),
    );

    // ── round 2 (D-2320): the same two sets as two count chips on the hero, each opening its side panel; the panels
    //    above stay the fallback of `teacher_home.hero_chips` switched off. Each count is drawn once, on its chip.
    Widget heroPanels;
    if (teacherHeroChipsOn) {
      final live = today.where((x) => x.isOngoing || x.isLive).toList();
      final byClock = [...live, ...today.where((x) => !live.contains(x))];
      final todayRows = [
        for (final x in byClock)
          T1TodayRow(
            start: AppTime.clockOf(teacherSessionUtc(x, x.startTime)),
            end: AppTime.clockOf(teacherSessionUtc(x, x.endTime)),
            title: x.courseName,
            subtitle: x.isOngoing || x.isLive
                ? null
                : [AppTime.time(teacherSessionUtc(x, x.endTime)), if (x.maxStudents != null) teacherStudentsText(x.maxStudents!)].join(' · '),
            live: x.isOngoing || x.isLive,
            onTap: () => onOpenCourseId(x.courseId),
            onEnter: x.isOngoing || x.isLive ? () => enterRoom(x) : null,
            onEnterLongPress: x.isOngoing || x.isLive ? () => openTeacherGuestLink(context, x) : null,
          ),
      ];
      // the needs chip leaves only with the to-do switched off and nothing pending (the key is teacher_todo_page's
    // kTeacherTodoFeatureKey, a deferred library)
      final needsChip = !(todoList == null && needsNoPayout == 0 && AppConfig.disableList.contains('teacher_home.todo'));
      heroPanels = TeacherHeroPeekBar(
        needsCount: todoList?.totalCount ?? needsNoPayout,
        needsUrgent: (todoList?.highCount ?? 0) > 0,
        todayCount: today.length,
        todayLive: live.isNotEmpty,
        onNeeds: needsChip
            ? () => showTeacherNeedsPeek(
                  context,
                  todo: hasTodo ? todoList : null,
                  needs: needRows,
                  onOpenTodo: onOpenTodo,
                  onTodoMenu: onTodoMenu,
                  onSeeAll: needsSeeAll,
                  caughtUpLine: caughtUpLine,
                )
            : null,
        onToday: () => showTeacherTodayPeek(context, rows: todayRows, freeLine: freeDay, onSchedule: toSchedule),
      );
    } else {
      heroPanels = StudentHeroPanels(needs: needsPanel, today: todayPanel);
    }

    // ── inbox: ONE slim entry, only while it holds something (its count is the actionable one)
    final unread = extra?.notificationsUnread ?? 0;
    final inboxShown = extra != null && inboxEntryShown(inboxCounts, unread: unread);

    // ── money: the bank-transfer receipts to confirm and the payout on its way, each opening its page
    final transfers = extra?.transfers;
    final moneyRows = [
      if (onOpenTransfers != null && !firstTime)
        T1MoneyRow(
          icon: Icons.receipt_long_outlined,
          tone: c.warning,
          title: (transfers?.count ?? 0) == 0
              ? 'transfer_requests_title'.tr
              : countText(transfers!.count,
                  ar1: 'طلب دفع بالتحويل', ar2: 'طلبا دفع بالتحويل', arFew: '{n} طلبات دفع بالتحويل', arMany: '{n} طلب دفع بالتحويل', en1: '1 transfer to confirm', en: '{n} transfers to confirm'),
          subtitle: transfers == null
              ? 't1_hm_money_transfers_sub'.tr
              : transfers.count == 0
                  ? 'w3_tr_none'.tr
                  : [
                      'w3_tr_waiting'.tr,
                      if (transfers.sum case final double s) finMoney(s, transfers.currency),
                    ].join(t('، ', ', ')),
          names: transfers?.names ?? const [],
          onTap: onOpenTransfers,
        ),
      if (hasPayout)
        T1MoneyRow(
          icon: Icons.account_balance_wallet_outlined,
          tone: c.primary,
          title: 't1_hm_payout_title'.tr,
          subtitle: [teacherFigure(payout), ?currency].join(' '),
          onTap: onOpenEarnings,
        ),
    ];

    // ── my courses: the ones that matter as course tiles (a sideways row on phones), "Published: n" in the head
    final focus = teacherCourseFocus(courses);
    // "Live now" · "Today 7:30" · "Sunday 4:00": the course's next class
    String? nextOf(TeacherCourse x) {
      final mine = [...schedule.where((s) => s.courseId == x.id)]..sort((a, b) => teacherSessionUtc(a, a.startTime).compareTo(teacherSessionUtc(b, b.startTime)));
      if (mine.isEmpty) return null;
      if (mine.any((s) => s.isLive || s.isOngoing)) return 't1_hm_live_short'.tr;
      final at = teacherSessionUtc(mine.first, mine.first.startTime);
      return '${mine.first.isToday ? 't1_hm_age_today'.tr : AppTime.date(at, pattern: 'EEEE')} ${AppTime.time(at)}';
    }

    Widget tile(TeacherCourse x) => _TeacherCourseTile(course: x, next: nextOf(x), onTap: () => onOpenCourse(x));
    final coursesCard = T1Card(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        T1CardHead(
          title: 't1_hm_my_courses'.tr,
          pills: [if (courses.isNotEmpty) T1CountPill(text: 't1_hm_published_n'.tr.replaceAll('{n}', '$published'), tone: c.primary)],
          link: courses.isEmpty ? null : 't1_hm_all_courses_n'.tr.replaceAll('{n}', appNumber(courses.length)),
          onLink: () => onTab(1),
        ),
        const SizedBox(height: AppSpace.sm),
        if (courses.isEmpty)
          T1FirstCourse(onNew: onNewCourse, onHelp: () => showHelpForPage(context, 'teacher.course_editor'))
        else
          ParentComponent(
            key: const ValueKey('teacher_home_courses_row'),
            child: wide
                ? IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      for (var k = 0; k < 3; k++) ...[
                        if (k > 0) const SizedBox(width: AppSpace.sm),
                        Expanded(child: k < focus.length ? tile(focus[k]) : const SizedBox.shrink()),
                      ],
                    ]),
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: IntrinsicHeight(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        for (var k = 0; k < math.min(focus.length, 6); k++) ...[
                          if (k > 0) const SizedBox(width: AppSpace.sm),
                          SizedBox(width: _kTile, child: tile(focus[k])),
                        ],
                      ]),
                    ),
                  ),
          ),
      ]),
    );

    final stale = staleError == null
        ? null
        : AppBanner(
            icon: Icons.cloud_off_rounded,
            text: 'home_refresh_failed'.tr,
            color: c.warning,
            action: TextButton(onPressed: onRetry, child: Text('retry'.tr)),
          );
    final apps = extra?.onboarding ?? const <MeOnboardingItem>[];
    final needsAction = apps.isNotEmpty && homeApplicationNeedsAction(apps);

    // the hero's chips (phones; the wide hero carries the meeting links beside Go live): the meeting links only —
    // the transfers are the money card's, the courses the bookcase's
    final chips = <Widget>[
      if (onOpenMeetings != null) T1Chip(icon: Icons.videocam_outlined, label: t('روابط الاجتماعات', 'Meeting links'), tone: c.accent2, onTap: onOpenMeetings),
    ];

    // a first visit: the three first steps (the course form from step two on), the body's first card
    final Widget? firstSteps = firstTime && !hasTodo && needsNoPayout == 0
        ? HomeQueueCard(
            title: 'home_tasks'.tr,
            icon: Icons.checklist_rounded,
            child: T1FirstSteps(steps: [
              T1Step(title: 't1_hm_step1'.tr, body: 't1_hm_step1_sub'.tr, onTap: onSetupProfile),
              T1Step(title: 't1_hm_step2'.tr, body: 't1_hm_step2_sub'.tr, onTap: onNewCourse),
              T1Step(title: 't1_hm_step3'.tr, body: 't1_hm_step3_sub'.tr, onTap: onNewCourse),
            ]),
          )
        : null;

    // "My library": the bookcase of my courses and books (the /me/home `shelf`); the course tiles stay the answer of an
    // older server, an empty shelf (the first course card) and `teacher_home.library` switched off
    final money = moneyRows.isEmpty ? null : T1MoneyCard(rows: moneyRows, onEarnings: onOpenEarnings);
    final shelf = extra?.shelf;
    final Widget library = shelf != null && !shelf.isEmpty && !AppConfig.disableList.contains(kTeacherLibraryFeatureKey)
        ? ParentComponent(
            featureKey: kTeacherLibraryFeatureKey,
            child: TeacherShelfSection(
              shelf: shelf,
              onOpenCourse: onOpenCourseId,
              onOpenBook: onOpenBook,
              onNewCourse: onNewCourse,
              onStore: onOpenStore,
              onAllCourses: teacherTabOn(1) ? () => onTab(1) : null,
            ),
          )
        : coursesCard;

    // the bookcase beside money · the inbox · the profile review on a wide window (a case as wide as the page leaves
    // its books in one corner), one under the other on a phone
    final side = <Widget>[
      ?money,
      if (inboxShown) InboxEntry(counts: inboxCounts, unread: unread, onTap: onOpenInbox, padding: EdgeInsets.zero),
      if (extra == null && showFeeds) const InboxEntryCard(padding: EdgeInsets.zero),
      if (extra?.review case final TeacherProfileReview r) T1ProfileReviewCard(rejected: r.rejected, progress: r.progress, onOpen: onSetupProfile),
    ];
    final gap = wide ? AppSpace.lg : AppSpace.md;
    final blocks = <Widget>[
      ?firstSteps,
      T2Columns(from: 900, startFlex: 3, endFlex: 2, start: [HomeEntrance(index: 2, child: library)], end: side),
      if (showFeeds) const HomeAdsSlider(padding: EdgeInsets.zero),
    ];

    return T1HomeHero(
      head: greeting ?? const SizedBox.shrink(),
      stats: figures,
      panels: HomeEntrance(index: 1, child: heroPanels),
      chips: wide ? const [] : chips,
      footer: wide ? null : switcher,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (stale != null) ...[stale, SizedBox(height: gap)],
        for (final r in liveNow) ...[
          T1LiveCard(room: r, onJoin: () => joinHomeLiveRoom(context, r)),
          SizedBox(height: gap),
        ],
        if (needsAction) ...[HomeApplicationCard(items: apps, onOpen: onOpenApplication), SizedBox(height: gap)],
        for (final (i, b) in blocks.indexed) ...[if (i > 0) SizedBox(height: gap), b],
        if (apps.isNotEmpty && !needsAction) ...[SizedBox(height: gap), HomeApplicationCard(items: apps, onOpen: onOpenApplication)],
        if (showFeeds)
          ParentComponent(
            child: Padding(key: const ValueKey('teacher_home_org'), padding: EdgeInsets.only(top: gap), child: const HomeOrgMix()),
          ),
        const SizedBox(height: AppSpace.lg),
      ]),
    );
  }
}

/// A figure in full with its thousands grouped ("12,450" · "١٢٬٤٥٠"), through [appNumber].
String teacherFigure(num n) => appNumber(n.round());

/// "9 students" in the app's language.
String teacherStudentsText(int n) =>
    countText(n, ar1: 'طالب واحد', ar2: 'طالبان', arFew: '{n} طلاب', arMany: '{n} طالبًا', en1: '1 student', en: '{n} students').replaceAll('{n}', appDigits('$n'));

/// This calendar week as the "Upcoming classes" strip draws it (Tea1Home `.th-week`): Sunday first, classes per day,
/// the day letters and today's index.
({List<int> counts, List<String> letters, int today}) teacherWeekStrip(List<ScheduleSession> schedule, {DateTime? now}) {
  final t = AppTime.toZone((now ?? DateTime.now()).toUtc());
  final day = DateTime(t.year, t.month, t.day);
  final today = day.weekday % 7; // Sunday 0 … Saturday 6
  final from = day.subtract(Duration(days: today));
  final counts = List<int>.filled(7, 0);
  for (final x in schedule) {
    final w = AppTime.toZone(teacherSessionUtc(x, x.startTime));
    final d = DateTime(w.year, w.month, w.day).difference(from).inDays;
    if (d >= 0 && d < 7) counts[d]++;
  }
  final utc = (now ?? DateTime.now()).toUtc();
  return (
    counts: counts,
    letters: [for (var i = 0; i < 7; i++) AppTime.date(utc.add(Duration(days: i - today)), pattern: 'EEEEE')],
    today: today,
  );
}

/// Sessions in the next seven days (today included): the "This week" figure of the instructor's home.
int teacherWeekSessions(List<ScheduleSession> schedule, {DateTime? now}) {
  final t = (now ?? DateTime.now()).toUtc();
  final from = DateTime.utc(t.year, t.month, t.day);
  final to = from.add(const Duration(days: 7));
  return schedule.where((x) {
    final at = teacherSessionUtc(x, x.startTime);
    return x.isToday || x.isOngoing || x.isLive || (!at.isBefore(from) && at.isBefore(to));
  }).length;
}

/// A course tile's width in the phone's sideways row.
const double _kTile = AppDashSize.courseTile;



/// One of my courses as the home's tile: how it is taught, subject and price, students, the next class (or "Draft").
class _TeacherCourseTile extends StatelessWidget {
  const _TeacherCourseTile({required this.course, required this.onTap, this.next});
  final TeacherCourse course;
  final String? next;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final x = course;
    final isAr = AppConfig.lang == 'ar';
    final ar = x.titleAr ?? '', en = x.titleEn ?? '';
    final title = isAr ? (ar.isEmpty ? en : ar) : (en.isEmpty ? ar : en);
    final subject = x.category == null ? null : (isAr ? x.category!.nameAr : x.category!.nameEn);
    final cover = TeacherCourseCover(subjectKey: courseSubjectKeyOf(title, subject: subject), seed: title, muted: !x.isPublished, glyph: AppIconSize.lg, glyphAtEnd: true);
    return T1CourseTile(
      title: title,
      cover: x.imageUrl.trim().isEmpty ? cover : AppNetworkImage(url: x.imageUrl, width: double.infinity, fit: BoxFit.cover, borderRadius: BorderRadius.zero, fallback: cover),
      tag: x.type == 'live' ? 'course_list_live'.tr : 'course_list_recorded'.tr,
      tagTone: x.type == 'live' ? AppTone.danger : AppTone.brand,
      meta: [?subject, if (x.effectivePrice > 0) teacherPlanPrice(x)].join(isAr ? '، ' : ', '),
      students: teacherStudentsText(x.studentsCount),
      next: x.isPublished ? next : 'status_draft'.tr,
      isPrivate: x.isPrivate,
      onTap: onTap,
    );
  }
}

/// The courses with the most students first, drafts last.
List<TeacherCourse> teacherCourseFocus(List<TeacherCourse> all) => [...all]
  ..sort((a, b) {
    if (a.isPublished != b.isPublished) return a.isPublished ? -1 : 1;
    return b.studentsCount.compareTo(a.studentsCount);
  });

/// "Your to-do" on the instructor home (D-303): a HomeSection over [TeacherTodoCard] — the count of open items in its
/// title, how many are urgent under it, "See all" to the whole list. Kill switch `teacher_home.todo`.
class TeacherTodoSection extends StatelessWidget {
  const TeacherTodoSection({super.key, required this.list, required this.onOpenItem, required this.onMenu, required this.onSeeAll});
  final TodoList list;
  final void Function(TodoItem) onOpenItem;
  final void Function(TodoItem, TodoMenu) onMenu;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final high = list.highCount;
    return ParentComponent(
      featureKey: 'teacher_home.todo',
      child: HomeSection(
        id: 'teacher.todo',
        title: 'todo_title'.tr,
        count: list.totalCount,
        subtitle: high > 0 ? 'todo_urgent_n'.tr.replaceAll('{n}', '$high') : null,
        foldedSummary: 'todo_folded'.tr.replaceAll('{n}', '${list.totalCount}'),
        actionLabel: 'todo_see_all'.tr,
        onAction: onSeeAll,
        child: TeacherTodoCard(list: list, onOpenItem: onOpenItem, onMenu: onMenu, onSeeAll: onSeeAll),
      ),
    );
  }
}

/// The teacher dashboard's tabs in their full order (teacher_dashboard_screen.dart builds the same list).
const _kTeacherTabs = ['home', 'my_courses', 'my_schedule', 'analysis', 'my_profile'];

/// Whether the shell shows the tab at full-order index [i]: it drops `teacher_tab_<label>` (feature kill switch).
bool teacherTabOn(int i) =>
    i >= 0 && i < _kTeacherTabs.length && !AppConfig.disableList.contains('teacher_tab_${_kTeacherTabs[i]}');

/// The first-visit headline names the app from the admin-set identity (never a hard-coded brand).
String _firstHeadline() {
  final app = AppIdentity.instance.name;
  return app.isEmpty ? 't1_hm_h_first_plain'.tr : 't1_hm_h_first'.tr.replaceAll('{app}', app);
}
