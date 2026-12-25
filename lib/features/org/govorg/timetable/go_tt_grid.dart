// lib/features/org/govorg/timetable/go_tt_grid.dart — the week grid of «الجدول الدراسي» (plan §4.4, §4.7; T7).
//
// Days are columns (Saturday first, RTL), periods are rows with their clock (AppTime), inside AppHScroll. Three lenses
// (مجموعة / قاعة / محاضر) filter the same grid. A multi-period meeting is ONE card as tall as its periods; two meetings
// of one slot (odd / even weeks, or a clash) sit side by side in lanes.
//
// The client never decides: on pick-up the grid asks `/legal` ONCE and paints every cell from the answer (green «متاح»,
// amber «متاح مع ملاحظة», hatched «غير متاح»); only green and amber accept a drop, a hatched cell shows its reason; the
// drop sends one op and the server re-checks it (a refusal puts the card back with the server's text, T6). Drag is the
// wide-screen shortcut (D-TT-5); tap-to-move («نقل إلى…», go_tt_move_sheet.dart) is always there and is the only way on
// phones, which show one day at a time. Dropping on another card offers «بدِّل مع "…"». Undo / redo: two buttons +
// Ctrl+Z / Ctrl+Y. The host page puts the grid in its scroll view (the grid is as tall as its rows).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../../../core/app_time.dart';
import 'go_tt_build.dart' show goTtS;
import 'go_tt_cell.dart';
import 'go_tt_controller.dart';
import 'go_tt_models.dart';
import 'go_tt_move_sheet.dart';
import 'go_tt_tray.dart';

// ── pure helpers (unit-tested) ─────────────────────────────────────────────

/// The subjects a lens can show: group labels, rooms (id → name) or instructors (id).
List<({String value, String label})> goTtLensOptions(GoTtBoard b, GoTtLens lens) {
  final seen = <String, String>{};
  for (final p in b.places) {
    switch (lens) {
      case GoTtLens.group:
        for (final g in p.groups) {
          seen.putIfAbsent(g, () => g);
        }
      case GoTtLens.room:
        if (p.roomId != null) seen.putIfAbsent('${p.roomId}', () => (p.room ?? '').isEmpty ? '#${p.roomId}' : p.room!);
      case GoTtLens.instructor:
        for (final i in p.instructorIds) {
          seen.putIfAbsent('$i', () => goTtS('gov_tt_instructor_n', 'محاضر {n}', 'Instructor {n}').replaceAll('{n}', '$i'));
        }
    }
  }
  final out = [for (final e in seen.entries) (value: e.key, label: e.value)]..sort((a, z) => a.label.compareTo(z.label));
  return out;
}

/// The meetings the open lens shows; [value] null = every meeting.
List<GoTtPlace> goTtLensPlaces(GoTtBoard b, GoTtLens lens, String? value) {
  if (value == null) return b.places;
  return [
    for (final p in b.places)
      if (switch (lens) {
        GoTtLens.group => p.groups.contains(value),
        GoTtLens.room => '${p.roomId}' == value,
        GoTtLens.instructor => p.instructorIds.any((i) => '$i' == value),
      })
        p
  ];
}

/// Side-by-side lanes of one day: meetings whose periods overlap get different lanes (a parity pair, or a clash the
/// server already reports). Returns each key's lane and the day's lane count (at least 1).
({Map<String, int> lane, int count}) goTtLanes(List<GoTtPlace> dayPlaces, List<int> periodOrder) {
  int at(int pid) {
    final i = periodOrder.indexOf(pid);
    return i < 0 ? periodOrder.length : i;
  }

  final sorted = [...dayPlaces]..sort((a, z) {
      final s = at(a.periodId).compareTo(at(z.periodId));
      return s != 0 ? s : z.periodIds.length.compareTo(a.periodIds.length);
    });
  final ends = <int>[];      // per lane: the first row index after its last meeting
  final lane = <String, int>{};
  for (final p in sorted) {
    final start = at(p.periodId);
    final end = start + (p.periodIds.isEmpty ? 1 : p.periodIds.length);
    var l = ends.indexWhere((e) => e <= start);
    if (l < 0) {
      ends.add(end);
      l = ends.length - 1;
    } else {
      ends[l] = end;
    }
    lane[p.key] = l;
  }
  return (lane: lane, count: ends.isEmpty ? 1 : ends.length);
}

/// The lock ops for [places] that are not locked yet («قفل اليوم» / «قفل كل ما وُزِّع»).
List<Map<String, dynamic>> goTtLockOps(Iterable<GoTtPlace> places) => [
      for (final p in places)
        if (!p.locked) {'op': 'lock', 'key': p.key}
    ];

/// The findings that name [key] (hard, soft).
({bool hard, bool soft}) goTtFindingsOf(GoTtBoard b, String key) {
  var hard = false, soft = false;
  for (final f in b.findings) {
    if (!f.keys.contains(key)) continue;
    if (f.hard) {
      hard = true;
    } else {
      soft = true;
    }
  }
  return (hard: hard, soft: soft);
}

/// The screen-reader sentence of a card.
String goTtCardSemantics(GoTtBoard b, GoTtPlace p) => [
      p.title,
      goTtKindLabel(p.kind),
      goTtSlotText(b, p.day, p.periodIds),
      if ((p.room ?? '').isNotEmpty) p.room!,
      if (p.parity != null) goTtParityLabel(p.parity),
      if (p.locked) goTtS('gov_tt_locked', 'مقفل', 'Locked'),
    ].where((s) => s.isNotEmpty).join('، ');

// ── the grid ───────────────────────────────────────────────────────────────

class GoTtGrid extends StatefulWidget {
  const GoTtGrid({super.key, required this.controller, this.phone});

  final GoTtController controller;

  /// Force the phone day view (null = by width: under [AppWidth.phoneMax]).
  final bool? phone;

  @override
  State<GoTtGrid> createState() => _GoTtGridState();
}

class _GoTtGridState extends State<GoTtGrid> {
  GoTtController get _c => widget.controller;

  GoTtDrag? _drag;
  GoTtLegalMap? _legal;
  String? _hover;                    // "day|period" under the pointer
  GoTtCell? _blocked;                // the hatched cell under the pointer (its reason shows on a refused drop)
  String? _reason;                   // the last refused drop, shown under the toolbar
  String? _day;                      // the phone's day

  // the wide grid's metrics: a day lane, a period row (× the text scale), the time column, the side tray
  static const double _laneW = AppSpace.xxxl * 2 + AppSpace.lg;
  static const double _rowBase = AppSpace.xxxl + AppSpace.md;
  static const double _timeW = AppSpace.xxxl + AppSpace.xl;
  static const double _trayW = AppWidth.chip + AppSpace.xxxl * 2;

  @override
  void initState() {
    super.initState();
    _c.addListener(_changed);
  }

  @override
  void didUpdateWidget(GoTtGrid old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    _c.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  bool get _editable => (_c.board?.canEdit ?? false) && (_c.board?.isDraft ?? false);

  /// The open lens' subject: the controller's (kept over a reload), else the first option.
  String? _lensValue(GoTtBoard b) {
    final opts = goTtLensOptions(b, _c.lens);
    if (_c.lensValue != null && opts.any((o) => o.value == _c.lensValue)) return _c.lensValue;
    return opts.isEmpty ? null : opts.first.value;
  }

  // ── drag ────────────────────────────────────────────────────────────────

  Future<void> _pickUp(GoTtDrag d) async {
    setState(() {
      _drag = d;
      _legal = null;
      _reason = null;
      _blocked = null;
    });
    final m = d.place != null
        ? await _c.legalFor(d.place!)
        : await _c.api.legal(_c.versionId, activityId: d.activityId).then<GoTtLegalMap?>((m) => m, onError: (Object _) => null);
    if (mounted && identical(_drag, d)) setState(() => _legal = m);
  }

  void _dragEnded(bool accepted) {
    final b = _blocked;
    setState(() {
      if (!accepted && b != null) {
        _reason = '${goTtSlotText(_c.board!, b.day, [b.periodId])}: ${b.reasons.isEmpty ? goTtStatusLabel(b.status) : b.reasons.first}';
        showAppNotice(_reason!, error: true);
      }
      _drag = null;
      _legal = null;
      _hover = null;
      _blocked = null;
    });
  }

  Future<void> _dropOnCell(GoTtDrag d, GoTtCell cell) async {
    if (d.place != null) {
      await goTtRunAction(_c, GoTtMoveTo(cell), place: d.place);
    } else {
      await goTtRunAction(_c, GoTtMoveTo(cell), activityId: d.activityId);
    }
  }

  Future<void> _dropOnCard(GoTtDrag d, GoTtPlace target) async {
    final a = d.place;
    if (a == null) return;
    final ok = await appConfirm(context,
        message: goTtS('gov_tt_swap_q', 'بدِّل «{a}» مع «{b}»؟ يتحقق الخادم من صحة التبديل في الاتجاهين.', 'Swap “{a}” with “{b}”? The server checks the swap both ways.')
            .replaceAll('{a}', a.title)
            .replaceAll('{b}', target.title),
        confirmLabel: goTtS('gov_tt_swap', 'بدِّل', 'Swap'));
    if (ok) await _c.swap(a, target);
  }

  // ── actions ─────────────────────────────────────────────────────────────

  Future<void> _open(GoTtPlace p, List<GoTtPlace> lens) => showGoTtMoveSheet(context, _c, place: p, lensPlaces: lens);

  Future<void> _openTray(GoTtTrayItem it) => showGoTtMoveSheet(context, _c, activityId: it.activityId, title: it.title);

  Future<void> _lockMany(List<GoTtPlace> places, String label) async {
    final ops = goTtLockOps(places);
    if (ops.isEmpty) {
      showAppNotice(goTtS('gov_tt_all_locked', 'كل هذه اللقاءات مقفلة.', 'All these meetings are locked.'));
      return;
    }
    await _c.applyFix(GoTtFix(ops: ops, labelAr: label, labelEn: label));
  }

  // ── build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final b = _c.board;
    if (b == null) {
      if (_c.loading) return const AppListSkeleton(items: 4, withAvatar: false);
      return AppEmpty(
        icon: Icons.calendar_view_week_outlined,
        title: goTtS('gov_tt_grid_none', 'تعذَّر عرض الجدول.', 'The timetable could not be shown.'),
        message: _c.notice,
        actionLabel: goTtS('gov_tt_retry', 'أعد المحاولة', 'Try again'),
        onAction: _c.load,
      );
    }
    final value = _lensValue(b);
    final lens = goTtLensPlaces(b, _c.lens, value);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): () => _c.board?.canUndo == true ? _c.undo() : null,
        const SingleActivator(LogicalKeyboardKey.keyY, control: true): () => _c.board?.canRedo == true ? _c.redo() : null,
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true, shift: true): () => _c.board?.canRedo == true ? _c.redo() : null,
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): () => _c.board?.canUndo == true ? _c.undo() : null,
      },
      child: Focus(
        autofocus: true,
        child: LayoutBuilder(builder: (context, box) {
          final phone = widget.phone ?? box.maxWidth < AppWidth.phoneMax;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            _toolbar(context, b, value, lens, phone),
            _notices(context),
            const SizedBox(height: AppSpace.sm),
            if (phone) _dayView(context, b, lens) else _wide(context, b, lens),
          ]);
        }),
      ),
    );
  }

  Widget _toolbar(BuildContext context, GoTtBoard b, String? value, List<GoTtPlace> lens, bool phone) {
    final c = context.colors;
    final opts = goTtLensOptions(b, _c.lens);
    final lensPick = AppDropdown<GoTtLens>(
      key: const ValueKey('tt-lens'),
      value: _c.lens,
      items: [
        DropdownMenuItem(value: GoTtLens.group, child: Text(goTtS('gov_tt_lens_group', 'مجموعة', 'Group'))),
        DropdownMenuItem(value: GoTtLens.room, child: Text(goTtS('gov_tt_lens_room', 'قاعة', 'Room'))),
        DropdownMenuItem(value: GoTtLens.instructor, child: Text(goTtS('gov_tt_lens_instructor', 'محاضر', 'Instructor'))),
      ],
      onChanged: (l) {
        if (l != null) _c.setLens(l);
      },
    );
    final subject = AppDropdown<String>(
      key: const ValueKey('tt-lens-value'),
      value: value,
      hint: Text(goTtS('gov_tt_lens_pick', 'اختر', 'Choose')),
      items: [for (final o in opts) DropdownMenuItem(value: o.value, child: Text(o.label, maxLines: 1, overflow: TextOverflow.ellipsis))],
      onChanged: (v) => _c.setLens(_c.lens, v),
    );
    final undo = AppIconButton(
      key: const ValueKey('tt-undo'),
      icon: Icons.undo_rounded,
      tooltip: goTtS('gov_tt_undo_k', 'تراجع (Ctrl+Z)', 'Undo (Ctrl+Z)'),
      onPressed: b.canUndo && !_c.busy && _editable ? _c.undo : null,
    );
    final redo = AppIconButton(
      key: const ValueKey('tt-redo'),
      icon: Icons.redo_rounded,
      tooltip: goTtS('gov_tt_redo_k', 'إعادة (Ctrl+Y)', 'Redo (Ctrl+Y)'),
      onPressed: b.canRedo && !_c.busy && _editable ? _c.redo : null,
    );
    final lockMenu = PopupMenuButton<String>(
      key: const ValueKey('tt-lock-menu'),
      tooltip: goTtS('gov_tt_lock_menu', 'القفل', 'Locking'),
      enabled: _editable && !_c.busy,
      // the tool carries its name: a lone padlock beside undo / redo said nothing
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.lock_outline_rounded, size: AppIconSize.md, color: c.textMedium),
            const SizedBox(width: AppSpace.xxs),
            Text(goTtS('gov_tt_lock_menu', 'القفل', 'Locking'), style: AppType.label(context)),
            Icon(Icons.arrow_drop_down_rounded, color: c.textMedium),
          ]),
        ),
      ),
      onSelected: (v) {
        if (v == '*') {
          _lockMany(b.places, goTtS('gov_tt_lock_all', 'قفل كل ما وُزِّع', 'Lock everything placed'));
        } else {
          _lockMany([for (final p in lens) if (p.day == v) p], goTtS('gov_tt_lock_day_n', 'قفل يوم {d}', 'Lock {d}').replaceAll('{d}', goTtDayName(v)));
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(value: '*', child: Text(goTtS('gov_tt_lock_all', 'قفل كل ما وُزِّع', 'Lock everything placed'))),
        if (phone && b.days.isNotEmpty)
          PopupMenuItem(value: b.days.contains(_day) ? _day! : b.days.first, child: Text(goTtS('gov_tt_lock_day', 'قفل اليوم', 'Lock the day')))
        else
          for (final d in b.days) PopupMenuItem(value: d, child: Text(goTtS('gov_tt_lock_day_n', 'قفل يوم {d}', 'Lock {d}').replaceAll('{d}', goTtDayName(d)))),
      ],
    );
    final zone = Text(
      goTtS('gov_tt_zone', 'الأوقات بتوقيت {z}', 'Times in {z}').replaceAll('{z}', AppTime.zoneInfo(AppTime.zoneId).label),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: AppType.meta(context),
    );
    if (phone) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        lensPick,
        const SizedBox(height: AppSpace.xs),
        subject,
        const SizedBox(height: AppSpace.xs),
        Row(children: [Expanded(child: zone), undo, redo, lockMenu]),
      ]);
    }
    return Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
      SizedBox(width: AppWidth.chip, child: lensPick),
      SizedBox(width: AppWidth.control * 0.75, child: subject),
      undo,
      redo,
      lockMenu,
      ConstrainedBox(constraints: const BoxConstraints(maxWidth: AppWidth.control), child: zone),
    ]);
  }

  Widget _notices(BuildContext context) {
    final c = context.colors;
    final text = _reason ?? _c.notice;
    if (text == null || text.isEmpty) return const SizedBox.shrink();
    final error = _reason != null || _c.noticeIsError;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.sm),
      child: AppBanner(
        key: const ValueKey('tt-notice'),
        icon: error ? Icons.error_outline_rounded : Icons.info_outline_rounded,
        text: text,
        color: error ? c.danger : c.primary,
        action: AppIconButton(
          icon: Icons.close_rounded,
          tooltip: goTtS('gov_tt_close', 'إغلاق', 'Close'),
          onPressed: () {
            setState(() => _reason = null);
            _c.clearNotice();
          },
        ),
      ),
    );
  }

  // ── wide: the week ────────────────────────────────────────────────────

  Widget _wide(BuildContext context, GoTtBoard b, List<GoTtPlace> lens) {
    final c = context.colors;
    final rowH = MediaQuery.textScalerOf(context).scale(_rowBase);
    final order = [for (final p in b.periods) p.id];
    final lanes = {for (final d in b.days) d: goTtLanes([for (final p in lens) if (p.day == d) p], order)};
    final tray = goTtTrayOf(b);
    final grid = AppHScroll(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(width: _timeW),
          for (final d in b.days)
            Container(
              width: _laneW * lanes[d]!.count,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xs),
              child: Text(goTtDayName(d), maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
            ),
        ]),
        Row(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            width: _timeW,
            child: Column(children: [
              for (final p in b.periods)
                SizedBox(
                  height: rowH,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(end: AppSpace.xs, top: AppSpace.xxs),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(goTtSpanLabel(b, [p.id]), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context)),
                      Flexible(child: Text(AppTime.clockRange(p.from, p.to), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
                    ]),
                  ),
                ),
            ]),
          ),
          for (final d in b.days) _dayColumn(context, b, d, lens, lanes[d]!, rowH),
        ]),
      ]),
    );
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: grid),
      const SizedBox(width: AppSpace.md),
      SizedBox(
        width: _trayW,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text('${goTtS('gov_tt_tray', 'غير موزَّع', 'Unplaced')} (${tray.length})', style: AppType.section(context)),
          const SizedBox(height: AppSpace.xs),
          GoTtTray(items: tray, draggable: true, canEdit: _editable, onPick: _openTray, onDragStarted: _pickUp, onDragEnd: _dragEnded),
        ]),
      ),
    ]);
  }

  Widget _dayColumn(BuildContext context, GoTtBoard b, String d, List<GoTtPlace> lens, ({Map<String, int> lane, int count}) lanes, double rowH) {
    final order = [for (final p in b.periods) p.id];
    final w = _laneW * lanes.count;
    final mine = [for (final p in lens) if (p.day == d) p];
    return SizedBox(
      width: w,
      height: rowH * b.periods.length,
      child: Stack(children: [
        for (var i = 0; i < b.periods.length; i++)
          PositionedDirectional(top: rowH * i, start: 0, width: w, height: rowH, child: _cell(context, b, d, b.periods[i].id)),
        for (final p in mine)
          if (order.contains(p.periodId))
            PositionedDirectional(
              top: rowH * order.indexOf(p.periodId),
              start: _laneW * (lanes.lane[p.key] ?? 0),
              width: _laneW,
              height: rowH * (p.periodIds.isEmpty ? 1 : p.periodIds.length.clamp(1, order.length - order.indexOf(p.periodId))),
              child: Padding(padding: const EdgeInsets.all(AppSpace.hair), child: _card(context, b, p, lens, compact: p.periodIds.length <= 1)),
            ),
      ]),
    );
  }

  Widget _cell(BuildContext context, GoTtBoard b, String d, int pid) {
    final c = context.colors;
    final id = '$d|$pid';
    return DragTarget<GoTtDrag>(
      key: ValueKey('tt-cell-$d-$pid'),
      onWillAcceptWithDetails: (details) {
        final cell = _legal?.at(d, pid);
        final ok = cell?.accepts ?? false;
        setState(() {
          _hover = id;
          _blocked = ok ? null : cell;
        });
        return ok;
      },
      onLeave: (_) {
        final was = _blocked;
        if (_hover == id) setState(() => _hover = null);
        // a drop on this cell calls onLeave first and the drag's end right after: keep the reason until then
        scheduleMicrotask(() {
          if (mounted && identical(_blocked, was) && _hover != id) _blocked = null;
        });
      },
      onAcceptWithDetails: (details) {
        final cell = _legal?.at(d, pid);
        if (cell != null && cell.accepts) _dropOnCell(details.data, cell);
      },
      builder: (context, candidate, rejected) {
        final cell = _legal?.at(d, pid);
        final active = _hover == id;
        return Padding(
          padding: const EdgeInsets.all(AppSpace.hair),
          child: _drag != null && cell != null
              ? GoTtLegalPaint(key: ValueKey('tt-legal-$d-$pid-${cell.status}'), cell: cell, showReason: active, active: active)
              : DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: AppRadius.chipAll,
                    border: Border.all(color: c.divider, width: AppBorder.hairline),
                  ),
                ),
        );
      },
    );
  }

  Widget _card(BuildContext context, GoTtBoard b, GoTtPlace p, List<GoTtPlace> lens, {bool compact = false, bool phone = false}) {
    final f = goTtFindingsOf(b, p.key);
    final card = GoTtCard(
      key: ValueKey('tt-card-${p.key}'),
      place: p,
      semantics: goTtCardSemantics(b, p),
      span: p.periodIds.length > 1 ? goTtSpanLabel(b, p.periodIds) : '',
      warn: f.soft,
      hard: f.hard,
      compact: compact,
      highlight: _drag?.place?.key == p.key,
      onTap: () => _open(p, lens),
      onLock: _editable && !_c.busy ? () => _c.lock(p, !p.locked) : null,
    );
    if (phone || !_editable) return card;
    final target = DragTarget<GoTtDrag>(
      onWillAcceptWithDetails: (d) => d.data.place != null && d.data.place!.key != p.key && !p.locked,
      onAcceptWithDetails: (d) => _dropOnCard(d.data, p),
      builder: (context, cand, rej) => Opacity(opacity: _drag != null && _drag!.place?.key != p.key && cand.isEmpty ? 0.85 : 1, child: card),
    );
    if (p.locked) return target;
    final d = GoTtDrag.place(p);
    return LongPressDraggable<GoTtDrag>(
      data: d,
      feedback: GoTtDragFeedback(label: p.title),
      childWhenDragging: Opacity(opacity: 0.4, child: card),
      onDragStarted: () => _pickUp(d),
      onDragEnd: (e) => _dragEnded(e.wasAccepted),
      child: target,
    );
  }

  // ── phone: one day ────────────────────────────────────────────────────

  Widget _dayView(BuildContext context, GoTtBoard b, List<GoTtPlace> lens) {
    final c = context.colors;
    if (b.days.isEmpty) return const SizedBox.shrink();
    final day = b.days.contains(_day) ? _day! : b.days.first;
    final mine = [for (final p in lens) if (p.day == day) p];
    final tray = goTtTrayOf(b);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    void step(int by) {
      final i = b.days.indexOf(day) + by;
      if (i >= 0 && i < b.days.length) setState(() => _day = b.days[i]);
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (e) {
        final v = e.primaryVelocity ?? 0;
        if (v.abs() < AppSpace.xxxl * 4) return;
        step((v > 0) == rtl ? 1 : -1);      // swipe toward the reading end = the next day
      },
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final d in b.days) AppChip(key: ValueKey('tt-day-$d'), label: goTtDayName(d), selected: d == day, onTap: () => setState(() => _day = d)),
        ]),
        const SizedBox(height: AppSpace.sm),
        AppButton.tonal(
          key: const ValueKey('tt-tray-open'),
          label: '${goTtS('gov_tt_tray', 'غير موزَّع', 'Unplaced')} (${tray.length})',
          icon: Icons.inbox_outlined,
          size: AppButtonSize.sm,
          onPressed: () async {
            final it = await showGoTtTraySheet(context, tray, canEdit: _editable);
            if (it != null && mounted) await _openTray(it);
          },
        ),
        const SizedBox(height: AppSpace.sm),
        for (final p in b.periods) ...[
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.sm, bottom: AppSpace.xxs),
            child: Row(children: [
              Text(goTtSpanLabel(b, [p.id]), style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
              const SizedBox(width: AppSpace.xs),
              Expanded(child: Text(AppTime.clockRange(p.from, p.to), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
            ]),
          ),
          for (final q in mine)
            if (q.periodId == p.id)
              Padding(padding: const EdgeInsets.only(bottom: AppSpace.xs), child: _card(context, b, q, lens, phone: true))
            else if (q.periodIds.contains(p.id))
              Padding(
                padding: const EdgeInsetsDirectional.only(start: AppSpace.sm, bottom: AppSpace.xs),
                child: Text(goTtS('gov_tt_continues', 'يستمر: {t}', 'Continues: {t}').replaceAll('{t}', q.title),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              ),
          if (!mine.any((q) => q.periodIds.contains(p.id) || q.periodId == p.id))
            Text(goTtS('gov_tt_free', 'لا لقاءات', 'No meetings'), style: AppType.meta(context).copyWith(color: c.textLight)),
        ],
      ]),
    );
  }
}
