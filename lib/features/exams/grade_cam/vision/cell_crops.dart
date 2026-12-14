// Grade Cam vision: one upright grey crop per handwritten cell of a registered cover, cut from the full photo.
//
// The crops are the cell reader's input, so they are cut exactly as the model's contract says (spec_crop.dart):
// 48 px high, the width the cell's shape gives, a 6 % inset inside the cell's ruled borders (none for the seat band).
// A table cell's quad is the cell between the centre lines of its borders; the seat number is a band lying along the
// flap's lower slanted rule. Every crop also says where it came from in the photo, so the screen can show the box it read.
library;

import 'dart:math' as math;

import 'cover_register.dart';
import 'cover_template.dart';
import 'spec_crop.dart';

/// One cell cut out of the photo.
class GcCrop {
  GcCrop(this.key, this.image, this.quad);
  final GcCellKey key;

  /// Upright, 48 pixels high, the cell's content only.
  final GrayImage image;

  /// The quad the crop was cut from in the photo: top-left, top-right, bottom-right, bottom-left (of the upright crop).
  final List<GcPoint> quad;

  double get left => quad.map((p) => p.x).reduce(math.min);
  double get top => quad.map((p) => p.y).reduce(math.min);
  double get right => quad.map((p) => p.x).reduce(math.max);
  double get bottom => quad.map((p) => p.y).reduce(math.max);
}

/// Every cell of the cover: the 14 of the marks column, the big total box and the seat band.
///
/// [photo] may be larger than the image the cover was registered on (a registration made on a preview): the
/// registration is scaled to it.
Map<GcCellKey, GcCrop> gcCropCells(GrayImage photo, GcRegistration reg) {
  final r = _fit(photo, reg);
  return {for (final k in GcCellKey.values) k: _crop(photo, r, k)};
}

GcCrop gcCropCell(GrayImage photo, GcRegistration reg, GcCellKey key) => _crop(photo, _fit(photo, reg), key);

/// The corners in the photo of a cell's crop (TL, TR, BR, BL) without cutting it.
List<GcPoint> gcCellQuad(GcRegistration reg, GcCellKey key) {
  if (key == GcCellKey.seat) return gcSeatQuad(reg.seatP1, reg.seatP2);
  final c = GcCoverTemplate.instance.cell(key, reg.rowV);
  final h = reg.tableToImage;
  return [h.map(c.u0, c.v0), h.map(c.u1, c.v0), h.map(c.u1, c.v1), h.map(c.u0, c.v1)];
}

GcRegistration _fit(GrayImage photo, GcRegistration reg) =>
    photo.width == reg.imageWidth ? reg : reg.scaled(photo.width / reg.imageWidth);

GcCrop _crop(GrayImage photo, GcRegistration reg, GcCellKey key) {
  final quad = gcCellQuad(reg, key);
  final seat = key == GcCellKey.seat;
  final image = gcSpecCrop(photo, quad, maxW: seat ? kGcSeatMaxW : kGcCellMaxW, inset: seat ? 0.0 : kGcCellInset);
  return GcCrop(key, image, quad);
}
