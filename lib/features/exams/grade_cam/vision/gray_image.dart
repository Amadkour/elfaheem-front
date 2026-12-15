// Grade Cam vision: the one image type every step works on. A plain luminance raster (one byte a pixel, row-major),
// so the code runs the same on a decoded photo, a camera Y plane or a test fixture, with no platform object.
library;

import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// A point in image (or table) coordinates.
class GcPoint {
  const GcPoint(this.x, this.y);
  final double x, y;

  @override
  String toString() => '(${x.toStringAsFixed(1)}, ${y.toStringAsFixed(1)})';
}

/// An 8-bit luminance image.
class GrayImage {
  GrayImage(this.width, this.height, [Uint8List? data])
      : assert(data == null || data.length >= width * height),
        data = data ?? Uint8List(width * height);

  final int width, height;
  final Uint8List data;

  int get longSide => width > height ? width : height;

  /// From a decoded `package:image` picture (Rec. 601 luma).
  factory GrayImage.fromImage(img.Image im) {
    final w = im.width, h = im.height;
    final out = Uint8List(w * h);
    if (im.format == img.Format.uint8 && !im.hasPalette && im.numChannels >= 3) {
      final ch = im.numChannels;
      final bytes = im.toUint8List();
      final stride = im.rowStride;
      for (var y = 0, o = 0; y < h; y++) {
        var p = y * stride;
        for (var x = 0; x < w; x++, p += ch) {
          out[o++] = (bytes[p] * 77 + bytes[p + 1] * 150 + bytes[p + 2] * 29) >> 8;
        }
      }
    } else {
      var o = 0;
      for (final px in im) {
        out[o++] = px.luminanceNormalized.clamp(0.0, 1.0) * 255 ~/ 1;
      }
    }
    return GrayImage(w, h, out);
  }

  /// From a camera luminance plane (the Y of YUV420 / NV21), whose rows may be padded to [rowStride].
  factory GrayImage.fromPlane(Uint8List bytes, int width, int height, {int? rowStride, int pixelStride = 1}) {
    final stride = rowStride ?? width * pixelStride;
    if (stride == width && pixelStride == 1) return GrayImage(width, height, Uint8List.sublistView(bytes, 0, width * height));
    final out = Uint8List(width * height);
    for (var y = 0, o = 0; y < height; y++) {
      var p = y * stride;
      for (var x = 0; x < width; x++, p += pixelStride) {
        out[o++] = bytes[p];
      }
    }
    return GrayImage(width, height, out);
  }

  /// From a BGRA plane (the iOS camera format).
  factory GrayImage.fromBgra(Uint8List bytes, int width, int height, {int? rowStride}) {
    final stride = rowStride ?? width * 4;
    final out = Uint8List(width * height);
    for (var y = 0, o = 0; y < height; y++) {
      var p = y * stride;
      for (var x = 0; x < width; x++, p += 4) {
        out[o++] = (bytes[p + 2] * 77 + bytes[p + 1] * 150 + bytes[p] * 29) >> 8;
      }
    }
    return GrayImage(width, height, out);
  }

  img.Image toImage() {
    final im = img.Image(width: width, height: height, numChannels: 1);
    im.toUint8List().setRange(0, width * height, data);
    return im;
  }

  /// Shrinks by a whole factor, averaging each [f]×[f] block (keeps thin ruled lines visible as grey).
  GrayImage boxDown(int f) {
    if (f <= 1) return this;
    final w = width ~/ f, h = height ~/ f;
    final out = Uint8List(w * h);
    final src = data;
    if (f == 2) {
      for (var y = 0, o = 0; y < h; y++) {
        var p = y * 2 * width, q = p + width;
        for (var x = 0; x < w; x++, p += 2, q += 2) {
          out[o++] = (src[p] + src[p + 1] + src[q] + src[q + 1] + 2) >> 2;
        }
      }
      return GrayImage(w, h, out);
    }
    final acc = Int32List(w);
    final area = f * f, half = area >> 1;
    for (var y = 0, o = 0; y < h; y++) {
      acc.fillRange(0, w, 0);
      for (var dy = 0; dy < f; dy++) {
        var p = (y * f + dy) * width;
        for (var x = 0; x < w; x++) {
          var s = 0;
          for (var dx = 0; dx < f; dx++) {
            s += src[p++];
          }
          acc[x] += s;
        }
      }
      for (var x = 0; x < w; x++) {
        out[o++] = (acc[x] + half) ~/ area;
      }
    }
    return GrayImage(w, h, out);
  }

  /// Shrinks so the long side is about [target] (whole factor), or returns this when already small.
  GrayImage downTo(int target) => boxDown((longSide / target).round().clamp(1, 64));

  /// Bilinear sample; coordinates outside the image are clamped to its edge.
  double sample(double x, double y) {
    if (x < 0) x = 0;
    if (y < 0) y = 0;
    final mx = width - 1.001, my = height - 1.001;
    if (x > mx) x = mx;
    if (y > my) y = my;
    final x0 = x.toInt(), y0 = y.toInt();
    final fx = x - x0, fy = y - y0;
    final p = y0 * width + x0;
    final a = data[p], b = data[p + 1], c = data[p + width], d = data[p + width + 1];
    final top = a + (b - a) * fx, bot = c + (d - c) * fx;
    return top + (bot - top) * fy;
  }
}

/// A 3×3 projective map, row-major, used as table → image.
class GcHomography {
  GcHomography(this.m) : assert(m.length == 9);
  final Float64List m;

  GcPoint map(double u, double v) {
    final w = m[6] * u + m[7] * v + m[8];
    return GcPoint((m[0] * u + m[1] * v + m[2]) / w, (m[3] * u + m[4] * v + m[5]) / w);
  }

  /// The same map into an image [s] times larger (a registration found on a preview, used on the full photo).
  GcHomography scaled(double s) =>
      GcHomography(Float64List.fromList([m[0] * s, m[1] * s, m[2] * s, m[3] * s, m[4] * s, m[5] * s, m[6], m[7], m[8]]));

  GcHomography inverse() {
    final a = m[0], b = m[1], c = m[2], d = m[3], e = m[4], f = m[5], g = m[6], h = m[7], i = m[8];
    final co0 = e * i - f * h, co1 = f * g - d * i, co2 = d * h - e * g;
    final det = a * co0 + b * co1 + c * co2;
    final k = 1.0 / det;
    return GcHomography(Float64List.fromList([
      co0 * k, (c * h - b * i) * k, (b * f - c * e) * k, //
      co1 * k, (a * i - c * g) * k, (c * d - a * f) * k, //
      co2 * k, (b * g - a * h) * k, (a * e - b * d) * k,
    ]));
  }

  /// The map taking the unit square's corners (0,0) (1,0) (1,1) (0,1) to [q] (same order).
  static GcHomography fromQuad(List<GcPoint> q) {
    final x0 = q[0].x, y0 = q[0].y, x1 = q[1].x, y1 = q[1].y, x2 = q[2].x, y2 = q[2].y, x3 = q[3].x, y3 = q[3].y;
    final dx1 = x1 - x2, dx2 = x3 - x2, dx3 = x0 - x1 + x2 - x3;
    final dy1 = y1 - y2, dy2 = y3 - y2, dy3 = y0 - y1 + y2 - y3;
    final den = dx1 * dy2 - dx2 * dy1;
    final g = (dx3 * dy2 - dx2 * dy3) / den, h = (dx1 * dy3 - dx3 * dy1) / den;
    return GcHomography(Float64List.fromList([x1 - x0 + g * x1, x3 - x0 + h * x3, x0, y1 - y0 + g * y1, y3 - y0 + h * y3, y0, g, h, 1]));
  }

  /// Least-squares fit of `src[i] -> dst[i]` (flat x,y lists); null when the system is degenerate.
  static GcHomography? fit(List<double> src, List<double> dst, [List<bool>? use]) {
    final n = src.length ~/ 2;
    // normalise the image side so the normal equations stay well conditioned
    var cx = 0.0, cy = 0.0, k = 0;
    for (var i = 0; i < n; i++) {
      if (use != null && !use[i]) continue;
      cx += dst[2 * i];
      cy += dst[2 * i + 1];
      k++;
    }
    if (k < 4) return null;
    cx /= k;
    cy /= k;
    var sc = 0.0;
    for (var i = 0; i < n; i++) {
      if (use != null && !use[i]) continue;
      sc += (dst[2 * i] - cx).abs() + (dst[2 * i + 1] - cy).abs();
    }
    sc = sc / (2 * k);
    if (sc < 1e-9) return null;
    final a = Float64List(64), b = Float64List(8), r = Float64List(8);
    void add(double rhs) {
      for (var i = 0; i < 8; i++) {
        final ri = r[i];
        if (ri == 0) continue;
        b[i] += ri * rhs;
        for (var j = 0; j < 8; j++) {
          a[i * 8 + j] += ri * r[j];
        }
      }
    }

    for (var i = 0; i < n; i++) {
      if (use != null && !use[i]) continue;
      final u = src[2 * i], v = src[2 * i + 1];
      final x = (dst[2 * i] - cx) / sc, y = (dst[2 * i + 1] - cy) / sc;
      r[0] = u; r[1] = v; r[2] = 1; r[3] = 0; r[4] = 0; r[5] = 0; r[6] = -u * x; r[7] = -v * x;
      add(x);
      r[0] = 0; r[1] = 0; r[2] = 0; r[3] = u; r[4] = v; r[5] = 1; r[6] = -u * y; r[7] = -v * y;
      add(y);
    }
    // Gaussian elimination with partial pivoting
    for (var c = 0; c < 8; c++) {
      var p = c;
      for (var i = c + 1; i < 8; i++) {
        if (a[i * 8 + c].abs() > a[p * 8 + c].abs()) p = i;
      }
      if (a[p * 8 + c].abs() < 1e-12) return null;
      if (p != c) {
        for (var j = 0; j < 8; j++) {
          final t = a[c * 8 + j];
          a[c * 8 + j] = a[p * 8 + j];
          a[p * 8 + j] = t;
        }
        final t = b[c];
        b[c] = b[p];
        b[p] = t;
      }
      for (var i = c + 1; i < 8; i++) {
        final f = a[i * 8 + c] / a[c * 8 + c];
        if (f == 0) continue;
        for (var j = c; j < 8; j++) {
          a[i * 8 + j] -= f * a[c * 8 + j];
        }
        b[i] -= f * b[c];
      }
    }
    final h = Float64List(8);
    for (var i = 7; i >= 0; i--) {
      var s = b[i];
      for (var j = i + 1; j < 8; j++) {
        s -= a[i * 8 + j] * h[j];
      }
      h[i] = s / a[i * 8 + i];
    }
    // undo the normalisation: x = sc * x' + cx
    return GcHomography(Float64List.fromList([
      sc * h[0] + cx * h[6], sc * h[1] + cx * h[7], sc * h[2] + cx, //
      sc * h[3] + cy * h[6], sc * h[4] + cy * h[7], sc * h[5] + cy, //
      h[6], h[7], 1,
    ]));
  }
}
