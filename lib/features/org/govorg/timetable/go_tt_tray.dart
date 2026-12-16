// lib/features/org/govorg/timetable/go_tt_tray.dart — the tray «غير موزَّع» (plan §4.4): the meetings still waiting
// for a slot, in the server's order (hardest first). At the side of the grid on wide screens (each row can be dragged
// onto the grid), a bottom sheet on phones; a tap always opens «وزِّع» (the same legal map as a move).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../../../core/plural.dart';
import '../../../admin/admin_common.dart' show asInt, asStr;
import 'go_tt_build.dart' show goTtS;
import 'go_tt_models.dart';

/// What is being dragged: a placed meeting (a move) or a tray activity (a place).
class GoTtDrag {
  const GoTtDrag.place(GoTtPlace this.place)
      : activityId = null,
        title = '';

  const GoTtDrag.tray(int this.activityId, this.title) : place = null;

  final GoTtPlace? place;
  final int? activityId;
  final String title;

  String get label => place?.title ?? title;
}

/// One tray row as the server sends it (`{id, title, left}`).
class GoTtTrayItem {
  const GoTtTrayItem({required this.activityId, required this.title, this.left = 1, this.kind = ''});

  factory GoTtTrayItem.fromJson(Map<String, dynamic> j) =>
      GoTtTrayItem(activityId: asInt(j['id'] ?? j['activity_id']), title: asStr(j['title']), left: asInt(j['left'] ?? 1), kind: asStr(j['kind']));

  final int activityId;
  final String title;
  final int left;
  final String kind;
}

List<GoTtTrayItem> goTtTrayOf(GoTtBoard b) => [for (final j in b.tray) GoTtTrayItem.fromJson(j)];

/// "بقي لقاءان" — the meetings an activity still needs.
String goTtLeftText(int n) => countText(n,
    ar1: 'بقي لقاء واحد', ar2: 'بقي لقاءان', arFew: 'بقيت {n} لقاءات', arMany: 'بقي {n} لقاءً', en1: '1 meeting left', en: '{n} meetings left');

class GoTtTray extends StatelessWidget {
  const GoTtTray({super.key, required this.items, required this.onPick, this.draggable = false, this.canEdit = true, this.onDragStarted, this.onDragEnd});

  final List<GoTtTrayItem> items;
  final ValueChanged<GoTtTrayItem> onPick;

  /// Wide screens: a row can also be dragged onto the grid (a shortcut; the tap stays).
  final bool draggable;
  final bool canEdit;

  /// The grid asks the legal map on pick-up and clears it at the end ([onDragEnd] gets `wasAccepted`).
  final ValueChanged<GoTtDrag>? onDragStarted;
  final ValueChanged<bool>? onDragEnd;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Row(children: [
          Icon(Icons.check_circle_outline_rounded, size: AppIconSize.md, color: appToneColor(context, AppTone.success)),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text(goTtS('gov_tt_tray_empty', 'وُزِّعت كل اللقاءات.', 'Every meeting is placed.'), style: AppType.body(context))),
        ]),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (final it in items)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xs),
          child: _row(context, c, it),
        ),
    ]);
  }

  Widget _row(BuildContext context, ThemeConfigProvider c, GoTtTrayItem it) {
    final tile = AppCard(
      key: ValueKey('tt-tray-${it.activityId}'),
      padding: const EdgeInsets.all(AppSpace.sm),
      onTap: canEdit ? () => onPick(it) : null,
      child: Row(children: [
        Icon(draggable && canEdit ? Icons.drag_indicator_rounded : Icons.event_busy_outlined, size: AppIconSize.md, color: c.textLight),
        const SizedBox(width: AppSpace.xs),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(it.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
            Text(goTtLeftText(it.left), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
        ),
      ]),
    );
    final labelled = Semantics(
      label: '${it.title}، ${goTtLeftText(it.left)}',
      hint: canEdit ? goTtS('gov_tt_tray_hint', 'اضغط لاختيار موعد', 'Tap to choose a slot') : null,
      child: tile,
    );
    if (!draggable || !canEdit) return labelled;
    final d = GoTtDrag.tray(it.activityId, it.title);
    return LongPressDraggable<GoTtDrag>(
      data: d,
      onDragStarted: onDragStarted == null ? null : () => onDragStarted!(d),
      onDragEnd: onDragEnd == null ? null : (e) => onDragEnd!(e.wasAccepted),
      feedback: GoTtDragFeedback(label: it.title),
      childWhenDragging: Opacity(opacity: 0.4, child: labelled),
      child: labelled,
    );
  }
}

/// The floating chip under the finger / pointer while dragging.
class GoTtDragFeedback extends StatelessWidget {
  const GoTtDragFeedback({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      type: MaterialType.transparency,
      child: Container(
        decoration: BoxDecoration(color: c.primary, borderRadius: AppRadius.chipAll, boxShadow: AppElevation.of(context, 2)),
        child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppWidth.chip),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.onHero)),
        ),
      ),
      ),
    );
  }
}

/// The tray as a bottom sheet (phones). Returns the picked row.
Future<GoTtTrayItem?> showGoTtTraySheet(BuildContext context, List<GoTtTrayItem> items, {bool canEdit = true}) => showAppSheet<GoTtTrayItem>(
      context,
      (ctx) => AppSheetContent(
        title: goTtS('gov_tt_tray', 'غير موزَّع', 'Unplaced'),
        icon: Icons.inbox_outlined,
        children: [GoTtTray(items: items, canEdit: canEdit, onPick: (it) => Navigator.of(ctx).pop(it))],
      ),
      mode: AppSheetMode.bottom,
    );
