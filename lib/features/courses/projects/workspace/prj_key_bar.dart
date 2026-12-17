// lib/features/courses/projects/workspace/prj_key_bar.dart — the code keys a phone keyboard hides (D-2764): Tab,
// brackets, operators and quotes, then undo / redo and indent / outdent. One scrolling row over the keyboard, always
// left-to-right (it types code), every key a 48 px target with a spoken name.
//
//   PrjKeyBar(onInsert: (s) => ctrl.replaceSelection(s), onTab:, onUndo:, onRedo:, onIndent:, onOutdent:)
//   PrjKeyBar.forController(controller)       wired to a re_editor controller
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_code_theme.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:re_editor/re_editor.dart';

/// The symbols, in order (Tab comes first, on its own).
const kPrjKeySymbols = ['{', '}', '(', ')', '[', ']', ';', ':', '"', "'", '<', '>', '=', '+', '-', '*', '/', '#', '_', ','];

class PrjKeyBar extends StatelessWidget {
  const PrjKeyBar({
    super.key,
    required this.onInsert,
    this.onTab,
    this.onUndo,
    this.onRedo,
    this.onIndent,
    this.onOutdent,
    this.canUndo = true,
    this.canRedo = true,
  });

  /// The bar for a re_editor [c]: symbols replace the selection, Tab / indent / outdent / undo / redo act on it.
  factory PrjKeyBar.forController(CodeLineEditingController c, {Key? key}) => PrjKeyBar(
        key: key,
        onInsert: c.replaceSelection,
        onTab: c.applyIndent,
        onIndent: c.applyIndent,
        onOutdent: c.applyOutdent,
        onUndo: c.undo,
        onRedo: c.redo,
        canUndo: c.canUndo,
        canRedo: c.canRedo,
      );

  final ValueChanged<String> onInsert;
  final VoidCallback? onTab;
  final VoidCallback? onUndo;
  final VoidCallback? onRedo;
  final VoidCallback? onIndent;
  final VoidCallback? onOutdent;
  final bool canUndo;
  final bool canRedo;

  static const double height = AppTouch.min;

  static String _spoken(String s) => switch (s) {
        '{' => t('قوس معقوف يفتح', 'Open brace'),
        '}' => t('قوس معقوف يغلق', 'Close brace'),
        '(' => t('قوس يفتح', 'Open parenthesis'),
        ')' => t('قوس يغلق', 'Close parenthesis'),
        '[' => t('قوس مربع يفتح', 'Open bracket'),
        ']' => t('قوس مربع يغلق', 'Close bracket'),
        ';' => t('فاصلة منقوطة', 'Semicolon'),
        ':' => t('نقطتان', 'Colon'),
        '"' => t('علامة تنصيص مزدوجة', 'Double quote'),
        "'" => t('علامة تنصيص مفردة', 'Single quote'),
        '<' => t('أصغر من', 'Less than'),
        '>' => t('أكبر من', 'Greater than'),
        '=' => t('يساوي', 'Equals'),
        '+' => t('زائد', 'Plus'),
        '-' => t('ناقص', 'Minus'),
        '*' => t('ضرب', 'Asterisk'),
        '/' => t('شرطة مائلة', 'Slash'),
        '#' => t('علامة #', 'Hash'),
        '_' => t('شرطة سفلية', 'Underscore'),
        ',' => t('فاصلة', 'Comma'),
        _ => s,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ct = AppCodeTheme.of(context);
    final keyStyle = ct.text.copyWith(fontSize: AppCodeTheme.size, color: c.textDark);
    Widget key(String label, String spoken, VoidCallback? onTap, {Key? k}) => _Key(
          key: k,
          label: label,
          spoken: spoken,
          style: keyStyle,
          onTap: onTap,
        );
    Widget icon(IconData i, String spoken, VoidCallback? onTap) => _Key(icon: i, spoken: spoken, style: keyStyle, onTap: onTap);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.cardBg2,
          border: Border(top: BorderSide(color: c.divider, width: AppBorder.hairline)),
        ),
        child: SizedBox(
          height: height,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
            children: [
              key('⇥', t('مسافة بادئة', 'Tab'), onTab ?? () => onInsert('    '), k: const ValueKey('prj.key.tab')),
              for (final s in kPrjKeySymbols) key(s, _spoken(s), () => onInsert(s), k: ValueKey('prj.key.$s')),
              const _Gap(),
              icon(Icons.undo_rounded, t('تراجع', 'Undo'), canUndo ? onUndo : null),
              icon(Icons.redo_rounded, t('إعادة', 'Redo'), canRedo ? onRedo : null),
              icon(Icons.format_indent_increase_rounded, t('زد المسافة البادئة', 'Indent'), onIndent),
              icon(Icons.format_indent_decrease_rounded, t('أنقص المسافة البادئة', 'Outdent'), onOutdent),
            ],
          ),
        ),
      ),
    );
  }
}

class _Gap extends StatelessWidget {
  const _Gap();
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
          child: SizedBox(
            width: AppBorder.hairline,
            height: AppIconSize.lg,
            child: ColoredBox(color: context.colors.divider),
          ),
        ),
      );
}

class _Key extends StatelessWidget {
  const _Key({super.key, this.label, this.icon, required this.spoken, required this.style, required this.onTap});
  final String? label;
  final IconData? icon;
  final String spoken;
  final TextStyle style;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final on = onTap != null;
    return Semantics(
      button: true,
      enabled: on,
      label: spoken,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        canRequestFocus: false, // the editor keeps the focus (and the keyboard stays up)
        borderRadius: AppRadius.chipAll,
        child: SizedBox(
          width: AppTouch.min,
          height: AppTouch.min,
          child: Center(
            child: icon != null
                ? Icon(icon, size: AppIconSize.md, color: on ? c.textDark : c.textLight)
                : Text(label ?? '', style: style.copyWith(color: on ? c.textDark : c.textLight)),
          ),
        ),
      ),
    );
  }
}
