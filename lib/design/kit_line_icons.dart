// The kit's line icons (design `I = {...}` map, StuHome.dc.html): 24x24 viewBox, stroke 1.9, round caps and joins,
// no fill. Direction-neutral glyphs only, so nothing here mirrors. Use `KitLineIcon('home', size:, color:)`;
// a name outside [kitLineGlyphs] draws nothing (check with [hasKitLineGlyph]).
import 'package:flutter/widgets.dart';
import 'package:path_parsing/path_parsing.dart';

/// Glyph name -> SVG path data (24x24).
const Map<String, String> kitLineGlyphs = {
  'home': 'M3 11l9-7 9 7v9a1 1 0 0 1-1 1h-5v-6h-6v6H4a1 1 0 0 1-1-1z',
  'courses': 'M4 19V5a2 2 0 0 1 2-2h14v16H6a2 2 0 0 0-2 2 2 2 0 0 0 2 2h14',
  'book': 'M4 19V5a2 2 0 0 1 2-2h14v16H6a2 2 0 0 0-2 2 2 2 0 0 0 2 2h14',
  'play': 'M6 9h12a4 4 0 0 1 0 8c-2 0-3-2-6-2s-4 2-6 2a4 4 0 0 1 0-8zM8 11v4M6 13h4M16 12h.01M18 14h.01',
  'schedule': 'M3 5h18v16H3zM3 10h18M8 3v4M16 3v4',
  'profile': 'M12 12a4.5 4.5 0 1 0 0-9 4.5 4.5 0 0 0 0 9zM3 21a9 9 0 0 1 18 0',
  'chat': 'M21 12a8 8 0 0 1-11.6 7.1L4 20l1-4.6A8 8 0 1 1 21 12z',
  'ai': 'M12 3l1.8 4.7L18.5 9.5l-4.7 1.8L12 16l-1.8-4.7L5.5 9.5l4.7-1.8z',
  'bell': 'M6 8a6 6 0 1 1 12 0c0 7 3 9 3 9H3s3-2 3-9M10.3 21a1.94 1.94 0 0 0 3.4 0',
  'exam': 'M9 11l3 3 8-8M20 12v7a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h9',
  'task': 'M8 6h13M8 12h13M8 18h13M3 6h.01M3 12h.01M3 18h.01',
  'math': 'M5 5h14v14H5zM9 9h2M10 8v2M13 9h2M9 15h2M13 14h2M13 16h2',
  'atom': 'M12 10.5a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3zM12 3c2.5 0 4.5 4 4.5 9s-2 9-4.5 9-4.5-4-4.5-9 2-9 4.5-9z',
  'en': 'M4 6h9M8.5 4v2M6 6c0 4 3 7 6 8M11 6c0 3-3 7-7 8M13 20l4-9 4 9M14.5 17h5',
  'live': 'M12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6zM5.6 5.6a9 9 0 0 0 0 12.8M18.4 5.6a9 9 0 0 1 0 12.8',
  'chart': 'M4 20V10M10 20V4M16 20v-7M22 20H2',
  'flame': 'M12 3c1 4 5 5.5 5 10a5 5 0 0 1-10 0c0-2.5 1.5-4 2.5-5 .3 1.6 1 2.5 2 3 .5-3-.5-5.5.5-8z',
};

bool hasKitLineGlyph(String? name) => name != null && kitLineGlyphs.containsKey(name);

/// The course subject key (`courseSubjectKeyOf`) -> a line glyph, null = keep the Material icon.
String? kitLineGlyphForSubject(String key) => switch (key) {
      'math' => 'math',
      'physics' => 'atom',
      'english' => 'en',
      _ => null,
    };

final Map<String, Path> _parsed = {};

class _PathSink extends PathProxy {
  _PathSink(this.path);
  final Path path;
  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
  @override
  void lineTo(double x, double y) => path.lineTo(x, y);
  @override
  void cubicTo(double x1, double y1, double x2, double y2, double x3, double y3) => path.cubicTo(x1, y1, x2, y2, x3, y3);
  @override
  void close() => path.close();
}

Path _pathOf(String name) => _parsed.putIfAbsent(name, () {
      final p = Path();
      writeSvgPathDataToPath(kitLineGlyphs[name]!, _PathSink(p));
      return p;
    });

class KitLineIcon extends StatelessWidget {
  const KitLineIcon(this.glyph, {super.key, required this.size, required this.color, this.stroke = 1.9});

  final String glyph;
  final double size;
  final Color color;

  /// In the 24-unit design space (scaled with [size]).
  final double stroke;

  @override
  Widget build(BuildContext context) {
    if (!hasKitLineGlyph(glyph)) return SizedBox(width: size, height: size);
    return ExcludeSemantics(
      child: SizedBox(width: size, height: size, child: CustomPaint(painter: _LinePainter(_pathOf(glyph), color, stroke))),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.path, this.color, this.stroke);
  final Path path;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    canvas.scale(k);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(_LinePainter o) => o.path != path || o.color != color || o.stroke != stroke;
}
