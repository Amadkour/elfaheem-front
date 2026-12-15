// Review render (home v2): labels along straight, slanted and curved lines, to check by eye that Arabic stays joined.
//
//   flutter test test/visual/redesign/hv2/path_text_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_path_text.dart';
import 'package:flutter_test/flutter_test.dart';

import '../kit_golden_harness.dart';

const _labels = ['أساسيات الخط العربي', 'الهندسة الفراغية والتحليلية', 'جبر', 'Algebra and geometry basics'];

Path _path(int k, Size s) => switch (k) {
      0 => (Path()..moveTo(8, s.height / 2)..lineTo(s.width - 8, s.height / 2)),
      1 => (Path()..moveTo(8, s.height - 8)..lineTo(s.width - 8, 8)),
      2 => (Path()..moveTo(8, 8)..lineTo(s.width - 8, s.height - 8)),
      3 => (Path()
        ..moveTo(8, s.height * .8)
        ..quadraticBezierTo(s.width / 2, -s.height * .5, s.width - 8, s.height * .8)),
      4 => (Path()
        ..moveTo(8, s.height * .3)
        ..cubicTo(s.width * .3, s.height * 1.3, s.width * .7, -s.height * .3, s.width - 8, s.height * .7)),
      // right to left on screen: read from its other end
      _ => (Path()
        ..moveTo(s.width - 8, s.height * .2)
        ..quadraticBezierTo(s.width / 2, s.height * 1.4, 8, s.height * .2)),
    };

class _Line extends CustomPainter {
  _Line(this.k, this.color);
  final int k;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
      _path(k, size),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = color);
  @override
  bool shouldRepaint(_Line old) => false;
}

Widget _sheet(double max, double height) => Builder(builder: (context) {
      final c = context.colors;
      return SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var k = 0; k < 6; k++)
              for (final label in _labels.take(k < 3 ? 4 : 2))
                SizedBox(
                  height: height,
                  child: CustomPaint(
                    painter: _Line(k, c.textDark.withValues(alpha: .25)),
                    child: AppPathText(label, style: appText(14, w: FontWeight.w700, c: c.textDark), max: max, lift: -max * .8, pathOf: (s) => _path(k, s)),
                  ),
                ),
          ],
        ),
      );
    });

void main() {
  late StorageService storage;
  setUpAll(() async => storage = await kitGoldenSetUp());
  testWidgets('real size', (t) => kitRender(t, 'hv2_path_text', () => _sheet(pathTextMax, 64), storage: storage, sizes: const [Size(360, 844)], langs: const ['ar'], modes: const [false]));
  testWidgets('magnified', (t) => kitRender(t, 'hv2_path_text_big', () => _sheet(44, 150), storage: storage, sizes: const [Size(900, 844)], langs: const ['ar'], modes: const [false]));
}
