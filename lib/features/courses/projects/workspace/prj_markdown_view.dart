// lib/features/courses/projects/workspace/prj_markdown_view.dart — markdown drawn as the app's own widgets (D-2764):
// the project document (report.md), a project's description (F3) and its preview in the teacher's editor (F2).
//
//   PrjMarkdownView(data: text, imageUrl: (src) => attachmentUrlOf(src))
//
// Parsed by package:markdown (GitHub flavour: tables, task lists, strikethrough, fenced code) into an AST that is
// drawn here — nothing is ever turned into HTML, and raw HTML in the text (`<script>`, `<img onerror>`, …) is shown as
// the plain characters it is. Links open only when they are `https:` or `mailto:` ([prjSafeLink]; never
// `javascript:`, `data:`, `file:` or a bare path), through openExternalLink. An image draws only when its source is
// one of the project's attachments (`attachment:<id>`, [prjAttachmentSrc]) and [imageUrl] turns that into an https
// address: no image is ever fetched from an address the text chose. Any other image shows its alt text, as a link when
// the source is a safe https address (the reader decides to open it). Each block
// takes its own direction from its first strong letter (an English paragraph in an Arabic report reads left to
// right), code is always left-to-right in the code face. The whole view is one selection area.
library;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/share/external_link.dart';
import 'package:flutter_education_app/design/app_code_theme.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:markdown/markdown.dart' as md;

/// [href] as a link the document may open (`https:` with a host, or `mailto:` with an address), else null.
Uri? prjSafeLink(String? href) {
  final s = href?.trim() ?? '';
  if (s.isEmpty) return null;
  final u = Uri.tryParse(s);
  if (u == null || !u.hasScheme) return null;
  return switch (u.scheme.toLowerCase()) {
    'https' => u.host.isEmpty ? null : u,
    'mailto' => u.path.isEmpty ? null : u,
    _ => null,
  };
}

/// The image source a document uses for a project attachment (PrjMarkdownView's `imageUrl` resolves it).
String prjAttachmentSrc(int attachmentId) => 'attachment:$attachmentId';

/// The attachment id of an image source written by [prjAttachmentSrc], or null.
int? prjAttachmentIdOf(String src) => src.startsWith('attachment:') ? int.tryParse(src.substring('attachment:'.length)) : null;

/// The direction of [text] by its first strong letter (Arabic → rtl, Latin → ltr), or null (digits / symbols only).
TextDirection? prjTextDirection(String text) {
  for (final r in text.runes) {
    if ((r >= 0x0590 && r <= 0x08FF) || (r >= 0xFB1D && r <= 0xFDFF) || (r >= 0xFE70 && r <= 0xFEFF)) return TextDirection.rtl;
    if ((r >= 0x41 && r <= 0x5A) || (r >= 0x61 && r <= 0x7A) || (r >= 0xC0 && r <= 0x24F)) return TextDirection.ltr;
  }
  return null;
}

/// The parsed blocks of [data] (GitHub flavour). Raw HTML stays text nodes.
List<md.Node> prjParseMarkdown(String data) =>
    md.Document(extensionSet: md.ExtensionSet.gitHubFlavored, encodeHtml: false).parse(data.replaceAll('\r\n', '\n'));

class PrjMarkdownView extends StatefulWidget {
  const PrjMarkdownView({
    super.key,
    required this.data,
    this.imageUrl,
    this.onOpenLink,
    this.selectable = true,
    this.emptyText,
  });

  final String data;

  /// An attachment image source (`attachment:<id>`) → an https URL to draw it from, or null (its alt text is shown).
  /// Never called for any other source.
  final String? Function(String src)? imageUrl;

  /// Opens a safe link (tests); default: openExternalLink.
  final void Function(Uri uri)? onOpenLink;
  final bool selectable;

  /// What an empty document says.
  final String? emptyText;

  @override
  State<PrjMarkdownView> createState() => _PrjMarkdownViewState();
}

class _PrjMarkdownViewState extends State<PrjMarkdownView> {
  final List<TapGestureRecognizer> _taps = [];
  List<md.Node>? _nodes;
  String? _parsed;

  @override
  void dispose() {
    _clearTaps();
    super.dispose();
  }

  void _clearTaps() {
    for (final r in _taps) {
      r.dispose();
    }
    _taps.clear();
  }

  List<md.Node> get _blocks {
    if (_parsed != widget.data || _nodes == null) {
      _parsed = widget.data;
      _nodes = prjParseMarkdown(widget.data);
    }
    return _nodes!;
  }

  void _open(String href) {
    final u = prjSafeLink(href);
    if (u == null) return;
    final f = widget.onOpenLink;
    if (f != null) {
      f(u);
    } else {
      openExternalLink(u.toString(), allowMail: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    _clearTaps();
    if (widget.data.trim().isEmpty) {
      return Text(widget.emptyText ?? t('للحين ما فيه محتوى', 'Nothing here yet'), style: AppType.meta(context));
    }
    final r = _Renderer(context, this);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: r.blocks(_blocks),
    );
    return widget.selectable ? SelectionArea(child: body) : body;
  }
}

class _Renderer {
  _Renderer(this.context, this.state)
      : c = context.colors,
        ct = AppCodeTheme.of(context),
        base = AppType.body(context).copyWith(height: 1.6);

  final BuildContext context;
  final _PrjMarkdownViewState state;
  final ThemeConfigProvider c;
  final AppCodeTheme ct;
  final TextStyle base;

  // ── blocks
  List<Widget> blocks(List<md.Node> nodes, {int depth = 0}) {
    final out = <Widget>[];
    for (final n in nodes) {
      final w = block(n, depth: depth);
      if (w == null) continue;
      if (out.isNotEmpty) out.add(const SizedBox(height: AppSpace.sm));
      out.add(w);
    }
    return out;
  }

  Widget? block(md.Node n, {int depth = 0}) {
    if (n is md.Text) return _para([n], base);
    if (n is! md.Element) return null;
    final kids = n.children ?? const <md.Node>[];
    switch (n.tag) {
      case 'h1':
        return _para(kids, AppType.pageTitle(context));
      case 'h2':
        return _para(kids, AppType.section(context));
      case 'h3':
      case 'h4':
      case 'h5':
      case 'h6':
        return _para(kids, AppType.bodyStrong(context));
      case 'p':
        return _para(kids, base);
      case 'hr':
        return Divider(height: AppSpace.md, thickness: AppBorder.hairline, color: c.divider);
      case 'blockquote':
        return DecoratedBox(
          decoration: BoxDecoration(
            border: BorderDirectional(start: BorderSide(color: c.primary, width: AppBorder.focus)),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: AppSpace.sm),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: blocks(kids, depth: depth)),
          ),
        );
      case 'pre':
        return _codeBlock(n);
      case 'ul':
      case 'ol':
        return _list(n, depth: depth);
      case 'table':
        return _table(n);
      default:
        return _para(kids, base);
    }
  }

  String _plain(List<md.Node> nodes) => nodes.map((x) => x.textContent).join();

  Widget _para(List<md.Node> nodes, TextStyle style) {
    final dir = prjTextDirection(_plain(nodes));
    final text = Text.rich(TextSpan(children: inline(nodes, style)), textDirection: dir);
    return dir == null ? text : Directionality(textDirection: dir, child: text);
  }

  Widget _codeBlock(md.Element pre) {
    final code = pre.children?.whereType<md.Element>().where((e) => e.tag == 'code').firstOrNull;
    final text = (code ?? pre).textContent.replaceAll(RegExp(r'\n$'), '');
    return Directionality(
      textDirection: TextDirection.ltr,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: ct.console,
          borderRadius: AppRadius.controlAll,
          border: Border.all(color: ct.edge, width: AppBorder.hairline),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(AppSpace.sm),
          child: Text(text, style: ct.sized(AppCodeTheme.small, color: ct.consoleText)),
        ),
      ),
    );
  }

  Widget _list(md.Element list, {required int depth}) {
    final ordered = list.tag == 'ol';
    var n = int.tryParse(list.attributes['start'] ?? '') ?? 1;
    final items = <Widget>[];
    for (final li in (list.children ?? const <md.Node>[]).whereType<md.Element>().where((e) => e.tag == 'li')) {
      final kids = li.children ?? const <md.Node>[];
      final box = kids.whereType<md.Element>().where((e) => e.tag == 'input').firstOrNull;
      final rest = [for (final k in kids) if (k != box) k];
      // a tight list item holds inline nodes; a loose one holds paragraphs and nested lists
      final inlineKids = rest.where((k) => k is md.Text || (k is md.Element && !_blockTags.contains(k.tag))).toList();
      final blockKids = rest.where((k) => k is md.Element && _blockTags.contains(k.tag)).toList();
      final Widget marker = box != null
          ? Icon(box.attributes.containsKey('checked') ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
              size: AppIconSize.sm, color: (box.attributes.containsKey('checked') ? c.primary : c.textLight))
          : Text(ordered ? '${n++}.' : (depth == 0 ? '•' : '◦'), style: base.copyWith(color: c.textMedium));
      items.add(Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.xxs),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: AppSpace.lg, child: Padding(padding: const EdgeInsets.only(top: AppSpace.hair), child: marker)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              if (inlineKids.isNotEmpty) _para(inlineKids, base),
              ...blocks(blockKids, depth: depth + 1),
            ]),
          ),
        ]),
      ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: items);
  }

  static const _blockTags = {'p', 'ul', 'ol', 'pre', 'blockquote', 'table', 'hr', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6'};

  Widget _table(md.Element table) {
    final rows = <md.Element>[];
    var headerRows = 0;
    for (final part in (table.children ?? const <md.Node>[]).whereType<md.Element>()) {
      final rs = (part.children ?? const <md.Node>[]).whereType<md.Element>().where((e) => e.tag == 'tr').toList();
      if (part.tag == 'thead') headerRows += rs.length;
      rows.addAll(rs);
    }
    if (rows.isEmpty) return const SizedBox.shrink();
    final cols = rows.map((r) => (r.children ?? const []).whereType<md.Element>().length).fold(0, (a, b) => a > b ? a : b);
    final head = AppType.bodyStrong(context);
    TableRow row(md.Element tr, bool header) {
      final cells = (tr.children ?? const <md.Node>[]).whereType<md.Element>().toList();
      return TableRow(
        decoration: header ? BoxDecoration(color: c.cardBg2) : null,
        children: [
          for (var i = 0; i < cols; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
              child: i < cells.length ? _para(cells[i].children ?? const [], header ? head : base) : const SizedBox.shrink(),
            ),
        ],
      );
    }

    return AppHScroll(
      child: Table(
        defaultColumnWidth: const IntrinsicColumnWidth(),
        border: TableBorder.all(color: c.divider, width: AppBorder.hairline),
        children: [for (var i = 0; i < rows.length; i++) row(rows[i], i < headerRows)],
      ),
    );
  }

  // ── inline
  /// [tap] goes on every LEAF span of a link (a hit lands on the leaf, never on a parent without text).
  List<InlineSpan> inline(List<md.Node> nodes, TextStyle style, {TapGestureRecognizer? tap}) {
    final out = <InlineSpan>[];
    for (final n in nodes) {
      if (n is md.Text) {
        out.add(TextSpan(text: n.text, style: style, recognizer: tap));
        continue;
      }
      if (n is! md.Element) continue;
      final kids = n.children ?? const <md.Node>[];
      switch (n.tag) {
        case 'strong':
          out.addAll(inline(kids, style.copyWith(fontWeight: FontWeight.w600), tap: tap));
        case 'em':
          out.addAll(inline(kids, style.copyWith(fontStyle: FontStyle.italic), tap: tap));
        case 'del':
          out.addAll(inline(kids, style.copyWith(decoration: TextDecoration.lineThrough), tap: tap));
        case 'code':
          out.add(TextSpan(
            text: n.textContent,
            style: ct.sized((style.fontSize ?? AppCodeTheme.size) * 0.92, color: ct.consoleText).copyWith(backgroundColor: ct.console),
            recognizer: tap,
          ));
        case 'br':
          out.add(TextSpan(text: '\n', style: style));
        case 'a':
          final href = n.attributes['href'];
          final safe = prjSafeLink(href);
          if (safe == null) {
            out.addAll(inline(kids, style)); // an unsafe link is its words, nothing to tap
          } else {
            final link = TapGestureRecognizer()..onTap = () => state._open(href!);
            state._taps.add(link);
            out.addAll(inline(kids, style.copyWith(color: c.textAction, decoration: TextDecoration.underline), tap: link));
          }
        case 'img':
          out.add(_image(n, style));
        case 'input':
          break;
        default:
          out.addAll(inline(kids, style, tap: tap));
      }
    }
    return out;
  }

  InlineSpan _image(md.Element img, TextStyle style) {
    final src = (img.attributes['src'] ?? '').trim();
    final alt = img.attributes['alt'] ?? '';
    final label = alt.isEmpty ? t('[صورة]', '[image]') : '[$alt]';
    final url = prjAttachmentIdOf(src) == null ? null : state.widget.imageUrl?.call(src);
    final ok = url != null && prjSafeLink(url)?.scheme == 'https';
    if (!ok) {
      if (prjAttachmentIdOf(src) == null && prjSafeLink(src) != null) {
        // an outside image is never fetched (it would tell that address who reads the document): a link to it
        final link = TapGestureRecognizer()..onTap = () => state._open(src);
        state._taps.add(link);
        return TextSpan(text: label, style: style.copyWith(color: c.textAction, decoration: TextDecoration.underline), recognizer: link);
      }
      return TextSpan(text: label, style: style.copyWith(color: c.textMedium));
    }
    return WidgetSpan(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: AppTouch.min * 6),
        child: ClipRRect(
          borderRadius: AppRadius.controlAll,
          child: Image.network(
            url,
            fit: BoxFit.contain,
            semanticLabel: alt,
            errorBuilder: (_, _, _) => Text(alt.isEmpty ? t('[صورة]', '[image]') : '[$alt]', style: style),
          ),
        ),
      ),
    );
  }
}
