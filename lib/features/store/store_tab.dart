// lib/features/store/store_tab.dart — the student's Store tab (Learning Hub Phase 5, D-1333; kill switch
// `student_tab_store`): e-books, summaries and notes to buy.
//
//   StoreTab         the tab: GET /api/v1/store/items with THE course filter bar (CourseFilters / CourseFilterBar,
//                    stage → grade and subject only, remembered with the courses' filters) plus the category row and a
//                    search; the cart button opens the checkout for every item in the cart, the library button My
//                    Library. Browsing works for a guest (optional auth); buying asks them to sign in.
//   StoreBrowseView  the tab's body with plain values (test/ui/store_layout_test.dart)
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/core/offline/sync/offline_reads.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/help/help_info_button.dart';
import 'package:flutter_education_app/features/home/student/stu_learn_switch.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/courses/category/categories_provider.dart';
import 'package:flutter_education_app/features/courses/course_filters.dart';
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/store/store_api.dart';
import 'package:flutter_education_app/features/store/store_checkout.dart';
import 'package:flutter_education_app/features/store/store_item_page.dart';
import 'package:flutter_education_app/features/store/store_library.dart';
import 'package:flutter_education_app/features/store/store_models.dart';
import 'package:flutter_education_app/features/store/store_widgets.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:provider/provider.dart';

String storeCountText(int n) => countText(n,
    ar1: 'عنصر واحد',
    ar2: 'عنصران',
    arFew: '$n عناصر',
    arMany: '$n عنصراً',
    en1: '1 item',
    en: '$n items',
    ar0: 'لا توجد عناصر',
    en0: 'No items');

/// A category the row offers: its id and its name in the app's language.
typedef StoreCategory = ({int id, String name});

class StoreTab extends StatefulWidget {
  const StoreTab({super.key, this.api});

  final StoreApi? api;

  @override
  State<StoreTab> createState() => _StoreTabState();
}

class _StoreTabState extends State<StoreTab> {
  late final StoreApi _api = widget.api ?? StoreApi();
  static const _page = 24;

  CourseFilters _filters = CourseFilters.empty;
  CourseFilterEdu? _edu;
  String _user = 'guest';
  int? _categoryId;
  String? _kind;
  String _search = '';
  List<StoreCategory> _categories = const [];

  List<StoreItem> _items = const [];
  int _total = 0;
  bool _hasMore = false;
  bool _loading = true, _loadingMore = false;
  String? _error;
  bool _offline = false;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    StoreCart.instance.addListener(_changed);
    StoreLibraryBus.revision.addListener(_reload);
    _start();
  }

  @override
  void dispose() {
    StoreCart.instance.removeListener(_changed);
    StoreLibraryBus.revision.removeListener(_reload);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _reload() => _load();

  /// The courses' remembered filters (level + subject) are the store's start too: one set of choices per person.
  Future<void> _start() async {
    final u = await CourseFilterStore.user();
    var f = courseFiltersOff() ? CourseFilters.empty : await CourseFilterStore.initial(u.id);
    f = CourseFilters(country: f.country, stageId: f.stageId, gradeId: f.gradeId, subjectId: f.subjectId);
    if (!mounted) return;
    setState(() {
      _user = u.id;
      _filters = f;
    });
    _load();
    _loadCategories();
    CourseFilterEdu.load(f.country, storedOnly: true).then((e) {
      if (mounted && e != null) setState(() => _edu = e);
    });
  }

  Future<void> _loadCategories() async {
    try {
      final p = context.read<CategoriesProvider>();
      if (p.categories.isEmpty) await p.fetchCategories();
      if (!mounted) return;
      setState(() => _categories = [
            for (final c in p.categories)
              if (int.tryParse(c.id) != null) (id: int.parse(c.id), name: storeText(c.nameAr, c.nameEn)),
          ]);
    } catch (_) {}
  }

  Future<CourseFilterEdu?> _loadEdu() async {
    final edu = await CourseFilterEdu.load(_filters.country);
    if (mounted && edu != null) setState(() => _edu = edu);
    return edu;
  }

  StoreQuery get _query => StoreQuery(
        country: _filters.country,
        stageId: courseFiltersOff() ? null : _filters.stageId,
        gradeId: courseFiltersOff() ? null : _filters.gradeId,
        subjectId: courseFiltersOff() ? null : _filters.subjectId,
        categoryId: _categoryId,
        kind: _kind,
        search: _search,
      );

  Future<void> _load({bool more = false}) async {
    final seq = ++_seq;
    setState(() {
      if (more) {
        _loadingMore = true;
      } else {
        _loading = true;
        _error = null;
        _offline = false;
      }
    });
    try {
      final r = await _api.items(_query, skip: more ? _items.length : 0, limit: _page);
      if (!mounted || seq != _seq) return;
      setState(() {
        _items = more ? [..._items, ...r.items] : r.items;
        _total = r.total;
        _hasMore = r.hasMore;
        _loading = _loadingMore = false;
      });
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _loading = _loadingMore = false;
        if (more) {
          showAppNotice(storeErrorText(e), error: true);
        } else {
          _error = storeErrorText(e);
          _offline = isConnectionFailure(e);
        }
      });
    }
  }

  void _onFilters(CourseFilters f) {
    setState(() => _filters = f);
    // the courses keep their own delivery / area: only the level and the subject come from here
    CourseFilterStore.initial(_user).then((saved) => CourseFilterStore.save(
        _user,
        CourseFilters(
            country: f.country ?? saved.country,
            stageId: f.stageId,
            gradeId: f.gradeId,
            subjectId: f.subjectId,
            delivery: saved.delivery,
            areaId: saved.areaId,
            areaAr: saved.areaAr,
            areaEn: saved.areaEn)));
    _load();
  }

  void _onCategory(int? id) {
    setState(() => _categoryId = id);
    _load();
  }

  void _onKind(String? k) {
    setState(() => _kind = k);
    _load();
  }

  void _onSearch(String q) {
    if (q.trim() == _search.trim()) return;
    _search = q;
    _load();
  }

  void _open(StoreItem it) => Navigator.of(context).push(MaterialPageRoute<void>(
        settings: RouteSettings(name: '/store/${it.id}'),
        builder: (_) => StoreItemPage(itemId: it.id, initial: it, api: _api),
      ));

  void _openCart() {
    final items = StoreCart.instance.value;
    if (items.isEmpty) return;
    GuestGuard.run(context, () async {
      final paid = await showStoreCheckout(context, items, api: _api);
      if (paid && mounted) _openLibrary();
    });
  }

  void _openLibrary() => GuestGuard.run(
      context,
      () => Navigator.of(context).push(MaterialPageRoute<void>(
            settings: const RouteSettings(name: '/store/library'),
            builder: (_) => StoreLibraryPage(api: _api),
          )));

  @override
  Widget build(BuildContext context) {
    final cart = StoreCart.instance.value.length;
    return SdArea(
      area: AppArea.store,
      child: BasePage(
        width: AppWidth.wide,
        appBar: ScreenAppBar(onRefresh: _load, 
          title: t('المتجر', 'Store'),
          showBack: false,
          // on a wide window the shell's bar holds the title and the hero the help: no second band
          helpPageId: StuPhoneTools.on(context) || MediaQuery.sizeOf(context).width >= Breakpoints.mobile ? null : 'store.browse',
          actions: [if (StuPhoneTools.on(context)) const StuPhoneTools(helpPageId: 'store.browse')],
        ),
        child: SafeArea(
          child: StoreBrowseView(
            filters: _filters,
            edu: _edu,
            loadEdu: _loadEdu,
            onFilters: _onFilters,
            categories: _categories,
            categoryId: _categoryId,
            onCategory: _onCategory,
            kind: _kind,
            onKind: _onKind,
            onSearch: _onSearch,
            items: _items,
            total: _loading ? null : _total,
            loading: _loading,
            loadingMore: _loadingMore,
            hasMore: _hasMore,
            error: _error,
            offline: _offline,
            cartIds: {for (final e in StoreCart.instance.value) e.id},
            cartCount: cart,
            onOpen: _open,
            onAdd: (it) => StoreCart.instance.add(it),
            onCart: cart == 0 ? null : _openCart,
            onLibrary: _openLibrary,
            onRetry: _load,
            onLoadMore: () => _load(more: true),
            onRefresh: _load,
          ),
        ),
      ),
    );
  }
}

/// The kinds the chip row offers, in the design's order (Stu2Store: الكل · ملخصات · مذكرات · كتب · ملفات).
const List<String> kStoreKindChips = ['summary', 'notes', 'ebook', 'other'];

String storeKindChipLabel(String kind) => switch (kind) {
      'summary' => 's7m_kind_summary'.tr,
      'notes' => 's7m_kind_notes'.tr,
      'ebook' => 's7m_kind_ebook'.tr,
      _ => 's7m_kind_other'.tr,
    };

/// The browse body with plain values (Stu2Store `screen=store`): the play-and-learn hero (the switch, "ملخصات وكتب
/// من معلمينك", the search pill, My Library and the cart); then ONE card riding up over it: the level and subject
/// selects with the count, the kind chips (and the section select when the store has sections), and the shelf of
/// book cards, dealt in (M5), with "اعرض المزيد".
class StoreBrowseView extends StatelessWidget {
  const StoreBrowseView({
    super.key,
    required this.filters,
    required this.onFilters,
    required this.items,
    this.edu,
    this.loadEdu,
    this.categories = const [],
    this.categoryId,
    this.onCategory,
    this.kind,
    this.onKind,
    this.onSearch,
    this.total,
    this.loading = false,
    this.loadingMore = false,
    this.hasMore = false,
    this.error,
    this.offline = false,
    this.cartIds = const {},
    this.cartCount = 0,
    this.onOpen,
    this.onAdd,
    this.onCart,
    this.onLibrary,
    this.onRetry,
    this.onLoadMore,
    this.onRefresh,
    this.learnTabs,
  });

  final CourseFilters filters;
  final ValueChanged<CourseFilters> onFilters;
  final CourseFilterEdu? edu;
  final Future<CourseFilterEdu?> Function()? loadEdu;
  final List<StoreCategory> categories;
  final int? categoryId;
  final ValueChanged<int?>? onCategory;

  /// The kind chip (null = all).
  final String? kind;
  final ValueChanged<String?>? onKind;
  final ValueChanged<String>? onSearch;
  final List<StoreItem> items;
  final int? total;
  final bool loading, loadingMore, hasMore;
  final String? error;

  /// [error] is the connection's (QA_PHASE7 W-4): with nothing on screen, "needs a connection" instead of the error.
  final bool offline;
  final Set<int> cartIds;
  final int cartCount;
  final ValueChanged<StoreItem>? onOpen, onAdd;
  final VoidCallback? onCart, onLibrary;
  final VoidCallback? onRetry, onLoadMore;
  final Future<void> Function()? onRefresh;

  /// The hero switch's tabs (tests); default: the dashboard's.
  final List<String>? learnTabs;

  CourseFilterBar _bar() => CourseFilterBar(
        value: filters,
        edu: edu,
        loadEdu: loadEdu,
        resultCount: total,
        withPlace: false,
        countLabel: storeCountText,
        sheetTitle: t('تصفية المتجر', 'Filter the store'),
        applyLabel: t('عرض النتائج', 'Show results'),
        onChanged: onFilters,
      );

  String get _levelLabel {
    final cat = edu?.catalog;
    final g = cat?.grade(filters.gradeId);
    if (g != null) return g.name;
    final s = cat?.stage(filters.stageId);
    if (s != null) return s.name;
    return filters.hasLevel ? t('صفّك', 'Your grade') : 's7m_store_all_grades'.tr;
  }

  String get _subjectLabel =>
      edu?.catalog.subject(filters.subjectId)?.name ??
      (filters.subjectId == null ? 's7m_store_all_subjects'.tr : t('المادة', 'Subject'));

  Future<void> _pickCategory(BuildContext context) async {
    final picked = await showAppSheet<int>(
      context,
      (ctx) => AppSheetContent(title: t('القسم', 'Section'), icon: Icons.category_outlined, children: [
        for (final (id, name) in [(0, 's7m_store_all_sections'.tr), for (final c in categories) (c.id, c.name)])
          ListTile(
            key: ValueKey('store.category.$id'),
            title: Text(name, style: AppType.row(ctx)),
            trailing: (id == 0 ? categoryId == null : id == categoryId)
                ? Icon(Icons.check_rounded, color: ctx.colors.primary, size: AppIconSize.md)
                : null,
            onTap: () => Navigator.of(ctx).pop(id),
          ),
      ]),
    );
    if (picked != null) onCategory?.call(picked == 0 ? null : picked);
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final narrowed = filters.hasLevel || filters.subjectId != null || categoryId != null || kind != null;
    final nothing = !loading && error == null && items.isEmpty;
    final hero = StuLearnHero(
      current: 'store',
      available: learnTabs,
      hero: AppHero(
        surface: false,
        title: nothing && filters.hasLevel ? 's7m_store_empty_hero'.tr : 'sd_store_title'.tr,
        wipe: false, // the cards are dealt in (M5): the screen's one hero move
        bottom: Padding(
          padding: const EdgeInsets.only(top: AppSpace.xxs),
          child: Row(children: [
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: AppWidth.form.max),
                child: StoreSearchPill(
                  key: const ValueKey('store.search'),
                  hint: 'sd_store_search'.tr,
                  onChanged: (q) => onSearch?.call(q),
                ),
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            StoreHeroButton(
              key: const ValueKey('store.library'),
              icon: Icons.menu_book_outlined,
              label: 's7m_store_library'.tr,
              showLabel: wide,
              onPressed: onLibrary,
            ),
            const SizedBox(width: AppSpace.sm),
            StoreHeroButton(
              key: const ValueKey('store.cart'),
              icon: Icons.shopping_cart_outlined,
              label: 's7m_store_cart'.tr,
              showLabel: wide,
              badge: cartCount,
              onPressed: onCart,
            ),
            if (wide) ...const [SizedBox(width: AppSpace.sm), HelpInfoButton(pageId: 'store.browse', onHero: true)],
          ]),
        ),
      ),
    );
    final selects = Wrap(
      spacing: AppSpace.xs,
      runSpacing: AppSpace.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        StoreSelectPill(
          key: const ValueKey('course_filters.open'),
          icon: Icons.school_outlined,
          label: _levelLabel,
          active: filters.hasLevel,
          onTap: () => _bar().openSheet(context),
        ),
        StoreSelectPill(
          key: const ValueKey('store.subject'),
          label: _subjectLabel,
          active: filters.subjectId != null,
          onTap: () => _bar().openSheet(context),
        ),
      ],
    );
    final head = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: ParentComponent(featureKey: kCourseFiltersKey, child: selects)),
      if (total != null && !nothing) ...[
        const SizedBox(width: AppSpace.xs),
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.sm),
          child: Semantics(
            liveRegion: true,
            child: Text(appDigits(storeCountText(total!)), maxLines: 1, style: AppType.meta(context)),
          ),
        ),
      ],
    ]);
    final chips = SingleChildScrollView(
      key: const ValueKey('store.kinds'),
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        AppChip(
          key: const ValueKey('store.kind.all'),
          label: 'sd_all'.tr,
          selected: kind == null,
          onTap: () => onKind?.call(null),
        ),
        for (final k in kStoreKindChips) ...[
          const SizedBox(width: AppSpace.xs),
          AppChip(
            key: ValueKey('store.kind.$k'),
            label: storeKindChipLabel(k),
            selected: kind == k,
            onTap: () => onKind?.call(kind == k ? null : k),
          ),
        ],
        if (categories.isNotEmpty) ...[
          const SizedBox(width: AppSpace.xs),
          Builder(
            builder: (context) => StoreSelectPill(
              key: const ValueKey('store.categories'),
              icon: Icons.category_outlined,
              label: categories.where((x) => x.id == categoryId).map((x) => x.name).firstOrNull ??
                  's7m_store_all_sections'.tr,
              active: categoryId != null,
              onTap: () => _pickCategory(context),
            ),
          ),
        ],
      ]),
    );
    final Widget body;
    if (loading && items.isEmpty) {
      body = const AppListSkeleton(items: 4, padding: EdgeInsets.zero);
    } else if (error != null && offline && items.isEmpty) {
      body = AppNeedsConnection(onRetry: onRetry);
    } else if (error != null) {
      body = AppErrorState(message: error, onRetry: onRetry);
    } else if (items.isEmpty) {
      body = AppEmpty(
        key: const ValueKey('store.empty'),
        icon: Icons.search_rounded,
        title: narrowed ? 's7m_store_empty_title'.tr : t('المتجر فارغ الآن', 'The store is empty for now'),
        message: narrowed ? 's7m_store_empty_msg'.tr : null,
        actionLabel: filters.hasLevel ? 'sd_store_empty_action'.tr : null,
        onAction: filters.hasLevel ? () => onFilters(filters.withLevel(null, null)) : null,
      );
    } else {
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        StoreShelfGrid(children: [
          for (final (i, it) in items.indexed)
            AppDeal(
              index: i,
              group: 'store.shelf',
              child: StoreItemCard(
                item: it,
                inCart: cartIds.contains(it.id),
                onTap: () => onOpen?.call(it),
                onAdd: onAdd == null ? null : () => onAdd!(it),
              ),
            ),
        ]),
        if (hasMore) ...[
          const SizedBox(height: AppSpace.md),
          Center(
            child: AppButton.secondary(
              key: const ValueKey('store.more'),
              label: 's7m_store_more'.tr,
              busy: loadingMore,
              onPressed: loadingMore ? null : onLoadMore,
            ),
          ),
        ],
      ]);
    }
    final card = AppCard(
      padding: wide ? AppSpace.cardWide : const EdgeInsets.all(AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        head,
        const SizedBox(height: AppSpace.md),
        chips,
        const SizedBox(height: AppSpace.ml),
        body,
      ]),
    );
    final list = SdHeroList(hero: hero, width: AppWidth.wide, children: [card]);
    return onRefresh == null ? list : AppRefresh(onRefresh: onRefresh!, child: list);
  }
}

/// The hero's search pill (Stu2Store `.st-search`): white, fully round, the glass of the hero around it. Types are
/// debounced like [AppSearchField]; Esc clears.
class StoreSearchPill extends StatefulWidget {
  const StoreSearchPill({super.key, required this.hint, required this.onChanged});

  final String hint;
  final ValueChanged<String> onChanged;

  @override
  State<StoreSearchPill> createState() => _StoreSearchPillState();
}

class _StoreSearchPillState extends State<StoreSearchPill> {
  final _ctl = TextEditingController();
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  void _typed(String v) {
    _timer?.cancel();
    setState(() {});
    if (v.isEmpty) {
      widget.onChanged('');
      return;
    }
    _timer = Timer(const Duration(milliseconds: 350), () => widget.onChanged(v));
  }

  void _clear() {
    _timer?.cancel();
    _ctl.clear();
    setState(() {});
    widget.onChanged('');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shape = BorderRadius.circular(AppRadius.pill);
    final none = OutlineInputBorder(borderRadius: shape, borderSide: BorderSide.none);
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (node, e) {
        if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.escape && _ctl.text.isNotEmpty) {
          _clear();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: SizedBox(
        height: AppTouch.min,
        child: TextField(
          controller: _ctl,
          textInputAction: TextInputAction.search,
          onChanged: _typed,
          onSubmitted: (v) {
            _timer?.cancel();
            widget.onChanged(v);
          },
          style: appFieldTextStyle(context),
          textAlignVertical: TextAlignVertical.center,
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: c.cardBg,
            hintText: widget.hint,
            hintStyle: AppType.body(context).copyWith(color: c.textMedium),
            contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
            prefixIcon: Icon(Icons.search_rounded, size: AppIconSize.md, color: c.textMedium),
            suffixIcon: _ctl.text.isEmpty
                ? null
                : IconButton(
                    tooltip: t('مسح', 'Clear'),
                    icon: Icon(Icons.close_rounded, size: AppIconSize.sm, color: c.textMedium),
                    onPressed: _clear,
                  ),
            border: none,
            enabledBorder: none,
            focusedBorder: OutlineInputBorder(borderRadius: shape, borderSide: BorderSide(color: c.kit.warm, width: AppBorder.focus)),
          ),
        ),
      ),
    );
  }
}

/// A glass button on the hero (Stu2Store `.st-hb`): a round icon on phones, an icon + label pill on wide pages,
/// with the count badge (the cart).
class StoreHeroButton extends StatelessWidget {
  const StoreHeroButton({
    super.key,
    required this.icon,
    required this.label,
    this.showLabel = false,
    this.badge = 0,
    this.onPressed,
  });

  final IconData icon;
  final String label;
  final bool showLabel;
  final int badge;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shape = BorderRadius.circular(AppRadius.pill);
    final count = badge > 0 ? AppCountBadge(count: badge) : null;
    final body = Container(
      height: AppTouch.min,
      constraints: const BoxConstraints(minWidth: AppTouch.min),
      padding: EdgeInsets.symmetric(horizontal: showLabel ? AppSpace.md : 0),
      decoration: BoxDecoration(
        color: c.heroGlass,
        borderRadius: shape,
        border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, size: AppIconSize.sm, color: c.onHero),
        if (showLabel) ...[
          const SizedBox(width: AppSpace.xs),
          Text(label, maxLines: 1, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
          if (count != null) ...[const SizedBox(width: AppSpace.xs), count],
        ],
      ]),
    );
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: badge > 0 ? '$label ($badge)' : label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: Stack(clipBehavior: Clip.none, children: [
          Material(
            type: MaterialType.transparency,
            child: InkWell(borderRadius: shape, onTap: onPressed, child: body),
          ),
          if (!showLabel && count != null) PositionedDirectional(top: -AppSpace.xxs, start: -AppSpace.xxs, child: count),
        ]),
      ),
    );
  }
}

/// A select pill in the filter row (Stu2Store `.st-sel`): an optional glyph, the picked value and a chevron.
class StoreSelectPill extends StatelessWidget {
  const StoreSelectPill({super.key, required this.label, this.icon, this.active = false, this.onTap});

  final String label;
  final IconData? icon;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shape = BorderRadius.circular(AppRadius.pill);
    final ink = active ? appInk(context, c.primary) : c.textDark;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: active ? c.primary.withValues(alpha: .08) : c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: shape,
          side: BorderSide(color: active ? c.primary : c.kit.line, width: AppBorder.strong),
        ),
        child: InkWell(
          borderRadius: shape,
          onTap: onTap,
          child: Container(
            height: AppTouch.min,
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[Icon(icon, size: AppIconSize.sm, color: ink), const SizedBox(width: AppSpace.xs)],
              Flexible(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: AppSpace.xs),
              Icon(Icons.keyboard_arrow_down_rounded, size: AppIconSize.sm, color: ink),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The shelf (Stu2Store `.st-grid`): two columns on phones, then one more per [_tile] of width, at most four;
/// every row as tall as its tallest card (the price rows line up).
class StoreShelfGrid extends StatelessWidget {
  const StoreShelfGrid({super.key, required this.children});

  final List<Widget> children;

  static const double _tile = 220;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= AppWidth.phoneMax;
        final gap = wide ? AppSpace.md : AppSpace.sm;
        final cols = wide ? (box.maxWidth / _tile).floor().clamp(3, 4) : 2;
        final rows = <Widget>[];
        for (var i = 0; i < children.length; i += cols) {
          if (rows.isNotEmpty) rows.add(SizedBox(height: gap));
          rows.add(IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var j = 0; j < cols; j++) ...[
                if (j > 0) SizedBox(width: gap),
                Expanded(child: i + j < children.length ? children[i + j] : const SizedBox.shrink()),
              ],
            ]),
          ));
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
      });
}
