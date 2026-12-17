// lib/features/courses/projects/workspace/prj_doc_editor.dart — the DOCUMENT editor of the course projects
// (D-2764): a plain multi-line text field (the platform's Arabic shaping, BiDi and IME — never the code editor) that
// holds markdown, a toolbar that writes the markdown for you (عنوان، غامق، مائل، قائمة، كود، رابط، صورة من
// المرفقات، جدول), and the preview drawn by PrjMarkdownView. Side by side on a wide box, a «تحرير · معاينة» switch on
// a narrow one (the preview first when there is something to read). F2 reuses it for a project's description.
//
//   PrjDocEditor(controller: _text, onChanged: autosaver.changed, attachments: project.attachments, imageUrl: …)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

import '../prj_models.dart';
import 'prj_markdown_view.dart';

/// The `report.md` a document project starts from (the server seeds the same for a new team).
String prjReportTemplate() => t(
      '# عنوان المشروع\n\n## المقدمة\n\nاكتب هنا فكرة المشروع وهدفه.\n\n## الخطوات\n\n- الخطوة الأولى\n- الخطوة الثانية\n\n## النتائج\n\n## المراجع\n',
      '# Project title\n\n## Introduction\n\nWrite the idea and the goal of the project here.\n\n## Steps\n\n- First step\n- Second step\n\n## Results\n\n## References\n',
    );

/// The image source a document uses for a project attachment (PrjMarkdownView's `imageUrl` resolves it).
String prjAttachmentSrc(int attachmentId) => 'attachment:$attachmentId';

/// The attachment id of an image source written by [prjAttachmentSrc], or null.
int? prjAttachmentIdOf(String src) => src.startsWith('attachment:') ? int.tryParse(src.substring('attachment:'.length)) : null;

/// The markdown edits of the toolbar, on a [TextEditingController] (pure: the tests call them directly).
abstract final class PrjMarkdownEdit {
  /// Wraps the selection in [before] / [after] (or inserts [placeholder] wrapped and selects it).
  static void wrap(TextEditingController c, String before, String after, String placeholder) {
    final v = c.value;
    final s = v.selection.isValid ? v.selection : TextSelection.collapsed(offset: v.text.length);
    final inner = s.isCollapsed ? placeholder : s.textInside(v.text);
    final text = v.text.replaceRange(s.start, s.end, '$before$inner$after');
    c.value = TextEditingValue(
      text: text,
      selection: TextSelection(baseOffset: s.start + before.length, extentOffset: s.start + before.length + inner.length),
    );
  }

  /// Puts [prefix] at the start of every selected line (or the cursor's line).
  static void prefixLines(TextEditingController c, String prefix) {
    final v = c.value;
    final s = v.selection.isValid ? v.selection : TextSelection.collapsed(offset: v.text.length);
    final start = v.text.lastIndexOf('\n', s.start == 0 ? 0 : s.start - 1) + 1;
    final endNl = v.text.indexOf('\n', s.end);
    final end = endNl < 0 ? v.text.length : endNl;
    final lines = v.text.substring(start, end).split('\n');
    final changed = lines.map((l) => l.startsWith(prefix) ? l : '$prefix$l').join('\n');
    c.value = TextEditingValue(
      text: v.text.replaceRange(start, end, changed),
      selection: TextSelection.collapsed(offset: start + changed.length),
    );
  }

  /// Inserts [block] on lines of its own at the cursor.
  static void insertBlock(TextEditingController c, String block) {
    final v = c.value;
    final s = v.selection.isValid ? v.selection : TextSelection.collapsed(offset: v.text.length);
    final before = v.text.substring(0, s.start);
    final lead = before.isEmpty || before.endsWith('\n\n') ? '' : (before.endsWith('\n') ? '\n' : '\n\n');
    final insert = '$lead$block\n';
    c.value = TextEditingValue(
      text: v.text.replaceRange(s.start, s.end, insert),
      selection: TextSelection.collapsed(offset: s.start + insert.length),
    );
  }

  static String table() => t('| العمود ١ | العمود ٢ |\n| --- | --- |\n| … | … |', '| Column 1 | Column 2 |\n| --- | --- |\n| … | … |');
}

class PrjDocEditor extends StatefulWidget {
  const PrjDocEditor({
    super.key,
    required this.controller,
    this.onChanged,
    this.readOnly = false,
    this.attachments = const [],
    this.imageUrl,
    this.hint,
    this.focusNode,
  });

  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final bool readOnly;

  /// The project's attachments («صورة من المرفقات» lists the images among them).
  final List<PrjAttachment> attachments;

  /// Passed to the preview: an image source → an https URL.
  final String? Function(String src)? imageUrl;
  final String? hint;
  final FocusNode? focusNode;

  /// From this width the editor and the preview sit side by side.
  static const double sideBySideFrom = 900;

  @override
  State<PrjDocEditor> createState() => _PrjDocEditorState();
}

class _PrjDocEditorState extends State<PrjDocEditor> {
  late bool _preview = widget.readOnly || widget.controller.text.trim().isNotEmpty;

  void _edit(void Function(TextEditingController c) f) {
    f(widget.controller);
    widget.onChanged?.call(widget.controller.text);
    setState(() {});
  }

  Future<void> _link() async {
    final text = TextEditingController();
    final url = TextEditingController(text: 'https://');
    final ok = await showAppSheet<bool>(
      context,
      (ctx) => AppSheetContent(
        title: t('أضف رابطًا', 'Add a link'),
        icon: Icons.link_rounded,
        footer: AppButtonRow(
          primary: AppButton.primary(label: t('أضف', 'Add'), onPressed: () => Navigator.of(ctx).pop(true)),
          secondary: [AppButton.ghost(label: t('إلغاء', 'Cancel'), onPressed: () => Navigator.of(ctx).pop(false))],
        ),
        children: [
          AppField(controller: text, label: t('النص', 'Text')),
          AppSpace.gapSm,
          AppField(controller: url, label: t('الرابط', 'Link'), ltr: true, keyboard: TextInputType.url, helper: t('يبدأ بـ https:// أو mailto:', 'Starts with https:// or mailto:')),
        ],
      ),
    );
    final href = url.text.trim();
    final words = text.text.trim();
    text.dispose();
    url.dispose();
    if (ok != true) return;
    if (prjSafeLink(href) == null) {
      showAppNotice(t('الرابط يجب أن يبدأ بـ https:// أو mailto:', 'The link must start with https:// or mailto:'), error: true);
      return;
    }
    _edit((c) => PrjMarkdownEdit.wrap(c, '[', ']($href)', words.isEmpty ? href : words));
  }

  Future<void> _image() async {
    final images = widget.attachments.where((a) => a.mime.startsWith('image/')).toList();
    if (images.isEmpty) {
      showAppNotice(t('لا توجد صور في مرفقات المشروع', 'The project has no image attachments'));
      return;
    }
    final pick = await showAppSheet<PrjAttachment>(
      context,
      (ctx) => AppSheetContent(
        title: t('صورة من المرفقات', 'Image from the attachments'),
        icon: Icons.image_outlined,
        children: [
          for (final a in images)
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () => Navigator.of(ctx).pop(a),
            ),
        ],
      ),
    );
    if (pick == null) return;
    _edit((c) => PrjMarkdownEdit.insertBlock(c, '![${pick.name}](${prjAttachmentSrc(pick.id)})'));
  }

  Widget _toolbar() {
    Widget b(IconData i, String tip, VoidCallback f, String id) =>
        AppIconButton(key: ValueKey('prj.doc.$id'), icon: i, tooltip: tip, onPressed: widget.readOnly ? null : f);
    return SizedBox(
      height: AppTouch.min,
      child: ListView(scrollDirection: Axis.horizontal, children: [
        b(Icons.title_rounded, t('عنوان', 'Heading'), () => _edit((c) => PrjMarkdownEdit.prefixLines(c, '## ')), 'heading'),
        b(Icons.format_bold_rounded, t('غامق', 'Bold'), () => _edit((c) => PrjMarkdownEdit.wrap(c, '**', '**', t('نص غامق', 'bold text'))), 'bold'),
        b(Icons.format_italic_rounded, t('مائل', 'Italic'), () => _edit((c) => PrjMarkdownEdit.wrap(c, '*', '*', t('نص مائل', 'italic text'))), 'italic'),
        b(Icons.format_list_bulleted_rounded, t('قائمة', 'List'), () => _edit((c) => PrjMarkdownEdit.prefixLines(c, '- ')), 'list'),
        b(Icons.code_rounded, t('كود', 'Code'), () => _edit((c) => PrjMarkdownEdit.insertBlock(c, '```\n${t('اكتب الكود هنا', 'your code here')}\n```')), 'code'),
        b(Icons.link_rounded, t('رابط', 'Link'), _link, 'link'),
        b(Icons.image_outlined, t('صورة من المرفقات', 'Image from the attachments'), _image, 'image'),
        b(Icons.table_chart_outlined, t('جدول', 'Table'), () => _edit((c) => PrjMarkdownEdit.insertBlock(c, PrjMarkdownEdit.table())), 'table'),
      ]),
    );
  }

  Widget _field() => TextField(
        key: const ValueKey('prj.doc.field'),
        controller: widget.controller,
        focusNode: widget.focusNode,
        readOnly: widget.readOnly,
        expands: true,
        maxLines: null,
        minLines: null,
        keyboardType: TextInputType.multiline,
        textAlignVertical: TextAlignVertical.top,
        style: appFieldTextStyle(context).copyWith(height: 1.6),
        onChanged: (s) {
          widget.onChanged?.call(s);
          if (!_preview) setState(() {}); // the side-by-side preview follows
        },
        decoration: appFieldDecoration(context, hint: widget.hint ?? t('اكتب المستند هنا بصيغة Markdown', 'Write the document here in Markdown')),
      );

  Widget _previewPane() => DecoratedBox(
        decoration: BoxDecoration(
          color: context.colors.cardBg,
          borderRadius: AppRadius.controlAll,
          border: Border.all(color: context.colors.divider, width: AppBorder.hairline),
        ),
        child: SingleChildScrollView(
          key: const ValueKey('prj.doc.preview'),
          padding: const EdgeInsets.all(AppSpace.md),
          child: PrjMarkdownView(data: widget.controller.text, imageUrl: widget.imageUrl),
        ),
      );

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final side = box.maxWidth >= PrjDocEditor.sideBySideFrom && !widget.readOnly;
        if (side) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _toolbar(),
            AppSpace.gapXs,
            Expanded(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: _field()),
                AppSpace.gapSm,
                Expanded(child: _previewPane()),
              ]),
            ),
          ]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (!widget.readOnly)
            Row(children: [
              Flexible(
                child: AppTabs(
                  hug: true,
                  items: [AppTabItem(t('تحرير', 'Edit'), icon: Icons.edit_outlined), AppTabItem(t('معاينة', 'Preview'), icon: Icons.visibility_outlined)],
                  index: _preview ? 1 : 0,
                  onChanged: (i) => setState(() => _preview = i == 1),
                ),
              ),
            ]),
          if (!widget.readOnly && !_preview) _toolbar(),
          AppSpace.gapXs,
          Expanded(child: _preview || widget.readOnly ? _previewPane() : _field()),
        ]);
      });
}
