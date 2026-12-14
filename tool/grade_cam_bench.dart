// Grade Cam decision bench (D-2340): runs the REAL verification rules (grade_cam_rules.dart) over a reader's cell
// candidates for a dataset split and reports, per field, how much is accepted without a person and how much of that
// is wrong. The release bar is 0 wrong auto-accepted cells on the held-out split.
//
//   dart run tool/grade_cam_bench.dart <cands.json> <truth_dir> [--sweep] [--cell-min 0.9] [--margin 3] [--seat-min 0.97]
//
// cands.json: {cover_id: {cell_key: [[value|null, p], ...], "seat": [[digit|null, p], ...] per digit as a list of lists,
// or [[string, p], ...]}}. truth_dir: the split's truth/ folder (one <cover_id>.json each).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_rules.dart';

const _fields = ['question', 'written', 'coursework', 'practical', 'totalTable', 'totalBox'];

class _Stat {
  int cells = 0, top1 = 0, auto = 0, wrongAuto = 0;
}

GcCell? _cellOf(String key) => switch (key) {
      'written' => const GcCell(GcField.written),
      'coursework' => const GcCell(GcField.coursework),
      'practical' => const GcCell(GcField.practical),
      'totalTable' => const GcCell(GcField.totalTable),
      'totalBox' => const GcCell(GcField.totalBox),
      _ when key.startsWith('q') => GcCell(GcField.question, int.parse(key.substring(1)) - 1),
      _ => null,
    };

String _fieldOf(GcCell c) => c.field == GcField.question ? 'question' : c.field.name;

num? _truthValue(Map t, GcCell c) {
  Object? v;
  switch (c.field) {
    case GcField.question:
      final q = t['questions'] as List;
      v = c.index < q.length ? (q[c.index] as Map)['value'] : null;
    case GcField.written:
      v = (t['written'] as Map?)?['value'];
    case GcField.coursework:
      v = (t['coursework'] as Map?)?['value'];
    case GcField.practical:
      v = (t['practical'] as Map?)?['value'];
    case GcField.totalTable:
      v = (t['total_table'] as Map?)?['value'];
    case GcField.totalBox:
      v = (t['total_box'] as Map?)?['value'];
  }
  return v as num?;
}

bool _same(num? a, num? b) => a == null || b == null ? a == b : gcUnits(a) == gcUnits(b);

GcSetup _setupOf(Map t) {
  final pm = t['practical_max'] as num?;
  return GcSetup(
    questions: (t['n_questions'] as num).toInt(),
    questionMax: [t['q_max'] as num],
    courseworkMax: (t['coursework_max'] as num?) ?? 0,
    practical: pm != null && pm > 0,
    practicalMax: pm ?? 0,
    halfMarks: t['has_half_marks'] == true,
  );
}

GcSeatRead? _seatOf(Object? raw) {
  if (raw is! List || raw.isEmpty) return null;
  if (raw.first is List && (raw.first as List).isNotEmpty && (raw.first as List).first is List) {
    // per digit: [[[d, p], ...], ...]
    return GcSeatRead([
      for (final d in raw) [for (final k in (d as List)) GcCand((k as List)[0] as num?, (k[1] as num).toDouble())],
    ]);
  }
  if (raw.first is List && (raw.first as List).first is String) {
    // string candidates [[s, p], ...] → per digit, the top string's digits with its probability, runner-ups from the
    // other strings of the same length.
    final top = (raw.first as List)[0] as String;
    final digits = <List<GcCand>>[];
    for (var i = 0; i < top.length; i++) {
      final m = <num, double>{};
      for (final k in raw) {
        final s = (k as List)[0] as String;
        if (s.length != top.length) continue;
        final d = int.tryParse(s[i]);
        if (d != null) m[d] = (m[d] ?? 0) + (k[1] as num).toDouble();
      }
      final l = [for (final e in m.entries) GcCand(e.key, e.value)]..sort((a, b) => b.p.compareTo(a.p));
      digits.add(l);
    }
    return GcSeatRead(digits);
  }
  // per digit flat: [[d, p], ...] — one candidate per digit
  return GcSeatRead([
    for (final k in raw) [GcCand((k as List)[0] as num?, (k[1] as num).toDouble())],
  ]);
}

class _Run {
  final stats = {for (final f in _fields) f: _Stat()};
  int covers = 0, clean = 0, needsLook = 0, arith = 0, wrongCleanCovers = 0;
  int errCovers = 0, errFlagged = 0, errClean = 0, falseArith = 0;
  int seatN = 0, seatTop1 = 0, seatEntryAuto = 0, seatEntryWrong = 0, seatReviewAuto = 0, seatReviewWrong = 0;
  int bothClean = 0, bothWrong = 0;
}

_Run _run(Map cands, Directory truthDir, GcThresholds th) {
  final r = _Run();
  final truths = <String, Map>{};
  for (final id in cands.keys) {
    final f = File('${truthDir.path}/$id.json');
    if (f.existsSync()) truths[id as String] = jsonDecode(f.readAsStringSync()) as Map;
  }
  final roster = {for (final t in truths.values) gcNormCode((t['seat'] as Map?)?['value'])};
  for (final e in truths.entries) {
    final t = e.value;
    final c = cands[e.key] as Map;
    final s = _setupOf(t);
    final reads = <GcCell, GcCellRead>{};
    c.forEach((k, v) {
      final cell = _cellOf(k as String);
      if (cell == null) return;
      reads[cell] = GcCellRead([for (final x in (v as List)) GcCand((x as List)[0] as num?, (x[1] as num).toDouble())]);
    });
    final d = gcDecide(s, reads, th: th);
    r.covers++;
    final hasErr = (t['errors'] as List).isNotEmpty;
    if (hasErr) r.errCovers++;
    switch (d.outcome) {
      case GcOutcome.clean:
        r.clean++;
        if (hasErr) r.errClean++;
      case GcOutcome.needsLook:
        r.needsLook++;
      case GcOutcome.arithError:
        r.arith++;
        if (hasErr) {
          r.errFlagged++;
        } else {
          r.falseArith++;
        }
    }
    var coverWrong = false;
    for (final cell in gcCells(s)) {
      final st = r.stats[_fieldOf(cell)]!;
      final truth = _truthValue(t, cell);
      st.cells++;
      final top = reads[cell]?.top;
      if (top != null && _same(gcMergeRead(reads[cell]!).top!.value, truth)) st.top1++;
      if (d.outcome == GcOutcome.clean) {
        st.auto++;
        if (!_same(d.values!.valueOf(cell), truth)) {
          st.wrongAuto++;
          coverWrong = true;
        }
      }
    }
    if (coverWrong) r.wrongCleanCovers++;

    final seatTruth = gcNormCode((t['seat'] as Map?)?['value']);
    final seat = _seatOf(c['seat']);
    if (seat != null && seatTruth.isNotEmpty) {
      r.seatN++;
      if (seat.text == seatTruth) r.seatTop1++;
      final entryOk = gcSeatAccepted(seat, th: th);
      if (entryOk) {
        r.seatEntryAuto++;
        if (seat.text != seatTruth) r.seatEntryWrong++;
      }
      final rev = gcSeatInSheet(seat, roster, th: th);
      if (rev != null) {
        r.seatReviewAuto++;
        if (rev != seatTruth) r.seatReviewWrong++;
      }
      if (d.outcome == GcOutcome.clean && rev != null) {
        r.bothClean++;
        if (coverWrong || rev != seatTruth) r.bothWrong++;
      }
    }
  }
  return r;
}

String _pct(int a, int b) => b == 0 ? '   -  ' : '${(100 * a / b).toStringAsFixed(1).padLeft(5)}%';

void _print(_Run r, GcThresholds th) {
  stdout.writeln('thresholds cellMin=${th.cellMin} margin=${th.jointMargin} seatMin=${th.seatMin}');
  stdout.writeln('field        cells   top-1    auto   WRONG-auto');
  for (final f in _fields) {
    final s = r.stats[f]!;
    if (s.cells == 0) continue;
    stdout.writeln('${f.padRight(11)} ${'${s.cells}'.padLeft(6)}  ${_pct(s.top1, s.cells)}  ${_pct(s.auto, s.cells)}  ${s.wrongAuto}');
  }
  stdout.writeln('seat        ${'${r.seatN}'.padLeft(6)}  ${_pct(r.seatTop1, r.seatN)}  entry auto ${_pct(r.seatEntryAuto, r.seatN)} wrong ${r.seatEntryWrong}'
      ' · review auto ${_pct(r.seatReviewAuto, r.seatN)} wrong ${r.seatReviewWrong}');
  stdout.writeln('covers ${r.covers}: clean ${_pct(r.clean, r.covers)} · needs a look ${_pct(r.needsLook, r.covers)} · arithmetic error ${_pct(r.arith, r.covers)}'
      ' · WRONG clean covers ${r.wrongCleanCovers}');
  stdout.writeln('planted cover errors ${r.errCovers}: flagged as arithmetic error ${r.errFlagged}, accepted clean ${r.errClean}; '
      'false arithmetic alarms on correct covers ${r.falseArith}');
  stdout.writeln('review mode, cover clean AND seat matched: ${_pct(r.bothClean, r.covers)} (wrong ${r.bothWrong})');
}

void main(List<String> args) {
  if (args.length < 2) {
    stderr.writeln('usage: dart run tool/grade_cam_bench.dart <cands.json> <truth_dir> [--sweep] [--cell-min x] [--margin x] [--seat-min x]');
    exit(64);
  }
  final cands = jsonDecode(File(args[0]).readAsStringSync()) as Map;
  final dir = Directory(args[1]);
  double opt(String name, double def) {
    final i = args.indexOf(name);
    return i >= 0 && i + 1 < args.length ? double.parse(args[i + 1]) : def;
  }

  if (args.contains('--sweep')) {
    stdout.writeln('cellMin margin | clean%  wrong-clean-covers  wrong-cells | seat review auto% wrong');
    for (final cm in [0.8, 0.85, 0.9, 0.95, 0.98, 0.99]) {
      for (final m in [2.0, 3.0, 4.0, 5.0, 6.0]) {
        final th = GcThresholds(cellMin: cm, jointMargin: m, seatMin: opt('--seat-min', 0.97));
        final r = _run(cands, dir, th);
        final wrongCells = r.stats.values.fold<int>(0, (a, s) => a + s.wrongAuto);
        stdout.writeln('${cm.toStringAsFixed(2)}  ${m.toStringAsFixed(1)}   | ${_pct(r.clean, r.covers)}  ${'${r.wrongCleanCovers}'.padLeft(4)}  ${'$wrongCells'.padLeft(4)}'
            ' | ${_pct(r.seatReviewAuto, r.seatN)} ${r.seatReviewWrong}');
      }
    }
    return;
  }
  final th = GcThresholds(cellMin: opt('--cell-min', 0.9), jointMargin: opt('--margin', 3), seatMin: opt('--seat-min', 0.97));
  final sw = Stopwatch()..start();
  final r = _run(cands, dir, th);
  _print(r, th);
  stdout.writeln('decision time ${(sw.elapsedMicroseconds / r.covers / 1000).toStringAsFixed(2)} ms per cover');
}
