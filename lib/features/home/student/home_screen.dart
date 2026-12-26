// lib/features/home/student/home_screen.dart — the STUDENT home (Track B.4).
//
//   header        greeting · name · calendar · notifications · ContextSwitcher (Personal ↔ organizations) · search
//   Personal (StudentHomeBody, plain values from ONE call — GET /api/v1/me/home, MeHomeService):
//     continue    the editorial lead under the greeting (StudentContinueBlock, home_continue.dart): the ONE course to
//                 pick up now on the emerald block — next lecture, the progress filling and its figure rolling, one
//                 Continue button; "My courses" below leaves it out. A free day draws the sky block instead of a
//                 folded "Today" (StudentFreeDayBlock: what comes next · Full timetable)
//     live now    HomeLiveNow: a course session / meeting on air that I may join (one tap), only while it runs — the
//                 page's one strong accent (no "next up" hero card: it repeated Today's first row, which now says
//                 "Ends in … · room" / "Starts in …")
//     needs you   ONE slim row of pills (HomeStatStrip), only the counts above zero: to do (attention) ·
//                 unread notifications (only while the inbox entry is not drawn: it carries them) · organizations
//                 waiting — every count drawn ONCE on this screen
//     today       today's events, one line each (sessions · timetable slots · exams · meetings, exam pauses
//                 applied); the running one tinted with "Ends in 50 min · Lab 3"; a free day folds by itself
//                 ("No classes today · Next: … · Thu 30") — the empty courses section too. "This week" left the
//                 home (the schedule page has it)
//     my courses  courses_progress[] in one card (StudentCourseSummary): the 3 that matter now, slim lines
//     journey     ONE card under the courses, only with a clear field: "Your learning path" · "Continue your
//                 journey in <field>" · the next step · the path as segments · a "Continue" button straight into the
//                 next course, a slow light sweep (HomeJourneyCard, D-120 / D-309) → the whole path (JourneyPage,
//                 drawn from the same block); no journey yet + the server's `journey_hint` → "Plan your learning
//                 path" · Pick your interests (HomeJourneyInvite)
//     reminder    the daily ayah / hadith (HubReminderCard, hubs U4) from /me/home's `reminder`; none sent = no card
//     my library  the newest books I own (≤ 8, /me/home's `library`) on a shelf (StoreBookShelf, D-1925) · All my
//                 library → StoreLibraryPage; empty = the bare shelf + Browse the store; hidden with the store off
//     inbox       ONE slim entry (InboxEntry: "3 to do · 2 unread · 1 overdue", the actionable count = to-dos +
//                 unread notifications) → the inbox page on To do
//     feeds       ads · categories · best teachers (HomeProvider's marketing call, never awaited for the first paint;
//                 each leaf listens on its own). The filtered "Other courses" strip moved to the Explore page and the
//                 "Join your university" entry (OrgHomeEntry, org_member_pages.dart) to the More page (the owner, v11 P5)
//   v11 P5 (the owner): the body is ONE column at every width; "Needs your attention" and "Today" sit inside the
//   petrol hero as two glass panels (StudentHeroPanels, home_hero_panels.dart)
//   Organization: OrgMemberHome of the selected organization (from the same payload's org_overview).
//
// Motion: ONE orchestrated entrance — the greeting block leads, the first two blocks under it follow 50 ms apart
// (HomeEntrance); everything below simply is there (no fade-up on every section).
// Loading: one coordinated AppListSkeleton; failure: ErrorRetry (+ auto-retry when back online); an older server
// without /me/home gets the same body from today's separate calls (MeHomeService's legacy composition).
// No context.watch at the top: the header, the search box and the feeds listen at the leaves.
// Layout test: test/ui/student_home_layout_test.dart.
library;

import 'package:flutter_education_app/features/help/help_tour.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/core/home/home_booking.dart';
import 'package:flutter_education_app/core/home/me_home.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_fold_head.dart';
import 'package:flutter_education_app/design/boot_splash.dart' show SplashState;
import 'package:flutter_education_app/design/calendar_entry.dart' show ChatEntryIcon;
import 'package:flutter_education_app/design/context_switcher.dart';
import 'package:flutter_education_app/design/home_kit.dart';
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/design/home_a2.dart';
import 'package:flutter_education_app/design/sync_status_chip.dart' show SyncStatusChip;
import 'package:flutter_education_app/core/offline/sync/sync_status.dart' show SyncStatus;
import 'package:flutter_education_app/features/help/help_info_button.dart';
import 'package:flutter_education_app/features/ads/ads_pages.dart';
import 'package:flutter_education_app/features/org/home_org_mix.dart';
import 'package:flutter_education_app/features/org/org_home_tab.dart' show homeTabs;
import 'package:flutter_education_app/core/routing/deferred_screens.dart';
import 'package:flutter_education_app/features/org/org_member_today.dart' show orgTodayEpoch;
import 'package:flutter_education_app/features/calendar/calendar_models.dart' show CalEvent;
import 'package:flutter_education_app/features/courses/home_course_list.dart';
import 'package:flutter_education_app/features/store/store_api.dart' show storeOff;
import 'package:flutter_education_app/features/store/store_library.dart' show StoreLibraryPage;
import 'package:flutter_education_app/features/store/store_shelf.dart';
import 'package:flutter_education_app/features/messaging/inbox/unified_inbox.dart' show InboxEntry, InboxItem, InboxScreen, inboxEntryCounts, inboxEntryShown;
import 'package:flutter_education_app/features/courses/roadmap/journey_page.dart';
import 'package:flutter_education_app/features/courses/roadmap/recommendations.dart' show RecommendationsPage, showInterestsSheet;
import 'package:flutter_education_app/features/home/student/home_continue.dart';
import 'package:flutter_education_app/features/home/student/home_event_rows.dart';
import 'package:flutter_education_app/features/home/student/home_hero.dart';
import 'package:flutter_education_app/features/store/manage/store_manage_api.dart' show storeKindLabel;
import 'package:flutter_education_app/features/store/store_item_page.dart' show StoreItemPage;
import 'package:flutter_education_app/features/home/student/library_saves.dart' show HomeSavedItem;
import 'package:flutter_education_app/features/home/student/home_hero_panels.dart';
import 'package:flutter_education_app/features/home/student/home_sections.dart';
import 'package:flutter_education_app/features/courses/category/subject_tiles.dart' show SubjectsCard;
import 'package:flutter_education_app/features/home/student/home_journey.dart';
import 'package:flutter_education_app/features/home/student/home_market.dart';
import 'package:flutter_education_app/features/home/student/home_roadmap.dart';
import 'package:flutter_education_app/features/home/student/library_cabinet_page.dart';
import 'package:flutter_education_app/features/home/student/schedule/day_card.dart';
import 'package:flutter_education_app/features/home/student/schedule/day_plan_data.dart';
import 'package:flutter_education_app/features/games/champions/champions_models.dart' show HomeChampion, championsOff;
import 'package:flutter_education_app/features/games/champions/champions_page.dart' show HallOfChampionsPage;
import 'package:flutter_education_app/features/games/champions/winner_sheet.dart' show HomeChampionLine;
import 'package:flutter_education_app/features/home/home_application_card.dart';
import 'package:flutter_education_app/features/hubs/reminder_card.dart';
import 'package:flutter_education_app/features/profile/private/quran_settings_page.dart' show openQuranSettings;
import 'package:flutter_education_app/features/quran/quran_routes.dart' show openQuranReader;
import 'package:flutter_education_app/features/quran/reader/quran_place.dart' show QuranPlace;
import 'package:flutter_education_app/features/home/student/home_live.dart';
import 'package:flutter_education_app/features/home/student/home_provider.dart';
import 'package:flutter_education_app/features/profile/study_profile/study_profile_model.dart' show kStudyProfileFeatureKey;
import 'package:flutter_education_app/features/profile/study_profile/study_profile_pages.dart' show StudyProfilePage;
import 'package:flutter_education_app/utils/widget/app_navigator.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart' show ThemeConfigX;
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show ErrorRetry;
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/courses/category/categories_provider.dart';
import 'package:flutter_education_app/features/courses/category/categories_screen.dart';
import 'package:flutter_education_app/features/courses/course_access.dart';
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/guest/guest_home_parts.dart' show GuestCoursesCard, GuestFeatureCard, guestBooksOf;
import 'package:flutter_education_app/features/courses/student/list/courses_list_screen.dart';
import 'package:flutter_education_app/features/home/student/all_teachers_page.dart';
import 'package:flutter_education_app/features/home/student/dashboard/dashboard_screen.dart' show CalendarIcon, NotificationIcon, UserChipButton;
import 'package:flutter_education_app/features/home/student/models.dart';
import 'package:flutter_education_app/features/profile/public_profile/public_profile_page.dart' show openPersonProfile;
import 'package:flutter_education_app/features/home/student/component/search_bar_icon.dart';
import 'package:flutter_education_app/design/quick_meeting_entry.dart';

// ═════════════════════════════════════════════════════════════════════════════
//  Data (plain values → the body is layout-tested without providers)
// ═════════════════════════════════════════════════════════════════════════════

class StudentHomeData {
  const StudentHomeData({
    this.home,
    this.loading = false,
    this.error,
    this.guest = false,
    this.orgWaiting = 0,
    this.now,
    this.liveNow = const [],
  });

  /// The home payload; null while loading / after a failure.
  final MeHome? home;
  final bool loading;

  /// Safe-to-show text of the last failure (shown only when nothing is cached).
  final String? error;
  final bool guest;

  /// What waits in the organizations (the switcher's badge) — a card when > 0.
  final int orgWaiting;

  /// A fixed clock (tests); null = the device clock, ticking every 30 s.
  final DateTime? now;

  /// The rooms live right now that I may join (MeHomeService.liveNow) — the "Live now" banner on top.
  final List<MeLiveRoom> liveNow;
}

// ═════════════════════════════════════════════════════════════════════════════
//  Screen
// ═════════════════════════════════════════════════════════════════════════════

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// The feeds move from under the skeleton to under the sections when /me/home answers: a GlobalKey moves them
  /// instead of mounting them again (a remount asked GET /ads/feed, /home/mix and /org/public/mine a second time).
  final _feedsKey = GlobalKey(debugLabel: 'student_home.feeds');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // the day first (one call, cached); the marketing feeds load beside it and are never awaited
      if (!GuestState.active) MeHomeService.instance.ensure();
      context.read<HomeProvider>().init(context);
    });
  }

  Future<void> _refresh() async {
    orgTodayEpoch.value++; // hosts of the older org agenda still listen
    await Future.wait<void>([
      if (!GuestState.active) MeHomeService.instance.refresh(),
      if (!GuestState.active) AppModeController.instance.refresh(),
      context.read<HomeProvider>().init(context),
    ]);
  }

  void _tab(String id) => AppNavigator.requestedTab.value = id;

  @override
  Widget build(BuildContext context) {
    final guest = GuestState.active;

    Widget search({EdgeInsetsGeometry? padding}) => HelpTourTarget(pageId: 'home.student', id: 'search', child: ParentComponent(
          key: const ValueKey('student_home.search'),
          child: Selector<HomeProvider, List<CourseModel>>(
            selector: (_, p) => p.otherCourses,
            builder: (_, courses, _) =>
                padding == null ? SearchBarIcon(courses: courses) : SearchBarIcon(courses: courses, padding: padding),
          ),
        ));

    final header = ParentComponent(
      key: const ValueKey('student_home.top_bar'),
      child: HomeEntrance(
        index: 0,
        child: Selector<MyAuthProvider, UserModel?>(
          selector: (_, p) => p.currentUser,
          builder: (context, user, _) => ListenableBuilder(
            listenable: Listenable.merge([MeHomeService.instance, AppModeController.instance]),
            builder: (context, _) {
              final home = MeHomeService.instance.home;
              final isOrg = AppModeController.instance.isOrg;
              // D-1100: the shared greeting row — the day in one line, the workspace pill, ONE primary action
              // (Continue the course to pick up, else the timetable)
              final featured = guest || isOrg || home == null
                  ? null
                  : homeContinueCourse(home.coursesProgress, events: [...home.today, ...home.upcoming]);
              // room above the greeting (as the other homes' HomeA2Layout): at the scroll view's top edge a phone
              // clipped the title's tall Arabic glyphs
              return Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.ml, AppSpace.sm, AppSpace.ml, 0),
                child: StudentGreeting(
                  name: guest ? 'guest_name'.tr : _firstOr(user?.name, 'sir'.tr),
                  subline: guest
                      ? null
                      : isOrg
                          ? orgModeDaySummary(home, AppModeController.instance, MeHomeService.instance.liveNow.length)
                          : studentDaySummary(home, MeHomeService.instance.liveNow.length, null,
                              contextSwitchVisible(AppModeController.instance) ? AppModeController.instance.pendingTotal : 0),
                  switcher: guest ? null : homeContextSwitcher(),
                  actions: [if (!guest) const QuickMeetingIcon()],
                  shellActions: [if (!guest) const CalendarIcon(), if (!guest) const ChatEntryIcon(), if (!guest) const NotificationIcon(unreadCount: 0, withTodos: false)],
                  leading: user == null ? null : UserChipButton(user: user, showLabel: false),
                  primary: guest || isOrg
                      ? null
                      : featured != null
                          ? AppButton.primary(
                              label: 'continue'.tr,
                              icon: Icons.play_arrow_rounded,
                              size: AppButtonSize.sm,
                              onPressed: () => AppNavigator.openCourse(featured.courseId),
                            )
                          : AppButton.secondary(
                              label: 'home_full_timetable'.tr,
                              icon: Icons.calendar_month_rounded,
                              size: AppButtonSize.sm,
                              onPressed: () => _tab('my_schedule'),
                            ),
                ),
              );
            },
          ),
        ),
      ),
    );

    // the shell's icons (phone: in the top band; a wide window's shell top bar carries its own)
    List<Widget> phoneIcons(UserModel? user) => [
          if (!guest && !SyncStatus.instance.value.quiet) const SyncStatusChip(),
          // StuHome's phone bar: the shell's student tools (messages and the bell; the context switcher, help, the
          // quick meeting and refresh wait in its menu)
          if (!guest) ShellPhoneTools(helpPageId: 'home.student', onRefresh: _refresh),
          if (guest) const HelpInfoButton(pageId: 'home.student'),
          if (guest) StudentGuestSignIn(onTap: GuestGuard.goToLogin),
        ];

    Widget personal(BuildContext context) => Selector<MyAuthProvider, UserModel?>(
          selector: (_, p) => p.currentUser,
          builder: (context, user, _) => ListenableBuilder(
            listenable: Listenable.merge([MeHomeService.instance, AppTime.version, SyncStatus.instance]),
            builder: (context, _) {
              final svc = MeHomeService.instance;
              final ctl = AppModeController.instance;
              final home = svc.home;
              final phone = !HomeHeader.shellTopBar(context);
              final featured =
                  guest || home == null ? null : homeContinueCourse(home.coursesProgress, events: [...home.today, ...home.upcoming]);
              final hero = ParentComponent(
                key: const ValueKey('student_home.top_bar'),
                child: StudentHomeHero(
                  name: guest ? 'guest_name'.tr : _firstOr(user?.name, 'sir'.tr),
                  guest: guest,
                  guestBooks: guest ? guestBooksOf(_guestSubjectNames(context.watch<CategoriesProvider>().categories)) : const [],
                  // the phone's folding head paints the field itself; a wide window's hero is the shell's (D-1900)
                  surface: !phone,
                  home: home,
                  line: studentHeroLine(
                      live: svc.liveNow, featured: featured, guest: guest, courses: home?.coursesProgress ?? const []),
                  // what comes after the live class / next today ("Then the functions quiz, it closes at 9 PM")
                  daySummary: guest ? null : studentHeroSubline(home, AppTime.now(), live: svc.liveNow.isNotEmpty),
                  onTab: _tab,
                  // v11 P5: "Needs your attention" and "Today" live in the hero (the body is one column)
                  panels: guest || home == null
                      ? null
                      : _HomeClock(
                          fixed: null,
                          builder: (context, now) => studentHeroPanelsOf(
                            home,
                            now,
                            orgWaiting: contextSwitchVisible(ctl) ? ctl.pendingTotal : 0,
                            onOpenTodoItem: (x) => openAttentionItem(context, AttentionItem(x.raw)).then((_) => svc.refresh()),
                            onOpenTodo: () => showAttentionItems(context, AttentionTabs.home),
                            onOpenOrgs: () => showContextSwitcherSheet(context),
                            onBooking: (b) => openHomeBooking(context, b).then((_) => svc.refresh()),
                            onBookings: () => openMyBookings(context).then((_) => svc.refresh()),
                            // home v2: "Complete your profile" and "Plan your path" are small chips in this panel
                            nudges: studentNudgesOf(
                              home,
                              onStudy: () => Navigator.of(context)
                                  .push(MaterialPageRoute(builder: (_) => const StudyProfilePage()))
                                  .then((_) => svc.refresh()),
                              onInterests: () => showInterestsSheet(context).then((saved) {
                                if (saved == true) svc.refresh();
                              }),
                            ),
                          ),
                        ),
                ),
              );
              final body = StudentHomeBody(
                data: StudentHomeData(
                  home: home,
                  loading: svc.loading && home == null,
                  error: svc.failed ? svc.error!.message : null,
                  guest: guest,
                  orgWaiting: contextSwitchVisible(ctl) ? ctl.pendingTotal : 0,
                  liveNow: svc.liveNow,
                ),
                onTab: _tab,
                onRetry: svc.refresh,
                onOpenCourse: (id) => AppNavigator.openCourse(id),
                onOpenJourney: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    settings: const RouteSettings(name: '/journey'),
                    builder: (_) => JourneyPage(initial: homeJourney(svc.home?.journey)),
                  ),
                ),
                // the interests sheet; a save can give the student a journey → the home reloads
                onPickInterests: () => showInterestsSheet(context).then((saved) {
                  if (saved == true) svc.refresh();
                }),
                // what was answered there leaves the counts: the home reloads when the inbox closes
                onOpenInbox: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const InboxScreen()))
                    .then((_) => svc.refresh()),
                onOpenNotifications: () => Navigator.of(context).pushNamed('/notifications'),
                onOpenApplication: (x) => openHomeApplication(context, x, onClosed: svc.refresh),
                // an ask of an organization (D-1400) → my ask page; the answer leaves the card on return
                onOpenAsk: (x) => AppNavigator.openModule('student_ask', targetId: x.id, orgId: x.orgId).then((_) => svc.refresh()),
                onOpenBookings: () => openMyBookings(context).then((_) => svc.refresh()),
                // the search leads the discovery part below the day (the design's Explore carries it too)
                feeds: KeyedSubtree(
                  key: _feedsKey,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const SizedBox(height: AppSpace.md),
                    // the search is a button of the top bar (the pill on a wide window, the icon beside the messages on
                    // a phone): the body's box would repeat it. A guest has no such button and keeps the box
                    if (phone && guest)
                      Builder(builder: (context) => search(padding: EdgeInsets.symmetric(horizontal: _homeInset(context)))),
                    // a guest's home (Stu1Public?screen=guesthome): "Courses for your grade", then the subjects as soft
                    // tint tiles, both from the public catalogue
                    if (guest)
                      Consumer<HomeProvider>(
                        builder: (context, p, _) => p.otherCourses.isEmpty
                            ? const SizedBox.shrink()
                            : Padding(
                                padding: EdgeInsets.fromLTRB(_homeInset(context), AppSpace.md, _homeInset(context), 0),
                                child: GuestCoursesCard(
                                  courses: p.otherCourses,
                                  onOpen: (c) => openCourse(context, c, p.api),
                                  onAll: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CoursesListScreen(homeCourses: [], forMyCourses: false))),
                                ),
                              ),
                      ),
                    if (guest)
                      Consumer2<CategoriesProvider, HomeProvider>(
                        builder: (context, cats, home, _) => Padding(
                          padding: EdgeInsets.fromLTRB(_homeInset(context), AppSpace.md, _homeInset(context), 0),
                          child: _GuestSubjectsRow(
                            featured: home.otherCourses.firstOrNull,
                            onFeatured: (c) => openCourse(context, c, home.api),
                            subjects: SubjectsCard(
                            categories: cats.categories,
                            max: 6,
                            tinted: true,
                            onOpen: (cat) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoriesScreen(selectedId: cat.id))),
                            onAll: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CategoriesScreen())),
                          ),
                          ),
                        ),
                      ),
                    const _Feeds(),
                  ]),
                ),
              );
              // D-1900: the top bar and the hero are one container that folds into the bar on scroll
              final kicker = guest ? 'sa_greet_guest'.tr : studentGreetingKicker(_firstOr(user?.name, 'sir'.tr));
              // a wide window: the shell's full-width bar folds over the hero as the page scrolls (D-1900)
              if (!phone) {
                return AppRefresh(
                  onRefresh: _refresh,
                  child: CustomScrollView(
                    physics: const ClampingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                    slivers: [
                      SliverToBoxAdapter(
                        child: AppHeroOverlap(
                          overlap: StuHome.overlapWide,
                          hero: hero,
                          body: Align(
                            alignment: Alignment.topCenter,
                            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: kHomeWideMax), child: body),
                          ),
                        ),
                      ),
                      const SliverToBoxAdapter(child: SizedBox(height: AppSpace.xl)),
                    ],
                  ),
                );
              }
              return AppFoldHead(
                maxWidth: kHomeWideMax,
                onRefresh: _refresh,
                hideOnScroll: true, // home v2: the bar leaves on the way down, returns on the way up
                hero: hero,
                body: body,
                toolbar: (context, fold) => phone
                    ? Padding(
                        padding: const EdgeInsetsDirectional.only(start: AppSpace.md, end: AppSpace.xs),
                        child: Row(children: [
                          ExcludeSemantics(
                            child: Image.asset('assets/images/logo_mark_on_dark.png', width: AppIconSize.xl, height: AppIconSize.xl),
                          ),
                          const SizedBox(width: AppSpace.sm),
                          Expanded(child: AppFoldTitle(open: 'sa_home_top_title'.tr, folded: kicker, fold: fold)),
                          Flexible(
                            flex: 3,
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              reverse: true,
                              child: Row(mainAxisSize: MainAxisSize.min, children: phoneIcons(user)),
                            ),
                          ),
                        ]),
                      )
                    : Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                        child: Row(children: [
                          Expanded(flex: 3, child: AppFoldTitle(open: 'home'.tr, folded: kicker, fold: fold)),
                          const SizedBox(width: AppSpace.md),
                          Expanded(flex: 7, child: ShellHeroTools(onRefresh: _refresh, helpPageId: 'home.student')),
                        ]),
                      ),
              );
            },
          ),
        );

    // a desktop window: one wide calm card over the page's pattern (homeCardWidth), the dashboard inside it
    return AppAreaScope(
      area: AppArea.home,
      child: LayoutBuilder(
      builder: (context, area) => BasePage(
      key: const ValueKey('student_home'),
      // the personal home runs edge to edge: its green head meets both sides of the page (the owner, D-1900 v7);
      // its body keeps the home's width inside. Organization mode keeps the card.
      useWebCard: AppModeController.instance.isOrg,
      // a gradient kit: the personal home sits on the flat page colour (no lattice, StuHome); org mode keeps the canvas
      background: !AppModeController.instance.isOrg && context.colors.kit.gradient ? context.colors.background : null,
      maxWith: homeCardWidth(area.maxWidth),
      child: ListenableBuilder(
        listenable: Listenable.merge([homeTabs, AppModeController.instance]),
        builder: (context, _) => !AppModeController.instance.isOrg
            // the personal home: its own folding head reaches under the status bar (D-1900)
            ? SafeArea(top: false, child: personal(context))
            : SafeArea(
                child: AppRefresh(
                  onRefresh: _refresh,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: kHomeWideMax),
                      child: CustomScrollView(
                        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                        slivers: [
                          // Organization mode keeps its greeting row and the organization's home (not redesigned)
                          SliverToBoxAdapter(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              header,
                              HomeNarrowOnly(child: Padding(padding: const EdgeInsets.only(bottom: AppSpace.md), child: search())),
                              const SizedBox(height: AppSpace.xs),
                              deferredOrgMemberHome(showPickerInHero: false),
                            ]),
                          ),
                          const SliverToBoxAdapter(child: SizedBox(height: AppSpace.xl)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    ),
    ),
    );
  }
}

/// The student's greeting row (D-1100): the greeting, the day in one line, then the workspace pill and ONE primary
/// action (Continue, else the timetable) — the shared HomeGreetingRow. On a phone (no shell top bar) the calendar /
/// chat / bell, help and the account chip join the row. Plain values.
class StudentGreeting extends StatelessWidget {
  const StudentGreeting({
    super.key,
    required this.name,
    this.subline,
    this.switcher,
    this.actions = const [],
    this.shellActions = const [],
    this.leading,
    this.primary,
    this.helpPageId = 'home.student',
  });

  final String name;
  final String? subline;
  final Widget? switcher, leading, primary;
  final List<Widget> actions, shellActions;
  final String? helpPageId;

  @override
  Widget build(BuildContext context) {
    final phone = !HomeHeader.shellTopBar(context);
    return ListenableBuilder(
      // the offline chip (D-1351) joins the row only while it has something to say: a hidden one would leave a gap
      listenable: Listenable.merge([AppTime.version, SyncStatus.instance]),
      builder: (context, _) => HomeGreetingRow(
        name: name,
        subline: subline,
        trailing: [
          ?switcher,
          if (phone && !SyncStatus.instance.value.quiet) const SyncStatusChip(),
          ...actions,
          if (phone) ...[...shellActions, if (helpPageId != null) HelpInfoButton(pageId: helpPageId!), ?leading],
          ?primary,
        ],
      ),
    );
  }
}

/// Organization mode's greeting line, from exactly what that organization's home draws (OrgMemberHomeBody): its
/// today, the strip's counts (to do · approvals for a manager · due soon · news) and its "What needs you" rows —
/// those rows also carry governance work the overview's counts leave out, so "all caught up" never sits beside
/// "To do 1" (M6). Null without the /me/home payload (an older server: the caller's own line stays).
String? orgModeDaySummary(MeHome? home, AppModeController ctl, int liveRooms, [DateTime? nowUtc]) {
  final current = ctl.isOrg ? ctl.current : null;
  if (home == null || current == null) return null;
  final orgId = meHomeInt(meHomeMap(current['organization'])['id'], -1);
  final base = home.orgEntry(orgId) ?? current;
  // this organization's open asks (D-1400) wait for my answer too: never 'nothing waiting' beside the asks card
  final asks = homeAsksOf(home.raw).where((x) => x.orgId == orgId).length;
  final todo = meHomeMap(base['todo']);
  final entry = asks == 0 ? base : {...base, 'todo': {...todo, 'total': meHomeInt(todo['total']) + asks}};
  return orgDaySummaryOf(entry, home.todayOf(orgId), home.inboxPreviewOf(orgId), liveRooms, nowUtc);
}

/// Pure part of [orgModeDaySummary]: the overview [entry], the organization's [today] and its inbox preview rows.
String orgDaySummaryOf(Map<String, dynamic> entry, List<CalEvent> today, List<Map<String, dynamic>> inbox, int liveRooms,
    [DateTime? nowUtc]) {
  final now = nowUtc ?? AppTime.now();
  final todo = meHomeMap(entry['todo']);
  final ap = meHomeMap(entry['approvals']);
  final manages = entry['manage'] != null;
  final strip = meHomeInt(todo['total']) + (manages ? meHomeInt(ap['total']) : 0);
  final rowsTodo = inbox.where((x) => '${x['segment'] ?? 'todo'}' == 'todo').length;
  final day = today.where((e) => !e.declined).toList();
  final running = day.where((e) => !e.start.isAfter(now) && e.end.isAfter(now)).length;
  final next = day.where((e) => e.start.isAfter(now)).firstOrNull;
  return homeDaySummary(
    sessions: day.length,
    live: liveRooms > running ? liveRooms : running,
    todo: strip > rowsTodo ? strip : rowsTodo,
    othersWaiting: meHomeInt(entry['news']) > 0 || meHomeInt(todo['due_soon']) + meHomeInt(todo['overdue']) > 0 || inbox.isNotEmpty,
    nextAt: next == null ? null : AppTime.time(next.start),
  );
}

/// The greeting's one line for a student / member: today's count, what is live (or the next start), the to-dos.
/// Null while nothing is loaded.
String? studentDaySummary(MeHome? home, int liveRooms, [DateTime? nowUtc, int orgWaiting = 0]) {
  if (home == null) return null;
  final now = nowUtc ?? AppTime.now();
  final today = home.today.where((e) => !e.declined).toList();
  final running = today.where((e) => !e.start.isAfter(now) && e.end.isAfter(now)).length;
  final next = today.where((e) => e.start.isAfter(now)).firstOrNull;
  return homeDaySummary(
    sessions: today.length,
    live: liveRooms > running ? liveRooms : running,
    // D-1100: the same count as the home's queue card (to do + what the organizations wait for)
    todo: home.attentionCount(AttentionTabs.home) + orgWaiting,
    othersWaiting: home.notificationsUnread > 0 || home.inboxTodo > 0,
    nextAt: next == null ? null : AppTime.time(next.start),
  );
}

/// The hero ring of the student home (D-631): the average progress of my courses, 0..1; null with none.
double? studentAverageProgress(MeHome? home) {
  final cp = home?.coursesProgress ?? const <MeCourseProgress>[];
  if (cp.isEmpty) return null;
  return (cp.fold<double>(0, (s, x) => s + x.progress) / cp.length / 100).clamp(0.0, 1.0);
}

// ═════════════════════════════════════════════════════════════════════════════
//  Body
// ═════════════════════════════════════════════════════════════════════════════

/// The Personal side of the student home: plain values in, callbacks out (no providers inside).
class StudentHomeBody extends StatelessWidget {
  const StudentHomeBody({
    super.key,
    required this.data,
    required this.onTab,
    this.onRetry,
    this.onOpenCourse,
    this.onOpenJourney,
    this.onPickInterests,
    this.onOpenInbox,
    this.onOpenNotifications,
    this.onOpenApplication,
    this.onOpenAsk,
    this.onOpenBookings,
    this.feeds,
    this.dayStore,
  });

  final StudentHomeData data;

  /// Dashboard tab by label: 'my_courses' · 'my_schedule' · 'analysis'.
  final ValueChanged<String> onTab;
  final VoidCallback? onRetry;
  final ValueChanged<int>? onOpenCourse;

  /// The journey card → the whole path (JourneyPage).
  final VoidCallback? onOpenJourney;

  /// The "Plan your learning path" invitation → the interests sheet (D-309).
  final VoidCallback? onPickInterests;
  final VoidCallback? onOpenInbox;
  final VoidCallback? onOpenNotifications;

  /// A case of "Your application" → its applicant page (D-1210).
  final ValueChanged<MeOnboardingItem>? onOpenApplication;

  /// An ask of "Waiting for your answer" (`/me/home` asks[], D-1400) → the ask page.
  final ValueChanged<MeAskItem>? onOpenAsk;

  /// My package bookings (the card of a student with a booking and no course yet).
  final VoidCallback? onOpenBookings;

  /// Ads, organizations, other courses … (network widgets) — null in layout tests.
  final Widget? feeds;

  /// Where the day card keeps the student's marks (this device by default; tests pass a MemoryDayPlanStore).
  final DayPlanStore? dayStore;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => _HomeInset(inset: studentHomeInset(box.maxWidth), child: _content(context)),
      );

  Widget _content(BuildContext context) {
    final inset = _homeInset(context);
    if (data.guest) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        HomeEntrance(
          index: 1,
          child: ParentComponent(
            key: const ValueKey('student_home.upcoming_banner'),
            child: Padding(padding: EdgeInsets.symmetric(horizontal: inset), child: const GuestPromoCard()),
          ),
        ),
        AppSpace.gapMd,
        ?feeds,
      ]);
    }
    final home = data.home;
    if (home == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (data.error != null && !data.loading)
          ErrorRetry(message: data.error!, onRetry: onRetry ?? () {})
        else
          AppListSkeleton(items: 6, padding: EdgeInsets.symmetric(horizontal: inset)),
        AppSpace.gapMd,
        ?feeds,
      ]);
    }
    return _HomeClock(
      fixed: data.now,
      builder: (context, now) => _Sections(home: home, now: now, body: this),
    );
  }
}

/// The body's side inset for this subtree (28 wide, 12 on a phone), set by [StudentHomeBody] from its own width.
class _HomeInset extends InheritedWidget {
  const _HomeInset({required this.inset, required super.child});
  final double inset;

  @override
  bool updateShouldNotify(_HomeInset old) => old.inset != inset;
}

double _homeInset(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_HomeInset>()?.inset ?? kStudentHomeInset;

/// Rebuilds every 30 s so the countdown and the "done" states stay true; a fixed clock never ticks (tests).
class _HomeClock extends StatefulWidget {
  const _HomeClock({required this.fixed, required this.builder});
  final DateTime? fixed;
  final Widget Function(BuildContext context, DateTime nowUtc) builder;

  @override
  State<_HomeClock> createState() => _HomeClockState();
}

class _HomeClockState extends State<_HomeClock> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.fixed == null) _timer = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, widget.fixed ?? AppTime.now());
}

class _Sections extends StatelessWidget {
  const _Sections({required this.home, required this.now, required this.body});
  final MeHome home;
  final DateTime now;
  final StudentHomeBody body;

  // the premium layout (D-631) picks its pieces by width: the stat row on a desktop, the shortcut grid and the
  // horizontal course tiles on a phone (the same data either way)
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) => _build(context, homeIsWide(box.maxWidth)));

  Widget _build(BuildContext context, bool wide) {
    final data = body.data;
    final inboxCounts = inboxEntryCounts(home.inboxPreview.map(InboxItem.new).toList(), counts: home.inboxCounts, now: now);
    // the inbox entry carries the actionable count (to-dos + unread notifications)
    final entryShown = inboxEntryShown(inboxCounts, unread: home.notificationsUnread);
    final live = data.liveNow;
    final events = [...home.today, ...home.upcoming];

    // v11 P5 (the owner): ONE column at every width — live · pick up where you left off · my library · the rest;
    // "Needs your attention" and "Today" are in the hero (StudentHeroPanels)
    // home v2: the day is ONE card (the planner's): fixed events, the lessons that fit, "continue where you left off"
    // as its first lesson; it replaces the continue card and the hero's "Today"
    final byId = {for (final e in events) '${e.source}:${e.id}': e};
    // a day with nothing to study or attend draws no card at all (never a card of play time alone)
    final dayData = dayPlanDataOf(home, now);
    final cont = (home.coursesProgress.isEmpty && events.isEmpty) || AppConfig.disableList.contains('student_home.day_plan') || !dayPlanHasWork(dayData)
        ? null
        : StudentDayCard(
            key: const ValueKey('home.day'),
            data: dayData,
            now: now,
            store: body.dayStore ?? DeviceDayPlanStore('${Provider.of<MyAuthProvider?>(context, listen: false)?.currentUser?.id ?? 0}'),
            onOpenCourse: body.onOpenCourse,
            onOpenEvent: (id) {
              final e = byId[id];
              if (e != null) openHomeEvent(context, e);
            },
            onGames: _studentTabOn('games') ? () => AppNavigator.openModule('games') : null,
            onSchedule: _studentTabOn('my_schedule') ? () => body.onTab('my_schedule') : null,
            onBudget: body.dayStore == null ? pushPlanBudget : null,
          );

    // ── inbox: ONE slim entry, only while it holds something (its count is the actionable one)
    final inbox = !entryShown ? null : InboxEntry(counts: inboxCounts, unread: home.notificationsUnread, onTap: body.onOpenInbox, padding: EdgeInsets.zero);

    // ── no course yet: the invitation to browse (the continue card carries the courses otherwise)
    // (a booking on its way is the truer thing to say, and the way to it)
    final booked = home.packageBookings;
    final toPay = booked.any((b) => b.needsMe);
    final courses = home.coursesProgress.isNotEmpty
        ? null
        : HomeSideCard(
            title: 'sv_my_courses'.tr,
            icon: Icons.auto_stories_rounded,
            count: 0,
            actionLabel: 'sv_home_s_browse'.tr,
            onAction: () => body.onTab('my_courses'),
            child: booked.isNotEmpty
                ? AppEmpty(
                    key: const ValueKey('home.booked'),
                    icon: Icons.event_available_rounded,
                    title: (toPay ? 'hbk_pay_title' : 'hbk_wait_title').tr,
                    message: 'hbk_hint'.tr,
                    actionLabel: 'mbk_title'.tr,
                    onAction: body.onOpenBookings,
                  )
                : AppEmpty(
                    icon: Icons.auto_stories_rounded,
                    title: 'sv_home_s_no_courses'.tr,
                    message: 'sv_home_s_no_courses_hint'.tr,
                    actionLabel: 'sv_home_s_browse'.tr,
                    onAction: () => body.onTab('my_courses'),
                  ),
          );
    final j = homeJourney(home.journey);
    final asks = homeAsksOf(home.raw);
    // Games v3 (D-1772): my newest win, from /me/home's `champion` block — one slim line, no request of its own
    final champ = championsOff() ? null : HomeChampion.maybe(home.raw['champion']);
    final champion = champ == null
        ? null
        : HomeChampionLine(
            win: champ,
            onOpen: () => Navigator.of(context).push(MaterialPageRoute<void>(
                settings: const RouteSettings(name: '/games/champions'),
                builder: (_) => HallOfChampionsPage(scope: champ.scope, tab: champ.weekly ? 1 : 0))),
            onUse: () => AppNavigator.openModule('rewards', targetId: champ.couponId),
          );

    // my library (D-1925): the newest books I own as spines, from /me/home's `library` block (no request of its own);
    // the head's link is the store (StuHome), the library page stays one tap away in the store and the account
    final books = storeOff() ? const <StoreShelfBook>[] : homeLibraryBooks(home.library);
    // an empty library still shows its (empty) shelf with the way to the store, as StuHome does; no store, no shelf
    // the courses I am enrolled in stand on the same shelf, one book each (from the same /me/home payload)
    final courseBooks = home.coursesProgress;
    // what I saved to "My library" without owning / attending it (home v2): after the owned ones, with a bookmark
    final saved = HomeSavedItem.listOf(home.librarySaved);
    final shelfBooks = [
      for (final b in books)
        StudentShelfBook(title: b.title, percent: _libraryPercent(home.library, b.id), onOpen: () => openStoreShelfBook(context, b)),
      if (!storeOff())
        for (final x in saved.where((x) => !x.isCourse))
          StudentShelfBook(
              title: x.title,
              saved: true,
              onOpen: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  settings: RouteSettings(name: '/store/${x.id}'), builder: (_) => StoreItemPage(itemId: x.id)))),
    ];
    final shelfCourses = [
      for (final x in courseBooks)
        StudentShelfBook(
            title: AppConfig.lang == 'ar' ? x.nameAr : x.nameEn,
            percent: x.progress.round().clamp(0, 100),
            course: true,
            subject: x.programKind == 'subject',
            onOpen: () => body.onOpenCourse?.call(x.courseId)),
      for (final x in saved.where((x) => x.isCourse))
        StudentShelfBook(
            title: x.title,
            course: true,
            saved: true,
            subject: x.programKind == 'subject',
            onOpen: () => body.onOpenCourse?.call(x.id)),
    ];
    void openSuggested() => Navigator.of(context)
        .push(MaterialPageRoute<void>(settings: const RouteSettings(name: '/recommendations'), builder: (_) => const RecommendationsPage()));
    final shelf = books.isEmpty && courseBooks.isEmpty && saved.isEmpty && (storeOff() || !_studentTabOn('store'))
        ? null
        : StudentShelfCard(
            key: const ValueKey('home.library'),
            large: true,
            books: shelfBooks,
            courses: shelfCourses,
            // the knob opens My courses behind the cabinet's two doors; with that tab off, the whole cabinet (both
            // groups on as many shelves as they take) behind the same doors
            onAll: _studentTabOn('my_courses')
                ? () {
                    playCabinetDoors(context);
                    body.onTab('my_courses');
                  }
                : () => Navigator.of(context).push(libraryCabinetRoute(
                    builder: (_) => LibraryCabinetPage(
                          courses: shelfCourses,
                          books: shelfBooks,
                          onAddCourse: openSuggested,
                        ))),
            onAdd: openSuggested,
            onGame: _studentTabOn('games') ? () => AppNavigator.openModule('games') : null,
            onStore: _studentTabOn('store')
                ? () => body.onTab('store')
                : () => Navigator.of(context).push(MaterialPageRoute<void>(
                    settings: const RouteSettings(name: '/store/library'), builder: (_) => const StoreLibraryPage())),
          );

    // the daily ayah / hadith, from /me/home's `reminder` block (no request of its own; "seen" once it was on screen)
    final daily = hubReminderOf(home, now);
    final reminder = daily == null
        ? null
        : HubReminderCard(
            reminder: daily,
            onSeen: hubReminderSeen,
            onRead: (a) => openQuranReader(context, QuranPlace.surah(a.surah, ayah: a.from)),
            onSettings: () => openQuranSettings(context),
          );

    final liveCard = live.isEmpty
        ? null
        : HelpTourTarget(pageId: 'home.student', id: 'live_card', child: StudentLiveNow(rooms: live, now: now, today: home.today));
    final banners = <Widget>[
      // live now: a room I'm invited to is on air → one tap into it (the only strong accent of the page)
      ?liveCard,
      if (home.onboarding.isNotEmpty && homeApplicationNeedsAction(home.onboarding))
        HomeApplicationCard(items: home.onboarding, onOpen: body.onOpenApplication),
      // what an organization asks me (D-1400): it waits for MY answer, so it sits with the banners
      if (asks.isNotEmpty) HomeAsksCard(items: asks, onOpen: body.onOpenAsk),
    ];
    // home v2: the roadmap is drawn only when it has real stations: a journey, else the road of the courses I
    // study. With neither there is no road (the owner, round 6)
    final Widget? road;
    if (j != null) {
      road = HomeRoadmapCard(
        key: const ValueKey('home.road'),
        journey: j,
        onTap: body.onOpenJourney,
        onContinue: body.onOpenCourse == null ? null : () => body.onOpenCourse!(j.next.id),
      );
    } else if (homeRoadShown() && home.coursesProgress.isNotEmpty) {
      // S3: never an empty or made-up road: none for one course without a next lesson
      final hr = homeRoadFor(home, null);
      if (hr == null) {
        road = null;
      } else {
        final sj = hr.journey;
        road = HomeRoadmapCard(
          key: const ValueKey('home.road'),
          journey: sj,
          badgeIds: hr.badgeIds,
          lesson: hr.lesson,
          onContinue: body.onOpenCourse == null ? null : () => body.onOpenCourse!(sj.next.id),
        );
      }
    } else {
      road = null;
    }
    final main = <Widget>[
      if (home.onboarding.isNotEmpty && !homeApplicationNeedsAction(home.onboarding))
        HomeApplicationCard(items: home.onboarding, onOpen: body.onOpenApplication),
    ];
    // StuHome: the gap between blocks is 18 (phone 14)
    final gap = wide ? StuHome.gapWide : StuHome.gapPhone;
    final Widget work = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // home v2 order: the day · the small sections · the roadmap · my library (teachers, explore and the subjects
      // follow in the feeds)
      for (final (i, w) in [?cont, ?courses, ?reminder, ?inbox, ?champion, ...main, ?road, ?shelf].indexed) ...[
        if (i > 0) SizedBox(height: gap),
        if (i < 2) HomeEntrance(index: i + 1, child: w) else w,
      ],
    ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: EdgeInsets.symmetric(horizontal: _homeInset(context)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final b in banners) ...[b, SizedBox(height: gap)],
          work,
          SizedBox(height: wide ? StuHome.bodyBottomWide : StuHome.bodyBottomPhone),
        ]),
      ),
      ?body.feeds,
    ]);
  }
}

/// The small reminders of "Needs your attention" (home v2), from the /me/home payload: "Complete your profile" (the
/// study prompt, D-793; its kill switch hides it) and "Plan your path" (no journey + the server's pick-interests
/// hint). They were full cards in the body. Pure but for the kill switches.
List<StudentNudge> studentNudgesOf(MeHome home, {VoidCallback? onStudy, VoidCallback? onInterests}) => [
      if (home.studyPrompt && onStudy != null && !AppConfig.disableList.contains(kStudyProfileFeatureKey))
        StudentNudge(id: 'study', icon: Icons.school_outlined, label: 'hv2_nudge_profile'.tr, onTap: onStudy),
      if (onInterests != null && homeJourney(home.journey) == null && homeJourneyInvite(home.journeyHint))
        StudentNudge(id: 'path', icon: Icons.route_outlined, label: 'hv2_nudge_path'.tr, onTap: onInterests),
    ];

/// A booking of the home: its package's page, with the payment (or the confirmation) started when that is the step.
Future<void> openHomeBooking(BuildContext context, HomeBooking b) => Navigator.of(context).push<void>(MaterialPageRoute(
    settings: RouteSettings(name: '/packages/${b.packageId}'),
    builder: (_) => deferredPackagePage(b.packageId,
        autoPay: b.step == HomeBookingStep.pay, autoJoin: b.step == HomeBookingStep.confirm)));

/// «حجوزاتي»: my open bookings, then my teachers.
Future<void> openMyBookings(BuildContext context) => Navigator.of(context)
    .push<void>(MaterialPageRoute(settings: const RouteSettings(name: '/me/teachers'), builder: (_) => deferredMyTeachersPage()));

/// The hero's two glass panels (v11 P5) from the /me/home payload: "Needs your attention" (the attention items; the
/// count is every waiting thing plus the organizations', each counted once) and "Today" (one row per event, a free
/// day is one line). [now] is UTC.
Widget studentHeroPanelsOf(
  MeHome home,
  DateTime now, {
  int orgWaiting = 0,
  ValueChanged<StudentTodo>? onOpenTodoItem,
  VoidCallback? onOpenTodo,
  VoidCallback? onOpenOrgs,
  List<StudentNudge> nudges = const [],
  ValueChanged<HomeBooking>? onBooking,
  VoidCallback? onBookings,
}) {
  final todo = home.attentionCount(AttentionTabs.home);

  return StudentHeroPanels(
    needs: HelpTourTarget(
      pageId: 'home.student',
      id: 'needs_you',
      child: StudentHeroNeeds(
        items: studentTodoRows(home),
        count: todo + orgWaiting,
        onOpen: onOpenTodoItem,
        onOpenAll: orgWaiting > 0 && todo == 0 ? onOpenOrgs : onOpenTodo,
        caughtUpLine: home.firstUpcoming == null ? null : homeFreeDaySummary('home_nothing_waiting'.tr, home.firstUpcoming),
        nudges: nudges,
        bookings: home.packageBookings,
        onBooking: onBooking,
        onBookings: onBookings,
      ),
    ),
  );
}

/// The desktop figures (D-631): my courses · today · average progress · courses finished — every figure from the
/// /me/home payload already on screen, coloured by meaning (emerald courses, sage schedule, peach learning, gold the
/// one achievement). The counts that wait for me (to do, unread) stay in "Needs you" / the inbox: each count once.
/// A 2×2 grid in the header's side column, beside the hero (HomeHeader.wideSide), so that column holds the figures
/// instead of an empty strip under the toolbar; an odd count lets the last figure span its row.
class StudentHomeStats extends StatelessWidget {
  const StudentHomeStats({super.key, required this.home, required this.onTab});
  final MeHome home;
  final ValueChanged<String> onTab;

  @override
  Widget build(BuildContext context) => HomeStatRow(children: studentHomeStatCards(home, onTab));
}

/// The student's four counts (D-1100): my courses · today · average progress · courses finished.
List<Widget> studentHomeStatCards(MeHome home, ValueChanged<String> onTab) {
    final cp = home.coursesProgress;
    final avg = ((studentAverageProgress(home) ?? 0) * 100).round();
    final done = cp.where((x) => x.progress >= 100).length;
    // a figure that opens a tab the super admin switched off stays out (the shell drops the same tabs)
    final courses = _studentTabOn('my_courses');
    return [
      if (courses)
        AppStatCard(
          icon: Icons.auto_stories_rounded,
          value: '${cp.length}',
          label: 'sv_my_courses'.tr,
          tone: AppBlockTone.emerald,
          onTap: () => onTab('my_courses'),
        ),
      if (_studentTabOn('my_schedule'))
        AppStatCard(
          icon: Icons.event_note_rounded,
          value: '${home.today.where((e) => !e.declined).length}',
          label: 'home_s_today_items'.tr,
          tone: AppBlockTone.sage,
          onTap: () => onTab('my_schedule'),
        ),
      if (_studentTabOn('analysis'))
        AppStatCard(
          icon: Icons.trending_up_rounded,
          value: '$avg%',
          label: 'home_s_avg_progress'.tr,
          tone: AppBlockTone.peach,
          onTap: () => onTab('analysis'),
        ),
      if (courses)
        AppStatCard(
          icon: Icons.emoji_events_rounded,
          value: '$done',
          label: 'sv_home_s_done_courses'.tr,
          tone: AppBlockTone.gold,
          onTap: () => onTab('my_courses'),
        ),
    ];
}

/// A shelf book's reading progress 0..100 from /me/home's `library` entry [id] (`percent` / `progress` / `read_percent`);
/// 0 when the payload carries none (today's server does not send it yet).
int _libraryPercent(List<Map<String, dynamic>> library, int id) {
  for (final m in library) {
    if (meHomeInt(m['id'], -1) != id) continue;
    for (final k in const ['percent', 'progress', 'read_percent']) {
      if (m[k] != null) return meHomeInt(m[k]).clamp(0, 100);
    }
  }
  return 0;
}

/// Whether the student dashboard shows the tab [label]: the shell removes `student_tab_<label>` (dashboard_screen).
bool _studentTabOn(String label) => !AppConfig.disableList.contains('student_tab_$label');


// ═════════════════════════════════════════════════════════════════════════════
//  Feeds (below the fold; each leaf fetches and listens on its own)
// ═════════════════════════════════════════════════════════════════════════════

class _Feeds extends StatelessWidget {
  const _Feeds();

  @override
  Widget build(BuildContext context) {
    final guest = GuestState.active;
    // home v2 order: teachers · explore other courses · ads · the organizations' items · subjects (always last)
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Consumer<HomeProvider>(builder: (context, provider, _) => _MarketingFeeds(provider: provider, guest: guest, part: _FeedPart.people)),
      // ── Featured (ads) — after personal content, never above the greeting
      HomeAdsSlider(padding: EdgeInsets.fromLTRB(_homeInset(context), AppSpace.md, _homeInset(context), 0)), // the sections' inset
      // ── the organizations' required items and blocking requests (sheets); the "Join your university" entry
      //    (OrgHomeEntry) moved to the More page (v11 P5)
      if (!guest) const ParentComponent(key: ValueKey('student_home.org'), child: HomeOrgMix(showJoin: false)),
      Consumer<HomeProvider>(builder: (context, provider, _) => _MarketingFeeds(provider: provider, guest: guest, part: _FeedPart.subjects)),
    ]);
  }
}

enum _FeedPart { people, subjects }

class _MarketingFeeds extends StatelessWidget {
  const _MarketingFeeds({required this.provider, required this.guest, required this.part});
  final HomeProvider provider;
  final bool guest;
  final _FeedPart part;

  @override
  Widget build(BuildContext context) {
    if (provider.isLoading && !provider.hasData) {
      if (part == _FeedPart.subjects) return const SizedBox.shrink();
      return Padding(
          padding: const EdgeInsets.only(top: AppSpace.sm), child: AppListSkeleton(items: 2, padding: EdgeInsets.symmetric(horizontal: _homeInset(context))));
    }
    final inset = _homeInset(context);
    if (part == _FeedPart.subjects) {
      final categories = context.watch<CategoriesProvider>().categories;
      // ── Subjects: round colour badges, the page's last section
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!guest && categories.isNotEmpty)
          ParentComponent(
            featureKey: 'student_home.category',
            child: Padding(
              padding: EdgeInsets.fromLTRB(inset, AppSpace.lg, inset, 0),
              child: HomeSubjectBadges(
                categories: categories,
                onOpen: (cat) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoriesScreen(selectedId: cat.id))),
                onAll: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CategoriesScreen())),
              ),
            ),
          ),
        // ── Books: the store's books to discover, under the subjects (from /me/home, no request of its own)
        if (!guest)
          ParentComponent(
            featureKey: 'student_tab_store',
            child: AnimatedBuilder(
              animation: MeHomeService.instance,
              builder: (context, _) {
                final books = [for (final j in MeHomeService.instance.home?.storeBooks ?? const <Map<String, dynamic>>[]) HomeBookItem.fromHome(j)]
                    .where((b) => b.id > 0 && b.title.isNotEmpty)
                    .toList();
                if (books.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: EdgeInsets.fromLTRB(inset, AppSpace.lg, inset, 0),
                  child: HomeBooksRow(
                    books: books,
                    kindLabel: storeKindLabel,
                    onOpen: (b) => Navigator.of(context).push(MaterialPageRoute<void>(
                        settings: RouteSettings(name: '/store/${b.id}'), builder: (_) => StoreItemPage(itemId: b.id))),
                    onMore: () => AppNavigator.requestedTab.value = 'store',
                  ),
                );
              },
            ),
          ),
        const SizedBox(height: AppSpace.xl),
      ]);
    }
    final ar = AppConfig.lang == 'ar';
    final other = guest ? const <CourseModel>[] : provider.otherCourses;
    // every feed uses the home's section title; an empty feed draws nothing (no empty box below the fold)
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // ── guests: the catalogue's enrolled list is empty, their own courses live in "My courses"
      if (guest && provider.myCourses.isNotEmpty) ...[
        const SizedBox(height: AppSpace.xl),
        ParentComponent(
          featureKey: 'student_home.courses',
          child: HomeSectionTitle(
            'sv_my_courses'.tr,
            actionLabel: 'show_more'.tr,
            onAction: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CoursesListScreen(homeCourses: provider.myCourses, forMyCourses: true))),
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        ParentComponent(
          featureKey: 'student_home.courses',
          child: HomeCourseList(
            courses: provider.myCourses,
            pageName: 'home-my-courses',
            // the home's full width: a narrower centred strip broke the dashboard's edges on a desktop
            maxWidth: kHomeWideMax,
            isTeacher: false,
            onTap: (CourseModel c) => openCourse(context, c, provider.api),
            hasMore: false,
          ),
        ),
      ],

      // ── Teachers who match my interests: small figure cards
      if (provider.instructors.isNotEmpty)
        ParentComponent(
          featureKey: 'student_home.best_teachers',
          child: Padding(
            padding: EdgeInsets.fromLTRB(inset, AppSpace.md, inset, 0),
            child: HomeTeachersStrip(
              // a guest told us no interests: the plain title
              title: guest ? 'hv2_teachers_all'.tr : null,
              teachers: provider.instructors,
              onOpen: (x) => openPersonProfile(context, x.teacher!),
              onMore: () => Navigator.of(context)
                  .push(MaterialPageRoute<void>(settings: const RouteSettings(name: '/teachers'), builder: (_) => const AllTeachersPage())),
            ),
          ),
        ),

      // ── Explore other courses: colour posters
      if (other.isNotEmpty)
        ParentComponent(
          featureKey: 'student_home.other_courses',
          child: Padding(
            padding: EdgeInsets.fromLTRB(inset, AppSpace.lg, inset, 0),
            child: HomeExploreGrid(
              courses: [
                for (final x in other)
                  HomeExploreItem(
                    name: ((ar ? x.titleAr : x.titleEn) ?? x.titleAr ?? x.titleEn ?? '').trim(),
                    teacher: x.teacher?.name ?? '',
                    lessons: x.sessionsCount,
                    price: x.showPriceHome && !AppConfig.disableList.contains('course.price_on_home') ? HomeCardPrice.ofCourse(x) : null,
                  ),
              ],
              onOpen: (i) => openCourse(context, other[i], provider.api),
              onAll: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CoursesListScreen(homeCourses: [], forMyCourses: false))),
            ),
          ),
        ),

      // ── Study subjects: the subject courses of my grade, then the next grade's (from /me/home, no request of its own)
      if (!guest)
        ParentComponent(
          featureKey: 'student_home.category',
          child: AnimatedBuilder(
            animation: MeHomeService.instance,
            builder: (context, _) {
              final levels = HomeLevels.fromHome(MeHomeService.instance.home?.gradeSubjects);
              if (levels == null) return const SizedBox.shrink();
              return Padding(
                padding: EdgeInsets.fromLTRB(inset, AppSpace.lg, inset, 0),
                child: HomeLevelSubjects(
                  levels: levels,
                  // the course's page, the one the explore cards open (by id: the card carries plain values)
                  onOpen: (level, subject) => AppNavigator.openCourse(subject.id),
                ),
              );
            },
          ),
        ),
    ]);
  }
}

/// The guest's subjects card, with the featured course beside it on a wide home (a phone stacks nothing: the card alone).
class _GuestSubjectsRow extends StatelessWidget {
  const _GuestSubjectsRow({required this.subjects, required this.featured, required this.onFeatured});
  final Widget subjects;
  final CourseModel? featured;
  final ValueChanged<CourseModel> onFeatured;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final f = featured;
        if (f == null || box.maxWidth < 900) return subjects;
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 5, child: subjects),
            const SizedBox(width: AppSpace.md),
            Expanded(flex: 4, child: ConstrainedBox(constraints: BoxConstraints(minHeight: AppDashSize.courseTile * 2), child: GuestFeatureCard(course: f, onOpen: () => onFeatured(f)))),
        ]);
      });
}

/// A guest's hero books: the first three subjects' names in the app language.
List<String> _guestSubjectNames(List<CategoryModel> cats) => [
      for (final x in cats.take(3)) AppConfig.lang == 'ar' ? (x.nameAr.isNotEmpty ? x.nameAr : x.nameEn) : (x.nameEn.isNotEmpty ? x.nameEn : x.nameAr),
    ];

/// The greeting's name: the first name of [full] (titles dropped), or [fallback] when there is none (D-750).
String _firstOr(String? full, String fallback) {
  final first = SplashState.firstName(full ?? '');
  return first.isEmpty ? fallback : first;
}
