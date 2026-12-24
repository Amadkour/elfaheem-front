import 'package:flutter/foundation.dart';
import 'package:flutter_education_app/features/home/student/home_provider.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:provider/provider.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/utils/widget/paged_progress.dart';
import 'package:flutter_education_app/features/courses/course_list_card.dart';
import 'package:flutter_education_app/features/courses/home_course_list.dart';
import 'package:flutter_education_app/features/home/student/models.dart';
import 'package:flutter_education_app/features/courses/student/details/course_detail_screen.dart';
import 'package:flutter_education_app/features/courses/student/list/courses_list_screen.dart';
import 'package:flutter_education_app/features/courses/student/my_courses/my_courses_provider.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/features/org/org_member_pages.dart' show OrgCoursesScreen;
import 'package:flutter_education_app/features/courses/course_scope.dart';
import 'package:flutter_education_app/features/courses/course_scope_bar.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppEase;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/core/base_provider.dart' show ProviderState;
import 'package:flutter_education_app/core/entities/entity_models.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/design/master_detail/entity_detail_view.dart' show EntityPanelAction;
import 'package:flutter_education_app/design/master_detail/entity_list_page.dart';
import 'package:flutter_education_app/design/master_detail/entity_panel_controller.dart';
import 'package:flutter_education_app/design/master_detail/entity_viewer_actions.dart';
import 'package:flutter_education_app/design/master_detail/master_detail_scaffold.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart' show MyAuthProvider;
import 'package:flutter_education_app/features/home/student/record/student_record_pages.dart';
import 'package:flutter_education_app/core/home/me_home.dart' show MeHomeService;
import 'package:flutter_education_app/features/courses/student/my_courses/my_library_parts.dart';
import 'package:flutter_education_app/features/home/student/home_sections.dart' show StudentShelfBook, StudentShelfWall;
import 'package:flutter_education_app/features/home/student/library_saves.dart' show HomeSavedItem;
import 'package:flutter_education_app/design/app_infinite_scroll.dart';
import 'package:flutter_education_app/utils/widget/app_navigator.dart' show AppNavigator;

export 'package:flutter_education_app/features/courses/student/my_courses/my_library_parts.dart' show MyCoursesContinueCard;
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;

/// The student's "My courses": which side (scope chips, only when the courses live on several), then ONE calm
/// toolbar (search · All / In progress / Completed with their counts · Left), then the library: the home's
/// bookcase (StudentShelfWall, grand) with every course face-out, its progress at the foot, and the courses I
/// saved after them; "Add" over the case opens the courses recommended for me (my_library_parts.dart). The switch
/// beside it brings back the shared course cards (course_list_card.dart) for whoever wants the details in a list.
/// A course card opens the course itself, never the summary sheet / side panel first (the owner, D-1929).
void _openCoursePage(BuildContext context, CourseModel c) => Navigator.push(
    context,
    MaterialPageRoute(
        settings: RouteSettings(name: '/course-detail', arguments: c), builder: (_) => CourseDetailScreen(course: c)));

class MyCoursesScreen extends StatefulWidget {
  const MyCoursesScreen({super.key, required this.courses});
  final List<CourseModel> courses;
  @override
  State<MyCoursesScreen> createState() => _MyCoursesScreenState();
}

class _MyCoursesScreenState extends State<MyCoursesScreen> {
  final _search = TextEditingController();
  final _panel = EntityPanelController(rowKind: EntityKind.course);
  late final HomeProvider _home;
  List<CourseModel>? _synced;

  void _openPage(BuildContext context, CourseModel c) => _openCoursePage(context, c);

  List<EntityPanelAction> _actions(BuildContext context, EntityRef ref, EntitySummary? s) {
    final course = context.read<MyCoursesProvider>().allCourses.where((c) => '${c.id}' == '${ref.id}').firstOrNull;
    return entityViewerActions(context, ref, s,
        controller: _panel,
        openCourse: s?.kind == EntityKind.course && course != null ? () => _openPage(context, course) : null);
  }

  /// [widget.courses] is only a snapshot taken when the dashboard was built (usually still empty, and
  /// stale after any later refresh / enrolment). Follow the HomeProvider's CURRENT list instead and
  /// re-seed the provider whenever the home dashboard loads a new one.
  void _syncFromHome() {
    if (!mounted) return;
    final list = _home.myCourses;
    if (identical(list, _synced)) return; // same list as last time → nothing new
    // still empty (the home answered with no courses): page 1 was already requested for the first empty list
    if (list.isEmpty && _synced != null && _synced!.isEmpty) return;
    _synced = list;
    context.read<MyCoursesProvider>().init(list);
  }

  @override
  void dispose() {
    _home.removeListener(_syncFromHome);
    _panel.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _home = context.read<HomeProvider>();
    _home.addListener(_syncFromHome);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncFromHome());
  }

  @override
  Widget build(BuildContext context) {
    // a desktop window: the wide page, the grid takes as many columns as fit and the panel opens beside it
    return BasePage(
      key: const ValueKey('my_courses'),
      // a tab of the dashboard (Stu1Discover?screen=mycourses: "دوراتي", no back arrow); pushed, it keeps its back
      appBar: ScreenAppBar(onRefresh: context.read<MyCoursesProvider>().fetchMyEnrollments, title: 'sv_my_courses'.tr, showBack: !kIsWeb && Navigator.of(context).canPop()),
      useWebCard: true,
      width: AppWidth.wide,
      child: SafeArea(
        child: AppAreaScope(
          area: AppArea.learn,
          child: MasterDetailScaffold(
            controller: _panel,
            rootLabel: 'sv_courses'.tr,
            deepLinks: true,
            actions: (ref, s) => _actions(context, ref, s),
            list: MyCoursesBody(controller: _search, panel: _panel, onContinue: (c) => _openPage(context, c)),
          ),
        ),
      ),
    );
  }
}

/// The page under the app bar (also what the visual renders pump with a seeded provider).
class MyCoursesBody extends StatefulWidget {
  const MyCoursesBody({super.key, required this.controller, this.panel, this.onContinue});

  final TextEditingController controller;

  /// The screen's panel (a card opens it, Previous / Next walk the cards).
  final EntityPanelController? panel;

  /// The continue card's button: the course page.
  final ValueChanged<CourseModel>? onContinue;

  @override
  State<MyCoursesBody> createState() => _MyCoursesBodyState();
}

/// Redesign (Stu1Discover?screen=mycourses): the learn hero ("You have 4 courses going") and the course to pick up
/// lead the page; once the list scrolls the head shrinks to the hero's title row (D-2860: it never leaves, so the bar
/// above keeps the hero's colour), and the cards get the rest of the height.
class _MyCoursesBodyState extends State<MyCoursesBody> {
  bool _folded = false;

  /// The bookcase (else the list of cards); the page opens on the bookcase.
  bool _shelves = true;

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical || n.depth > 1) return false;
    final fold = n.metrics.pixels > AppSpace.xl;
    if (fold != _folded) setState(() => _folded = fold);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedSize(
          duration: AppMotion.of(context).base,
          curve: AppEase.out,
          alignment: Alignment.topCenter,
          child: MyCoursesHead(
            compact: _folded,
            onContinue: widget.onContinue,
            onBrowse: () => _browseCourses(context),
            // the card itself opens the course, like a card of the list (D-1929)
            onOpen: (c) => _openCoursePage(context, c),
          ),
        ),
        const _ScopeBar(),
        _Toolbar(controller: widget.controller),
        Expanded(
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: _CourseList(
              controller: widget.controller,
              panel: widget.panel,
              shelves: _shelves,
              onToggleView: () => setState(() => _shelves = !_shelves),
            ),
          ),
        ),
      ],
    );
  }
}

/// The head of My courses: the learn hero with how many courses are going, and the course to pick up (the most
/// advanced one not finished) on a card riding over the hero with ONE forward button. While loading, and with no
/// course, the hero alone with the page's name (a bone under it while loading); [compact] (the list scrolled) the
/// title row alone. The head is always a hero (D-2860).
class MyCoursesHead extends StatelessWidget {
  const MyCoursesHead({super.key, this.onContinue, this.onOpen, this.onBrowse, this.compact = false});

  /// The list has scrolled: the hero's title row only.
  final bool compact;

  final ValueChanged<CourseModel>? onContinue;
  final ValueChanged<CourseModel>? onOpen;

  /// "Browse new courses" (a wide hero's end).
  final VoidCallback? onBrowse;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<MyCoursesProvider>();
    if (p.allCourses.isEmpty) {
      final loading = p.isLoading || p.state == ProviderState.idle;
      return AppHero(
        key: const ValueKey('my_courses.head.bare'),
        title: 'sa_my_kicker'.tr,
        wipe: false,
        belowTitle: loading && !compact ? const _HeroBone() : null,
      );
    }
    final going = p.inProgressCount;
    // the course to pick up: the first one still going in the server's order (the one I touched last, as the home)
    final pick = p.allCourses.where((c) => c.progress < 100).firstOrNull;
    final title = going == 0
        ? 'sa_my_hero_none'.tr
        : countText(going,
            ar1: 's7r_my_going_1'.tr,
            ar2: 's7r_my_going_2'.tr,
            arFew: 's7r_my_going_few'.tr,
            arMany: 's7r_my_going_many'.tr,
            en1: 'You have 1 course going',
            en: 'You have {n} courses going');
    // a wide window: the figures under the title and "Browse new courses" at the end (Stu1Discover web)
    final today = MeHomeService.instance.home?.today.where((e) => !e.declined).length;
    final avg = p.allCourses.isEmpty
        ? 0
        : (p.allCourses.fold<int>(0, (s, c) => s + c.progress.clamp(0, 100)) / p.allCourses.length).round();
    if (compact) return AppHero(key: const ValueKey('my_courses.head.compact'), title: title, wipe: false);
    final hero = AppHero(
      kicker: 'sa_my_kicker'.tr,
      title: title,
      stats: [
        AppHeroStat(icon: Icons.menu_book_rounded, value: appNumber(going), label: 'sa_my_stat_going'.tr),
        AppHeroStat(icon: Icons.check_rounded, value: appNumber(p.completedCount), label: 'sa_my_stat_done'.tr),
        AppHeroStat(icon: Icons.bar_chart_rounded, value: appPercent(avg), label: 'sa_my_stat_avg'.tr),
        if (today != null) AppHeroStat(icon: Icons.sensors_rounded, value: appNumber(today), label: 'sa_stat_today'.tr),
      ],
      trailing: onBrowse == null
          ? null
          : Align(
              alignment: AlignmentDirectional.bottomEnd,
              child: AppButton.onHero(icon: Icons.search_rounded, label: 'sa_my_browse'.tr, onPressed: onBrowse),
            ),
    );
    if (pick == null) return hero;
    return AppHeroOverlap(
      hero: hero,
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
        child: MyCoursesContinueCard(
          course: pick,
          onContinue: onContinue == null ? null : () => onContinue!(pick),
          onTap: onOpen == null ? null : () => onOpen!(pick),
        ),
      ),
    );
  }
}

/// A loading line on the hero (the on-hero glass, so it reads on the gradient).
class _HeroBone extends StatelessWidget {
  const _HeroBone();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.xs),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: FractionallySizedBox(
            widthFactor: .5,
            child: Container(
              height: AppSpace.sm,
              decoration: BoxDecoration(color: context.colors.heroGlass, borderRadius: BorderRadius.circular(AppRadius.pill)),
            ),
          ),
        ),
      );
}

// ── Scope chips ───────────────────────────────────────────────────────────────

/// All · Personal · each organization, with counts — drawn only when the student's courses live on more than one
/// side (or Organization mode is open). A chip changes this list only, never the app mode; the list opens on the
/// mode's side (MyCoursesProvider.scope).
class _ScopeBar extends StatelessWidget {
  const _ScopeBar();

  @override
  Widget build(BuildContext context) {
    final p = context.watch<MyCoursesProvider>();
    return ListenableBuilder(
      listenable: AppModeController.instance,
      builder: (context, _) {
        final mode = p.modeScope;
        final modeOrg = mode.isOrg ? courseOrgFor(mode.orgId!, p.scopes, AppModeController.instance.current) : null;
        final chips = courseScopeChips(p.scopes, selected: p.scope, modeOrg: modeOrg);
        if (chips.length < 2) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: AppSpace.sm, bottom: AppSpace.xxs),
          child: CourseScopeChipBar(chips: chips, selected: p.scope, onSelect: p.selectScope),
        );
      },
    );
  }
}

// ── Toolbar: search + filter (the filter carries the counts the old stat cards showed) ──────────────────────

class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.controller});

  /// A phone shows the search once the list is longer than this (the design's phone has none for a few courses).
  static const int _searchFrom = 6;

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<MyCoursesProvider>();
    final counts = !courseFeatureOff('my_courses.stats');
    final hasSearch = !courseFeatureOff('my_courses.search');
    final hasFilter = !courseFeatureOff('my_courses.filters');
    if (!hasSearch && !hasFilter) return const SizedBox(height: AppSpace.xs);
    return CourseListToolbar(
      search: hasSearch && (MediaQuery.sizeOf(context).width >= Breakpoints.mobile || p.allCount > _searchFrom)
          ? CourseSearchField(controller: controller, hint: 'search_course_by_name_description', onChanged: p.setQuery)
          : null,
      filter: hasFilter
          ? CourseSegments<CourseStatus>(
              selected: p.activeFilter,
              onSelect: p.setFilter,
              segments: [
                CourseSegment(CourseStatus.all, 'filter_all'.tr, count: counts ? p.allCount : null),
                CourseSegment(
                  CourseStatus.inProgress,
                  'sa_my_tab_going'.tr,
                  count: counts ? p.inProgressCount : null,
                ),
                CourseSegment(CourseStatus.completed, 'sa_my_tab_done'.tr, count: counts ? p.completedCount : null),
                CourseSegment(CourseStatus.withdrawn, 'md_p7_left'.tr),
              ],
            )
          : null,
    );
  }
}

// ── Course list ───────────────────────────────────────────────────────────────

class _CourseList extends StatelessWidget {
  const _CourseList({required this.controller, required this.shelves, required this.onToggleView, this.panel});

  final TextEditingController controller;
  final EntityPanelController? panel;

  /// The bookcase, or the list of cards.
  final bool shelves;
  final VoidCallback onToggleView;

  EntityRef _refOf(CourseModel c) => EntityRef(EntityKind.course, int.tryParse('${c.id}') ?? 0, label: c.titleAr, labelEn: c.titleEn, imageUrl: c.imageUrl);

  @override
  Widget build(BuildContext context) {
    return Consumer<MyCoursesProvider>(builder: (context, provider, child) {
      final me = context.select<MyAuthProvider, int?>((a) => a.currentUser?.id);
      if (provider.activeFilter == CourseStatus.withdrawn && me != null && panel != null) {
        return EntityListBody<EnrollmentRow>(config: studentLeftCoursesList(me), panel: panel!);
      }
      if (provider.isLoading && provider.allCourses.isEmpty) {
        return const CourseListSkeleton();
      }
      final error = provider.hasError
          ? CourseListError(message: provider.errorMessage ?? 'failed_to_load'.tr, onRetry: provider.refresh)
          : null;
      if (error != null && provider.allCourses.isEmpty) {
        return Column(children: [error, const Spacer()]);
      }

      final courses = provider.filteredCourses;
      panel?.siblings = [for (final c in courses) _refOf(c)];
      // the list mixes the personal account and organizations → every card says where it lives
      final mixed = courses.map((c) => c.org?.id).toSet().length > 1;
      final scope = provider.scope;
      // Only show "empty" once the server has nothing more: with client-side search / filter an
      // empty result on page 1 must still be allowed to load page 2.
      final showEmpty = courses.isEmpty && !provider.hasMore;
      final total = provider.total > provider.allCount ? provider.total : provider.allCount;

      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ?error,
        if (provider.allCount > 0 && (provider.total > 0 || !provider.hasMore) && total > 20)
          PagedCountCard(
            loaded: provider.allCount,
            total: total,
            loadingMore: provider.isLoadingMore,
            done: !provider.hasMore,
            icon: Icons.library_books_rounded,
            margin: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.xs),
          ),
        Expanded(
          child: showEmpty
              ? _empty(context, provider, scope)
              : ParentComponent(
                  featureKey: 'my_courses.list',
                  child: ListenableBuilder(
                    listenable: MeHomeService.instance,
                    builder: (context, _) {
                      // what I saved to my library without attending it stands after my courses (from the home's
                      // payload, no request), unless a search, a filter or an organization narrowed the list
                      final plain = controller.text.trim().isEmpty && provider.activeFilter == CourseStatus.all;
                      final saved = !plain || scope.isOrg || provider.hasMore
                          ? const <HomeSavedItem>[]
                          : [
                              for (final x in HomeSavedItem.listOf(MeHomeService.instance.home?.librarySaved ?? const []))
                                if (x.isCourse && !provider.allCourses.any((c) => c.id == '${x.id}')) x,
                            ];
                      final recs = !scope.isOrg && libraryAddAllowed(context.read<MyAuthProvider>().currentUser?.role);
                      final head = Padding(
                        padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xs),
                        child: MyLibraryHead(
                          // a search or a filter: what it found; else every course of this side
                          count: plain ? total : courses.length,
                          saved: saved.length,
                          shelves: shelves,
                          onToggleView: onToggleView,
                          // an organization's side: its own catalogue; no recommendations: the catalogue
                          addLabel: scope.isOrg
                              ? 'sv_course_scope_browse_org'.tr
                              : (recs ? null : 'sv_course_list_browse'.tr),
                          onAdd: scope.isOrg
                              ? () => _browseOrg(context, scope.orgId!)
                              : (recs
                                  ? () => showLibraryAddSheet(context, onBrowse: () => _browseCourses(context))
                                  : () => _browseCourses(context)),
                        ),
                      );
                      if (shelves) {
                        return _Bookcase(
                          provider: provider,
                          head: head,
                          books: [
                            for (final c in courses)
                              myCourseBook(c,
                                  onOpen: () => _openCoursePage(context, c),
                                  orgName: mixed ? (AppConfig.lang == 'ar' ? c.org?.nameAr ?? c.org?.nameEn : c.org?.nameEn ?? c.org?.nameAr) : null),
                            for (final x in saved)
                              StudentShelfBook(
                                title: x.title,
                                course: true,
                                saved: true,
                                subject: x.programKind == 'subject',
                                onOpen: () => AppNavigator.openCourse(x.id),
                              ),
                          ],
                        );
                      }
                      return HomeCourseList(
                        hasMore: provider.hasMore,
                        courses: courses,
                        loadingMore: provider.isLoadingMore,
                        loadFailed: provider.pageFailed,
                        onLoadMore: provider.loadMore,
                        onRetry: () => provider.loadMore(retry: true),
                        onRefresh: provider.refresh,
                        onTap: (CourseModel c) => _openCoursePage(context, c),
                        isTeacher: false,
                        pageName: 'My-courses-profile-filtered',
                        maxWidth: AppWidth.wide.max,
                        leading: head,
                        badgeFor: mixed ? (c) => CourseOrgBadge(org: c.org) : null,
                        // Stu1Discover: "Add a new course" closes the list (the catalogue)
                        trailing: provider.hasMore || scope.isOrg ? null : _AddCourseCard(onTap: () => _browseCourses(context)),
                      );
                    },
                  ),
                ),
        ),
      ]);
    });
  }

  Widget _empty(BuildContext context, MyCoursesProvider provider, CourseScope scope) {
    // a search or a filter found nothing → offer to clear them
    if (controller.text.trim().isNotEmpty || provider.activeFilter != CourseStatus.all) {
      return CourseListEmpty(
        icon: Icons.search_off_rounded,
        message: 'sv_course_list_not_found'.tr,
        actionLabel: 'course_list_clear_search'.tr,
        onAction: () {
          controller.clear();
          provider.setQuery('');
          provider.setFilter(CourseStatus.all);
        },
      );
    }
    if (scope.isOrg) {
      return CourseListEmpty(
        icon: Icons.apartment_rounded,
        message: 'sv_course_scope_org_empty_student'.tr,
        actionLabel: 'sv_course_scope_browse_org'.tr,
        onAction: () => _browseOrg(context, scope.orgId!),
      );
    }
    return CourseListEmpty(
      icon: Icons.menu_book_rounded,
      message: 'sv_course_list_empty'.tr,
      actionLabel: 'sv_course_list_browse'.tr,
      onAction: () => _browseCourses(context),
    );
  }
}

/// The library: [head], then every book of [books] face-out in ONE case, in the list's own scroll (the next page
/// when the end is near, pull to refresh, the "all loaded" footer).
class _Bookcase extends StatefulWidget {
  const _Bookcase({required this.provider, required this.head, required this.books});

  final MyCoursesProvider provider;
  final Widget head;
  final List<StudentShelfBook> books;

  @override
  State<_Bookcase> createState() => _BookcaseState();
}

class _BookcaseState extends State<_Bookcase> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.provider;
    return AppInfiniteScroll(
      controller: _scroll,
      hasMore: p.hasMore,
      loading: p.isLoadingMore,
      failed: p.pageFailed,
      onLoadMore: p.loadMore,
      onRetry: () => p.loadMore(retry: true),
      child: AppRefresh(
        onRefresh: p.refresh,
        child: SingleChildScrollView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: AppWidth.wide.max),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              widget.head,
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                child: StudentShelfWall(key: const ValueKey('my_courses.library'), grand: true, books: widget.books),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.md),
                child: PagedListFooter(loadingMore: p.isLoadingMore, hasMore: p.hasMore),
              ),
            ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The catalogue (the empty state's "Browse", the hero's "Browse new courses", the "Add a new course" card).
void _browseCourses(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => CoursesListScreen(homeCourses: context.read<HomeProvider>().otherCourses, forMyCourses: false),
    ));

/// "Add a new course · Browse subjects and teachers": a dashed card at the end of the list.
class _AddCourseCard extends StatelessWidget {
  const _AddCourseCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final warm = context.colors.kit.warmTone;
    final radius = BorderRadius.circular(AppRadius.cardFor(MediaQuery.sizeOf(context).width));
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, 0),
      child: Semantics(
        button: true,
        child: Material(
          color: warm.tint,
          shape: RoundedRectangleBorder(borderRadius: radius),
          child: CustomPaint(
            foregroundPainter: _DashedRim(warm.color, radius.topLeft.x),
            child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: Row(children: [
                AppIconBox(icon: Icons.add_rounded, tone: warm, size: AppDashSize.ringSm),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text('sa_my_add'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
                    Text('sa_my_add_sub'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                  ]),
                ),
              ]),
            ),
          ),
          ),
        ),
      ),
    );
  }
}

/// The dashed rim of the "Add a new course" card (the design draws it dashed).
class _DashedRim extends CustomPainter {
  _DashedRim(this.color, this.radius);

  final Color color;
  final double radius;

  static const double _dash = 6, _gap = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(AppBorder.strong / 2);
    final path = Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppBorder.strong;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += _dash + _gap) {
        canvas.drawPath(m.extractPath(d, d + _dash), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRim old) => old.color != color || old.radius != radius;
}

/// The organization's own catalogue (its courses the student has not joined yet).
void _browseOrg(BuildContext context, int orgId) {
  final entry = AppModeController.instance.current?['organization'];
  final org = entry is Map && entry['id'] == orgId ? Map<String, dynamic>.from(entry) : <String, dynamic>{'id': orgId};
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => OrgCoursesScreen(org: org)));
}
