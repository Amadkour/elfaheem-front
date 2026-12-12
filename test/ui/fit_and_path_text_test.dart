// Text that fits its box (a book spine) and text that follows a line (the roadmap), home v2.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_fit_text.dart';
import 'package:flutter_education_app/design/app_path_text.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _style = TextStyle(fontSize: 14, fontWeight: FontWeight.w700);
const _long = 'أساسيات الخط العربي وقواعد الكتابة للمبتدئين والمتقدمين';

double _width(String text, double size) {
  final tp = TextPainter(text: TextSpan(text: text, style: _style.copyWith(fontSize: size)), textDirection: TextDirection.rtl, maxLines: 1)..layout();
  final w = tp.width;
  tp.dispose();
  return w;
}

void main() {
  group('fitFontSize', () {
    test('stays inside min..max', () {
      for (final w in [4.0, 20.0, 60.0, 120.0, 400.0, 4000.0]) {
        final s = fitFontSize(text: _long, style: _style, maxWidth: w, min: 6, max: 13);
        expect(s, inInclusiveRange(6, 13), reason: 'width $w');
      }
    });

    test('a wide box gives max, a tiny one gives min', () {
      expect(fitFontSize(text: 'جبر', style: _style, maxWidth: 2000, min: 6, max: 13), 13);
      expect(fitFontSize(text: _long, style: _style, maxWidth: 3, min: 6, max: 13), 6);
    });

    test('the chosen size fits the box, and a slightly larger one would not', () {
      const box = 400.0; // the test font is one square per letter
      final s = fitFontSize(text: _long, style: _style, maxWidth: box, min: 3, max: 30);
      expect(s, greaterThan(3));
      expect(s, lessThan(30));
      expect(_width(_long, s), lessThanOrEqualTo(box + .01));
      expect(_width(_long, s + .5), greaterThan(box));
    });

    test('the height limit counts too', () {
      final s = fitFontSize(text: 'جبر', style: _style, maxWidth: 2000, maxHeight: 12, min: 4, max: 40);
      expect(s, lessThanOrEqualTo(12.5));
      expect(s, lessThan(40));
    });

    test('two lines let the text stay larger', () {
      final one = fitFontSize(text: _long, style: _style, maxWidth: 300, min: 3, max: 30);
      final two = fitFontSize(text: _long, style: _style, maxWidth: 300, maxHeight: 200, min: 3, max: 30, maxLines: 2);
      expect(two, greaterThan(one));
    });
  });

  testWidgets('AppFitText: the longest title is whole on a narrow spine, in every harness size', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => Center(
        child: SizedBox(
          width: 30,
          height: 96,
          child: RotatedBox(quarterTurns: 1, child: AppFitText(_long, style: _style, min: 5, max: 13)),
        ),
      ),
      act: (tester) async {
        final text = tester.widget<Text>(find.text(_long));
        expect(text.style!.fontSize, inInclusiveRange(5, 13));
      },
    );
  });

  group('planPathText', () {
    Path line(Offset a, Offset b) => Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy);
    Path curve() => Path()
      ..moveTo(0, 80)
      ..cubicTo(60, 0, 140, 160, 220, 60);

    test('the size is between 5 and the max on a horizontal, a slanted and a curved line', () {
      for (final path in [line(Offset.zero, const Offset(120, 0)), line(Offset.zero, const Offset(90, 70)), curve()]) {
        for (final text in ['جبر', 'الهندسة الفراغية', _long]) {
          final p = planPathText(text: text, style: _style, path: path);
          expect(p.fontSize, inInclusiveRange(pathTextMin, pathTextMax));
        }
      }
    });

    test('the label is never longer than the line: it shrinks instead', () {
      final p = planPathText(text: 'الهندسة الفراغية والتحليلية', style: _style, path: line(Offset.zero, const Offset(200, 40)));
      expect(p.fits, isTrue);
      expect(p.fontSize, lessThan(pathTextMax));
      expect(p.textWidth, lessThanOrEqualTo(p.pathLength - 8 + .01));
    });

    test('a short label on a long line keeps the max size', () {
      expect(planPathText(text: 'جبر', style: _style, path: line(Offset.zero, const Offset(300, 0))).fontSize, pathTextMax);
    });

    test('a straight line is straight, a curve is not', () {
      expect(planPathText(text: 'جبر', style: _style, path: line(Offset.zero, const Offset(90, 70))).straight, isTrue);
      expect(planPathText(text: 'جبر', style: _style, path: curve()).straight, isFalse);
    });

    test('a path that runs right to left is read from its other end, so the text is not upside down', () {
      expect(planPathText(text: 'جبر', style: _style, path: line(Offset.zero, const Offset(120, 30))).reversed, isFalse);
      expect(planPathText(text: 'جبر', style: _style, path: line(const Offset(120, 30), Offset.zero)).reversed, isTrue);
    });

    test('an empty path or an empty label paints nothing and does not throw', () {
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec);
      paintPathText(canvas, text: '', style: _style, path: curve());
      paintPathText(canvas, text: 'جبر', style: _style, path: Path());
      rec.endRecording().dispose();
    });
  });

  testWidgets('AppPathText paints on straight, slanted and curved lines without errors', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final k in [0, 1, 2])
            SizedBox(
              height: 70,
              child: AppPathText(
                _long,
                style: _style,
                pathOf: (s) => switch (k) {
                  0 => (Path()..moveTo(0, s.height / 2)..lineTo(s.width, s.height / 2)),
                  1 => (Path()..moveTo(0, s.height)..lineTo(s.width, 0)),
                  _ => (Path()
                    ..moveTo(0, s.height * .8)
                    ..quadraticBezierTo(s.width / 2, -s.height * .4, s.width, s.height * .8)),
                },
              ),
            ),
        ],
      ),
      act: (tester) async => expect(find.byType(AppPathText), findsNWidgets(3)),
    );
  });
}
