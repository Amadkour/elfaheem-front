// lib/design/book/book_curl.dart — the geometry of a turning page (D-1926), pure math, no widgets.
//
// One page lies in [0, w] × [0, h] with its hinge (the spine) along x = 0. The reader lifts the free corner
// `corner` ((w, h) or (w, 0)) and carries it to `touch`. Paper does not stretch, so the fold is the perpendicular
// bisector of corner → touch: the part on the corner's side (the flap) is reflected across that line and shows its
// back; the rest (kept) stays flat. Everything a painter needs comes from here: the two polygons, the fold, the
// reflection and the matrix that lays the back page onto the flap.
//
// Right-to-left books use the same geometry in a mirrored frame (BookFlipView conjugates by a mirror), so this file
// only knows "the flap starts on the right".
library;

import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

import 'package:flutter/widgets.dart' show Matrix4;

class BookCurl {
  BookCurl._(this.page, this.corner, this.touch, this.origin, this.normal);

  /// The fold for a page of [page] whose [corner] was carried to [touch] (call [clampTouch] first).
  factory BookCurl(Size page, Offset corner, Offset touch) {
    final d = corner - touch;
    final len = d.distance;
    final n = len < 1e-6 ? const Offset(1, 0) : d / len;
    return BookCurl._(page, corner, touch, (corner + touch) / 2, n);
  }

  final Size page;
  final Offset corner, touch;

  /// A point on the fold (the middle of corner → touch) and the fold's normal, pointing to the corner's side.
  final Offset origin, normal;

  /// The corner has not left the page: nothing is folded.
  bool get isFlat => (corner - touch).distance < 0.5;

  /// How far the turn has gone, 0 (flat on the right) to 1 (laid on the left).
  double get progress => ((page.width - touch.dx) / (2 * page.width)).clamp(0.0, 1.0);

  double _side(Offset q) => (q.dx - origin.dx) * normal.dx + (q.dy - origin.dy) * normal.dy;

  List<Offset> get _rect => [Offset.zero, Offset(page.width, 0), Offset(page.width, page.height), Offset(0, page.height)];

  /// The part of the page that stays flat.
  List<Offset> get kept => _clip(_rect, keepCorner: false);

  /// The part that lifts (in the page's own coordinates, before folding).
  List<Offset> get flap => _clip(_rect, keepCorner: true);

  /// [q] seen across the fold.
  Offset reflect(Offset q) {
    final s = _side(q);
    return q - normal * (2 * s);
  }

  /// The flap where it lies after the fold.
  List<Offset> get folded => [for (final p in flap) reflect(p)];

  /// The two ends of the fold inside the page (empty when flat).
  List<Offset> get foldLine {
    final out = <Offset>[];
    final r = _rect;
    for (var i = 0; i < 4; i++) {
      final a = r[i], b = r[(i + 1) % 4];
      final sa = _side(a), sb = _side(b);
      if ((sa < 0) != (sb < 0)) out.add(Offset.lerp(a, b, sa / (sa - sb))!);
    }
    return out;
  }

  /// The reflection across the fold as a matrix (page coordinates).
  Matrix4 get reflectMatrix {
    final nx = normal.dx, ny = normal.dy;
    final k = 2 * (origin.dx * nx + origin.dy * ny);
    return Matrix4(
      1 - 2 * nx * nx, -2 * nx * ny, 0, 0, //
      -2 * nx * ny, 1 - 2 * ny * ny, 0, 0,
      0, 0, 1, 0,
      k * nx, k * ny, 0, 1,
    );
  }

  /// Lays the BACK page (drawn the right way round in its own box [0, w] × [0, h]) onto the folded flap: the back
  /// of the paper at x is the back page at w − x, then the fold. Two mirrors make a turn, so the text reads.
  Matrix4 get backMatrix => reflectMatrix..multiply(Matrix4(-1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, page.width, 0, 0, 1));

  /// The flap's outline in the back page's own box (where to clip it).
  List<Offset> get backClip => [for (final p in flap) Offset(page.width - p.dx, p.dy)];

  /// Sutherland–Hodgman against the fold's half-plane.
  List<Offset> _clip(List<Offset> poly, {required bool keepCorner}) {
    if (isFlat) return keepCorner ? const [] : poly;
    bool inside(Offset q) => keepCorner ? _side(q) > 0 : _side(q) <= 0;
    final out = <Offset>[];
    for (var i = 0; i < poly.length; i++) {
      final a = poly[i], b = poly[(i + 1) % poly.length];
      final ia = inside(a), ib = inside(b);
      if (ia) out.add(a);
      if (ia != ib) {
        final sa = _side(a), sb = _side(b);
        out.add(Offset.lerp(a, b, sa / (sa - sb))!);
      }
    }
    return out;
  }

  /// Keeps [touch] where real paper can reach: no farther from the spine end of the corner's edge than the page is
  /// wide, and no farther from the other spine end than the page's diagonal (the paper would tear).
  static Offset clampTouch(Size page, double cornerY, Offset touch) {
    var p = touch;
    final a = Offset(0, cornerY);
    final w = page.width;
    if ((p - a).distance > w) p = a + (p - a) / (p - a).distance * w;
    final b = Offset(0, page.height - cornerY);
    final diag = math.sqrt(w * w + page.height * page.height);
    if ((p - b).distance > diag) p = b + (p - b) / (p - b).distance * diag;
    return p;
  }

  /// Where the corner is at turn [t] (0 → 1) when nobody holds it: across to the spine's far side, lifting
  /// [lift] × h at mid-turn (a tap, a key, the rest of a released drag).
  static Offset pathAt(Size page, double cornerY, double t, {double lift = 0.10}) {
    final w = page.width;
    final up = cornerY > page.height / 2 ? -1.0 : 1.0;
    final x = w - 2 * w * t;
    final y = cornerY + up * math.sin(math.pi * t) * page.height * lift;
    return clampTouch(page, cornerY, Offset(x, y));
  }
}
