// lib/design/app_code_theme.dart — the colours and type of CODE (D-2764): the course projects' editor, the run
// console and every read-only code view (the grader's files, a markdown code block).
//
//   final ct = AppCodeTheme.of(context);
//   ct.text            the code TextStyle (AppFonts.code = JetBrains Mono, 14, tabular, height 1.5)
//   ct.syntax          highlight.js class → style (re_highlight's keys: keyword, string, number, comment, …)
//   ct.background · ct.gutter · ct.gutterText · ct.gutterActive · ct.cursorLine · ct.selection · ct.console …
//
// Every colour comes from `context.colors` (the live palette): keywords in the primary (petrol), strings in the
// accent (orange), numbers in the success ink, comments in the light ink, functions / types in the primary's dark
// shade, built-ins in the gold. No purple (D-632). Each syntax ink is moved until it reads at WCAG AA on the editor's
// surface (ensureContrast), so a server palette can never make code unreadable; dark mode follows by itself.
// Plain Flutter: no editor package is imported here (the editor maps [syntax] into its own theme).
library;

import 'package:flutter/material.dart';

import '../config/theme/theme_config_provider.dart';
import '../core/display/app_fonts.dart';
import 'app_contrast.dart';

@immutable
class AppCodeTheme {
  const AppCodeTheme({
    required this.text,
    required this.syntax,
    required this.background,
    required this.gutter,
    required this.gutterText,
    required this.gutterActive,
    required this.cursor,
    required this.cursorLine,
    required this.selection,
    required this.console,
    required this.consoleText,
    required this.consoleError,
    required this.edge,
  });

  /// The code style: [AppFonts.code] at [size], the editor's ink.
  final TextStyle text;

  /// highlight.js class name → style.
  final Map<String, TextStyle> syntax;
  final Color background;
  final Color gutter;
  final Color gutterText;
  final Color gutterActive;
  final Color cursor;
  final Color cursorLine;
  final Color selection;

  /// The run console's well and inks (stdout in [consoleText], stderr / compile errors in [consoleError]).
  final Color console;
  final Color consoleText;
  final Color consoleError;

  /// The hairline around an editor or a console.
  final Color edge;

  /// The code size of the editor (the console and a markdown block use [small]).
  static const double size = 14;
  static const double small = 13;

  /// The line height of code (rows stay aligned with the line numbers).
  static const double lineHeight = 1.5;

  /// [text] at another [fontSize] (a console, a markdown block).
  TextStyle sized(double fontSize, {Color? color}) => text.copyWith(fontSize: fontSize, color: color);

  static AppCodeTheme of(BuildContext context) {
    final c = context.colors;
    final bg = c.cardBg;
    final consoleBg = c.inputBg;
    Color ink(Color x) => ensureContrast(x, [bg, consoleBg]);
    final keyword = TextStyle(color: ink(c.primary), fontWeight: FontWeight.w600);
    final string = TextStyle(color: ink(c.accent));
    final number = TextStyle(color: ink(c.success));
    final comment = TextStyle(color: ink(c.textLight), fontStyle: FontStyle.italic);
    final title = TextStyle(color: ink(c.primaryDark));
    final builtIn = TextStyle(color: ink(c.accent2));
    final meta = TextStyle(color: ink(c.textMedium));
    final plain = TextStyle(color: c.textDark);
    return AppCodeTheme(
      text: TextStyle(
        fontFamily: AppFonts.code,
        fontFamilyFallback: AppFonts.codeFallback,
        fontSize: size,
        height: lineHeight,
        color: c.textDark,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      syntax: {
        'root': plain,
        'keyword': keyword,
        'meta-keyword': keyword,
        'doctag': keyword,
        'selector-tag': keyword,
        'type': title,
        'title': title,
        'title.class_': title,
        'title.function_': title,
        'title.class_.inherited__': title,
        'function': title,
        'class': title,
        'params': plain,
        'string': string,
        'meta-string': string,
        'regexp': string,
        'char.escape_': string,
        'subst': plain,
        'number': number,
        'literal': number,
        'symbol': number,
        'built_in': builtIn,
        'variable.language_': builtIn,
        'attr': builtIn,
        'attribute': builtIn,
        'comment': comment,
        'quote': comment,
        'meta': meta,
        'operator': plain,
        'punctuation': plain,
        'section': keyword,
        'bullet': string,
        'emphasis': const TextStyle(fontStyle: FontStyle.italic),
        'strong': const TextStyle(fontWeight: FontWeight.w600),
        'addition': number,
        'deletion': TextStyle(color: ink(c.danger)),
      },
      background: bg,
      gutter: c.cardBg2,
      gutterText: ensureContrast(c.textLight, [c.cardBg2]),
      gutterActive: c.textDark,
      cursor: c.primary,
      cursorLine: c.primary.withValues(alpha: 0.06),
      selection: c.primary.withValues(alpha: 0.22),
      console: consoleBg,
      consoleText: c.textDark,
      consoleError: ensureContrast(c.danger, [consoleBg]),
      edge: c.divider,
    );
  }
}
