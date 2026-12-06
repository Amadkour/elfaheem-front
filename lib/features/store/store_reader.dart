// lib/features/store/store_reader.dart — the in-app reader of a bought PDF (D-1333), opened as a real book (D-1926).
//
// The bytes stay in memory only: a phone or a desktop decrypts its kept copy (StoreVault.read), the web fetches the
// single-use link into memory (store_fetch.dart) and keeps nothing. pdfrx renders the pages to images at screen
// size (StoreBookPages: only the pages around the reader are kept) and BookFlipView (lib/design/book/) shows them as
// a book: the hard cover opens on its hinge, pages curl from the corner, a spread on wide windows. While the page is
// open the window is protected through ScreenSecurity.protect(owner) / release(owner) (D-083: never the plugin
// itself, so another protected screen keeps its protection and a screen share keeps this area black).
//
// Entry point for every caller (My Library, the shelves): StoreReaderPage(itemId:, title:, load:, rtl:).
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/core/screen_security.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/config/app_config.dart' show AppConfig, Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/book/book_flip_view.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/store/store_book_pages.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

/// Which way a store book turns, from its titles: only an Arabic title = an Arabic book (right to left), only an
/// English one = left to right, both = null (the app's language decides).
bool? storeBookRtl(String titleAr, String titleEn) {
  final ar = titleAr.trim().isNotEmpty, en = titleEn.trim().isNotEmpty;
  if (ar == en) return null;
  return ar;
}

class StoreReaderPage extends StatefulWidget {
  const StoreReaderPage({super.key, required this.itemId, required this.title, required this.load, this.rtl});

  final int itemId;
  final String title;

  /// The plain bytes (StoreVault.instance.read, or the web's storeFetchBytes).
  final Future<Uint8List> Function() load;

  /// The book's direction: true = an Arabic book (turns right to left); null = the app's language.
  final bool? rtl;

  @override
  State<StoreReaderPage> createState() => _StoreReaderPageState();
}

class _StoreReaderPageState extends State<StoreReaderPage> {
  StoreBookPages? _pages;
  String? _error;
  final BookFlipController _book = BookFlipController();
  int _page = 0;

  bool get _rtl => widget.rtl ?? AppConfig.lang == 'ar';

  @override
  void initState() {
    super.initState();
    ScreenSecurity.instance.protect(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  @override
  void dispose() {
    ScreenSecurity.instance.release(this);
    _pages?.dispose();
    _pages = null;
    super.dispose();
  }

  Future<void> _open() async {
    if (!mounted) return;
    setState(() => _error = null);
    final paper = BookStyle.of(context).paper;
    try {
      final b = await widget.load();
      final pages = await StoreBookPages.open(b, sourceName: 'store-${widget.itemId}', paper: paper);
      if (!mounted) {
        pages.dispose();
        return;
      }
      _pages?.dispose();
      setState(() => _pages = pages..focus(_around(0, pages.count)));
    } catch (_) {
      if (mounted) {
        setState(() => _error = t('تعذّر فتح الملف. نزّله من جديد من «مكتبتي».', 'The file could not be opened. Download it again from My Library.'));
      }
    }
  }

  /// The pages worth keeping rendered around [page]: the spread before, this one and the two after, and the cover.
  static Set<int> _around(int page, int count) =>
      {0, for (var p = math.max(0, page - 3); p <= math.min(count - 1, page + 4); p++) p};

  void _onPage(int page) {
    final pages = _pages;
    if (pages == null || !mounted) return;
    pages.focus(_around(page, pages.count));
    setState(() => _page = page);
  }

  @override
  Widget build(BuildContext context) {
    final pages = _pages;
    final c = context.colors;
    return SdArea(area: AppArea.store, child: BasePage(
      appBar: ScreenAppBar(title: widget.title, compact: true),
      child: SafeArea(
        child: _error != null
            ? AppErrorState(message: _error, onRetry: _open)
            : pages == null
                ? const AppListSkeleton(items: 4, withAvatar: false)
                // Stu2Store `screen=reader`: the book on a dark reading surface, "صفحة ١٢ من ٨٦" and the read
                // share in a slim bar under it
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(
                      // the reading surface: a slate a step lighter than the bars (Stu2Store `.st-rd-wrap`)
                      child: ColoredBox(
                        color: Color.alphaBlend(c.onHero.withValues(alpha: .07), c.kit.deep),
                        child: BookFlipView(
                        key: ValueKey('store.reader.book.${widget.itemId}'),
                        pageCount: pages.count,
                        pageAspect: pages.aspect,
                        rtl: _rtl,
                        controller: _book,
                        onPageChanged: _onPage,
                        pageBuilder: (_, i) => StoreBookPage(pages: pages, page: i),
                        zoomBuilder: (_, i) => StoreBookPage(pages: pages, page: i, sharpness: 2),
                        ),
                      ),
                    ),
                    StoreReaderBar(
                      page: _page + 1,
                      pages: pages.count,
                      rtl: _rtl,
                      onPrevious: _book.previous,
                      onNext: _book.next,
                    ),
                  ]),
      ),
    ));
  }
}

/// The reader's foot: back / forward, "صفحة ١٢ من ٨٦", the read share drawn as a bar in the area's gradient, and the
/// percent. The arrows follow the book, not the screen ([rtl]: forward is to the left).
class StoreReaderBar extends StatelessWidget {
  const StoreReaderBar({super.key, required this.page, required this.pages, this.rtl, this.onPrevious, this.onNext});

  final int page, pages;
  final bool? rtl;
  final VoidCallback? onPrevious, onNext;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final share = pages <= 0 ? 0.0 : (page / pages).clamp(0.0, 1.0);
    final bookDir = (rtl ?? AppConfig.lang == 'ar') ? TextDirection.rtl : TextDirection.ltr;
    Widget arrow(IconData icon, String tip, VoidCallback on) => Directionality(
          textDirection: bookDir,
          child: AppIconButton(icon: icon, tooltip: tip, onHero: true, onPressed: on),
        );
    return ColoredBox(
      color: c.kit.deep,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
          child: Directionality(
            textDirection: bookDir,
            child: Row(children: [
              if (onPrevious != null) arrow(Icons.arrow_back_rounded, 'book_prev'.tr, onPrevious!),
              const SizedBox(width: AppSpace.xxs),
              Flexible(
                child: Text(appDigits('sd_reader_page'.tr.replaceAll('{n}', '$page').replaceAll('{of}', '$pages')),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.onHero)),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: AppProgressBar(value: share, max: 1)),
              const SizedBox(width: AppSpace.sm),
              Text(appDigits('${(share * 100).round()}%'), style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
              if (onNext != null) ...[
                const SizedBox(width: AppSpace.xxs),
                arrow(Icons.arrow_forward_rounded, 'book_next'.tr, onNext!),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
