import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_area.dart' show AppArea;
import 'package:flutter_education_app/core/attention/attention_service.dart' show AttentionTabs;
import 'package:flutter_education_app/design/app_shell.dart';
import 'package:flutter_education_app/features/calendar/schedule_page.dart';
import 'package:flutter_education_app/features/calendar/schedule_store.dart';
import 'package:flutter_education_app/features/home/student/home_provider.dart';
import 'package:flutter_education_app/features/data_lab/data_lab_gate.dart';
import 'package:flutter_education_app/features/exams/identity/identity_request_gate.dart';
import 'package:flutter_education_app/utils/widget/app_navigator.dart';
import 'package:flutter_education_app/design/master_detail/entity_search_palette.dart';
import 'package:provider/provider.dart';
import 'package:flutter_education_app/config/app_config.dart' as Helpers;
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/analytics/student/student_analytics_provider.dart';
import 'package:flutter_education_app/features/profile/profile_screen.dart';
import 'package:flutter_education_app/features/courses/student/my_courses/my_courses_provider.dart';
import 'package:flutter_education_app/features/courses/student/my_courses/my_courses_screen.dart';
import 'package:flutter_education_app/features/messaging/notification/notifications_provider.dart';
import 'package:flutter_education_app/features/home/student/home_screen.dart';
import 'package:flutter_education_app/features/notebook/notebooks_page.dart' deferred as notebooks;
import 'package:flutter_education_app/features/exams/student_v2/my_exams_screen.dart' deferred as my_exams;
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart' show examWorkspaceOn;
import 'package:flutter_education_app/core/routing/deferred_screens.dart'
    show DeferredPage, loadDeferredShown, deferredGamesTab, deferredMyTeachersPage, deferredNahwTab, deferredQuranTab, deferredStoreTab, deferredStudentAnalytics, deferredTeachersTab;
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show kTeacherDiscoveryFeature, packagesOff;

// The shells (WideShell / RailShell / MobileShell), DashboardItem and the top-bar icons live in the design layer
// (D-062); re-exported here for the home screens that still import them from this file.
export 'package:flutter_education_app/design/app_shell.dart'
    show WideShell, RailShell, MobileShell, DashboardItem, UserChipButton, NotificationIcon, CalendarIcon;

// ─────────────────────────────────────────────────────────────────────────────
// DashboardScreen — responsive shell
// ─────────────────────────────────────────────────────────────────────────────

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _currentIndex = 0;

  /// The visible tabs: [_allItems] minus the ones the disable list switches off. Rebuilt when the list changes
  /// (a country's or the platform's switch arriving after start-up), so a tab goes or comes without a restart; the
  /// open tab is kept by its label.
  List<DashboardItem> dashboardItems = [];

  /// Every tab this home can have, built once.
  final List<DashboardItem> _allItems = [];

  /// "Play and learn" (D-1340, the redesign's StuHome nav): the store, games, Quran, teachers, grammar and analysis
  /// share ONE slot on a phone and ONE expandable row on the sidebar.
  static const _learn =
      ShellMobileGroup('learn', Icons.sports_esports_outlined, Icons.sports_esports_rounded, 'learn_hub');

  void _applyDisableList() {
    final open = dashboardItems.isEmpty ? null : dashboardItems[_currentIndex.clamp(0, dashboardItems.length - 1)].tabId;
    final next = [
      for (final e in _allItems)
        if (!Helpers.AppConfig.disableList.contains('student_tab_${e.label}') &&
            // the exams redesign's own switch: without it the exams stay on each course's page
            !(e.label == 'exams' && !examWorkspaceOn()) &&
            // package bookings: an account, and packages switched on
            !(e.label == 'my_bookings' && (GuestState.active || packagesOff())) &&
            // Learning Hub v2 teachers (D-1629): the contract's own switch
            !(e.label == 'teachers' && Helpers.AppConfig.disableList.contains(kTeacherDiscoveryFeature)))
          e,
    ];
    dashboardItems = next;
    final i = open == null ? -1 : next.indexWhere((e) => e.tabId == open);
    _currentIndex = i >= 0 ? i : 0;
  }

  void _onDisableListChanged() {
    if (!mounted) return;
    setState(_applyDisableList);
  }

  /// A dialog button / push asked for a tab ("profile" | "my_courses").
  /// Nothing was listening before, so those buttons only popped to this screen and stopped.
  void _onTabRequested() {
    final id = AppNavigator.requestedTab.value;
    if (id == null) return;
    if (id == 'last') {
      // "open the LAST tab" (offline start-up: the last tab is the profile, which holds the
      // Downloads entry). Works whatever tabs the feature list switched off.
      AppNavigator.requestedTab.value = null; // consumed
      if (mounted && dashboardItems.isNotEmpty) {
        setState(() => _currentIndex = dashboardItems.length - 1);
      }
      return;
    }
    final label = switch (id) {
      'profile' => 'my_profile',
      'my_courses' => 'my_courses',
      _ => id, // any tab label ('my_schedule', 'analysis' …) — the home shortcuts use these
    };
    AppNavigator.requestedTab.value = null; // consumed
    if (!mounted) return;
    final i = dashboardItems.indexWhere((e) => e.label == label);
    if (i >= 0) setState(() => _currentIndex = i); // i < 0 → that tab is switched off by the feature list
  }

  @override
  void dispose() {
    AppNavigator.requestedTab.removeListener(_onTabRequested);
    Helpers.AppConfig.disableListVersion.removeListener(_onDisableListChanged);
    ShellStudentTools.openNotebook = null;
    super.dispose();
  }

  @override
  void initState() {
    AppNavigator.requestedTab.addListener(_onTabRequested);
    // the top bar's notebook button (home v2): the page and its editor load on the first tap
    ShellStudentTools.openNotebook = (ctx) async {
      if (!await loadDeferredShown('notebooks', notebooks.loadLibrary) || !ctx.mounted) return;
      if (ctx.mounted) notebooks.openNotebooksPage(ctx);
    };
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _onTabRequested(); // a request made BEFORE this screen existed (cold start from a dialog / push)
      // A guest has no account → no notifications request (it would 401).
      if (!GuestState.active) {
        await context.read<NotificationsProvider>().fetchNotifications();
      }
    });
    _allItems.clear();
    _allItems.addAll([
      DashboardItem(
        CupertinoIcons.home,
        CupertinoIcons.house_fill,
        'home',
            () async => context.read<HomeProvider>().init(context),
        const HomeScreen(),
        // badges (GET /me/attention): Home = my to-dos, More = complaint replies — a guest has no account
        attentionKeys: GuestState.active ? const [] : const [AttentionTabs.home],
        area: AppArea.home, glyph: 'home',
      ),
      DashboardItem(
        CupertinoIcons.book,
        CupertinoIcons.book_fill,
        'my_courses',
        context.read<MyCoursesProvider>().fetchMyEnrollments,
        GuestGate(
          icon: CupertinoIcons.book_fill,
          messageKey: 'guest_locked_my_courses',
          child: MyCoursesScreen(courses: context.read<HomeProvider>().myCourses),
        ),
        area: AppArea.learn, glyph: 'courses',
      ),
      // every exam of every course (exams redesign S01; kill switches student_tab_exams and exam.workspace)
      DashboardItem(
        Icons.assignment_outlined,
        Icons.assignment_rounded,
        'exams',
        null,
        GuestGate(
          icon: Icons.assignment_rounded,
          messageKey: 'xw_p8_guest',
          child: DeferredPage(id: 'student_exams', load: my_exams.loadLibrary, builder: (_) => my_exams.MyExamsScreen()),
        ),
        area: AppArea.exam, glyph: 'exam',
      ),
      DashboardItem(
        Icons.calendar_month_outlined,
        Icons.calendar_month_rounded,
        'my_schedule',
        () async => CalendarStore.instance.invalidate(), // the one schedule page (D-085) reloads its range
        const GuestGate(
          icon: Icons.calendar_month_rounded,
          messageKey: 'guest_locked_schedule',
          child: SchedulePage(asTab: true),
        ),
        area: AppArea.sched, glyph: 'schedule',
      ),
      // the digital store (D-1333): browsing works for a guest, buying asks them to sign in
      DashboardItem(
        Icons.local_mall_outlined,
        Icons.local_mall_rounded,
        'store',
        null,
        deferredStoreTab(),
        mobileGroup: _learn,
        hint: 'learn_hint_store',
        area: AppArea.store,
      ),
      // educational games (D-1346, kill switch student_tab_games): a guest plays without saving
      DashboardItem(
        Icons.extension_outlined,
        Icons.extension_rounded,
        'games',
        null,
        deferredGamesTab(),
        mobileGroup: _learn,
        hint: 'learn_hint_games',
        area: AppArea.games, glyph: 'play',
      ),
      // Quran memorization (D-1347, kill switch student_tab_quran): teachers browse for a guest, progress needs sign-in
      DashboardItem(
        Icons.menu_book_outlined,
        Icons.menu_book_rounded,
        'quran',
        null,
        deferredQuranTab(),
        mobileGroup: _learn,
        hint: 'learn_hint_quran',
        area: AppArea.quran,
      ),
      // every subject's teachers and their packages (Learning Hub v2, D-1629; kill switch teacher_discovery)
      DashboardItem(
        Icons.person_search_outlined,
        Icons.person_search_rounded,
        'teachers',
        null,
        GuestGate(
          icon: Icons.person_search_rounded,
          messageKey: 'guest_locked_teachers',
          child: deferredTeachersTab(),
        ),
        mobileGroup: _learn,
        hint: 'learn_hint_teachers',
        area: AppArea.learn,
      ),
      // «حجوزاتي», one tap from More: my package bookings, then my teachers (kill switch packages). Its badge is an
      // accepted booking that waits for my payment (D-3125)
      DashboardItem(
        Icons.event_available_outlined,
        Icons.event_available_rounded,
        'my_bookings',
        null,
        deferredMyTeachersPage(asTab: true),
        titleKey: 'mbk_title',
        attentionKeys: const [AttentionTabs.packagesToPay],
        mobileGroup: _learn,
        hint: 'learn_hint_my_bookings',
        area: AppArea.learn,
      ),
      // Arabic grammar (D-1349, kill switch student_tab_nahw): levels, lessons, exercises graded on the device
      DashboardItem(
        Icons.translate_outlined,
        Icons.translate_rounded,
        'nahw',
        null,
        deferredNahwTab(),
        mobileGroup: _learn,
        hint: 'learn_hint_nahw',
        area: AppArea.nahw,
      ),
      // D-1340: analysis sits with the Learn group, so the phone bar reads Home · My courses · Schedule · Learn · More (the redesign's order)
      DashboardItem(
        Icons.analytics_outlined,
        Icons.analytics,
        'analysis',
        context.read<StudentAnalyticsProvider>().loadCourses,
        GuestGate(
          icon: Icons.analytics,
          messageKey: 'guest_locked_analysis',
          child: deferredStudentAnalytics(),
        ),
        mobileGroup: _learn,
        hint: 'learn_hint_analysis',
        area: AppArea.exam, glyph: 'chart',
      ),
      DashboardItem(
        Icons.grid_view_outlined,
        Icons.grid_view_rounded,
        'my_profile',
        null,
        const GuestGate(
          icon: CupertinoIcons.person_alt,
          messageKey: 'guest_locked_profile',
          child: ProfileScreen(),
        ),
        attentionKeys: GuestState.active ? const [] : const [AttentionTabs.profile],
        titleKey: 'stu_more_title',
        area: AppArea.me, glyph: 'grid',
      ),
    ]);
    _applyDisableList();
    Helpers.AppConfig.disableListVersion.addListener(_onDisableListChanged);

    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: Helpers.pageDirection,
      child: DataLabGate(
        child: IdentityRequestGate(child: LayoutBuilder(
          builder: (context, constraints) {
            final unread = context.watch<NotificationsProvider>().unreadCount;
            return EntitySearchScope(coursePage: true, child: AppShell(
              width: constraints.maxWidth,
              currentIndex: _currentIndex,
              onTap: (i) {
                if (mounted) setState(() => _currentIndex = i);
              },
              items: dashboardItems,
              unreadCount: unread,
            ));
          },
        )),
      ),
    );
  }
}
