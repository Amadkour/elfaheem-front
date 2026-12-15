// Grade Cam vision: when to take the photo by itself. Pure functions over small grey preview frames, and the state
// machine that turns them into ONE capture per cover.
//
// A frame is worth capturing when the phone is still (the last frames barely differ), the table is in focus, no
// light patch sits on a marks cell, and the cover is really there (it registers). After a capture the gate waits
// for the scene to CHANGE before it arms again: the cover leaves, or another cover takes its place (the handwriting
// in the marks column and on the seat rule is different). Holding the same cover under the camera never captures
// it twice. The reason it is not firing is always given, for the on-screen hint.
//
// Frames: about 480–640 px on the long side (the table must be at least ~100 px tall to register), 8–15 a second.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'cover_register.dart';
import 'cover_template.dart';

// ------------------------------------------------------------------------------------------------ measures
/// Mean absolute difference of two frames in grey levels (sampled every [step] pixels). Infinite when their sizes differ.
double gcFrameDiff(GrayImage a, GrayImage b, {int step = 2}) {
  if (a.width != b.width || a.height != b.height) return double.infinity;
  final w = a.width, h = a.height, da = a.data, db = b.data;
  var s = 0, n = 0;
  for (var y = 0; y < h; y += step) {
    final row = y * w;
    for (var x = 0; x < w; x += step) {
      final d = da[row + x] - db[row + x];
      s += d < 0 ? -d : d;
      n++;
    }
  }
  return n == 0 ? 0 : s / n;
}

/// How much the picture moves over [frames] (oldest first): the mean difference between neighbours, in grey levels.
/// Near 1 is camera noise on a still phone; a moving phone is several times that.
double gcSteadiness(List<GrayImage> frames) {
  if (frames.length < 2) return double.infinity;
  var s = 0.0;
  for (var i = 1; i < frames.length; i++) {
    s += gcFrameDiff(frames[i - 1], frames[i]);
  }
  return s / (frames.length - 1);
}

/// Focus measure: the variance of the Laplacian over the region (the whole frame without one), divided by the
/// squared mean brightness so that exposure does not change it, times 1000.
double gcSharpness(GrayImage f, {List<GcPoint>? region}) {
  var x0 = 1, y0 = 1, x1 = f.width - 2, y1 = f.height - 2;
  if (region != null) {
    x0 = math.max(x0, region.map((p) => p.x).reduce(math.min).floor());
    y0 = math.max(y0, region.map((p) => p.y).reduce(math.min).floor());
    x1 = math.min(x1, region.map((p) => p.x).reduce(math.max).ceil());
    y1 = math.min(y1, region.map((p) => p.y).reduce(math.max).ceil());
  }
  if (x1 - x0 < 4 || y1 - y0 < 4) return 0;
  final w = f.width, d = f.data;
  var s = 0.0, s2 = 0.0, sg = 0.0;
  var n = 0;
  for (var y = y0; y <= y1; y++) {
    var p = y * w + x0;
    for (var x = x0; x <= x1; x++, p++) {
      final l = d[p - 1] + d[p + 1] + d[p - w] + d[p + w] - 4 * d[p];
      s += l;
      s2 += l * l;
      sg += d[p];
      n++;
    }
  }
  final mean = s / n, bright = sg / n;
  return (s2 / n - mean * mean) / (bright * bright + 1) * 1000;
}

/// Light patches on the marks column.
class GcGlare {
  const GcGlare(this.fraction, this.worstCell, this.worstCellFraction);

  /// Share of the marks column that is burnt out.
  final double fraction;

  /// The cell with the largest burnt-out share, and that share.
  final GcCellKey? worstCell;
  final double worstCellFraction;

  /// A burnt-out patch covers a real part of a cell: what is written there cannot be read.
  bool get onCell => worstCellFraction >= 0.18;
}

/// Burnt-out pixels inside the marks column of a registered frame. A pixel counts when it is at the top of the
/// range AND clearly brighter than the paper around the table (so a page that is simply white is not "glare").
GcGlare gcGlare(GrayImage f, GcRegistration reg) {
  const t = GcCoverTemplate.instance;
  final h = reg.tableToImage;
  // the paper's level: the median of points spread over the corrector's column
  final paperSamples = <double>[];
  for (var r = 1; r < 15; r++) {
    final v = (reg.rowV[r] + reg.rowV[r + 1]) / 2;
    for (final k in const [0.25, 0.5, 0.75]) {
      final p = h.map(t.colLines[0] + (t.colLines[1] - t.colLines[0]) * k, v);
      paperSamples.add(f.sample(p.x, p.y));
    }
  }
  paperSamples.sort();
  final paper = paperSamples[paperSamples.length ~/ 2];
  final level = math.max(250.0, math.min(255.0, paper + 14));
  var all = 0, burnt = 0;
  GcCellKey? worst;
  var worstShare = 0.0;
  for (final key in GcCellKey.tableCells) {
    final c = t.cell(key, reg.rowV);
    var n = 0, b = 0;
    for (var j = 0; j < 6; j++) {
      final v = c.v0 + c.height * (j + 0.5) / 6;
      for (var i = 0; i < 16; i++) {
        final p = h.map(c.u0 + c.width * (i + 0.5) / 16, v);
        n++;
        if (f.sample(p.x, p.y) >= level && paper < 246) b++;
      }
    }
    all += n;
    burnt += b;
    if (b / n > worstShare) {
      worstShare = b / n;
      worst = key;
    }
  }
  return GcGlare(burnt / all, worst, worstShare);
}

/// What the cheap line check saw.
class GcCoverHint {
  const GcCoverHint(this.present, this.pitch, this.top, this.bottom, this.strips);
  final bool present;

  /// Distance between two row lines, in pixels of the frame.
  final double pitch;

  /// The rows of the frame the ladder of lines spans.
  final int top, bottom;

  /// How many vertical strips of the frame showed the ladder.
  final int strips;
}

/// A cheap sign that the cover's table is in the frame, without registering it: a ladder of ten or more thin,
/// evenly spaced horizontal lines, seen in at least two vertical strips. It only says "something like the table is
/// here" (a ruled notebook page would pass): [gcLocate] is the real check.
GcCoverHint gcCoverPresent(GrayImage f) {
  final w = f.width, h = f.height, d = f.data;
  final sw = math.max(6, w ~/ 40);
  final prof = Float64List(h);
  final found = <(double, int, int)>[];
  for (var x0 = 0; x0 + sw <= w; x0 += sw) {
    for (var y = 0; y < h; y++) {
      var s = 0;
      final p = y * w + x0;
      for (var x = 0; x < sw; x++) {
        s += d[p + x];
      }
      prof[y] = s / sw;
    }
    // dips: rows darker than both neighbours and than the brightest row within reach
    final dips = <int>[];
    for (var y = 2; y < h - 2; y++) {
      if (prof[y] > prof[y - 1] || prof[y] >= prof[y + 1]) continue;
      var bg = 0.0;
      for (var k = -4; k <= 4; k++) {
        final yy = y + k;
        if (yy >= 0 && yy < h && prof[yy] > bg) bg = prof[yy];
      }
      if (bg - prof[y] >= math.max(8.0, bg * 0.07)) dips.add(y);
    }
    // the longest ladder of evenly spaced dips
    var best = 0, bestTop = 0, bestBottom = 0;
    var bestPitch = 0.0;
    for (var i = 0; i + 1 < dips.length; i++) {
      for (var j = i + 1; j < dips.length && j <= i + 2; j++) {
        final pitch0 = (dips[j] - dips[i]).toDouble();
        if (pitch0 < 4 || pitch0 > h / 8) continue;
        var count = 2, last = dips[j], k = j + 1;
        var pitch = pitch0;
        while (k < dips.length) {
          final gap = dips[k] - last;
          if (gap > pitch * 1.25 + 1) break;
          if (gap >= pitch * 0.75 - 1) {
            count++;
            pitch = (pitch * (count - 2) + gap) / (count - 1);
            last = dips[k];
          }
          k++;
        }
        if (count > best) {
          best = count;
          bestTop = dips[i];
          bestBottom = last;
          bestPitch = pitch;
        }
      }
    }
    if (best < 10) continue;
    // ruled lines are thin: most of a period is paper (lines of text are dark for about half of it)
    if (bestPitch >= 7) {
      var dark = 0;
      for (var y = bestTop; y <= bestBottom; y++) {
        var bg = 0.0;
        for (var k = -4; k <= 4; k++) {
          final yy = y + k;
          if (yy >= 0 && yy < h && prof[yy] > bg) bg = prof[yy];
        }
        if (bg - prof[y] >= math.max(8.0, bg * 0.07)) dark++;
      }
      if (dark > (bestBottom - bestTop + 1) * 0.45) continue;
    }
    found.add((bestPitch, bestTop, bestBottom));
  }
  if (found.length < 2) return GcCoverHint(false, 0, 0, 0, found.length);
  // two strips that agree on the pitch and overlap
  for (var i = 0; i < found.length; i++) {
    var agree = 1, top = found[i].$2, bottom = found[i].$3;
    for (var j = 0; j < found.length; j++) {
      if (i == j) continue;
      final samePitch = (found[j].$1 - found[i].$1).abs() <= found[i].$1 * 0.2;
      final overlap = math.min(found[j].$3, found[i].$3) - math.max(found[j].$2, found[i].$2);
      if (samePitch && overlap > (found[i].$3 - found[i].$2) * 0.5) {
        agree++;
        top = math.min(top, found[j].$2);
        bottom = math.max(bottom, found[j].$3);
      }
    }
    if (agree >= 2) return GcCoverHint(true, found[i].$1, top, bottom, agree);
  }
  return GcCoverHint(false, 0, 0, 0, found.length);
}

/// What is written on a cover, as a small vector: how dark each part of every marks cell, of the big total box and
/// of the seat band is. Two frames of the same cover give nearly the same vector; another cover does not.
Float32List gcInkFingerprint(GrayImage f, GcRegistration reg) {
  const t = GcCoverTemplate.instance;
  const bx = 8, by = 3, sx = 3, sy = 3; // blocks a cell, samples a block
  final cells = [...GcCellKey.tableCells, GcCellKey.totalBox];
  final out = Float32List((cells.length + 1) * bx * by);
  final vals = Float64List(bx * sx * by * sy), sorted = Float64List(bx * sx * by * sy);
  final h = reg.tableToImage;
  void pool(int slot) {
    sorted.setAll(0, vals);
    sorted.sort();
    final paper = math.max(1.0, sorted[(sorted.length * 0.85).floor()]);
    for (var b = 0; b < by; b++) {
      for (var a = 0; a < bx; a++) {
        var s = 0.0;
        for (var j = 0; j < sy; j++) {
          for (var i = 0; i < sx; i++) {
            final v = vals[(b * sy + j) * bx * sx + a * sx + i];
            if (v < paper) s += (paper - v) / paper;
          }
        }
        out[slot * bx * by + b * bx + a] = s / (sx * sy);
      }
    }
  }

  for (var c = 0; c < cells.length; c++) {
    final r = t.cell(cells[c], reg.rowV);
    final iu = r.width * 0.07, iv = r.height * 0.14;
    for (var j = 0; j < by * sy; j++) {
      final v = r.v0 + iv + (r.height - 2 * iv) * (j + 0.5) / (by * sy);
      for (var i = 0; i < bx * sx; i++) {
        final p = h.map(r.u0 + iu + (r.width - 2 * iu) * (i + 0.5) / (bx * sx), v);
        vals[j * bx * sx + i] = f.sample(p.x, p.y);
      }
    }
    pool(c);
  }
  if (reg.seatRuleFound) {
    final a = reg.seatP1, b = reg.seatP2;
    final dx = b.x - a.x, dy = b.y - a.y;
    for (var j = 0; j < by * sy; j++) {
      // from 2 % to 14 % of the rule's length above the rule
      final up = 0.02 + 0.12 * (1 - (j + 0.5) / (by * sy));
      for (var i = 0; i < bx * sx; i++) {
        final al = (i + 0.5) / (bx * sx);
        vals[j * bx * sx + i] = f.sample(a.x + dx * al + dy * up, a.y + dy * al - dx * up);
      }
    }
    pool(cells.length);
  }
  return out;
}

/// How different two fingerprints are (0 = the same picture): the mean difference of the three cells that differ
/// most, so one changed number is enough and noise spread over all cells is not.
double gcFingerprintDistance(Float32List a, Float32List b) {
  const block = 24;
  final n = a.length ~/ block;
  final per = Float64List(n);
  for (var c = 0; c < n; c++) {
    var s = 0.0;
    for (var k = c * block; k < (c + 1) * block; k++) {
      s += (a[k] - b[k]).abs();
    }
    per[c] = s / block;
  }
  per.sort();
  return (per[n - 1] + per[n - 2] + per[n - 3]) / 3;
}

// ------------------------------------------------------------------------------------------------ the gate
/// Why the gate is not capturing (or that it just did). [code] is the stable string for the hint.
enum GcGateHint {
  /// Just fired: take the photo now.
  capture('capture'),

  /// Everything is right; counting the last frames before firing.
  hold('hold'),
  moving('moving'),
  blurry('blurry'),
  glare('glare'),
  noCover('no_cover'),

  /// This cover was already captured: waiting for the next one.
  sameCover('same_cover'),
  paused('paused');

  const GcGateHint(this.code);
  final String code;
}

class GcGateConfig {
  const GcGateConfig({
    this.window = 4,
    this.moveMax = 2.6,
    this.sharpMin = 40.0,
    this.sharpOfBest = 0.55,
    this.glareMax = 0.06,
    this.needFrames = 3,
    this.goneFrames = 3,
    this.sameMax = 0.035,
  });

  /// Frames the steadiness is measured over (about 300 ms of preview).
  final int window;

  /// Largest [gcSteadiness] that still counts as a still phone.
  final double moveMax;

  /// Smallest [gcSharpness] of the table region, and the share of the best sharpness seen on this scene.
  final double sharpMin, sharpOfBest;

  /// Largest burnt-out share of the marks column (a patch on a single cell blocks whatever the share).
  final double glareMax;

  /// Good frames in a row before firing.
  final int needFrames;

  /// Still frames in a row without a cover that count as "the cover is gone".
  final int goneFrames;

  /// Largest [gcFingerprintDistance] that still counts as the cover already captured.
  final double sameMax;
}

class GcGateDecision {
  const GcGateDecision({
    required this.fire,
    required this.hint,
    this.failure,
    this.registration,
    this.motion = double.nan,
    this.sharpness = double.nan,
    this.glare,
    this.progress = 0,
  });

  /// True on exactly one frame per cover: capture now.
  final bool fire;
  final GcGateHint hint;

  /// With [GcGateHint.noCover]: what registering the frame answered (too small, cut by the edge, …).
  final GcRegFailure? failure;

  /// The cover as found on this preview frame (frame pixels), when it was looked for and found.
  final GcRegistration? registration;
  final double motion, sharpness;
  final GcGlare? glare;

  /// 0..1 towards firing while the frames are good.
  final double progress;
}

/// One capture per cover. Feed it every preview frame with [push]; it answers whether to capture and, if not, why.
class GcCaptureGate {
  GcCaptureGate({this.config = const GcGateConfig(), GcRegisterResult Function(GrayImage frame)? locate})
      : _locate = locate ?? ((f) => gcLocate(f, workLong: math.min(800, f.longSide)));

  final GcGateConfig config;
  final GcRegisterResult Function(GrayImage) _locate;

  final List<GrayImage> _frames = [];
  bool _paused = false, _waiting = false;
  int _good = 0, _gone = 0;
  double _bestSharp = 0;
  Float32List? _captured, _lastPrint;
  GcRegistration? _lastReg;

  bool get paused => _paused;

  /// True after a capture, until the scene changes.
  bool get waitingForChange => _waiting;

  void pause() {
    _paused = true;
    _frames.clear();
    _good = 0;
  }

  void resume() {
    _paused = false;
    _frames.clear();
    _good = 0;
  }

  /// Forget the last capture (it was thrown away): the cover in view may be captured again.
  void rearm() {
    _waiting = false;
    _captured = null;
    _good = 0;
    _gone = 0;
  }

  /// The person pressed the shutter: counts as this cover's capture, so the gate does not fire on it again.
  GcGateDecision fireNow() {
    _waiting = true;
    _captured = _lastPrint;
    _good = 0;
    _gone = 0;
    return GcGateDecision(fire: true, hint: GcGateHint.capture, registration: _lastReg, progress: 1);
  }

  GcGateDecision push(GrayImage frame) {
    if (_paused) return const GcGateDecision(fire: false, hint: GcGateHint.paused);
    if (_frames.isNotEmpty && (_frames.last.width != frame.width || _frames.last.height != frame.height)) _frames.clear();
    _frames.add(frame);
    if (_frames.length > config.window) _frames.removeAt(0);
    final motion = gcSteadiness(_frames);
    if (_frames.length < config.window || motion > config.moveMax) {
      _good = 0;
      _lastPrint = null;
      _lastReg = null;
      return GcGateDecision(fire: false, hint: GcGateHint.moving, motion: motion);
    }
    final found = _locate(frame);
    final reg = found.registration;
    if (reg == null) {
      _good = 0;
      _lastPrint = null;
      _lastReg = null;
      _bestSharp = 0;
      if (++_gone >= config.goneFrames && _waiting) {
        _waiting = false;
        _captured = null;
      }
      return GcGateDecision(fire: false, hint: GcGateHint.noCover, failure: found.failure, motion: motion);
    }
    _gone = 0;
    final print = gcInkFingerprint(frame, reg);
    _lastPrint = print;
    _lastReg = reg;
    final sharp = gcSharpness(frame, region: reg.corners);
    if (sharp > _bestSharp) _bestSharp = sharp;
    if (sharp < config.sharpMin || sharp < _bestSharp * config.sharpOfBest) {
      _good = 0;
      return GcGateDecision(fire: false, hint: GcGateHint.blurry, registration: reg, motion: motion, sharpness: sharp);
    }
    final glare = gcGlare(frame, reg);
    if (glare.onCell || glare.fraction > config.glareMax) {
      _good = 0;
      return GcGateDecision(fire: false, hint: GcGateHint.glare, registration: reg, motion: motion, sharpness: sharp, glare: glare);
    }
    if (_waiting) {
      // compared on a good frame only: blur or a light patch must not pass for "another cover".
      // After a manual capture taken while nothing was registered, the first cover seen is "the captured one".
      // Every one of the frames counted towards the next capture must differ, not just one.
      _captured ??= print;
      if (gcFingerprintDistance(_captured!, print) <= config.sameMax) {
        _good = 0;
        return GcGateDecision(fire: false, hint: GcGateHint.sameCover, registration: reg, motion: motion, sharpness: sharp, glare: glare);
      }
    }
    _good++;
    if (_good < config.needFrames) {
      return GcGateDecision(
        fire: false,
        hint: GcGateHint.hold,
        registration: reg,
        motion: motion,
        sharpness: sharp,
        glare: glare,
        progress: _good / config.needFrames,
      );
    }
    _waiting = true;
    _captured = print;
    _good = 0;
    return GcGateDecision(fire: true, hint: GcGateHint.capture, registration: reg, motion: motion, sharpness: sharp, glare: glare, progress: 1);
  }
}
