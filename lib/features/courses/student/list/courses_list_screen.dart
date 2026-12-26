/// courses_list_screen.dart
/// Two lists behind one look:
///   • forMyCourses: the student's own enrolments (MyCoursesProvider, seeded with the home's list);
///   • otherwise the CATALOGUE — "Explore other courses" and the home's search box (H5): GET /api/v1/courses through
///     CoursesProvider, searched on the server; courses the student already follows are left out until they search.
library;

import 'dart:async';

import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/courses/course_list_card.dart'
    show CourseListSkeleton, CourseListToolbar, CourseSearchField;
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:flutter_education_app/features/courses/home_course_list.dart';
import 'package:flutter_education_app/features/courses/student/my_courses/my_courses_provider.dart';
import 'package:flutter_education_app/features/courses/student/list/courses_provider.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/app_config.dart' as Helpers;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/utils/widget/paged_progress.dart';
import 'package:flutter_education_app/features/home/student/models.dart';
import 'package:flutter_education_app/features/courses/roadmap/journey_page.dart' show JourneyPage;
import 'package:flutter_education_app/features/courses/roadmap/recommendations.dart' show showInterestsSheet;
import 'package:flutter_education_app/features/courses/roadmap/roadmap_api.dart'
    show RoadmapApi, kRoadmapJourneyKey, kRoadmapRecsKey, roadmapOff;
import 'package:flutter_education_app/features/courses/roadmap/roadmap_tab.dart' show roadmapAllowedHere;
import 'package:flutter_education_app/features/courses/student/list/explore_parts.dart';
import 'package:flutter_education_app/features/courses/student/list/stu_hero_search.dart';
import 'package:flutter_education_app/features/guest/guest_state.dart' show GuestState;
import 'package:flutter_education_app/features/courses/category/categories_provider.dart';
import 'package:flutter_education_app/features/courses/category/categories_screen.dart';
import 'package:flutter_education_app/features/courses/category/explore_sections.dart';
import 'package:flutter_education_app/features/courses/course_filters.dart';
import 'package:flutter_education_app/core/app_mode.dart' show AppModeController;
import 'package:flutter_education_app/features/profile/study_profile/study_profile_pages.dart' show StudyProfilePage;
import 'package:flutter_education_app/features/courses/category/subject_tiles.dart';

/// Explore: the catalogue with its filter and what fits this student.
void openExplore(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const CoursesListScreen(homeCourses: [], forMyCourses: false)));

class CoursesListScreen extends StatefulWidget {
  const CoursesListScreen({
    super.key,
    this.openSearch = false,
    required this.homeCourses,
    required this.forMyCourses,
    this.filters,
  });

  /// Explore opens on these filters instead of the remembered ones (the home's "my grade's subjects"); they are
  /// remembered only once the person changes them here.
  final CourseFilters? filters;

  final List<CourseModel> homeCourses;
  final bool forMyCourses;
  final bool openSearch;

  @override
  State<CoursesListScreen> createState() => _CoursesListScreenState();
}

class _CoursesListScreenState extends State<CoursesListScreen> {
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.forMyCourses) {
        context.read<MyCoursesProvider>().init(widget.homeCourses);
      } else {
        _startExplore();
      }
    });
  }

  // ── Explore (v11 P5): the course filter and what fits this student (GET /me/explore, D-2090) ──
  CourseFilters _filters = CourseFilters.empty;
  CourseFilterEdu? _edu;
  String _user = 'guest';
  ExploreData? _fit;

  Future<void> _startExplore() async {
    final p = context.read<CoursesProvider>();
    final u = await CourseFilterStore.user();
    final f = courseFiltersOff() ? CourseFilters.empty : (widget.filters ?? await CourseFilterStore.remembered(u.id));
    if (!mounted) return;
    setState(() {
      _user = u.id;
      _filters = f;
    });
    p.setFilters(f.toQuery());
    p.fetchCourses(search: _search);
    if (!courseFiltersOff()) _loadEdu();
    _loadFit();
    _loadInterests();
  }

  /// null: not known yet (the card shows); true: the student has picked interests.
  bool? _interestsSet;

  Future<void> _loadInterests() async {
    if (_user == 'guest' || GuestState.active || AppModeController.instance.isOrg || roadmapOff(kRoadmapRecsKey)) return;
    try {
      final p = await const RoadmapApi().prefs();
      if (mounted) setState(() => _interestsSet = p.interests.isNotEmpty);
    } catch (_) {
      // keep the card: better a prompt too many than none
    }
  }

  Future<CourseFilterEdu?> _loadEdu() async {
    final edu = await CourseFilterEdu.load(_filters.country);
    if (mounted && edu != null) setState(() => _edu = edu);
    return edu;
  }

  Future<void> _loadFit() async {
    if (_user == 'guest' || GuestState.active || AppModeController.instance.isOrg) return;
    final r = await ExploreApi().load();
    if (mounted) setState(() => _fit = r);
  }

  void _onFilters(CourseFilters f) {
    setState(() => _filters = f);
    CourseFilterStore.save(_user, f);
    context.read<CoursesProvider>()
      ..setFilters(f.toQuery())
      ..fetchCourses(search: _search);
  }

  void _openFilters() => CourseFilterBar(value: _filters, edu: _edu, loadEdu: _loadEdu, onChanged: _onFilters).openSheet(context);

  Future<void> _openStudyProfile() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StudyProfilePage()));
    if (mounted) _loadFit();
  }

  /// The picked filters as removable chips, then (nothing picked or searched) the recommended sections.
  List<Widget> _fitted() {
    if (!_filters.isEmpty && !courseFiltersOff()) {
      return [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, 0),
          child: CourseFilterChips(value: _filters, edu: _edu, onChanged: _onFilters),
        ),
      ];
    }
    final e = _fit;
    if (e == null || _query.isNotEmpty) return const [];
    return [
      if (!e.complete)
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, 0),
          child: ParentComponent(featureKey: 'profile.study', child: ExploreProfilePrompt(onOpen: _openStudyProfile)),
        ),
      if (e.sections.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.md),
          child: ExploreSectionsView(
            sections: e.sections,
            onCourse: (c) => Navigator.pushNamed(context, '/course-detail', arguments: c),
          ),
        ),
    ];
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onQuery(String q) {
    if (widget.forMyCourses) {
      context.read<MyCoursesProvider>().setQuery(q);
      return;
    }
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      setState(() => _query = q.trim());
      context.read<CoursesProvider>().fetchCourses(search: _query.isEmpty ? null : _query);
    });
  }

  String? get _search => _query.isEmpty ? null : _query;

  @override
  Widget build(BuildContext context) {
    final mine = widget.forMyCourses;
    final List<CourseModel> courses;
    final bool loading, error, hasMore, loadingMore;
    var loadFailed = false;
    Future<void> Function()? retry;
    final int loaded, total;
    final String? errorText;
    final Future<void> Function() refresh;
    final Future<void> Function() loadMore;
    if (mine) {
      final p = context.watch<MyCoursesProvider>();
      courses = p.filteredCourses;
      loading = p.isLoading && p.allCourses.isEmpty;
      error = p.hasError && p.allCourses.isEmpty;
      errorText = p.errorMessage;
      hasMore = p.hasMore;
      loadingMore = p.isLoadingMore;
      loaded = p.allCount;
      total = p.total;
      refresh = p.refresh;
      loadMore = p.loadMore;
      loadFailed = p.pageFailed;
      retry = () => p.loadMore(retry: true);
    } else {
      final p = context.watch<CoursesProvider>();
      // exploring = what the student does not follow yet; a search finds every match
      courses = _search == null ? p.explorHomecourses : p.courses;
      loading = p.isLoading && p.courses.isEmpty;
      error = p.hasError && p.courses.isEmpty;
      errorText = p.errorMessage;
      hasMore = p.hasMore;
      loadingMore = p.isLoadingMore;
      loaded = p.courses.length;
      total = p.total;
      loadFailed = p.pageFailed;
      // page 1's filter is kept by the provider for every next page (and for a mode switch's reload)
      refresh = () => p.fetchCourses(search: _search);
      loadMore = p.loadMore;
      retry = () => p.loadMore(retry: true);
    }
    final shownTotal = total > loaded ? total : loaded;
    return BasePage(
      key: const ValueKey('courses_list'),
      useWebCard: true,
      width: AppWidth.wide,
      enableFooterWidget: false,
      appBar: ScreenAppBar(onRefresh: refresh, 
        title: mine ? 'sv_my_courses'.tr : (widget.openSearch ? 'search'.tr : 's7d_explore_title'.tr),
      ),
      child: SafeArea(
        child: AppAreaScope(
          area: AppArea.learn,
          child: !mine
              // redesign (Stu1Discover?screen=explore): ONE scroll — the hero with the search pill, the subjects card
              // riding over it, the courses' heading, the cards, then "Don't know where to start?"
              ? _explore(
                  context,
                  courses: courses,
                  loading: loading,
                  error: error,
                  errorText: errorText,
                  hasMore: hasMore,
                  loadingMore: loadingMore,
                  loadFailed: loadFailed,
                  refresh: refresh,
                  loadMore: loadMore,
                  retry: retry,
                  count: loaded > 0 && (total > 0 || !hasMore) && shownTotal > 20
                      ? PagedCountCard(
                          loaded: loaded,
                          total: shownTotal,
                          loadingMore: loadingMore,
                          done: !hasMore,
                          icon: Icons.library_books_rounded,
                          margin: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.xs),
                        )
                      : null,
                )
              : Column(
          children: [
            ParentComponent(
              featureKey: 'courses_list.search',
              // the same well as My courses; a search box reads best at a form's width, even on a wide window
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: AppWidth.form.max),
                  child: CourseListToolbar(
                    search: CourseSearchField(
                      controller: _searchCtrl,
                      hint: 'search_course_by_name_description',
                      onChanged: _onQuery,
                    ),
                  ),
                ),
              ),
            ),
            if (loaded > 0 && (total > 0 || !hasMore) && shownTotal > 20)
              PagedCountCard(
                loaded: loaded,
                total: shownTotal,
                loadingMore: loadingMore,
                done: !hasMore,
                icon: Icons.library_books_rounded,
                margin: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.xs),
              ),
            Expanded(
              child: loading
                  ? const CourseListSkeleton()
                  : error
                  ? AppErrorState(message: errorText, onRetry: refresh)
                  : (courses.isEmpty && !hasMore)
                  ? AppEmpty(
                icon: Icons.menu_book_rounded,
                title: 'sv_no_courses_in_section'.tr,
              )
                  : ParentComponent(
                featureKey: 'courses_list.list',
                child: HomeCourseList(
                  hasMore: hasMore,
                  courses: courses,
                  loadingMore: loadingMore,
                  loadFailed: loadFailed,
                  onLoadMore: loadMore,
                  onRetry: retry,
                  onRefresh: refresh,
                  onTap: (CourseModel c) {
                    Navigator.pushNamed(context, '/course-detail',
                        arguments: c);
                  },
                  isTeacher: false,
                  maxWidth: AppWidth.wide.max,
                  pageName: 'my-courses-profile',
                ),
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  /// The Explore page: the head scrolls with the cards (HomeCourseList.leading); a loading / failed / empty list
  /// keeps the head and shows its state under it.
  Widget _explore(
    BuildContext context, {
    required List<CourseModel> courses,
    required bool loading,
    required bool error,
    required String? errorText,
    required bool hasMore,
    required bool loadingMore,
    required bool loadFailed,
    required Future<void> Function() refresh,
    required Future<void> Function() loadMore,
    required Future<void> Function()? retry,
    Widget? count,
  }) {
    final searching = _query.isNotEmpty;
    final head = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _exploreHead(context),
      ..._fitted(),
      if (!searching && !loading && !error && courses.isNotEmpty) _coursesHeading(context),
      ?count,
    ]);
    final cta = searching ? null : _journeyCta(context);
    if (loading || error || (courses.isEmpty && !hasMore)) {
      return AppRefresh(
        onRefresh: refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: AppSpace.lg),
          children: [
            head,
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
              child: loading
                  ? const AppListSkeleton(items: 3, padding: EdgeInsets.zero)
                  : AppCard(
                      child: error
                          ? AppErrorState(message: errorText, onRetry: refresh)
                          // a search / filter that found nothing says so and offers the way back; an empty
                          // catalogue is not "this section"
                          : searching
                              ? AppEmpty(
                                  key: const ValueKey('explore.empty.search'),
                                  icon: Icons.search_off_rounded,
                                  title: 'sv_course_list_not_found'.tr,
                                  actionLabel: 'course_list_clear_search'.tr,
                                  onAction: () {
                                    _searchCtrl.clear();
                                    _onQuery('');
                                  },
                                )
                              : AppEmpty(
                                  icon: Icons.menu_book_rounded,
                                  title: (_filters.isEmpty ? 'sv_course_list_empty' : 'sv_course_list_not_found').tr,
                                ),
                    ),
            ),
            if (!loading && cta != null) cta,
          ],
        ),
      );
    }
    return ParentComponent(
      featureKey: 'courses_list.list',
      child: HomeCourseList(
        hasMore: hasMore,
        courses: courses,
        loadingMore: loadingMore,
        loadFailed: loadFailed,
        onLoadMore: loadMore,
        onRetry: retry,
        onRefresh: refresh,
        leading: head,
        trailing: cta,
        onTap: (CourseModel c) {
          Navigator.pushNamed(context, '/course-detail', arguments: c);
        },
        isTeacher: false,
        maxWidth: AppWidth.wide.max,
        pageName: 'other-courses-profile',
      ),
    );
  }

  /// "New courses for you" with "All courses" (the catalogue page) on the end.
  Widget _coursesHeading(BuildContext context) {
    final ink = AppAreaScope.of(context).ink;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, 0),
      child: LayoutBuilder(builder: (context, box) => Row(children: [
        Expanded(
          child: Text('s7d_explore_courses'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
        ),
        const SizedBox(width: AppSpace.xs),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: box.maxWidth / 2),
          child: TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CategoriesScreen())),
            style: TextButton.styleFrom(minimumSize: const Size(AppTouch.min, AppTouch.min), foregroundColor: ink),
            child: Text('s7d_explore_all_courses'.tr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: ink)),
          ),
        ),
      ])),
    );
  }

  /// "Don't know where to start?" → the learning path (personal accounts, kill switch roadmap.journey).
  Widget? _journeyCta(BuildContext context) {
    if (roadmapOff(kRoadmapJourneyKey) || GuestState.active) return null;
    if (!roadmapAllowedHere(context)) return null;
    // interests already set: no "tell us your interests" card, only a quiet chip to change them
    if (_interestsSet == true) {
      if (roadmapOff(kRoadmapRecsKey)) return null;
      return Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.md),
        child: ExploreInterestsChip(onTap: () async {
          final saved = await showInterestsSheet(context);
          if (saved == true && mounted) _loadInterests();
        }),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.md),
      child: ExploreJourneyCta(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          settings: const RouteSettings(name: '/journey'),
          builder: (_) => const JourneyPage(),
        )),
      ),
    );
  }

  Widget _exploreHead(BuildContext context) {
    final categories = context.watch<CategoriesProvider>().categories;
    final hero = AppHero(
      kicker: 'sa_explore_kicker'.tr,
      title: widget.openSearch ? 'search'.tr : 'sa_explore_title'.tr,
      wipe: false, // the subject tiles are dealt in: the screen's one hero move
      bottom: ParentComponent(
        featureKey: 'courses_list.search',
        // a search box reads best at a form's width, at the hero's start
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: AppWidth.form.max),
            child: Row(children: [
              Expanded(child: StuHeroSearch(controller: _searchCtrl, hint: 'sa_explore_search_hint'.tr, onChanged: _onQuery)),
              ParentComponent(
                featureKey: kCourseFiltersKey,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: AppSpace.xs),
                  child: AppButton(
                    key: const ValueKey('explore.filters'),
                    label: _filters.activeCount == 0 ? 'sa_cat_filter'.tr : '${'sa_cat_filter'.tr} · ${_filters.activeCount}',
                    icon: Icons.tune_rounded,
                    variant: AppButtonVariant.secondary,
                    onPressed: _openFilters,
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
    if (categories.isEmpty || _query.isNotEmpty || !_filters.isEmpty) return hero;
    return AppHeroOverlap(
      hero: hero,
      body: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.sm),
        child: SubjectsCard(
          categories: categories,
          // a phone shows two rows, so what fits the student comes in view sooner
          max: MediaQuery.sizeOf(context).width < Breakpoints.mobile ? 4 : 8,
          onOpen: (cat) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoriesScreen(selectedId: cat.id))),
          onAll: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CategoriesScreen())),
        ),
      ),
    );
  }
}
