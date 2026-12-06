// lib/features/notebook/notebook_editor.dart
//
// The two ways to write in the دفتر (SubjectProfile `nEdit`): with a finger or a stylus — the FIRST mode (D-1961) — and
// with the keyboard (tool chips عنوان · نقاط · تظليل · معادلة, one line at a time onto the ruled sheet). The page being
// written is held by the panel / workspace; these widgets only report changes.
//
// The pen page is the live room's whiteboard (D-1961), not a copy of it: [NotebookPenEditor] keeps a BoardController
// on this device ([BoardController.openLocal]) and draws its WhiteboardStage (pen and highlighter through the
// annotation ink filter with pressure and palm rejection, shapes, text boxes, select / move, eraser, laser, pinch
// zoom, the hand, continuous pages) and its WhiteboardDock (tools, colours, sizes, undo / redo); the Board sheet
// (`showWhiteboardOptionsSheet`, `solo`) gives the page format, the paper, Save as PNG, clear and delete page. The
// notebook adds a page bar (pages of the board) and the page's typed blocks — time stamps, captured video frames — as
// a rail above the board. What is drawn is stored as the ink's `b` (notebook_board.dart).
//
// Captured video frames are pinned ON the page like photos (notebook_photos.dart): moved, resized and turned by hand,
// their place kept in the board's `ph`. A frame not pinned yet (a page from before) stays on the rail, where a tap
// shows it large with "Pin it on the page".
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/live/room/whiteboard/board_controller.dart';
import 'package:flutter_education_app/features/live/room/whiteboard/board_protocol.dart' show BoardBackground;
import 'package:flutter_education_app/features/live/room/whiteboard/board_painter.dart' show boardInkColors;
import 'package:flutter_education_app/features/live/room/whiteboard/board_toolbar.dart' show boardHandleKey, boardToolLabel, kBoardDockWideWidth;
import 'package:flutter_education_app/features/live/room/whiteboard/board_view.dart' show WhiteboardDock, showWhiteboardOptionsSheet;
import 'package:flutter_education_app/features/live/room/whiteboard/board_stage.dart' show WhiteboardStage;
import 'package:flutter_education_app/features/notebook/notebook_board.dart';
import 'package:flutter_education_app/features/notebook/notebook_models.dart';
import 'package:flutter_education_app/features/notebook/notebook_paper.dart';
import 'package:flutter_education_app/features/notebook/notebook_photos.dart';

/// The tray the tools sit in (`nb-tools`): a soft well, chips wrapping onto a second row when they do not fit.
class NotebookToolTray extends StatelessWidget {
  const NotebookToolTray({super.key, required this.children, this.scroll = false});

  final List<Widget> children;

  /// One scrolling row instead of wrapping (a short editor keeps its height for the page).
  final bool scroll;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: context.colors.kit.track, borderRadius: BorderRadius.circular(AppRadius.tile)),
    child: Padding(
      padding: const EdgeInsets.all(AppSpace.xs),
      child: scroll
          ? SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (i, w) in children.indexed) ...[if (i > 0) const SizedBox(width: AppSpace.xs), w],
                ],
              ),
            )
          : Wrap(
              spacing: AppSpace.xs,
              runSpacing: AppSpace.xxs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: children,
            ),
    ),
  );
}

/// The pen page's tray (`nb-tools`, the ref's 027): the three drawing tools as chips, undo, then the ink colours as
/// rings, and "more" for the room's full dock. Plain values: tests pump it directly.
class NotebookPenTray extends StatelessWidget {
  const NotebookPenTray({
    super.key,
    required this.tool,
    required this.colors,
    required this.colorArgb,
    required this.canUndo,
    required this.moreOpen,
    this.onTool,
    this.onColor,
    this.onUndo,
    this.onMore,
    this.compact = false,
  });

  final BoardTool tool;

  /// One scrolling row (a short editor).
  final bool compact;
  final List<Color> colors;
  final int colorArgb;
  final bool canUndo, moreOpen;
  final ValueChanged<BoardTool>? onTool;
  final ValueChanged<Color>? onColor;
  final VoidCallback? onUndo, onMore;

  static const _tools = [BoardTool.pen, BoardTool.highlighter, BoardTool.eraser];

  /// The first four inks (the ref shows four), with the one in use kept in sight; the rest are in "more".
  List<Color> get _shown {
    final first = colors.take(4).toList();
    final used = colors.where((c) => c.toARGB32() == colorArgb);
    if (used.isNotEmpty && !first.contains(used.first)) first[3] = used.first;
    return first;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final divider = SizedBox(
      height: AppSpace.lg,
      child: VerticalDivider(width: AppSpace.sm, thickness: AppBorder.hairline, color: c.kit.line),
    );
    return NotebookToolTray(
      scroll: compact,
      children: [
        for (final tl in _tools)
          AppChip(
            key: ValueKey('nb.pen.${tl.name}'),
            label: boardToolLabel(tl),
            selected: tool == tl,
            onTap: onTool == null ? null : () => onTool!(tl),
          ),
        AppIconButton(
          key: const ValueKey('nb.pen.undo'),
          icon: Icons.undo_rounded,
          tooltip: 'nb_pen_undo'.tr,
          onPressed: canUndo ? onUndo : null,
        ),
        divider,
        for (final col in _shown)
          _InkSwatch(
            key: ValueKey('nb.pen.color.${col.toARGB32()}'),
            color: col,
            selected: col.toARGB32() == colorArgb,
            onTap: onColor == null ? null : () => onColor!(col),
          ),
        divider,
        AppIconButton(
          key: const ValueKey('nb.pen.more'),
          icon: moreOpen ? Icons.expand_less_rounded : Icons.tune_rounded,
          tooltip: 'nb_pen_more'.tr,
          onPressed: onMore,
        ),
      ],
    );
  }
}

/// One ink colour: a disc in a ring (the colour in use has the strong ring), a 48 px target.
class _InkSwatch extends StatelessWidget {
  const _InkSwatch({super.key, required this.color, required this.selected, this.onTap});

  final Color color;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      child: InkResponse(
        onTap: onTap,
        radius: (AppTouch.min - AppSpace.sm) / 2,
        child: SizedBox(
          width: AppTouch.min - AppSpace.sm,
          height: AppTouch.min - AppSpace.sm,
          child: Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? c.kit.live.color : c.kit.line,
                  width: selected ? AppBorder.strong : AppBorder.hairline,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.xxs),
                child: DecoratedBox(
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                  child: const SizedBox.square(dimension: AppSpace.lg),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// With the keyboard
// ═════════════════════════════════════════════════════════════════════════════

/// The chips of the keyboard mode; a chip on = the kind of the line being typed (off = a plain paragraph).
const List<(NoteBlockKind, String)> kNotebookTypeTools = [
  (NoteBlockKind.heading, 'sb_nb_tool_heading'),
  (NoteBlockKind.bullet, 'sb_nb_tool_bullets'),
  (NoteBlockKind.highlight, 'sb_nb_tool_highlight'),
  (NoteBlockKind.equation, 'sb_nb_tool_equation'),
];

class NotebookTypedEditor extends StatefulWidget {
  const NotebookTypedEditor({
    super.key,
    required this.caption,
    required this.blocks,
    required this.onBlocks,
    required this.controller,
    required this.kind,
    required this.onKind,
    this.autofocus = true,
    this.onLine,
  });

  final String caption;
  final List<NoteBlock> blocks;
  final ValueChanged<List<NoteBlock>> onBlocks;

  /// The line being typed (the panel saves what is still in it).
  final TextEditingController controller;
  final NoteBlockKind kind;
  final ValueChanged<NoteBlockKind> onKind;
  final bool autofocus;

  /// The line being typed changed (the workspace saves by itself a moment after the student stops).
  final VoidCallback? onLine;

  @override
  State<NotebookTypedEditor> createState() => _NotebookTypedEditorState();
}

class _NotebookTypedEditorState extends State<NotebookTypedEditor> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _commit() {
    final text = widget.controller.text.trim();
    if (text.isNotEmpty) {
      widget.onBlocks([...widget.blocks, NoteBlock(widget.kind, text)]);
      widget.controller.clear();
      // a heading is one line: the next line is a paragraph again
      if (widget.kind == NoteBlockKind.heading) widget.onKind(NoteBlockKind.paragraph);
    }
    _focus.requestFocus();
  }

  void _remove(int i) => widget.onBlocks([...widget.blocks]..removeAt(i));

  TextStyle _style(BuildContext context) {
    final c = context.colors;
    return switch (widget.kind) {
      NoteBlockKind.heading => AppType.pageTitle(context).copyWith(color: c.kit.hot),
      NoteBlockKind.equation => AppType.bodyStrong(context).copyWith(color: c.textDark),
      _ => AppType.body(context).copyWith(color: c.textDark),
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NotebookToolTray(
          children: [
            for (final (kind, key) in kNotebookTypeTools)
              AppChip(
                label: key.tr,
                selected: widget.kind == kind,
                onTap: () => widget.onKind(widget.kind == kind ? NoteBlockKind.paragraph : kind),
              ),
          ],
        ),
        const SizedBox(height: AppSpace.md),
        NotebookPaper(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.caption, style: AppType.meta(context).copyWith(color: c.textLight)),
              const SizedBox(height: AppSpace.xs),
              for (final (i, b) in widget.blocks.indexed)
                GestureDetector(
                  key: ValueKey('nb.block.$i'),
                  behavior: HitTestBehavior.opaque,
                  onLongPress: () => _remove(i),
                  child: NotebookBlockView(block: b),
                ),
              if (widget.kind == NoteBlockKind.bullet)
                Text('•', style: AppType.body(context).copyWith(color: c.kit.hot)),
              TextField(
                controller: widget.controller,
                focusNode: _focus,
                autofocus: widget.autofocus,
                minLines: 1,
                maxLines: null,
                textInputAction: TextInputAction.next,
                onChanged: widget.onLine == null ? null : (_) => widget.onLine!(),
                onSubmitted: (_) => _commit(),
                onEditingComplete: _commit,
                cursorColor: c.kit.live.color,
                style: _style(context),
                decoration: InputDecoration(
                  isDense: true,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
                  hintText: 'sb_nb_type_hint'.tr,
                  hintStyle: AppType.body(context).copyWith(color: c.textLight),
                ),
              ),
              const SizedBox(height: AppSpace.xl),
            ],
          ),
        ),
      ],
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// With a finger or a stylus: the whiteboard
// ═════════════════════════════════════════════════════════════════════════════

/// The height of the tool dock under the page: one row on a wide editor, two rows otherwise (its panels open over
/// the page, as in the room).
double notebookDockHeight(double width) => width >= kBoardDockWideWidth ? 64 : 112;

/// The pen page's height when its parent gives it no bound (a scrolling column).
double notebookPenFallbackHeight(BuildContext context) =>
    (MediaQuery.sizeOf(context).height * 0.72).clamp(360.0, 900.0).toDouble();

class NotebookPenEditor extends StatefulWidget {
  const NotebookPenEditor({
    super.key,
    required this.caption,
    required this.blocks,
    required this.ink,
    required this.onInk,
    this.keyboard,
    this.barLeading = const [],
    this.barTrailing = const [],
    this.showCaption = true,
  });

  final String caption;

  /// The typed part of the page (time stamps, captured frames, lines): a rail above the board.
  final List<NoteBlock> blocks;

  /// Null: a new page (a blank portrait sheet).
  final NoteInk? ink;
  final ValueChanged<NoteInk> onInk;

  /// The board's keys on a hardware keyboard (tools, Ctrl+Z…). Null: web / desktop only.
  final bool? keyboard;

  /// Extra controls on the page bar, before the pager and after the page options (the quick notes over a video put
  /// their close and time buttons there).
  final List<Widget> barLeading;
  final List<Widget> barTrailing;
  final bool showCaption;

  @override
  State<NotebookPenEditor> createState() => _NotebookPenEditorState();
}

class _NotebookPenEditorState extends State<NotebookPenEditor> {
  late final BoardController _c = BoardController(localIdentity: kNotebookBoardAuthor, autoFlush: false);

  /// The ink this editor last reported (the parent hands it back a frame later: not a reason to reopen).
  NoteInk? _sent;
  BoardBackground? _bg;
  bool _keys = false;

  /// The room's full tool dock (select, hand, text, shapes, laser) under the board: off until asked for.
  bool _more = false;

  /// The frames pinned on the board's pages, the one selected, and the one being moved (lifted).
  List<NotePhoto> _photos = const [];
  String? _selected, _moving;

  /// The page's frames by key (their picture and time).
  Map<String, NoteBlock> get _frames => {
    for (final b in widget.blocks)
      if (b.isImage && b.imageKey != null) b.imageKey!: b,
  };

  bool get _keyboardOn =>
      widget.keyboard ??
      (kIsWeb ||
          defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.linux);

  @override
  void initState() {
    super.initState();
    _open(widget.ink);
    _c.scene.settled.addListener(_onBoard);
    if (_keyboardOn) {
      HardwareKeyboard.instance.addHandler(_onKey);
      _keys = true;
    }
  }

  @override
  void didUpdateWidget(NotebookPenEditor old) {
    super.didUpdateWidget(old);
    if (!identical(widget.ink, old.ink) && !identical(widget.ink, _sent)) {
      _c.scene.settled.removeListener(_onBoard);
      _open(widget.ink);
      _c.scene.settled.addListener(_onBoard);
    }
    final keys = _keyboardOn;
    if (keys != _keys) {
      keys ? HardwareKeyboard.instance.addHandler(_onKey) : HardwareKeyboard.instance.removeHandler(_onKey);
      _keys = keys;
    }
  }

  @override
  void dispose() {
    _c.scene.settled.removeListener(_onBoard);
    if (_keys) HardwareKeyboard.instance.removeHandler(_onKey);
    _c.dispose();
    super.dispose();
  }

  void _open(NoteInk? ink) {
    final b = NoteBoard.of(ink);
    _c.openLocal(items: b.items, pages: b.pages, page: b.page, background: b.background, format: b.format);
    _photos = b.photos;
    _selected = null;
    _moving = null;
    _bg = null;
    _fitColor();
  }

  bool _onKey(KeyEvent e) => mounted && boardHandleKey(e, _c);

  /// A dark ink on the blackboard (or chalk on paper) becomes the page's default ink, as in the room.
  void _fitColor() {
    if (_bg == _c.background) return;
    _bg = _c.background;
    final colors = boardInkColors(_c.background);
    if (!colors.any((c) => c.toARGB32() == _c.colorArgb)) _c.setColor(colors.first.toARGB32());
  }

  void _onBoard() {
    _fitColor();
    _emit();
  }

  void _emit() {
    final b = _c.localBoard;
    final photos = [
      for (final p in _photos)
        if (b.pages.contains(p.page)) p,
    ];
    final board = NoteBoard(
      items: b.items,
      pages: b.pages,
      page: b.page,
      background: b.background,
      format: b.format,
      photos: photos,
    );
    // an untouched new page stays unsaved
    if (widget.ink == null && _sent == null && board.isEmpty) return;
    final ink = board.toInk();
    _sent = ink;
    widget.onInk(ink);
  }

  // ── pinned frames ─────────────────────────────────────────────────────────

  void _photoChanged(NotePhoto p, {required bool done}) {
    setState(() {
      _photos = [for (final x in _photos) x.id == p.id ? p : x];
      _moving = done ? null : p.id;
    });
    if (done) _emit();
  }

  void _unpin(NotePhoto p) {
    setState(() {
      _photos = [for (final x in _photos) if (x.id != p.id) x];
      _selected = null;
    });
    _emit();
  }

  /// A frame from the rail onto the page on screen.
  void _pin(NoteBlock frame) {
    final key = frame.imageKey;
    if (key == null) return;
    final page = _c.localBoard.page;
    final photo = notebookPlacePhoto(
      id: 'ph${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}',
      key: key,
      page: page,
      format: _c.format,
      already: _photos.where((p) => p.page == page).length,
    );
    setState(() {
      _photos = [..._photos.where((p) => p.key != key), photo];
      _selected = photo.id;
    });
    _emit();
  }

  Future<void> _options() => showWhiteboardOptionsSheet(
    context,
    controller: _c,
    pageKey: GlobalKey(),
    solo: true,
    fileStem: 'notebook',
  );

  @override
  Widget build(BuildContext context) {
    // a frame pinned on the page is not on the rail too
    final pinned = {for (final p in _photos) p.key};
    final rail = [
      for (final b in widget.blocks)
        if (!b.isBlank && !(b.isImage && pinned.contains(b.imageKey))) b,
    ];
    final frames = _frames;
    return LayoutBuilder(
      builder: (context, box) {
        final h = box.maxHeight.isFinite ? box.maxHeight : notebookPenFallbackHeight(context);
        final dockH = _more ? notebookDockHeight(box.maxWidth) : 0.0;
        final column = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListenableBuilder(
              listenable: Listenable.merge([_c, _c.scene.settled]),
              builder: (context, _) => NotebookPenTray(
                tool: _c.tool,
                colors: boardInkColors(_c.background),
                colorArgb: _c.colorArgb,
                canUndo: _c.canUndo,
                moreOpen: _more,
                compact: h < 520,
                onTool: (t) {
                  _c.setTool(t);
                  _c.setDrawMode(true);
                },
                onColor: (col) => _c.setColor(col.toARGB32()),
                onUndo: _c.undo,
                onMore: () => setState(() => _more = !_more),
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            if (widget.showCaption || rail.isNotEmpty)
              NotebookPenRail(caption: widget.showCaption ? widget.caption : null, blocks: rail, onPin: _pin),
            ListenableBuilder(
              listenable: Listenable.merge([_c, _c.scene.settled]),
              // the ref's pen page has no page bar: it shows once there is a second page, over a video, or on "more"
              builder: (context, _) => !_more && _c.pageCount < 2 && widget.barLeading.isEmpty && widget.barTrailing.isEmpty
                  ? const SizedBox.shrink()
                  : NotebookPageBar(
                pageIndex: _c.pageIndex,
                pageCount: _c.pageCount,
                onPrevious: _c.pageIndex > 0 ? _c.previousPage : null,
                onNext: _c.pageIndex < _c.pageCount - 1 ? _c.nextPage : null,
                onAdd: _c.addPage,
                onOptions: _options,
                leading: widget.barLeading,
                trailing: widget.barTrailing,
              ),
            ),
            const SizedBox(height: AppSpace.xxs),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    bottom: dockH,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.tile),
                      child: Semantics(
                        label: 'sb_nb_canvas'.tr,
                        child: WhiteboardStage(
                          key: const ValueKey('nb.board'),
                          controller: _c,
                          showEmptyHint: false,
                          fallbackRtl: AppConfig.lang == 'ar',
                          pageDecor: _photos.isEmpty
                              ? null
                              : (context, f) =>
                                  NotebookPhotosDecor(frame: f, photos: _photos, frameOf: (k) => frames[k], moving: _moving),
                          pageControls: _photos.isEmpty
                              ? null
                              : (context, f) => NotebookPhotosControls(
                                  frame: f,
                                  photos: _photos,
                                  frameOf: (k) => frames[k],
                                  selected: _selected,
                                  onSelect: (id) => setState(() => _selected = id),
                                  onChange: _photoChanged,
                                  onRemove: _unpin,
                                  onView: (p) {
                                    final b = frames[p.key];
                                    if (b != null) showNotebookFrame(context, b);
                                  },
                                ),
                        ),
                      ),
                    ),
                  ),
                  if (_more)
                    PositionedDirectional(
                      start: 0,
                      end: 0,
                      bottom: 0,
                      child: Padding(
                        padding: const EdgeInsets.only(top: AppSpace.xs),
                        child: Center(child: WhiteboardDock(controller: _c, wide: box.maxWidth >= kBoardDockWideWidth)),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
        return box.maxHeight.isFinite ? column : SizedBox(height: h, child: column);
      },
    );
  }
}

/// The pen page's bar: [leading], the board's pages (previous · "Page n of m" · next · new page), the page's options,
/// then [trailing]. Plain values: tests pump it directly.
class NotebookPageBar extends StatelessWidget {
  const NotebookPageBar({
    super.key,
    required this.pageIndex,
    required this.pageCount,
    this.onPrevious,
    this.onNext,
    this.onAdd,
    this.onOptions,
    this.leading = const [],
    this.trailing = const [],
  });

  final int pageIndex, pageCount;
  final VoidCallback? onPrevious, onNext, onAdd, onOptions;
  final List<Widget> leading, trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final count = 'nb_pg_count'.tr.replaceAll('{n}', appDigits('${pageIndex + 1}')).replaceAll('{m}', appDigits('$pageCount'));
    Widget label({required bool flexible}) {
      final text = Semantics(
        liveRegion: true,
        child: Text(
          count,
          key: const ValueKey('nb.pg.count'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.meta(context).copyWith(color: c.textLight),
        ),
      );
      return flexible ? Flexible(child: text) : text;
    }

    List<Widget> pager({required bool flexible}) => [
      AppIconButton(key: const ValueKey('nb.pg.prev'), icon: Icons.chevron_left_rounded, tooltip: 'nb_pg_prev'.tr, onPressed: onPrevious),
      label(flexible: flexible),
      AppIconButton(key: const ValueKey('nb.pg.next'), icon: Icons.chevron_right_rounded, tooltip: 'nb_pg_next'.tr, onPressed: onNext),
      AppIconButton(key: const ValueKey('nb.pg.add'), icon: Icons.note_add_outlined, tooltip: 'nb_pg_add'.tr, onPressed: onAdd),
    ];
    final options = AppIconButton(
      key: const ValueKey('nb.pg.options'),
      icon: Icons.tune_rounded,
      tooltip: 'nb_pg_options'.tr,
      onPressed: onOptions,
    );
    return LayoutBuilder(
      builder: (context, box) {
        // the buttons, and room for "Page 1 of 2": a narrower bar scrolls sideways instead of squeezing
        final need = (5 + leading.length + trailing.length) * AppTouch.min + AppSpace.xxl * 2;
        if (box.maxWidth >= need) {
          return Row(children: [...leading, ...pager(flexible: true), const Spacer(), options, ...trailing]);
        }
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [...leading, ...pager(flexible: false), options, ...trailing],
          ),
        );
      },
    );
  }
}

/// Above the board: the page's caption, then what was typed on it — time stamps (they seek the video when one is
/// beside), captured frames (tap: the frame large), lines — in one row that scrolls sideways.
class NotebookPenRail extends StatelessWidget {
  const NotebookPenRail({super.key, this.caption, required this.blocks, this.onPin});

  final String? caption;
  final List<NoteBlock> blocks;

  /// A frame on the rail pinned on the page (offered when it is shown large).
  final ValueChanged<NoteBlock>? onPin;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xxs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (caption != null)
            Text(caption!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textLight)),
          if (blocks.isNotEmpty) ...[
            const SizedBox(height: AppSpace.xxs),
            SizedBox(
              height: kNotebookRailHeight,
              child: ListView.separated(
                key: const ValueKey('nb.rail'),
                scrollDirection: Axis.horizontal,
                itemCount: blocks.length,
                separatorBuilder: (_, _) => const SizedBox(width: AppSpace.xs),
                itemBuilder: (context, i) => Center(child: _RailItem(block: blocks[i], onPin: onPin)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The rail's height: a frame's thumbnail (16:9).
const double kNotebookRailHeight = 56;

class _RailItem extends StatelessWidget {
  const _RailItem({required this.block, this.onPin});

  final NoteBlock block;
  final ValueChanged<NoteBlock>? onPin;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (block.isImage) {
      return SizedBox(
        height: kNotebookRailHeight,
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: NotebookFrameImage(block: block, compact: true, onPin: onPin == null ? null : () => onPin!(block)),
        ),
      );
    }
    final stamp = notebookStampLine(block);
    if (stamp != null) return stamp;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 220),
      child: DecoratedBox(
        decoration: BoxDecoration(color: c.kit.track, borderRadius: BorderRadius.circular(AppRadius.chip)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
          child: Text(block.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textDark)),
        ),
      ),
    );
  }
}
