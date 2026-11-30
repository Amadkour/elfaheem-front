// lib/features/store/store_book_pages.dart — a bought PDF's pages as images for the book reader (D-1926).
//
// pdfrx opens the plain bytes (in memory only) and renders a page at the size it is drawn (× the device pixel ratio,
// capped), one at a time. Only the pages around the reader are kept: [focus] drops the rest, so a long book holds a
// handful of images however far it is read. Works on the web too (pdfrx's PDFium WASM ships in its own assets).
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:pdfrx/pdfrx.dart';

class StoreBookPages extends ChangeNotifier {
  StoreBookPages._(this._doc, this.aspect, this.paper);

  /// Opens [bytes]; [paper] is what a transparent page is printed on.
  static Future<StoreBookPages> open(Uint8List bytes, {required String sourceName, required Color paper}) async {
    await pdfrxFlutterInitialize();
    final doc = await PdfDocument.openData(bytes, sourceName: sourceName);
    if (doc.pages.isEmpty) {
      await doc.dispose();
      throw StateError('empty');
    }
    // the pages inside set the book's shape (a cover is often a little different)
    final p = doc.pages.length > 1 ? doc.pages[1] : doc.pages.first;
    return StoreBookPages._(doc, p.height <= 0 ? 0.707 : p.width / p.height, paper);
  }

  /// The largest side a page is rendered at, in pixels (a zoomed page at most this sharp).
  static const int maxPixels = 2600;

  final PdfDocument _doc;
  final double aspect;
  final Color paper;

  final Map<int, ui.Image> _images = {};
  final Map<int, int> _widths = {};
  final Map<int, int> _wanted = {};
  final Set<int> _keep = {};
  bool _busy = false, _closed = false;

  int get count => _doc.pages.length;

  /// The best image of [page] so far; asks for one [pixelWidth] wide when it has none that sharp.
  ui.Image? image(int page, int pixelWidth) {
    if (page < 0 || page >= count) return null;
    final want = math.min(pixelWidth, maxPixels);
    if ((_widths[page] ?? 0) < want * 0.9 && (_wanted[page] ?? 0) < want) {
      _wanted[page] = want;
      _pump();
    }
    return _images[page];
  }

  /// Keeps only these pages (the ones around the reader); the others' images are freed.
  void focus(Iterable<int> pages) {
    _keep
      ..clear()
      ..addAll(pages);
    for (final p in _images.keys.where((p) => !_keep.contains(p)).toList()) {
      _images.remove(p)?.dispose();
      _widths.remove(p);
    }
    _wanted.removeWhere((p, _) => !_keep.contains(p));
  }

  Future<void> _pump() async {
    if (_busy) return;
    _busy = true;
    try {
      while (!_closed && _wanted.isNotEmpty) {
        final page = _wanted.keys.first;
        final w = _wanted.remove(page)!;
        final pg = _doc.pages[page];
        final h = (w * pg.height / math.max(1.0, pg.width)).round();
        ui.Image? img;
        try {
          img = await pg.renderForDisplay(
            fullWidth: w.toDouble(),
            fullHeight: h.toDouble(),
            backgroundColor: paper.toARGB32(),
          );
        } catch (_) {
          img = null;
        }
        if (img == null) continue;
        if (_closed || _keep.isNotEmpty && !_keep.contains(page)) {
          img.dispose();
          continue;
        }
        _images.remove(page)?.dispose();
        _images[page] = img;
        _widths[page] = w;
        notifyListeners();
      }
    } finally {
      _busy = false;
    }
  }

  @override
  void dispose() {
    _closed = true;
    for (final i in _images.values) {
      i.dispose();
    }
    _images.clear();
    _doc.dispose();
    super.dispose();
  }
}

/// One page of [pages] drawn at the size it is given (paper until its image arrives).
class StoreBookPage extends StatelessWidget {
  const StoreBookPage({super.key, required this.pages, required this.page, this.sharpness = 1});

  final StoreBookPages pages;
  final int page;

  /// Renders this many times sharper than the box (a zoomed page).
  final double sharpness;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
    return LayoutBuilder(builder: (context, box) {
      final px = (box.maxWidth.isFinite ? box.maxWidth : 0) * dpr * sharpness;
      return ListenableBuilder(
        listenable: pages,
        builder: (context, _) {
          final img = pages.image(page, px.ceil());
          return img == null ? const SizedBox.expand() : RawImage(image: img, fit: BoxFit.fill);
        },
      );
    });
  }
}
