// Text that sizes itself to the box it is given (a book spine, a plate, a label on a roadmap line).
//
//   fitFontSize(...)   the pure part: the largest font size between [min] and [max] at which the whole text fits
//                      maxWidth x maxHeight in maxLines lines. A binary search over TextPainter, no widget needed,
//                      so a test checks its bounds directly.
//   AppFitText         the widget: lays out inside its constraints and repaints when the box, the text, the style
//                      or the person's font choice changes. The text is never clipped and never faded: when even
//                      [min] does not fit, it wraps to [maxLines] and ends with an ellipsis (the only case).
//
// The text is always laid out as ONE paragraph, so Arabic stays joined at every size.
import 'package:flutter/widgets.dart';

/// The largest size in [min]..[max] at which [text] fits [maxWidth] x [maxHeight] in [maxLines] lines.
/// Returns [min] when nothing fits and [max] when the box is unbounded or the text is empty.
double fitFontSize({
  required String text,
  required TextStyle style,
  required double maxWidth,
  double maxHeight = double.infinity,
  required double min,
  required double max,
  int maxLines = 1,
  TextDirection direction = TextDirection.rtl,
  TextScaler scaler = TextScaler.noScaling,
  double step = .25,
}) {
  assert(min > 0 && max >= min);
  if (text.isEmpty || !maxWidth.isFinite || maxWidth <= 0) return max;
  bool fits(double size) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style.copyWith(fontSize: size)),
      textDirection: direction,
      textScaler: scaler,
      maxLines: maxLines,
    )..layout(maxWidth: maxLines == 1 ? double.infinity : maxWidth);
    final ok = tp.width <= maxWidth + .01 && tp.height <= maxHeight + .01 && !tp.didExceedMaxLines;
    tp.dispose();
    return ok;
  }

  if (fits(max)) return max;
  if (!fits(min)) return min;
  var lo = min, hi = max; // lo fits, hi does not
  while (hi - lo > step) {
    final mid = (lo + hi) / 2;
    if (fits(mid)) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  return lo;
}

/// [text] at the largest size between [min] and [max] that fits the box this widget is given.
class AppFitText extends StatelessWidget {
  const AppFitText(
    this.text, {
    super.key,
    required this.style,
    required this.min,
    required this.max,
    this.maxLines = 1,
    this.textAlign = TextAlign.center,
  });

  final String text;
  final TextStyle style;
  final double min, max;
  final int maxLines;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final dir = Directionality.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final base = DefaultTextStyle.of(context).style.merge(style);
    return LayoutBuilder(
      builder: (context, box) {
        final size = fitFontSize(
          text: text,
          style: base,
          maxWidth: box.maxWidth,
          maxHeight: box.maxHeight,
          min: min,
          max: max,
          maxLines: maxLines,
          direction: dir,
          scaler: scaler,
        );
        return Text(
          text,
          maxLines: maxLines,
          softWrap: maxLines > 1,
          overflow: TextOverflow.ellipsis,
          textAlign: textAlign,
          style: base.copyWith(fontSize: size),
        );
      },
    );
  }
}
