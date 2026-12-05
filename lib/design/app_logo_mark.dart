// lib/design/app_logo_mark.dart
//
// ALFAHEEM's copy (sync/keep_paths.txt: a sync never replaces it). upstream draws its own mark here as vector strokes
// that a pen writes; Alfaheem's logo (the open book, the two graduates, the five stars: assets/images/logo.png) is a
// filled picture that no pen route can trace, so the same loader frames reveal the picture instead:
//
//   head 0 → 1   the logo rises into view from the book's foot to the stars (a soft-edged reveal mask);
//   rest         the whole logo, exactly as the native splash shows it;
//   tail 0 → 1   it is wiped the same way, bottom to top, over a faint print of the whole logo ([ghost]).
//
// The API is upstream's ([AppLogoPainter] with primary / accent / head / tail / ghost), so the logo loader
// (app_logo_loader.dart) and the boot splash (boot_splash.dart) draw it unchanged. One ink ([primary] == [accent],
// e.g. on a hero) paints the logo in that ink, in tones: the dark graduates and stars solid, the lighter book fainter,
// so the figures still read on the book. [disc] adds the white disc the splash art puts behind the
// logo (sync/gen_brand_assets.py splash_art()), so the boot splash's first frame equals the native splash. In dark
// mode the in-app loader (two colours, no [disc]) sits on a light disc of its own: the navy logo is lost on a dark page.
//
// The picture is decoded once (assets/images/loader_mark.png, written by sync/gen_brand_assets.py); a painter made
// before it is ready repaints itself when it arrives. [AppLogoPainter.precache] waits for it (tests, early start-up).
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/material.dart' show Colors;
import 'package:flutter/widgets.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';

/// The decoded logo, shared by every painter.
abstract final class _LogoImage {
  static const asset = 'assets/images/loader_mark.png';
  static final ValueNotifier<ui.Image?> image = ValueNotifier<ui.Image?>(null);
  static Future<void>? _loading;

  static Future<void> load() => _loading ??= () async {
        try {
          final data = await rootBundle.load(asset);
          final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
          image.value = (await codec.getNextFrame()).image;
        } catch (_) {
          _loading = null; // a later painter tries again
        }
      }();
}

/// Where the logo sits inside the splash art's white disc (sync/gen_brand_assets.py splash_art(): a disc of radius
/// 210 centred at (520, 500) of the 4x art, the logo fitted into 300 × 270 centred at (520, 505) = 237 × 270).
const Rect _logoInDisc = Rect.fromLTWH(92 / 420, 80 / 420, 237 / 420, 270 / 420);

/// Paints Alfaheem's logo, or the part of it the loader has revealed: from [tail] to [head] (0 → 1, bottom to top).
/// [ghost] is the opacity of the whole logo drawn faintly underneath (the loader's track; 0 = none).
class AppLogoPainter extends CustomPainter {
  AppLogoPainter({
    required this.primary,
    required this.accent,
    this.head = 1,
    this.tail = 0,
    this.ghost = 0,
    this.disc = false,
    Listenable? repaint,
  })  : night = ThemeConfigProvider.liveDark,
        super(repaint: repaint == null ? _LogoImage.image : Listenable.merge([repaint, _LogoImage.image])) {
    if (_LogoImage.image.value == null) unawaited(_LogoImage.load());
  }

  final Color primary, accent;
  final double head, tail, ghost;

  /// The white disc of the splash art behind the logo (the box is then the disc's square).
  final bool disc;

  /// The app was dark when this painter was made (the loader makes one per frame, so a switch shows at once).
  final bool night;

  /// Waits until the logo picture is decoded.
  static Future<void> precache() => _LogoImage.load();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final box = Offset.zero & size;
    final Rect logo;
    if (disc) {
      final side = math.min(size.width, size.height);
      final d = Rect.fromCenter(center: box.center, width: side, height: side);
      canvas.drawCircle(d.center, side / 2, Paint()..color = Colors.white); // the splash art's disc (artwork, not UI)
      logo = Rect.fromLTWH(d.left + _logoInDisc.left * side, d.top + _logoInDisc.top * side,
          _logoInDisc.width * side, _logoInDisc.height * side);
    } else if (night && primary != accent) {
      // dark mode: a light disc of the box's side, the logo 72 % of it high (its empty corners may touch the rim)
      final side = math.min(size.width, size.height);
      canvas.drawCircle(box.center, side / 2, Paint()..color = const Color(0xFFF7F4EC)); // warm white (artwork)
      const aspect = 237 / 270;
      final tall = side * 0.72;
      logo = Rect.fromCenter(center: box.center, width: tall * aspect, height: tall);
    } else {
      const aspect = 237 / 270;
      final w = math.min(size.width, size.height * aspect);
      logo = Rect.fromCenter(center: box.center, width: w, height: w / aspect);
    }
    final img = _LogoImage.image.value;
    if (img == null) return;
    final src = Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
    Paint ink(double alpha) {
      final p = Paint()
        ..isAntiAlias = true
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(0, 0, 0, alpha.clamp(0.0, 1.0));
      if (primary == accent) {
        // one ink, alpha = 1 − 0.75 × luminance: the navy parts stay solid, the light book recedes
        p.colorFilter = ColorFilter.matrix(<double>[
          0, 0, 0, 0, primary.r * 255, //
          0, 0, 0, 0, primary.g * 255,
          0, 0, 0, 0, primary.b * 255,
          -0.75 * 0.2126, -0.75 * 0.7152, -0.75 * 0.0722, 1, 0,
        ]);
      }
      return p;
    }

    final h = head.clamp(0.0, 1.0), t = tail.clamp(0.0, 1.0);
    if (h >= 1 && t <= 0) {
      canvas.drawImageRect(img, src, logo, ink(1));
      return;
    }
    if (ghost > 0) canvas.drawImageRect(img, src, logo, ink(ghost));
    if (h <= t) return;
    // The reveal: visible between the wipe's edge (below) and the head's edge (above), each [feather] soft.
    final feather = logo.height * 0.18;
    final travel = logo.height + feather;
    final headY = logo.bottom - h * travel; // transparent above headY, opaque from headY + feather
    final tailY = logo.bottom - t * travel; // opaque above tailY, transparent from tailY + feather
    final area = logo.inflate(2);
    canvas.saveLayer(area, Paint());
    canvas.drawImageRect(img, src, logo, ink(1));
    // dstIn keeps only the mask's alpha: any opaque colour and its transparent twin
    final solid = primary.withValues(alpha: 1), clear = primary.withValues(alpha: 0);
    canvas.drawRect(
        area,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = ui.Gradient.linear(Offset(0, headY), Offset(0, headY + feather), [clear, solid]));
    if (t > 0) {
      canvas.drawRect(
          area,
          Paint()
            ..blendMode = BlendMode.dstIn
            ..shader = ui.Gradient.linear(Offset(0, tailY), Offset(0, tailY + feather), [solid, clear]));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(AppLogoPainter old) =>
      old.primary != primary ||
      old.accent != accent ||
      old.head != head ||
      old.tail != tail ||
      old.ghost != ghost ||
      old.disc != disc ||
      old.night != night;
}
