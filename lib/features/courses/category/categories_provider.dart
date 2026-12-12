/// ─────────────────────────────────────────────────────────────────────────────
/// categories_provider.dart
/// Manages state for [CategoriesScreen].
///
/// API endpoints:
///   GET /api/v1/categories                          — flat root-level categories
///   GET /api/v1/courses?category_id=...              — courses for a category
///   GET /api/v1/courses?search=...&category_id=...   — search courses
///                                                       (optionally scoped to a category)
///
/// FLAT ONLY — no nested/child categories.
/// ─────────────────────────────────────────────────────────────────────────────
library;

import 'dart:async';

import 'package:flutter_education_app/config/app_config.dart';

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/base_provider.dart';
import 'package:flutter_education_app/features/courses/course_scope.dart' show modeCourseScopeQuery;
import 'package:flutter_education_app/features/courses/category/model.dart';

// ── CategoryModel ─────────────────────────────────────────────────────────────

class CategoryModel {
  final String id;
  final String nameAr;
  final String nameEn;
  final String description;
  final String? imageUrl;

  /// How many courses the subject has (`courses_count`, optional: the tile shows the line only when the server sends it).
  final int? coursesCount;

  const CategoryModel({
    this.coursesCount,
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.imageUrl,
    required this.description,
  });

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: json['id'].toString(),
      description: json['description'] as String? ?? '',
      nameAr: json['name_ar'] as String? ?? '',
      nameEn: json['name_en'] as String? ?? '',
      imageUrl: json['image_url'] as String?,
      coursesCount: (json['courses_count'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toSpecializationMap() {
    return {
      'id': id,
      'text': AppConfig.lang == 'ar' ? nameAr : nameEn,
      'logo': imageUrl,
    };
  }

  static Map<String, dynamic> fromJsonToSpecializationMap(
    Map<String, dynamic> json,
  ) {
    return {
      'id': json['id'].toString(),
      'text': json['name_${AppConfig.lang}'] as String? ?? '',
      'logo': json['image_url'] as String? ?? '',
    };
  }
}

// ── CategoriesProvider ────────────────────────────────────────────────────────


/// The course list of the categories page: one page of [pageSize] at a time, more on demand ([loadMore]). Every
/// path ends: [isLoadingCourse] / [loadingMore] always flip back, a reload drops any answer that was still on its
/// way (a newer chip, search or filter won), and [hasMore] is the server's own `has_more` (else `total`, else a
/// full page) so the list's end never shows a loader that waits for nothing.
class CategoriesProvider extends BaseProvider {
  final ApiClient _api;
  Timer? _debounce;

  CategoriesProvider({ApiClient? api}) : _api = api ?? ApiClient() {
    fetchCategories();
  }

  /// Courses asked per page.
  static const int pageSize = 20;

  // ── State ────────────────────────────────────────────────────────────────

  List<CategoryModel> _categories = [];
  List<CategoryCourseModel> _courses = [];
  String? _selectedId;
  String _query = '';

  bool isLoadingCategory = false;
  bool isLoadingCourse = false;

  /// Bumped by every course reload: an answer of an older generation is dropped.
  int _gen = 0;

  bool _hasMore = false;
  bool _loadingMore = false;
  bool _moreFailed = false;
  bool _coursesFailed = false;

  /// The server has courses past the ones loaded.
  bool get hasMore => _hasMore;

  /// The next page is on its way.
  bool get loadingMore => _loadingMore;

  /// The last next-page request failed (it is asked again only when the person scrolls or taps Retry).
  bool get loadMoreFailed => _moreFailed;

  /// The first page of the current list failed: the page shows the error with Retry, not an empty state.
  bool get coursesFailed => _coursesFailed;

  // ── Getters ──────────────────────────────────────────────────────────────

  /// All fetched categories, unfiltered.
  List<CategoryModel> get categories => List.unmodifiable(_categories);

  /// Categories filtered by the current search query (client-side, instant).
  List<CategoryModel> get filteredCategories {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return categories;
    return _categories
        .where(
          (c) =>
              c.nameAr.toLowerCase().contains(q) ||
              c.nameEn.toLowerCase().contains(q),
        )
        .toList(growable: false);
  }

  List<CategoryCourseModel> get filteredCourses => List.unmodifiable(_courses);

  String? get selectedCategoryId => _selectedId;

  String get query => _query;

  bool get isSearching => _query.trim().isNotEmpty;

  // ── The filter bar (D-1325) ────────────────────────────────────────────────

  /// The course filter bar's GET /courses params (CourseFilters.toQuery: stage_id, grade_id, subject_id, delivery,
  /// area_id, country), sent with every course call of this page.
  Map<String, dynamic> _filterQuery = const {};
  Map<String, dynamic> get filterQuery => _filterQuery;

  /// The server's `total` of the last course answer (null before one, or from an older server).
  int? _total;
  int? get total => _total;

  /// New filters from the bar: the bar owns them from now on (the join flow's start filters are folded into them),
  /// and the list on screen is asked again ([fetch] false: the caller's own first fetch carries them).
  Future<void> setFilters(Map<String, dynamic> query, {bool fetch = true}) async {
    _filterQuery = {...query};
    _exploreFilters = const {};
    if (!fetch) return;
    await _reload();
  }

  CategoryModel? get selectedCategory {
    if (_selectedId == null) return null;
    for (final c in _categories) {
      if (c.id == _selectedId) return c;
    }
    return null;
  }

  // ── fetchCategories ─────────────────────────────────────────────────────

  Future<void> fetchCategories() async {
    isLoadingCategory = true;
    notifyListeners();
    final result = await run(() => _api.get('/api/v1/categories', auth: true));
    if (result is List) {
      _categories = result
          .whereType<Map>()
          .map((e) => CategoryModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    isLoadingCategory = false;
    notifyListeners();
  }

  Future<List<Map<String, dynamic>>> getSpecialization() async {
    if (categories.isEmpty) {
      await fetchCategories();
    }
    return categories.map((e) => e.toSpecializationMap()).toList();
  }

  // ── Search ───────────────────────────────────────────────────────────────

  /// Call on every keystroke. Categories filter instantly (client-side);
  /// course search is debounced to avoid hammering the API.
  void onSearchChanged(String value) {
    _query = value;
    notifyListeners(); // filteredCategories updates immediately

    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _reload);
  }

  void clearSearch() {
    _debounce?.cancel();
    _query = '';
    notifyListeners();
    _reload();
  }

  /// Pull-to-refresh: the categories again, then whatever course list is on screen (its first page).
  Future<void> refresh() async {
    await fetchCategories();
    await _reload();
  }

  /// The error's Retry: the course list on screen, asked again.
  Future<void> retryCourses() => _reload();

  // ── selectCategory ──────────────────────────────────────────────────────

  Future<void> selectCategory(String id, {bool force = false}) async {
    if (_selectedId == id && !force) {
      await clearSelection();
      return;
    }
    _selectedId = id;
    await _reload();
  }

  Future<void> clearSelection() async {
    _selectedId = null;
    await _reload();
  }

  // ── Private ──────────────────────────────────────────────────────────────

  /// The guest search's "explore" filter: null = off (every other caller); else 'any' / 'online' / 'center'.
  String? _exploreMode;
  String? get exploreMode => _exploreMode;
  void setExploreMode(String? mode, {Map<String, dynamic>? filters}) {
    _exploreMode = mode;
    _exploreFilters = mode == null ? const {} : {...?filters};
  }

  /// The join flow's filters (CONTRACT §4: country, stage_id, grade_id, delivery, area_id), sent with the explore
  /// mode only.
  Map<String, dynamic> _exploreFilters = const {};

  /// `mode` and, with a category, its sub-categories too (a subject lists its levels' courses). `any` / `center`
  /// widen the server's default personal scope to the whole public catalogue, so the list matches the landing's count.
  Map<String, dynamic> get _explore => _exploreMode == null
      ? const {}
      : {'mode': _exploreMode, if (_selectedId != null) 'with_subcategories': true, ..._exploreFilters};

  /// The mode's side on GET /courses (the server's default is the personal account). An organization's side is
  /// for its members only, so that request goes signed in; the personal catalogue stays public (guests). The guest
  /// explore sends no side at all: an explicit `scope` would cancel its `mode` (D-270).
  Map<String, dynamic> get _side => _exploreMode != null ? const {} : modeCourseScopeQuery();
  bool get _sideNeedsAuth => _side['scope'] == 'org';

  /// GET /courses for what is on screen: the search (within the chosen category), the chosen category, or every
  /// course; from [skip].
  Map<String, dynamic> _courseQuery(int skip) {
    final q = _query.trim();
    return {
      if (q.isNotEmpty) 'search': q,
      if (_selectedId != null) 'category_id': _selectedId,
      'limit': pageSize,
      'skip': skip,
      ..._side,
      ..._explore,
      ..._filterQuery,
    };
  }

  Future<dynamic> _page(int skip) =>
      run(() => _api.get('/api/v1/courses', queryParams: _courseQuery(skip), auth: _sideNeedsAuth));

  /// The first page of the list on screen; anything still on its way (a page or a next page) is dropped.
  Future<void> _reload() async {
    final gen = ++_gen;
    isLoadingCourse = true;
    _loadingMore = false;
    _moreFailed = false;
    _coursesFailed = false;
    notifyListeners();
    final result = await _page(0);
    if (gen != _gen) return; // a newer reload owns the list (and its loading flag)
    if (result is Map && result['items'] is List) {
      _courses = _parse(result['items'] as List);
      _readPaging(result, _courses.length);
    } else {
      _courses = [];
      _total = null;
      _hasMore = false;
      _coursesFailed = result == null;
    }
    isLoadingCourse = false;
    notifyListeners();
  }

  /// The next page, appended (a course already listed is not drawn twice). One at a time; nothing while the first
  /// page loads or once the server said there is no more.
  Future<void> loadMore() async {
    if (!_hasMore || _loadingMore || isLoadingCourse) return;
    final gen = _gen;
    _loadingMore = true;
    _moreFailed = false;
    notifyListeners();
    final result = await _page(_courses.length);
    if (gen != _gen) return;
    if (result is Map && result['items'] is List) {
      final seen = {for (final c in _courses) c.id};
      final next = _parse(result['items'] as List).where((c) => seen.add(c.id)).toList();
      _courses = [..._courses, ...next];
      _readPaging(result, _courses.length);
      // a page that added nothing new cannot be followed by a useful one (no request loop)
      if (next.isEmpty) _hasMore = false;
    } else {
      _moreFailed = true;
    }
    _loadingMore = false;
    notifyListeners();
  }

  static List<CategoryCourseModel> _parse(List items) =>
      items.whereType<Map>().map(CategoryCourseModel.fromJson).toList();

  /// `total` and `has_more` of an answer; an older server without them: a full page means maybe more.
  void _readPaging(Map result, int loaded) {
    final t = result['total'];
    _total = t is num ? t.toInt() : null;
    final more = result['has_more'];
    if (more is bool) {
      _hasMore = more;
    } else if (_total != null) {
      _hasMore = loaded < _total!;
    } else {
      _hasMore = (result['items'] as List).length >= pageSize;
    }
    _total ??= _hasMore ? null : loaded;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}
