// lib/features/org/govorg/timetable/go_tt_move_sheet.dart — tap-to-move «نقل إلى…» (plan §4.4, UX-R52, D-TT-5): the
// primary, always-present way to move a meeting (phone, keyboard, screen reader). The sheet asks the server's legal map
// once and shows it as the best 5 slots with their reasons, then the full week; a blocked slot shows its reason and never
// moves; a slot held by another meeting offers «بدِّل مع "…"» (the server re-checks the swap both ways). The same sheet
// places a meeting from the tray. The client never decides: every status here is the server's.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'go_tt_build.dart' show goTtS;
import 'go_tt_cell.dart';
import 'go_tt_controller.dart';
import 'go_tt_models.dart';

/// Every accepting cell of [m], `ok` before `warn`, in week order (day, then period); the meeting's own slot left out.
/// Only ordering happens here: whether a cell is legal is the server's answer.
List<GoTtCell> goTtBestSlots(GoTtBoard b, GoTtLegalMap m, {GoTtPlace? current, int n = 5}) {
  int dayAt(String d) {
    final i = b.days.indexOf(d);
    return i < 0 ? b.days.length : i;
  }

  int perAt(int p) {
    final i = b.periods.indexWhere((q) => q.id == p);
    return i < 0 ? b.periods.length : i;
  }

  final out = [
    for (final c in m.cells)
      if (c.accepts && !(current != null && c.day == current.day && c.periodId == current.periodId)) c
  ]..sort((a, z) {
      final s = (a.status == 'ok' ? 0 : 1).compareTo(z.status == 'ok' ? 0 : 1);
      if (s != 0) return s;
      final d = dayAt(a.day).compareTo(dayAt(z.day));
      return d != 0 ? d : perAt(a.periodId).compareTo(perAt(z.periodId));
    });
  return out.length > n ? out.sublist(0, n) : out;
}

/// The meetings of [places] that START at (day, period): the ones a swap would exchange with.
List<GoTtPlace> goTtStartingAt(List<GoTtPlace> places, String day, int periodId, {String? except}) =>
    [for (final p in places) if (p.day == day && p.periodId == periodId && p.key != except) p];

/// What the sheet asks the grid to do.
sealed class GoTtMoveAction {
  const GoTtMoveAction();
}

class GoTtMoveTo extends GoTtMoveAction {
  const GoTtMoveTo(this.cell, {this.parity, this.parityChanged = false});

  final GoTtCell cell;
  final String? parity;
  final bool parityChanged;
}

class GoTtSwapWith extends GoTtMoveAction {
  const GoTtSwapWith(this.other);

  final GoTtPlace other;
}

class GoTtToggleLock extends GoTtMoveAction {
  const GoTtToggleLock();
}

class GoTtUnplace extends GoTtMoveAction {
  const GoTtUnplace();
}

/// The sheet's body over plain values ([legal] null = still loading). [place] null = placing a tray item ([title]).
class GoTtMovePanel extends StatefulWidget {
  const GoTtMovePanel({
    super.key,
    required this.board,
    required this.title,
    required this.onAction,
    this.place,
    this.legal,
    this.lensPlaces = const [],
    this.canEdit = true,
    this.error,
  });

  final GoTtBoard board;
  final GoTtPlace? place;
  final String title;
  final GoTtLegalMap? legal;

  /// The meetings of the open lens (who a slot is held by, for «بدِّل مع»).
  final List<GoTtPlace> lensPlaces;
  final bool canEdit;
  final String? error;
  final ValueChanged<GoTtMoveAction> onAction;

  @override
  State<GoTtMovePanel> createState() => _GoTtMovePanelState();
}

class _GoTtMovePanelState extends State<GoTtMovePanel> {
  late String? _parity = widget.place?.parity;
  GoTtCell? _picked;

  bool get _parityShown => widget.place != null && (widget.place!.parity != null || widget.board.places.any((p) => p.parity != null));

  void _moveTo(GoTtCell cell) =>
      widget.onAction(GoTtMoveTo(cell, parity: _parity, parityChanged: _parity != widget.place?.parity));

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final b = widget.board;
    final p = widget.place;
    final m = widget.legal;
    final editable = widget.canEdit && b.isDraft;
    final best = m == null ? const <GoTtCell>[] : goTtBestSlots(b, m, current: p);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (p != null) ...[
        Text(goTtSlotText(b, p.day, p.periodIds), style: AppType.meta(context)),
        const SizedBox(height: AppSpace.xxs),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppStatusBadge(label: goTtKindLabel(p.kind), tone: AppTone.brand, dense: true),
          if (p.room != null && p.room!.isNotEmpty) AppStatusBadge(label: p.room!, tone: AppTone.neutral, icon: Icons.meeting_room_outlined, dense: true),
          if (p.parity != null) AppStatusBadge(label: goTtParityLabel(p.parity), tone: AppTone.info, dense: true),
          if (p.locked) AppStatusBadge(label: goTtS('gov_tt_locked', 'مقفل', 'Locked'), tone: AppTone.gold, icon: Icons.lock_rounded, dense: true),
        ]),
        if (editable) ...[
          const SizedBox(height: AppSpace.sm),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            AppButton.tonal(
              key: const ValueKey('tt-sheet-lock'),
              label: p.locked ? goTtS('gov_tt_unlock', 'فتح القفل', 'Unlock') : goTtS('gov_tt_lock', 'قفل', 'Lock'),
              icon: p.locked ? Icons.lock_open_rounded : Icons.lock_rounded,
              size: AppButtonSize.sm,
              onPressed: () => widget.onAction(const GoTtToggleLock()),
            ),
            if (!p.locked)
              AppButton.ghost(
                key: const ValueKey('tt-sheet-unplace'),
                label: goTtS('gov_tt_unplace', 'أعده إلى غير الموزَّع', 'Back to unplaced'),
                icon: Icons.move_to_inbox_outlined,
                size: AppButtonSize.sm,
                onPressed: () => widget.onAction(const GoTtUnplace()),
              ),
          ]),
        ],
      ],
      if (editable && _parityShown && !(p?.locked ?? false)) ...[
        const SizedBox(height: AppSpace.md),
        Text(goTtS('gov_tt_parity_q', 'يتكرر اللقاء في', 'The meeting repeats in'), style: AppType.label(context)),
        const SizedBox(height: AppSpace.xxs),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final v in const [null, 'odd', 'even'])
            AppChip(key: ValueKey('tt-parity-${v ?? 'every'}'), label: goTtParityLabel(v), selected: _parity == v, onTap: () => setState(() => _parity = v)),
        ]),
      ],
      if (widget.error != null) ...[
        const SizedBox(height: AppSpace.sm),
        AppBanner(icon: Icons.error_outline_rounded, text: widget.error!, color: c.danger),
      ],
      if (editable && !(p?.locked ?? false)) ...[
        AppSectionTitle(goTtS('gov_tt_best', 'أفضل المواعيد', 'Best slots')),
        if (m == null)
          const AppListSkeleton(items: 3, withAvatar: false)
        else if (best.isEmpty)
          Text(goTtS('gov_tt_best_none', 'لا يوجد موعد متاح لهذا اللقاء. افتح «الملاحظات» لعرض الحلول.', 'No slot is available for this meeting. Open Notes for the fixes.'),
              style: AppType.body(context))
        else
          for (final cell in best) _BestRow(board: b, cell: cell, span: p?.periodIds.length ?? 1, onTap: () => _moveTo(cell)),
        if (m != null) ...[
          AppSectionTitle(goTtS('gov_tt_all_slots', 'كل المواعيد', 'Every slot')),
          AppHScroll(
            child: _MiniWeek(
              board: b,
              legal: m,
              current: p,
              picked: _picked,
              onPick: (cell) => cell.accepts ? _moveTo(cell) : setState(() => _picked = cell),
            ),
          ),
          if (_picked != null) ...[
            const SizedBox(height: AppSpace.sm),
            _BlockedNote(
              board: b,
              cell: _picked!,
              swapWith: p == null ? const [] : goTtStartingAt(widget.lensPlaces, _picked!.day, _picked!.periodId, except: p.key),
              onSwap: (o) => widget.onAction(GoTtSwapWith(o)),
            ),
          ],
        ],
      ] else if (p != null && p.locked && editable)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.md),
          child: Text(goTtS('gov_tt_locked_hint', 'هذا اللقاء مقفل؛ افتح القفل لنقله.', 'This meeting is locked; unlock it to move it.'), style: AppType.body(context)),
        ),
      const SizedBox(height: AppSpace.md),
    ]);
  }
}

class _BestRow extends StatelessWidget {
  const _BestRow({required this.board, required this.cell, required this.span, required this.onTap});

  final GoTtBoard board;
  final GoTtCell cell;
  final int span;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ids = [for (final q in board.periods) q.id];
    final i = ids.indexOf(cell.periodId);
    final pids = i < 0 ? [cell.periodId] : ids.sublist(i, (i + span).clamp(i + 1, ids.length));
    final tone = appKitTone(context, goTtStatusTone(cell.status));
    final note = cell.reasons.isEmpty ? goTtStatusLabel(cell.status) : cell.reasons.join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: AppCard(
        key: ValueKey('tt-best-${cell.day}-${cell.periodId}'),
        padding: const EdgeInsets.all(AppSpace.sm),
        onTap: onTap,
        child: Row(children: [
          Icon(goTtStatusIcon(cell.status), size: AppIconSize.md, color: tone.color),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(goTtSlotText(board, cell.day, pids), style: AppType.row(context)),
              Text(note, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
          const SizedBox(width: AppSpace.xs),
          Flexible(
            flex: 0,
            child: Text(goTtS('gov_tt_move_here', 'انقل هنا', 'Move here'),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.primary, fontWeight: FontWeight.w600)),
          ),
        ]),
      ),
    );
  }
}

/// The whole legal map as a small week (days × periods): tap a green / amber slot to move there, a hatched one to read why.
class _MiniWeek extends StatelessWidget {
  const _MiniWeek({required this.board, required this.legal, required this.onPick, this.current, this.picked});

  final GoTtBoard board;
  final GoTtLegalMap legal;
  final GoTtPlace? current;
  final GoTtCell? picked;
  final ValueChanged<GoTtCell> onPick;

  static const double _cellW = AppSpace.xxxl + AppSpace.sm;
  static const double _headW = AppSpace.xxxl;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rowH = MediaQuery.textScalerOf(context).scale(AppTouch.min);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Row(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(width: _headW),
        for (final p in board.periods)
          SizedBox(
            width: _cellW,
            child: Text(p.label.isEmpty ? '${p.id}' : p.label, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ),
      ]),
      for (final d in board.days)
        Row(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: _headW, child: Text(goTtDayName(d), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
          for (final p in board.periods)
            Builder(builder: (context) {
              final cell = legal.at(d, p.id) ?? GoTtCell(day: d, periodId: p.id);
              final here = current != null && current!.day == d && current!.periodId == p.id;
              return SizedBox(
                width: _cellW,
                height: rowH,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.hair),
                  child: Semantics(
                    button: true,
                    label: '${goTtSlotText(board, d, [p.id])}: ${here ? goTtS('gov_tt_here_now', 'موعده الحالي', 'Its current slot') : goTtStatusLabel(cell.status)}',
                    excludeSemantics: true,
                    child: InkWell(
                      key: ValueKey('tt-mini-$d-${p.id}'),
                      borderRadius: AppRadius.chipAll,
                      onTap: here ? null : () => onPick(cell),
                      child: here
                          ? DecoratedBox(
                              decoration: BoxDecoration(color: c.primaryTint, borderRadius: AppRadius.chipAll, border: Border.all(color: c.primary, width: AppBorder.strong)),
                              child: Center(child: Icon(Icons.place_rounded, size: AppIconSize.xs, color: c.primary)),
                            )
                          : GoTtLegalPaint(cell: cell, active: picked == cell),
                    ),
                  ),
                ),
              );
            }),
        ]),
    ]);
  }
}

/// Why a picked slot cannot be used, and «بدِّل مع "…"» when another meeting starts there.
class _BlockedNote extends StatelessWidget {
  const _BlockedNote({required this.board, required this.cell, required this.swapWith, required this.onSwap});

  final GoTtBoard board;
  final GoTtCell cell;
  final List<GoTtPlace> swapWith;
  final ValueChanged<GoTtPlace> onSwap;

  @override
  Widget build(BuildContext context) {
    final reason = cell.reasons.isEmpty ? goTtStatusLabel(cell.status) : cell.reasons.join(' · ');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppBanner(icon: Icons.block_rounded, text: '${goTtSlotText(board, cell.day, [cell.periodId])}: $reason', color: context.colors.warning),
      for (final o in swapWith)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: AppButton.secondary(
            key: ValueKey('tt-swap-${o.key}'),
            label: goTtS('gov_tt_swap_with', 'بدِّل مع «{t}»', 'Swap with “{t}”').replaceAll('{t}', o.title),
            icon: Icons.swap_horiz_rounded,
            onPressed: o.locked ? null : () => onSwap(o),
          ),
        ),
    ]);
  }
}

/// Opens «نقل إلى…» for [place] (or «وزِّع» for a tray item: [activityId] + [title]) and runs the chosen action on [c].
/// The legal map is asked once, when the sheet opens.
Future<void> showGoTtMoveSheet(BuildContext context, GoTtController c,
    {GoTtPlace? place, int? activityId, String? title, List<GoTtPlace> lensPlaces = const []}) async {
  final b = c.board;
  if (b == null) return;
  final legal = !(b.canEdit && b.isDraft)
      ? Future<GoTtLegalMap?>.value(const GoTtLegalMap())
      : place != null
          ? c.legalFor(place)
          : c.api.legal(c.versionId, activityId: activityId).then<GoTtLegalMap?>((m) => m, onError: (Object _) => null);
  final heading = place != null ? goTtS('gov_tt_move_to', 'نقل «{t}» إلى…', 'Move “{t}” to…').replaceAll('{t}', place.title) : goTtS('gov_tt_place_t', 'وزِّع «{t}»', 'Place “{t}”').replaceAll('{t}', title ?? '');
  final action = await showAppSheet<GoTtMoveAction>(
    context,
    (ctx) => AppSheetContent(
      title: heading,
      icon: Icons.open_with_rounded,
      children: [
        FutureBuilder<GoTtLegalMap?>(
          future: legal,
          builder: (ctx, snap) => GoTtMovePanel(
            board: b,
            place: place,
            title: title ?? place?.title ?? '',
            legal: snap.connectionState == ConnectionState.done ? (snap.data ?? const GoTtLegalMap()) : null,
            error: snap.connectionState == ConnectionState.done && snap.data == null ? c.notice : null,
            lensPlaces: lensPlaces,
            canEdit: b.canEdit,
            onAction: (a) => Navigator.of(ctx).pop(a),
          ),
        ),
      ],
    ),
  );
  if (action == null) return;
  await goTtRunAction(c, action, place: place, activityId: activityId);
}

/// Runs one sheet / drop action through the controller (optimistic, server-checked).
Future<bool> goTtRunAction(GoTtController c, GoTtMoveAction a, {GoTtPlace? place, int? activityId}) async {
  switch (a) {
    case GoTtMoveTo(:final cell, :final parity, :final parityChanged):
      if (place == null) return c.place(activityId ?? 0, cell.day, cell.periodId, roomId: cell.roomId);
      if (parityChanged) {
        // the parity can go back to «كل أسبوع» (null): sent explicitly, the server re-checks the move with it
        return c.applyFix(GoTtFix(ops: [
          {'op': 'move', 'key': place.key, 'day': cell.day, 'period_id': cell.periodId, 'room_id': ?cell.roomId, 'parity': parity}
        ], labelAr: 'نقل', labelEn: 'Move'));
      }
      return c.move(place, cell.day, cell.periodId, roomId: cell.roomId);
    case GoTtSwapWith(:final other):
      return place == null ? false : c.swap(place, other);
    case GoTtToggleLock():
      return place == null ? false : c.lock(place, !place.locked);
    case GoTtUnplace():
      return place == null ? false : c.unplace(place);
  }
}
