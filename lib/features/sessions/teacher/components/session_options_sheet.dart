// lib/features/sessions/teacher/components/session_options_sheet.dart
//
// The teacher's ⋮ of a session (Tea1Course "session options"): the session's actions as one popover, a row per
// action (an icon, the label), going live in the live ink and the destructive ones last, in the danger tone. Plain values: the session
// card builds the options and runs the chosen one after the menu closed.
//
//   showSessionOptionsMenu(anchorContext, options: [SessionOption(...)])  → the chosen id, or null
//   sessionMergeOption()   "Merge this class's videos" (teacher-home C3): the merge pick with the class's videos
//                          picked already; shown only while the merge is on (courseMergeOn)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/features/records/course_merge_api.dart' show courseMergeOn;

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

/// One action of the menu.
class SessionOption {
  const SessionOption({required this.id, required this.icon, required this.label, this.danger = false, this.live = false});

  final String id;
  final IconData icon;
  final String label;

  /// Delete / end: drawn in the danger tone.
  final bool danger;

  /// Go live: drawn in the live ink.
  final bool live;
}

/// The id of [sessionMergeOption].
const kSessionMergeOptionId = 'merge';

/// "Merge this class's videos", or null while the merge is switched off.
SessionOption? sessionMergeOption() =>
    courseMergeOn ? SessionOption(id: kSessionMergeOptionId, icon: Icons.movie_edit, label: 'vmerge_module_action'.tr) : null;

/// The class's ⋮ menu (Tea1Course): a 220 px popover under the button that opened it ([anchor]'s context).
Future<String?> showSessionOptionsMenu(BuildContext anchor, {required List<SessionOption> options}) {
  final box = anchor.findRenderObject()! as RenderBox;
  final overlay = Navigator.of(anchor).overlay!.context.findRenderObject()! as RenderBox;
  final rect = Rect.fromPoints(
    box.localToGlobal(Offset.zero, ancestor: overlay),
    box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay),
  );
  final c = anchor.colors;
  return showMenu<String>(
    context: anchor,
    color: c.cardBg,
    surfaceTintColor: c.cardBg,
    elevation: AppSpace.xs,
    constraints: const BoxConstraints(minWidth: 220, maxWidth: 280),
    menuPadding: const EdgeInsets.all(AppSpace.xs),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.tile)),
    position: RelativeRect.fromRect(Rect.fromLTWH(rect.left, rect.bottom, rect.width, 0), Offset.zero & overlay.size),
    items: sessionOptionEntries(anchor, options),
  );
}

/// The menu's rows: the live action in the live ink, a line before the first dangerous one.
List<PopupMenuEntry<String>> sessionOptionEntries(BuildContext context, List<SessionOption> options) {
  final c = context.colors;
  final out = <PopupMenuEntry<String>>[];
  var lined = false;
  for (final (i, o) in options.indexed) {
    if (o.danger && !lined && i > 0) {
      out.add(PopupMenuDivider(height: AppSpace.sm, color: c.kit.line));
      lined = true;
    }
    final ink = o.live ? c.kit.live.ink : (o.danger ? appInk(context, c.danger) : c.textDark);
    out.add(PopupMenuItem<String>(
      key: ValueKey('session_option.${o.id}'),
      value: o.id,
      height: AppTouch.min,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
      child: Row(children: [
        Icon(o.icon, size: AppIconSize.md, color: o.live || o.danger ? ink : c.textMedium),
        const SizedBox(width: AppSpace.sm),
        Expanded(child: Text(o.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w600))),
      ]),
    ));
  }
  return out;
}
