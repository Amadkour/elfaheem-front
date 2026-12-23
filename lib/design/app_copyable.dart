// lib/design/app_copyable.dart — a value that can be copied with one tap (D-2865).
//
//   AppCopyable(value:, child:, label:)   [child] with a small copy mark at its end; a long press copies too, and the
//                                         value is announced to screen readers as an action. `copyValue` is the one
//                                         place that writes the clipboard and says «تم النسخ» (showAppNotice).
//   copyValue(value)                      copy + notice, no widget
//
// Text that is not wrapped in one is still selectable on the web where a screen puts a SelectionArea around it.
library;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';

import 'app_kit.dart';

/// Puts [value] on the clipboard and says so. Blank values are ignored.
Future<void> copyValue(String value) async {
  final v = value.trim();
  if (v.isEmpty) return;
  await Clipboard.setData(ClipboardData(text: v));
  showAppNotice('sr_copied'.tr);
}

class AppCopyable extends StatelessWidget {
  const AppCopyable({super.key, required this.value, required this.child, this.label, this.showMark = true});

  /// What lands on the clipboard (null or blank: [child] is drawn as it is).
  final String? value;
  final Widget child;

  /// What the value is («البريد»): the screen reader's "copy {label}".
  final String? label;

  /// False: only the long press copies (a dense list).
  final bool showMark;

  @override
  Widget build(BuildContext context) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return child;
    final c = context.colors;
    final tip = label == null ? 'sr_copy'.tr : '${'sr_copy'.tr} · $label';
    return Semantics(
      customSemanticsActions: {CustomSemanticsAction(label: tip): () => copyValue(v)},
      child: GestureDetector(
        behavior: HitTestBehavior.deferToChild,
        excludeFromSemantics: true,
        onLongPress: () => copyValue(v),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: child),
          if (showMark)
            ExcludeSemantics(
              child: Tooltip(
              message: tip,
              excludeFromSemantics: true,
              child: InkResponse(
                key: const ValueKey('sr.copy'),
                onTap: () => copyValue(v),
                radius: AppSpace.md,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.xs),
                  child: ExcludeSemantics(child: Icon(Icons.copy_rounded, size: 16, color: c.textMedium)),
                ),
              ),
            )),
        ]),
      ),
    );
  }
}
