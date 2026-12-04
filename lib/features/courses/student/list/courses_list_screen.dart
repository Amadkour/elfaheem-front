/// courses_list_screen.dart
/// Two lists behind one look:
///   • forMyCourses: the student's own enrolments (MyCoursesProvider, seeded with the home's list);
///   • otherwise the CATALOGUE — "Explore other courses" and the home's search box (H5): GET /api/v1/courses through
///     CoursesProvider, searched on the server; courses the student already follows are left out until they search.
library;

import 'dart:async';

import 'package:flutter_education_app/design/app_kit.dart';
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
import 'package:flutter_education_app/features/courses/roadmap/roadmap_api.dart'
    show kRoadmapJourneyKey, roadmapOff;
import 'package:flutter_education_app/features/courses/roadmap/roadmap_tab.dart' show roadmapAllowedHere;
import 'package:flutter_education_app/features/courses/student/list/explore_parts.dart';
import 'package:flutter_education_app/features/courses/student/list/stu_hero_search.dart';
import 'package:flutter_education_app/features/guest/guest_state.dart' show GuestState;
import 'package:flutter_education_app/features/courses/category/categories_provider.dart';
import 'package:flutter_education_app/features/courses/category/categories_screen.dart';
import 'package:flutter_education_app/features/courses/category/subject_tiles.dart';

class CoursesListScreen extends StatefulWidget {
  const CoursesListScreen({
    super.key,
    this.openSearch = false,
    required this.homeCourses,
    required this.forMyCourses,
  });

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
        context.read<CoursesProvider>().fetchCourses();
      }
    });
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
      appBar: ScreenAppBar(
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
                          : AppEmpty(icon: Icons.menu_book_rounded, title: 'sv_no_courses_in_section'.tr),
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
            child: StuHeroSearch(controller: _searchCtrl, hint: 'sa_explore_search_hint'.tr, onChanged: _onQuery),
          ),
        ),
      ),
    );
    if (categories.isEmpty || _query.isNotEmpty) return hero;
    return AppHeroOverlap(
      hero: hero,
      body: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.sm),
        child: SubjectsCard(
          categories: categories,
          onOpen: (cat) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoriesScreen(selectedId: cat.id))),
          onAll: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CategoriesScreen())),
        ),
      ),
    );
  }
}
