// lib/features/courses/category/categories_screen.dart
//
// Browse by subject (redesign Stu1Discover?screen=category, S-A2): the learn-area hero names the chosen subject
// ("قسم الرياضيات" · "دورات الرياضيات"); under it the delivery segment (الكل · عن بعد · حضوري) and "تصفية" (the
// course filter bar's sheet, D-1325), the subject chips, the count line and the course cards (CourseListCard through
// HomeCourseList). Every category keeps ONE glyph picked from its name (categoryIconFor), never a letter or an emoji.
//
//   phone   the hero card · segment + تصفية · chips (the search behind the first one) · "24 courses for your grade" ·
//           card rows
//   wide    the hero card with ONE card riding its edge (search · segment · تصفية) · the chips (wrapped) · the count ·
//           a grid of at most 3 tiles a row
//
// Everything scrolls together (the hero too), and the list always ends: more pages load as the end comes near
// (AppInfiniteScroll over CategoriesProvider.loadMore), "All loaded" once a paged list is done, nothing under a list
// that fit in one page, and a failed list is an error with Retry (v9: the old end drew a loader that never stopped).
library;

import 'package:flutter_education_app/design/app_area.dart' show AppArea, AppAreaScope;
import 'package:flutter_education_app/design/app_hero.dart' show AppHero, AppHeroOverlap;
import 'package:flutter_education_app/design/app_infinite_scroll.dart';
import 'package:flutter_education_app/features/courses/course_list_card.dart' show CourseCardSliver, CourseCardShape, CourseSegment, CourseSegments;
import 'package:flutter_education_app/features/courses/course_row.dart' show CourseCard;
import 'package:flutter_education_app/utils/widget/paged_progress.dart' show PagedListFooter;
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_blocks.dart';
import 'package:flutter_education_app/design/app_buttons.dart';
import 'package:flutter_education_app/design/app_inputs.dart' show appFieldDecoration, appFieldTextStyle;
import 'package:flutter_education_app/design/app_kit.dart' show AppCard, AppChip, AppSection, AppShimmer, AppSkeletonBox;
import 'package:flutter_education_app/design/app_refresh.dart';
import 'package:flutter_education_app/design/app_states.dart' show AppEmpty, AppErrorState;
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/app_network_image.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/features/home/student/models.dart';
import 'package:flutter_education_app/features/courses/category/categories_provider.dart';
import 'package:flutter_education_app/features/courses/course_filters.dart';
import 'package:flutter_education_app/features/courses/category/explore_sections.dart';
import 'package:flutter_education_app/features/profile/study_profile/study_profile_pages.dart' show StudyProfilePage;
import 'package:flutter_education_app/core/app_mode.dart' show AppModeController;
import 'package:flutter_education_app/features/profile/study_profile/study_profile_model.dart' show StudyProfileApi;

const double _kWideBreakpoint = 840;


class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key, this.selectedId, this.mode, this.filters});

  final String? selectedId;

  /// The guest search's filter ('any' / 'online' / 'center'); null for every other caller.
  final String? mode;

  /// The join flow's search filters (CONTRACT §4), sent with [mode].
  final Map<String, dynamic>? filters;

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    context.read<CategoriesProvider>().setExploreMode(widget.mode, filters: widget.filters);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CategoriesProvider>().fetchCategories();
    });
    // the filter bar's start (D-1325) first, so the first course call already carries it
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  // ── The course filter bar (D-1325) ─────────────────────────────────────────
  CourseFilters _filters = CourseFilters.empty;
  CourseFilterEdu? _edu;
  String _user = 'guest';

  // ── What fits this student (D-2090): GET /me/explore, signed in, personal space, no guest search ──
  ExploreData? _explore;
  bool _exploreLoading = false;

  bool get _exploreAllowed => _user != 'guest' && widget.mode == null && !AppModeController.instance.isOrg;

  Future<void> _loadExplore() async {
    if (!_exploreAllowed) return;
    setState(() => _exploreLoading = true);
    final r = await ExploreApi().load();
    if (!mounted) return;
    setState(() {
      _explore = r;
      _exploreLoading = false;
    });
  }

  /// The soft prompt's button: the study profile, then the sections again (the grade or interests may have changed).
  Future<void> _openStudyProfile() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StudyProfilePage()));
    if (mounted) _loadExplore();
  }

  /// The filters handed in (the join flow), else the ones the user picked (shared with the home, remembered per user);
  /// with none, Explore opens on its recommended sections (D-2090) over every course, the study profile giving only the
  /// country (asked once for a student who has nothing stored yet); then the course list, then the catalog.
  Future<void> _start() async {
    final u = await CourseFilterStore.user();
    var f = CourseFilters.fromQuery(widget.filters);
    // the bar switched off (courses.filters): only the join flow's start filters apply, nothing remembered (D-1326)
    if (f.isEmpty && !courseFiltersOff()) {
      final country = f.country;
      if (u.student && !await CourseFilterStore.known(u.id)) {
        try {
          await StudyProfileApi().load(); // stores the level as the start
        } catch (_) {}
      }
      f = await CourseFilterStore.remembered(u.id);
      if (f.country == null && country != null) f = CourseFilters.fromQuery({...f.toQuery(), 'country': country});
    }
    if (!mounted) return;
    setState(() {
      _user = u.id;
      _filters = f;
    });
    final p = context.read<CategoriesProvider>();
    p.setFilters(f.toQuery(), fetch: false);
    if (widget.selectedId != null) {
      p.selectCategory(widget.selectedId!, force: widget.mode != null);
    } else {
      p.clearSelection();
    }
    _loadEdu();
    _loadExplore();
  }

  Future<CourseFilterEdu?> _loadEdu() async {
    final edu = await CourseFilterEdu.load(_filters.country);
    if (mounted && edu != null) setState(() => _edu = edu);
    return edu;
  }

  /// "Show every level" on the empty list (D-1326).
  void showEveryLevel() => _onFilters(_filters.withLevel(null, null));

  void _onFilters(CourseFilters f) {
    setState(() => _filters = f);
    CourseFilterStore.save(_user, f);
    context.read<CategoriesProvider>().setFilters(f.toQuery());
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  /// "تصفية": the course filter bar's own sheet (D-1325).
  void _openFilters() => CourseFilterBar(value: _filters, edu: _edu, loadEdu: _loadEdu, onChanged: _onFilters).openSheet(context);

  @override
  Widget build(BuildContext context) {
    // the bar names the chosen subject (the hero says "قسم الرياضيات" · "دورات الرياضيات" under it)
    final p = context.watch<CategoriesProvider>();
    final cat = p.isSearching ? null : p.selectedCategory;
    return BasePage(
      useWebCard: true,
      width: AppWidth.wide,
      appBar: ScreenAppBar(onRefresh: p.refresh, title: cat == null ? 'categories'.tr : _nameOf(cat)),
      child: SafeArea(
        child: AppAreaScope(
          area: AppArea.learn,
          child: LayoutBuilder(
            builder: (context, constraints) => _CategoriesBody(
              wide: constraints.maxWidth >= _kWideBreakpoint,
              searchCtrl: _searchCtrl,
              filters: _filters,
              onFilters: _onFilters,
              openFilters: courseFiltersOff() ? null : _openFilters,
              edu: _edu,
              explore: _exploreAllowed ? _explore : null,
              exploreLoading: _exploreAllowed && _exploreLoading,
              onCompleteProfile: _openStudyProfile,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Category glyphs ───────────────────────────────────────────────────────────

/// The glyph of a category, from its name in either language: a subject it names gets its own symbol, anything
/// else one of a few learning glyphs, always the same one for the same category.
IconData categoryIconFor(CategoryModel category) {
  final name = '${category.nameEn} ${category.nameAr}'.toLowerCase();
  bool has(List<String> words) => words.any(name.contains);
  // most specific first: "رياضيات" (maths) before "رياضة" (sport)
  if (has(const ['math', 'algebra', 'رياضيات', 'جبر', 'حساب ', 'calcul'])) return Icons.calculate_rounded;
  // "computer science" is computing, not a lab science
  if (has(const ['program', 'comput', 'coding', 'software', 'tech', 'برمج', 'حاسب', 'حاسوب', 'تقنية'])) {
    return Icons.computer_rounded;
  }
  if (has(const ['physic', 'chemi', 'biolog', 'science', 'فيزياء', 'كيمياء', 'أحياء', 'احياء', 'علوم'])) {
    return Icons.science_rounded;
  }
  if (has(const ['quran', 'islam', 'relig', 'قرآن', 'قران', 'إسلام', 'اسلام', 'دين', 'تجويد', 'فقه'])) {
    return Icons.menu_book_rounded;
  }
  if (has(const ['arabic', 'english', 'french', 'german', 'language', 'لغة', 'عربي', 'إنجليزي', 'انجليزي', 'فرنس'])) {
    return Icons.translate_rounded;
  }
  if (has(const ['history', 'geograph', 'social', 'تاريخ', 'جغرافيا', 'دراسات'])) return Icons.public_rounded;
  if (has(const ['art', 'design', 'draw', 'فن', 'رسم', 'تصميم'])) return Icons.palette_rounded;
  if (has(const ['music', 'موسيق'])) return Icons.music_note_rounded;
  if (has(const ['photo', 'تصوير'])) return Icons.photo_camera_rounded;
  if (has(const ['business', 'account', 'market', 'econom', 'financ', 'محاسب', 'إدارة', 'ادارة', 'تسويق', 'اقتصاد'])) {
    return Icons.business_center_rounded;
  }
  if (has(const ['health', 'medic', 'nurs', 'طب', 'صحة', 'تمريض'])) return Icons.medical_services_rounded;
  if (has(const ['sport', 'fitness', 'رياضة', 'لياقة'])) return Icons.sports_soccer_rounded;
  const fallback = [Icons.auto_stories_rounded, Icons.school_rounded, Icons.lightbulb_rounded, Icons.interests_rounded];
  final h = category.id.codeUnits.fold<int>(7, (a, u) => (a * 31 + u) & 0x7fffffff);
  return fallback[h % fallback.length];
}

String _nameOf(CategoryModel c) => AppConfig.lang == 'ar'
    ? (c.nameAr.isNotEmpty ? c.nameAr : c.nameEn)
    : (c.nameEn.isNotEmpty ? c.nameEn : c.nameAr);

/// A category's mark: its picture, or its glyph on its block tone, in a
/// [size] square.
class _CategoryMark extends StatelessWidget {
  const _CategoryMark({required this.category, required this.size, required this.radius, this.heroTag});

  final CategoryModel category;
  final double size;
  final double radius;
  final String? heroTag;


  /// The glyph as a share of the mark.
  static const double _glyph = 0.46;

  @override
  Widget build(BuildContext context) {
    final b = AppBlockColors.of(context, AppBlockTone.forKey(category.id));
    final url = category.imageUrl;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox.square(
        dimension: size,
        child: url != null && url.isNotEmpty
            ? AppNetworkImage(
                url: url,
                width: size,
                height: size,
                fit: BoxFit.cover,
                enableFullscreen: false,
                heroTag: heroTag,
              )
            : ColoredBox(
                color: b.surface,
                child: Center(child: Icon(categoryIconFor(category), size: size * _glyph, color: b.ink)),
              ),
      ),
    );
  }
}

// ── Search field ─────────────────────────────────────────────────────────────

class _SearchField extends StatelessWidget {
  final TextEditingController controller;

  const _SearchField({required this.controller});

  @override
  Widget build(BuildContext context) {
    final provider = context.read<CategoriesProvider>();
    final isSearching = context.watch<CategoriesProvider>().isSearching;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppTouch.min),
      child: TextField(
        controller: controller,
        textDirection: pageDirection,
        onChanged: provider.onSearchChanged,
        textInputAction: TextInputAction.search,
        style: appFieldTextStyle(context),
        decoration: appFieldDecoration(
          context,
          hint: 'sa_cat_search_hint'.tr,
          icon: Icons.search_rounded,
          suffix: isSearching
              ? IconButton(
                  tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
                  icon: const Icon(Icons.close_rounded, size: AppIconSize.md),
                  onPressed: () {
                    controller.clear();
                    provider.clearSearch();
                  },
                )
              : null,
        ),
      ),
    );
  }
}

// ── The body (redesign Stu1Discover?screen=category, S-A2) ──────────────────────────────────────────
//
//   phone   الكل · عن بعد · حضوري and "تصفية" · the subject chips (search behind the first one) · "24 courses for
//           your grade, best first" · the course cards
//   wide    ONE card: search · the segment · "تصفية"; then the chips, the count line and a grid of cards

class _CategoriesBody extends StatefulWidget {
  const _CategoriesBody({
    required this.wide,
    required this.searchCtrl,
    required this.filters,
    required this.onFilters,
    required this.openFilters,
    this.edu,
    this.explore,
    this.exploreLoading = false,
    this.onCompleteProfile,
  });

  final bool wide;
  final TextEditingController searchCtrl;
  final CourseFilters filters;
  final ValueChanged<CourseFilters> onFilters;

  /// The filter sheet (CourseFilterBar's), or null while the bar is switched off.
  final VoidCallback? openFilters;

  /// The catalog naming the active filter chips.
  final CourseFilterEdu? edu;

  /// GET /me/explore's sections (null: not asked — a guest, the organization's space — or failed).
  final ExploreData? explore;
  final bool exploreLoading;
  final VoidCallback? onCompleteProfile;

  @override
  State<_CategoriesBody> createState() => _CategoriesBodyState();
}

class _CategoriesBodyState extends State<_CategoriesBody> {
  final ScrollController _scroll = ScrollController();

  /// The recommended sections (a skeleton while they load), the soft study-profile prompt when the grade or the
  /// interests are not known yet.
  Widget _recommended(double side) {
    final e = widget.explore;
    if (e == null) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: side),
        child: const AppShimmer(child: AppSkeletonBox(height: AppDashSize.courseTile, radius: AppRadius.card)),
      );
    }
    void open(CourseModel c) => Navigator.pushNamed(context, '/course-detail', arguments: c);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (!e.complete && widget.onCompleteProfile != null)
        Padding(
          padding: EdgeInsets.fromLTRB(side, 0, side, e.sections.isEmpty ? 0 : AppSpace.lg),
          child: ParentComponent(featureKey: 'profile.study', child: ExploreProfilePrompt(onOpen: widget.onCompleteProfile!)),
        ),
      if (e.sections.isNotEmpty) ExploreSectionsView(sections: e.sections, side: side, onCourse: open),
    ]);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Widget _filterButton() {
    final n = widget.filters.activeCount;
    return AppButton(
      key: const ValueKey('categories.filters'),
      label: n == 0 ? 'sa_cat_filter'.tr : '${'sa_cat_filter'.tr} · $n',
      icon: Icons.tune_rounded,
      variant: n == 0 ? AppButtonVariant.secondary : AppButtonVariant.tonal,
      onPressed: widget.openFilters,
    );
  }

  /// ONE row: the search and "تصفية" (the course filter bar's sheet, D-1325: level, subject, delivery, area); the
  /// picked filters as removable chips under it. A card on a wide page (riding the hero's edge), plain on a phone.
  /// The hero's lower row (a phone): الكل · عن بعد · حضوري and "تصفية" with its count.
  Widget _heroControls() {
    String? d = widget.filters.delivery;
    return Row(children: [
      Expanded(
        child: CourseSegments<String>(
          selected: d ?? '',
          onSelect: (v) => widget.onFilters(widget.filters.withDelivery(v.isEmpty ? null : v)),
          segments: [
            CourseSegment('', 'sa_cat_all'.tr),
            CourseSegment('online', 'sa_guest_chip_online'.tr),
            CourseSegment('in_person', 'sa_guest_chip_person'.tr),
          ],
        ),
      ),
      const SizedBox(width: AppSpace.sm),
      _filterButton(),
    ]);
  }

  Widget _controls({bool searchOnly = false}) {
    final row = Row(children: [
      Expanded(
        child: ParentComponent(featureKey: 'categories.search', child: _SearchField(controller: widget.searchCtrl)),
      ),
      if (!searchOnly) ParentComponent(
        featureKey: kCourseFiltersKey,
        child: Padding(padding: const EdgeInsetsDirectional.only(start: AppSpace.sm), child: _filterButton()),
      ),
    ]);
    final chips = courseFiltersOff() || widget.filters.isEmpty
        ? null
        : CourseFilterChips(value: widget.filters, edu: widget.edu, onChanged: widget.onFilters);
    final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      row,
      if (chips != null) ...[const SizedBox(height: AppSpace.xs), chips],
    ]);
    if (!widget.wide) return body;
    return AppCard(padding: const EdgeInsets.all(AppSpace.sm), child: body);
  }

  /// The page head: a rounded hero card (no drifting shapes or carved edge, which a card inside the page clipped),
  /// the chosen subject's mark, its name; on a wide page the controls card rides its lower edge.
  Widget _head(CategoriesProvider p) {
    final cat = p.isSearching ? null : p.selectedCategory;
    // full bleed like Explore (Stu1Discover): the hero runs edge to edge and the controls card rides its lower edge
    // a phone (Stu1Discover): the delivery segment and the filter button ride the hero's lower edge
    final onHero = !widget.wide && !courseFiltersOff();
    final hero = AppHero(
        wipe: false,
        bottom: onHero ? _heroControls() : null,
        overlap: widget.wide,
        kicker: cat == null ? 'sa_cat_kicker'.tr : 'sa_cat_kicker_of'.tr.replaceAll('{name}', _nameOf(cat)),
        title: cat == null ? 'sa_cat_title_all'.tr : 'sa_cat_title_of'.tr.replaceAll('{name}', _nameOf(cat)),
        subtitle: cat == null ? 'sa_cat_sub_all'.tr : null,
        icon: Icons.category_rounded,
        leading: cat == null || !widget.wide
            ? null
            : _CategoryMark(category: cat, size: AppHero.leadingSize(widget.wide), radius: AppRadius.tile),
    );
    if (!widget.wide) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        hero,
        const SizedBox(height: AppSpace.md),
        // the search stays (the design has none): its own row under the hero, with the picked filters
        Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.md), child: _controls(searchOnly: onHero)),
      ]);
    }
    return AppHeroOverlap(
      hero: hero,
      body: Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg), child: _controls()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CategoriesProvider>();
    final side = widget.wide ? AppSpace.lg : AppSpace.md;
    // no filter, no subject, no search: what fits this student first (D-2090), the whole catalogue under it
    final recommend = widget.filters.isEmpty &&
        provider.selectedCategoryId == null &&
        !provider.isSearching &&
        (widget.exploreLoading || widget.explore != null);
    final list = AppRefresh(
      onRefresh: provider.refresh,
      child: CustomScrollView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.zero,
            sliver: SliverToBoxAdapter(child: _head(provider)),
          ),
          SliverPadding(
            padding: const EdgeInsets.only(top: AppSpace.sm),
            sliver: SliverToBoxAdapter(
              child: ParentComponent(
                featureKey: 'categories.side_list',
                // a phone has no subject strip (the design has none): the subject lives in the filter sheet
                child: widget.wide ? _CategoryChipsRow(side: side, wrap: true) : const SizedBox.shrink(),
              ),
            ),
          ),
          if (recommend) ...[
            SliverPadding(
              padding: const EdgeInsets.only(top: AppSpace.lg),
              sliver: SliverToBoxAdapter(child: _recommended(side)),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(side, AppSpace.sectionHead.top, side, 0),
              sliver: SliverToBoxAdapter(
                child: AppSection(
                  key: const ValueKey('explore.all'),
                  title: 'p5x_all_courses'.tr,
                  subtitle: 'p5x_all_courses_sub'.tr,
                  spaceAbove: false,
                  child: const SizedBox.shrink(),
                ),
              ),
            ),
          ],
          SliverPadding(
            padding: EdgeInsets.fromLTRB(side, AppSpace.md, side, AppSpace.sm),
            sliver: SliverToBoxAdapter(
              child: ParentComponent(
                featureKey: 'categories.section_header',
                child: _CountLine(provider: provider, filters: widget.filters),
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: side),
            sliver: _CoursesSliver(crossAxisCount: widget.wide ? 3 : 1),
          ),
          SliverToBoxAdapter(child: _ListEnd(provider: provider)),
          const SliverToBoxAdapter(child: SizedBox(height: AppSpace.lg)),
        ],
      ),
    );
    return AppInfiniteScroll(
      controller: _scroll,
      hasMore: provider.hasMore,
      loading: provider.isLoadingCourse || provider.loadingMore,
      failed: provider.loadMoreFailed,
      onLoadMore: provider.loadMore,
      child: list,
    );
  }
}

/// "24 courses for your grade, best first" (the count in bold), or "Search results".
class _CountLine extends StatelessWidget {
  const _CountLine({required this.provider, required this.filters});

  final CategoriesProvider provider;
  final CourseFilters filters;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = provider.isLoadingCourse ? null : provider.total;
    // nothing to count yet (loading), or nothing listed (the empty / error state says it): no orphan "best first"
    if (provider.filteredCourses.isEmpty || provider.isLoadingCourse) return const SizedBox.shrink();
    final rest = provider.isSearching
        ? 'sa_cat_results'.tr
        : (filters.hasLevel ? 'sa_cat_best_grade'.tr : 'sa_cat_best'.tr);
    return Semantics(
      liveRegion: true,
      child: Text.rich(
        TextSpan(children: [
          // "24 courses for your grade, …" · "24 courses, best match first"
          if (n != null)
            TextSpan(text: '${courseCountText(n)}${provider.isSearching || filters.hasLevel ? ' ' : (AppConfig.lang == 'ar' ? '، ' : ', ')}', style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
          TextSpan(text: rest),
        ]),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: AppType.meta(context),
      ),
    );
  }
}

// ── The subject chips (both layouts) ─────────────────────────────────────────────────────────────────

class _CategoryChipsRow extends StatelessWidget {
  const _CategoryChipsRow({required this.side, this.wrap = false});

  final double side;

  /// Wide: every subject in view, wrapped; a phone scrolls one row.
  final bool wrap;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CategoriesProvider>();
    final categories = provider.filteredCategories;
    if (provider.isLoadingCategory && categories.isEmpty) {
      return SizedBox(
        height: AppTouch.min,
        child: AppShimmer(
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.symmetric(horizontal: side),
            itemCount: 5,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpace.xs),
            itemBuilder: (_, _) => const Center(
              child: AppSkeletonBox(width: AppTouch.primary * 1.6, height: AppChip.height, radius: AppRadius.pill),
            ),
          ),
        ),
      );
    }
    final none = provider.selectedCategoryId == null && !provider.isSearching;
    final items = <Widget>[
      AppChip(
        key: const ValueKey('categories.all'),
        label: 'sa_cat_all'.tr,
        selected: none,
        onTap: () async => await provider.clearSelection(),
      ),
      for (final cat in categories)
        AppChip(
          key: ValueKey('categories.chip.${cat.id}'),
          label: _nameOf(cat),
          leading: _CategoryMark(category: cat, size: AppChip.avatar, radius: AppRadius.pill),
          selected: provider.selectedCategoryId == cat.id,
          onTap: () => provider.selectCategory(cat.id),
        ),
    ];
    // wide: every subject in view, wrapped at the start; a phone scrolls one row
    if (wrap) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: side),
        child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: items),
      );
    }
    return SizedBox(
      height: AppTouch.min,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: side),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpace.xs),
        itemBuilder: (_, i) => Center(child: items[i]),
      ),
    );
  }
}

// ── Category tile (the mobile row here and on the student's home) ─────────────────────────────────────────

/// A category as a square tile on its block tone with its glyph (or its picture), the name under it. A chosen one
/// is ringed in the primary. Its height is [extentOf]; the student home's category row reserves the same.
class CategoryAvatar extends StatelessWidget {
  final CategoryModel categoryModel;

  /// The tile's place in its row (kept for callers; the tone comes from the category itself).
  final int index;
  final bool isSelected;

  const CategoryAvatar(
    this.isSelected, {
    super.key,
    required this.categoryModel,
    required this.index,
  });

  /// The ONE letter drawn without a picture, from the name in the app's language (N7 / L7): the first letter of the
  /// first word, after the Arabic article "ال" (every "ال…" name drew the same alef, read as a Latin "I"). Two
  /// letters read as broken glyphs in Arabic ("لع", "حآ"), so a Latin name gets one letter too.
  static String initialsOf(String name) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return '?';
    final w = words.first;
    final stem = w.startsWith('ال') && w.characters.length > 3 ? w.substring(2) : w;
    return stem.characters.first.toUpperCase();
  }

  /// The tile's side: a sixth of the screen, at most 100.
  static double sizeOf(BuildContext context) => min(context.width / 6, 100);

  /// The name's size: a seventh of the tile, at least 11 (the home's row is sized from this).
  static double _labelSize(double size) => max(11, size / 7);

  static const double _labelHeight = 1.15;

  /// A tile's corner: the block radius on a large tile, the card radius on a small one.
  static double radiusFor(double size) => size >= 72 ? AppRadius.block : AppRadius.card;

  /// The whole tile's height (square, gap, two lines of name) at the current text scale.
  static double extentOf(BuildContext context) {
    final size = sizeOf(context);
    return size +
        AppSpace.xs +
        2 * _labelHeight * _labelSize(size) * MediaQuery.textScalerOf(context).scale(1) +
        AppSpace.xxs;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = _nameOf(categoryModel);
    final size = sizeOf(context);
    final radius = radiusFor(size);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        AnimatedContainer(
          duration: AppMotion.of(context).fast,
          curve: AppMotion.curve,
          width: size,
          height: size,
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: isSelected ? c.primaryFill : Colors.transparent,
              width: AppBorder.focus,
            ),
          ),
          child: _CategoryMark(
            category: categoryModel,
            size: size,
            radius: radius,
            heroTag: 'category_avatar_${categoryModel.id}',
          ),
        ),
        const SizedBox(height: AppSpace.xxs),
        SizedBox(
          // a little wider than the tile, so a long single word ("Mathematics") is not split
          width: size + AppSpace.sm,
          child: Text(
            name,
            style: AppType.label(context).copyWith(
              color: isSelected ? c.textDark : c.textMedium,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              height: _labelHeight,
              fontSize: _labelSize(size),
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

// ── Courses (shared by both layouts) ──────────────────────────────────────────────

class _CoursesSliver extends StatelessWidget {
  final int crossAxisCount;

  const _CoursesSliver({required this.crossAxisCount});

  /// A skeleton tile's shape: a 16:9 cover over three lines.
  static const double _skeletonAspect = 0.9;

  /// A phone row's skeleton: a card row, not a tile.
  static const double _rowAspect = 2.8;

  /// The most tiles a row: big covers read better than four small ones on this page (and six courses fill two rows).
  static const int _maxColumns = 3;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CategoriesProvider>();
    final courses = provider.filteredCourses;
    final loading = provider.isLoadingCourse;

    if (loading && courses.isEmpty) {
      return SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          mainAxisSpacing: AppSpace.md,
          crossAxisSpacing: AppSpace.md,
          childAspectRatio: crossAxisCount == 1 ? _rowAspect : _skeletonAspect,
        ),
        delegate: SliverChildBuilderDelegate(
          (_, _) => const AppShimmer(child: AppSkeletonBox(radius: AppRadius.card)),
          childCount: crossAxisCount * 2,
        ),
      );
    }

    // the list failed: say so, with Retry (never an empty state that hides the failure)
    if (courses.isEmpty && provider.coursesFailed) {
      return SliverToBoxAdapter(
        child: AppErrorState(key: const ValueKey('categories.retry'), onRetry: provider.retryCourses),
      );
    }

    // a level picked and nothing for it: say so, and offer every level (D-1326)
    final screen = context.findAncestorStateOfType<_CategoriesScreenState>();
    if (courses.isEmpty && screen != null && screen._filters.hasLevel && !provider.isSearching) {
      return SliverToBoxAdapter(
        child: CourseFilterEmpty(filters: screen._filters, onChanged: (_) => screen.showEveryLevel()),
      );
    }
    if (courses.isEmpty) {
      final hasFilter = provider.selectedCategoryId != null || provider.isSearching || (screen?._filters.isEmpty == false);
      return SliverToBoxAdapter(
        child: AppEmpty(
          icon: hasFilter ? Icons.search_off_rounded : Icons.category_rounded,
          title: hasFilter ? 'sa_cat_none_match'.tr : 'sa_cat_none_yet'.tr,
          message: hasFilter ? 'sa_cat_none_match_hint'.tr : null,
          actionLabel: provider.isSearching || provider.selectedCategoryId != null ? 'sa_cat_all'.tr : null,
          actionIcon: Icons.apps_rounded,
          onAction: () {
            if (provider.isSearching) {
              screen?._searchCtrl.clear();
              provider.clearSearch();
            } else {
              provider.clearSelection();
            }
          },
        ),
      );
    }

    final models = courses.map((e) => e.toCourseModel).cast<CourseModel>().toList();
    return SliverLayoutBuilder(
      builder: (context, box) {
        return CourseCardSliver(
          width: box.crossAxisExtent,
          count: models.length,
          maxColumns: _maxColumns,
          itemBuilder: (context, i, CourseCardShape shape) => ParentComponent(
            featureKey: 'categories.courses',
            child: CourseCard(
              key: ValueKey('course-${models[i].id}'),
              course: models[i],
              pageName: 'category-my-courses',
              isTeacher: false,
              fullScreen: true,
              shape: shape,
              onTap: (CourseModel c) => Navigator.pushNamed(context, '/course-detail', arguments: c),
            ),
          ),
        );
      },
    );
  }
}

/// Under the last card: the next page loading, a failed next page with Retry, or "All loaded" once a paged list is
/// done. A list that fit in one page ends with nothing.
class _ListEnd extends StatelessWidget {
  const _ListEnd({required this.provider});

  final CategoriesProvider provider;

  @override
  Widget build(BuildContext context) {
    if (provider.filteredCourses.isEmpty || provider.isLoadingCourse) return const SizedBox.shrink();
    if (provider.loadMoreFailed) {
      return Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: AppErrorState(compact: true, onRetry: provider.loadMore),
      );
    }
    final paged = provider.filteredCourses.length > CategoriesProvider.pageSize;
    if (!provider.loadingMore && !paged) return const SizedBox.shrink();
    return PagedListFooter(loadingMore: provider.loadingMore, hasMore: provider.hasMore);
  }
}

