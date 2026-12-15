// lib/features/notebook/notebook_board.dart
//
// D-1961: a notebook pen page IS the live room's whiteboard (lib/features/live/room/whiteboard/): the same items
// (ink with the annotation filter and pressure, shapes, text boxes), pages, backgrounds, formats, tools and undo /
// redo, on a BoardController kept on this device ([BoardController.openLocal]). This file is the bridge between that
// board and the notebook's stored ink:
//
//   ink.b   the board: {"v": 1, "bg": "l", "fm": "p", "pages": [...], "pg": "...", "els": [...]}. Shapes and text
//           boxes are the board protocol's own items (`BoardShape.toJson` / `parseBoardItem`, without the author);
//           ink is the board's ink with its points as integers to keep pages small: `q` = x0, y0, then deltas, in
//           millionths of the page width / height, `z` = the pressures (0..1000) when the stroke was pressured.
//   ink.s   the first page's pen and highlighter strokes in an [kNotebookLegacyWidth]-wide canvas: what an app from
//           before draws (and the page cards' preview). Shapes and text are only in `b`.
//
//   ink.b.ph  the video frames pinned on the board's pages ([NotePhoto]): the frame's key (its image block holds the
//           signed URL), its page, its centre, its width in page widths and its turn. Drawn like a photo pinned on
//           the paper, under the ink (the pen writes on it); moved, resized and turned by hand (notebook_photos.dart).
//
// A page from before the board (no `b`) opens as one page whose ink is its old strokes ([NoteBoard.fromLegacy]),
// on a portrait sheet (a continuous one when the old canvas was taller than 3:4). Nothing is lost on the way back:
// the next save writes `b`, and `s` again from it.
library;

import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter_education_app/features/live/room/annotation/annotation_protocol.dart' show AnnotInk, AnnotPoint;
import 'package:flutter_education_app/features/live/room/whiteboard/board_protocol.dart';
import 'package:flutter_education_app/features/notebook/notebook_models.dart';

/// The one person who writes on a notebook board (the board's "author" of every item).
const String kNotebookBoardAuthor = 'me';

/// Integer units of a stored point: millionths of the page width / height.
const double kNotebookBoardUnit = 1e6;

/// The width of the legacy canvas (`s`) the first page is drawn into for older apps.
const double kNotebookLegacyWidth = 800;

/// A new notebook page: continuous (owner 2026-12-07: the default in both apps), ruled. Saved pages keep their own `fm`.
const BoardFormat kNotebookBoardFormat = BoardFormat.continuous;
const BoardBackground kNotebookBoardBackground = BoardBackground.lined;

/// The id of a new board's first page.
const String kNotebookFirstPage = 'nbp0';

/// A new pinned frame's width, in page widths.
const double kNotebookPhotoWidth = 0.56;

/// The smallest and largest pinned frame, in page widths.
const double kNotebookPhotoMinWidth = 0.14, kNotebookPhotoMaxWidth = 1.2;

/// A video frame pinned on a board page: its centre ([x] page widths, [y] page heights, as every board item), its
/// width in page widths and its turn in radians.
class NotePhoto {
  const NotePhoto({
    required this.id,
    required this.key,
    required this.page,
    required this.x,
    required this.y,
    this.width = kNotebookPhotoWidth,
    this.turn = 0,
  });

  final String id;

  /// The frame's private key: the page's image block with the same key holds its signed URL.
  final String key;
  final String page;
  final double x, y, width, turn;

  NotePhoto copyWith({String? page, double? x, double? y, double? width, double? turn}) => NotePhoto(
    id: id,
    key: key,
    page: page ?? this.page,
    x: x ?? this.x,
    y: y ?? this.y,
    width: (width ?? this.width).clamp(kNotebookPhotoMinWidth, kNotebookPhotoMaxWidth).toDouble(),
    turn: turn ?? this.turn,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'k': key,
    'pg': page,
    'x': _round(x.clamp(-3.0, 4.0).toDouble()),
    'y': _round(y.clamp(-3.0, 4.0).toDouble()),
    'w': _round(width.clamp(kNotebookPhotoMinWidth, kNotebookPhotoMaxWidth).toDouble()),
    'r': _round(_wrapTurn(turn)),
  };

  static NotePhoto? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'], key = raw['k'], page = raw['pg'], x = raw['x'], y = raw['y'], w = raw['w'], r = raw['r'];
    if (id is! String || key is! String || key.isEmpty || page is! String || x is! num || y is! num) return null;
    return NotePhoto(
      id: id,
      key: key,
      page: page,
      x: x.toDouble(),
      y: y.toDouble(),
      width: (w is num ? w.toDouble() : kNotebookPhotoWidth).clamp(kNotebookPhotoMinWidth, kNotebookPhotoMaxWidth).toDouble(),
      turn: r is num ? r.toDouble() : 0,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is NotePhoto &&
      other.id == id &&
      other.key == key &&
      other.page == page &&
      other.x == x &&
      other.y == y &&
      other.width == width &&
      other.turn == turn;

  @override
  int get hashCode => Object.hash(id, key, page, x, y, width, turn);
}

double _round(double v) => (v * 1e5).roundToDouble() / 1e5;

/// [r] in -π..π.
double _wrapTurn(double r) {
  final t = r % (2 * math.pi);
  return t > math.pi ? t - 2 * math.pi : t;
}

/// Where a new frame lands on [page] of a board in [format] holding [already] pinned frames: centred across, a
/// little lower for each frame already there, turned a little one way then the other (a photo pinned by hand).
NotePhoto notebookPlacePhoto({
  required String id,
  required String key,
  required String page,
  required BoardFormat format,
  int already = 0,
}) {
  // in page widths from the top, then in page heights (a continuous page is long: the same distance in widths)
  final landscape = format == BoardFormat.landscape;
  // the next one under the last (about a print's height lower), back to the top after three
  final down = (landscape ? 0.3 : 0.42) + (landscape ? 0.3 : 0.44) * (already % 3);
  final y = down * boardFormatAspect(format);
  final n = already % 4;
  return NotePhoto(
    id: id,
    key: key,
    page: page,
    x: 0.5 + (n.isEven ? -0.04 : 0.04),
    // a fixed page keeps the frame on it
    y: format == BoardFormat.continuous ? y : y.clamp(0.2, 0.7).toDouble(),
    width: landscape ? kNotebookPhotoWidth * 0.7 : kNotebookPhotoWidth,
    turn: const [-0.045, 0.035, -0.02, 0.05][n],
  );
}

/// The board of one notebook page.
class NoteBoard {
  const NoteBoard({
    required this.items,
    required this.pages,
    required this.page,
    this.background = kNotebookBoardBackground,
    this.format = kNotebookBoardFormat,
    this.photos = const [],
  });

  /// A new page: one portrait page on ruled paper.
  factory NoteBoard.blank() => const NoteBoard(items: [], pages: [kNotebookFirstPage], page: kNotebookFirstPage);

  final List<BoardItem> items;
  final List<String> pages;
  final String page;
  final BoardBackground background;
  final BoardFormat format;

  /// The video frames pinned on the pages.
  final List<NotePhoto> photos;

  bool get isEmpty => items.isEmpty && photos.isEmpty;

  NoteBoard withPhotos(List<NotePhoto> photos) =>
      NoteBoard(items: items, pages: pages, page: page, background: background, format: format, photos: photos);

  /// [ink] with the frame [key] pinned on its board's current page (the board is made when the page has none).
  static NoteInk pinFrame(NoteInk? ink, {required String key, String? id}) {
    final b = of(ink);
    final photo = notebookPlacePhoto(
      id: id ?? 'ph${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}',
      key: key,
      page: b.page,
      format: b.format,
      already: b.photos.where((p) => p.page == b.page).length,
    );
    return b.withPhotos([...b.photos, photo]).toInk();
  }

  /// The board of [ink]: its `b`, else its old strokes, else a blank page.
  static NoteBoard of(NoteInk? ink) {
    if (ink == null) return NoteBoard.blank();
    return (ink.board == null ? null : fromJson(ink.board)) ?? fromLegacy(ink);
  }

  /// The stored board (`ink.b`); null when it cannot be read (then the old strokes are used).
  static NoteBoard? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final pages = [
      for (final p in (raw['pages'] as List?) ?? const [])
        if (p is String && p.isNotEmpty) p,
    ];
    if (pages.isEmpty) return null;
    final items = <BoardItem>[];
    for (final e in (raw['els'] as List?) ?? const []) {
      if (e is! Map) continue;
      final it = e['k'] == 'in' ? _inkFromJson(e) : parseBoardItem(e, author: kNotebookBoardAuthor);
      if (it != null && pages.contains(it.page)) items.add(it);
    }
    final pg = raw['pg'];
    return NoteBoard(
      items: items,
      pages: pages,
      page: pg is String && pages.contains(pg) ? pg : pages.first,
      background: boardBackgroundOf(raw['bg']),
      format: boardFormatOf(raw['fm']),
      photos: [
        for (final e in (raw['ph'] as List?) ?? const [])
          if (NotePhoto.fromJson(e) case final p? when pages.contains(p.page)) p,
      ],
    );
  }

  /// A page from before the board: its strokes become the board's ink on one page.
  static NoteBoard fromLegacy(NoteInk ink) {
    final w = ink.width, h = ink.height;
    final format = h / w <= 1 / kBoardPortraitAspect + 0.01 ? BoardFormat.portrait : BoardFormat.continuous;
    final pageH = w / boardFormatAspect(format); // the page's height in the old canvas's pixels
    final items = <BoardItem>[];
    for (final (i, s) in ink.strokes.indexed) {
      if (s.points.isEmpty) continue;
      items.add(BoardInk(
        id: 'lg${i.toRadixString(36)}',
        author: kNotebookBoardAuthor,
        page: kNotebookFirstPage,
        ink: s.tool == InkTool.highlighter ? AnnotInk.highlighter : AnnotInk.pen,
        color: _argbOf(s.color),
        width: (s.width / w).clamp(0.0005, 0.2).toDouble(),
        points: [for (final p in s.points) _point(format, p.dx / w, p.dy / pageH)],
        open: false,
      ));
    }
    return NoteBoard(items: items, pages: const [kNotebookFirstPage], page: kNotebookFirstPage, format: format);
  }

  Map<String, dynamic> toJson() => {
    'v': 1,
    'bg': boardBackgroundCode(background),
    'fm': boardFormatCode(format),
    'pages': pages,
    'pg': page,
    'els': [
      for (final i in items)
        switch (i) {
          BoardInk() => _inkToJson(i),
          _ => Map<String, dynamic>.from(i.toJson())..remove('a'),
        },
    ],
    if (photos.isNotEmpty) 'ph': [for (final p in photos) if (pages.contains(p.page)) p.toJson()],
  };

  /// The page's ink as stored: `b` (this board) and `s` (its first page's pen strokes, for apps from before).
  NoteInk toInk() {
    const w = kNotebookLegacyWidth;
    final pageH = w / boardFormatAspect(format);
    final h = pageH.clamp(1.0, 4096.0).toDouble();
    final first = pages.isEmpty ? page : pages.first;
    final strokes = <InkStroke>[];
    for (final i in items) {
      if (i is! BoardInk || i.page != first || i.points.isEmpty) continue;
      final pts = [
        for (final p in i.points)
          if (p.y * pageH <= h) (p.x.clamp(0.0, 1.0) * w, p.y * pageH),
      ];
      if (pts.isEmpty) continue;
      strokes.add(InkStroke(
        tool: i.ink == AnnotInk.highlighter ? InkTool.highlighter : InkTool.pen,
        color: _hexOf(i.color),
        width: (i.width * w).clamp(1.0, 64.0).toDouble(),
        points: [for (final (x, y) in pts) Offset(x, y)],
      ));
    }
    return NoteInk(width: w, height: h, strokes: strokes, board: toJson());
  }
}

AnnotPoint _point(BoardFormat f, double x, double y, [double p = 0.5]) =>
    f == BoardFormat.continuous ? boardPoint(x, y, p) : AnnotPoint.wire(x, y, p);

Map<String, dynamic> _inkToJson(BoardInk i) {
  final q = <int>[];
  var px = 0, py = 0;
  for (final (n, p) in i.points.indexed) {
    final x = (p.x * kNotebookBoardUnit).round(), y = (p.y * kNotebookBoardUnit).round();
    if (n == 0) {
      q
        ..add(x)
        ..add(y);
    } else {
      q
        ..add(x - px)
        ..add(y - py);
    }
    px = x;
    py = y;
  }
  return {
    'k': 'in',
    'id': i.id,
    'pg': i.page,
    'tl': i.ink == AnnotInk.highlighter ? 'h' : 'p',
    'c': i.color,
    'w': i.width,
    'q': q,
    if (i.pressured == true) 'z': [for (final p in i.points) (p.p * 1000).round().clamp(0, 1000)],
    if (i.pressured != null) 'pr': i.pressured! ? 1 : 0,
  };
}

BoardInk? _inkFromJson(Map<dynamic, dynamic> e) {
  final id = e['id'], page = e['pg'], color = e['c'], width = e['w'], q = e['q'];
  if (id is! String || page is! String || color is! int || width is! num || q is! List || q.length < 2 || q.length.isOdd) {
    return null;
  }
  final z = e['z'] is List && (e['z'] as List).length * 2 == q.length ? e['z'] as List : null;
  final points = <AnnotPoint>[];
  var x = 0, y = 0;
  for (var n = 0; n < q.length; n += 2) {
    final dx = q[n], dy = q[n + 1];
    if (dx is! num || dy is! num) return null;
    x = n == 0 ? dx.toInt() : x + dx.toInt();
    y = n == 0 ? dy.toInt() : y + dy.toInt();
    final p = z == null ? 0.5 : ((z[n ~/ 2] as num?) ?? 500) / 1000;
    points.add(AnnotPoint(x / kNotebookBoardUnit, y / kNotebookBoardUnit, p.clamp(0.0, 1.0).toDouble()));
  }
  return BoardInk(
    id: id,
    author: kNotebookBoardAuthor,
    page: page,
    ink: e['tl'] == 'h' ? AnnotInk.highlighter : AnnotInk.pen,
    color: color,
    width: width.toDouble().clamp(0.0001, 1.0).toDouble(),
    points: points,
    open: false,
    pressured: e['pr'] == 1 ? true : (e['pr'] == 0 ? false : null),
  );
}

int _argbOf(String hex) {
  final h = hex.startsWith('#') ? hex.substring(1) : hex;
  final v = int.tryParse(h, radix: 16);
  return v == null || h.length != 6 ? 0xFF1F2937 : 0xFF000000 | v;
}

String _hexOf(int argb) => '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
