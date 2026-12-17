// lib/features/courses/projects/workspace/prj_code_editor.dart — the CODE editor of the course projects (D-2764):
// re_editor + re_highlight (pure Dart, the web too), for code only — the document editor is a TextField
// (prj_doc_editor.dart), because Arabic shaping, BiDi and the IME belong to the platform's text field.
//
//   PrjCodeEditor(controller: prjCodeController(text), language: 'python', onChanged:, onRun:, onSave:)
//   PrjCodeView(code: '…', language: 'cpp')        read-only (the grader's files, F5; a version's file)
//
// Always left-to-right, inside an Arabic page too (code, line numbers, the cursor and selection). Line numbers,
// bracket and quote pairs, auto-indent, Tab = 4 spaces, Shift+Tab outdent, Ctrl/⌘+Enter runs ([onRun]), Ctrl/⌘+S
// saves a version ([onSave]); the rest are re_editor's own shortcuts. Colours and the face: AppCodeTheme.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/design/app_code_theme.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:re_editor/re_editor.dart';
import 'package:re_highlight/languages/cpp.dart';
import 'package:re_highlight/languages/python.dart';


/// The indent of every code file (Tab inserts it, the key bar's ⇥ too).
const kPrjIndent = 4;

/// A controller for [text] with the workspace's indent and LF line breaks.
CodeLineEditingController prjCodeController(String text) =>
    CodeLineEditingController.fromText(text, const CodeLineOptions(indentSize: kPrjIndent));

/// The highlight rules of a server `language` (`python` · `cpp`), or null (plain text, json, …).
CodeHighlightThemeMode? _mode(String language) => switch (language) {
      'python' => CodeHighlightThemeMode(mode: langPython),
      'cpp' => CodeHighlightThemeMode(mode: langCpp),
      _ => null,
    };

/// The server's language name of a path (mirrors ../back features/courses/projects/rules.py language_of).
String prjLanguageOf(String path) {
  final i = path.lastIndexOf('.');
  final ext = i < 0 ? '' : path.substring(i + 1).toLowerCase();
  return switch (ext) {
    'py' => 'python',
    'cpp' || 'cc' || 'cxx' || 'h' || 'hpp' => 'cpp',
    'md' => 'markdown',
    'json' => 'json',
    _ => 'text',
  };
}

/// Keeps re_editor's shortcuts but frees Ctrl/⌘+Enter (it runs the code) and saves with Ctrl+S AND ⌘+S.
class _PrjShortcuts extends CodeShortcutsActivatorsBuilder {
  const _PrjShortcuts();

  static bool _runKey(ShortcutActivator a) =>
      a is SingleActivator &&
      (a.trigger == LogicalKeyboardKey.enter || a.trigger == LogicalKeyboardKey.numpadEnter) &&
      (a.control || a.meta);

  @override
  List<ShortcutActivator>? build(CodeShortcutType type) {
    final base = const DefaultCodeShortcutsActivatorsBuilder().build(type);
    return switch (type) {
      CodeShortcutType.newLine => [...?base?.where((a) => !_runKey(a))],
      CodeShortcutType.save => const [
          SingleActivator(LogicalKeyboardKey.keyS, control: true),
          SingleActivator(LogicalKeyboardKey.keyS, meta: true),
        ],
      _ => base,
    };
  }
}

class PrjCodeEditor extends StatelessWidget {
  const PrjCodeEditor({
    super.key,
    required this.controller,
    this.language = 'text',
    this.readOnly = false,
    this.onChanged,
    this.onRun,
    this.onSave,
    this.focusNode,
    this.autofocus = false,
    this.wordWrap = false,
    this.hint,
  });

  final CodeLineEditingController controller;

  /// The server's language (`python` · `cpp` · `text` …): picks the highlight rules.
  final String language;
  final bool readOnly;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onRun;
  final VoidCallback? onSave;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool wordWrap;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final ct = AppCodeTheme.of(context);
    final mode = _mode(language);
    final gutterStyle = ct.text.copyWith(color: ct.gutterText, fontSize: AppCodeTheme.small);
    final editor = CodeEditor(
      controller: controller,
      readOnly: readOnly,
      showCursorWhenReadOnly: false,
      autofocus: autofocus,
      focusNode: focusNode,
      wordWrap: wordWrap,
      hint: hint,
      chunkAnalyzer: const NonCodeChunkAnalyzer(),
      onChanged: onChanged == null ? null : (_) => onChanged!(controller.text),
      shortcutsActivatorsBuilder: const _PrjShortcuts(),
      shortcutOverrideActions: {
        CodeShortcutSaveIntent: CallbackAction<CodeShortcutSaveIntent>(onInvoke: (_) {
          onSave?.call();
          return null;
        }),
      },
      padding: const EdgeInsetsDirectional.only(start: AppSpace.xs, end: AppSpace.md, top: AppSpace.xs, bottom: AppSpace.xl),
      style: CodeEditorStyle(
        fontFamily: ct.text.fontFamily,
        fontFamilyFallback: ct.text.fontFamilyFallback,
        fontSize: AppCodeTheme.size,
        fontHeight: AppCodeTheme.lineHeight,
        textColor: ct.text.color,
        hintTextColor: ct.gutterText,
        backgroundColor: ct.background,
        selectionColor: ct.selection,
        highlightColor: ct.selection,
        cursorColor: ct.cursor,
        cursorLineColor: ct.cursorLine,
        codeTheme: mode == null ? null : CodeHighlightTheme(languages: {language: mode}, theme: ct.syntax),
      ),
      indicatorBuilder: (context, editing, chunks, notifier) => ColoredBox(
        color: ct.gutter,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: AppSpace.xs, end: AppSpace.xxs),
          child: DefaultCodeLineNumber(
            controller: editing,
            notifier: notifier,
            textStyle: gutterStyle,
            focusedTextStyle: gutterStyle.copyWith(color: ct.gutterActive),
            minNumberCount: 2,
          ),
        ),
      ),
      leadingDivider: ColoredBox(color: ct.edge, child: const SizedBox(width: AppBorder.hairline)),
    );
    final run = onRun;
    return Semantics(
      container: true,
      label: readOnly ? t('عرض الكود', 'Code view') : t('محرر الكود', 'Code editor'),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: run == null
            ? editor
            : CallbackShortcuts(bindings: {
                const SingleActivator(LogicalKeyboardKey.enter, control: true): run,
                const SingleActivator(LogicalKeyboardKey.enter, meta: true): run,
                const SingleActivator(LogicalKeyboardKey.numpadEnter, control: true): run,
              }, child: editor),
      ),
    );
  }
}

/// Read-only code (F5's review, a version's file, a markdown code block that wants line numbers).
class PrjCodeView extends StatefulWidget {
  const PrjCodeView({super.key, required this.code, this.language = 'text', this.wordWrap = false});
  final String code;
  final String language;
  final bool wordWrap;

  @override
  State<PrjCodeView> createState() => _PrjCodeViewState();
}

class _PrjCodeViewState extends State<PrjCodeView> {
  late final CodeLineEditingController _c = prjCodeController(widget.code);

  @override
  void didUpdateWidget(PrjCodeView old) {
    super.didUpdateWidget(old);
    if (old.code != widget.code) _c.text = widget.code;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      PrjCodeEditor(controller: _c, language: widget.language, readOnly: true, wordWrap: widget.wordWrap);
}

/// Whether the platform shows a soft keyboard (the key bar's place): phones and tablets, not the desktop web.
bool prjTouchPlatform(BuildContext context) =>
    defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;
