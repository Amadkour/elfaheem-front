// lib/features/store/store_library.dart — My Library (D-1333): what the person bought, and their purchase history.
//
//   StoreLibraryPage  GET /api/v1/store/library + GET /api/v1/store/orders. Each download is
//                     POST /api/v1/store/library/{id}/download (with X-Device-Id) → a short single-use link:
//                       • phone / desktop: the file is fetched through it and kept AES-CTR encrypted (StoreVault,
//                         the offline-video scheme), then read in StoreReaderPage under ScreenSecurity; a kept copy
//                         opens with no request. A file the reader cannot draw (EPUB) opens by its link.
//                       • web: a PDF is fetched through it into memory only and read in the same reader
//                         (store_fetch.dart, D-1926; nothing is kept); any other file opens by its link.
//                     Reloads when an order is paid (StoreLibraryBus). Offline (D-1351): the list comes from the
//                     device (ReadCache) and a kept copy opens as usual; a download says it needs a connection.
//   StoreLibraryView  the page's body with plain values (test/ui/store_layout_test.dart)
//   openStoreLibraryItem  the ONE open-an-owned-item path (the page, the home and course shelves, D-1925)
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/courses/course_list_card.dart' show CourseBookCover, courseSubjectKeyOf;
import 'package:flutter_education_app/features/courses/student/details/course_detail_screen.dart';
import 'package:flutter_education_app/features/courses/student/my_courses/my_courses_provider.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show CourseModel, CourseStatus;
import 'package:flutter_education_app/config/app_config.dart' show AppConfig, Trans;
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/offline/sync/offline_reads.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/store/store_api.dart';
import 'package:flutter_education_app/features/store/store_checkout.dart';
import 'package:flutter_education_app/features/store/store_fetch.dart';
import 'package:flutter_education_app/features/store/store_models.dart';
import 'package:flutter_education_app/features/store/store_reader.dart';
import 'package:flutter_education_app/features/help/help_info_button.dart';
import 'package:flutter_education_app/features/store/store_vault.dart';
import 'package:flutter_education_app/features/store/store_widgets.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/core/share/external_link.dart' show openExternalLink;

class StoreLibraryPage extends StatefulWidget {
  const StoreLibraryPage({super.key, this.api});

  final StoreApi? api;

  @override
  State<StoreLibraryPage> createState() => _StoreLibraryPageState();
}

class _StoreLibraryPageState extends State<StoreLibraryPage> {
  late final StoreApi _api = widget.api ?? StoreApi();
  final StoreVault _vault = StoreVault.instance;

  int _tab = 0;
  int _filter = 0; // 0 all, 1 books, 2 courses
  List<StoreLibraryItem> _items = const [];
  List<StoreOrder> _orders = const [];
  Set<int> _kept = const {};
  final Map<int, double> _progress = {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    StoreLibraryBus.revision.addListener(_load);
    _load();
    // the enrolled courses are on the shelf too (the owner, v11 P5: every one of them): a my-courses list of the
    // library's own on "All" — the personal account and every organization — paged to the end with the provider's
    // own paging. Not the app's list: that one follows the mode / the chip the student picked on My courses.
    _mine.loadAll().catchError((Object _) {});
  }

  final _mine = MyCoursesProvider(followMode: false);

  @override
  void dispose() {
    StoreLibraryBus.revision.removeListener(_load);
    _mine.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Future.wait([
        _api.library(),
        // the purchase history is never kept: offline it is empty and the library still opens
        _api.orders(limit: 50).catchError((Object e) => isTransportFailure(e) ? const StoreOrderPage(items: [], total: 0, hasMore: false) : throw e),
      ]);
      final items = r[0] as List<StoreLibraryItem>;
      final kept = <int>{};
      if (_vault.available) {
        // a revoked library row: its kept copy and key go too (D-1339)
        await _vault.prune({for (final i in items) i.itemId});
        for (final i in items) {
          if (await _vault.has(i.itemId)) kept.add(i.itemId);
        }
      }
      if (!mounted) return;
      setState(() {
        _items = items;
        _orders = (r[1] as StoreOrderPage).items;
        _kept = kept;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = storeErrorText(e);
        _loading = false;
      });
    }
  }

  /// A kept PDF opens at once; everything else asks for a fresh short link first ([openStoreLibraryItem]).
  Future<void> _open(StoreLibraryItem it) => _run(it, fresh: false);

  Future<void> _download(StoreLibraryItem it) => _run(it, fresh: true);

  Future<void> _run(StoreLibraryItem it, {required bool fresh}) async {
    if (_progress.containsKey(it.itemId)) return;
    setState(() => _progress[it.itemId] = 0);
    try {
      await openStoreLibraryItem(context, it, api: _api, fresh: fresh, onProgress: (p) {
        if (mounted) setState(() => _progress[it.itemId] = p);
      }, onKept: () {
        if (mounted) setState(() => _kept = {..._kept, it.itemId});
      });
    } finally {
      if (mounted) setState(() => _progress.remove(it.itemId));
    }
  }

  Future<void> _removeCopy(StoreLibraryItem it) async {
    final ok = await appConfirm(context,
        message: t('حذف النسخة المحفوظة على هذا الجهاز؟ يبقى العنصر في مكتبتك ويمكنك تنزيله مرة أخرى.',
            'Remove the copy kept on this device? The item stays in your library and you can download it again.'));
    if (!ok) return;
    await _vault.remove(it.itemId);
    if (mounted) setState(() => _kept = {..._kept}..remove(it.itemId));
  }

  void _openCourse(CourseModel c) => Navigator.push(
      context,
      MaterialPageRoute(settings: RouteSettings(name: '/course-detail', arguments: c), builder: (_) => CourseDetailScreen(course: c)));

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _mine, builder: (context, _) => _page(context));

  Widget _page(BuildContext context) {
    final enrolled = [for (final c in _mine.allCourses) if (c.status != CourseStatus.withdrawn) c];
    final courses = [for (final c in enrolled) StoreLibraryCourse.of(c)];
    // owner 2026-12-07: My Library wears the petrol home colour, not the store's own tint
    return SdArea(area: AppArea.home, child: BasePage(
      width: AppWidth.reading,
      appBar: AppHeader(title: t('مكتبتي', 'My Library'), actions: const [HelpInfoButton(pageId: 'store.library')], onRefresh: _load),
      child: SafeArea(
        child: StoreLibraryView(
          hero: Builder(
              builder: (context) => AppHero(
                  title: t('مكتبتي', 'My Library'),
                  subtitle: 'sc_lib_sub'.tr,
                  wipe: false,
                  // the figures show on a wide screen only (Stu2Store screen=library)
                  stats: MediaQuery.sizeOf(context).width >= Breakpoints.mobile
                      ? storeLibraryStats(_items, _kept, _orders.length, courses: courses.length)
                      : const []),
            ),
          tab: _tab,
          onTab: (i) => setState(() => _tab = i),
          items: _items,
          courses: courses,
          filter: _filter,
          onFilter: (i) => setState(() => _filter = i),
          onOpenCourse: (c) => _openCourse(enrolled.firstWhere((x) => x.id == c.id)),
          orders: _orders,
          kept: _kept,
          progress: _progress,
          keepsFiles: _vault.available,
          loading: _loading,
          error: _error,
          onRetry: _load,
          onRefresh: _load,
          onOpen: _open,
          onDownloadAgain: _download,
          onRemoveCopy: _removeCopy,
        ),
      ),
    ));
  }
}

/// The ONE way to open an item of My Library (D-1925), for the library page and the book shelves alike (the home,
/// the course page). A kept PDF opens in the reader with no request (unless [fresh]); otherwise a fresh short link:
/// on phone / desktop a PDF is fetched into the [StoreVault] ([onProgress] 0..1, [onKept] once it is kept) and read
/// in [StoreReaderPage]; anything else (EPUB, the web) opens by its link. Failures show a notice, never throw.
/// A new reader slots in here, so every caller gets it.
Future<void> openStoreLibraryItem(
  BuildContext context,
  StoreLibraryItem it, {
  StoreApi? api,
  bool fresh = false,
  ValueChanged<double>? onProgress,
  VoidCallback? onKept,
}) async {
  final vault = StoreVault.instance;
  final nav = Navigator.of(context);
  Future<void> read({Future<Uint8List> Function()? load}) => nav.push(MaterialPageRoute<void>(
        settings: RouteSettings(name: '/store/library/${it.itemId}'),
        builder: (_) => StoreReaderPage(
          itemId: it.itemId,
          title: it.title,
          load: load ?? () => vault.read(it.itemId),
          rtl: storeBookRtl(it.titleAr, it.titleEn),
        ),
      ));
  if (!fresh && vault.available && it.isPdf && await vault.has(it.itemId)) return read();
  if (offlineBlocked()) return;
  try {
    final d = await (api ?? StoreApi()).download(it.itemId);
    final url = d.absolute();
    final sha = d.sha256.isNotEmpty ? d.sha256 : it.sha256;
    if (!vault.available && it.isPdf) {
      // the web (D-1926): into memory only, straight into the book reader; the bytes go when it closes
      final bytes = await storeFetchBytes(url, sha256: sha, onProgress: onProgress);
      if (!nav.mounted) return;
      await read(load: () async => bytes);
      return;
    }
    if (!it.isPdf) {
      await openExternalLink(url.toString(), failText: t('تعذّر فتح الرابط', 'The link could not be opened'));
      return;
    }
    await vault.save(it.itemId, url, sha256: sha, onProgress: onProgress);
    onKept?.call();
    if (!nav.mounted) return;
    await read();
  } catch (e) {
    showAppNotice('$e' == 'store_file_corrupt' ? storeCodeText('store_file_corrupt')! : storeErrorText(e), error: true);
  }
}

String storeOrderStatusText(StoreOrderStatus s) => switch (s) {
      StoreOrderStatus.paid => t('مدفوع', 'Paid'),
      StoreOrderStatus.pending => t('ننتظر الدفع', 'Waiting for payment'),
      StoreOrderStatus.failed => t('لم يكتمل', 'Not completed'),
      StoreOrderStatus.cancelled => t('أُلغي', 'Cancelled'),
      StoreOrderStatus.refunded => t('رجع لك المبلغ', 'Refunded'),
    };

AppTone storeOrderTone(StoreOrderStatus s) => switch (s) {
      StoreOrderStatus.paid => AppTone.success,
      StoreOrderStatus.pending => AppTone.warning,
      StoreOrderStatus.refunded => AppTone.info,
      _ => AppTone.danger,
    };

String storeMethodText(String m) => switch (m) {
      'points' => t('نقاط', 'Points'),
      'free' => t('بدون مقابل', 'No charge'),
      _ => t('بطاقة', 'Card'),
    };

/// My Library's body with plain values: tab 0 = the files, tab 1 = the purchase history.
class StoreLibraryView extends StatelessWidget {
  const StoreLibraryView({
    super.key,
    required this.tab,
    required this.items,
    required this.orders,
    this.courses = const [],
    this.filter = 0,
    this.onFilter,
    this.onOpenCourse,
    this.onTab,
    this.kept = const {},
    this.progress = const {},
    this.keepsFiles = true,
    this.loading = false,
    this.error,
    this.onRetry,
    this.onRefresh,
    this.onOpen,
    this.onDownloadAgain,
    this.onRemoveCopy,
    this.hero,
  });

  final int tab;
  final ValueChanged<int>? onTab;
  final List<StoreLibraryItem> items;
  final List<StoreOrder> orders;

  /// The courses the student is enrolled in: a book each, beside the store files.
  final List<StoreLibraryCourse> courses;

  /// 0 all, 1 books, 2 courses.
  final int filter;
  final ValueChanged<int>? onFilter;
  final ValueChanged<StoreLibraryCourse>? onOpenCourse;

  /// Items with a copy kept on this device.
  final Set<int> kept;

  /// Downloads in progress (0..1).
  final Map<int, double> progress;

  /// False on the web: nothing is kept; a PDF is read from memory, anything else opens by its link.
  final bool keepsFiles;
  final bool loading;
  final String? error;
  final VoidCallback? onRetry;
  final Future<void> Function()? onRefresh;
  final ValueChanged<StoreLibraryItem>? onOpen, onDownloadAgain, onRemoveCopy;

  /// The page's hero (Stu2Store screen=library); the card rides up over its edge. Null: the card alone.
  final Widget? hero;

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (loading && items.isEmpty && courses.isEmpty && orders.isEmpty) {
      body = const AppListSkeleton(items: 4, padding: EdgeInsets.zero);
    } else if (error != null) {
      body = AppErrorState(message: error, onRetry: onRetry);
    } else if (tab == 0) {
      final shownItems = filter == 2 ? const <StoreLibraryItem>[] : items;
      final shownCourses = filter == 1 ? const <StoreLibraryCourse>[] : courses;
      body = items.isEmpty && courses.isEmpty
          ? AppEmpty(
              key: const ValueKey('store.library.empty'),
              icon: Icons.local_library_rounded,
              title: t('مكتبتك فارغة', 'Your library is empty'),
              message: t('ما تشتريه من المتجر يظهر هنا.', 'What you buy in the store shows up here.'),
            )
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // the books standing on the shelf, then one row per file (the newest first, its Read is the hot one)
              if (items.isNotEmpty && courses.isNotEmpty) ...[
                _KindChips(filter: filter, onFilter: onFilter),
                const SizedBox(height: AppSpace.md),
              ],
              StoreSpineShelf(items: shownItems, courses: shownCourses, onOpen: (it) => onOpen?.call(it), onOpenCourse: (c) => onOpenCourse?.call(c)),
              const SizedBox(height: AppSpace.md),
              LayoutBuilder(builder: (context, box) {
                // wide: two rows side by side (Stu2Store screen=library on the web)
                final two = box.maxWidth >= Breakpoints.mobile;
                final w = two ? (box.maxWidth - AppSpace.sm) / 2 : box.maxWidth;
                return Wrap(spacing: AppSpace.sm, children: [
                  for (final (i, it) in shownItems.indexed) SizedBox(width: w, child: _ItemRow(item: it, view: this, first: i == 0)),
                  for (final cr in shownCourses) SizedBox(width: w, child: _CourseRow(course: cr, onOpen: () => onOpenCourse?.call(cr))),
                ]);
              }),
            ]);
    } else {
      body = orders.isEmpty
          ? AppEmpty(
              key: const ValueKey('store.history.empty'),
              icon: Icons.receipt_long_rounded,
              title: t('لا توجد مشتريات بعد', 'No purchases yet'),
            )
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, o) in orders.indexed) ...[
                if (i > 0) Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: context.colors.kit.line),
                _OrderRow(order: o),
              ],
            ]);
    }
    final card = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppTabs(
          expand: MediaQuery.sizeOf(context).width < Breakpoints.mobile,
          hug: MediaQuery.sizeOf(context).width >= Breakpoints.mobile,
          items: [
            AppTabItem('s7r_tab_files'.tr, count: items.isEmpty && courses.isEmpty ? null : items.length + courses.length),
            AppTabItem(t('المشتريات', 'Purchases'), count: orders.isEmpty ? null : orders.length),
          ],
          index: tab,
          onChanged: (i) => onTab?.call(i),
        ),
        const SizedBox(height: AppSpace.md),
        body,
      ]),
    );
    final h = hero;
    final list = ListView(
      padding: h == null ? const EdgeInsets.all(AppSpace.md) : const EdgeInsets.only(bottom: AppSpace.xl),
      children: [
        if (h == null)
          card
        else
          AppHeroOverlap(hero: h, body: Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.md), child: card)),
      ],
    );
    return onRefresh == null ? list : AppRefresh(onRefresh: onRefresh!, child: list);
  }
}

/// One owned file (Stu2Store screen=library): its cover, the title, "On your phone" and when it was last read or
/// bought, and ONE action pill on the end (Read, or Download for a file not kept yet; the newest file's is the hot
/// one). Download again and Remove from the device sit in the row's menu.
class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item, required this.view, this.first = false});

  final StoreLibraryItem item;
  final StoreLibraryView view;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final p = view.progress[item.itemId];
    final kept = view.kept.contains(item.itemId);
    final last = item.lastDownloadAt;
    final readable = item.isPdf;
    final label = readable && (kept || !view.keepsFiles)
        ? t('اقرأ', 'Read')
        : readable
            ? t('نزّله', 'Download')
            : t('افتح', 'Open');
    final meta = item.ownerName.isNotEmpty
        ? item.ownerName
        : appDigits([
            storeKindLabel(item.kind),
            if (item.pages != null && item.pages! > 0) storePagesText(item.pages!),
          ].join(t('، ', ', ')));
    final when = last != null
        ? t('قرأته ${_ago(last)}', 'Read ${_ago(last)}')
        : item.grantedAt != null
            ? t('اشتريته ${_ago(item.grantedAt!)}', 'Bought ${_ago(item.grantedAt!)}')
            : null;
    final busy = p != null;
    final action = first
        ? AppButton.hot(
            key: ValueKey('store.library.open.${item.itemId}'),
            label: label,
            size: AppButtonSize.sm,
            busy: busy,
            onPressed: busy ? null : () => view.onOpen?.call(item))
        : AppButton.secondary(
            key: ValueKey('store.library.open.${item.itemId}'),
            label: label,
            size: AppButtonSize.sm,
            busy: busy,
            onPressed: busy ? null : () => view.onOpen?.call(item));
    final more = readable && kept && view.keepsFiles && !busy;
    return Container(
      key: ValueKey('store.library.${item.itemId}'),
      margin: const EdgeInsets.only(bottom: AppSpace.sm),
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: c.inputBg.withValues(alpha: 0.5),
        borderRadius: AppRadius.cardAll,
        border: Border.all(color: k.line, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        LayoutBuilder(builder: (context, box) {
          // a narrow card (a small phone, large text) puts the action under the text instead of beside it
          final narrow = box.maxWidth < 240;
          final tools = Row(mainAxisSize: MainAxisSize.min, children: [
            action,
            if (more)
              PopupMenuButton<int>(
                tooltip: t('المزيد', 'More'),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 160),
                style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(AppSpace.lg, AppTouch.min)), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                icon: Icon(Icons.more_vert_rounded, size: AppIconSize.sm, color: c.textMedium),
                onSelected: (v) => v == 0 ? view.onDownloadAgain?.call(item) : view.onRemoveCopy?.call(item),
                itemBuilder: (_) => [
                  PopupMenuItem(value: 0, child: Text(t('نزّل من جديد', 'Download again'))),
                  PopupMenuItem(value: 1, child: Text(t('احذف من الجهاز', 'Remove from device'))),
                ],
              ),
          ]);
          final head = Row(children: [
            SizedBox(
              width: AppTouch.primary,
              height: AppTouch.primary * 4 / 3,
              child: StoreBookCover(item: storeItemOfLibrary(item), mini: true),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(fontWeight: FontWeight.w700)),
                Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                const SizedBox(height: AppSpace.xxs),
                Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  if (view.keepsFiles && kept)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
                      decoration: BoxDecoration(color: k.ok.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
                      child: Text(t('على هاتفك', 'On your phone'),
                          style: AppType.meta(context).copyWith(color: k.ok.ink, fontWeight: FontWeight.w600)),
                    ),
                  if (when != null) Text(appDigits(when), style: AppType.meta(context)),
                ]),
              ]),
            ),
            if (!narrow) ...[const SizedBox(width: AppSpace.xs), tools],
          ]);
          if (!narrow) return head;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            head,
            const SizedBox(height: AppSpace.sm),
            Align(alignment: AlignmentDirectional.centerEnd, child: tools),
          ]);
        }),
        if (p != null) ...[
          const SizedBox(height: AppSpace.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
                value: p > 0 ? p : null, minHeight: AppSpace.xxs, color: c.primary, backgroundColor: c.primaryTint),
          ),
        ],
      ]),
    );
  }
}

/// An enrolled course drawn as a book of My Library: plain values (the page maps a CourseModel into it).
class StoreLibraryCourse {
  const StoreLibraryCourse({required this.id, required this.title, this.teacher = '', this.toneKey = 'other', this.progress});

  factory StoreLibraryCourse.of(CourseModel c) {
    final ar = AppConfig.lang == 'ar';
    final title = (ar ? c.titleAr ?? c.titleEn : c.titleEn ?? c.titleAr) ?? '';
    return StoreLibraryCourse(
        id: c.id,
        title: title,
        teacher: c.org?.name ?? c.teacher?.name ?? '',
        toneKey: courseSubjectKeyOf(title),
        progress: c.progress);
  }

  final String id, title, teacher, toneKey;

  /// 0..100, null when the server sent none.
  final int? progress;
}

/// All / Books / Courses, only when the library holds both kinds.
class _KindChips extends StatelessWidget {
  const _KindChips({required this.filter, this.onFilter});

  final int filter;
  final ValueChanged<int>? onFilter;

  @override
  Widget build(BuildContext context) {
    final labels = ['sd_all'.tr, 's7r_kind_books'.tr, 's7r_kind_courses'.tr];
    return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
      for (final (i, l) in labels.indexed) AppChip(key: ValueKey('store.library.kind.$i'), label: l, selected: filter == i, onTap: () => onFilter?.call(i)),
    ]);
  }
}

/// An enrolled course in the library (Stu2Store `.st-file`): its book, the title, the teacher, the "Course" tag with the
/// progress, and ONE "Open" pill that opens the course page.
class _CourseRow extends StatelessWidget {
  const _CourseRow({required this.course, this.onOpen});

  final StoreLibraryCourse course;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final p = course.progress;
    return Container(
      key: ValueKey('store.library.course.${course.id}'),
      margin: const EdgeInsets.only(bottom: AppSpace.sm),
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: c.inputBg.withValues(alpha: 0.5),
        borderRadius: AppRadius.cardAll,
        border: Border.all(color: k.line, width: AppBorder.hairline),
      ),
      child: LayoutBuilder(builder: (context, box) {
        // a narrow card (a small phone, large text) puts the pill under the text, like the file rows
        final narrow = box.maxWidth < 240;
        final open = AppButton.secondary(key: ValueKey('store.library.course.open.${course.id}'), label: 's7r_open'.tr, size: AppButtonSize.sm, onPressed: onOpen);
        final head = Row(children: [
        CourseBookCover(toneKey: course.toneKey, label: '', width: AppTouch.primary, height: AppTouch.primary * 4 / 3),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(course.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
            if (course.teacher.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xxs),
              Text(course.teacher, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ],
            const SizedBox(height: AppSpace.xxs),
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
                decoration: BoxDecoration(color: k.primaryTone.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
                child: Text('s7r_course_tag'.tr, style: AppType.meta(context).copyWith(color: k.primaryTone.ink, fontWeight: FontWeight.w600)),
              ),
              if (p != null) Text(appPercent(p), style: AppType.meta(context)),
            ]),
          ]),
        ),
        if (!narrow) ...[const SizedBox(width: AppSpace.xs), open],
        ]);
        if (!narrow) return head;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          head,
          const SizedBox(height: AppSpace.sm),
          Align(alignment: AlignmentDirectional.centerEnd, child: open),
        ]);
      }),
    );
  }
}

/// The hero's four figures (Stu2Store screen=library): files owned, files kept on this device, their size, purchases.
List<AppHeroStat> storeLibraryStats(List<StoreLibraryItem> items, Set<int> kept, int orders, {int courses = 0}) {
  final bytes = items.fold<int>(0, (a, i) => a + i.fileSize);
  return [
      AppHeroStat(value: appNumber(items.length + courses), label: 's7r_stat_items'.tr),
      AppHeroStat(value: appNumber(items.where((i) => kept.contains(i.itemId)).length), label: 's7r_stat_device'.tr),
      // only courses, no files: no size to show
      if (bytes > 0) AppHeroStat(value: appDigits(storeSizeText(bytes)), label: 's7r_stat_space'.tr),
      AppHeroStat(value: appNumber(orders), label: 's7r_stat_orders'.tr),
    ];
}

/// A library item as a [StoreItem], only to reuse the store's drawn cover and its subject colours.
StoreItem storeItemOfLibrary(StoreLibraryItem it) => StoreItem.fromJson({
      'id': it.itemId,
      'kind': it.kind,
      'title_ar': it.titleAr,
      'title_en': it.titleEn,
      'cover_url': it.coverUrl,
    });

/// The books standing as spines on a wooden shelf (Stu2Store `.st-shelf` / `.st-sp`): the title runs down each spine,
/// in the item's subject colour; a tap opens the book. Scrolls sideways when the spines outgrow the plank.
class StoreSpineShelf extends StatelessWidget {
  const StoreSpineShelf({super.key, required this.items, this.courses = const [], this.onOpen, this.onOpenCourse});

  final List<StoreLibraryItem> items;
  final List<StoreLibraryCourse> courses;
  final ValueChanged<StoreLibraryItem>? onOpen;
  final ValueChanged<StoreLibraryCourse>? onOpenCourse;

  static const double _plank = 12, _height = 128, _spine = 46;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wood = c.kit.warmTone;
    return Container(
      key: const ValueKey('store.library.shelf'),
      height: _height + _plank,
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [
          Color.lerp(wood.tint, c.kit.track, .5)!,
          Color.alphaBlend(wood.color.withValues(alpha: .10), Color.lerp(wood.tint, c.kit.track, .5)!),
        ]),
        border: Border(bottom: BorderSide(color: Color.lerp(wood.color, wood.ink, .5)!, width: _plank)),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.tile), bottom: Radius.circular(AppSpace.xxs)),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
        itemCount: items.length + courses.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpace.xs),
        itemBuilder: (context, i) {
          final course = i >= items.length ? courses[i - items.length] : null;
          final it = course == null ? items[i] : null;
          final String title;
          final Color color, fg;
          final int id;
          if (course != null) {
            final sj = c.kit.subject(course.toneKey);
            (title, color, fg, id) = (course.title, sj.tone.color, sj.fg, course.id.hashCode.abs());
          } else {
            final cc = storeCoverColors(context, storeItemOfLibrary(it!));
            (title, color, fg, id) = (storeCoverTitle(it.title), cc.color, cc.fg, it.itemId);
          }
          // the spines differ a little in height, like real books
          final h = _height - AppSpace.sm - (id * 7 % 4) * AppSpace.xs;
          return Align(
            alignment: Alignment.bottomCenter,
            child: Semantics(
              button: true,
              label: title,
              child: InkWell(
                onTap: course != null ? () => onOpenCourse?.call(course) : () => onOpen?.call(it!),
                borderRadius: BorderRadius.circular(AppRadius.chip),
                child: Container(
                  width: _spine,
                  height: h,
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(AppSpace.xxs), bottom: Radius.circular(AppBorder.focus)),
                    boxShadow: AppElevation.of(context, 1),
                  ),
                  child: ExcludeSemantics(
                    child: RotatedBox(
                      quarterTurns: 1,
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.meta(context).copyWith(color: fg, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// "today", "yesterday" or the date.
String _ago(DateTime at) {
  final now = DateTime.now();
  final local = at.toLocal();
  final days = DateTime(now.year, now.month, now.day).difference(DateTime(local.year, local.month, local.day)).inDays;
  if (days <= 0) return t('اليوم', 'today');
  if (days == 1) return t('أمس', 'yesterday');
  return AppTime.date(at, pattern: local.year == now.year ? 'd MMMM' : 'd MMMM y');
}

/// One purchase (Stu2Store tab=orders): what was bought and the date with the status pill under it on the start,
/// how it was paid and the amount on the end.
class _OrderRow extends StatelessWidget {
  const _OrderRow({required this.order});

  final StoreOrder order;

  @override
  Widget build(BuildContext context) {
    final o = order;
    final when = o.paidAt ?? o.createdAt;
    final amount = o.method == 'points' && o.pointsSpent != null
        ? t('${o.pointsSpent} نقطة', '${o.pointsSpent} points')
        : storeShortMoney(o.total, o.currency);
    final title = o.items.isEmpty ? '${t('طلب', 'Order')} #${o.id}' : o.items.map((l) => l.title).join(' + ');
    return Padding(
      key: ValueKey('store.order.${o.id}'),
      padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(fontWeight: FontWeight.w700)),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (when != null) Text(appDigits(AppTime.date(when, pattern: when.year == DateTime.now().year ? 'd MMMM' : 'd MMMM y')), style: AppType.meta(context)),
              const SizedBox(height: AppSpace.xxs),
              AppStatusBadge(label: storeOrderStatusText(o.status), tone: storeOrderTone(o.status), dense: true),
            ]),
          ),
          const SizedBox(width: AppSpace.sm),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(storeMethodText(o.method), style: AppType.meta(context)),
            const SizedBox(height: AppSpace.xxs),
            Text(appDigits(amount), style: AppType.bodyStrong(context).copyWith(fontWeight: FontWeight.w800), textAlign: TextAlign.end),
          ]),
        ]),
        if (o.method != 'points' && o.vatAmount > 0) ...[
          const SizedBox(height: AppSpace.xxs),
          Text('${t('منها ضريبة', 'incl. VAT')} ${storeMoney(o.vatAmount, o.currency)}', style: AppType.meta(context)),
        ],
        if (o.failureCode != null && o.status != StoreOrderStatus.paid) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(storeFailureText(o.failureCode), style: AppType.meta(context)),
        ],
      ]),
    );
  }
}
