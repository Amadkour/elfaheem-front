// lib/features/games/admin/v4/admin_grid.dart — the Games admin pages' card grid (G3 visual pass): one column on a
// phone or a narrow window, two side by side once the body is as wide as a reading page, so a desktop window shows
// cards in columns instead of one stretched phone column. Each row is as tall as its tallest card.
//
// The equal height comes from [GamesEqualRow] (lay every card out, then again at the tallest one's height), not from
// IntrinsicHeight: a card with a LayoutBuilder inside cannot answer an intrinsic size and threw on a wide window.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_education_app/design/app_kit.dart';

class GamesCardGrid extends StatelessWidget {
  const GamesCardGrid({super.key, required this.children, this.gap = AppSpace.sm});

  final List<Widget> children;
  final double gap;

  static int columnsFor(double width) => width >= AppWidth.reading.max ? 2 : 1;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final cols = columnsFor(box.maxWidth);
        final rows = <Widget>[];
        for (var i = 0; i < children.length; i += cols) {
          if (rows.isNotEmpty) rows.add(SizedBox(height: gap));
          if (cols == 1) {
            rows.add(children[i]);
            continue;
          }
          rows.add(GamesEqualRow(gap: gap, children: [
            for (var j = 0; j < cols; j++) i + j < children.length ? children[i + j] : const SizedBox.shrink(),
          ]));
        }
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
      });
}

/// Equal-width cells side by side (in the reading direction), every one as tall as the tallest: each child is laid
/// out at its width, then again with that height. No intrinsic sizes are asked of the children.
class GamesEqualRow extends MultiChildRenderObjectWidget {
  const GamesEqualRow({super.key, required super.children, this.gap = 0});

  final double gap;

  @override
  RenderGamesEqualRow createRenderObject(BuildContext context) =>
      RenderGamesEqualRow(gap: gap, textDirection: Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderGamesEqualRow renderObject) {
    renderObject
      ..gap = gap
      ..textDirection = Directionality.of(context);
  }
}

class _EqualRowData extends ContainerBoxParentData<RenderBox> {}

class RenderGamesEqualRow extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _EqualRowData>, RenderBoxContainerDefaultsMixin<RenderBox, _EqualRowData> {
  RenderGamesEqualRow({required double gap, required TextDirection textDirection})
      : _gap = gap,
        _dir = textDirection;

  double _gap;
  set gap(double v) {
    if (v == _gap) return;
    _gap = v;
    markNeedsLayout();
  }

  TextDirection _dir;
  set textDirection(TextDirection v) {
    if (v == _dir) return;
    _dir = v;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _EqualRowData) child.parentData = _EqualRowData();
  }

  @override
  void performLayout() {
    final n = childCount;
    final width = constraints.maxWidth.isFinite ? constraints.maxWidth : 0.0;
    if (n == 0) {
      size = constraints.constrain(Size(width, 0));
      return;
    }
    final cell = math.max(0.0, (width - _gap * (n - 1)) / n);
    var tallest = 0.0;
    var child = firstChild;
    while (child != null) {
      child.layout(BoxConstraints.tightFor(width: cell), parentUsesSize: true);
      tallest = math.max(tallest, child.size.height);
      child = childAfter(child);
    }
    var k = 0;
    child = firstChild;
    while (child != null) {
      child.layout(BoxConstraints.tightFor(width: cell, height: tallest), parentUsesSize: true);
      final x = k * (cell + _gap);
      (child.parentData! as _EqualRowData).offset = Offset(_dir == TextDirection.rtl ? width - x - cell : x, 0);
      k++;
      child = childAfter(child);
    }
    size = constraints.constrain(Size(width, tallest));
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => defaultHitTestChildren(result, position: position);
}
