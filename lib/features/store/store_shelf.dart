// lib/features/store/store_shelf.dart — the book shelves (D-1925): store items drawn as real books standing on a
// shelf, on the student home ("My library", the person's newest owned items) and on the course page ("The
// teacher's books for this course").
//
//   StoreBookShelf      plain values: the books on one plank, scrolling sideways when they don't fit. Each book is a
//                       cover with its spine on the reading start (Arabic books bind on the right), a crease and a
//                       soft gloss; under a mouse, on a press or a keyboard focus it lifts and turns a little on its
//                       spine (instant under Reduce motion). An owned book on a course shelf wears a small check.
//   homeLibraryBooks    /me/home's `library` block → the shelf's books (no request of its own: the home stays ONE call)
//   CourseBookShelf     the course page's card: loads GET /api/v1/store/courses/{id}/items once per course and
//                       draws nothing while loading, on a failure, when empty or with the store switched off.
//   openStoreShelfBook  an owned book opens the library's way (openStoreLibraryItem: the reader), any other the
//                       item page.
// Layout test: test/ui/store_shelf_layout_test.dart; renders: test/visual/store_shelf_golden_test.dart.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/course_list_card.dart' show CourseCoverArt;
import 'package:flutter_education_app/features/store/store_api.dart';
import 'package:flutter_education_app/features/store/store_checkout.dart' show StoreLibraryBus;
import 'package:flutter_education_app/features/store/store_item_page.dart';
import 'package:flutter_education_app/features/store/store_library.dart';
import 'package:flutter_education_app/features/store/store_models.dart';
import 'package:flutter_education_app/utils/widget/app_network_image.dart';

/// The thin gap between a shelf item's ring and its picture.
const double _ringGap = AppSpace.xxs / 2;

/// One book on a shelf: an owned library item ([library]) or a store card ([item]).
class StoreShelfBook {
  const StoreShelfBook({required this.id, required this.title, this.coverUrl = '', this.owned = false, this.library, this.item});

  factory StoreShelfBook.fromLibrary(StoreLibraryItem it) =>
      StoreShelfBook(id: it.itemId, title: it.title, coverUrl: it.coverUrl, owned: true, library: it);

  factory StoreShelfBook.fromItem(StoreItem it) =>
      StoreShelfBook(id: it.id, title: it.title, coverUrl: it.coverUrl, owned: it.owned, item: it);

  final int id;
  final String title, coverUrl;
  final bool owned;
  final StoreLibraryItem? library;
  final StoreItem? item;
}

/// /me/home's `library` block (newest first, at most 8) as the shelf's books.
List<StoreShelfBook> homeLibraryBooks(List<Map<String, dynamic>> raw) => [
      for (final m in raw)
        if (StoreLibraryItem.fromHome(m) case final it when it.itemId > 0) StoreShelfBook.fromLibrary(it),
    ];

/// Opens a shelf's book: owned → the reader ([openStoreLibraryItem]), else the store's item page.
Future<void> openStoreShelfBook(BuildContext context, StoreShelfBook b, {StoreApi? api}) async {
  if (b.owned) {
    final lib = b.library ?? (b.item != null ? StoreLibraryItem.fromItem(b.item!) : null);
    if (lib != null) return openStoreLibraryItem(context, lib, api: api);
  }
  await Navigator.of(context).push(MaterialPageRoute<void>(
    settings: RouteSettings(name: '/store/${b.id}'),
    builder: (_) => StoreItemPage(itemId: b.id, initial: b.item, api: api),
  ));
}

/// The books on one plank (plain values). Phones get slimmer books; past [wideAt] they grow and spread.
class StoreBookShelf extends StatelessWidget {
  const StoreBookShelf({super.key, required this.books, this.onOpen, this.showOwned = false});

  final List<StoreShelfBook> books;
  final ValueChanged<StoreShelfBook>? onOpen;

  /// Mark the owned books (a course shelf; the home's are all owned).
  final bool showOwned;

  /// From this width the books grow.
  static const double wideAt = AppDashSize.courseTile * 3;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= wideAt;
      final w = wide ? AppTouch.primary * 2 : AppTouch.primary * 1.625;
      final h = w * 1.5;
      final gap = wide ? AppSpace.lg : AppSpace.md;
      // the books stand a hair into the plank, so they rest on it instead of floating above it
      final rest = h - AppSpace.xxs;
      final row = Padding(
        padding: EdgeInsets.symmetric(horizontal: gap),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < books.length; i++) ...[
              if (i > 0) SizedBox(width: gap),
              SizedBox(
                width: w,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  _ShelfBook(
                    key: ValueKey('store.shelf.${books[i].id}'),
                    book: books[i],
                    width: w,
                    height: h,
                    showOwned: showOwned,
                    onTap: onOpen == null ? null : () => onOpen!(books[i]),
                  ),
                  const SizedBox(height: _Plank.depth + AppSpace.xs),
                  Text(
                    books[i].title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: AppType.meta(context).copyWith(color: context.colors.textDark),
                  ),
                ]),
              ),
            ],
          ],
        ),
      );
      final shelf = ConstrainedBox(
        constraints: BoxConstraints(minWidth: box.maxWidth),
        child: Stack(children: [
          PositionedDirectional(start: 0, end: 0, top: rest, height: _Plank.depth, child: const _Plank()),
          // a little air above the books, so a lifted book is never clipped by the scroller
          Padding(padding: const EdgeInsets.only(top: AppSpace.xs), child: row),
        ]),
      );
      // home v2: never a plank alone. The shelf stands in its case: a back panel, a top board and two posts in the
      // bookcase's wood, around the books only (the titles stay under the case, on the card)
      final wood = context.colors.kit.wood;
      return CustomPaint(
        painter: _CasePainter(wood: wood, height: rest + _Plank.depth, front: false),
        foregroundPainter: _CasePainter(wood: wood, height: rest + _Plank.depth, front: true),
        child: AppHScroll(padding: EdgeInsets.zero, thumbVisibility: false, child: shelf),
      );
    });
  }
}

/// The case around a [StoreBookShelf]: behind the books its back panel ([front] false), over them the top board and
/// the two posts ([front] true), so a book scrolled to the edge passes behind a post.
class _CasePainter extends CustomPainter {
  const _CasePainter({required this.wood, required this.height, required this.front});

  final ({Color a, Color b, Color edge, Color light, Color dark}) wood;
  final double height;
  final bool front;

  static const double board = AppSpace.xs;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Rect.fromLTWH(0, 0, size.width, height);
    if (!front) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(AppSpace.xxs)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(wood.light, wood.a, .25)!, Color.lerp(wood.light, wood.a, .6)!],
          ).createShader(box),
      );
      return;
    }
    final frame = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [wood.edge, Color.lerp(wood.edge, wood.dark, .55)!],
      ).createShader(box);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, board), frame);
    canvas.drawRect(Rect.fromLTWH(0, 0, board, height), frame);
    canvas.drawRect(Rect.fromLTWH(size.width - board, 0, board, height), frame);
    // a lit arris under the top board
    canvas.drawRect(Rect.fromLTWH(board, board, size.width - 2 * board, AppBorder.hairline), Paint()..color = wood.light.withValues(alpha: .5));
  }

  @override
  bool shouldRepaint(_CasePainter old) => old.wood != wood || old.height != height || old.front != front;
}

/// The plank: a lit top face over a darker front edge, casting a soft shadow on the card.
class _Plank extends StatelessWidget {
  const _Plank();

  static const double depth = AppSpace.sm + AppSpace.xxs;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSpace.xxs),
        boxShadow: AppElevation.of(context, 2),
        // the bookcase's wood (home v2): a lit top face over a darker front edge
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [c.kit.wood.light, c.kit.wood.edge, c.kit.wood.dark],
          stops: const [0, 0.3, 1],
        ),
        border: Border(top: BorderSide(color: c.kit.wood.light, width: AppBorder.hairline)),
      ),
    );
  }
}

class _ShelfBook extends StatefulWidget {
  const _ShelfBook({super.key, required this.book, required this.width, required this.height, this.showOwned = false, this.onTap});

  final StoreShelfBook book;
  final double width, height;
  final bool showOwned;
  final VoidCallback? onTap;

  @override
  State<_ShelfBook> createState() => _ShelfBookState();
}

class _ShelfBookState extends State<_ShelfBook> {
  bool _hover = false, _press = false, _focus = false;

  void _set(void Function() f) {
    if (mounted) setState(f);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final b = widget.book;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final up = _hover || _press || _focus;
    // the spine is on the reading start: the book turns on it, its free edge coming toward the reader
    final turn = (rtl ? 1 : -1) * math.pi / 14;
    final spine = math.max(AppSpace.xs, widget.width * 0.09);
    const corner = Radius.circular(AppSpace.xxs);
    const bind = Radius.circular(AppBorder.strong);
    final radius = BorderRadiusDirectional.only(topStart: bind, bottomStart: bind, topEnd: corner, bottomEnd: corner)
        .resolve(Directionality.of(context));
    final cover = b.coverUrl.isEmpty
        ? CourseCoverArt(seed: b.id, label: b.title, toneKey: b.title, width: widget.width, height: widget.height)
        : AppNetworkImage(url: b.coverUrl, width: widget.width, height: widget.height, fit: BoxFit.cover);
    final face = DecoratedBox(
      decoration: BoxDecoration(borderRadius: radius, boxShadow: AppElevation.of(context, up ? 3 : 2)),
      child: ClipRRect(
        borderRadius: radius,
        child: SizedBox(
          width: widget.width,
          height: widget.height,
          child: Stack(fit: StackFit.expand, children: [
            ExcludeSemantics(child: cover),
            // the spine: a shade at the binding, a lit ridge, then the crease where the cover folds
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: spine * 1.6,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.centerStart.resolve(Directionality.of(context)),
                    end: AlignmentDirectional.centerEnd.resolve(Directionality.of(context)),
                    colors: [
                      c.shadowTone.withValues(alpha: 0.42),
                      c.onHero.withValues(alpha: 0.16),
                      c.shadowTone.withValues(alpha: 0.24),
                      c.shadowTone.withValues(alpha: 0),
                    ],
                    stops: const [0, 0.3, 0.62, 1],
                  ),
                ),
              ),
            ),
            // a soft gloss across the cover
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [c.onHero.withValues(alpha: 0.14), c.onHero.withValues(alpha: 0), c.shadowTone.withValues(alpha: 0.12)],
                  stops: const [0, 0.45, 1],
                ),
              ),
            ),
            if (widget.showOwned && b.owned)
              PositionedDirectional(
                top: AppSpace.xxs,
                end: AppSpace.xxs,
                child: Container(
                  padding: const EdgeInsets.all(_ringGap),
                  decoration: BoxDecoration(color: c.success, shape: BoxShape.circle, border: Border.all(color: c.onHero, width: AppBorder.strong)),
                  child: Icon(Icons.check_rounded, size: AppIconSize.xs, color: c.onHero),
                ),
              ),
          ]),
        ),
      ),
    );
    final motion = AppMotion.of(context);
    final turned = TweenAnimationBuilder<double>(
      tween: Tween(end: up ? 1 : 0),
      duration: motion.base,
      curve: AppMotion.curve,
      child: face,
      builder: (context, v, child) => Transform(
        alignment: AlignmentDirectional.centerStart.resolve(Directionality.of(context)),
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0015)
          ..translateByDouble(0, -AppSpace.xs * v, 0, 1)
          ..rotateY(turn * v),
        child: child,
      ),
    );
    final label = [
      b.title,
      if (widget.showOwned && b.owned) 'store_shelf_owned'.tr,
    ].join(' · ');
    return Semantics(
      button: widget.onTap != null,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: widget.onTap,
        onHover: (v) => _set(() => _hover = v),
        onHighlightChanged: (v) => _set(() => _press = v),
        onFocusChange: (v) => _set(() => _focus = v),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        borderRadius: radius,
        child: Tooltip(message: b.title, child: turned),
      ),
    );
  }
}

/// "The teacher's books for this course" on the course page (D-1925). Loads once per course and page visit; draws
/// nothing until there is at least one book (and nothing with the store switched off).
class CourseBookShelf extends StatefulWidget {
  const CourseBookShelf({super.key, required this.courseId, this.api, this.padding = EdgeInsets.zero});

  final int courseId;
  final StoreApi? api;
  final EdgeInsetsGeometry padding;

  @override
  State<CourseBookShelf> createState() => _CourseBookShelfState();
}

class _CourseBookShelfState extends State<CourseBookShelf> {
  /// One answer per course for the app's run: a tab switch or a rebuild never asks again.
  static final Map<int, List<StoreItem>> _cache = {};

  late final StoreApi _api = widget.api ?? StoreApi();
  List<StoreItem> _items = const [];

  @override
  void initState() {
    super.initState();
    _items = _cache[widget.courseId] ?? const [];
    if (!storeOff()) _load();
    StoreLibraryBus.revision.addListener(_load);
  }

  @override
  void dispose() {
    StoreLibraryBus.revision.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final items = await _api.courseItems(widget.courseId);
      _cache[widget.courseId] = items;
      if (mounted) setState(() => _items = items);
    } catch (_) {
      // a hint on the page: a failure draws nothing
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty || storeOff()) return const SizedBox.shrink();
    return Padding(
      padding: widget.padding,
      child: CourseBookShelfCard(
        books: [for (final it in _items) StoreShelfBook.fromItem(it)],
        onOpen: (b) => openStoreShelfBook(context, b, api: _api),
      ),
    );
  }
}

/// The course shelf's card (plain values): the head and the shelf.
class CourseBookShelfCard extends StatelessWidget {
  const CourseBookShelfCard({super.key, required this.books, this.onOpen});

  final List<StoreShelfBook> books;
  final ValueChanged<StoreShelfBook>? onOpen;

  @override
  Widget build(BuildContext context) => AppSectionCard(
        key: const ValueKey('store.course_shelf'),
        title: 'store_course_shelf'.tr,
        subtitle: 'store_course_shelf_d'.tr,
        child: StoreBookShelf(books: books, onOpen: onOpen, showOwned: true),
      );
}
