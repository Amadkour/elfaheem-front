// lib/features/teachers/admin_doc_viewer.dart — ADMIN / SUPER ADMIN: a teacher's document opened inside the app
// (V5 T5).
//
//   GET /api/v1/admin/teachers/{uid}/documents/{id}/url   a short-lived signed link (audited by the server)
//
// The link is fetched into memory (storeFetchBytes, the store reader's own fetch) and nothing is written to disk: an
// image is drawn with pinch / wheel zoom, a PDF goes through pdfrx (StoreBookPages, the same renderer as the store's
// book reader) one page at a time with zoom, only the pages around the one on screen kept. Closing the page drops
// the bytes. "Open outside" stays for a file the viewer cannot draw.
//
//   AdminDocViewerPage  fetches and shows one document
//   AdminDocView        the plain-values body (bytes or a PDF's pages, progress, error): what the layout test draws
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/share/external_link.dart' show openExternalLink;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/store/store_book_pages.dart';
import 'package:flutter_education_app/features/store/store_fetch.dart' show storeFetchBytes;
import 'package:flutter_education_app/features/teachers/teachers_api.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

/// Opens one document of a teacher in the in-app viewer.
Future<void> openTeacherDocViewer(BuildContext context, {required TeachersApi api, required int teacherId, required int docId, required String fileName, required bool isPdf}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
      settings: RouteSettings(name: '/admin/teachers/$teacherId/documents/$docId'),
      builder: (_) => AdminDocViewerPage(
        title: fileName,
        isPdf: isPdf,
        link: () => api.documentUrl(teacherId, docId),
      ),
    ));

class AdminDocViewerPage extends StatefulWidget {
  const AdminDocViewerPage({super.key, required this.title, required this.isPdf, required this.link});

  final String title;
  final bool isPdf;

  /// Asks the server for a fresh signed link (each opening is audited; a link lives about a minute).
  final Future<String> Function() link;

  @override
  State<AdminDocViewerPage> createState() => _AdminDocViewerPageState();
}

class _AdminDocViewerPageState extends State<AdminDocViewerPage> {
  Uint8List? _bytes;
  StoreBookPages? _pages;
  double? _progress;
  String? _error;
  String? _url;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _pages?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    _pages?.dispose();
    setState(() {
      _bytes = null;
      _pages = null;
      _progress = 0;
      _error = null;
    });
    try {
      final url = await widget.link();
      if (url.isEmpty) throw StateError('no url');
      _url = url;
      final b = await storeFetchBytes(Uri.parse(url), onProgress: (p) {
        if (mounted) setState(() => _progress = p);
      });
      if (!mounted) return;
      if (widget.isPdf) {
        final paper = context.colors.cardBg;
        final pages = await StoreBookPages.open(b, sourceName: 'teacher-doc-${widget.title.hashCode}', paper: paper);
        if (!mounted) {
          pages.dispose();
          return;
        }
        setState(() {
          _pages = pages;
          _progress = null;
        });
      } else {
        setState(() {
          _bytes = b;
          _progress = null;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _progress = null;
        _error = e is StateError ? t('تعذّر فتح المستند', 'Could not open the document') : teachersErrorText(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) => BasePage(
        appBar: AppHeader(
          title: widget.title.isEmpty ? t('مستند', 'Document') : widget.title,
          actions: [
            if (_url != null)
              AppIconButton(
                key: const ValueKey('doc.viewer.outside'),
                icon: Icons.open_in_new_rounded,
                tooltip: t('افتح خارج التطبيق', 'Open outside the app'),
                onPressed: () async {
                  // the first link may have lived its minute: ask for a fresh one
                  try {
                    final u = await widget.link();
                    if (u.isNotEmpty) await openExternalLink(u);
                  } catch (e) {
                    showAppNotice(teachersErrorText(e), error: true);
                  }
                },
              ),
          ],
        ),
        child: SafeArea(
          child: AdminDocView(
            fileName: widget.title,
            isPdf: widget.isPdf,
            bytes: _bytes,
            pages: _pages,
            progress: _progress,
            error: _error,
            onRetry: _load,
          ),
        ),
      );
}

/// The viewer's body from plain values: the error, the download's progress, the image with zoom or the PDF's pages.
class AdminDocView extends StatefulWidget {
  const AdminDocView({super.key, required this.fileName, required this.isPdf, this.bytes, this.pages, this.progress, this.error, this.onRetry});

  final String fileName;
  final bool isPdf;
  final Uint8List? bytes;
  final StoreBookPages? pages;

  /// 0..1 while the file downloads (null when not downloading).
  final double? progress;
  final String? error;
  final VoidCallback? onRetry;

  @override
  State<AdminDocView> createState() => _AdminDocViewState();
}

class _AdminDocViewState extends State<AdminDocView> {
  final _pager = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  void _go(int to) {
    final n = widget.pages?.count ?? 0;
    if (to < 0 || to >= n) return;
    unawaited(_pager.animateToPage(to, duration: AppMotion.of(context).base, curve: Curves.easeOutCubic));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (widget.error != null) {
      return Center(child: AppErrorState(message: widget.error, onRetry: widget.onRetry));
    }
    final pages = widget.pages;
    final bytes = widget.bytes;
    if (pages == null && bytes == null) {
      final p = widget.progress ?? 0;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(widget.isPdf ? Icons.picture_as_pdf_rounded : Icons.image_rounded, size: AppIconSize.xl, color: c.primary),
            const SizedBox(height: AppSpace.sm),
            Text(t('يُحمَّل المستند…', 'Loading the document…'), style: AppType.body(context).copyWith(color: c.textMedium)),
            const SizedBox(height: AppSpace.sm),
            SizedBox(
              width: AppTouch.primary * 4,
              child: Semantics(
                label: t('التحميل', 'Download'),
                value: '${(p * 100).round()}%',
                child: LinearProgressIndicator(value: p <= 0 ? null : p),
              ),
            ),
          ]),
        ),
      );
    }
    if (bytes != null) {
      return Semantics(
        image: true,
        label: widget.fileName,
        child: InteractiveViewer(
          key: const ValueKey('doc.viewer.image'),
          minScale: 1,
          maxScale: 6,
          child: Center(
            child: Image.memory(
              bytes,
              fit: BoxFit.contain,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => AppEmpty(icon: Icons.broken_image_outlined, title: t('تعذّر عرض الصورة', 'The image could not be shown')),
            ),
          ),
        ),
      );
    }
    final n = pages!.count;
    return Column(children: [
      Expanded(
        child: PageView.builder(
          key: const ValueKey('doc.viewer.pdf'),
          controller: _pager,
          itemCount: n,
          onPageChanged: (i) {
            setState(() => _page = i);
            pages.focus([i - 1, i, i + 1]);
          },
          itemBuilder: (context, i) => InteractiveViewer(
            minScale: 1,
            maxScale: 5,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.sm),
                child: AspectRatio(
                  aspectRatio: pages.aspect <= 0 ? 0.707 : pages.aspect,
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: pages.paper, boxShadow: AppShadow.card(context)),
                    child: StoreBookPage(pages: pages, page: i, sharpness: 2),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          AppIconButton(
            key: const ValueKey('doc.viewer.prev'),
            icon: Icons.chevron_left_rounded,
            tooltip: t('الصفحة السابقة', 'Previous page'),
            onPressed: _page > 0 ? () => _go(_page - 1) : null,
          ),
          Flexible(
            child: Text(t('صفحة ${_page + 1} من $n', 'Page ${_page + 1} of $n'),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
          ),
          AppIconButton(
            key: const ValueKey('doc.viewer.next'),
            icon: Icons.chevron_right_rounded,
            tooltip: t('الصفحة التالية', 'Next page'),
            onPressed: _page < n - 1 ? () => _go(_page + 1) : null,
          ),
        ]),
      ),
    ]);
  }
}
