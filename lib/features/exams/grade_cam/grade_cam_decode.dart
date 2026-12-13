// Grade Cam: the model's output side, a port of back/mlops/gradecam/spec.py sections 3 and 4 (pure Dart, no platform
// object, so it runs in an isolate and is tested against the Python code's own candidates).
//
//   logits [T, 23]  ->  p = softmax(logits / temperature)  ->  CTC prefix beam search (8 prefixes, symbols with p >= 1e-4)
//   -> each prefix folded to a value (cells) or a digit string (the seat number), equal ones summed, best 4.
//
// Classes: 0 CTC blank, 1..10 Western 0-9, 11..20 Arabic-Indic 0-9, 21 '.', 22 half.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'grade_cam_rules.dart';

const int kGcClasses = 23;
const int kGcBlank = 0, kGcDot = 21, kGcHalf = 22;
const int kGcBeam = 8;
const double kGcPrune = 1e-4;
const double kGcTempCell = 0.95, kGcTempSeat = 1.05;
const double _neg = -1e30;

/// numpy's logaddexp.
double _lae(double a, double b) {
  if (a == b) return a + math.ln2;
  final d = a - b;
  return d > 0 ? a + _log1p(math.exp(-d)) : b + _log1p(math.exp(d));
}

double _log1p(double x) => x.abs() < 1e-5 ? x - x * x / 2 : math.log(1 + x);

/// log(softmax(logits / temperature)) per time step; [logits] is [steps] x 23, row-major.
Float64List gcLogSoftmax(Float32List logits, int steps, double temperature) {
  final out = Float64List(steps * kGcClasses);
  for (var t = 0; t < steps; t++) {
    final o = t * kGcClasses;
    var mx = double.negativeInfinity;
    for (var c = 0; c < kGcClasses; c++) {
      final z = logits[o + c] / temperature;
      out[o + c] = z;
      if (z > mx) mx = z;
    }
    var sum = 0.0;
    for (var c = 0; c < kGcClasses; c++) {
      out[o + c] -= mx;
      sum += math.exp(out[o + c]);
    }
    final ls = math.log(sum);
    for (var c = 0; c < kGcClasses; c++) {
      out[o + c] -= ls;
    }
  }
  return out;
}

/// CTC prefix beam search: (prefix as class ids, probability), best first.
List<(List<int>, double)> gcBeam(Float64List logp, int steps, {int width = kGcBeam}) {
  final thr = math.log(kGcPrune);
  // prefix (class ids as code units) -> [log p ending in blank, log p ending in a symbol]
  var beams = <String, List<double>>{'': [0.0, _neg]};
  for (var t = 0; t < steps; t++) {
    final o = t * kGcClasses;
    final syms = <int>[
      for (var c = 1; c < kGcClasses; c++)
        if (logp[o + c] >= thr) c,
    ];
    final blank = logp[o + kGcBlank];
    final nxt = <String, List<double>>{};
    beams.forEach((pre, st) {
      final pb = st[0], pnb = st[1];
      final tot = _lae(pb, pnb);
      final cur = nxt[pre] ?? [_neg, _neg];
      cur[0] = _lae(cur[0], tot + blank);
      if (pre.isNotEmpty) cur[1] = _lae(cur[1], pnb + logp[o + pre.codeUnitAt(pre.length - 1)]);
      nxt[pre] = cur;
      for (final c in syms) {
        final next = pre + String.fromCharCode(c);
        final n = nxt[next] ?? [_neg, _neg];
        final base = (pre.isNotEmpty && pre.codeUnitAt(pre.length - 1) == c) ? pb : tot;
        n[1] = _lae(n[1], base + logp[o + c]);
        nxt[next] = n;
      }
    });
    final entries = nxt.entries.toList();
    final score = [for (final e in entries) _lae(e.value[0], e.value[1])];
    final order = List<int>.generate(entries.length, (i) => i)
      ..sort((x, y) {
        final d = score[y].compareTo(score[x]);
        return d != 0 ? d : x.compareTo(y); // a stable sort: ties keep the insertion order
      });
    beams = {for (final i in order.take(width)) entries[i].key: entries[i].value};
  }
  final out = <(List<int>, double)>[
    for (final e in beams.entries) (e.key.codeUnits, math.exp(math.min(0.0, _lae(e.value[0], e.value[1])))),
  ];
  // best first; ties keep the beam order
  final idx = List<int>.generate(out.length, (i) => i)
    ..sort((x, y) {
      final d = out[y].$2.compareTo(out[x].$2);
      return d != 0 ? d : x.compareTo(y);
    });
  return [for (final i in idx) out[i]];
}

String _chars(List<int> labels) => String.fromCharCodes([
      for (final c in labels) c == kGcDot ? 0x2E : (c == kGcHalf ? 0x68 : 0x30 + (c - 1) % 10),
    ]);

final RegExp _int = RegExp(r'^(\d{1,3})\.?$');
final RegExp _halfRe = RegExp(r'^(\d{0,3})h$');
final RegExp _dec = RegExp(r'^(\d{0,3})\.(\d)$');

/// Marks a prefix that is not a number.
const Object gcInvalid = #invalid;

/// A label string to its number: '7' 7, '7.' 7 (a stray dot), '7½' 7.5, '½' 0.5, '7.5' 7.5, '.5' 0.5; empty -> null
/// (an empty cell); anything else -> [gcInvalid].
Object? gcFoldValue(List<int> labels) {
  if (labels.isEmpty) return null;
  final s = _chars(labels);
  var m = _int.firstMatch(s);
  if (m != null) return int.parse(m.group(1)!).toDouble();
  m = _halfRe.firstMatch(s);
  if (m != null) return int.parse(m.group(1)!.isEmpty ? '0' : m.group(1)!) + 0.5;
  m = _dec.firstMatch(s);
  if (m != null) return int.parse(m.group(1)!.isEmpty ? '0' : m.group(1)!) + int.parse(m.group(2)!) / 10.0;
  return gcInvalid;
}

/// A label string to a digit string (both scripts -> 0-9); empty -> null; '.' / half -> [gcInvalid].
Object? gcFoldSeat(List<int> labels) {
  if (labels.isEmpty) return null;
  final s = _chars(labels);
  return RegExp(r'^\d+$').hasMatch(s) ? s : gcInvalid;
}

List<(Object?, double)> _fold(List<(List<int>, double)> prefixes, Object? Function(List<int>) fn, int k) {
  final keys = <Object?>[];
  final acc = <Object?, double>{};
  for (final (pre, p) in prefixes) {
    final v = fn(pre);
    if (identical(v, gcInvalid)) continue;
    if (!acc.containsKey(v)) keys.add(v);
    acc[v] = (acc[v] ?? 0) + p;
  }
  final idx = List<int>.generate(keys.length, (i) => i)
    ..sort((x, y) {
      final d = acc[keys[y]]!.compareTo(acc[keys[x]]!);
      return d != 0 ? d : x.compareTo(y);
    });
  return [for (final i in idx.take(k)) (keys[i], math.min(1.0, acc[keys[i]]!))];
}

/// Up to [k] (value | null, probability) of a cell, best first; [logits] is [steps] x 23.
List<(num?, double)> gcCellCandidates(Float32List logits, int steps, {double temperature = kGcTempCell, int k = 4}) {
  final r = _fold(gcBeam(gcLogSoftmax(logits, steps, temperature), steps), gcFoldValue, k);
  return [for (final (v, p) in r) (v == null ? null : _num(v as double), p)];
}

/// Up to [k] (digit string | null, probability) of the seat number, best first.
List<(String?, double)> gcSeatCandidates(Float32List logits, int steps, {double temperature = kGcTempSeat, int k = 4}) {
  final r = _fold(gcBeam(gcLogSoftmax(logits, steps, temperature), steps), gcFoldSeat, k);
  return [for (final (v, p) in r) (v as String?, p)];
}

num _num(double v) => v == v.truncateToDouble() ? v.toInt() : v;

/// The cell reading the rules work on.
GcCellRead gcCellRead(List<(num?, double)> cands) => GcCellRead([for (final (v, p) in cands) GcCand(v, p)]);

/// The seat number's whole-string candidates as one candidate list per digit. The digit count is the best candidate's;
/// a digit's probability is the summed probability of the candidates (of that length) that have it there, so it is never
/// above the best string's own probability (the mass of strings that were not kept counts against it). Null when the best
/// reading is an empty band.
GcSeatRead? gcSeatRead(List<(String?, double)> cands) {
  if (cands.isEmpty || cands.first.$1 == null) return null;
  final len = cands.first.$1!.length;
  final digits = <List<GcCand>>[];
  for (var i = 0; i < len; i++) {
    final acc = <int, double>{};
    for (final (s, p) in cands) {
      if (s == null || s.length != len) continue;
      final d = s.codeUnitAt(i) - 0x30;
      acc[d] = (acc[d] ?? 0) + p;
    }
    final order = acc.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    digits.add([for (final e in order) GcCand(e.key, e.value)]);
  }
  return GcSeatRead(digits);
}
